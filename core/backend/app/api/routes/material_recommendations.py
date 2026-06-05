"""Material/Coating recommendations endpoint — Director 2026-05-30.

Cuando se define un troquel, el material a estampar condiciona el material
y recubrimiento de los componentes. Este endpoint expone recomendaciones
expertas almacenadas en engineering.material_coating_compatibility (V600)
y enriquece con sugerencia IA cuando hay paverbd-experts disponible.

Endpoints:
  GET /engineering/material-recommendations
    Params: stamped_material_family (req) · operation (opt) · max_thickness_mm (opt)
    Response: lista combinaciones recomendadas ordenadas por priority_rank.

  GET /engineering/material-recommendations/for-die/{die_id}
    Lee stamping_material_id del die y devuelve recomendaciones de
    componentes compatibles. Útil en ComponentNew/Edit.

  POST /engineering/material-recommendations/ai-enrich
    Toma una recomendación base + contexto adicional (espesor real, series
    productivas, ciclos esperados) y consulta paverbd-experts:7b local para
    enriquecer rationale + alternativas regionales. Graceful fallback si
    Ollama down → devuelve recomendación base sin enriquecer.
"""

import logging
import os

from fastapi import APIRouter, Depends, Query, HTTPException
from pydantic import BaseModel, Field
from typing import Optional

import httpx

from app.database import Database, get_db
from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

OLLAMA_BASE_URL = os.environ.get("OLLAMA_BASE_URL", "http://localhost:11434")
PAVERBD_EXPERTS_MODEL = os.environ.get("PAVERBD_EXPERTS_MODEL", "paverbd-experts:7b")
AI_ENRICH_TIMEOUT_SEC = float(os.environ.get("AI_MATERIAL_ENRICH_TIMEOUT", "30.0"))


@router.get("/engineering/material-recommendations")
@catch_api_errors
def get_material_recommendations(
    stamped_material_family: str = Query(..., min_length=2, max_length=50),
    operation: Optional[str] = Query(
        None,
        pattern=r"^(CUT|FORM|DRAW|BEND|EMBOSS|BLANK|PIERCE|TRIM|COIN|HEM)$",
    ),
    max_thickness_mm: Optional[float] = Query(None, ge=0.01, le=50.0),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Recomendaciones steel_grade + coating para una familia de material estampado.

    Datos backed by engineering.material_coating_compatibility (V600),
    seed orientativa Director Xavier 2026-05-30.
    """
    where = ["is_active = 1", "stamped_material_family = ?"]
    params: list = [stamped_material_family.upper()]
    if operation:
        where.append("component_operation = ?")
        params.append(operation)
    if max_thickness_mm:
        where.append("(max_thickness_mm IS NULL OR max_thickness_mm >= ?)")
        params.append(max_thickness_mm)
    sql = (
        "SELECT id, stamped_material_family, component_operation, "
        "recommended_steel_grade, recommended_coating, priority_rank, "
        "rationale, max_thickness_mm, signed_by_expert, signed_at "
        "FROM engineering.material_coating_compatibility WHERE "
        + " AND ".join(where)
        + " ORDER BY component_operation, priority_rank"
    )
    rows = db.execute_query(sql, params)
    return {
        "items": rows,
        "total": len(rows),
        "family": stamped_material_family.upper(),
        "operation_filter": operation,
        "thickness_filter": max_thickness_mm,
    }


@router.get("/engineering/material-recommendations/for-die/{die_id}")
@catch_api_errors
def get_recommendations_for_die(
    die_id: str,
    operation: Optional[str] = Query(
        None,
        pattern=r"^(CUT|FORM|DRAW|BEND|EMBOSS|BLANK|PIERCE|TRIM|COIN|HEM)$",
    ),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Recomendaciones componentes para un die específico.

    Lee stamping_material_id del die → busca material_family en library →
    devuelve recomendaciones aplicables. Útil para Wizard ComponentNew.
    """
    die_rows = db.execute_query(
        """SELECT d.id, d.die_number, d.stamping_material_id,
                  m.code AS material_code, m.name AS material_name,
                  m.material_family, m.typical_thickness_max_mm
           FROM engineering.dies d
           LEFT JOIN engineering.stamping_material_library m
                  ON m.id = d.stamping_material_id
           WHERE d.id = ?""",
        [die_id],
    )
    if not die_rows:
        raise HTTPException(404, "Die no encontrado")
    die = die_rows[0]

    if not die.get("stamping_material_id") or not die.get("material_family"):
        return {
            "die_id": die_id,
            "die_number": die.get("die_number"),
            "stamping_material_id": None,
            "material_family": None,
            "items": [],
            "message": "Die sin material estampado declarado. Editar troquel para activar recomendaciones.",
        }

    family = die["material_family"]
    where = ["is_active = 1", "stamped_material_family = ?"]
    params: list = [family]
    if operation:
        where.append("component_operation = ?")
        params.append(operation)

    rows = db.execute_query(
        "SELECT stamped_material_family, component_operation, "
        "recommended_steel_grade, recommended_coating, priority_rank, "
        "rationale, max_thickness_mm "
        "FROM engineering.material_coating_compatibility WHERE "
        + " AND ".join(where)
        + " ORDER BY component_operation, priority_rank",
        params,
    )
    return {
        "die_id": die_id,
        "die_number": die.get("die_number"),
        "stamping_material_id": die["stamping_material_id"],
        "material_code": die.get("material_code"),
        "material_name": die.get("material_name"),
        "material_family": family,
        "items": rows,
        "total": len(rows),
    }


# ── AI enrichment endpoint ────────────────────────────────────────────────────


class AIEnrichRequest(BaseModel):
    stamped_material_family: str = Field(..., min_length=2, max_length=50)
    component_operation: str = Field(..., min_length=2, max_length=30)
    base_steel_grade: str = Field(..., max_length=50)
    base_coating: Optional[str] = Field(None, max_length=50)
    sheet_thickness_mm: Optional[float] = Field(None, ge=0.01, le=50.0)
    expected_cycles: Optional[int] = Field(None, ge=0, le=10_000_000)
    customer_segment: Optional[str] = Field(None, max_length=100)
    extra_context: Optional[str] = Field(None, max_length=1000)


def _build_enrich_prompt(req: AIEnrichRequest) -> str:
    parts = [
        "Eres paverbd-experts, IA local de PaverOS especializada en ingeniería de troqueles.",
        f"Material a estampar: {req.stamped_material_family}",
        f"Operación del componente: {req.component_operation}",
        f"Steel grade base recomendado: {req.base_steel_grade}",
    ]
    if req.base_coating:
        parts.append(f"Coating base recomendado: {req.base_coating}")
    if req.sheet_thickness_mm:
        parts.append(f"Espesor chapa: {req.sheet_thickness_mm} mm")
    if req.expected_cycles:
        parts.append(f"Ciclos esperados vida útil: {req.expected_cycles:,}")
    if req.customer_segment:
        parts.append(f"Cliente segment: {req.customer_segment}")
    if req.extra_context:
        parts.append(f"Contexto adicional: {req.extra_context}")
    parts.append(
        "Responde en español, máximo 3 párrafos cortos:\n"
        "1) Validación/refinamiento técnico de la combinación base.\n"
        "2) Alternativas regionales europeas (UDDEHOLM/BÖHLER/ASSAB).\n"
        "3) Advertencias o riesgos específicos (galling, fatiga térmica, ATEX si aplica)."
    )
    return "\n".join(parts)


@router.post("/engineering/material-recommendations/ai-enrich")
@catch_api_errors
async def ai_enrich_recommendation(
    req: AIEnrichRequest,
    current_user: dict = Depends(get_current_user),
):
    """Enriquece recomendación base con análisis paverbd-experts:7b local.

    Graceful fallback: si Ollama no responde, devuelve `ai_enrichment=null`
    con flag `ollama_available=false` — frontend sigue mostrando recomendación base.
    """
    prompt = _build_enrich_prompt(req)

    try:
        async with httpx.AsyncClient(
            timeout=httpx.Timeout(connect=3.0, read=AI_ENRICH_TIMEOUT_SEC, write=5.0, pool=5.0)
        ) as client:
            resp = await client.post(
                f"{OLLAMA_BASE_URL}/api/generate",
                json={
                    "model": PAVERBD_EXPERTS_MODEL,
                    "prompt": prompt,
                    "stream": False,
                    "options": {"temperature": 0.3, "num_predict": 400},
                },
            )
            resp.raise_for_status()
            data = resp.json()
            enriched_text = (data.get("response") or "").strip()
    except httpx.TimeoutException:
        logger.warning("AI material enrich: Ollama timeout (model=%s)", PAVERBD_EXPERTS_MODEL)
        return {
            "ollama_available": False,
            "reason": "timeout",
            "base": req.model_dump(),
            "ai_enrichment": None,
        }
    except httpx.HTTPError as exc:
        logger.warning("AI material enrich: Ollama HTTP error (%s)", type(exc).__name__)
        return {
            "ollama_available": False,
            "reason": "http_error",
            "base": req.model_dump(),
            "ai_enrichment": None,
        }
    except Exception:
        logger.exception("AI material enrich unexpected error")
        return {
            "ollama_available": False,
            "reason": "internal",
            "base": req.model_dump(),
            "ai_enrichment": None,
        }

    return {
        "ollama_available": True,
        "model": PAVERBD_EXPERTS_MODEL,
        "base": req.model_dump(),
        "ai_enrichment": enriched_text,
    }
