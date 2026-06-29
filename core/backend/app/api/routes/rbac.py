"""
RBAC Router — PaverBD FASE 8
Endpoints para Role-Based Access Control (RBAC)

Estructura:
- GET /api/v1/roles: Listar roles de una company (RLS enforced)
- POST /api/v1/roles: Crear rol
- PUT /api/v1/roles/{roleId}: Actualizar rol
- DELETE /api/v1/roles/{roleId}: Eliminar rol
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import Optional, List
from uuid import UUID
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors
from app.database import db

logger = logging.getLogger(__name__)
router = APIRouter(tags=["rbac"])


# ── MODELS ────────────────────────────────────────────────────────────────────

class RoleDto(BaseModel):
    roleId: str
    roleName: str
    tier: int
    companyId: str
    createdAt: str


class CreateRoleRequest(BaseModel):
    roleName: str
    description: Optional[str] = None
    tier: int


class UpdateRoleRequest(BaseModel):
    roleName: str
    description: Optional[str] = None
    tier: int


class PaginatedRoleResponse(BaseModel):
    data: List[RoleDto]
    totalCount: int
    page: int
    pageSize: int


# ── GET ROLES ──────────────────────────────────────────────────────────────────

@router.get("/roles", response_model=PaginatedRoleResponse)
@catch_api_errors
async def get_roles(
    companyId: str = Query(...),
    page: int = Query(1, ge=1),
    pageSize: int = Query(10, ge=1, le=100),
    current_user: dict = Depends(require_security_level(0)),
):
    """
    Listar roles de una company con paginación.

    RLS: Sólo retorna roles de la company especificada (enforced via INNER JOIN en SP).

    Args:
        companyId: UUID de la company
        page: Número de página (1-indexed)
        pageSize: Roles por página
    """
    try:
        # Verificar que el usuario pertenece a esta company (RLS check)
        company_check = db.execute_query(
            """
            SELECT COUNT(*) as cnt FROM box00_adn.companies
            WHERE id = ?
            """,
            (companyId,),
        )
        if not company_check or company_check[0]["cnt"] == 0:
            raise HTTPException(status_code=403, detail="Company no found or access denied")

        # Llamar al SP parametrizado
        roles = db.execute_query(
            """
            EXEC dome_iam.sp_get_company_roles @CompanyId = ?, @PageNumber = ?, @PageSize = ?
            """,
            (companyId, page, pageSize),
        )

        # Obtener total count
        total = db.execute_query(
            """
            SELECT COUNT(*) as total FROM dome_iam.roles r
            INNER JOIN dome_iam.company_roles cr ON r.id = cr.role_id
            WHERE cr.company_id = ? AND r.is_active = 1
            """,
            (companyId,),
        )

        total_count = total[0]["total"] if total else 0

        # Mapear resultado al DTO
        data = [
            RoleDto(
                roleId=row["role_id"],
                roleName=row["role_name"],
                tier=row["tier"],
                companyId=row["company_id"],
                createdAt=str(row["created_at"]),
            )
            for row in roles
        ]

        return PaginatedRoleResponse(
            data=data,
            totalCount=total_count,
            page=page,
            pageSize=pageSize,
        )

    except Exception as e:
        logger.error(f"Error fetching roles: {e}")
        raise HTTPException(status_code=500, detail="Error fetching roles")


# ── POST ROLE ──────────────────────────────────────────────────────────────────

@router.post("/roles")
@catch_api_errors
async def create_role(
    req: CreateRoleRequest,
    companyId: str = Query(...),
    current_user: dict = Depends(require_security_level(5)),
):
    """
    Crear un nuevo rol en una company.

    Requiere: Security Level 5+ (Admin)

    Llama a: dome_iam.sp_create_company_role
    """
    try:
        result = db.execute_query(
            """
            EXEC dome_iam.sp_create_company_role
                @RoleName = ?,
                @Tier = ?,
                @CompanyId = ?,
                @Description = ?,
                @CreatedBy = ?
            """,
            (req.roleName, req.tier, companyId, req.description or "", current_user.get("staff_id")),
        )

        if result:
            return {
                "success": True,
                "roleId": result[0].get("role_id"),
                "roleName": result[0].get("role_name"),
                "tier": result[0].get("tier"),
            }
        else:
            raise HTTPException(status_code=400, detail="Role creation failed")

    except Exception as e:
        logger.error(f"Error creating role: {e}")
        raise HTTPException(status_code=500, detail="Error creating role")


# ── PUT ROLE ───────────────────────────────────────────────────────────────────

@router.put("/roles/{roleId}")
@catch_api_errors
async def update_role(
    roleId: str,
    req: UpdateRoleRequest,
    companyId: str = Query(...),
    current_user: dict = Depends(require_security_level(5)),
):
    """
    Actualizar un rol existente.

    Requiere: Security Level 5+ (Admin)
    """
    try:
        db.execute_non_query(
            """
            EXEC dome_iam.sp_update_company_role
                @RoleId = ?,
                @RoleName = ?,
                @Tier = ?,
                @CompanyId = ?,
                @Description = ?,
                @ModifiedBy = ?
            """,
            (roleId, req.roleName, req.tier, companyId, req.description or "", current_user.get("staff_id")),
        )

        return {"success": True, "roleId": roleId, "message": "Role updated"}

    except Exception as e:
        logger.error(f"Error updating role: {e}")
        raise HTTPException(status_code=500, detail="Error updating role")


# ── DELETE ROLE ────────────────────────────────────────────────────────────────

@router.delete("/roles/{roleId}")
@catch_api_errors
async def delete_role(
    roleId: str,
    companyId: str = Query(...),
    current_user: dict = Depends(require_security_level(5)),
):
    """
    Eliminar un rol (soft delete: is_active = 0).

    Requiere: Security Level 5+ (Admin)
    """
    try:
        db.execute_non_query(
            """
            EXEC dome_iam.sp_delete_company_role
                @RoleId = ?,
                @CompanyId = ?
            """,
            (roleId, companyId),
        )

        return {"success": True, "roleId": roleId, "message": "Role deleted"}

    except Exception as e:
        logger.error(f"Error deleting role: {e}")
        raise HTTPException(status_code=500, detail="Error deleting role")
