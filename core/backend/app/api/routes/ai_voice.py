"""
BD habla — endpoints voz (V501 + V502 F2).

Director 2026-05-26: "quiero que la BD hable, que las AIs locales puedan leer
lo que responden". Pipeline Ollama/Claude → ai.spoken_responses → worker Piper
TTS → audio WAV → frontend player.

Endpoints:
  POST /api/v1/ai/speak       → encolar utterance (texto → id)
  GET  /api/v1/ai/audio/{id}  → servir WAV (StreamingResponse)
  GET  /api/v1/ai/speak/{id}  → status + audio_path
  GET  /api/v1/ai/speak       → list recientes (50 últimas)
"""

from pathlib import Path
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, HTTPException, Depends, Request
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field

from app.database import db
from app.api.dependencies import get_current_user
from app.middleware.rate_limit import limiter
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

AUDIO_BASE = Path(r"F:/PaverOS/storage/audio/spoken")
AUDIO_BASE.mkdir(parents=True, exist_ok=True)


class SpeakRequest(BaseModel):
    """Request para encolado de TTS async.

    MITOCHONDRIAL FIX (2026-07-02): Renombrado 'model_used' → 'llm_model_name'
    para evitar conflicto Pydantic namespace 'model_*'. Pydantic v2 protege
    campos que empiezan con 'model_' (reservado para metadata interna).
    """
    model_config = {"protected_namespaces": ()}  # Disable namespace protection si necesario

    response_text: str = Field(..., min_length=1, max_length=4000, description="Texto a sintetizar (máx 4000 chars).")
    prompt: str = Field(default="", max_length=2000, description="Prompt origen (contexto para training).")
    llm_model_name: str = Field(default="claude_opus_4_7_interim", description="Modelo que generó. Default Claude interim.")
    language: str = Field(default="es-ES", pattern="^(es-ES|es-MX|ca-ES|en-US|pt-PT|en-GB)$")
    context_type: Optional[str] = Field(default=None, max_length=40)
    triggered_by: str = Field(default="manual", pattern="^(manual|alert|report|assistant|disparador|low_stock|oee_drop|quality_ncr)$")
    is_training_eligible: bool = Field(default=True)


class SpeakResponse(BaseModel):
    id: str
    status: str
    message: str


class SpeakStatus(BaseModel):
    id: str
    status: str
    audio_path: Optional[str]
    audio_url: Optional[str]
    duration_ms: Optional[int]
    response_text: str
    error_message: Optional[str]


@router.post("/speak", response_model=SpeakResponse)
@limiter.limit("60/minute")
@catch_api_errors
def enqueue_speak(request: Request, req: SpeakRequest, current_user: dict = Depends(get_current_user)):
    """Encola utterance para TTS async. Worker Piper procesa cola."""
    company_id = str(current_user.get("company_id") or "")
    staff_id = str(current_user.get("staff_id") or "")
    if not company_id:
        raise HTTPException(401, "JWT sin company_id")

    rows = db.execute_query(
        """
        DECLARE @id UNIQUEIDENTIFIER;
        EXEC ai.sp_speak
            @prompt=?, @response_text=?, @model_used=?, @company_id=?,
            @staff_id=?, @language=?, @context_type=?, @triggered_by=?,
            @is_training=?, @id=@id OUTPUT;
        SELECT @id AS id;
        """,
        [req.prompt, req.response_text, req.llm_model_name, company_id,
         staff_id or None, req.language, req.context_type, req.triggered_by,
         1 if req.is_training_eligible else 0]
    )
    new_id = str(rows[0]["id"])
    return SpeakResponse(id=new_id, status="pending", message="Encolado. Worker generará audio en <5s.")


@router.get("/speak/{utterance_id}", response_model=SpeakStatus)
@limiter.limit("120/minute")
@catch_api_errors
def get_speak_status(request: Request, utterance_id: UUID, current_user: dict = Depends(get_current_user)):
    """Status + URL audio. RLS por company_id automática."""
    rows = db.execute_query(
        """
        SELECT id, status, audio_path, duration_ms, response_text, error_message
        FROM ai.spoken_responses WHERE id=?
        """,
        [str(utterance_id)]
    )
    if not rows:
        raise HTTPException(404, "Utterance no existe o sin permiso")
    r = rows[0]
    audio_url = f"/api/v1/ai/audio/{utterance_id}" if r["status"] in ("ready", "spoken") else None
    return SpeakStatus(
        id=str(r["id"]), status=r["status"], audio_path=r["audio_path"],
        audio_url=audio_url, duration_ms=r["duration_ms"],
        response_text=r["response_text"], error_message=r["error_message"]
    )


@router.get("/audio/{utterance_id}")
@limiter.limit("120/minute")
@catch_api_errors
def serve_audio(request: Request, utterance_id: UUID, current_user: dict = Depends(get_current_user)):
    """Sirve WAV. RLS automática via SELECT con company_id implícito."""
    rows = db.execute_query(
        "SELECT audio_path, audio_format, status FROM ai.spoken_responses WHERE id=?",
        [str(utterance_id)]
    )
    if not rows:
        raise HTTPException(404, "Utterance no existe o sin permiso")
    r = rows[0]
    if r["status"] not in ("ready", "spoken"):
        raise HTTPException(409, f"Audio aún no disponible (status={r['status']})")
    if not r["audio_path"] or not Path(r["audio_path"]).is_file():
        raise HTTPException(410, "Archivo audio no encontrado en disco")

    # Marcar spoken_at en primer GET
    if r["status"] == "ready":
        db.execute_non_query(
            "UPDATE ai.spoken_responses SET status='spoken', spoken_at=SYSUTCDATETIME() WHERE id=?",
            [str(utterance_id)]
        )

    media = "audio/wav" if r["audio_format"] == "wav" else f"audio/{r['audio_format']}"
    return FileResponse(r["audio_path"], media_type=media, filename=f"{utterance_id}.{r['audio_format']}")


@router.get("/speak")
@limiter.limit("30/minute")
@catch_api_errors
def list_recent_utterances(request: Request, current_user: dict = Depends(get_current_user), limit: int = 50):
    """Últimas 50 utterances del company del user (RLS)."""
    limit = max(1, min(200, limit))
    rows = db.execute_query(
        f"""
        SELECT TOP {limit} id, status, model_used, language, triggered_by,
               LEFT(response_text, 200) AS preview, duration_ms, created_at, spoken_at
        FROM ai.spoken_responses
        ORDER BY created_at DESC
        """
    )
    return [dict(r) for r in rows]
