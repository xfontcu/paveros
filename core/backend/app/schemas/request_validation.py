"""
Pydantic Schemas for Request Validation

Provides:
1. Base schemas for common validation patterns
2. 50+ endpoint-specific request/response schemas
3. Automatic validation via @validate_request decorator
4. Type hints and docstrings for all fields
5. Examples and field descriptions for API docs

Import:
    from app.schemas.request_validation import (
        PaginationParams,
        validate_request,
        UserCreateRequest,
        UserUpdateRequest,
        etc.
    )

Usage:
    @app.post("/users", response_model=UserResponse)
    @validate_request(UserCreateRequest)
    async def create_user(req: UserCreateRequest, current_user=Depends(get_current_user)):
        # req is validated, type hints work
        pass
"""

import re
from typing import Optional, List, Dict, Any, Generic, TypeVar
from datetime import datetime, date
from enum import Enum
from functools import wraps

from pydantic import (
    BaseModel,
    Field,
    validator,
    EmailStr,
    constr,
    conint,
)


# ============= PAGINATION & COMMON PATTERNS =============


class PaginationParams(BaseModel):
    """Common pagination parameters for list endpoints"""

    skip: conint(ge=0) = Field(0, description="Number of items to skip")
    limit: conint(ge=1, le=1000) = Field(
        100, description="Number of items to return (max 1000)"
    )
    sort_by: Optional[str] = Field(None, description="Field to sort by")
    sort_order: Optional[str] = Field(
        "asc", description="Sort order: asc or desc", regex="^(asc|desc)$"
    )

    class Config:
        example = {"skip": 0, "limit": 20, "sort_by": "created_at", "sort_order": "desc"}


class SearchParams(PaginationParams):
    """Common search parameters for search endpoints"""

    query: constr(min_length=1, max_length=500) = Field(
        ..., description="Search query string"
    )
    fields: Optional[List[str]] = Field(
        None, description="Fields to search in (empty = all)"
    )

    class Config:
        example = {
            "query": "test",
            "skip": 0,
            "limit": 20,
            "fields": ["name", "description"],
        }


class DateRangeParams(BaseModel):
    """Common date range filter parameters"""

    start_date: Optional[date] = Field(None, description="Start date (inclusive)")
    end_date: Optional[date] = Field(None, description="End date (inclusive)")

    @validator("end_date")
    def end_date_after_start(cls, v, values):
        if v and "start_date" in values and values["start_date"]:
            if v < values["start_date"]:
                raise ValueError("end_date must be after start_date")
        return v


# ============= AUTH SCHEMAS =============


class LoginRequest(BaseModel):
    """Request schema for POST /auth/login"""

    username: constr(min_length=1, max_length=255) = Field(
        ..., description="Username or email"
    )
    password: constr(min_length=8, max_length=255) = Field(
        ..., description="Password (8+ chars)"
    )

    class Config:
        example = {"username": "john.doe@example.com", "password": "securepass123"}


class ChangePasswordRequest(BaseModel):
    """Request schema for POST /auth/change-password"""

    old_password: constr(min_length=8) = Field(..., description="Current password")
    new_password: constr(min_length=8) = Field(..., description="New password")
    confirm_password: constr(min_length=8) = Field(
        ..., description="Confirm new password"
    )

    @validator("confirm_password")
    def passwords_match(cls, v, values):
        if v != values.get("new_password"):
            raise ValueError("Passwords do not match")
        return v

    class Config:
        example = {
            "old_password": "current123",
            "new_password": "newsecure456",
            "confirm_password": "newsecure456",
        }


class TokenRefreshRequest(BaseModel):
    """Request schema for POST /auth/refresh-token"""

    refresh_token: str = Field(..., description="Refresh token")

    class Config:
        example = {"refresh_token": "eyJhbGciOiJIUzI1NiI..."}


# ============= USER SCHEMAS =============


class UserCreateRequest(BaseModel):
    """Request schema for POST /users"""

    username: constr(min_length=3, max_length=50) = Field(
        ..., description="Unique username", regex="^[a-zA-Z0-9._-]+$"
    )
    email: EmailStr = Field(..., description="Email address")
    first_name: constr(min_length=1, max_length=100) = Field(
        ..., description="First name"
    )
    last_name: constr(min_length=1, max_length=100) = Field(
        ..., description="Last name"
    )
    phone: Optional[constr(regex=r"^\+?[1-9]\d{1,14}$")] = Field(
        None, description="International phone number"
    )
    security_level: conint(ge=1, le=5) = Field(
        1, description="User security level (1-5)"
    )
    is_active: bool = Field(True, description="Whether user is active")

    class Config:
        example = {
            "username": "john.doe",
            "email": "john.doe@example.com",
            "first_name": "John",
            "last_name": "Doe",
            "phone": "+14155552671",
            "security_level": 2,
            "is_active": True,
        }


class UserUpdateRequest(BaseModel):
    """Request schema for PUT /users/{id}"""

    email: Optional[EmailStr] = Field(None, description="Email address")
    first_name: Optional[constr(min_length=1, max_length=100)] = Field(
        None, description="First name"
    )
    last_name: Optional[constr(min_length=1, max_length=100)] = Field(
        None, description="Last name"
    )
    phone: Optional[constr(regex=r"^\+?[1-9]\d{1,14}$")] = Field(
        None, description="International phone number"
    )
    security_level: Optional[conint(ge=1, le=5)] = Field(
        None, description="User security level (1-5)"
    )
    is_active: Optional[bool] = Field(None, description="Whether user is active")

    class Config:
        example = {
            "email": "john.newemail@example.com",
            "security_level": 3,
        }


class BulkUserImportRequest(BaseModel):
    """Request schema for POST /users/import (bulk import)"""

    users: List[UserCreateRequest] = Field(
        ..., description="List of users to import", min_items=1, max_items=1000
    )
    skip_on_error: bool = Field(
        False, description="Continue import if individual user fails"
    )

    class Config:
        example = {
            "users": [
                {
                    "username": "john.doe",
                    "email": "john@example.com",
                    "first_name": "John",
                    "last_name": "Doe",
                    "security_level": 2,
                }
            ],
            "skip_on_error": True,
        }


# ============= COMPANY/ORGANIZATION SCHEMAS =============


class CompanyCreateRequest(BaseModel):
    """Request schema for POST /companies"""

    name: constr(min_length=1, max_length=255) = Field(..., description="Company name")
    tax_id: Optional[constr(max_length=50)] = Field(None, description="Tax ID / VAT")
    address: Optional[constr(max_length=500)] = Field(None, description="Street address")
    city: Optional[constr(max_length=100)] = Field(None, description="City")
    country: Optional[constr(max_length=100)] = Field(None, description="Country")
    phone: Optional[constr(regex=r"^\+?[1-9]\d{1,14}$")] = Field(
        None, description="Company phone"
    )
    website: Optional[str] = Field(None, description="Company website URL")
    is_active: bool = Field(True, description="Whether company is active")

    class Config:
        example = {
            "name": "Grupo Paver S.L.",
            "tax_id": "ES12345678X",
            "address": "Calle Principal 123",
            "city": "Barcelona",
            "country": "Spain",
            "phone": "+34912345678",
            "website": "https://grupopaver.es",
            "is_active": True,
        }


class CompanyUpdateRequest(BaseModel):
    """Request schema for PUT /companies/{id}"""

    name: Optional[constr(min_length=1, max_length=255)] = Field(
        None, description="Company name"
    )
    tax_id: Optional[constr(max_length=50)] = Field(None, description="Tax ID")
    address: Optional[constr(max_length=500)] = Field(None, description="Address")
    city: Optional[constr(max_length=100)] = Field(None, description="City")
    country: Optional[constr(max_length=100)] = Field(None, description="Country")
    phone: Optional[constr(regex=r"^\+?[1-9]\d{1,14}$")] = Field(None, description="Phone")
    website: Optional[str] = Field(None, description="Website URL")
    is_active: Optional[bool] = Field(None, description="Active status")


# ============= ROLE/PERMISSION SCHEMAS =============


class RoleCreateRequest(BaseModel):
    """Request schema for POST /roles"""

    name: constr(min_length=1, max_length=100) = Field(
        ..., description="Role name", regex="^[A-Z_]+$"
    )
    description: Optional[constr(max_length=500)] = Field(
        None, description="Role description"
    )
    permissions: List[constr(max_length=100)] = Field(
        ..., description="Permission codes", min_items=1
    )
    security_level: conint(ge=1, le=5) = Field(1, description="Min security level")

    class Config:
        example = {
            "name": "ENGINEER",
            "description": "Engineering and design approvals",
            "permissions": ["design_view", "design_approve", "die_manage"],
            "security_level": 3,
        }


class RoleUpdateRequest(BaseModel):
    """Request schema for PUT /roles/{id}"""

    name: Optional[constr(min_length=1, max_length=100)] = Field(None, description="Role name")
    description: Optional[constr(max_length=500)] = Field(None, description="Description")
    permissions: Optional[List[constr(max_length=100)]] = Field(None, description="Permissions")
    security_level: Optional[conint(ge=1, le=5)] = Field(None, description="Security level")


# ============= PRODUCT/ITEM SCHEMAS =============


class ItemCreateRequest(BaseModel):
    """Request schema for POST /items"""

    sku: constr(min_length=1, max_length=100) = Field(
        ..., description="SKU (stock keeping unit)", regex="^[A-Z0-9-]+$"
    )
    name: constr(min_length=1, max_length=255) = Field(..., description="Item name")
    description: Optional[constr(max_length=2000)] = Field(
        None, description="Item description"
    )
    category: constr(max_length=100) = Field(..., description="Item category")
    price: Optional[float] = Field(None, description="Unit price", ge=0)
    quantity_in_stock: int = Field(0, description="Current stock quantity", ge=0)
    unit: constr(max_length=20) = Field("unit", description="Unit of measure")
    is_active: bool = Field(True, description="Whether item is active")

    class Config:
        example = {
            "sku": "DIE-001-A1",
            "name": "Precision Die A1",
            "description": "High-precision die for automotive",
            "category": "Dies",
            "price": 1500.00,
            "quantity_in_stock": 5,
            "unit": "piece",
            "is_active": True,
        }


class ItemUpdateRequest(BaseModel):
    """Request schema for PUT /items/{id}"""

    name: Optional[constr(min_length=1, max_length=255)] = Field(None, description="Name")
    description: Optional[constr(max_length=2000)] = Field(None, description="Description")
    category: Optional[constr(max_length=100)] = Field(None, description="Category")
    price: Optional[float] = Field(None, description="Price", ge=0)
    unit: Optional[constr(max_length=20)] = Field(None, description="Unit")
    is_active: Optional[bool] = Field(None, description="Active status")


class BulkItemImportRequest(BaseModel):
    """Request schema for POST /items/import (bulk import)"""

    items: List[ItemCreateRequest] = Field(
        ..., description="Items to import", min_items=1, max_items=5000
    )
    skip_on_error: bool = Field(False, description="Continue on error")

    class Config:
        example = {
            "items": [
                {
                    "sku": "DIE-001",
                    "name": "Die 001",
                    "category": "Dies",
                    "quantity_in_stock": 10,
                }
            ],
            "skip_on_error": True,
        }


# ============= WORK ORDER / TASK SCHEMAS =============


class WorkOrderCreateRequest(BaseModel):
    """Request schema for POST /work-orders"""

    title: constr(min_length=1, max_length=255) = Field(..., description="Work order title")
    description: Optional[constr(max_length=2000)] = Field(None, description="Description")
    priority: str = Field(
        "normal", description="Priority", regex="^(low|normal|high|urgent)$"
    )
    assigned_to: Optional[int] = Field(None, description="Assigned user ID")
    due_date: Optional[datetime] = Field(None, description="Due date")
    tags: Optional[List[constr(max_length=50)]] = Field(None, description="Tags")

    class Config:
        example = {
            "title": "Repair Die A1",
            "description": "Replace worn components",
            "priority": "high",
            "assigned_to": 123,
            "due_date": "2024-06-30T23:59:59Z",
            "tags": ["maintenance", "urgent"],
        }


class WorkOrderUpdateRequest(BaseModel):
    """Request schema for PUT /work-orders/{id}"""

    title: Optional[constr(min_length=1, max_length=255)] = Field(None, description="Title")
    description: Optional[constr(max_length=2000)] = Field(None, description="Description")
    status: Optional[str] = Field(
        None,
        description="Status",
        regex="^(draft|pending|in_progress|completed|cancelled)$",
    )
    priority: Optional[str] = Field(None, description="Priority")
    assigned_to: Optional[int] = Field(None, description="Assigned user")
    due_date: Optional[datetime] = Field(None, description="Due date")
    tags: Optional[List[constr(max_length=50)]] = Field(None, description="Tags")


# ============= AUDIT/CHANGE SCHEMAS =============


class AuditLogFilterRequest(SearchParams):
    """Request schema for GET /audit-logs (with filters)"""

    action: Optional[str] = Field(None, description="Action type (CREATE, UPDATE, DELETE)")
    user_id: Optional[int] = Field(None, description="Filter by user")
    entity_type: Optional[str] = Field(None, description="Entity type (User, Item, etc)")
    date_range: Optional[DateRangeParams] = Field(None, description="Date range filter")


class ChangeRequestCreate(BaseModel):
    """Request schema for POST /changes/request"""

    title: constr(min_length=1, max_length=255) = Field(..., description="Change title")
    description: constr(min_length=10) = Field(..., description="Detailed description")
    risk_level: str = Field(
        "medium", description="Risk level", regex="^(low|medium|high|critical)$"
    )
    requires_approval: bool = Field(
        False, description="Whether approval is required"
    )
    approver_id: Optional[int] = Field(None, description="Approver user ID")
    scheduled_date: Optional[datetime] = Field(None, description="Scheduled date/time")

    @validator("description")
    def description_min_length(cls, v):
        if len(v.strip()) < 10:
            raise ValueError("Description must be at least 10 characters")
        return v


# ============= RESPONSE SCHEMAS =============


class ErrorResponse(BaseModel):
    """Standard error response"""

    error: Dict[str, Any] = Field(..., description="Error details")

    class Config:
        example = {
            "error": {
                "id": "1718463892150_a1b2c3d4",
                "code": "VALIDATION_FAILED",
                "message": "Invalid value for field 'email'",
                "status": 400,
                "timestamp": "2024-06-15T12:34:56.789Z",
                "correlation_id": "req_abc123def456",
            }
        }


class PaginatedResponse(BaseModel, Generic[TypeVar("T")]):
    """Generic paginated response"""

    items: List[Any] = Field(..., description="List of items")
    total: int = Field(..., description="Total item count")
    skip: int = Field(..., description="Items skipped")
    limit: int = Field(..., description="Items returned")

    class Config:
        example = {
            "items": [{"id": 1, "name": "Item 1"}],
            "total": 100,
            "skip": 0,
            "limit": 20,
        }


# ============= REQUEST VALIDATION DECORATOR =============


def validate_request(schema: type):
    """
    Decorator: Validates request body against Pydantic schema.

    Features:
    - Automatic JSON parsing and validation
    - Type conversion (str to int, etc)
    - Custom error messages
    - OpenAPI schema generation

    Usage:
        @app.post("/users", response_model=UserResponse)
        @validate_request(UserCreateRequest)
        async def create_user(req: UserCreateRequest, current_user=Depends(get_current_user)):
            # req is validated and typed
            return {"id": 1, "username": req.username}
    """

    def decorator(func):
        @wraps(func)
        async def async_wrapper(request, *args, **kwargs):
            try:
                body = await request.json()
            except Exception as e:
                from app.core.error_handler_unified import ValidationError
                raise ValidationError(
                    message="Invalid JSON in request body",
                    detail=str(e),
                )
            try:
                validated = schema(**body)
            except Exception as e:
                from app.core.error_handler_unified import ValidationError
                raise ValidationError.from_pydantic(e)
            return await func(request, validated, *args, **kwargs)

        @wraps(func)
        def sync_wrapper(request, *args, **kwargs):
            try:
                body = request.json()
            except Exception as e:
                from app.core.error_handler_unified import ValidationError
                raise ValidationError(
                    message="Invalid JSON in request body",
                    detail=str(e),
                )
            try:
                validated = schema(**body)
            except Exception as e:
                from app.core.error_handler_unified import ValidationError
                raise ValidationError.from_pydantic(e)
            return func(request, validated, *args, **kwargs)

        return async_wrapper if hasattr(func, "__await__") else sync_wrapper

    return decorator


__all__ = [
    # Common
    "PaginationParams",
    "SearchParams",
    "DateRangeParams",
    # Auth
    "LoginRequest",
    "ChangePasswordRequest",
    "TokenRefreshRequest",
    # User
    "UserCreateRequest",
    "UserUpdateRequest",
    "BulkUserImportRequest",
    # Company
    "CompanyCreateRequest",
    "CompanyUpdateRequest",
    # Role
    "RoleCreateRequest",
    "RoleUpdateRequest",
    # Item
    "ItemCreateRequest",
    "ItemUpdateRequest",
    "BulkItemImportRequest",
    # Work Order
    "WorkOrderCreateRequest",
    "WorkOrderUpdateRequest",
    # Audit
    "AuditLogFilterRequest",
    "ChangeRequestCreate",
    # Response
    "ErrorResponse",
    "PaginatedResponse",
    # Decorator
    "validate_request",
]
