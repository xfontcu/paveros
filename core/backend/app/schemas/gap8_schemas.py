"""
GAP 8 Schemas - User Management + RBAC System
Pydantic models for users, roles, permissions, and role assignments
"""

from pydantic import BaseModel, Field, ConfigDict
EmailStr = str  # email-validator not installed; use plain str as fallback
from datetime import datetime
from typing import Optional, List
from enum import Enum
from uuid import UUID


# ============================================================================
# ENUMS
# ============================================================================
class RoleActionEnum(str, Enum):
    ASSIGN = "ASSIGN"
    REVOKE = "REVOKE"
    UPDATE = "UPDATE"


class ResourceTypeEnum(str, Enum):
    ENGINEERING = "engineering"
    COMMERCIAL = "commercial"
    KNOWLEDGE = "knowledge"
    QUALITY = "quality"
    ADMIN = "admin"
    PRODUCTION = "production"
    COSTING = "costing"
    GMAO = "gmao"
    RAG = "rag"
    # valores reales adicionales en dome_iam.permissions (2026-06-23)
    AUDIT = "audit"
    DOME = "dome"
    LOGISTICS = "logistics"
    MAINTENANCE = "maintenance"
    MASTERS = "masters"
    PROCUREMENT = "procurement"
    RRHH = "rrhh"
    STOCK = "stock"


class ActionTypeEnum(str, Enum):
    READ = "read"
    WRITE = "write"
    APPROVE = "approve"
    DELETE = "delete"
    EXECUTE = "execute"
    ADMIN = "admin"  # valor real adicional en dome_iam.permissions


# ============================================================================
# PERMISSION MODELS
# ============================================================================
class PermissionResponse(BaseModel):
    id: UUID
    permission_code: str
    description: str
    resource_type: ResourceTypeEnum
    action_type: ActionTypeEnum
    company_id: UUID
    is_active: bool

    model_config = ConfigDict(from_attributes=True)


class PermissionListResponse(BaseModel):
    total_permissions: int
    permissions: List[PermissionResponse]


# ============================================================================
# ROLE MODELS
# ============================================================================
class RoleResponse(BaseModel):
    id: UUID
    role_code: str
    role_name: str
    security_level: int = Field(ge=1, le=6, description="Security level 1-6")
    description: Optional[str]
    company_id: UUID
    is_active: bool
    created_at: datetime
    permission_count: Optional[int] = 0

    model_config = ConfigDict(from_attributes=True)


class RoleCreateRequest(BaseModel):
    role_code: str = Field(..., min_length=3, max_length=50)
    role_name: str = Field(..., min_length=3, max_length=100)
    security_level: int = Field(..., ge=1, le=6)
    description: Optional[str] = Field(None, max_length=500)
    permission_ids: Optional[List[UUID]] = Field(default_factory=list)


class RoleUpdateRequest(BaseModel):
    role_name: Optional[str] = Field(None, max_length=100)
    security_level: Optional[int] = Field(None, ge=1, le=6)
    description: Optional[str] = Field(None, max_length=500)
    permission_ids: Optional[List[UUID]] = None


class RoleListResponse(BaseModel):
    total_roles: int
    roles: List[RoleResponse]
    security_levels: dict = Field(default_factory=dict, description="Count of roles per security level")


# ============================================================================
# USER MODELS
# ============================================================================
class UserResponse(BaseModel):
    id: UUID
    email: EmailStr
    company_id: UUID
    security_level: int = Field(ge=0, le=6)
    is_active: bool
    created_at: datetime
    last_login: Optional[datetime] = None
    role_count: Optional[int] = 0

    model_config = ConfigDict(from_attributes=True)


class UserCreateRequest(BaseModel):
    email: EmailStr
    password: str = Field(..., min_length=12, description="Min 12 chars for security")
    security_level: Optional[int] = Field(0, ge=0, le=6)
    role_ids: Optional[List[UUID]] = Field(default_factory=list)


class UserUpdateRequest(BaseModel):
    email: Optional[EmailStr] = None
    security_level: Optional[int] = Field(None, ge=0, le=6)
    is_active: Optional[bool] = None


class UserDetailResponse(UserResponse):
    roles: List[RoleResponse] = Field(default_factory=list)
    permissions: List[PermissionResponse] = Field(default_factory=list)
    last_password_change: Optional[datetime] = None


class UserListResponse(BaseModel):
    total_users: int
    users: List[UserResponse]
    active_count: int
    inactive_count: int


# ============================================================================
# USER-ROLE ASSIGNMENT MODELS
# ============================================================================
class UserRoleAssignmentResponse(BaseModel):
    user_role_id: UUID
    user_id: UUID
    user_email: str
    role_id: UUID
    role_code: str
    role_name: str
    security_level: int
    assigned_at: datetime
    assigned_by: Optional[UUID]
    revoked_at: Optional[datetime] = None
    is_active: bool
    status: str = Field(description="ACTIVE or REVOKED")

    model_config = ConfigDict(from_attributes=True)


class AssignUserRoleRequest(BaseModel):
    user_id: UUID
    role_id: UUID
    reason: Optional[str] = Field(None, max_length=500)


class RevokeUserRoleRequest(BaseModel):
    user_id: UUID
    role_id: UUID
    revocation_reason: Optional[str] = Field(None, max_length=500)


class UserRoleListResponse(BaseModel):
    total_assignments: int
    active_assignments: int
    revoked_assignments: int
    assignments: List[UserRoleAssignmentResponse]


# ============================================================================
# USER ROLES EXPANDED VIEW MODELS
# ============================================================================
class UserRolesExpandedResponse(BaseModel):
    user_role_id: UUID
    user_id: UUID
    user_email: str
    role_id: UUID
    role_code: str
    role_name: str
    security_level: int
    permission_count: int
    assigned_at: datetime
    is_active: bool
    status: str

    model_config = ConfigDict(from_attributes=True)


class UserRolesExpandedListResponse(BaseModel):
    total: int
    rows: List[UserRolesExpandedResponse]


# ============================================================================
# USER EFFECTIVE PERMISSIONS VIEW MODELS
# ============================================================================
class UserEffectivePermissionResponse(BaseModel):
    user_id: UUID
    user_email: str
    permission_id: UUID
    permission_code: str
    description: str
    resource_type: ResourceTypeEnum
    action_type: ActionTypeEnum
    granted_by_roles: str = Field(description="Comma-separated role names")

    model_config = ConfigDict(from_attributes=True)


class UserEffectivePermissionsResponse(BaseModel):
    user_id: UUID
    user_email: str
    total_permissions: int
    permissions: List[UserEffectivePermissionResponse]


# ============================================================================
# PERMISSION CHECK MODELS
# ============================================================================
class PermissionCheckRequest(BaseModel):
    user_id: UUID
    permission_code: str


class PermissionCheckResponse(BaseModel):
    user_id: UUID
    permission_code: str
    has_permission: bool
    granted_by_roles: Optional[List[str]] = Field(default_factory=list)


# ============================================================================
# USER ROLE AUDIT MODELS
# ============================================================================
class UserRoleAuditResponse(BaseModel):
    audit_id: int
    user_id: UUID
    user_email: Optional[str]
    role_id: UUID
    role_name: Optional[str]
    action: RoleActionEnum
    executed_by: UUID
    executed_at: datetime
    reason: Optional[str]

    model_config = ConfigDict(from_attributes=True)


class UserRoleAuditListResponse(BaseModel):
    total_records: int
    records: List[UserRoleAuditResponse]


# ============================================================================
# RBAC STATISTICS MODELS
# ============================================================================
class RbacStatisticsResponse(BaseModel):
    company_id: UUID
    total_users: int
    active_users: int
    total_roles: int
    total_permissions: int
    avg_roles_per_user: float
    users_without_roles: int
    last_role_assignment: Optional[datetime]
    last_role_revocation: Optional[datetime]

    model_config = ConfigDict(from_attributes=True)
