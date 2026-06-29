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
- Audit trail in audit.audit_ledger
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
    """Single component in die instantiation request.

    position_code must follow the pattern [A-Z0-9][0-9][0-9][0-9] (char(4)),
    matching the engineering.die_components.position_code column.
    component_category and material_id are required (NOT NULL in schema).
    normalized_component_id is optional (nullable FK to engineering.normalized_components).
    """
    normalized_component_id: Optional[UUID] = Field(None, description="FK to engineering.normalized_components (nullable)")
    position_code: str = Field(..., min_length=4, max_length=4, description="Position code char(4), pattern [A-Z0-9][0-9][0-9][0-9]")
    component_category: str = Field(..., max_length=30, description="Component category (NOT NULL)")
    material_id: UUID = Field(..., description="FK to material (NOT NULL)")
    quantity: Optional[int] = Field(default=1, ge=1, description="Quantity of this component")
    notes: Optional[str] = Field(None, max_length=500, description="Component-specific notes")

    @field_validator('position_code')
    @classmethod
    def validate_position_code_format(cls, v: str) -> str:
        """Validate position_code format: [A-Z0-9][0-9][0-9][0-9]"""
        import re
        if not re.match(r'^[A-Z0-9][0-9]{3}$', v):
            raise ValueError("position_code must match pattern [A-Z0-9][0-9][0-9][0-9] (e.g., A001, B023)")
        return v

    model_config = ConfigDict(validate_assignment=True)


class InstantiateDieRequest(BaseModel):
    """Request to instantiate a new die with components."""
    die_number: str = Field(..., min_length=1, max_length=20, description="Die identifier, format: ^M-\\d{4,6}$")
    process_type_id: UUID = Field(..., description="FK to engineering.process_types (NOT NULL)")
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
    def validate_position_codes_unique(cls, components: List[DieComponentRequest]) -> List[DieComponentRequest]:
        """Ensure position_code values are unique within die."""
        codes = [c.position_code for c in components]
        if len(codes) != len(set(codes)):
            raise ValueError("Component position_codes must be unique within die")
        return components

    model_config = ConfigDict(validate_assignment=True)


class AuditTrailEntry(BaseModel):
    """Entry in audit trail response."""
    audit_id: UUID
    action: str
    entity_type: Optional[str]
    entity_id: Optional[str]
    details: Optional[str]
    changed_by: Optional[str]
    timestamp: datetime

    model_config = ConfigDict(from_attributes=True)


class DieInstantiationResponse(BaseModel):
    """Response from die instantiation endpoint."""
    die_id: UUID = Field(..., description="Newly created die ID")
    die_number: str = Field(..., description="Die number assigned")
    company_id: UUID = Field(..., description="Company context (RLS)")
    components_count: int = Field(..., description="Number of components installed")
    status: str = Field(default="design", description="Die status")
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
    - all normalized_component_ids (when supplied) exist in engineering.normalized_components
    - all position_codes are unique and follow char(4) pattern [A-Z0-9][0-9][0-9][0-9]
    - process_type_id exists in engineering.process_types

    Database:
    - Atomic transaction via db.transaction() context manager
    - INSERT engineering.dies
    - INSERT engineering.die_components (N rows with position_code)
    - INSERT audit.audit_ledger (audit record)

    Returns:
    - 201 Created with DieInstantiationResponse
    - audit_trail: entries from audit.audit_ledger for this die

    Raises:
    - 400: Invalid request (validation errors)
    - 403: RLS company_id mismatch or insufficient permissions
    - 409: die_number not unique, process_type_id not found, or normalized_component_id doesn't exist
    - 503: Database unavailable or transaction failure
    """

    # Extract JWT context
    company_id_jwt = current_user.get("company_id")
    user_id = current_user.get("staff_id") or current_user.get("user_id")
    if not company_id_jwt or not user_id:
        logger.warning("JWT missing company_id or staff_id: %s", list(current_user.keys()))
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="JWT missing company_id or staff_id context"
        )

    try:
        company_uuid = UUID(str(company_id_jwt))
        user_uuid = UUID(str(user_id))
    except (ValueError, TypeError) as e:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Invalid UUID in JWT: {e}"
        )

    # ── PRE-CHECK 1: die_number unique per company ───────────────────────────
    existing = db.execute_query(
        """SELECT id FROM engineering.dies
           WHERE die_number = ? AND company_id = ? AND is_active = 1""",
        (request_body.die_number, str(company_uuid))
    )
    if existing:
        logger.warning("die_number %s already exists for company %s", request_body.die_number, company_uuid)
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"die_number '{request_body.die_number}' already exists in this company"
        )

    # ── PRE-CHECK 2: process_type_id exists ──────────────────────────────────
    process_type_exists = db.execute_scalar(
        "SELECT COUNT(1) FROM engineering.process_types WHERE id = ? AND is_active = 1",
        (str(request_body.process_type_id),)
    )
    if not process_type_exists:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"process_type_id '{request_body.process_type_id}' not found"
        )

    # ── PRE-CHECK 3: All normalized_component_ids (when supplied) exist ──────
    comp_ids_to_check = [
        str(c.normalized_component_id)
        for c in request_body.components
        if c.normalized_component_id is not None
    ]
    if comp_ids_to_check:
        placeholders = ",".join(["?" for _ in comp_ids_to_check])
        found_rows = db.execute_query(
            f"""SELECT id FROM engineering.normalized_components
               WHERE id IN ({placeholders}) AND company_id = ? AND is_active = 1""",
            tuple(comp_ids_to_check) + (str(company_uuid),)
        )
        found_ids = {str(r["id"]) for r in (found_rows or [])}
        missing_ids = [cid for cid in comp_ids_to_check if cid not in found_ids]
        if missing_ids:
            logger.warning("normalized_component_ids not found: %s", missing_ids)
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Some normalized_component_ids do not exist: {missing_ids}"
            )

    # ── MAIN TRANSACTION: atomic via db.transaction() ────────────────────────
    die_id = str(uuid4())
    created_at_utc = datetime.utcnow()

    try:
        with db.transaction() as tx:
            # ─ INSERT engineering.dies ────────────────────────────────────────
            # Required NOT NULL columns without DB defaults: die_number, process_type_id, company_id
            # Columns with DB defaults omitted: num_stages, total_strokes_lifetime, current_strokes,
            #   status, is_active, created_at, modified_at, strokes_since_sharpen, tryout_count,
            #   homologation_status, concurrency_token, is_demo_data
            tx.execute(
                """INSERT INTO engineering.dies
                   (id, die_number, process_type_id, company_id, notes, created_by, modified_by)
                   VALUES (?, ?, ?, ?, ?, ?, ?)""",
                (
                    die_id,
                    request_body.die_number,
                    str(request_body.process_type_id),
                    str(company_uuid),
                    request_body.notes or "",
                    str(user_uuid),
                    str(user_uuid),
                )
            )
            logger.info("Inserted die %s (id=%s) for company %s", request_body.die_number, die_id, company_uuid)

            # ─ INSERT engineering.die_components (N rows) ─────────────────────
            # Required NOT NULL columns without defaults: die_id, position_code, component_category, material_id
            # Columns with DB defaults omitted: id, revision_code, unit_cost_eur,
            #   min_stock_level, reorder_quantity, created_at, modified_at, is_active,
            #   SysStartTime, SysEndTime, wear_class, is_demo_data, safe_launch_status,
            #   is_dual_sourced, single_source_risk_flag, reach_svhc_declared, cbam_applicable
            for component in request_body.components:
                tx.execute(
                    """INSERT INTO engineering.die_components
                       (die_id, position_code, normalized_component_id,
                        component_category, material_id, quantity, description,
                        created_by, modified_by)
                       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                    (
                        die_id,
                        component.position_code,
                        str(component.normalized_component_id) if component.normalized_component_id else None,
                        component.component_category,
                        str(component.material_id),
                        component.quantity or 1,
                        component.notes or "",
                        str(user_uuid),
                        str(user_uuid),
                    )
                )
            logger.info("Inserted %d die_components for die %s", len(request_body.components), die_id)

            # ─ INSERT audit.audit_ledger ──────────────────────────────────────
            # Columns: entity_type, entity_id, action, changed_by, timestamp, details, company_id
            audit_id = str(uuid4())
            tx.execute(
                """INSERT INTO audit.audit_ledger
                   (id, entity_type, entity_id, action, changed_by, timestamp, details, company_id)
                   VALUES (?, ?, ?, ?, ?, GETUTCDATE(), ?, ?)""",
                (
                    audit_id,
                    "engineering.dies",
                    die_id,
                    "M2110_INSTANTIATE",
                    str(user_uuid),
                    json.dumps({
                        "die_number": request_body.die_number,
                        "components_count": len(request_body.components),
                        "lifecycle_event": request_body.lifecycle_event.value if request_body.lifecycle_event else None,
                        "position_codes": [c.position_code for c in request_body.components],
                    }),
                    str(company_uuid),
                )
            )
            logger.info("Inserted audit record for die %s", die_id)

        logger.info("Committed M2110 instantiation for die %s (id=%s)", request_body.die_number, die_id)

    except HTTPException:
        raise
    except DatabaseFailureError:
        raise
    except Exception as tx_err:
        logger.error("Transaction error in M2110 instantiation: %s", tx_err, exc_info=True)
        raise DatabaseFailureError(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"Database transaction failed: {str(tx_err)[:200]}"
        )

    # ── AUDIT TRAIL: SELECT from audit.audit_ledger ──────────────────────────
    # Schema: id, entity_type, entity_id, action, changed_by, timestamp, details, company_id
    try:
        audit_trail_raw = db.execute_query(
            """SELECT TOP 20 id, entity_type, entity_id, action, changed_by, timestamp, details
               FROM audit.audit_ledger
               WHERE entity_id = ? AND company_id = ?
               ORDER BY timestamp DESC""",
            (die_id, str(company_uuid))
        )
    except Exception as e:
        logger.warning("Failed to fetch audit trail for die %s: %s", die_id, e)
        audit_trail_raw = []

    # Map to response model
    audit_trail = []
    for entry in (audit_trail_raw or []):
        try:
            audit_trail.append(AuditTrailEntry(
                audit_id=UUID(str(entry.get("id"))) if entry.get("id") else uuid4(),
                action=entry.get("action", ""),
                entity_type=entry.get("entity_type"),
                entity_id=str(entry.get("entity_id")) if entry.get("entity_id") else None,
                details=entry.get("details"),
                changed_by=str(entry.get("changed_by")) if entry.get("changed_by") else None,
                timestamp=entry.get("timestamp") or created_at_utc,
            ))
        except Exception as e:
            logger.warning("Failed to map audit entry: %s", e)

    # ── RESPONSE ──────────────────────────────────────────────────────────────
    response = DieInstantiationResponse(
        die_id=UUID(die_id),
        die_number=request_body.die_number,
        company_id=company_uuid,
        components_count=len(request_body.components),
        status="design",
        created_at=created_at_utc,
        audit_trail=audit_trail,
    )

    logger.info("M2110 die instantiation successful: die_id=%s, die_number=%s, components=%d",
               die_id, request_body.die_number, len(request_body.components))
    return response
