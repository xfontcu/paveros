"""
GAP 8 Service - User Management + RBAC System
Business logic for user lifecycle, role assignment, permission checking
"""

from typing import Optional, List, Tuple
from datetime import datetime
from uuid import UUID
from sqlalchemy import text
from sqlalchemy.orm import Session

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
    PermissionCheckRequest,
    PermissionCheckResponse,
    UserRoleAuditResponse,
    UserRoleAuditListResponse,
    RbacStatisticsResponse,
    RoleActionEnum,
    ResourceTypeEnum,
    ActionTypeEnum,
    UserEffectivePermissionsResponse,
    UserEffectivePermissionResponse,
)


class Gap8RbacService:
    """Service for user management, role assignment, and permission checking"""

    def __init__(self, db_session: Session):
        self.db = db_session

    # ========================================================================
    # USER MANAGEMENT
    # ========================================================================

    async def get_users(
        self,
        company_id: UUID,
        limit: int = 100,
        offset: int = 0,
        active_only: bool = True
    ) -> UserListResponse:
        """Retrieve list of users"""
        try:
            result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total FROM dome_iam.users WHERE company_id = :company_id
                """),
                {"company_id": str(company_id)}
            )
            total = result.scalar() or 0

            result = self.db.execute(
                text("""
                    SELECT TOP (:limit) SKIP (:offset)
                        id, email, company_id, id as security_level, id as is_active, GETDATE() as created_at
                    FROM dome_iam.users
                    WHERE company_id = :company_id
                      AND (:active_only = 0 OR is_active = 1)
                    ORDER BY created_at DESC
                """),
                {
                    "company_id": str(company_id),
                    "limit": limit,
                    "offset": offset,
                    "active_only": int(active_only)
                }
            )

            users = [UserResponse(**row) for row in result.mappings()]

            active_result = self.db.execute(
                text("SELECT COUNT(*) FROM dome_iam.users WHERE company_id = :company_id AND is_active = 1"),
                {"company_id": str(company_id)}
            )
            active_count = active_result.scalar() or 0
            inactive_count = total - active_count

            return UserListResponse(
                total_users=total,
                users=users,
                active_count=active_count,
                inactive_count=inactive_count
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve users: {str(e)}")

    async def get_user_detail(
        self,
        company_id: UUID,
        user_id: UUID
    ) -> UserDetailResponse:
        """Retrieve detailed user with roles and permissions"""
        try:
            result = self.db.execute(
                text("""
                    SELECT id, email, company_id, id as security_level, id as is_active, GETDATE() as created_at
                    FROM dome_iam.users
                    WHERE company_id = :company_id AND id = :user_id
                """),
                {"company_id": str(company_id), "user_id": str(user_id)}
            )

            user_row = result.mappings().first()
            if not user_row:
                raise Exception("User not found")

            user = UserDetailResponse(**user_row)

            # Get roles
            roles_result = self.db.execute(
                text("""
                    SELECT r.id, r.role_code, r.role_name, r.security_level, r.description,
                           r.company_id, r.is_active, r.created_at, COUNT(rp.permission_id) as permission_count
                    FROM dome_iam.roles r
                    LEFT JOIN dome_iam.role_permissions rp ON r.id = rp.role_id AND rp.is_active = 1
                    WHERE EXISTS (
                        SELECT 1 FROM dome_iam.user_roles ur
                        WHERE ur.company_id = :company_id AND ur.user_id = :user_id
                          AND ur.role_id = r.id AND ur.is_active = 1
                    )
                    GROUP BY r.id, r.role_code, r.role_name, r.security_level, r.description,
                             r.company_id, r.is_active, r.created_at
                """),
                {"company_id": str(company_id), "user_id": str(user_id)}
            )
            user.roles = [RoleResponse(**row) for row in roles_result.mappings()]

            # Get permissions
            perms_result = self.db.execute(
                text("""
                    SELECT DISTINCT p.id, p.permission_code, p.description, p.resource_type,
                           p.action_type, p.company_id, p.is_active
                    FROM dome_iam.permissions p
                    WHERE EXISTS (
                        SELECT 1 FROM dome_iam.user_roles ur
                        INNER JOIN dome_iam.role_permissions rp ON ur.role_id = rp.role_id
                        WHERE ur.company_id = :company_id AND ur.user_id = :user_id
                          AND rp.permission_id = p.id AND ur.is_active = 1 AND rp.is_active = 1
                    )
                """),
                {"company_id": str(company_id), "user_id": str(user_id)}
            )
            user.permissions = [PermissionResponse(**row) for row in perms_result.mappings()]

            return user

        except Exception as e:
            raise Exception(f"Failed to retrieve user details: {str(e)}")

    # ========================================================================
    # ROLE MANAGEMENT
    # ========================================================================

    async def get_roles(
        self,
        company_id: UUID,
        limit: int = 100
    ) -> RoleListResponse:
        """Retrieve list of roles"""
        try:
            result = self.db.execute(
                text("""
                    SELECT TOP (:limit) r.id, r.role_code, r.role_name, r.security_level,
                           r.description, r.company_id, r.is_active, r.created_at,
                           COUNT(rp.permission_id) as permission_count
                    FROM dome_iam.roles r
                    LEFT JOIN dome_iam.role_permissions rp ON r.id = rp.role_id AND rp.is_active = 1
                    WHERE r.company_id = :company_id
                    GROUP BY r.id, r.role_code, r.role_name, r.security_level, r.description,
                             r.company_id, r.is_active, r.created_at
                    ORDER BY r.security_level DESC, r.role_name ASC
                """),
                {"company_id": str(company_id), "limit": limit}
            )

            roles = [RoleResponse(**row) for row in result.mappings()]

            # Count by security level
            security_levels = {}
            for role in roles:
                level = role.security_level
                security_levels[level] = security_levels.get(level, 0) + 1

            total_result = self.db.execute(
                text("SELECT COUNT(*) FROM dome_iam.roles WHERE company_id = :company_id"),
                {"company_id": str(company_id)}
            )
            total = total_result.scalar() or 0

            return RoleListResponse(
                total_roles=total,
                roles=roles,
                security_levels=security_levels
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve roles: {str(e)}")

    # ========================================================================
    # PERMISSION MANAGEMENT
    # ========================================================================

    async def get_permissions(
        self,
        company_id: UUID,
        limit: int = 100
    ) -> PermissionListResponse:
        """Retrieve list of permissions"""
        try:
            result = self.db.execute(
                text("""
                    SELECT TOP (:limit) id, permission_code, description, resource_type,
                           action_type, company_id, is_active
                    FROM dome_iam.permissions
                    WHERE company_id = :company_id AND is_active = 1
                    ORDER BY resource_type, action_type
                """),
                {"company_id": str(company_id), "limit": limit}
            )

            permissions = [PermissionResponse(**row) for row in result.mappings()]

            total_result = self.db.execute(
                text("SELECT COUNT(*) FROM dome_iam.permissions WHERE company_id = :company_id"),
                {"company_id": str(company_id)}
            )
            total = total_result.scalar() or 0

            return PermissionListResponse(
                total_permissions=total,
                permissions=permissions
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve permissions: {str(e)}")

    # ========================================================================
    # ROLE ASSIGNMENT
    # ========================================================================

    async def assign_user_role(
        self,
        company_id: UUID,
        user_id: UUID,
        role_id: UUID,
        assigned_by: UUID,
        reason: Optional[str] = None
    ) -> UserRoleAssignmentResponse:
        """Assign role to user"""
        try:
            result = self.db.execute(
                text("""
                    EXEC dome_rbac.sp_assign_user_role
                        @company_id = :company_id,
                        @user_id = :user_id,
                        @role_id = :role_id,
                        @assigned_by = :assigned_by,
                        @reason = :reason,
                        @user_role_id = :user_role_id OUTPUT,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "role_id": str(role_id),
                    "assigned_by": str(assigned_by),
                    "reason": reason,
                    "user_role_id": "",
                    "error_code": 0,
                    "error_message": ""
                }
            )

            row = result.mappings().first()
            if row and row.get("error_code") != 0:
                raise Exception(f"Error: {row.get('error_message')}")

            # Retrieve assignment
            assignment = self.db.execute(
                text("""
                    SELECT ur.user_role_id, ur.user_id, u.email as user_email, ur.role_id,
                           r.role_code, r.role_name, r.security_level, ur.assigned_at,
                           ur.assigned_by, ur.revoked_at, ur.is_active,
                           CASE WHEN ur.is_active = 1 THEN 'ACTIVE' ELSE 'REVOKED' END as status
                    FROM dome_iam.user_roles ur
                    INNER JOIN dome_iam.users u ON ur.user_id = u.id
                    INNER JOIN dome_iam.roles r ON ur.role_id = r.id
                    WHERE ur.company_id = :company_id AND ur.user_id = :user_id AND ur.role_id = :role_id
                      AND ur.is_active = 1
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "role_id": str(role_id)
                }
            )

            assignment_row = assignment.mappings().first()
            return UserRoleAssignmentResponse(**assignment_row) if assignment_row else None

        except Exception as e:
            raise Exception(f"Failed to assign role: {str(e)}")

    async def revoke_user_role(
        self,
        company_id: UUID,
        user_id: UUID,
        role_id: UUID,
        revoked_by: UUID,
        revocation_reason: Optional[str] = None
    ) -> bool:
        """Revoke role from user"""
        try:
            result = self.db.execute(
                text("""
                    EXEC dome_rbac.sp_revoke_user_role
                        @company_id = :company_id,
                        @user_id = :user_id,
                        @role_id = :role_id,
                        @revoked_by = :revoked_by,
                        @revocation_reason = :revocation_reason,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "role_id": str(role_id),
                    "revoked_by": str(revoked_by),
                    "revocation_reason": revocation_reason,
                    "error_code": 0,
                    "error_message": ""
                }
            )

            row = result.mappings().first()
            if row and row.get("error_code") != 0:
                raise Exception(f"Error: {row.get('error_message')}")

            return True

        except Exception as e:
            raise Exception(f"Failed to revoke role: {str(e)}")

    async def get_user_roles(
        self,
        company_id: UUID,
        user_id: UUID,
        include_inactive: bool = False
    ) -> UserRoleListResponse:
        """Get all roles assigned to user"""
        try:
            result = self.db.execute(
                text("""
                    SELECT ur.user_role_id, ur.user_id, u.email as user_email, ur.role_id,
                           r.role_code, r.role_name, r.security_level, ur.assigned_at,
                           ur.assigned_by, ur.revoked_at, ur.is_active,
                           CASE WHEN ur.is_active = 1 THEN 'ACTIVE' ELSE 'REVOKED' END as status
                    FROM dome_iam.user_roles ur
                    INNER JOIN dome_iam.users u ON ur.user_id = u.id
                    INNER JOIN dome_iam.roles r ON ur.role_id = r.id
                    WHERE ur.company_id = :company_id AND ur.user_id = :user_id
                      AND (:include_inactive = 1 OR ur.is_active = 1)
                    ORDER BY ur.assigned_at DESC
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "include_inactive": int(include_inactive)
                }
            )

            assignments = [UserRoleAssignmentResponse(**row) for row in result.mappings()]
            active = sum(1 for a in assignments if a.is_active)
            revoked = len(assignments) - active

            return UserRoleListResponse(
                total_assignments=len(assignments),
                active_assignments=active,
                revoked_assignments=revoked,
                assignments=assignments
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve user roles: {str(e)}")

    # ========================================================================
    # PERMISSION CHECKING
    # ========================================================================

    async def check_user_permission(
        self,
        company_id: UUID,
        user_id: UUID,
        permission_code: str
    ) -> PermissionCheckResponse:
        """Check if user has specific permission"""
        try:
            result = self.db.execute(
                text("""
                    EXEC dome_rbac.sp_check_user_permission
                        @company_id = :company_id,
                        @user_id = :user_id,
                        @permission_code = :permission_code,
                        @has_permission = :has_permission OUTPUT,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "permission_code": permission_code,
                    "has_permission": 0,
                    "error_code": 0,
                    "error_message": ""
                }
            )

            row = result.mappings().first()
            has_perm = bool(row.get("has_permission", 0)) if row else False

            # Get roles that grant this permission
            roles_result = self.db.execute(
                text("""
                    SELECT DISTINCT r.role_name
                    FROM dome_iam.user_roles ur
                    INNER JOIN dome_iam.role_permissions rp ON ur.role_id = rp.role_id
                    INNER JOIN dome_iam.permissions p ON rp.permission_id = p.id
                    INNER JOIN dome_iam.roles r ON ur.role_id = r.id
                    WHERE ur.company_id = :company_id AND ur.user_id = :user_id
                      AND p.permission_code = :permission_code AND ur.is_active = 1
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "permission_code": permission_code
                }
            )

            granted_by = [r.get("role_name") for r in roles_result.mappings()]

            return PermissionCheckResponse(
                user_id=user_id,
                permission_code=permission_code,
                has_permission=has_perm,
                granted_by_roles=granted_by
            )

        except Exception as e:
            raise Exception(f"Failed to check permission: {str(e)}")

    async def get_user_effective_permissions(
        self,
        company_id: UUID,
        user_id: UUID
    ) -> UserEffectivePermissionsResponse:
        """Get all effective permissions for user"""
        try:
            result = self.db.execute(
                text("""
                    SELECT user_id, user_email, permission_id, permission_code, description,
                           resource_type, action_type, granted_by_roles
                    FROM dome_rbac.v_user_effective_permissions
                    WHERE company_id = :company_id AND user_id = :user_id
                    ORDER BY resource_type, action_type
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id)
                }
            )

            permissions = [UserEffectivePermissionResponse(**row) for row in result.mappings()]

            return UserEffectivePermissionsResponse(
                user_id=user_id,
                user_email=permissions[0].user_email if permissions else "",
                total_permissions=len(permissions),
                permissions=permissions
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve user permissions: {str(e)}")

    # ========================================================================
    # RBAC STATISTICS
    # ========================================================================

    async def get_rbac_statistics(
        self,
        company_id: UUID
    ) -> RbacStatisticsResponse:
        """Get RBAC system statistics"""
        try:
            stats_result = self.db.execute(
                text("""
                    SELECT
                        (SELECT COUNT(*) FROM dome_iam.users WHERE company_id = :company_id) as total_users,
                        (SELECT COUNT(*) FROM dome_iam.users WHERE company_id = :company_id AND is_active = 1) as active_users,
                        (SELECT COUNT(*) FROM dome_iam.roles WHERE company_id = :company_id) as total_roles,
                        (SELECT COUNT(*) FROM dome_iam.permissions WHERE company_id = :company_id) as total_permissions,
                        (SELECT AVG(role_count) FROM (
                            SELECT COUNT(*) as role_count FROM dome_iam.user_roles
                            WHERE company_id = :company_id AND is_active = 1
                            GROUP BY user_id
                        ) t) as avg_roles_per_user,
                        (SELECT COUNT(DISTINCT user_id) FROM dome_iam.users u
                         WHERE u.company_id = :company_id AND NOT EXISTS (
                            SELECT 1 FROM dome_iam.user_roles ur
                            WHERE ur.user_id = u.id AND ur.is_active = 1
                         )) as users_without_roles,
                        (SELECT MAX(assigned_at) FROM dome_iam.user_roles WHERE company_id = :company_id) as last_role_assignment,
                        (SELECT MAX(revoked_at) FROM dome_iam.user_roles WHERE company_id = :company_id AND revoked_at IS NOT NULL) as last_role_revocation
                """),
                {"company_id": str(company_id)}
            )

            row = stats_result.mappings().first()

            return RbacStatisticsResponse(
                company_id=company_id,
                total_users=row.get("total_users", 0),
                active_users=row.get("active_users", 0),
                total_roles=row.get("total_roles", 0),
                total_permissions=row.get("total_permissions", 0),
                avg_roles_per_user=float(row.get("avg_roles_per_user", 0) or 0),
                users_without_roles=row.get("users_without_roles", 0),
                last_role_assignment=row.get("last_role_assignment"),
                last_role_revocation=row.get("last_role_revocation")
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve RBAC statistics: {str(e)}")
