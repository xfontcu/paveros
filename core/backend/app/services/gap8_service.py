"""
GAP 8 Service - User Management + RBAC System.
2026-06-23: reescrito a la API real Database (execute_query / pyodbc '?'); antes usaba
SQLAlchemy session.execute() (no existe en Database) + RBAC contra dome_rbac (fantasma).
Ahora RBAC consolidado en dome_iam. Correcciones: roles/permissions son GLOBALES (sin company_id
→ se sustituye @company_id en la salida); users no tiene security_level (se deriva del rol de mayor
nivel) ni last_login (se mapea last_biometric_at); paginación OFFSET/FETCH; scoping por ur.company_id.
"""

from typing import Optional
from uuid import UUID

from app.schemas.gap8_schemas import (
    UserResponse,
    UserDetailResponse,
    UserListResponse,
    RoleResponse,
    RoleListResponse,
    PermissionResponse,
    PermissionListResponse,
    UserRoleAssignmentResponse,
    UserRoleListResponse,
    PermissionCheckResponse,
    RbacStatisticsResponse,
    UserEffectivePermissionResponse,
    UserEffectivePermissionsResponse,
)

_USER_SELECT = """
    SELECT u.id, u.email, u.company_id, u.is_active, u.created_at,
           u.last_biometric_at AS last_login,
           COALESCE((SELECT MAX(r.security_level) FROM dome_iam.user_roles ur
                     JOIN dome_iam.roles r ON ur.role_id = r.id
                     WHERE ur.user_id = u.id AND ur.is_active = 1), 0) AS security_level,
           (SELECT COUNT(*) FROM dome_iam.user_roles ur2
            WHERE ur2.user_id = u.id AND ur2.is_active = 1) AS role_count
    FROM dome_iam.users u
"""


class Gap8RbacService:
    """User management, role assignment, permission checking (DB = clase Database)."""

    def __init__(self, db_session):
        self.db = db_session  # app.database.Database

    # ===================== USER MANAGEMENT =====================
    async def get_users(self, company_id: UUID, limit: int = 100, offset: int = 0,
                        active_only: bool = True) -> UserListResponse:
        total = self.db.execute_scalar(
            "SELECT COUNT(*) FROM dome_iam.users WHERE company_id = ?", (str(company_id),)
        ) or 0
        rows = self.db.execute_query(
            _USER_SELECT + """
            WHERE u.company_id = ? AND (? = 0 OR u.is_active = 1)
            ORDER BY u.created_at DESC
            OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
            """,
            (str(company_id), int(active_only), offset, limit)
        )
        users = [UserResponse(**r) for r in rows]
        active_count = self.db.execute_scalar(
            "SELECT COUNT(*) FROM dome_iam.users WHERE company_id = ? AND is_active = 1",
            (str(company_id),)
        ) or 0
        return UserListResponse(
            total_users=total, users=users,
            active_count=active_count, inactive_count=total - active_count
        )

    async def get_user_detail(self, company_id: UUID, user_id: UUID) -> UserDetailResponse:
        user_row = self.db.fetch_one(
            _USER_SELECT + " WHERE u.company_id = ? AND u.id = ?",
            (str(company_id), str(user_id))
        )
        if not user_row:
            raise Exception("User not found")
        user = UserDetailResponse(**user_row)

        roles = self.db.execute_query(
            """
            SELECT r.id, r.role_code, r.role_name, r.security_level, r.description,
                   ? AS company_id, r.is_active, r.created_at,
                   (SELECT COUNT(*) FROM dome_iam.role_permissions rp WHERE rp.role_id = r.id AND rp.is_active = 1) AS permission_count
            FROM dome_iam.roles r
            WHERE EXISTS (SELECT 1 FROM dome_iam.user_roles ur
                          WHERE ur.company_id = ? AND ur.user_id = ? AND ur.role_id = r.id AND ur.is_active = 1)
            """,
            (str(company_id), str(company_id), str(user_id))
        )
        user.roles = [RoleResponse(**r) for r in roles]

        perms = self.db.execute_query(
            """
            SELECT DISTINCT p.id, p.permission_code, COALESCE(p.description,'') AS description,
                   p.resource_type, p.action_type, ? AS company_id, p.is_active
            FROM dome_iam.permissions p
            WHERE EXISTS (SELECT 1 FROM dome_iam.user_roles ur
                          JOIN dome_iam.role_permissions rp ON ur.role_id = rp.role_id
                          WHERE ur.company_id = ? AND ur.user_id = ? AND rp.permission_id = p.id
                            AND ur.is_active = 1 AND rp.is_active = 1)
            """,
            (str(company_id), str(company_id), str(user_id))
        )
        user.permissions = [PermissionResponse(**r) for r in perms]
        return user

    # ===================== ROLE MANAGEMENT =====================
    async def get_roles(self, company_id: UUID, limit: int = 100) -> RoleListResponse:
        rows = self.db.execute_query(
            """
            SELECT TOP (?) r.id, r.role_code, r.role_name, r.security_level, r.description,
                   ? AS company_id, r.is_active, r.created_at,
                   (SELECT COUNT(*) FROM dome_iam.role_permissions rp WHERE rp.role_id = r.id AND rp.is_active = 1) AS permission_count
            FROM dome_iam.roles r
            WHERE r.is_active = 1
            ORDER BY r.security_level DESC, r.role_name ASC
            """,
            (limit, str(company_id))
        )
        roles = [RoleResponse(**r) for r in rows]
        security_levels: dict = {}
        for role in roles:
            security_levels[role.security_level] = security_levels.get(role.security_level, 0) + 1
        total = self.db.execute_scalar("SELECT COUNT(*) FROM dome_iam.roles WHERE is_active = 1") or 0
        return RoleListResponse(total_roles=total, roles=roles, security_levels=security_levels)

    # ===================== PERMISSION MANAGEMENT =====================
    async def get_permissions(self, company_id: UUID, limit: int = 100) -> PermissionListResponse:
        rows = self.db.execute_query(
            """
            SELECT TOP (?) id, permission_code, COALESCE(description,'') AS description,
                   resource_type, action_type, ? AS company_id, is_active
            FROM dome_iam.permissions
            WHERE is_active = 1
            ORDER BY resource_type, action_type
            """,
            (limit, str(company_id))
        )
        permissions = [PermissionResponse(**r) for r in rows]
        total = self.db.execute_scalar("SELECT COUNT(*) FROM dome_iam.permissions WHERE is_active = 1") or 0
        return PermissionListResponse(total_permissions=total, permissions=permissions)

    # ===================== ROLE ASSIGNMENT =====================
    async def assign_user_role(self, company_id: UUID, user_id: UUID, role_id: UUID,
                               assigned_by: UUID, reason: Optional[str] = None) -> UserRoleAssignmentResponse:
        res = self.db.execute_query(
            "EXEC dome_iam.sp_assign_user_role @company_id=?, @user_id=?, @role_id=?, @assigned_by=?, @reason=?",
            (str(company_id), str(user_id), str(role_id), str(assigned_by), reason)
        )
        row = res[0] if res else None
        if row and row.get("error_code"):
            raise Exception(f"Error: {row.get('error_message')}")

        arows = self.db.execute_query(
            """
            SELECT ur.id AS user_role_id, ur.user_id, u.email AS user_email, ur.role_id,
                   r.role_code, r.role_name, r.security_level, ur.assigned_at, ur.assigned_by,
                   ur.revoked_at, ur.is_active,
                   CASE WHEN ur.is_active = 1 THEN 'ACTIVE' ELSE 'REVOKED' END AS status
            FROM dome_iam.user_roles ur
            JOIN dome_iam.users u ON ur.user_id = u.id
            JOIN dome_iam.roles r ON ur.role_id = r.id
            WHERE ur.company_id = ? AND ur.user_id = ? AND ur.role_id = ?
            """,
            (str(company_id), str(user_id), str(role_id))
        )
        return UserRoleAssignmentResponse(**arows[0]) if arows else None

    async def revoke_user_role(self, company_id: UUID, user_id: UUID, role_id: UUID,
                               revoked_by: UUID, revocation_reason: Optional[str] = None) -> bool:
        res = self.db.execute_query(
            "EXEC dome_iam.sp_revoke_user_role @company_id=?, @user_id=?, @role_id=?, @revoked_by=?, @revocation_reason=?",
            (str(company_id), str(user_id), str(role_id), str(revoked_by), revocation_reason)
        )
        row = res[0] if res else None
        if row and row.get("error_code"):
            raise Exception(f"Error: {row.get('error_message')}")
        return True

    async def get_user_roles(self, company_id: UUID, user_id: UUID,
                             include_inactive: bool = False) -> UserRoleListResponse:
        rows = self.db.execute_query(
            """
            SELECT ur.id AS user_role_id, ur.user_id, u.email AS user_email, ur.role_id,
                   r.role_code, r.role_name, r.security_level, ur.assigned_at, ur.assigned_by,
                   ur.revoked_at, ur.is_active,
                   CASE WHEN ur.is_active = 1 THEN 'ACTIVE' ELSE 'REVOKED' END AS status
            FROM dome_iam.user_roles ur
            JOIN dome_iam.users u ON ur.user_id = u.id
            JOIN dome_iam.roles r ON ur.role_id = r.id
            WHERE ur.company_id = ? AND ur.user_id = ? AND (? = 1 OR ur.is_active = 1)
            ORDER BY ur.assigned_at DESC
            """,
            (str(company_id), str(user_id), int(include_inactive))
        )
        assignments = [UserRoleAssignmentResponse(**r) for r in rows]
        active = sum(1 for a in assignments if a.is_active)
        return UserRoleListResponse(
            total_assignments=len(assignments), active_assignments=active,
            revoked_assignments=len(assignments) - active, assignments=assignments
        )

    # ===================== PERMISSION CHECKING =====================
    async def check_user_permission(self, company_id: UUID, user_id: UUID,
                                    permission_code: str) -> PermissionCheckResponse:
        res = self.db.execute_query(
            "EXEC dome_iam.sp_check_user_permission @company_id=?, @user_id=?, @permission_code=?",
            (str(company_id), str(user_id), permission_code)
        )
        row = res[0] if res else None
        has_perm = bool(row.get("has_permission")) if row else False

        granted = self.db.execute_query(
            """
            SELECT DISTINCT r.role_name
            FROM dome_iam.user_roles ur
            JOIN dome_iam.role_permissions rp ON ur.role_id = rp.role_id
            JOIN dome_iam.permissions p ON rp.permission_id = p.id
            JOIN dome_iam.roles r ON ur.role_id = r.id
            WHERE ur.company_id = ? AND ur.user_id = ? AND p.permission_code = ? AND ur.is_active = 1
            """,
            (str(company_id), str(user_id), permission_code)
        )
        return PermissionCheckResponse(
            user_id=user_id, permission_code=permission_code,
            has_permission=has_perm, granted_by_roles=[g["role_name"] for g in granted]
        )

    async def get_user_effective_permissions(self, company_id: UUID, user_id: UUID) -> UserEffectivePermissionsResponse:
        rows = self.db.execute_query(
            """
            SELECT user_id, user_email, permission_id, permission_code,
                   COALESCE(description,'') AS description, resource_type, action_type, granted_by_roles
            FROM dome_iam.v_user_effective_permissions
            WHERE company_id = ? AND user_id = ?
            ORDER BY resource_type, action_type
            """,
            (str(company_id), str(user_id))
        )
        permissions = [UserEffectivePermissionResponse(**r) for r in rows]
        return UserEffectivePermissionsResponse(
            user_id=user_id,
            user_email=permissions[0].user_email if permissions else "",
            total_permissions=len(permissions), permissions=permissions
        )

    # ===================== RBAC STATISTICS =====================
    async def get_rbac_statistics(self, company_id: UUID) -> RbacStatisticsResponse:
        cid = str(company_id)
        row = self.db.fetch_one(
            """
            SELECT
                (SELECT COUNT(*) FROM dome_iam.users WHERE company_id = ?) AS total_users,
                (SELECT COUNT(*) FROM dome_iam.users WHERE company_id = ? AND is_active = 1) AS active_users,
                (SELECT COUNT(*) FROM dome_iam.roles WHERE is_active = 1) AS total_roles,
                (SELECT COUNT(*) FROM dome_iam.permissions WHERE is_active = 1) AS total_permissions,
                (SELECT AVG(rc * 1.0) FROM (SELECT COUNT(*) rc FROM dome_iam.user_roles
                    WHERE company_id = ? AND is_active = 1 GROUP BY user_id) t) AS avg_roles_per_user,
                (SELECT COUNT(*) FROM dome_iam.users u WHERE u.company_id = ? AND NOT EXISTS (
                    SELECT 1 FROM dome_iam.user_roles ur WHERE ur.user_id = u.id AND ur.is_active = 1)) AS users_without_roles,
                (SELECT MAX(assigned_at) FROM dome_iam.user_roles WHERE company_id = ?) AS last_role_assignment,
                (SELECT MAX(revoked_at) FROM dome_iam.user_roles WHERE company_id = ? AND revoked_at IS NOT NULL) AS last_role_revocation
            """,
            (cid, cid, cid, cid, cid, cid)
        ) or {}
        return RbacStatisticsResponse(
            company_id=company_id,
            total_users=row.get("total_users", 0) or 0,
            active_users=row.get("active_users", 0) or 0,
            total_roles=row.get("total_roles", 0) or 0,
            total_permissions=row.get("total_permissions", 0) or 0,
            avg_roles_per_user=float(row.get("avg_roles_per_user") or 0),
            users_without_roles=row.get("users_without_roles", 0) or 0,
            last_role_assignment=row.get("last_role_assignment"),
            last_role_revocation=row.get("last_role_revocation")
        )
