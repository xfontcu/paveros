"""
Behavioral Learning Routes - Detección de anomalías en tiempo real
Recibe datos de keystroke/mouse dynamics del frontend y entrena perfiles
"""

from fastapi import APIRouter, Request, Depends, HTTPException, status
from pydantic import BaseModel
from datetime import datetime, timezone
from typing import Optional
import json
import logging

from app.database import Database, get_db
from app.api.dependencies import get_current_user

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/security", tags=["security"])

# ============================================================================
# SCHEMAS
# ============================================================================

class KeystrokeMetrics(BaseModel):
    keypress_count: int
    avg_keystroke_interval_ms: float
    keystroke_speed_wpm: int
    keystroke_variance: float
    last_keystroke_ts: int


class MouseMetrics(BaseModel):
    mouse_move_count: int
    avg_mouse_velocity: float
    avg_mouse_acceleration: float
    click_count: int
    last_move_ts: int


class BehavioralDataRequest(BaseModel):
    session_id: str
    keystroke_metrics: KeystrokeMetrics
    mouse_metrics: MouseMetrics
    timestamp: str
    device_fingerprint: str


class AnomalyResponse(BaseModel):
    anomaly_score: int
    is_anomaly: bool
    recommendation: str  # "continue" | "verify" | "block"


# ============================================================================
# ENDPOINTS
# ============================================================================

@router.post("/behavioral-data", response_model=dict)
def report_behavioral_data(
    request: Request,
    data: BehavioralDataRequest,
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db)
):
    """
    Recibe datos de comportamiento del usuario y entrena el perfil.

    POST /api/v1/security/behavioral-data

    Actualiza:
    - dome_iam.behavioral_profiles (promedios de keystroke/mouse)
    - dome_iam.device_fingerprints (registra dispositivo)
    - Ejecuta sp_detect_session_anomaly() para obtener score

    Si anomaly_score >= 70:
    - Retorna "verify" → frontend pide re-registro biométrico
    - Retorna "block" si >= 85 → bloquea sesión
    """

    user_id = current_user.get("staff_id")
    company_id = current_user.get("company_id")

    if not user_id or not company_id:
        raise HTTPException(status_code=401, detail="Autenticación requerida")

    try:
        now = datetime.now(timezone.utc)

        # 1. Actualizar behavioral_profile con nuevos datos
        # Calcular promedios ponderados (80% histórico, 20% nuevo)
        db.execute_non_query(
            """
            UPDATE dome_iam.behavioral_profiles
            SET
                avg_keystroke_interval_ms = (avg_keystroke_interval_ms * 0.8) + (? * 0.2),
                avg_keystroke_variance = (
                    CAST(ISNULL(JSON_VALUE(action_frequency_json, '$.keystroke_variance'), '0') AS FLOAT) * 0.8
                ) + (? * 0.2),
                -- Nota: Para mouse tracking completo, se necesitaría columna adicional
                updated_at = ?
            WHERE user_id = ?
            """,
            [
                data.keystroke_metrics.avg_keystroke_interval_ms,
                data.keystroke_metrics.keystroke_variance,
                now,
                user_id
            ]
        )

        # 2. Registrar fingerprint del dispositivo
        fingerprint_hash = _hash_device_fingerprint(data.device_fingerprint)

        # Verificar si ya existe este device
        existing = db.execute_query(
            """
            SELECT COUNT(*) as cnt FROM dome_iam.device_fingerprints
            WHERE user_id = ? AND fingerprint_hash = ?
            """,
            [user_id, fingerprint_hash]
        )

        if existing and existing[0]["cnt"] == 0:
            # Nuevo dispositivo - registrarlo
            db.execute_non_query(
                """
                INSERT INTO dome_iam.device_fingerprints (
                    user_id, fingerprint_hash, device_info, first_seen_at,
                    last_seen_at, is_trusted, trust_approved_by, created_at, created_by
                ) VALUES (?, ?, ?, ?, ?, 0, ?, ?, 'SYSTEM')
                """,
                [
                    user_id,
                    fingerprint_hash,
                    data.device_fingerprint[:500],  # Limitar a 500 chars
                    now,
                    now,
                    user_id
                ]
            )
            logger.info(f"Nuevo dispositivo registrado para usuario {user_id}")

        # 3. Ejecutar detección de anomalía
        anomaly_result = db.execute_query(
            "EXEC sp_detect_session_anomaly ?, ?, ?, ?",
            [user_id, company_id, now, data.session_id]
        )

        if not anomaly_result:
            logger.warning(f"sp_detect_session_anomaly no retornó resultado para {user_id}")
            return {"status": "ok", "anomaly_score": 50, "recommendation": "continue"}

        anomaly_score = int(anomaly_result[0].get("anomaly_score", 50))

        # 4. Determinar recomendación basada en score
        if anomaly_score >= 85:
            recommendation = "block"
            action = "SESSION_BLOCKED"
        elif anomaly_score >= 70:
            recommendation = "verify"
            action = "VERIFY_REQUESTED"
        else:
            recommendation = "continue"
            action = "ANOMALY_MONITORED"

        # 5. Registrar en audit
        db.execute_non_query(
            """
            INSERT INTO dbo.biometric_audit_log (
                staff_id, company_id, event_type, result, device_info, timestamp
            ) VALUES (?, ?, ?, ?, ?, ?)
            """,
            [
                user_id,
                company_id,
                "BEHAVIORAL_ANALYSIS",
                action,
                json.dumps({
                    "keystroke_speed": data.keystroke_metrics.keystroke_speed_wpm,
                    "mouse_velocity": round(data.mouse_metrics.avg_mouse_velocity, 2),
                    "anomaly_score": anomaly_score
                }),
                now
            ]
        )

        logger.info(
            f"Análisis comportamental: usuario={user_id}, "
            f"score={anomaly_score}, acción={action}"
        )

        return {
            "status": "ok",
            "anomaly_score": anomaly_score,
            "recommendation": recommendation,
            "session_id": data.session_id
        }

    except Exception as e:
        logger.error(f"Error en behavioral tracking: {str(e)}")
        # No bloquear - comportamiento continúa aunque falle tracking
        return {"status": "ok", "anomaly_score": 50, "recommendation": "continue"}


@router.get("/behavioral-status", response_model=AnomalyResponse)
def get_behavioral_status(
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db)
):
    """
    GET /api/v1/security/behavioral-status

    Obtiene estado actual de anomalía del usuario autenticado.
    Usado por frontend para decidir si pedir re-registro.
    """

    user_id = current_user.get("staff_id")
    company_id = current_user.get("company_id")

    if not user_id or not company_id:
        raise HTTPException(status_code=401, detail="Autenticación requerida")

    try:
        # Obtener último score de anomalía
        result = db.execute_query(
            """
            SELECT TOP 1
                anomaly_score,
                event_type
            FROM dome_sec.session_anomaly_log
            WHERE user_id = ?
            ORDER BY timestamp DESC
            """,
            [user_id]
        )

        if not result:
            # Usuario sin historial de anomalías
            return AnomalyResponse(
                anomaly_score=0,
                is_anomaly=False,
                recommendation="continue"
            )

        anomaly_score = int(result[0].get("anomaly_score", 0))
        is_anomaly = anomaly_score >= 70

        if anomaly_score >= 85:
            recommendation = "block"
        elif anomaly_score >= 70:
            recommendation = "verify"
        else:
            recommendation = "continue"

        return AnomalyResponse(
            anomaly_score=anomaly_score,
            is_anomaly=is_anomaly,
            recommendation=recommendation
        )

    except Exception as e:
        logger.error(f"Error obteniendo estado comportamental: {str(e)}")
        return AnomalyResponse(
            anomaly_score=0,
            is_anomaly=False,
            recommendation="continue"
        )


# ============================================================================
# HELPERS
# ============================================================================

def _hash_device_fingerprint(fingerprint: str) -> str:
    """Hashear fingerprint del dispositivo para almacenamiento seguro"""
    import hashlib
    return hashlib.sha256(fingerprint.encode()).hexdigest()
