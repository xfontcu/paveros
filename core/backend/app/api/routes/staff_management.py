"""Staff Management API - PaverBD
Endpoints para gestión de personal: GDPR, asignación de equipos,
costes de personal y listado de ordenadores."""
import logging
from typing import Optional, List
from fastapi import APIRouter, HTTPException, Query, Depends, Request, Response
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.security.sql_safety import SafeQuery, WhereBuilder
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/staff-management", tags=["Staff Management"])


# ── Pydantic models ──────────────────────────────────────────────

class RetentionUpdate(BaseModel):
    data_retention_years: int = Field(..., ge=1, le=99)


class EquipmentAssignmentCreate(BaseModel):
    machine_id: str
    staff_id: str
    assignment_type: str = Field(..., max_length=50)
    notes: Optional[str] = None


class EquipmentAssignmentUpdate(BaseModel):
    returned_at: Optional[str] = None
    is_active: Optional[bool] = None


class StaffCostCreate(BaseModel):
    cost_category: str = Field(..., max_length=100)
    description: Optional[str] = None
    annual_cost_eur: float = Field(..., ge=0)
    fiscal_year: int = Field(..., ge=2000, le=2100)
    notes: Optional[str] = None


class StaffCostUpdate(BaseModel):
    cost_category: Optional[str] = Field(None, max_length=100)
    description: Optional[str] = None
    annual_cost_eur: Optional[float] = Field(None, ge=0)
    fiscal_year: Optional[int] = Field(None, ge=2000, le=2100)
    notes: Optional[str] = None


# ── GDPR Section ─────────────────────────────────────────────────

@router.get("/directory")
@catch_api_errors
def list_staff_directory(
    search: Optional[str] = Query(None, description="Filtrar por nombre o número de empleado"),
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Listar todo el personal desde la vista v_staff_directory (paginado, búsqueda por nombre/número empleado).
    RLS: filtra por company_id del usuario autenticado (L5 ve todas las empresas)."""
    offset = (page - 1) * page_size

    # SafeQuery con WhereBuilder para RLS + búsqueda dinámica
    builder = WhereBuilder()
    if current_user.get('security_level', 0) < 5:
        builder.add_required("company_id = :co", co=current_user['company_id'])

    if search:
        builder.add_optional("(full_name LIKE :search OR CAST(employee_number AS VARCHAR) LIKE :search)",
                           search, search=f"%{search}%")

    # Contar total
    total = SafeQuery("SELECT COUNT(*) AS total FROM box00_adn.v_staff_directory WHERE {builder}",
                     builder=builder).fetch_scalar()

    # Obtener página — columnas explícitas (no SELECT * por seguridad)
    rows = SafeQuery("""SELECT id, employee_number, full_name, email, phone,
                       department_name, position_name, company_id,
                       is_active, is_anonymized, hire_date, anonymized_at
            FROM box00_adn.v_staff_directory
            WHERE {builder}
            ORDER BY full_name
            OFFSET ? ROWS FETCH NEXT ? ROWS ONLY""",
        builder=builder, params=[offset, page_size]).fetch()

    # NM2-3 Concilio 2026-05-29: DDM por security_level (need-to-know).
    # L5+ ve todo. L4 ve email completo (financiero). L3 ve email enmascarado.
    # L<3 NO accede (require_security_level(3) ya bloquea).
    sec_level = current_user.get('security_level', 0)
    if sec_level < 5:
        def _mask_email(e):
            if not e or '@' not in e:
                return None
            user, dom = e.split('@', 1)
            if sec_level >= 4:
                return e  # L4 ve completo (financiero)
            return f"{user[0]}***@{dom}" if len(user) > 0 else f"***@{dom}"

        def _mask_phone(p):
            if not p:
                return None
            if sec_level >= 4:
                return p
            return f"***{str(p)[-3:]}" if len(str(p)) >= 3 else "***"

        rows = [
            {**r,
             'email': _mask_email(r.get('email')),
             'phone': _mask_phone(r.get('phone'))}
            for r in rows
        ]

    return {"total": total or 0, "page": page, "page_size": page_size, "data": rows,
            "masking_applied": sec_level < 5}


@router.get("/{staff_id}/gdpr-status")
@catch_api_errors
def get_gdpr_status(
    staff_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Obtener estado GDPR de un empleado: anonimización, elegibilidad y retención. Registra audit trail."""
    builder = WhereBuilder()
    builder.add_required("s.id = :sid", sid=staff_id)
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    rows = SafeQuery(
        """SELECT
               s.id,
               s.employee_number,
               s.is_anonymized,
               s.anonymized_at,
               s.data_retention_years,
               s.is_active,
               s.modified_at,
               CASE
                   WHEN s.is_active = 0
                        AND DATEDIFF(DAY, ISNULL(s.modified_at, s.created_at), SYSUTCDATETIME()) >= ISNULL(s.data_retention_years, 5) * 365
                   THEN 1 ELSE 0
               END AS eligible_for_anonymization
           FROM box00_adn.staff s
           WHERE {builder}""",
        builder=builder,
    ).fetch()
    if not rows:
        raise HTTPException(404, "Empleado no encontrado")

    # C6: Audit trail — registrar consulta GDPR
    try:
        user_id = current_user.get("staff_id") or current_user.get("id")
        db.execute_non_query(
            """INSERT INTO dome_core.cupula_audit_log
                   (action_type, action_detail, performed_by, performed_at)
               VALUES ('GDPR_STATUS_VIEW', ?, ?, SYSUTCDATETIME())""",
            [f"Consulta estado GDPR del empleado {staff_id}", user_id],
        )
    except (TypeError, ValueError, KeyError):
        logger.warning("GDPR audit: invalid data structure for audit logging")
    except Exception as exc:
        logger.warning("GDPR audit: unexpected error recording GDPR status query: %s", exc)

    return rows[0]


@router.post("/{staff_id}/anonymize", status_code=200)
@catch_api_errors
def anonymize_staff(
    staff_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Ejecutar anonimización GDPR del empleado (llama a sp_gdpr_anonymize_staff). Requiere nivel 5."""
    builder = WhereBuilder()
    builder.add_required("s.id = :sid", sid=staff_id)
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    existing = SafeQuery(
        "SELECT id, is_anonymized FROM box00_adn.staff s WHERE {builder}",
        builder=builder
    ).fetch()
    if not existing:
        raise HTTPException(404, "Empleado no encontrado")
    if existing[0].get("is_anonymized"):
        raise HTTPException(400, "El empleado ya ha sido anonimizado")

    try:
        db.execute_non_query(
            "EXEC box00_adn.sp_gdpr_anonymize_staff ?",
            [staff_id],
        )
    except (TypeError, ValueError, KeyError):
        logger.error("GDPR anonymize: invalid parameters for stored procedure")
        raise HTTPException(500, "Error en parámetros de anonimización")
    except Exception as exc:
        logger.exception("GDPR anonymize: unexpected error in sp_gdpr_anonymize_staff for staff_id=%s", staff_id)
        raise HTTPException(500, f"Error al ejecutar la anonimización") from exc

    return {"message": "Empleado anonimizado correctamente", "staff_id": staff_id}


@router.put("/{staff_id}/retention")
@catch_api_errors
def update_retention(
    staff_id: str,
    data: RetentionUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Actualizar data_retention_years de un empleado. Requiere nivel 4."""
    validate_if_match_for(request, db, "box00_adn.staff", staff_id)
    builder = WhereBuilder()
    builder.add_required("s.id = :sid", sid=staff_id)
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    existing = SafeQuery(
        "SELECT id FROM box00_adn.staff s WHERE {builder}",
        builder=builder
    ).fetch()
    if not existing:
        raise HTTPException(404, "Empleado no encontrado")

    db.execute_non_query(
        "UPDATE box00_adn.staff SET data_retention_years = ? WHERE id = ?",
        [data.data_retention_years, staff_id],
    )
    return {"message": "Retención actualizada", "staff_id": staff_id, "data_retention_years": data.data_retention_years}


# ── Equipment Assignment Section ──────────────────────────────────

@router.get("/equipment-assignments")
@catch_api_errors
def list_equipment_assignments(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar todas las asignaciones de equipo con información de máquina y empleado."""
    builder = WhereBuilder()
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    return SafeQuery(
        """SELECT
               ea.id,
               ea.staff_id,
               RTRIM(s.first_name + ' ' + s.last_name) AS staff_name,
               s.employee_number,
               ea.machine_id AS equipment_id,
               m.name AS equipment_name,
               ea.assignment_type AS equipment_type,
               ea.assigned_at AS assigned_date,
               ea.returned_at AS return_date,
               ISNULL(ea.monthly_cost_eur, 0) AS cost_eur,
               ea.notes
           FROM master.equipment_assignments ea
           JOIN master.machines m ON m.id = ea.machine_id
           LEFT JOIN box00_adn.staff s ON s.id = ea.staff_id
           WHERE {builder}
           ORDER BY ea.returned_at, ea.assigned_at DESC""",
        builder=builder
    ).fetch()


@router.get("/{staff_id}/equipment")
@catch_api_errors
def get_staff_equipment(
    staff_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener equipos asignados a un empleado específico."""
    builder = WhereBuilder()
    builder.add_required("s.id = :sid", sid=staff_id)
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    existing = SafeQuery(
        "SELECT id FROM box00_adn.staff s WHERE {builder}",
        builder=builder
    ).fetch()
    if not existing:
        raise HTTPException(404, "Empleado no encontrado")

    return db.execute_query(
        """SELECT
               ea.id,
               ea.machine_id,
               ea.assignment_type,
               ea.assigned_at,
               ea.returned_at,
               ea.notes,
               ea.is_active,
               m.asset_code AS machine_code,
               m.name AS machine_name,
               m.machine_category,
               m.status AS machine_status
           FROM master.equipment_assignments ea
           JOIN master.machines m ON m.id = ea.machine_id
           WHERE ea.staff_id = ?
           ORDER BY ea.is_active DESC, ea.assigned_at DESC""",
        [staff_id],
    )


@router.post("/equipment-assignments", status_code=201)
@catch_api_errors
def create_equipment_assignment(
    data: EquipmentAssignmentCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Asignar equipo a un empleado. Requiere nivel 3."""
    builder = WhereBuilder()
    builder.add_required("s.id = :sid", sid=data.staff_id)
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    staff_check = SafeQuery(
        "SELECT id FROM box00_adn.staff s WHERE {builder}",
        builder=builder
    ).fetch()
    if not staff_check:
        raise HTTPException(404, "Empleado no encontrado")

    machine_check = db.execute_query(
        "SELECT id FROM master.machines WHERE id = ?",
        [data.machine_id],
    )
    if not machine_check:
        raise HTTPException(404, "Máquina no encontrada")

    db.execute_non_query(
        """INSERT INTO master.equipment_assignments
               (staff_id, machine_id, assignment_type, notes, assigned_at, is_active)
           VALUES (?, ?, ?, ?, GETDATE(), 1)""",
        [data.staff_id, data.machine_id, data.assignment_type, data.notes],
    )
    created = db.execute_query(
        """SELECT TOP 1 ea.id, ea.staff_id, ea.machine_id, ea.assignment_type,
                  ea.assigned_at, ea.notes, m.asset_code AS machine_code, m.name AS machine_name
           FROM master.equipment_assignments ea
           JOIN master.machines m ON m.id = ea.machine_id
           WHERE ea.staff_id = ? AND ea.machine_id = ? AND ea.is_active = 1
           ORDER BY ea.assigned_at DESC""",
        [data.staff_id, data.machine_id],
    )
    return created[0] if created else {"message": "Asignación creada correctamente"}


@router.put("/equipment-assignments/{assignment_id}")
@catch_api_errors
def update_equipment_assignment(
    assignment_id: str,
    data: EquipmentAssignmentUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualizar una asignación de equipo (returned_at, is_active)."""
    existing = db.execute_query(
        "SELECT id FROM master.equipment_assignments WHERE id = ?",
        [assignment_id],
    )
    if not existing:
        raise HTTPException(404, "Asignación no encontrada")

    updates: list = []
    params: list = []

    if data.returned_at is not None:
        updates.append("returned_at = ?")
        params.append(data.returned_at)
    if data.is_active is not None:
        updates.append("is_active = ?")
        params.append(1 if data.is_active else 0)

    if not updates:
        raise HTTPException(400, "No se proporcionaron campos para actualizar")

    # Build parameterized UPDATE with whitelisted columns only (returned_at, is_active)
    params.append(assignment_id)
    set_clause = ", ".join(updates)  # Safe: only hardcoded column names from predefined options
    db.execute_non_query(
        f"UPDATE master.equipment_assignments SET {set_clause} WHERE id = ?",
        params,
    )
    return {"message": "Asignación actualizada", "assignment_id": assignment_id}


@router.delete("/equipment-assignments/{assignment_id}", status_code=200)
@catch_api_errors
def delete_equipment_assignment(
    assignment_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Desactivar (soft-delete) una asignación de equipo: is_active=0, returned_at=now."""
    existing = db.execute_query(
        "SELECT id FROM master.equipment_assignments WHERE id = ?",
        [assignment_id],
    )
    if not existing:
        raise HTTPException(404, "Asignación no encontrada")

    db.execute_non_query(
        "UPDATE master.equipment_assignments SET is_active = 0, returned_at = GETDATE() WHERE id = ?",
        [assignment_id],
    )
    return {"message": "Asignación desactivada", "assignment_id": assignment_id}


# ── Staff Cost Section ────────────────────────────────────────────

@router.get("/{staff_id}/costs")
@catch_api_errors
def get_staff_costs(
    staff_id: str,
    fiscal_year: Optional[int] = Query(None, ge=2000, le=2100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener todos los costes de un empleado, con filtro opcional por año fiscal."""
    builder = WhereBuilder()
    builder.add_required("s.id = :sid", sid=staff_id)
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    existing = SafeQuery(
        "SELECT id FROM box00_adn.staff s WHERE {builder}",
        builder=builder
    ).fetch()

    if not existing:
        raise HTTPException(404, "Empleado no encontrado")

    # SafeQuery para costes con filtro opcional de año fiscal
    builder_costs = WhereBuilder()
    builder_costs.add_required("sci.staff_id = :sid", sid=staff_id)
    builder_costs.add_required("sci.is_active = :active", active=1)
    if fiscal_year is not None:
        builder_costs.add_optional("sci.fiscal_year = :fy", fiscal_year, fy=fiscal_year)

    return SafeQuery(
        """SELECT id, cost_category AS category, description AS concept,
                   annual_cost_eur AS amount_eur, fiscal_year AS year,
                   notes, is_active, created_at
            FROM costing.staff_cost_items sci
            WHERE {builder}
            ORDER BY fiscal_year DESC, cost_category""",
        builder=builder_costs
    ).fetch()


@router.get("/{staff_id}/hourly-cost")
@catch_api_errors
def get_staff_hourly_cost(
    staff_id: str,
    fiscal_year: Optional[int] = Query(None, ge=2000, le=2100, description="Año fiscal (por defecto el más reciente)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener desglose de coste horario desde la vista v_staff_hourly_cost."""
    builder = WhereBuilder()
    builder.add_required("vshc.staff_id = :sid", sid=staff_id)
    builder.add_required("vshc.company_id = :co", co=current_user['company_id'])
    if fiscal_year is not None:
        builder.add_optional("vshc.fiscal_year = :fy", fiscal_year, fy=fiscal_year)

    rows = SafeQuery(
        """SELECT staff_id, full_name, employee_number,
                  salary_eur AS annual_gross_salary,
                  ss_eur AS ss_employer_eur,
                  CASE WHEN salary_eur > 0 THEN ROUND(ss_eur * 100.0 / salary_eur, 1) ELSE 0 END AS ss_employer_pct,
                  epi_eur AS epi_annual,
                  training_eur AS training_annual,
                  it_equipment_eur AS it_annual,
                  other_eur AS other_annual,
                  total_annual_cost_eur AS total_annual_cost,
                  effective_hours AS billable_hours_per_year,
                  hourly_cost_eur AS hourly_cost,
                  fiscal_year
           FROM costing.v_staff_hourly_cost vshc
           WHERE {builder}
           ORDER BY fiscal_year DESC""",
        builder=builder
    ).fetch()
    if not rows:
        raise HTTPException(404, "Datos de coste horario no encontrados para este empleado")
    return rows[0]


@router.post("/{staff_id}/costs", status_code=201)
@catch_api_errors
def add_staff_cost(
    staff_id: str,
    data: StaffCostCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Añadir un coste a un empleado. Requiere nivel 3."""
    builder = WhereBuilder()
    builder.add_required("s.id = :sid", sid=staff_id)
    builder.add_required("s.company_id = :co", co=current_user['company_id'])

    existing = SafeQuery(
        "SELECT id FROM box00_adn.staff s WHERE {builder}",
        builder=builder
    ).fetch()
    if not existing:
        raise HTTPException(404, "Empleado no encontrado")

    db.execute_non_query(
        """INSERT INTO costing.staff_cost_items
               (staff_id, cost_category, description, annual_cost_eur, fiscal_year, notes, is_active)
           VALUES (?, ?, ?, ?, ?, ?, 1)""",
        [staff_id, data.cost_category, data.description, data.annual_cost_eur,
         data.fiscal_year, data.notes],
    )
    created = db.execute_query(
        """SELECT TOP 1 id, staff_id, cost_category, annual_cost_eur, fiscal_year, created_at
           FROM costing.staff_cost_items
           WHERE staff_id = ? AND cost_category = ? AND fiscal_year = ? AND is_active = 1
           ORDER BY created_at DESC""",
        [staff_id, data.cost_category, data.fiscal_year],
    )
    return created[0] if created else {"message": "Coste añadido correctamente"}


@router.put("/costs/{cost_id}")
@catch_api_errors
def update_staff_cost(
    cost_id: str,
    data: StaffCostUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualizar un coste de personal. Requiere nivel 3."""
    existing = db.execute_query(
        "SELECT id FROM costing.staff_cost_items WHERE id = ? AND is_active = 1",
        [cost_id],
    )
    if not existing:
        raise HTTPException(404, "Coste no encontrado")

    updates: list = []
    params: list = []

    if data.cost_category is not None:
        updates.append("cost_category = ?")
        params.append(data.cost_category)
    if data.description is not None:
        updates.append("description = ?")
        params.append(data.description)
    if data.annual_cost_eur is not None:
        updates.append("annual_cost_eur = ?")
        params.append(data.annual_cost_eur)
    if data.fiscal_year is not None:
        updates.append("fiscal_year = ?")
        params.append(data.fiscal_year)
    if data.notes is not None:
        updates.append("notes = ?")
        params.append(data.notes)

    if not updates:
        raise HTTPException(400, "No se proporcionaron campos para actualizar")

    # Build parameterized UPDATE with whitelisted columns only (cost_category, description, annual_cost_eur, fiscal_year, notes)
    params.append(cost_id)
    set_clause = ", ".join(updates)  # Safe: only hardcoded column names from predefined options
    db.execute_non_query(
        f"UPDATE costing.staff_cost_items SET {set_clause} WHERE id = ?",
        params,
    )
    return {"message": "Coste actualizado", "cost_id": cost_id}


@router.delete("/costs/{cost_id}", status_code=200)
@catch_api_errors
def delete_staff_cost(
    cost_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Soft-delete de un coste de personal (is_active=0). Requiere nivel 3."""
    existing = db.execute_query(
        "SELECT id FROM costing.staff_cost_items WHERE id = ? AND is_active = 1",
        [cost_id],
    )
    if not existing:
        raise HTTPException(404, "Coste no encontrado")

    db.execute_non_query(
        "UPDATE costing.staff_cost_items SET is_active = 0 WHERE id = ?",
        [cost_id],
    )
    return {"message": "Coste desactivado", "cost_id": cost_id}


# ── Computers Section ─────────────────────────────────────────────

@router.get("/computers")
@catch_api_errors
def list_computers(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar todas las máquinas con machine_category='computer' con amortización desde v_machine_amortization."""
    builder = WhereBuilder()
    builder.add_required("m.machine_category = :cat", cat='computer')
    builder.add_required("m.company_id = :co", co=current_user['company_id'])

    return SafeQuery(
        """SELECT
               m.id,
               m.asset_code AS machine_code,
               m.name AS machine_name,
               m.machine_category,
               m.status,
               m.department_id,
               m.purchase_date,
               m.purchase_cost_eur AS purchase_price_eur,
               m.serial_number,
               m.amortization_months,
               a.monthly_amortization_eur,
               a.annual_amortization_eur
           FROM master.machines m
           LEFT JOIN master.v_machine_amortization a ON a.id = m.id
           WHERE {builder}
           ORDER BY m.name""",
        builder=builder
    ).fetch()


@router.get("/avg-hourly-cost")
@catch_api_errors
def get_avg_hourly_cost(
    company_id: Optional[str] = Query(None, description="Filtrar por empresa"),
    fiscal_year: Optional[int] = Query(None, ge=2000, le=2100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener coste/hora promedio de la empresa (para cálculos de ofertas y escandallo)."""
    # SafeQuery con WhereBuilder para RLS + filtros dinámicos
    builder = WhereBuilder()
    builder.add_required("vshc.company_id = :co", co=current_user['company_id'])

    if company_id:
        builder.add_optional("vshc.company_id = :cid", company_id, cid=company_id)
    if fiscal_year:
        builder.add_optional("vshc.fiscal_year = :fy", fiscal_year, fy=fiscal_year)

    rows = SafeQuery(
        """SELECT
                COUNT(*) AS num_employees,
                AVG(hourly_cost_eur) AS avg_hourly_cost_eur,
                MIN(hourly_cost_eur) AS min_hourly_cost_eur,
                MAX(hourly_cost_eur) AS max_hourly_cost_eur,
                AVG(total_annual_cost_eur) AS avg_annual_cost_eur,
                AVG(effective_hours) AS avg_effective_hours
            FROM costing.v_staff_hourly_cost vshc
            WHERE {builder}""",
        builder=builder
    ).fetch()
    if not rows or rows[0]["num_employees"] == 0:
        raise HTTPException(404, "Sin datos de coste hora para los filtros indicados")
    return rows[0]
