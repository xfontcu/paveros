"""
Notary Timestamps Router — PaverBD Sprint 3
Notario inmutable RFC 3161: validaciones, sellos de tiempo, verificación de cadena.
Cada registro auto-encadena hash SHA-256 sobre el anterior (cadena Merkle ligera).
"""
import logging
import hashlib
import json
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, Query
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors
from app.api.schemas.notary import (
    NotaryValidateRequest,
    NotaryTimestampSealRequest,
    NotaryVerifyChainRequest,
)

logger = logging.getLogger(__name__)
router = APIRouter()


def _require_auditor(user: dict = Depends(get_current_user)) -> dict:
    """Nivel 3+ (auditor/supervisor) para operaciones del notario."""
    if user.get("security_level", 0) < 3:
        raise HTTPException(403, "Acceso restringido a nivel 3+")
    return user


def _build_entry_hash(
    prev_hash: Optional[str],
    entity_type: str,
    entity_id: str,
    validation_type: str,
    validation_result: str,
    created_by: str,
    ts: str,
) -> str:
    """Genera el hash SHA-256 de la entrada encadenando con el hash previo."""
    payload = json.dumps(
        {
            "prev": prev_hash or "",
            "entity_type": entity_type,
            "entity_id": entity_id,
            "validation_type": validation_type,
            "validation_result": validation_result,
            "created_by": created_by,
            "ts": ts,
        },
        sort_keys=True,
        ensure_ascii=True,
    )
    return hashlib.sha256(payload.encode()).hexdigest()


# ══════════════════════════════════════════════════════════════════════════════
# VALIDACIONES
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/validate", status_code=201)
@catch_api_errors
def create_validation(
    data: NotaryValidateRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_auditor),
):
    """Registra una validación en notary_validations con auto-encadenamiento de hash.

    La cadena de integridad se construye aplicando SHA-256 sobre (prev_hash + payload).
    Nivel mínimo: 3 (auditor/supervisor).
    """
    # Obtener hash de la entrada anterior para encadenar
    prev_row = db.execute_query(
        """
        SELECT TOP 1 chain_current_hash
        FROM security.notary_validations
        ORDER BY validated_at DESC
        """
    )
    prev_hash = prev_row[0]["chain_current_hash"] if prev_row else None
    ts = datetime.now(timezone.utc).isoformat()

    curr_hash = _build_entry_hash(
        prev_hash=prev_hash,
        entity_type=data.entity_type,
        entity_id=data.entity_id,
        validation_type=data.validation_type,
        validation_result=data.validation_result,
        created_by=user["staff_id"],
        ts=ts,
    )

    result = db.execute_query(
        """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO security.notary_validations
            (level_scope, scope_id, entity_type, entity_id, validation_type,
             validation_result, validation_method, evidence_payload,
             chain_previous_hash, chain_current_hash, validated_by, validated_at)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSDATETIME())
                SELECT id FROM @tmp;
        """,
        [
            data.level_scope, data.scope_id,
            data.entity_type, data.entity_id,
            data.validation_type, data.validation_result,
            data.validation_method,
            json.dumps(data.evidence_payload) if data.evidence_payload else None,
            prev_hash, curr_hash,
            user["staff_id"],
        ],
    )

    record_id = result[0]["id"] if result else None
    logger.info(
        "Notary validacion creada id=%s tipo=%s resultado=%s por %s",
        record_id, data.validation_type, data.validation_result, user["email"],
    )
    return {"id": record_id, "curr_hash": curr_hash, "prev_hash": prev_hash}


@router.get("/validations")
@catch_api_errors
def get_validations(
    entity_type: Optional[str] = Query(None),
    entity_id: Optional[str] = Query(None),
    limit: int = Query(50, ge=1, le=500),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_auditor),
):
    """Últimas validaciones del notario con filtros opcionales por entidad."""
    filters = []
    params: list = []

    if entity_type:
        filters.append("entity_type = ?")
        params.append(entity_type)
    if entity_id:
        filters.append("entity_id = ?")
        params.append(entity_id)

    where_clause = f"WHERE {' AND '.join(filters)}" if filters else ""

    rows = db.execute_query(
        f"""
        SELECT TOP (?) id, level_scope, scope_id, entity_type, entity_id,
               validation_type, validation_result, validation_method,
               chain_previous_hash AS prev_hash, chain_current_hash AS curr_hash,
               validated_by AS created_by, validated_at AS created_at
        FROM security.notary_validations
        {where_clause}
        ORDER BY validated_at DESC
        """,
        [limit] + params,
    )
    return rows


# ══════════════════════════════════════════════════════════════════════════════
# SELLOS DE TIEMPO RFC 3161
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/timestamp/seal")
@catch_api_errors
def timestamp_seal(
    data: NotaryTimestampSealRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_auditor),
):
    """Crea un sello de tiempo RFC 3161 para la entidad indicada.

    Llama sp_create_timestamp_seal que solicita token TSA y lo almacena.
    """
    result = db.execute_query(
        "EXEC security.sp_create_timestamp_seal "
        "@entity_type=?, @entity_id=?, @content_hash=?, @tsa_url=?, @created_by=?",
        [
            data.entity_type,
            data.entity_id,
            data.content_hash,
            data.tsa_url,
            user["staff_id"],
        ],
    )
    seal_id = result[0].get("seal_id") if result else None
    logger.info(
        "Timestamp seal creado entity=%s/%s por %s",
        data.entity_type, data.entity_id, user["email"],
    )
    return {"seal_id": seal_id, "sealed": True}


# ══════════════════════════════════════════════════════════════════════════════
# VERIFICACIÓN DE CADENA
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/verify-chain")
@catch_api_errors
def verify_chain(
    data: NotaryVerifyChainRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_auditor),
):
    """Verifica integridad completa de la cadena de hash del notario.

    Llama sp_verify_notary_chain.
    Resultado: CHAIN_INTEGRITY_OK | CHAIN_TAMPER_DETECTED
    """
    result = db.execute_query(
        "EXEC security.sp_verify_notary_chain @limit=?, @verified_by=?",
        [data.limit, user["staff_id"]],
    )
    status = result[0].get("chain_status", "UNKNOWN") if result else "UNKNOWN"
    tamper_at = result[0].get("tamper_detected_at") if result else None
    logger.info(
        "Chain verify status=%s por %s", status, user["email"]
    )
    return {
        "chain_status": status,
        "tamper_detected_at": tamper_at,
        "records_checked": result[0].get("records_checked") if result else 0,
    }


# ══════════════════════════════════════════════════════════════════════════════
# DASHBOARD Y AUDITORÍA
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/dashboard")
@catch_api_errors
def notary_dashboard(
    company_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_auditor),
):
    """Métricas del notario: total validaciones, fallos 24h, estado cadena, ACR pendientes."""
    params: list = []
    company_filter = ""
    if company_id:
        company_filter = "AND scope_id = ?"
        params.append(company_id)

    total_row = db.execute_query(
        f"SELECT COUNT(*) AS total FROM security.notary_validations WHERE 1=1 {company_filter}",
        params,
    )
    failed_row = db.execute_query(
        f"""
        SELECT COUNT(*) AS failed_24h
        FROM security.notary_validations
        WHERE validation_result = 'FAIL'
          AND validated_at >= DATEADD(HOUR, -24, SYSDATETIME())
          {company_filter}
        """,
        params,
    )
    # 2026-05-27: tabla cache `notary.chain_verifications` no implementada.
    # El estado real se obtiene invocando security.sp_verify_notary_chain on-demand
    # (modifica state, no aplicable en GET /stats). Pendiente Director: V510 cache
    # con cron worker que ejecute la verificación cada N horas y persista resultado.
    chain_row: list = []
    acr_row = db.execute_query(
        "SELECT COUNT(*) AS acr_pending FROM quality.die_quality_incidents WHERE status = 'open' AND is_active = 1"
    )

    return {
        "total_validations": total_row[0]["total"] if total_row else 0,
        "failed_24h": failed_row[0]["failed_24h"] if failed_row else 0,
        "last_chain_status": chain_row[0]["chain_status"] if chain_row else "NO_DATA",
        "last_chain_verified_at": chain_row[0]["verified_at"] if chain_row else None,
        "acr_pending": acr_row[0]["acr_pending"] if acr_row else 0,
    }


@router.get("/audit-consolidated")
@catch_api_errors
def audit_consolidated(
    days: int = Query(30, ge=1, le=365),
    company_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_auditor),
):
    """Informe consolidado de auditoría de los últimos N días (v_audit_consolidated)."""
    params: list = [days]
    company_filter = ""
    if company_id:
        company_filter = "AND company_id = ?"
        params.append(company_id)

    return db.execute_query(
        f"""
        SELECT * FROM security.v_audit_consolidated
        WHERE event_at >= DATEADD(DAY, -?, SYSDATETIME())
          {company_filter}
        ORDER BY event_at DESC
        """,
        params,
    )
