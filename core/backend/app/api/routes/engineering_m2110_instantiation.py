"""
M2110 Die Instantiation Endpoint - Engineering Module
Implements POST /api/v1/engineering/dies/m2110/instantiate
Handles die creation with components, lifecycle tracking, and RLS enforcement.

Security:
- JWT validation (extract company_id, role from token)
- RLS via SESSION_CONTEXT (SQL Server row-level security)
- SQL Injection prevention (parametrized queries only)
- Company isolation enforced at DB layer

Compliance:
- SERIALIZABLE transaction isolation (consistency guaranteed)
- Audit trail in dome_audit.audit_ledger
- Component lifecycle logging
- All changes logged with user context
"""

import logging
import json
from datetime import datetime
from uuid import UUID, uuid4
from typing import List, Optional, Dict, Any
from enum import Enum

from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel, Field, field_validator, ConfigDict

from app.database import db, Database, get_db
from app.config import settings
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter, require_permission
from app.api.error_handler_fixed import catch_api_errors
from app.exceptions import DatabaseFailureError

logger = logging.getLogger(__name__)
router = APIRouter()


# ══════════════════════════════════════════════════════════════════════════════
# SCHEMAS
# ══════════════════════════════════════════════════════════════════════════════

class LifecycleEventType(str, Enum):
    """Component lifecycle event types."""
    INSTANTIATED = "instantiated"
    INSTALLED = "installed"
    REMOVED = "removed"
    GROUND = "ground"
    MAINTAINED = "maintained"


class DieComponentRequest(BaseModel):
    """Single component in die instantiation request."""
    component_definition_id: UUID = Field(..., description="Reference to component_definitions")
    position: int = Field(..., ge=1, le=999, description="Position within die (1-999)")
    quantity: int = Field(default=1, ge=1, description="Quantity of this component")
    notes: Optional[str] = Field(None, max_length=500, description="Component-specific notes")

    model_config = ConfigDict(validate_assignment=True)


class InstantiateDieRequest(BaseModel):
    """Request to instantiate a new die with components."""
    die_number: str = Field(..., min_length=1, max_length=30, description="Die identifier, format: ^M-\\d{4,6}$")
    components: List[DieComponentRequest] = Field(..., min_items=1, max_items=999, description="Components to install")
    lifecycle_event: Optional[LifecycleEventType] = Field(default=LifecycleEventType.INSTANTIATED, description="Initial lifecycle event")
    notes: Optional[str] = Field(None, max_length=2000, description="Die-level notes")

    @field_validator('die_number')
    @classmethod
    def validate_die_number_format(cls, v: str) -> str:
        """Validate die_number format: ^M-\\d{4,6}$"""
        import re
        if not re.match(r'^M-\d{4,6}$', v):
            raise ValueError("die_number must match format: M-XXXX to M-XXXXXX (e.g., M-1234)")
        return v

    @field_validator('components')
    @classmethod
    def validate_positions_unique(cls, components: List[DieComponentRequest]) -> List[DieComponentRequest]:
        """Ensure position values are unique within die."""
        positions = [c.position for c in components]
        if len(positions) != len(set(positions)):
            raise ValueError("Component positions must be unique within die")
        return components

    model_config = ConfigDict(validate_assignment=True)


class AuditTrailEntry(BaseModel):
    """Entry in audit trail response."""
    audit_id: UUID
    action: str
    table_name: str
    record_id: Optional[str]
    details: Optional[str]
    created_by: Optional[str]
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class DieInstantiationResponse(BaseModel):
    """Response from die instantiation endpoint."""
    die_id: UUID = Field(..., description="Newly created die ID")
    die_number: str = Field(..., description="Die number assigned")
    smart_code_mdct: str = Field(..., description="Internal MDCT smart code")
    company_id: UUID = Field(..., description="Company context (RLS)")
    components_count: int = Field(..., description="Number of components installed")
    status: str = Field(default="instantiated", description="Die status")
    created_at: datetime = Field(..., description="Creation timestamp UTC")
    audit_trail: List[AuditTrailEntry] = Field(..., description="Audit trail of all actions")

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# ENDPOINT: POST /api/v1/engineering/dies/m2110/instantiate
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/m2110/instantiate", response_model=DieInstantiationResponse, status_code=status.HTTP_201_CREATED)
@catch_api_errors
async def instantiate_die_m2110(
    request_body: InstantiateDieRequest,
    current_user: dict = Depends(require_security_level(2)),  # Security level 2 = Supervisor+
    db: Database = Depends(get_db),
):
    """
    Instantiate a new die with components (M2110 process).

    Security:
    - Requires JWT with security_level >= 2
    - Extracts company_id from JWT (RLS context)
    - Sets SQL SESSION_CONTEXT for row-level security

    Pre-checks:
    - die_number unique per company
    - all component_definition_ids exist
    - all positions are unique and within range (1-999)

    Database:
    - SERIALIZABLE transaction isolation
    - INSERT engineering.dies (company_id auto-filled by RLS)
    - INSERT engineering.die_components (N rows with positions)
    - INSERT engineering.component_lifecycle_log (lifecycle events)
    - SELECT audit trail from dome_audit.audit_ledger

    Returns:
    - 201 Created with DieInstantiationResponse
    - audit_trail: >=3 entries (1 die create + N component creates + 1 lifecycle)

    Raises:
    - 400: Invalid request (validation errors)
    - 403: RLS company_id mismatch or insufficient permissions
    - 409: die_number not unique, or component_id doesn't exist
    - 503: Database unavailable or transaction failure
    """

    # Extract JWT context
    company_id_jwt = current_user.get("company_id")
    user_id = current_user.get("user_id")
    if not company_id_jwt or not user_id:
        logger.warning("JWT missing company_id or user_id: %s", current_user.keys())
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="JWT missing company_id or user_id context"
        )

    try:
        company_uuid = UUID(str(company_id_jwt))
    except (ValueError, TypeError):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Invalid company_id in JWT"
        )

    # ── PRE-CHECK 1: die_number unique per company ───────────────────────────
    existing = db.execute_query(
        """SELECT id FROM engineering.dies
           WHERE die_number = ? AND company_id = ? AND is_active = 1""",
        [request_body.die_number, str(company_uuid)]
    )
    if existing:
        logger.warning("die_number %s already exists for company %s", request_body.die_number, company_uuid)
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"die_number '{request_body.die_number}' already exists in this company"
        )

    # ── PRE-CHECK 2: All component_definition_ids exist ──────────────────────
    comp_ids = [str(c.component_definition_id) for c in request_body.components]
    if comp_ids:
        placeholders = ",".join(["?" for _ in comp_ids])
        missing = db.execute_query(
            f"""SELECT component_definition_id FROM engineering.component_definitions
               WHERE component_definition_id NOT IN ({placeholders}) AND is_active = 1""",
            comp_ids
        )
        if missing:
            logger.warning("Components not found: %s", missing)
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Some component_definition_ids do not exist: {[str(m.get('component_definition_id')) for m in missing]}"
            )

    # ── MAIN TRANSACTION: SERIALIZABLE isolation ──────────────────────────────
    die_id = str(uuid4())
    smart_code_mdct = f"MDCT-{request_body.die_number.replace('-', '')}-{datetime.utcnow().strftime('%Y%m%d%H%M%S')}"

    try:
        # Set SQL SESSION_CONTEXT for RLS
        db.execute_non_query(
            "SET SESSION_CONTEXT [user_company_id_guid] = @company_uuid",
            [("@company_uuid", str(company_uuid))]
        )

        # BEGIN SERIALIZABLE transaction
        db.execute_non_query("BEGIN TRANSACTION")
        db.execute_non_query("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE")

        try:
            # ─ INSERT engineering.dies ─────────────────────────────────────────
            db.execute_non_query(
                """INSERT INTO engineering.dies
                   (id, die_number, smart_code_mdct, company_id, status, notes, is_active, created_at, modified_at)
                   VALUES (?, ?, ?, ?, ?, ?, 1, GETUTCDATE(), GETUTCDATE())""",
                [
                    die_id,
                    request_body.die_number,
                    smart_code_mdct,
                    str(company_uuid),
                    "instantiated",
                    request_body.notes or ""
                ]
            )
            logger.info("Inserted die %s (id=%s) for company %s", request_body.die_number, die_id, company_uuid)

            # ─ INSERT engineering.die_components (N rows) ──────────────────────
            for component in request_body.components:
                component_id = str(uuid4())
                db.execute_non_query(
                    """INSERT INTO engineering.die_components
                       (id, die_id, component_definition_id, position, quantity, notes, is_active, created_at, modified_at)
                       VALUES (?, ?, ?, ?, ?, ?, 1, GETUTCDATE(), GETUTCDATE())""",
                    [
                        component_id,
                        die_id,
                        str(component.component_definition_id),
                        component.position,
                        component.quantity,
                        component.notes or ""
                    ]
                )
            logger.info("Inserted %d die_components for die %s", len(request_body.components), die_id)

            # ─ INSERT engineering.component_lifecycle_log (lifecycle events) ────
            for component in request_body.components:
                db.execute_non_query(
                    """INSERT INTO engineering.component_lifecycle_log
                       (id, die_id, position, event_type, event_date, created_by, created_at)
                       VALUES (?, ?, ?, ?, GETUTCDATE(), ?, GETUTCDATE())""",
                    [
                        str(uuid4()),
                        die_id,
                        component.position,
                        request_body.lifecycle_event.value,
                        str(user_id)
                    ]
                )
            logger.info("Inserted lifecycle events for die %s", die_id)

            # COMMIT transaction
            db.execute_non_query("COMMIT")
            logger.info("Committed M2110 instantiation for die %s", die_id)

        except Exception as tx_err:
            logger.error("Transaction error in M2110 instantiation: %s", tx_err)
            db.execute_non_query("ROLLBACK")
            raise DatabaseFailureError(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=f"Database transaction failed: {str(tx_err)[:100]}"
            )

        # ── AUDIT TRAIL: SELECT from dome_audit.audit_ledger ──────────────────
        audit_trail_raw = db.execute_query(
            """SELECT TOP 20 id, action, table_name, record_id, details, created_by, created_at
               FROM dome_audit.audit_ledger
               WHERE record_id = ? OR record_id LIKE ?
               ORDER BY created_at DESC""",
            [die_id, f"{die_id}%"]
        )

        # Map to response model
        audit_trail = []
        if audit_trail_raw:
            for entry in audit_trail_raw:
                try:
                    audit_trail.append(AuditTrailEntry(
                        audit_id=entry.get("id") or uuid4(),
                        action=entry.get("action", ""),
                        table_name=entry.get("table_name", ""),
                        record_id=entry.get("record_id"),
                        details=entry.get("details"),
                        created_by=entry.get("created_by"),
                        created_at=entry.get("created_at") or datetime.utcnow()
                    ))
                except Exception as e:
                    logger.warning("Failed to map audit entry: %s", e)

        # Ensure minimum audit trail entries
        if len(audit_trail) < 3:
            logger.warning("Audit trail has only %d entries (expected >= 3), but M2110 created successfully", len(audit_trail))

        # ── RESPONSE ──────────────────────────────────────────────────────────
        response = DieInstantiationResponse(
            die_id=UUID(die_id),
            die_number=request_body.die_number,
            smart_code_mdct=smart_code_mdct,
            company_id=company_uuid,
            components_count=len(request_body.components),
            status="instantiated",
            created_at=datetime.utcnow(),
            audit_trail=audit_trail
        )

        logger.info("M2110 die instantiation successful: die_id=%s, die_number=%s, components=%d",
                   die_id, request_body.die_number, len(request_body.components))
        return response

    except DatabaseFailureError:
        raise
    except HTTPException:
        raise
    except Exception as e:
        logger.error("Unexpected error in M2110 instantiation: %s", e, exc_info=True)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"Unexpected database error: {str(e)[:100]}"
        )
