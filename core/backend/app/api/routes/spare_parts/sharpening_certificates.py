"""spare_parts/sharpening_certificates.py — Certificate upload for sharpening records (IATF 8.6.4)."""
import logging
import os
from datetime import datetime
from pathlib import Path
from typing import Optional
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, UploadFile, File, Form
from pydantic import BaseModel, Field

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db

logger = logging.getLogger(__name__)
router = APIRouter()

# ══════════════════════════════════════════════════════════════════════════════
# SCHEMAS
# ══════════════════════════════════════════════════════════════════════════════

class CertificateUploadResponse(BaseModel):
    certificate_id: str = Field(..., description="UUID of stored certificate")
    file_name: str
    file_path: str
    file_size_bytes: int
    certificate_type: str
    validation_status: str
    created_at: datetime
    message: str = "Certificate uploaded successfully"


class CertificateResponse(BaseModel):
    id: str
    sharpening_id: str
    component_name: Optional[str] = None
    certificate_type: str
    file_name: str
    file_path: str
    file_size_bytes: int
    file_extension: str
    validation_status: str
    is_valid: bool
    created_by: Optional[str] = None
    created_at: datetime


class IatfValidationResponse(BaseModel):
    sharpening_id: str
    is_compliant: bool
    reason_non_compliant: Optional[str] = None
    message: str


# ══════════════════════════════════════════════════════════════════════════════
# CONSTANTS
# ══════════════════════════════════════════════════════════════════════════════

ALLOWED_EXTENSIONS = {"pdf", "jpg", "jpeg", "png"}
ALLOWED_MIME_TYPES = {
    "application/pdf",
    "image/jpeg",
    "image/png",
}
MAX_FILE_SIZE = 5 * 1024 * 1024  # 5 MB
CERTIFICATE_STORAGE_DIR = "uploads/certificates"


# ══════════════════════════════════════════════════════════════════════════════
# HELPERS
# ══════════════════════════════════════════════════════════════════════════════

def _ensure_upload_dir():
    """Ensure certificate upload directory exists."""
    os.makedirs(CERTIFICATE_STORAGE_DIR, exist_ok=True)


def _validate_file(file: UploadFile) -> tuple[str, str]:
    """
    Validate uploaded file.
    Returns: (file_extension, mime_type)
    Raises: HTTPException on validation failure
    """
    if not file.filename:
        raise HTTPException(status_code=400, detail="File name is required")

    # Parse filename
    name_parts = file.filename.rsplit(".", 1)
    if len(name_parts) != 2:
        raise HTTPException(status_code=400, detail="File must have an extension")

    extension = name_parts[1].lower()
    if extension not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Invalid file type. Allowed: {', '.join(ALLOWED_EXTENSIONS)}"
        )

    mime_type = file.content_type or "application/octet-stream"
    if mime_type not in ALLOWED_MIME_TYPES and not mime_type.startswith("image/"):
        raise HTTPException(
            status_code=400,
            detail=f"Invalid MIME type: {mime_type}"
        )

    return extension, mime_type


async def _save_file(file: UploadFile, component_id: str) -> tuple[str, int]:
    """
    Save uploaded file to disk.
    Returns: (file_path, file_size_bytes)
    """
    _ensure_upload_dir()

    # Read file content
    content = await file.read()
    file_size = len(content)

    # Validate size
    if file_size > MAX_FILE_SIZE:
        raise HTTPException(
            status_code=413,
            detail=f"File size ({file_size} bytes) exceeds 5 MB limit"
        )

    if file_size == 0:
        raise HTTPException(status_code=400, detail="File is empty")

    # Generate path: /uploads/certificates/{component_id}/{timestamp}.{ext}
    timestamp = datetime.utcnow().strftime("%Y%m%d_%H%M%S")
    extension = file.filename.rsplit(".", 1)[1].lower()
    filename = f"{timestamp}_{file.filename}"
    file_path = os.path.join(CERTIFICATE_STORAGE_DIR, component_id, filename)

    # Create subdirectory
    os.makedirs(os.path.dirname(file_path), exist_ok=True)

    # Write file
    with open(file_path, "wb") as f:
        f.write(content)

    logger.info(f"Certificate saved: {file_path} ({file_size} bytes)")
    return file_path, file_size


# ══════════════════════════════════════════════════════════════════════════════
# ENDPOINTS
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/{sharpening_id}/certificate")
@handle_api_error
@catch_api_errors
async def upload_sharpening_certificate(
    sharpening_id: str,
    file: UploadFile = File(...),
    certificate_type: str = Form(default="coc"),
    component_id: str = Form(...),
    company_id: int = Form(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """
    Upload certificate for sharpening record (IATF 8.6.4).

    Args:
        sharpening_id: UUID of sharpening_records.id
        file: PDF/JPG/PNG ≤5 MB
        certificate_type: coc|coa|material_cert|heat_treatment|coating|dimensional|test_report|other
        component_id: UUID of die_components.id
        company_id: Company context

    Returns:
        CertificateUploadResponse
    """
    # RLS check
    rls_sql, rls_params = rls_company_filter(current_user, "")
    user_companies = db.execute_query(
        f"SELECT company_id FROM dome_iam.user_companies WHERE user_id = ? {rls_sql}",
        [current_user.get("staff_id")] + rls_params
    )
    user_company_ids = [c["company_id"] for c in user_companies]
    if company_id not in user_company_ids:
        raise HTTPException(status_code=403, detail="Access denied to company")

    # Validate file
    extension, mime_type = _validate_file(file)

    # Save file
    file_path, file_size = await _save_file(file, component_id)

    # Store in database
    operator_id = current_user.get("staff_id")
    certificate_id = str(uuid4())

    try:
        db.execute_non_query(
            """
            EXEC maintenance.sp_upload_sharpening_certificate
                @sharpening_id = ?,
                @component_def_id = ?,
                @company_id = ?,
                @file_path = ?,
                @file_name = ?,
                @file_size_bytes = ?,
                @file_type = ?,
                @file_extension = ?,
                @certificate_type = ?,
                @created_by = ?
            """,
            [
                sharpening_id,
                component_id,
                company_id,
                file_path,
                file.filename,
                file_size,
                mime_type,
                extension,
                certificate_type,
                operator_id,
            ]
        )
    except Exception as e:
        # Delete file on DB error
        try:
            os.remove(file_path)
        except:
            pass
        logger.error(f"Certificate upload failed: {str(e)}")
        raise HTTPException(status_code=500, detail=f"Database error: {str(e)}")

    return CertificateUploadResponse(
        certificate_id=certificate_id,
        file_name=file.filename,
        file_path=file_path,
        file_size_bytes=file_size,
        certificate_type=certificate_type,
        validation_status="pending",
        created_at=datetime.utcnow(),
        message="Certificate uploaded successfully"
    )


@router.get("/{sharpening_id}/certificates")
@handle_api_error
@catch_api_errors
def get_sharpening_certificates(
    sharpening_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    """
    Retrieve certificates for a sharpening record.

    Args:
        sharpening_id: UUID of sharpening_records.id

    Returns:
        List[CertificateResponse]
    """
    results = db.execute_query(
        """
        SELECT
            id,
            sharpening_id,
            component_name,
            certificate_type,
            file_name,
            file_path,
            file_size_bytes,
            file_extension,
            validation_status,
            is_valid,
            created_by,
            created_at
        FROM maintenance.v_sharpening_certificates
        WHERE sharpening_id = ?
        ORDER BY created_at DESC
        """,
        [sharpening_id]
    )

    return [CertificateResponse(**row) for row in results]


@router.delete("/{sharpening_id}/certificate/{certificate_id}")
@handle_api_error
@catch_api_errors
def delete_sharpening_certificate(
    sharpening_id: str,
    certificate_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """
    Soft-delete certificate (IATF audit trail preservation).

    Args:
        sharpening_id: UUID of sharpening_records.id
        certificate_id: UUID of sharpening_certificates.id

    Returns:
        {"status": "ok"}
    """
    operator_id = current_user.get("staff_id")

    db.execute_non_query(
        """
        UPDATE maintenance.sharpening_certificates
        SET is_deleted = 1,
            deleted_at = GETDATE(),
            modified_by = ?,
            modified_at = GETDATE()
        WHERE id = ? AND sharpening_id = ? AND is_deleted = 0
        """,
        [operator_id, certificate_id, sharpening_id]
    )

    return {"status": "ok", "message": "Certificate deleted"}


@router.post("/{sharpening_id}/validate-iatf")
@handle_api_error
@catch_api_errors
def validate_sharpening_iatf(
    sharpening_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    """
    Validate sharpening record against IATF 8.6.4 requirements.

    Requirement: Result 'ok' requires at least one valid certificate.

    Args:
        sharpening_id: UUID of sharpening_records.id

    Returns:
        IatfValidationResponse
    """
    result = db.execute_query(
        "SELECT result FROM maintenance.sharpening_records WHERE id = ?",
        [sharpening_id]
    )

    if not result:
        raise HTTPException(status_code=404, detail="Sharpening record not found")

    record = result[0]
    is_compliant = False
    reason = ""

    # IATF 8.6.4: Result 'ok' requires certificate
    if record["result"] == "ok":
        cert_count = db.execute_query(
            """
            SELECT COUNT(*) as cnt FROM maintenance.sharpening_certificates
            WHERE sharpening_id = ? AND is_deleted = 0 AND validation_status = 'valid'
            """,
            [sharpening_id]
        )

        if cert_count and cert_count[0]["cnt"] > 0:
            is_compliant = True
        else:
            reason = "IATF 8.6.4: Result 'ok' requires at least one valid certificate"
    else:
        # Other results (worn, end_of_life, repair_needed) don't require certificate
        is_compliant = True

    return IatfValidationResponse(
        sharpening_id=sharpening_id,
        is_compliant=is_compliant,
        reason_non_compliant=reason if not is_compliant else None,
        message="Validation complete"
    )
