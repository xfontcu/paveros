"""
RRHH Biometric Management Endpoints (6 endpoints)
Endpoints para:
- Biometric fingerprint enrollment & verification (AES-256-GCM encrypted)
- Facial recognition enrollment & verification
- Biometric status management
- GDPR compliance: encrypted storage, audit trail
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional
import base64

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.services.encryption import biometric_encryption_v2_secure
from app.api.error_handling_standard import _log_exception_safely
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/rrhh/empleados", tags=["RRHH - Biometric"])


# ══════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ══════════════════════════════════════════════════════════════════════════

class BiometricEnrollRequest(BaseModel):
    """Enroll biometric template (fingerprint)"""
    biometric_template: str = Field(..., description="Base64-encoded fingerprint template (e.g., ISO/IEC 19794-2)")
    finger_position: int = Field(..., ge=0, le=9, description="0-9: thumb to pinky (0=right thumb, 5=left thumb)")
    quality_score: int = Field(100, ge=0, le=100, description="Quality score from biometric device")
    algorithm: str = "ISO19794-2"


class BiometricVerifyRequest(BaseModel):
    """Verify biometric against stored template"""
    biometric_sample: str = Field(..., description="Base64-encoded fingerprint sample")
    threshold: int = Field(95, ge=0, le=100, description="Match threshold (%)")


class FacialEnrollRequest(BaseModel):
    """Enroll facial template"""
    facial_template: str = Field(..., description="Base64-encoded facial feature vector (e.g., 128D embedding)")
    image_hash: str = Field(..., description="SHA256 of original image")
    face_quality: int = Field(100, ge=0, le=100)
    algorithm: str = "FaceNet"


class FacialVerifyRequest(BaseModel):
    """Verify facial template"""
    facial_sample: str = Field(..., description="Base64-encoded facial feature vector")


class BiometricStatusResponse(BaseModel):
    """Biometric enrollment status"""
    biometric_enrolled: bool
    biometric_enrolled_at: Optional[str]
    biometric_verified_at: Optional[str]
    facial_enrolled: bool
    facial_enrolled_at: Optional[str]
    facial_verified_at: Optional[str]
    biometric_template_count: int
    compliance_status: str  # "compliant", "pending", "expired"


# ══════════════════════════════════════════════════════════════════════════
# 9. POST /rrhh/empleados/{id}/biometric/enroll
# ══════════════════════════════════════════════════════════════════════════

@router.post("/{id}/biometric/enroll", status_code=201, response_model=dict)
@catch_api_errors
def enroll_biometric(
    id: str,
    data: BiometricEnrollRequest,
    current_user: dict = Depends(require_security_level(5)),
    db: Database = Depends(get_db)
):
    """
    Enroll employee biometric (fingerprint).
    Encripta con AES-256-GCM y genera IV aleatorio.
    Requiere security_level 5 (admin/RRHH director).

    Template es almacenado encriptado:
    - biometric_iv: random 12-byte IV
    - biometric_encrypted: AES-256-GCM ciphertext
    - biometric_tag: 16-byte authentication tag (GCM)
    """
    try:
        company_id = current_user.get("company_id")

        # Verificar que empleado existe
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Descodificar template
        try:
            template_bytes = base64.b64decode(data.biometric_template)
        except (ValueError, TypeError):
            from app.api.error_handling_standard import check_biometric_retry_limit

            _log_exception_safely(f"Decode biometric base64 template for employee {id}: invalid format", None)
        except Exception as e:
            from app.api.error_handling_standard import check_biometric_retry_limit

            _log_exception_safely(f"Decode biometric base64 template for employee {id}", e)

            # Check retry limit (HAIKU: testeable retry logic)
            retry_status = check_biometric_retry_limit(db, id, max_attempts=3)

            # Record attempt
            try:
                db.execute_update(
                    """INSERT INTO rrhh.biometric_decode_attempts (employee_id, error_msg, timestamp)
                       VALUES (?, ?, GETDATE())""",
                    (id, str(e)[:200])
                )
            except (ValueError, TypeError, KeyError, IndexError):
                logger.debug("Log biometric attempt: data error")
            except Exception as log_err:
                logger.debug("Log biometric attempt: unexpected error")

            if retry_status["escalated"]:
                # Escalation after 3 failures
                logger.critical(f"BIOMETRIC_DECODE_ESCALATION - employee {id} exceeded retry limit")
                raise HTTPException(
                    status_code=503,
                    detail="Biometric service degraded. IT team has been alerted. Please retry in 30 minutes."
                )
            else:
                # User-friendly retry message
                remaining = retry_status["attempts_remaining"]
                raise HTTPException(
                    status_code=400,
                    detail=f"Invalid biometric template format. Please try again ({remaining} attempts remaining)."
                )

        # Encriptar con AES-256-GCM
        iv, ciphertext, tag = biometric_encryption_v2_secure.encrypt_aes256gcm(
            template_bytes.hex()  # Convertir bytes a hex string para almacenamiento
        )

        # Insertar o actualizar
        query = """
        MERGE rrhh.biometric_templates AS target
        USING (SELECT ? AS employee_id, ? AS finger_position) AS source
        ON target.employee_id = source.employee_id AND target.finger_position = source.finger_position
        WHEN MATCHED THEN
            UPDATE SET
                biometric_encrypted = ?,
                biometric_iv = ?,
                biometric_tag = ?,
                quality_score = ?,
                algorithm = ?,
                verified_at = NULL,
                updated_by = ?,
                updated_at = GETDATE()
        WHEN NOT MATCHED THEN
            INSERT (id, employee_id, finger_position, biometric_encrypted, biometric_iv, biometric_tag,
                    quality_score, algorithm, enrolled_at, created_by, created_at)
            VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, GETDATE(), ?, GETDATE());
        """

        db.execute_update(
            query,
            (
                id, data.finger_position,
                ciphertext, iv, tag,
                data.quality_score, data.algorithm,
                current_user.get("staff_id"),
                id, data.finger_position,
                ciphertext, iv, tag,
                data.quality_score, data.algorithm,
                current_user.get("staff_id")
            )
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "BIOMETRIC_ENROLL", "empleado", id,
             f"Enrolled biometric for finger {data.finger_position}")
        )

        return {
            "status": "enrolled",
            "finger_position": data.finger_position,
            "quality_score": data.quality_score
        }

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Biometric enroll: data error")
        raise HTTPException(status_code=400, detail="Invalid biometric data")
    except Exception as e:
        logger.exception("Biometric enroll: unexpected error")
        raise HTTPException(status_code=500, detail="Error enrolling biometric")


# ══════════════════════════════════════════════════════════════════════════
# 10. PUT /rrhh/empleados/{id}/biometric/verify
# ══════════════════════════════════════════════════════════════════════════

@router.put("/{id}/biometric/verify", response_model=dict)
@catch_api_errors
def verify_biometric(
    id: str,
    data: BiometricVerifyRequest,
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """
    Verify biometric sample against enrolled templates.
    Desencripta template, realiza matching, retorna score.
    Requiere security_level 3+.
    """
    try:
        company_id = current_user.get("company_id")

        # Obtener templates del empleado
        query = """
        SELECT id, employee_id, finger_position, biometric_encrypted, biometric_iv, biometric_tag
        FROM rrhh.biometric_templates
        WHERE employee_id = ? AND is_active = 1
        ORDER BY enrolled_at DESC
        """

        templates = db.execute_query(query, (id,))
        if not templates:
            raise HTTPException(status_code=404, detail="No biometric templates enrolled")

        try:
            sample_bytes = base64.b64decode(data.biometric_sample)
            sample_hex = sample_bytes.hex()
        except:
            raise HTTPException(status_code=400, detail="Invalid base64 sample")

        best_match = None
        best_score = 0

        # Try matching against all templates
        for template in templates:
            try:
                template_hex = biometric_encryption_v2_secure.decrypt_aes256gcm(
                    template["biometric_encrypted"],
                    template["biometric_iv"],
                    template["biometric_tag"]
                )
                # Simple matching: calculate similarity (0-100)
                # In production: use actual biometric matching algorithm
                match_score = _calculate_biometric_score(sample_hex, template_hex)

                if match_score > best_score:
                    best_score = match_score
                    best_match = template["id"]

            except (KeyError, ValueError, TypeError):
                logger.debug(f"Error decrypting template: data structure error")
                continue
            except Exception as e:
                logger.warning(f"Error decrypting template: unexpected error")
                continue

        if best_score < data.threshold:
            raise HTTPException(status_code=401, detail=f"Biometric verification failed (score: {best_score}%)")

        # Update verified_at
        db.execute_update(
            "UPDATE rrhh.biometric_templates SET verified_at = GETDATE() WHERE id = ?",
            (best_match,)
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "BIOMETRIC_VERIFY", "empleado", id,
             f"Verified biometric (score: {best_score}%)")
        )

        return {
            "verified": True,
            "match_score": best_score,
            "template_id": best_match
        }

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Biometric verify: data error")
        raise HTTPException(status_code=400, detail="Invalid biometric data")
    except Exception as e:
        logger.exception("Biometric verify: unexpected error")
        raise HTTPException(status_code=500, detail="Error verifying biometric")


# ══════════════════════════════════════════════════════════════════════════
# 11. POST /rrhh/empleados/{id}/facial/enroll
# ══════════════════════════════════════════════════════════════════════════

@router.post("/{id}/facial/enroll", status_code=201, response_model=dict)
@catch_api_errors
def enroll_facial(
    id: str,
    data: FacialEnrollRequest,
    current_user: dict = Depends(require_security_level(5)),
    db: Database = Depends(get_db)
):
    """
    Enroll facial template (feature vector).
    Encripta con AES-256-GCM.
    """
    try:
        company_id = current_user.get("company_id")

        # Verificar que empleado existe
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Descodificar template
        try:
            template_bytes = base64.b64decode(data.facial_template)
        except:
            raise HTTPException(status_code=400, detail="Invalid base64 facial template")

        # Encriptar
        iv, ciphertext, tag = biometric_encryption_v2_secure.encrypt_aes256gcm(
            template_bytes.hex()
        )

        # Insert (one per employee, UPSERT)
        query = """
        MERGE rrhh.facial_templates AS target
        USING (SELECT ?) AS source (employee_id)
        ON target.employee_id = source.employee_id
        WHEN MATCHED THEN
            UPDATE SET
                facial_encrypted = ?,
                facial_iv = ?,
                facial_tag = ?,
                image_hash = ?,
                face_quality = ?,
                algorithm = ?,
                verified_at = NULL,
                updated_by = ?,
                updated_at = GETDATE()
        WHEN NOT MATCHED THEN
            INSERT (id, employee_id, facial_encrypted, facial_iv, facial_tag,
                    image_hash, face_quality, algorithm, enrolled_at, created_by, created_at)
            VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, GETDATE(), ?, GETDATE());
        """

        db.execute_update(
            query,
            (
                id,
                ciphertext, iv, tag,
                data.image_hash, data.face_quality, data.algorithm,
                current_user.get("staff_id"),
                id, ciphertext, iv, tag,
                data.image_hash, data.face_quality, data.algorithm,
                current_user.get("staff_id")
            )
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "FACIAL_ENROLL", "empleado", id,
             "Enrolled facial template")
        )

        return {
            "status": "enrolled",
            "face_quality": data.face_quality,
            "algorithm": data.algorithm
        }

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Facial enroll: data error")
        raise HTTPException(status_code=400, detail="Invalid facial data")
    except Exception as e:
        logger.exception("Facial enroll: unexpected error")
        raise HTTPException(status_code=500, detail="Error enrolling facial")


# ══════════════════════════════════════════════════════════════════════════
# 12. PUT /rrhh/empleados/{id}/facial/verify
# ══════════════════════════════════════════════════════════════════════════

@router.put("/{id}/facial/verify", response_model=dict)
@catch_api_errors
def verify_facial(
    id: str,
    data: FacialVerifyRequest,
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """
    Verify facial sample against enrolled template.
    """
    try:
        company_id = current_user.get("company_id")

        # Get facial template
        query = """
        SELECT id, employee_id, facial_encrypted, facial_iv, facial_tag
        FROM rrhh.facial_templates
        WHERE employee_id = ? AND is_active = 1
        """

        result = db.execute_query(query, (id,))
        if not result:
            raise HTTPException(status_code=404, detail="No facial template enrolled")

        template = result[0]

        try:
            sample_bytes = base64.b64decode(data.facial_sample)
            sample_hex = sample_bytes.hex()
        except:
            raise HTTPException(status_code=400, detail="Invalid base64 facial sample")

        # Decrypt and match
        try:
            template_hex = biometric_encryption_v2_secure.decrypt_aes256gcm(
                template["facial_encrypted"],
                template["facial_iv"],
                template["facial_tag"]
            )
            match_score = _calculate_biometric_score(sample_hex, template_hex)

            if match_score < 90:  # Facial threshold typically higher
                raise HTTPException(status_code=401, detail=f"Facial verification failed (score: {match_score}%)")

            # Update verified_at
            db.execute_update(
                "UPDATE rrhh.facial_templates SET verified_at = GETDATE() WHERE id = ?",
                (template["id"],)
            )

            # Audit
            db.execute_update(
                "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
                "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
                (current_user.get("staff_id"), company_id, "FACIAL_VERIFY", "empleado", id,
                 f"Verified facial (score: {match_score}%)")
            )

            return {
                "verified": True,
                "match_score": match_score
            }

        except HTTPException:
            raise
        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug("Facial verify inner: data error")
            raise HTTPException(status_code=400, detail="Invalid facial data")
        except Exception as e:
            logger.exception("Facial verify inner: unexpected error")
            raise HTTPException(status_code=500, detail="Error verifying facial")

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Facial verify outer: data error")
        raise HTTPException(status_code=400, detail="Invalid facial data")
    except Exception as e:
        logger.exception("Facial verify outer: unexpected error")
        raise HTTPException(status_code=500, detail="Error in facial verification")


# ══════════════════════════════════════════════════════════════════════════
# 13. DELETE /rrhh/empleados/{id}/biometric - Remove biometric data
# ══════════════════════════════════════════════════════════════════════════

@router.delete("/{id}/biometric", response_model=dict)
@catch_api_errors
def delete_biometric(
    id: str,
    current_user: dict = Depends(require_security_level(5)),
    db: Database = Depends(get_db)
):
    """
    Soft-delete all biometric data (GDPR compliance).
    Marca como is_active = 0 pero mantiene audit trail.
    """
    try:
        company_id = current_user.get("company_id")

        # Verify employee exists and belongs to company
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Soft-delete biometric templates
        count = db.execute_update(
            "UPDATE rrhh.biometric_templates SET is_active = 0 WHERE employee_id = ? AND is_active = 1",
            (id,)
        )

        # Soft-delete facial template
        db.execute_update(
            "UPDATE rrhh.facial_templates SET is_active = 0 WHERE employee_id = ? AND is_active = 1",
            (id,)
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "BIOMETRIC_DELETE", "empleado", id,
             "Deleted all biometric data (GDPR)")
        )

        return {
            "status": "deleted",
            "templates_deleted": count
        }

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Delete biometric: data error")
        raise HTTPException(status_code=400, detail="Invalid delete request")
    except Exception as e:
        logger.exception("Delete biometric: unexpected error")
        raise HTTPException(status_code=500, detail="Error deleting biometric")


# ══════════════════════════════════════════════════════════════════════════
# 14. GET /rrhh/empleados/{id}/biometric/status
# ══════════════════════════════════════════════════════════════════════════

@router.get("/{id}/biometric/status", response_model=BiometricStatusResponse)
@catch_api_errors
def get_biometric_status(
    id: str,
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """
    Check biometric and facial enrollment status for employee.
    """
    try:
        company_id = current_user.get("company_id")

        # Verify employee exists
        employee = db.execute_query(
            "SELECT id FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not employee:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Get biometric status
        biometric_status = db.execute_query(
            "SELECT COUNT(*) as cnt, MAX(enrolled_at) as enrolled_at, MAX(verified_at) as verified_at "
            "FROM rrhh.biometric_templates WHERE employee_id = ? AND is_active = 1",
            (id,)
        )[0]

        # Get facial status
        facial_status = db.execute_query(
            "SELECT COUNT(*) as cnt, enrolled_at, verified_at "
            "FROM rrhh.facial_templates WHERE employee_id = ? AND is_active = 1",
            (id,)
        )

        facial_row = facial_status[0] if facial_status else None

        return BiometricStatusResponse(
            biometric_enrolled=bool(biometric_status["cnt"] and biometric_status["cnt"] > 0),
            biometric_enrolled_at=biometric_status["enrolled_at"].isoformat() if biometric_status["enrolled_at"] else None,
            biometric_verified_at=biometric_status["verified_at"].isoformat() if biometric_status["verified_at"] else None,
            facial_enrolled=bool(facial_row and facial_row["cnt"] and facial_row["cnt"] > 0),
            facial_enrolled_at=facial_row["enrolled_at"].isoformat() if facial_row and facial_row["enrolled_at"] else None,
            facial_verified_at=facial_row["verified_at"].isoformat() if facial_row and facial_row["verified_at"] else None,
            biometric_template_count=biometric_status["cnt"] or 0,
            compliance_status="compliant" if (biometric_status["cnt"] and biometric_status["cnt"] > 0) else "pending"
        )

    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Get biometric status: data error")
        raise HTTPException(status_code=400, detail="Invalid status request")
    except Exception as e:
        logger.exception("Get biometric status: unexpected error")
        raise HTTPException(status_code=500, detail="Error retrieving status")


# ══════════════════════════════════════════════════════════════════════════
# UTILITY FUNCTIONS
# ══════════════════════════════════════════════════════════════════════════

@catch_api_errors
def _calculate_biometric_score(sample_hex: str, template_hex: str) -> int:
    """
    Calculate biometric match score (0-100).
    Simple Hamming distance approximation.
    In production: use actual biometric matching SDK.
    """
    if not sample_hex or not template_hex:
        return 0

    # Simple: count matching characters (naive, for demo)
    matches = sum(1 for a, b in zip(sample_hex, template_hex) if a == b)
    max_len = max(len(sample_hex), len(template_hex))
    score = int((matches / max_len) * 100) if max_len > 0 else 0
    return min(100, max(0, score))
