"""
Base Pydantic Schemas — PaverBD Phase 0.2-0.3

Production-ready base schemas for consistent entity modeling across the application:
  - BaseMixin: id, created_at, updated_at, created_by
  - CompanyMixin: company_id with automatic RLS filtering
  - TimestampMixin: ISO 8601 timestamps
  - AuditMixin: audit trail fields

USAGE:
    from app.schemas.base_schemas import BaseMixin, CompanyMixin, TimestampMixin, AuditMixin
    from pydantic import BaseModel, Field

    class DieSchema(BaseMixin, CompanyMixin, AuditMixin):
        '''Engineering die with audit trail and company isolation.'''
        name: str = Field(..., min_length=1, max_length=255)
        position_code: str = Field(..., description="Die position code (VISI standard)")
        # ... other fields ...

CONSOLIDATION PATH:
  These schemas are designed to replace scattered Pydantic definitions
  across 13+ domain schemas (engineering.py, production.py, quality.py, etc.)
  Each field includes validation rules to prevent injection and ensure data integrity.
"""

from datetime import datetime
from typing import Optional, List
from uuid import UUID
from pydantic import BaseModel, Field, validator
import uuid


# ══════════════════════════════════════════════════════════════════════════════
# BASE MIXIN — Standard id + timestamp fields
# ══════════════════════════════════════════════════════════════════════════════

class BaseMixin(BaseModel):
    """
    Base mixin with universal identifier and lifecycle timestamps.

    Fields:
        id: UUID primary key (auto-generated if not provided)
        created_at: ISO 8601 timestamp of creation (auto)
        updated_at: ISO 8601 timestamp of last modification (auto)
        created_by: staff_id of creator (auto-injected from request)
    """

    id: Optional[str] = Field(
        default_factory=lambda: str(uuid.uuid4()),
        description="UUID primary key",
    )
    created_at: Optional[datetime] = Field(
        default=None,
        description="ISO 8601 creation timestamp (server-set)",
    )
    updated_at: Optional[datetime] = Field(
        default=None,
        description="ISO 8601 modification timestamp (server-set)",
    )
    created_by: Optional[str] = Field(
        default=None,
        description="staff_id of creator (server-set)",
    )

    @validator("id", pre=True, always=True)
    def validate_id(cls, v):
        """Ensures id is valid UUID or generates new one."""
        if v is None:
            return str(uuid.uuid4())
        if isinstance(v, UUID):
            return str(v)
        if isinstance(v, str):
            try:
                UUID(v)  # Validate UUID format
                return v
            except ValueError:
                raise ValueError(f"Invalid UUID format: {v}")
        return str(uuid.uuid4())

    class Config:
        from_attributes = True
        use_enum_values = True
        json_encoders = {
            datetime: lambda v: v.isoformat() if v else None,
            UUID: lambda v: str(v),
        }


# ══════════════════════════════════════════════════════════════════════════════
# COMPANY MIXIN — RLS enforcement via company_id
# ══════════════════════════════════════════════════════════════════════════════

class CompanyMixin(BaseModel):
    """
    Mixin enforcing Row-Level Security via company_id field.

    Fields:
        company_id: Integer company identifier (10, 20, 30, or 40)
                    Automatically filtered by RLS in database queries

    Security:
        - Users without SOVEREIGN level (5+) can only see/modify their own company_id
        - Database RLS policies and @rls_required decorator enforce isolation
        - Privilege escalation attempts are logged and rejected
    """

    company_id: Optional[int] = Field(
        default=None,
        ge=1,
        description="Company identifier (10=Grupo, 20=Paver, 30=Relem, 40=Fontime)",
    )

    @validator("company_id", pre=True)
    def validate_company_id(cls, v):
        """Ensures company_id is valid integer."""
        if v is None:
            return None
        try:
            company_id = int(v)
            if company_id < 1:
                raise ValueError("company_id must be positive")
            return company_id
        except (TypeError, ValueError):
            raise ValueError(f"Invalid company_id: {v}")

    class Config:
        from_attributes = True


# ══════════════════════════════════════════════════════════════════════════════
# TIMESTAMP MIXIN — Standardized datetime handling
# ══════════════════════════════════════════════════════════════════════════════

class TimestampMixin(BaseModel):
    """
    Mixin providing standardized timestamp fields for event tracking.

    Fields:
        created_at: ISO 8601 timestamp when record was created
        modified_at: ISO 8601 timestamp of last modification
        deleted_at: ISO 8601 timestamp of soft deletion (NULL if active)
    """

    created_at: Optional[datetime] = Field(
        default=None,
        description="ISO 8601 creation timestamp",
    )
    modified_at: Optional[datetime] = Field(
        default=None,
        description="ISO 8601 modification timestamp",
    )
    deleted_at: Optional[datetime] = Field(
        default=None,
        description="ISO 8601 soft deletion timestamp (NULL if active)",
    )

    @validator("created_at", "modified_at", "deleted_at", pre=True)
    def parse_datetime(cls, v):
        """Ensures datetime fields are valid ISO 8601 or datetime objects."""
        if v is None:
            return None
        if isinstance(v, datetime):
            return v
        if isinstance(v, str):
            try:
                return datetime.fromisoformat(v.replace("Z", "+00:00"))
            except ValueError:
                raise ValueError(f"Invalid ISO 8601 datetime: {v}")
        raise ValueError(f"Invalid datetime type: {type(v)}")

    class Config:
        json_encoders = {
            datetime: lambda v: v.isoformat() if v else None,
        }


# ══════════════════════════════════════════════════════════════════════════════
# AUDIT MIXIN — Comprehensive audit trail
# ══════════════════════════════════════════════════════════════════════════════

class AuditMixin(BaseModel):
    """
    Mixin for comprehensive audit trail tracking.

    Fields:
        created_by: staff_id of creator
        modified_by: staff_id of last modifier
        deleted_by: staff_id of person who deleted (soft delete)
        audit_notes: Free-form audit log notes
        version: Record version number (for optimistic locking)
    """

    created_by: Optional[str] = Field(
        default=None,
        max_length=36,
        description="staff_id of creator (UUID format)",
    )
    modified_by: Optional[str] = Field(
        default=None,
        max_length=36,
        description="staff_id of last modifier",
    )
    deleted_by: Optional[str] = Field(
        default=None,
        max_length=36,
        description="staff_id who performed soft deletion",
    )
    audit_notes: Optional[str] = Field(
        default=None,
        max_length=2000,
        description="Audit trail notes (changes, reasons, decisions)",
    )
    version: Optional[int] = Field(
        default=0,
        ge=0,
        description="Record version for optimistic locking",
    )

    @validator("created_by", "modified_by", "deleted_by")
    def validate_staff_id(cls, v):
        """Ensures staff_id is valid UUID format."""
        if v is None:
            return None
        if isinstance(v, str):
            try:
                UUID(v)
                return v
            except ValueError:
                raise ValueError(f"Invalid staff_id UUID: {v}")
        return str(v)

    class Config:
        from_attributes = True


# ══════════════════════════════════════════════════════════════════════════════
# COMBINED MIXINS — Common patterns
# ══════════════════════════════════════════════════════════════════════════════

class RLSEnabledBase(BaseMixin, CompanyMixin, TimestampMixin, AuditMixin):
    """
    Complete base schema combining all mixins for RLS-enabled entities.

    Used for tables that require:
      - ID + timestamps (BaseMixin)
      - Company isolation (CompanyMixin)
      - Audit trail (AuditMixin)
      - Standard datetime handling (TimestampMixin)

    USAGE:
        class DieResponse(RLSEnabledBase):
            '''Engineering die with full RLS + audit.'''
            position_code: str
            name: str
            # ... other fields ...
    """

    pass


# ══════════════════════════════════════════════════════════════════════════════
# COMMON RESPONSE TYPES — Used across all endpoints
# ══════════════════════════════════════════════════════════════════════════════

class APIErrorResponse(BaseModel):
    """Standard API error response."""

    success: bool = Field(default=False)
    error: str = Field(description="Error message")
    error_code: Optional[str] = Field(
        default=None,
        description="Structured error code (e.g., 'RLS_VIOLATION', 'NOT_FOUND')",
    )
    details: Optional[dict] = Field(
        default=None,
        description="Additional error details",
    )


class APISuccessResponse(BaseModel):
    """Standard API success response."""

    success: bool = Field(default=True)
    message: Optional[str] = Field(default=None)
    data: Optional[dict] = Field(default=None)


class PaginatedList(BaseModel):
    """Paginated response wrapper for lists."""

    items: List[dict] = Field(default_factory=list)
    total: int = Field(ge=0)
    page: int = Field(ge=1)
    page_size: int = Field(ge=1, le=100)
    total_pages: Optional[int] = Field(default=None)

    @validator("total_pages", pre=False, always=True)
    def calculate_total_pages(cls, v, values):
        """Auto-calculate total_pages from total and page_size."""
        if "total" in values and "page_size" in values:
            total = values["total"]
            page_size = values["page_size"]
            if page_size > 0:
                return (total + page_size - 1) // page_size
        return v


# ══════════════════════════════════════════════════════════════════════════════
# DOMAIN-SPECIFIC BASE CLASSES
# ══════════════════════════════════════════════════════════════════════════════

class MasterDataBase(RLSEnabledBase):
    """Base for master data entities (machines, dies, suppliers)."""

    code: str = Field(..., min_length=1, max_length=50, description="Master data code")
    name: str = Field(..., min_length=1, max_length=255, description="Master data name")
    is_active: bool = Field(default=True, description="Logical deletion flag")

    class Config:
        from_attributes = True


class TransactionBase(RLSEnabledBase):
    """Base for transactional entities (work orders, movements, inspections)."""

    transaction_date: datetime = Field(..., description="Date of transaction")
    status: str = Field(
        default="pending",
        description="Transaction status (pending, processing, completed, failed)",
    )
    reference: Optional[str] = Field(
        default=None,
        max_length=100,
        description="External reference number",
    )

    class Config:
        from_attributes = True


class AuditableBase(RLSEnabledBase):
    """Base for entities requiring comprehensive audit trail."""

    is_locked: bool = Field(default=False, description="Prevent further modifications")
    reviewed_by: Optional[str] = Field(default=None, max_length=36)
    reviewed_at: Optional[datetime] = Field(default=None)

    class Config:
        from_attributes = True
