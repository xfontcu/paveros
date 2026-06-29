"""
GAP 8 API Routes - User Management + RBAC System
User lifecycle, role assignment, permission checking, RBAC operations
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from datetime import datetime

from app.config import get_db_session
from app.api.auth import get_current_user
from app.api.dependencies import require_security_level  # authz server-side (2026-06-24)

logger = logging.getLogger(__name__)
from app.schemas.gap8_schemas import (
    UserResponse,
    UserListResponse,
    UserDetailResponse,
    RoleResponse,
    RoleListResponse,
    PermissionResponse,
    PermissionListResponse,
    UserRoleAssignmentResponse,
    UserRoleListResponse,
    AssignUserRoleRequest,
    RevokeUserRoleRequest,
    PermissionCheckRequest,
    PermissionCheckResponse,
    UserEffectivePermissionsResponse,
    RbacStatisticsResponse,
)
from app.services.gap8_service import Gap8RbacService


router = APIRouter(prefix="/gap8", tags=["gap8-rbac"])


# ============================================================================
# USER ENDPOINTS
# ============================================================================

@router.get(
    "/users",
    response_model=UserListResponse,
    summary="List users",
    description="Retrieve paginated list of users in company",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_users(
    limit: int = Query(100, ge=1, le=500),
    offset: int = Query(0, ge=0),
    active_only: bool = Query(True),
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    List users with pagination.

    **Features**:
    - Filter by active/inactive status
    - Pagination support
    - User counts summary

    **Rate Limit**: 100 req/min

    **Returns**: List of users with statistics
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.get_users(
            company_id=current_user["company_id"],
            limit=limit,
            offset=offset,
            active_only=active_only
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


@router.get(
    "/users/{user_id}",
    response_model=UserDetailResponse,
    summary="Get user details",
    description="Retrieve user with roles and permissions",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_user_detail(
    user_id: str,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get detailed user information.

    **Includes**:
    - User profile
    - Assigned roles
    - Effective permissions

    **Rate Limit**: 100 req/min

    **Returns**: User detail with roles and permissions
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.get_user_detail(
            company_id=current_user["company_id"],
            user_id=user_id
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ROLE ENDPOINTS
# ============================================================================

@router.get(
    "/roles",
    response_model=RoleListResponse,
    summary="List roles",
    description="Retrieve all roles in company with permission counts",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_roles(
    limit: int = Query(100, ge=1, le=500),
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    List roles with statistics.

    **Features**:
    - Permission count per role
    - Security level distribution
    - Pagination support

    **Rate Limit**: 100 req/min

    **Returns**: List of roles with metadata
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.get_roles(
            company_id=current_user["company_id"],
            limit=limit
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# PERMISSION ENDPOINTS
# ============================================================================

@router.get(
    "/permissions",
    response_model=PermissionListResponse,
    summary="List permissions",
    description="Retrieve all permissions available in company",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_permissions(
    limit: int = Query(100, ge=1, le=500),
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    List permissions.

    **Features**:
    - Resource type grouping
    - Action type categorization
    - Pagination support

    **Rate Limit**: 100 req/min

    **Returns**: List of permissions
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.get_permissions(
            company_id=current_user["company_id"],
            limit=limit
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# USER-ROLE ASSIGNMENT ENDPOINTS
# ============================================================================

@router.post(
    "/users/{user_id}/roles",
    response_model=UserRoleAssignmentResponse,
    summary="Assign role to user",
    description="Assign an active role to a user"
)
async def assign_user_role(
    user_id: str,
    request: AssignUserRoleRequest,
    _authz: dict = Depends(require_security_level(5)),  # solo L5+ asigna roles (#3 privilege escalation)
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Assign role to user.

    **Features**:
    - Duplicate assignment prevention
    - Audit trail creation
    - Company-scoped validation

    **Rate Limit**: 30 req/min

    **Returns**: Role assignment confirmation
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.assign_user_role(
            company_id=current_user["company_id"],
            user_id=request.user_id,
            role_id=request.role_id,
            assigned_by=current_user["staff_id"],
            reason=request.reason
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


@router.delete(
    "/users/{user_id}/roles/{role_id}",
    summary="Revoke role from user",
    description="Revoke a role from a user (soft delete)"
)
async def revoke_user_role(
    user_id: str,
    role_id: str,
    revocation_reason: str = Query(None),
    _authz: dict = Depends(require_security_level(5)),  # solo L5+ revoca roles (#3 privilege escalation)
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Revoke role from user.

    **Features**:
    - Soft delete (historical tracking)
    - Audit trail creation
    - Revocation reason capture

    **Rate Limit**: 30 req/min

    **Returns**: Success confirmation
    """
    try:
        service = Gap8RbacService(db_session)
        await service.revoke_user_role(
            company_id=current_user["company_id"],
            user_id=user_id,
            role_id=role_id,
            revoked_by=current_user["staff_id"],
            revocation_reason=revocation_reason
        )
        return {"success": True, "message": "Role revoked"}
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


@router.get(
    "/users/{user_id}/roles",
    response_model=UserRoleListResponse,
    summary="Get user roles",
    description="Retrieve all roles assigned to a user",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_user_roles(
    user_id: str,
    include_inactive: bool = Query(False),
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get user's roles.

    **Features**:
    - Filter by active/inactive
    - Assignment timestamps
    - Revocation tracking

    **Rate Limit**: 100 req/min

    **Returns**: User role assignments
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.get_user_roles(
            company_id=current_user["company_id"],
            user_id=user_id,
            include_inactive=include_inactive
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# PERMISSION CHECKING ENDPOINTS
# ============================================================================

@router.post(
    "/check-permission",
    response_model=PermissionCheckResponse,
    summary="Check user permission",
    description="Verify if user has specific permission"
)
async def check_permission(
    request: PermissionCheckRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Check if user has permission.

    **Features**:
    - Real-time permission verification
    - Role tracking (which roles grant permission)
    - Company-scoped validation

    **Rate Limit**: 200 req/min

    **Returns**: Permission check result with granted roles
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.check_user_permission(
            company_id=current_user["company_id"],
            user_id=request.user_id,
            permission_code=request.permission_code
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


@router.get(
    "/users/{user_id}/effective-permissions",
    response_model=UserEffectivePermissionsResponse,
    summary="Get user effective permissions",
    description="Retrieve all permissions user has via assigned roles",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_user_effective_permissions(
    user_id: str,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get user's effective permissions.

    **Features**:
    - All permissions from assigned roles
    - Role-to-permission mapping
    - Deduplication

    **Rate Limit**: 100 req/min

    **Returns**: User's effective permissions
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.get_user_effective_permissions(
            company_id=current_user["company_id"],
            user_id=user_id
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# RBAC STATISTICS ENDPOINT
# ============================================================================

@router.get(
    "/statistics",
    response_model=RbacStatisticsResponse,
    summary="Get RBAC statistics",
    description="Retrieve system-wide RBAC health metrics",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_rbac_statistics(
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get RBAC system statistics.

    **Includes**:
    - Total users/roles/permissions
    - Active user count
    - Avg roles per user
    - Users without roles
    - Last assignment/revocation timestamps

    **Rate Limit**: 100 req/min

    **Returns**: RBAC health metrics
    """
    try:
        service = Gap8RbacService(db_session)
        return await service.get_rbac_statistics(
            company_id=current_user["company_id"]
        )
    except Exception as e:
        logger.exception("gap8_rbac: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")
