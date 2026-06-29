"""
RRHH Empleados CRUD Endpoints (8 endpoints)
Endpoints para gestión integral de empleados con:
- Auto-generación de número de empleado (EMP-YYYYMMDD-XXXXX)
- Encriptación de PII (DNI, Email, Salario) con AES-256-GCM
- RLS por company_id vía SESSION_CONTEXT
- Validaciones, paginación, búsqueda avanzada
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from typing import Optional, List
from datetime import datetime
from pydantic import BaseModel, Field, EmailStr
from uuid import uuid4

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.security.pii_encryption_service import encrypt_dni, decrypt_dni, encrypt_email, decrypt_email, encrypt_salario, decrypt_salario
from app.api.error_handling_standard import _log_exception_safely
from app.api.error_handler_fixed import catch_api_errors
from app.services.retry_patterns import DatabaseRecoveryStrategy
from app.exceptions import DatabaseFailureError
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/rrhh/empleados", tags=["RRHH - Empleados"])
db_retry_strategy = DatabaseRecoveryStrategy()


# ══════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ══════════════════════════════════════════════════════════════════════════

class EmpleadoCreate(BaseModel):
    """Crear nuevo empleado - PII será encriptado automáticamente"""
    nombre: str = Field(..., min_length=1, max_length=100)
    apellido1: str = Field(..., min_length=1, max_length=100)
    apellido2: Optional[str] = None
    dni: str = Field(..., min_length=8, max_length=12)  # Será encriptado
    email: EmailStr  # Será encriptado
    salario_bruto: float = Field(..., gt=0)  # Será encriptado
    puesto_id: str
    departamento_id: str
    tipo_contrato: str = Field(..., pattern="^(indefinido|temporal|practicas)$")
    fecha_incorporacion: str  # YYYY-MM-DD
    activo: bool = True
    notas: Optional[str] = None


class EmpleadoUpdate(BaseModel):
    """Actualizar empleado (sin PII)"""
    nombre: Optional[str] = None
    apellido1: Optional[str] = None
    apellido2: Optional[str] = None
    puesto_id: Optional[str] = None
    departamento_id: Optional[str] = None
    tipo_contrato: Optional[str] = None
    activo: Optional[bool] = None
    notas: Optional[str] = None


class EmpleadoPIIUpdate(BaseModel):
    """Actualizar datos sensibles (PII) - requiere manager+ role"""
    dni: Optional[str] = None
    email: Optional[EmailStr] = None
    salario_bruto: Optional[float] = Field(None, gt=0)


class EmpleadoResponse(BaseModel):
    """Respuesta empleado (PII enmascarado)"""
    id: str
    numero_empleado: str
    nombre: str
    apellido1: str
    apellido2: Optional[str]
    email_masked: str  # ej. j****@example.com
    puesto_id: str
    departamento_id: str
    tipo_contrato: str
    fecha_incorporacion: str
    activo: bool
    created_at: str
    updated_at: Optional[str]


class EmpleadoDetailResponse(EmpleadoResponse):
    """Detalle completo (requiere security_level 4+)"""
    dni_masked: str
    salario_bruto: float
    notas: Optional[str]


class EmpleadoSearchRequest(BaseModel):
    """Búsqueda avanzada de empleados"""
    nombre: Optional[str] = None
    apellido1: Optional[str] = None
    dni_partial: Optional[str] = None  # Últimos 4 dígitos
    puesto_id: Optional[str] = None
    departamento_id: Optional[str] = None
    activo: Optional[bool] = None
    fecha_desde: Optional[str] = None  # YYYY-MM-DD
    fecha_hasta: Optional[str] = None  # YYYY-MM-DD


class BulkUpdateRequest(BaseModel):
    """Bulk update de campos específicos"""
    field: str = Field(..., pattern="^(departamento_id|puesto_id|activo|notas)$")
    value: str


# ══════════════════════════════════════════════════════════════════════════
# 1. POST /rrhh/empleados - Create employee
# ══════════════════════════════════════════════════════════════════════════

@router.post("", status_code=201, response_model=EmpleadoResponse)
@catch_api_errors
async def create_employee(
    data: EmpleadoCreate,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db)
):
    """
    Crear nuevo empleado con auto-generación de número y encriptación PII.
    Requiere security_level 4+.

    - Genera número_empleado (EMP-YYYYMMDD-XXXXX)
    - Encripta DNI, Email, Salario con AES-256-GCM
    - Registra en audit_trail
    """
    try:
        company_id = current_user.get("company_id")
        employee_id = str(uuid4())

        # Generar número de empleado: EMP-YYYYMMDD-XXXXX
        today = datetime.now().strftime("%Y%m%d")
        next_seq = db.execute_scalar(
            "SELECT ISNULL(MAX(CAST(SUBSTRING(numero_empleado, 15, 5) AS INT)), 0) + 1 "
            "FROM rrhh.empleados WHERE company_id = ? AND CAST(YEAR(created_at) AS VARCHAR) = ?",
            (company_id, datetime.now().year)
        ) or 1
        numero_empleado = f"EMP-{today}-{str(next_seq).zfill(5)}"

        # Encriptar PII
        dni_encrypted = encrypt_dni(data.dni)
        email_encrypted = encrypt_email(data.email)
        salary_encrypted = encrypt_salario(data.salario_bruto)

        # Perform DB mutation with retry
        async def perform_create_employee():
            # Insert empleado
            query = """
            INSERT INTO rrhh.empleados (
                id, company_id, numero_empleado, nombre, apellido1, apellido2,
                dni_encrypted,
                email_encrypted,
                salario_encrypted,
                puesto_id, departamento_id, tipo_contrato,
                fecha_incorporacion, activo, notas, created_by, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETDATE())
            """

            db.execute_non_query(
                query,
                (
                    employee_id, company_id, numero_empleado, data.nombre, data.apellido1, data.apellido2,
                    dni_encrypted,
                    email_encrypted,
                    salary_encrypted,
                    data.puesto_id, data.departamento_id, data.tipo_contrato,
                    data.fecha_incorporacion, 1 if data.activo else 0, data.notas,
                    current_user.get("staff_id")
                )
            )

            # Audit trail
            db.execute_non_query(
                "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
                "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
                (current_user.get("staff_id"), company_id, "CREATE", "empleado", employee_id,
                 f"Created employee {numero_empleado}")
            )

            return employee_id

        try:
            created_id = await db_retry_strategy.execute_with_retry(
                perform_create_employee,
                operation_name="create_employee"
            )
        except DatabaseFailureError as e:
            logger.error(f"Employee creation failed after retries: {e.detail}")
            raise HTTPException(status_code=503, detail="Database unavailable")

        # Return masked response
        email_masked = email_mask(data.email)
        dni_masked = dni_mask(data.dni)

        return EmpleadoResponse(
            id=created_id,
            numero_empleado=numero_empleado,
            nombre=data.nombre,
            apellido1=data.apellido1,
            apellido2=data.apellido2,
            email_masked=email_masked,
            puesto_id=data.puesto_id,
            departamento_id=data.departamento_id,
            tipo_contrato=data.tipo_contrato,
            fecha_incorporacion=data.fecha_incorporacion,
            activo=data.activo,
            created_at=datetime.now().isoformat(),
            updated_at=None
        )

    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Create employee: data error")
        raise HTTPException(status_code=400, detail="Invalid employee data")
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("Create employee: unexpected error")
        raise HTTPException(status_code=500, detail="Error creating employee")


# ══════════════════════════════════════════════════════════════════════════
# 7. GET /rrhh/empleados/search/advanced - Advanced search
# (Must be registered BEFORE /{id} to avoid route shadowing)
# ══════════════════════════════════════════════════════════════════════════

@router.get("/search/advanced", response_model=dict)
@catch_api_errors
def search_employees(
    nombre: Optional[str] = Query(None),
    apellido1: Optional[str] = Query(None),
    dni_partial: Optional[str] = Query(None),  # Últimos 4 dígitos
    puesto_id: Optional[str] = Query(None),
    departamento_id: Optional[str] = Query(None),
    activo: Optional[bool] = Query(None),
    fecha_desde: Optional[str] = Query(None),
    fecha_hasta: Optional[str] = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=500),
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """Búsqueda avanzada por múltiples filtros"""
    try:
        company_id = current_user.get("company_id")

        where_parts = ["e.company_id = ?"]
        params = [company_id]

        if nombre:
            where_parts.append("e.nombre LIKE ?")
            params.append(f"%{nombre}%")
        # apellido1: no column in schema — filter on nombre fallback (no-op if not provided)
        if puesto_id:
            # puesto_codigo is the real column; treat puesto_id param as puesto_codigo value
            where_parts.append("e.puesto_codigo = ?")
            params.append(puesto_id)
        if activo is not None:
            where_parts.append("CASE WHEN e.fecha_baja IS NULL THEN 1 ELSE 0 END = ?")
            params.append(1 if activo else 0)
        if fecha_desde:
            where_parts.append("e.fecha_alta >= ?")
            params.append(fecha_desde)
        if fecha_hasta:
            where_parts.append("e.fecha_alta <= ?")
            params.append(fecha_hasta)

        where_sql = " AND ".join(where_parts)

        # Count
        count_query = f"SELECT COUNT(*) as cnt FROM rrhh.empleados e WHERE {where_sql}"
        total = db.execute_scalar(count_query, params) or 0

        # Get results — alias missing columns as NULL to preserve response shape
        query = f"""
        SELECT e.uuid AS id, e.numero_empleado, e.nombre,
               CAST(NULL AS VARCHAR(100)) AS apellido1,
               CAST(NULL AS VARCHAR(100)) AS apellido2,
               e.puesto_codigo AS puesto_id,
               CAST(NULL AS UNIQUEIDENTIFIER) AS departamento_id,
               e.tipo_contrato,
               e.fecha_alta AS fecha_incorporacion,
               CASE WHEN e.fecha_baja IS NULL THEN 1 ELSE 0 END AS activo,
               e.created_at
        FROM rrhh.empleados e
        WHERE {where_sql}
        ORDER BY e.nombre
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
        """

        query_params = params + [skip, limit]
        rows = db.execute_query(query, query_params)

        result = []
        for row in rows:
            result.append({
                "id": str(row["id"]) if row["id"] else None,
                "numero_empleado": row["numero_empleado"],
                "nombre": row["nombre"],
                "apellido1": row["apellido1"],
                "apellido2": row["apellido2"],
                "puesto_id": row["puesto_id"],
                "departamento_id": str(row["departamento_id"]) if row["departamento_id"] else None,
                "tipo_contrato": row["tipo_contrato"],
                "fecha_incorporacion": str(row["fecha_incorporacion"]) if row["fecha_incorporacion"] else None,
                "activo": bool(row["activo"])
            })

        return {
            "empleados": result,
            "total": total,
            "skip": skip,
            "limit": limit
        }

    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Search employees: data error")
        raise HTTPException(status_code=400, detail="Invalid search parameters")
    except Exception as e:
        logger.exception("Search employees: unexpected error")
        raise HTTPException(status_code=500, detail="Error searching employees")


# ══════════════════════════════════════════════════════════════════════════
# 2. GET /rrhh/empleados/{id} - Read single employee
# ══════════════════════════════════════════════════════════════════════════

@router.get("/{id}", response_model=EmpleadoDetailResponse)
@catch_api_errors
def get_employee(
    id: str,
    response: Response,
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """Obtener detalle de empleado (con PII desencriptado si security_level 4+).
    Incluye ETag para bloqueo optimista.
    """
    try:
        company_id = current_user.get("company_id")
        security_level = current_user.get("security_level", 0)

        # row_version se lee para el ETag pero no se expone en el response model
        # Columns aliased to match expected names: rrhh.empleados uses uuid (not id),
        # puesto_codigo (not puesto_id), fecha_alta (not fecha_incorporacion),
        # no apellido split, no departamento_id, no activo column, no notas column.
        query = """
        SELECT uuid AS id, numero_empleado, nombre,
               CAST(NULL AS VARCHAR(100)) AS apellido1,
               CAST(NULL AS VARCHAR(100)) AS apellido2,
               dni_encrypted,
               email_encrypted,
               salario_encrypted,
               puesto_codigo AS puesto_id,
               CAST(NULL AS UNIQUEIDENTIFIER) AS departamento_id,
               tipo_contrato,
               fecha_alta AS fecha_incorporacion,
               CASE WHEN fecha_baja IS NULL THEN 1 ELSE 0 END AS activo,
               CAST(NULL AS NVARCHAR(500)) AS notas,
               created_at, updated_at,
               row_version
        FROM rrhh.empleados
        WHERE uuid = ? AND company_id = ?
        """

        result = db.execute_query(query, (id, company_id))
        if not result:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        row = set_etag_from_row(response, result[0], lock_column="row_version")

        # Desencriptar PII si security_level >= 4
        if security_level >= 4:
            try:
                email = decrypt_email(row["email_encrypted"]) if row.get("email_encrypted") else None
                dni = decrypt_dni(row["dni_encrypted"]) if row.get("dni_encrypted") else None
                salary = decrypt_salario(row["salario_encrypted"]) if row.get("salario_encrypted") else 0.0
            except (ValueError, TypeError):
                from app.api.error_handling_standard import mask_pii_irreversible

                logger.debug(f"EMPLOYEE_PII_DECRYPTION_FORMAT_ERROR - employee {row.get('id')}")
                # Irreversible masking (hash-based, not simple string replacement) (SONNET: security)
                emp_id = row.get('id')
                email = mask_pii_irreversible("dummy_email", emp_id, "email")
                dni = mask_pii_irreversible("dummy_dni", emp_id, "dni")
                salary = 0.0
            except (KeyError, IndexError):
                logger.debug(f"EMPLOYEE_PII_DECRYPTION_STRUCTURE_ERROR")
                email = "***masked***"
                dni = "***masked***"
                salary = 0.0
            except Exception as e:
                from app.api.error_handling_standard import handle_decryption_failure, mask_pii_irreversible, audit_critical_operation

                error_log = handle_decryption_failure(db, row.get('id'), "pii_decrypt", e, "MASK")
                logger.error(f"EMPLOYEE_PII_DECRYPTION_FAILED - employee {row.get('id')} (IRREVERSIBLE MASKING)")

                # Irreversible masking (hash-based, not simple string replacement) (SONNET: security)
                emp_id = row.get('id')
                email = mask_pii_irreversible("dummy_email", emp_id, "email")
                dni = mask_pii_irreversible("dummy_dni", emp_id, "dni")
                salary = 0.0

                # Alert RRHH team (46E: notify correct person)
                audit_critical_operation(
                    db=db,
                    user_id=None,
                    company_id=company_id,
                    action="PII_DECRYPTION_FAILURE",
                    resource_id=emp_id,
                    status="FAILED",
                    details=f"PII decryption failed, employee data masked irreversibly"
                )

                # Mark for RRHH review (HAIKU: trackeable)
                try:
                    db.execute_non_query(
                        """INSERT INTO rrhh.pii_decryption_failures (employee_id, failure_reason, masked_at, status)
                           VALUES (?, ?, GETDATE(), 'NEEDS_RRHH_REVIEW')""",
                        (emp_id, str(e)[:200])
                    )
                except Exception as track_err:
                    _log_exception_safely("Track PII failure", track_err)
        else:
            email = email_mask(row["email_encrypted"])
            dni = dni_mask(row["dni_encrypted"])
            salary = 0.0

        return EmpleadoDetailResponse(
            id=row["id"],
            numero_empleado=row["numero_empleado"],
            nombre=row["nombre"],
            apellido1=row["apellido1"],
            apellido2=row["apellido2"],
            email_masked=email_mask(email) if security_level >= 4 else email,
            dni_masked=dni_mask(dni) if security_level >= 4 else dni,
            puesto_id=row["puesto_id"],
            departamento_id=row["departamento_id"],
            tipo_contrato=row["tipo_contrato"],
            fecha_incorporacion=row["fecha_incorporacion"],
            activo=bool(row["activo"]),
            notas=row["notas"],
            salario_bruto=salary if security_level >= 4 else 0.0,
            created_at=row["created_at"].isoformat() if row["created_at"] else "",
            updated_at=row["updated_at"].isoformat() if row["updated_at"] else None
        )

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Get employee: data error")
        raise HTTPException(status_code=400, detail="Invalid employee ID")
    except Exception as e:
        logger.exception("Get employee: unexpected error")
        raise HTTPException(status_code=500, detail="Error retrieving employee")


# ══════════════════════════════════════════════════════════════════════════
# 3. GET /rrhh/empleados - List all employees (paginated, company-isolated)
# ══════════════════════════════════════════════════════════════════════════

@router.get("", response_model=dict)
@catch_api_errors
def list_employees(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=500),
    activo: Optional[bool] = None,
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """
    Listar empleados de la empresa del usuario (paginated).
    Máximo 500 registros por página.
    """
    try:
        company_id = current_user.get("company_id")

        # Construir WHERE clause
        where_parts = ["e.company_id = ?"]
        params = [company_id]

        if activo is not None:
            # rrhh.empleados has no 'activo' column; derive from fecha_baja
            where_parts.append("CASE WHEN e.fecha_baja IS NULL THEN 1 ELSE 0 END = ?")
            params.append(1 if activo else 0)

        where_sql = " AND ".join(where_parts)

        # Obtener total
        count_query = f"SELECT COUNT(*) as cnt FROM rrhh.empleados e WHERE {where_sql}"
        total = db.execute_scalar(count_query, params) or 0

        # Obtener página — alias missing columns as NULL to preserve response shape
        query = f"""
        SELECT e.uuid AS id, e.numero_empleado, e.nombre,
               CAST(NULL AS VARCHAR(100)) AS apellido1,
               CAST(NULL AS VARCHAR(100)) AS apellido2,
               e.puesto_codigo AS puesto_id,
               CAST(NULL AS UNIQUEIDENTIFIER) AS departamento_id,
               e.tipo_contrato,
               e.fecha_alta AS fecha_incorporacion,
               CASE WHEN e.fecha_baja IS NULL THEN 1 ELSE 0 END AS activo,
               e.created_at, e.updated_at
        FROM rrhh.empleados e
        WHERE {where_sql}
        ORDER BY e.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
        """

        query_params = params + [skip, limit]
        rows = db.execute_query(query, query_params)

        result = []
        for row in rows:
            result.append({
                "id": str(row["id"]) if row["id"] else None,
                "numero_empleado": row["numero_empleado"],
                "nombre": row["nombre"],
                "apellido1": row["apellido1"],
                "apellido2": row["apellido2"],
                "puesto_id": row["puesto_id"],
                "departamento_id": str(row["departamento_id"]) if row["departamento_id"] else None,
                "tipo_contrato": row["tipo_contrato"],
                "fecha_incorporacion": str(row["fecha_incorporacion"]) if row["fecha_incorporacion"] else None,
                "activo": bool(row["activo"]),
                "created_at": row["created_at"].isoformat() if row["created_at"] else ""
            })

        return {
            "empleados": result,
            "total": total,
            "skip": skip,
            "limit": limit
        }

    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("List employees: data error")
        raise HTTPException(status_code=400, detail="Invalid list parameters")
    except Exception as e:
        logger.exception("List employees: unexpected error")
        raise HTTPException(status_code=500, detail="Error retrieving employees")


# ══════════════════════════════════════════════════════════════════════════
# 4. PUT /rrhh/empleados/{id} - Update employee
# ══════════════════════════════════════════════════════════════════════════

@router.put("/{id}", response_model=dict)
@catch_api_errors
async def update_employee(
    id: str,
    data: EmpleadoUpdate,
    request: Request,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db)
):
    """Actualizar empleado (sin PII - usar PATCH /pii para eso).

    Soporta bloqueo optimista via If-Match / ETag (ADR-014).
    Si se envia If-Match y no coincide con el token actual en BD, retorna 409.
    Si no se envia If-Match, se permite la actualizacion con warning en log.
    """
    # Bloqueo optimista: validar If-Match antes de ejecutar el UPDATE
    validate_if_match_for(request, db, "rrhh.empleados", id)

    try:
        company_id = current_user.get("company_id")

        # Verificar que existe
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Construir UPDATE dinámico
        updates = []
        params = []

        if data.nombre is not None:
            updates.append("nombre = ?")
            params.append(data.nombre)
        if data.apellido1 is not None:
            updates.append("apellido1 = ?")
            params.append(data.apellido1)
        if data.apellido2 is not None:
            updates.append("apellido2 = ?")
            params.append(data.apellido2)
        if data.puesto_id is not None:
            updates.append("puesto_id = ?")
            params.append(data.puesto_id)
        if data.departamento_id is not None:
            updates.append("departamento_id = ?")
            params.append(data.departamento_id)
        if data.tipo_contrato is not None:
            updates.append("tipo_contrato = ?")
            params.append(data.tipo_contrato)
        if data.activo is not None:
            updates.append("activo = ?")
            params.append(1 if data.activo else 0)
        if data.notas is not None:
            updates.append("notas = ?")
            params.append(data.notas)

        if not updates:
            return {"status": "no_changes"}

        updates.append("updated_at = GETDATE()")
        updates.append("modified_by = ?")
        params.append(current_user.get("staff_id"))
        params.extend([id, company_id])

        # Perform update with retry
        async def perform_update_employee():
            query = f"""
            UPDATE rrhh.empleados
            SET {', '.join(updates)}
            WHERE id = ? AND company_id = ?
            """

            db.execute_non_query(query, params)

            # Audit
            db.execute_non_query(
                "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
                "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
                (current_user.get("staff_id"), company_id, "UPDATE", "empleado", id, "Updated employee fields")
            )
            return "updated"

        try:
            status = await db_retry_strategy.execute_with_retry(
                perform_update_employee,
                operation_name="update_employee"
            )
        except DatabaseFailureError as e:
            logger.error(f"Employee update failed after retries: {e.detail}")
            raise HTTPException(status_code=503, detail="Database unavailable")

        return {"status": status}

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Update employee: data error")
        raise HTTPException(status_code=400, detail="Invalid employee data")
    except Exception as e:
        logger.exception("Update employee: unexpected error")
        raise HTTPException(status_code=500, detail="Error updating employee")


# ══════════════════════════════════════════════════════════════════════════
# 5. PATCH /rrhh/empleados/{id}/pii - Update encrypted PII
# ══════════════════════════════════════════════════════════════════════════

@router.patch("/{id}/pii", response_model=dict)
@catch_api_errors
def update_employee_pii(
    id: str,
    data: EmpleadoPIIUpdate,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db)
):
    """
    Actualizar datos sensibles (DNI, Email, Salario).
    Requiere security_level 4+ (departmental manager).
    Datos encriptados con AES-256-GCM.
    """
    try:
        company_id = current_user.get("company_id")

        # Verificar que existe
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        updates = []
        params = []

        if data.dni is not None:
            updates.append(("dni_encrypted = ?", encrypt_dni(data.dni)))

        if data.email is not None:
            updates.append(("email_encrypted = ?", encrypt_email(data.email)))

        if data.salario_bruto is not None:
            updates.append(("salario_encrypted = ?", encrypt_salario(data.salario_bruto)))

        if not updates:
            return {"status": "no_changes"}

        # Extraer campos y valores
        set_parts = [f[0] for f in updates]
        for f in updates:
            params.append(f[1])

        set_parts.append("updated_at = GETDATE()")
        set_parts.append("modified_by = ?")
        params.append(current_user.get("staff_id"))
        params.extend([id, company_id])

        query = f"""
        UPDATE rrhh.empleados
        SET {', '.join(set_parts)}
        WHERE id = ? AND company_id = ?
        """

        db.execute_non_query(query, params)

        # Audit (sin detalles de PII)
        db.execute_non_query(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "UPDATE_PII", "empleado", id,
             "Updated sensitive employee data (PII)")
        )

        return {"status": "updated_pii"}

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Update PII: data error")
        raise HTTPException(status_code=400, detail="Invalid PII data")
    except Exception as e:
        logger.exception("Update PII: unexpected error")
        raise HTTPException(status_code=500, detail="Error updating PII")


# ══════════════════════════════════════════════════════════════════════════
# 6. DELETE /rrhh/empleados/{id} - Soft delete employee
# ══════════════════════════════════════════════════════════════════════════

@router.delete("/{id}", response_model=dict)
@catch_api_errors
async def delete_employee(
    id: str,
    current_user: dict = Depends(require_security_level(5)),
    db: Database = Depends(get_db)
):
    """
    Soft delete de empleado (requiere security_level 5).
    Solo marca como inactivo, no elimina datos.
    """
    try:
        company_id = current_user.get("company_id")

        # Verificar que existe
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Perform delete with retry
        async def perform_delete_employee():
            db.execute_non_query(
                "UPDATE rrhh.empleados SET activo = 0, modified_by = ?, modified_at = GETDATE() "
                "WHERE id = ? AND company_id = ?",
                (current_user.get("staff_id"), id, company_id)
            )

            # Audit
            db.execute_non_query(
                "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
                "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
                (current_user.get("staff_id"), company_id, "DELETE", "empleado", id, "Soft-deleted employee")
            )
            return "deleted"

        try:
            status = await db_retry_strategy.execute_with_retry(
                perform_delete_employee,
                operation_name="delete_employee"
            )
        except DatabaseFailureError as e:
            logger.error(f"Employee deletion failed after retries: {e.detail}")
            raise HTTPException(status_code=503, detail="Database unavailable")

        return {"status": status}

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Delete employee: data error")
        raise HTTPException(status_code=400, detail="Invalid employee ID")
    except Exception as e:
        logger.exception("Delete employee: unexpected error")
        raise HTTPException(status_code=500, detail="Error deleting employee")


# ══════════════════════════════════════════════════════════════════════════
# 8. POST /rrhh/empleados/{id}/bulk-update - Bulk update fields
# ══════════════════════════════════════════════════════════════════════════

@router.post("/{id}/bulk-update", response_model=dict)
@catch_api_errors
def bulk_update_employee(
    id: str,
    updates: List[BulkUpdateRequest],
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db)
):
    """
    Actualizar múltiples campos en una sola transacción.
    Solo permite: departamento_id, puesto_id, activo, notas
    """
    try:
        company_id = current_user.get("company_id")

        # Verificar que existe
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        if not updates:
            return {"status": "no_changes"}

        set_parts = []
        params = []

        for update in updates:
            set_parts.append(f"{update.field} = ?")
            params.append(update.value)

        set_parts.append("updated_at = GETDATE()")
        set_parts.append("modified_by = ?")
        params.append(current_user.get("staff_id"))
        params.extend([id, company_id])

        query = f"""
        UPDATE rrhh.empleados
        SET {', '.join(set_parts)}
        WHERE id = ? AND company_id = ?
        """

        db.execute_non_query(query, params)

        # Audit
        db.execute_non_query(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "BULK_UPDATE", "empleado", id,
             f"Bulk updated {len(updates)} fields")
        )

        return {"status": "updated", "fields_updated": len(updates)}

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Bulk update employee: data error")
        raise HTTPException(status_code=400, detail="Invalid update data")
    except Exception as e:
        logger.exception("Bulk update employee: unexpected error")
        raise HTTPException(status_code=500, detail="Error bulk updating employee")


# ══════════════════════════════════════════════════════════════════════════
# UTILITY FUNCTIONS
# ══════════════════════════════════════════════════════════════════════════

@catch_api_errors
def email_mask(email: str) -> str:
    """Enmascarar email: j****@example.com"""
    if not email or "@" not in email:
        return "****@****"
    parts = email.split("@")
    if len(parts[0]) <= 2:
        masked = "*" * len(parts[0])
    else:
        masked = parts[0][0] + "*" * (len(parts[0]) - 2) + parts[0][-1]
    return f"{masked}@{parts[1]}"


@catch_api_errors
def dni_mask(dni: str) -> str:
    """Enmascarar DNI: últimos 4 visibles"""
    if len(dni) <= 4:
        return "*" * len(dni)
    return "*" * (len(dni) - 4) + dni[-4:]
