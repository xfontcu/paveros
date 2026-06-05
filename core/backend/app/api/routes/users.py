"""Rutas API para gestion de usuarios (staff) - PaverBD v27
CRUD completo sobre box00_adn.staff con control de acceso por security_level
y Row-Level Security (RLS) por company_id."""
import uuid
import logging
from typing import Any, Optional
from fastapi import APIRouter, HTTPException, Depends, Query, Request, Response, status
from pydantic import BaseModel, EmailStr
from app.database import Database, get_db
from app.api.dependencies import (
    get_current_user,
    require_security_level,
    require_permission,
    rls_company_filter,
)
from app.api.error_handler_fixed import catch_api_errors
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)

router = APIRouter()


# ── Pydantic Models ──────────────────────────────────────────────────────────


class StaffCreate(BaseModel):
    first_name: str
    last_name: str
    email: str
    company_id: Optional[Any] = None
    job_title: Optional[str] = None
    department_id: Optional[str] = None


class StaffUpdate(BaseModel):
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    email: Optional[str] = None
    job_title: Optional[str] = None
    department_id: Optional[str] = None


class RoleAssignment(BaseModel):
    role_id: str


# ── Helpers ──────────────────────────────────────────────────────────────────


@catch_api_errors
def _generate_employee_code(db: Database, company_id: int) -> str:
    """Auto-genera employee_code basado en el prefijo de la empresa.
    Busca el maximo codigo existente para esa empresa e incrementa en 1."""
    # Obtener prefijo de la empresa
    prefix_row = db.execute_query(
        "SELECT name FROM box00_adn.companies WHERE company_id = ?", [company_id]
    )
    prefix = prefix_row[0]["name"][:3].upper() if prefix_row else "EMP"

    # Buscar el maximo employee_code con ese prefijo
    max_code = db.execute_scalar(
        """
        SELECT MAX(CAST(SUBSTRING(employee_code, LEN(?) + 1, 10) AS INT))
        FROM box00_adn.staff
        WHERE employee_code LIKE ? + '%'
          AND ISNUMERIC(SUBSTRING(employee_code, LEN(?) + 1, 10)) = 1
        """,
        [prefix, prefix, prefix],
    )

    next_number = (max_code or 0) + 1
    return f"{prefix}{next_number:04d}"


@catch_api_errors
def _get_staff_or_404(db: Database, staff_id: str) -> dict:
    """Busca un staff por ID o lanza 404."""
    rows = db.execute_query(
        """
        SELECT s.id, s.employee_code, s.first_name, s.last_name, s.email,
               s.company_id, s.department_id, s.job_title,
               s.is_active, s.created_at, s.created_by, s.modified_at, s.modified_by,
               s.concurrency_token
        FROM box00_adn.staff s
        WHERE s.id = ?
        """,
        [staff_id],
    )
    if not rows:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Staff con id {staff_id} no encontrado",
        )
    return rows[0]


# ── Endpoints ────────────────────────────────────────────────────────────────


@router.get("/")
@catch_api_errors
def list_staff(
    search: Optional[str] = Query(None, description="Buscar por nombre o email"),
    is_active: Optional[int] = Query(None, description="Filtrar por estado activo (0/1)"),
    page: int = Query(1, ge=1, description="Pagina"),
    page_size: int = Query(20, ge=1, le=100, description="Tamano de pagina"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista staff paginada con filtros de busqueda, estado y RLS por company."""
    conditions = []
    params = []

    # RLS: filtrar por company_id segun nivel del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # Filtro por is_active
    if is_active is not None:
        conditions.append("s.is_active = ?")
        params.append(is_active)

    # Busqueda por nombre o email
    if search:
        conditions.append(
            "(s.first_name LIKE ? OR s.last_name LIKE ? OR s.email LIKE ?)"
        )
        like_val = f"%{search}%"
        params.extend([like_val, like_val, like_val])

    where_clause = " AND ".join(conditions) if conditions else "1=1"

    # Count total
    count_sql = f"SELECT COUNT(*) FROM box00_adn.staff s WHERE {where_clause}"
    total = db.execute_scalar(count_sql, params)

    # Paginacion
    offset = (page - 1) * page_size
    data_sql = f"""
        SELECT s.id, s.employee_code, s.first_name, s.last_name, s.email,
               s.company_id, s.department_id, s.job_title,
               s.is_active, s.created_at
        FROM box00_adn.staff s
        WHERE {where_clause}
        ORDER BY s.last_name, s.first_name
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params_data = params + [offset, page_size]
    rows = db.execute_query(data_sql, params_data)

    return {
        "data": rows,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": (total + page_size - 1) // page_size if total else 0,
    }


@router.get("/me")
@catch_api_errors
def get_current_user_profile(
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Devuelve el perfil del usuario autenticado actual (alias de /auth/me).

    El frontend invoca /api/v1/users/me por convencion REST estandar.
    Reutiliza require_security_level(1) (cualquier usuario logueado).
    Debe declararse ANTES de /{staff_id} para que FastAPI no intente
    matchear 'me' como UUID (que causa 500 cast UNIQUEIDENTIFIER).
    """
    staff_id = current_user.get("staff_id")
    if not staff_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Usuario sin staff_id en token",
        )
    staff = _get_staff_or_404(db, staff_id)

    assignments = db.execute_query(
        """
        SELECT sa.id, sa.role_id, r.role_code, r.role_name, r.security_level,
               sa.is_primary, sa.valid_from, sa.valid_to
        FROM box00_adn.staff_assignments sa
        JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1
        WHERE sa.staff_id = ?
          AND sa.is_active = 1
          AND sa.valid_from <= CAST(SYSDATETIME() AS DATE)
          AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(SYSDATETIME() AS DATE))
        ORDER BY sa.is_primary DESC
        """,
        [staff_id],
    )
    staff["role_assignments"] = assignments
    return set_etag_from_row(response, staff, lock_column="concurrency_token")


@router.get("/{staff_id}")
@catch_api_errors
def get_staff(
    staff_id: str,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Obtiene detalle de un staff + su asignacion de rol activa."""
    staff = _get_staff_or_404(db, staff_id)

    # Verificar RLS: el usuario solo puede ver staff de su empresa (salvo nivel 5)
    rls_sql, rls_params = rls_company_filter(current_user, "")
    if rls_params and str(staff["company_id"]) != str(rls_params[0]):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="No tiene acceso a este registro",
        )

    # Cargar asignacion de rol activa
    assignments = db.execute_query(
        """
        SELECT sa.id, sa.role_id, r.role_code, r.role_name, r.security_level,
               sa.is_primary, sa.valid_from, sa.valid_to
        FROM box00_adn.staff_assignments sa
        JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1
        WHERE sa.staff_id = ?
          AND sa.is_active = 1
          AND sa.valid_from <= CAST(SYSDATETIME() AS DATE)
          AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(SYSDATETIME() AS DATE))
        ORDER BY sa.is_primary DESC
        """,
        [staff_id],
    )

    staff["role_assignments"] = assignments
    return set_etag_from_row(response, staff, lock_column="concurrency_token")


@router.post("/", status_code=status.HTTP_201_CREATED)
@catch_api_errors
def create_staff(
    body: StaffCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Crea un nuevo miembro de staff con employee_code auto-generado."""
    # Verificar que el email no exista ya
    existing = db.execute_scalar(
        "SELECT COUNT(*) FROM box00_adn.staff WHERE email = ?", [body.email]
    )
    if existing and existing > 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Ya existe un staff con email {body.email}",
        )

    # Generar employee_code
    employee_code = _generate_employee_code(db, current_user["company_id"])

    # Generar UUID para el nuevo staff
    new_id = str(uuid.uuid4())

    try:
        db.execute_non_query(
            """
            INSERT INTO box00_adn.staff
                (id, employee_code, first_name, last_name, email, company_id,
                 department_id, job_title, is_active, created_at, created_by)
            VALUES
                (?, ?, ?, ?, ?, ?, ?, ?, 1, SYSDATETIME(), ?)
            """,
            [
                new_id,
                employee_code,
                body.first_name,
                body.last_name,
                body.email,
                current_user["company_id"],
                body.department_id,
                body.job_title,
                current_user["staff_id"],
            ],
        )
    except (ValueError, TypeError, KeyError, IndexError):
        logger.warning("User creation: invalid data structure for email %s", body.email)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Datos invalidos para crear staff",
        )
    except Exception as e:
        # Handle race condition: duplicate email (UNIQUE constraint violation)
        # SQL Server error code 2627 = UNIQUE constraint violation
        error_msg = str(e).lower()
        if "unique" in error_msg or "constraint" in error_msg or "uk_staff_email" in error_msg:
            logger.warning(
                "User creation: email race condition detected for %s (concurrent registration attempt)",
                body.email
            )
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Ya existe un staff con email {body.email}",
            )
        # Other errors: re-raise
        logger.exception("User creation: unexpected error creating staff for email %s", body.email)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error al crear staff",
        )

    logger.info(
        "Staff creado: %s (%s) por %s",
        employee_code,
        body.email,
        current_user["staff_id"],
    )

    return {
        "id": new_id,
        "employee_code": employee_code,
        "message": "Staff creado correctamente",
    }


@router.put("/{staff_id}")
@catch_api_errors
def update_staff(
    staff_id: str,
    body: StaffUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Actualiza datos de un staff (nombre, email, telefono, cargo, departamento)."""
    validate_if_match_for(request, db, "box00_adn.staff", staff_id)
    # Verificar que existe
    _get_staff_or_404(db, staff_id)

    # Construir SET dinamico solo con campos proporcionados
    fields = []
    params = []

    if body.first_name is not None:
        fields.append("first_name = ?")
        params.append(body.first_name)
    if body.last_name is not None:
        fields.append("last_name = ?")
        params.append(body.last_name)
    if body.email is not None:
        # Verificar unicidad del email (excluyendo el staff actual)
        dup = db.execute_scalar(
            "SELECT COUNT(*) FROM box00_adn.staff WHERE email = ? AND id != ?",
            [body.email, staff_id],
        )
        if dup and dup > 0:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Ya existe otro staff con email {body.email}",
            )
        fields.append("email = ?")
        params.append(body.email)
    if body.job_title is not None:
        fields.append("job_title = ?")
        params.append(body.job_title)
    if body.department_id is not None:
        fields.append("department_id = ?")
        params.append(body.department_id)

    if not fields:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No se proporcionaron campos para actualizar",
        )

    # Siempre registrar quien y cuando modifica
    fields.append("modified_at = SYSDATETIME()")
    fields.append("modified_by = ?")
    params.append(current_user["staff_id"])

    # WHERE
    params.append(staff_id)

    set_clause = ", ".join(fields)
    affected = db.execute_non_query(
        f"UPDATE box00_adn.staff SET {set_clause} WHERE id = ?",
        params,
    )

    logger.info("Staff %s actualizado por %s", staff_id, current_user["staff_id"])

    return {"message": "Staff actualizado correctamente", "rows_affected": affected}


@router.put("/{staff_id}/deactivate")
@catch_api_errors
def deactivate_staff(
    staff_id: str,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Soft-delete: desactiva un staff (is_active = 0)."""
    validate_if_match_for(request, db, "box00_adn.staff", staff_id)
    staff = _get_staff_or_404(db, staff_id)

    if staff["is_active"] == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="El staff ya esta desactivado",
        )

    db.execute_non_query(
        """
        UPDATE box00_adn.staff
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ?
        """,
        [current_user["staff_id"], staff_id],
    )

    # Desactivar tambien sus asignaciones de rol (cascade interno, no requiere ETag individual)
    db.execute_non_query(
        """
        UPDATE box00_adn.staff_assignments
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE staff_id = ? AND is_active = 1
        """,
        [current_user["staff_id"], staff_id],
    )

    logger.info("Staff %s desactivado por %s", staff_id, current_user["staff_id"])

    return {"message": "Staff desactivado correctamente"}


@router.put("/{staff_id}/activate")
@catch_api_errors
def activate_staff(
    staff_id: str,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Reactiva un staff desactivado (is_active = 1)."""
    validate_if_match_for(request, db, "box00_adn.staff", staff_id)
    staff = _get_staff_or_404(db, staff_id)

    if staff["is_active"] == 1:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="El staff ya esta activo",
        )

    db.execute_non_query(
        """
        UPDATE box00_adn.staff
        SET is_active = 1, modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ?
        """,
        [current_user["staff_id"], staff_id],
    )

    logger.info("Staff %s reactivado por %s", staff_id, current_user["staff_id"])

    return {"message": "Staff reactivado correctamente"}


@router.put("/{staff_id}/assign-role")
@catch_api_errors
def assign_role(
    staff_id: str,
    body: RoleAssignment,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Asigna o cambia el rol primario de un staff.
    Desactiva asignaciones primarias previas y crea una nueva."""
    validate_if_match_for(request, db, "box00_adn.staff", staff_id)
    staff = _get_staff_or_404(db, staff_id)

    # Verificar que el rol existe y esta activo
    role_check = db.execute_query(
        "SELECT id, role_code, role_name FROM dome_iam.roles WHERE id = ? AND is_active = 1",
        [body.role_id],
    )
    if not role_check:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Rol con id {body.role_id} no encontrado o inactivo",
        )

    # Desactivar asignaciones primarias anteriores para este staff en su empresa
    db.execute_non_query(
        """
        UPDATE box00_adn.staff_assignments
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE staff_id = ? AND company_id = ? AND is_primary = 1 AND is_active = 1
        """,
        [current_user["staff_id"], staff_id, staff["company_id"]],
    )

    # Crear nueva asignacion
    assignment_id = str(uuid.uuid4())
    db.execute_non_query(
        """
        INSERT INTO box00_adn.staff_assignments
            (id, staff_id, role_id, company_id, is_primary, is_active,
             valid_from, created_at, created_by)
        VALUES
            (?, ?, ?, ?, 1, 1, CAST(SYSDATETIME() AS DATE), SYSDATETIME(), ?)
        """,
        [
            assignment_id,
            staff_id,
            body.role_id,
            staff["company_id"],
            current_user["staff_id"],
        ],
    )

    role = role_check[0]
    logger.info(
        "Rol %s asignado a staff %s por %s",
        role["role_code"],
        staff_id,
        current_user["staff_id"],
    )

    return {
        "message": "Rol asignado correctamente",
        "assignment_id": assignment_id,
        "role_code": role["role_code"],
        "role_name": role["role_name"],
    }
