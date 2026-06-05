"""GDPR Workflow completo — PaverBD Sprint 4
Endpoints RGPD/GDPR: anonimización, pseudonimización, consentimientos, solicitudes de borrado.

Endpoints:
  POST /gdpr/anonymize/{staff_id}            → sp_gdpr_anonymize_staff
  GET  /gdpr/staff/{staff_id}/pseudonym      → fn_gdpr_pseudo_id
  POST /gdpr/consent/grant                   → INSERT compliance.gdpr_consents
  POST /gdpr/consent/revoke                  → UPDATE fecha_revocacion
  GET  /gdpr/consents/{staff_id}             → lista consentimientos del operario
  GET  /gdpr/erasure-requests                → SELECT compliance.gdpr_erasure_requests
  POST /gdpr/erasure-request                 → INSERT solicitud borrado
  GET  /gdpr/dashboard                       → métricas GDPR
"""

import logging
from datetime import datetime, timezone
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

_CONSENT_TYPES = {"BIOMETRIC", "HEALTH", "LOCATION", "EMAIL_MARKETING", "ANALYTICS", "GENERAL"}
_ERASURE_STATUSES = {"pending", "in_progress", "completed", "rejected"}


# ── Schemas ────────────────────────────────────────────────────────────────────

class AnonymizeRequest(BaseModel):
    requester_id: UUID
    reason: str = Field(..., min_length=5, max_length=1000)


class ConsentGrantRequest(BaseModel):
    staff_id: UUID
    consent_type: str = Field(..., description="BIOMETRIC | HEALTH | LOCATION | EMAIL_MARKETING | ANALYTICS | GENERAL")
    evidence_url: Optional[str] = Field(None, max_length=500)
    notes: Optional[str] = Field(None, max_length=2000)
    valid_until: Optional[str] = Field(None, description="ISO date YYYY-MM-DD")


class ConsentRevokeRequest(BaseModel):
    revocation_reason: Optional[str] = Field(None, max_length=500)


class ErasureRequestCreate(BaseModel):
    staff_id: UUID
    reason: str = Field(..., min_length=10, max_length=2000)
    requested_by_staff: Optional[bool] = Field(True, description="True si el propio operario lo solicita")


# ── Endpoints ──────────────────────────────────────────────────────────────────

@router.post("/gdpr/anonymize/{staff_id}", tags=["GDPR"])
@catch_api_errors
async def gdpr_anonymize_staff(
    staff_id: UUID,
    req: AnonymizeRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Anonimiza todos los datos personales del operario (nivel gerencia o superior).

    Llama al stored procedure security.sp_gdpr_anonymize_staff.
    Requiere security_level >= 4 (Gestión).
    """
    try:
        db.execute_non_query(
            "EXEC security.sp_gdpr_anonymize_staff @staff_id=?, @requester_id=?, @reason=?",
            [str(staff_id), str(req.requester_id), req.reason],
        )
    except Exception as exc:
        err_msg = str(exc)
        logger.error("Error en sp_gdpr_anonymize_staff: %s", err_msg)
        raise HTTPException(status_code=500, detail=f"Error al anonimizar: {err_msg}")

    logger.info("GDPR anonymize: staff=%s por=%s razón=%s", staff_id, req.requester_id, req.reason[:50])
    return {
        "success": True,
        "message": f"Datos del operario {staff_id} anonimizados correctamente",
        "anonymized_by": str(req.requester_id),
    }


@router.get("/gdpr/staff/{staff_id}/pseudonym", tags=["GDPR"])
@catch_api_errors
async def gdpr_get_pseudonym(
    staff_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Devuelve el pseudónimo GDPR del operario generado por fn_gdpr_pseudo_id."""
    try:
        pseudonym = db.execute_scalar(
            "SELECT dbo.fn_gdpr_pseudo_id(?)",
            [str(staff_id)],
        )
    except Exception as exc:
        logger.warning("fn_gdpr_pseudo_id no disponible: %s — fallback SHA256", exc)
        import hashlib
        pseudonym = "PSEUDO-" + hashlib.sha256(str(staff_id).encode()).hexdigest()[:12].upper()

    return {
        "staff_id": str(staff_id),
        "pseudonym": pseudonym,
    }


@router.post("/gdpr/consent/grant", tags=["GDPR"])
@catch_api_errors
async def gdpr_consent_grant(
    req: ConsentGrantRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Registra el otorgamiento de un consentimiento GDPR."""
    consent_type = req.consent_type.upper()
    if consent_type not in _CONSENT_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de consentimiento inválido. Válidos: {', '.join(sorted(_CONSENT_TYPES))}",
        )

    # Verificar que no existe ya un consentimiento activo del mismo tipo
    existing = db.execute_scalar(
        """
        SELECT COUNT(1) FROM compliance.gdpr_consents
        WHERE staff_id = ? AND consent_type = ? AND fecha_revocacion IS NULL AND is_active = 1
        """,
        [str(req.staff_id), consent_type],
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail=f"Ya existe un consentimiento '{consent_type}' activo para este operario")

    consent_id = db.execute_insert_returning_id(
        """
        INSERT INTO compliance.gdpr_consents
            (staff_id, consent_type, fecha_otorgamiento, evidence_url, notes,
             valid_until, granted_by, is_active)
        VALUES (?, ?, SYSUTCDATETIME(), ?, ?, ?, ?, 1)
        """,
        [
            str(req.staff_id),
            consent_type,
            req.evidence_url,
            req.notes,
            req.valid_until,
            current_user.get("staff_id"),
        ],
    )

    logger.info("GDPR consent granted: staff=%s type=%s id=%s", req.staff_id, consent_type, consent_id)
    return {
        "success": True,
        "consent_id": consent_id,
        "consent_type": consent_type,
        "message": f"Consentimiento '{consent_type}' registrado correctamente",
    }


@router.post("/gdpr/consent/revoke/{consent_id}", tags=["GDPR"])
@catch_api_errors
async def gdpr_consent_revoke(
    consent_id: int,
    req: ConsentRevokeRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Revoca un consentimiento GDPR (establece fecha_revocacion)."""
    rows = db.execute_non_query(
        """
        UPDATE compliance.gdpr_consents
        SET fecha_revocacion = SYSUTCDATETIME(),
            revocation_reason = ?,
            revoked_by = ?,
            is_active = 0
        WHERE id = ? AND fecha_revocacion IS NULL
        """,
        [
            req.revocation_reason or "Revocación por solicitud del interesado",
            current_user.get("staff_id"),
            consent_id,
        ],
    )
    if rows == 0:
        raise HTTPException(status_code=404, detail="Consentimiento no encontrado o ya revocado")

    logger.info("GDPR consent revocado: id=%s por=%s", consent_id, current_user.get("staff_id"))
    return {"success": True, "message": "Consentimiento revocado correctamente"}


@router.get("/gdpr/consents/{staff_id}", tags=["GDPR"])
@catch_api_errors
async def gdpr_list_consents(
    staff_id: UUID,
    active_only: bool = Query(False),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista todos los consentimientos GDPR de un operario."""
    where_active = "AND is_active = 1 AND fecha_revocacion IS NULL" if active_only else ""
    rows = db.execute_query(
        f"""
        SELECT id, staff_id, consent_type, fecha_otorgamiento, fecha_revocacion,
               evidence_url, notes, valid_until, granted_by, revoked_by,
               revocation_reason, is_active
        FROM compliance.gdpr_consents
        WHERE staff_id = ? {where_active}
        ORDER BY fecha_otorgamiento DESC
        """,
        [str(staff_id)],
    )
    return {
        "staff_id": str(staff_id),
        "total": len(rows),
        "consents": [
            {
                "id": r["id"],
                "consent_type": r["consent_type"],
                "fecha_otorgamiento": r["fecha_otorgamiento"].isoformat() if r["fecha_otorgamiento"] else None,
                "fecha_revocacion": r["fecha_revocacion"].isoformat() if r["fecha_revocacion"] else None,
                "evidence_url": r["evidence_url"],
                "notes": r["notes"],
                "valid_until": r["valid_until"],
                "is_active": bool(r["is_active"]) and r["fecha_revocacion"] is None,
            }
            for r in rows
        ],
    }


@router.get("/gdpr/erasure-requests", tags=["GDPR"])
@catch_api_errors
async def gdpr_list_erasure_requests(
    company_id: Optional[str] = Query(None),
    status_filter: Optional[str] = Query(None),
    limit: int = Query(50, ge=1, le=500),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista solicitudes de borrado de datos GDPR (supervisión o superior)."""
    conditions = ["1=1"]
    params: list = []

    # Para erasure_requests filtro RLS manual: si nivel < 5 filtra por company del usuario
    if current_user.get("security_level", 0) < 5 and current_user.get("company_id"):
        conditions.append("er.company_id = ?")
        params.append(current_user["company_id"])

    if status_filter and status_filter in _ERASURE_STATUSES:
        conditions.append("er.status = ?")
        params.append(status_filter)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""
        SELECT TOP ({limit}) er.id, er.staff_id, er.reason, er.status,
               er.requested_at, er.processed_at, er.processed_by, er.notes,
               s.employee_code, s.first_name, s.last_name
        FROM compliance.gdpr_erasure_requests er
        LEFT JOIN box00_adn.staff s ON s.id = er.staff_id
        WHERE {where}
        ORDER BY er.requested_at DESC
        """,
        params or None,
    )
    return {
        "total": len(rows),
        "erasure_requests": [
            {
                "id": r["id"],
                "staff_id": str(r["staff_id"]) if r["staff_id"] else None,
                "employee_code": r.get("employee_code"),
                "staff_name": f"{r['first_name'] or ''} {r['last_name'] or ''}".strip(),
                "reason": r["reason"],
                "status": r["status"],
                "requested_at": r["requested_at"].isoformat() if r["requested_at"] else None,
                "processed_at": r["processed_at"].isoformat() if r["processed_at"] else None,
            }
            for r in rows
        ],
    }


@router.post("/gdpr/erasure-request", tags=["GDPR"])
@catch_api_errors
async def gdpr_create_erasure_request(
    req: ErasureRequestCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crea una solicitud de borrado de datos (derecho al olvido GDPR Art. 17)."""
    # Verificar que el operario existe
    exists = db.execute_scalar(
        "SELECT COUNT(1) FROM box00_adn.staff WHERE id = ?",
        [str(req.staff_id)],
    )
    if not exists:
        raise HTTPException(status_code=404, detail="Operario no encontrado")

    # Evitar duplicados pendientes
    pending = db.execute_scalar(
        "SELECT COUNT(1) FROM compliance.gdpr_erasure_requests WHERE staff_id = ? AND status IN ('pending','in_progress')",
        [str(req.staff_id)],
    )
    if pending and pending > 0:
        raise HTTPException(status_code=409, detail="Ya existe una solicitud de borrado pendiente para este operario")

    company_id = current_user.get("company_id")
    erasure_id = db.execute_insert_returning_id(
        """
        INSERT INTO compliance.gdpr_erasure_requests
            (staff_id, reason, status, requested_at, requested_by, company_id)
        VALUES (?, ?, 'pending', SYSUTCDATETIME(), ?, ?)
        """,
        [str(req.staff_id), req.reason, current_user.get("staff_id"), company_id],
    )

    logger.info("GDPR erasure request: staff=%s id=%s razón=%s", req.staff_id, erasure_id, req.reason[:50])
    return {
        "success": True,
        "erasure_request_id": erasure_id,
        "message": "Solicitud de borrado de datos registrada. Será procesada en el plazo legal (30 días).",
    }


@router.get("/gdpr/dashboard", tags=["GDPR"])
@catch_api_errors
async def gdpr_dashboard(
    company_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Métricas GDPR: consentimientos activos, solicitudes de borrado, anonimizaciones."""
    filter_company = company_id or current_user.get("company_id")

    # Consentimientos activos por tipo
    consent_rows = db.execute_query(
        """
        SELECT consent_type, COUNT(*) AS total
        FROM compliance.gdpr_consents gc
        JOIN box00_adn.staff s ON s.id = gc.staff_id
        WHERE gc.is_active = 1 AND gc.fecha_revocacion IS NULL
          AND (? IS NULL OR s.company_id = ?)
        GROUP BY consent_type
        """,
        [filter_company, filter_company],
    )

    # Solicitudes de borrado por estado
    erasure_rows = db.execute_query(
        """
        SELECT er.status, COUNT(*) AS total
        FROM compliance.gdpr_erasure_requests er
        JOIN box00_adn.staff s ON s.id = er.staff_id
        WHERE (? IS NULL OR s.company_id = ?)
        GROUP BY er.status
        """,
        [filter_company, filter_company],
    )

    # Total de operarios con biometría registrada
    biometric_count = db.execute_scalar(
        """
        SELECT COUNT(DISTINCT bs.staff_id)
        FROM security.biometric_signatures bs
        JOIN box00_adn.staff s ON s.id = bs.staff_id
        WHERE bs.is_active = 1
          AND (? IS NULL OR s.company_id = ?)
        """,
        [filter_company, filter_company],
    ) or 0

    # Operarios sin consentimiento BIOMETRIC con credencial activa (alerta)
    missing_consent = db.execute_scalar(
        """
        SELECT COUNT(DISTINCT bs.staff_id)
        FROM security.biometric_signatures bs
        JOIN box00_adn.staff s ON s.id = bs.staff_id
        WHERE bs.is_active = 1
          AND (? IS NULL OR s.company_id = ?)
          AND NOT EXISTS (
              SELECT 1 FROM compliance.gdpr_consents gc2
              WHERE gc2.staff_id = bs.staff_id
                AND gc2.consent_type = 'BIOMETRIC'
                AND gc2.is_active = 1
                AND gc2.fecha_revocacion IS NULL
          )
        """,
        [filter_company, filter_company],
    ) or 0

    return {
        "company_id": filter_company,
        "biometric_enrolled": biometric_count,
        "missing_biometric_consent": missing_consent,
        "consents_by_type": {r["consent_type"]: r["total"] for r in consent_rows},
        "erasure_requests_by_status": {r["status"]: r["total"] for r in erasure_rows},
        "compliance_alert": missing_consent > 0,
    }
