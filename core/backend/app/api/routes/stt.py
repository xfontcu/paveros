"""
STT (Speech-to-Text) Routes
PaverOS V710 - Endpoints REST sobre speech.heard_audio

Endpoints:
  POST   /stt/upload          multipart audio -> encola PENDING (Whisper worker)
  GET    /stt/{audio_id}      detalle (RLS automatico via SESSION_CONTEXT)
  GET    /stt/recent          ultimos N audios, filtrable por status, NOT DELETED
  DELETE /stt/{audio_id}      soft delete (processing_status='DELETED' + audit_ledger)

Patron espejo gap6_clustering.py + components.py (attachments).
RLS aplicado automaticamente via app/middleware/session_context.py (V703).
Auth via Depends(get_current_user) — get_current_user revalida BD en cada request.
"""
import logging
from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status

from app.api.dependencies import get_current_user
from app.database import Database, get_db
from app.schemas.stt_schemas import (
    STTAudioDetail,
    STTDeleteResponse,
    STTErrorResponse,
    STTRecentItem,
    STTUploadResponse,
)

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/stt", tags=["STT"])


# ── Constantes ──────────────────────────────────────────────────────────────
_VALID_CONTENT_TYPES = {
    "audio/wav",
    "audio/wave",
    "audio/x-wav",
    "audio/mpeg",
    "audio/mp3",
}
_MAX_FILE_SIZE_BYTES = 5 * 1024 * 1024  # 5 MB hard cap (Zero-Typing voz operario)
_MAX_RECENT_LIMIT = 100


def _content_type_to_format(ct: str) -> str:
    """Map MIME -> audio_format almacenado en BD (wav|mp3)."""
    if not ct:
        return "wav"
    ct = ct.lower()
    if "mpeg" in ct or "mp3" in ct:
        return "mp3"
    return "wav"


# ── POST /stt/upload ────────────────────────────────────────────────────────


@router.post(
    "/upload",
    response_model=STTUploadResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Subir audio para transcripcion async",
    responses={
        400: {"model": STTErrorResponse, "description": "Content-Type invalido"},
        401: {"model": STTErrorResponse, "description": "No autenticado"},
        413: {"model": STTErrorResponse, "description": "Audio > 5MB"},
        500: {"model": STTErrorResponse, "description": "Error BD"},
    },
)
async def upload_audio(
    file: UploadFile = File(..., description="WAV o MP3, <= 5MB"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> STTUploadResponse:
    """Recibe audio, lo encola en speech.heard_audio PENDING.

    El worker `stt_worker.py` (Sonnet UU) lo procesara dequeueing batches.
    smart_code se obtiene via speech.sp_next_smart_code (UPDLOCK pattern V609).
    """
    # 1) Validar Content-Type ANTES de leer (memoria PII: no procesar datos invalidos)
    if file.content_type not in _VALID_CONTENT_TYPES:
        logger.warning(
            "stt.upload: Content-Type rechazado %s (esperado %s)",
            file.content_type, sorted(_VALID_CONTENT_TYPES),
        )
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Content-Type invalido '{file.content_type}'. "
                f"Permitidos: audio/wav, audio/x-wav, audio/mpeg"
            ),
        )

    # 2) Leer payload con limite estricto (no streaming -> validacion exacta tamano)
    audio_bytes = await file.read()
    size = len(audio_bytes)
    if size > _MAX_FILE_SIZE_BYTES:
        logger.warning(
            "stt.upload: rechazado por tamano %d > %d bytes (file=%s)",
            size, _MAX_FILE_SIZE_BYTES, file.filename,
        )
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"Audio excede limite 5MB (tamano recibido: {size} bytes)",
        )
    if size == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Audio vacio (0 bytes)",
        )

    audio_format = _content_type_to_format(file.content_type)

    # 3) Resolver context: staff_id, company_id, department_id
    staff_id = current_user.get("staff_id") or current_user.get("user_id")
    company_id = current_user.get("company_id")
    department_id = current_user.get("department_id")

    if not staff_id or not company_id or not department_id:
        logger.error(
            "stt.upload: JWT sin staff/company/department (staff=%s comp=%s dept=%s)",
            staff_id, company_id, department_id,
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="JWT incompleto: requiere staff_id + company_id + department_id",
        )

    # 4) Obtener smart_code via SP atomico
    try:
        smart_code_rows = db.execute_query(
            "DECLARE @c NVARCHAR(40); EXEC speech.sp_next_smart_code @new_code = @c OUTPUT; SELECT @c AS smart_code;"
        )
        if not smart_code_rows or not smart_code_rows[0].get("smart_code"):
            raise RuntimeError("sp_next_smart_code devolvio NULL")
        smart_code = smart_code_rows[0]["smart_code"]
    except Exception:
        logger.exception("stt.upload: fallo speech.sp_next_smart_code")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="No se pudo generar smart_code STT",
        )

    # 5) INSERT en speech.heard_audio con OUTPUT inserted.audio_id, recorded_at
    insert_sql = """
        INSERT INTO speech.heard_audio
            (smart_code, audio_blob, file_path, audio_format,
             processing_status, department_id, staff_id, company_id,
             is_demo_data, created_by, modified_by)
        OUTPUT inserted.audio_id, inserted.smart_code,
               inserted.processing_status, inserted.recorded_at
        VALUES (?, ?, NULL, ?, N'PENDING', ?, ?, ?, 0, ?, ?);
    """
    actor = current_user.get("email") or str(staff_id)
    try:
        rows = db.execute_query(
            insert_sql,
            (
                smart_code,
                audio_bytes,
                audio_format,
                str(department_id),
                str(staff_id),
                str(company_id),
                actor,
                actor,
            ),
        )
    except Exception:
        logger.exception(
            "stt.upload: INSERT failed smart_code=%s size=%d", smart_code, size
        )
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error guardando audio en BD",
        )

    if not rows:
        logger.error("stt.upload: INSERT no devolvio fila OUTPUT smart_code=%s", smart_code)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Audio insertado pero sin OUTPUT (revisar RLS BLOCK predicate)",
        )

    row = rows[0]
    logger.info(
        "stt.upload OK audio_id=%s smart_code=%s size=%d staff=%s",
        row["audio_id"], row["smart_code"], size, staff_id,
    )

    return STTUploadResponse(
        audio_id=int(row["audio_id"]),
        smart_code=row["smart_code"],
        processing_status=row["processing_status"],
        recorded_at=row["recorded_at"],
    )


# ── GET /stt/{audio_id} ─────────────────────────────────────────────────────


@router.get(
    "/{audio_id}",
    response_model=STTAudioDetail,
    summary="Detalle audio + transcript",
    responses={
        401: {"model": STTErrorResponse},
        404: {"model": STTErrorResponse, "description": "Audio no encontrado o sin permiso RLS"},
        500: {"model": STTErrorResponse},
    },
)
async def get_audio(
    audio_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> STTAudioDetail:
    """Devuelve detalle completo de un audio.

    RLS aplicado automaticamente por SESSION_CONTEXT (department + company + demo).
    Logs sensitive_access (audio = PII voz) — best-effort, no bloquea respuesta.
    """
    sql = """
        SELECT
            audio_id, smart_code, processing_status, recorded_at,
            audio_format, duration_ms, sample_rate,
            transcript, confidence, language,
            error_message, retry_count, file_path,
            created_at, modified_at
        FROM speech.heard_audio
        WHERE audio_id = ?
          AND processing_status <> N'DELETED';
    """
    rows = db.execute_query(sql, (audio_id,))
    if not rows:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Audio {audio_id} no encontrado",
        )

    # Best-effort PII access log
    try:
        _log_sensitive_access(db, current_user, audio_id, action="READ")
    except Exception:
        logger.debug("stt.get_audio: sensitive_access log no aplicado", exc_info=True)

    row = rows[0]
    return STTAudioDetail(**row)


# ── GET /stt/recent ─────────────────────────────────────────────────────────


@router.get(
    "/",
    response_model=list[STTRecentItem],
    summary="Listado audios recientes (RLS auto)",
    responses={
        401: {"model": STTErrorResponse},
        500: {"model": STTErrorResponse},
    },
)
async def list_recent(
    limit: int = Query(default=20, ge=1, le=_MAX_RECENT_LIMIT),
    status_filter: Optional[str] = Query(
        default=None, alias="status",
        description="Filtrar por processing_status (DONE|PENDING|...)"
    ),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> list[STTRecentItem]:
    """Lista de audios recientes del usuario/departamento/empresa.

    Siempre excluye processing_status='DELETED' (soft delete).
    RLS automatico via middleware.
    """
    base_sql = """
        SELECT TOP (?)
            audio_id, smart_code, recorded_at,
            LEFT(ISNULL(transcript, N''), 100) AS transcript,
            confidence, processing_status
        FROM speech.heard_audio
        WHERE processing_status <> N'DELETED'
    """
    params: list = [int(limit)]

    if status_filter:
        # Whitelist contra CK constraint
        allowed = {"PENDING", "PROCESSING", "DONE", "FAILED", "RETRY"}
        st = status_filter.upper()
        if st not in allowed:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"status invalido '{status_filter}'. Permitidos: {sorted(allowed)}",
            )
        base_sql += " AND processing_status = ?"
        params.append(st)

    base_sql += " ORDER BY recorded_at DESC;"

    rows = db.execute_query(base_sql, tuple(params))
    return [STTRecentItem(**r) for r in rows]


# ── DELETE /stt/{audio_id} ──────────────────────────────────────────────────


@router.delete(
    "/{audio_id}",
    response_model=STTDeleteResponse,
    summary="Soft delete audio (processing_status='DELETED' + audit)",
    responses={
        401: {"model": STTErrorResponse},
        404: {"model": STTErrorResponse},
        500: {"model": STTErrorResponse},
    },
)
async def delete_audio(
    audio_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> STTDeleteResponse:
    """Soft delete: UPDATE processing_status='DELETED' + audit_ledger.

    El registro queda en BD para forense (SYSTEM_VERSIONING history).
    """
    staff_id = current_user.get("staff_id") or current_user.get("user_id")
    actor = current_user.get("email") or str(staff_id) or "system"

    # Verificar existencia + permiso (RLS hara filter automatico)
    pre = db.execute_query(
        "SELECT audio_id, processing_status FROM speech.heard_audio WHERE audio_id = ?;",
        (audio_id,),
    )
    if not pre:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Audio {audio_id} no encontrado",
        )
    if pre[0]["processing_status"] == "DELETED":
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Audio {audio_id} ya estaba eliminado",
        )

    now = datetime.now(timezone.utc)

    try:
        db.execute_non_query(
            """
            UPDATE speech.heard_audio
            SET processing_status = N'DELETED',
                modified_at = SYSUTCDATETIME(),
                modified_by = ?
            WHERE audio_id = ?;
            """,
            (actor, audio_id),
        )
    except Exception:
        logger.exception("stt.delete_audio: UPDATE failed audio_id=%s", audio_id)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error en soft delete BD",
        )

    # audit_ledger (best-effort: no bloqueante si falla)
    try:
        db.execute_non_query(
            """
            INSERT INTO dbo.audit_ledger
                (table_name, schema_name, operation, record_id,
                 user_name, modified_by, new_values)
            VALUES (?, ?, ?, ?, ?, ?, ?);
            """,
            (
                "heard_audio",
                "speech",
                "DELETE",
                str(audio_id),
                actor,
                str(staff_id) if staff_id else actor,
                f"STT soft delete audio_id={audio_id}",
            ),
        )
    except Exception:
        logger.warning(
            "stt.delete_audio: audit_ledger INSERT failed audio_id=%s", audio_id,
            exc_info=True,
        )

    logger.info("stt.delete_audio OK audio_id=%s by=%s", audio_id, actor)

    return STTDeleteResponse(
        audio_id=audio_id,
        deleted_at=now,
        deleted_by=actor,
    )


# ── Helpers privados ────────────────────────────────────────────────────────


def _log_sensitive_access(
    db: Database, current_user: dict, audio_id: int, action: str
) -> None:
    """Inserta log PII en audit_ledger (audio = voz operario).

    Patron mismo que components._audit_attachment. Best-effort, no propaga excepciones.
    """
    actor = current_user.get("email") or str(current_user.get("staff_id") or "")
    staff_id = current_user.get("staff_id") or current_user.get("user_id")
    db.execute_non_query(
        """
        INSERT INTO dbo.audit_ledger
            (table_name, schema_name, operation, record_id,
             user_name, modified_by, new_values)
        VALUES (?, ?, ?, ?, ?, ?, ?);
        """,
        (
            "heard_audio",
            "speech",
            action,
            str(audio_id),
            actor,
            str(staff_id) if staff_id else actor,
            f"STT {action} audio_id={audio_id} (PII voz operario)",
        ),
    )
