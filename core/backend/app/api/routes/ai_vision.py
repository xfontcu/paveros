"""
AI Vision Router - PaverBD
Inspeccion visual de piezas mediante llama3.2-vision via Ollama.
Soporta deteccion de defectos, clasificacion de severidad y estadisticas.

Endpoints:
  POST /vision/inspect                  — Subir imagen + tipo de inspeccion
  GET  /vision/inspections              — Lista inspecciones recientes (paginadas)
  GET  /vision/inspections/{id}         — Detalle de una inspeccion
  GET  /vision/defect-patterns          — Patrones de defectos conocidos
  GET  /vision/stats                    — Estadisticas de inspeccion visual
"""
import logging
import os
import base64
import uuid
import re
import json
from datetime import datetime
from typing import Optional, List

import httpx
from fastapi import APIRouter, Depends, HTTPException, Request, UploadFile, File, Form, Query
from pydantic import BaseModel

from app.api.dependencies import get_current_user
from app.api.error_handling_standard import _log_exception_safely
from app.api.pagination import PaginationParams, get_pagination, paginate_query, paginated_response
from app.config import settings
from app.database import db
from app.middleware.rate_limit import limiter
from app.api.error_handler_fixed import catch_api_errors
from app.security.rls_decorator import rls_required

logger = logging.getLogger(__name__)

router = APIRouter()

OLLAMA_BASE = "http://127.0.0.1:11434"
OLLAMA_MODEL_VISION = "llama3.2-vision:latest"

# Directorio de almacenamiento de imagenes de inspeccion
VISION_STORAGE = os.path.join(settings.STORAGE_ROOT, "vision")

# Tipos de inspeccion soportados
INSPECTION_TYPES = {
    "surface_defect": "Deteccion de defectos superficiales (grietas, rayaduras, porosidad)",
    "dimensional": "Verificacion dimensional de piezas estampadas",
    "coating": "Inspeccion de recubrimiento y acabado",
    "die_wear": "Desgaste de troquel (superficie de trabajo)",
    "raw_material": "Inspeccion de materia prima (bobina, chapa)",
    "packaging": "Inspeccion de embalaje y empaquetado",
    "general": "Inspeccion visual general",
}

# Tamano maximo de imagen: 20MB
MAX_IMAGE_SIZE = 20 * 1024 * 1024
ALLOWED_EXTENSIONS = {".png", ".jpg", ".jpeg", ".bmp", ".webp", ".tif", ".tiff"}


@catch_api_errors
def _build_vision_prompt(inspection_type: str, additional_context: str = "") -> str:
    """Construye el prompt de inspeccion visual segun el tipo."""
    base = (
        "Eres parte del equipo Paver. Inspector de calidad cercano y profesional. "
        "Explicas lo que ves para que el operario aprenda. Si la imagen no es clara, dilo. "
        "Experto en estampacion metalica (Grupo Paver, IATF 16949). Analiza la imagen.\n\n"
    )

    type_prompts = {
        "surface_defect": (
            "Busca defectos superficiales: grietas, rayaduras, porosidad, rebabas, "
            "marcas de herramienta, deformaciones, ondulaciones, pliegues.\n"
        ),
        "dimensional": (
            "Evalua las dimensiones visibles de la pieza. Identifica desviaciones "
            "de forma, falta de material, exceso de material, angulos incorrectos.\n"
        ),
        "coating": (
            "Inspecciona el recubrimiento: uniformidad, burbujas, desprendimiento, "
            "falta de cobertura, contaminacion, cambios de color.\n"
        ),
        "die_wear": (
            "Analiza el desgaste del troquel: erosion de filos, grietas en la superficie "
            "de trabajo, deformacion plastica, micro-fisuras, desgaste abrasivo.\n"
        ),
        "raw_material": (
            "Inspecciona la materia prima: corrosion, manchas, rayaduras de transporte, "
            "defectos de laminacion, variaciones de espesor visibles.\n"
        ),
        "packaging": (
            "Verifica el embalaje: danos en el contenedor, proteccion adecuada, "
            "etiquetado visible, presencia de separadores, estado general.\n"
        ),
        "general": (
            "Realiza una inspeccion visual general de la pieza o componente. "
            "Identifica cualquier anomalia visible.\n"
        ),
    }

    prompt = base + type_prompts.get(inspection_type, type_prompts["general"])

    prompt += """
RESPONDE en formato JSON estricto con esta estructura:
{
  "verdict": "PASS" | "FAIL" | "REVIEW",
  "confidence": 0.0-1.0,
  "defects": [
    {
      "type": "nombre_del_defecto",
      "severity": "critical" | "major" | "minor" | "cosmetic",
      "location": "descripcion de la ubicacion en la pieza",
      "description": "descripcion detallada del defecto"
    }
  ],
  "summary": "Resumen breve de la inspeccion",
  "recommendations": ["recomendacion 1", "recomendacion 2"]
}

Si no hay defectos, devuelve una lista vacia en "defects" y verdict "PASS".
"""

    if additional_context:
        prompt += f"\nCONTEXTO ADICIONAL: {additional_context}\n"

    return prompt


@catch_api_errors
def _parse_vision_response(raw_text: str) -> dict:
    """Parsea la respuesta de vision, extrayendo JSON del texto."""
    # Intentar extraer JSON del texto
    json_match = re.search(r'\{[\s\S]*\}', raw_text)
    if json_match:
        try:
            parsed = json.loads(json_match.group())
            return {
                "verdict": parsed.get("verdict", "REVIEW"),
                "confidence": float(parsed.get("confidence", 0.5)),
                "defects": parsed.get("defects", []),
                "summary": parsed.get("summary", ""),
                "recommendations": parsed.get("recommendations", []),
            }
        except (json.JSONDecodeError, ValueError, TypeError) as e:
            logger.debug("Vision JSON parse fallback: %s", e)

    # Fallback: parseo heuristico
    verdict = "REVIEW"
    if "PASS" in raw_text.upper():
        verdict = "PASS"
    elif "FAIL" in raw_text.upper():
        verdict = "FAIL"

    return {
        "verdict": verdict,
        "confidence": 0.3,
        "defects": [],
        "summary": raw_text[:500],
        "recommendations": ["Revision manual recomendada — el modelo no pudo estructurar la respuesta"],
    }


# ── POST /vision/inspect ───────────────────────────────────────────────────

@router.post("/vision/inspect")
@rls_required("ai.vision_inspections")
@limiter.limit("10/minute")
@catch_api_errors
async def inspect_image(
    request: Request,
    image: UploadFile = File(...),
    inspection_type: str = Form("general"),
    context: str = Form(""),
    die_id: Optional[int] = Form(None),
    manufacturing_order_id: Optional[int] = Form(None),
    current_user: dict = Depends(get_current_user),
):
    """Sube una imagen y la envia a llama3.2-vision para inspeccion de calidad."""
    staff_id = current_user["staff_id"]

    # Validar tipo de inspeccion
    if inspection_type not in INSPECTION_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de inspeccion invalido. Opciones: {list(INSPECTION_TYPES.keys())}",
        )

    # Validar extension
    filename = image.filename or "upload.jpg"
    ext = os.path.splitext(filename)[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Extension no soportada ({ext}). Permitidas: {ALLOWED_EXTENSIONS}",
        )

    # Leer imagen
    image_bytes = await image.read()
    if len(image_bytes) > MAX_IMAGE_SIZE:
        raise HTTPException(status_code=413, detail=f"Imagen demasiado grande (max {MAX_IMAGE_SIZE // 1024 // 1024}MB)")
    if len(image_bytes) == 0:
        raise HTTPException(status_code=400, detail="Imagen vacia")

    # Generar ID de inspeccion y guardar imagen en disco
    inspection_id = str(uuid.uuid4())
    inspection_dir = os.path.join(VISION_STORAGE, inspection_id)
    os.makedirs(inspection_dir, exist_ok=True)
    image_path = os.path.join(inspection_dir, filename)

    with open(image_path, "wb") as f:
        f.write(image_bytes)

    # Convertir a base64 para Ollama
    image_b64 = base64.b64encode(image_bytes).decode("utf-8")

    # Construir prompt
    prompt = _build_vision_prompt(inspection_type, context)

    # Llamar a Ollama vision
    raw_response = ""
    error_detail = None

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(180)) as client:
            resp = await client.post(
                f"{OLLAMA_BASE}/api/chat",
                json={
                    "model": OLLAMA_MODEL_VISION,
                    "messages": [
                        {
                            "role": "user",
                            "content": prompt,
                            "images": [image_b64],
                        }
                    ],
                    "stream": False,
                },
            )
            resp.raise_for_status()
            data = resp.json()
            raw_response = data.get("message", {}).get("content", "")

    except httpx.TimeoutException:
        error_detail = "Timeout (180s) al procesar imagen con vision model"
        raw_response = ""
    except (httpx.ConnectError, httpx.HTTPError, KeyError, ValueError) as e:
        logger.debug("Vision model connection/data error: %s", str(e))
        error_detail = "Error de conexion con Ollama vision"
        raw_response = ""
    except Exception as e:
        error_detail = "Error de conexion con Ollama vision"
        logger.exception("Error de conexion con Ollama vision inspection=%s", inspection_id)
        raw_response = ""

    if error_detail:
        logger.error("Vision inspect error %s: %s", inspection_id, error_detail)

    # Parsear respuesta
    if raw_response:
        result = _parse_vision_response(raw_response)
    else:
        result = {
            "verdict": "ERROR",
            "confidence": 0.0,
            "defects": [],
            "summary": error_detail or "Sin respuesta del modelo",
            "recommendations": ["Reintentar inspeccion"],
        }

    # Guardar en BD — mapeamos a las columnas reales de quality.vision_inspections
    # (die_id es UNIQUEIDENTIFIER en la tabla; si viene como int desde el form, no se puede
    #  insertar directamente — se omite para evitar error de tipo)
    defect_details_str = json.dumps(result.get("defects", []), ensure_ascii=False)
    company_id = current_user.get("company_id")

    db_id = db.execute_insert_returning_id("""
        INSERT INTO quality.vision_inspections
            (inspected_by, inspection_type, image_path,
             model_used, verdict, confidence_pct,
             defect_details, analysis_text,
             station_id, company_id)
        SELECT
            ?, ?, ?,
            ?, ?, ?,
            ?, ?,
            vs.id, ?
        FROM (SELECT TOP 1 id FROM quality.vision_stations
              WHERE is_active = 1 AND company_id = ? ORDER BY station_code) vs
    """, (
        staff_id, inspection_type, image_path,
        OLLAMA_MODEL_VISION, result["verdict"], result["confidence"],
        defect_details_str, result.get("summary", ""),
        company_id,
        company_id,
    ))

    return {
        "id": db_id,
        "inspection_uuid": inspection_id,
        "inspection_type": inspection_type,
        "verdict": result["verdict"],
        "confidence": result["confidence"],
        "defects": result.get("defects", []),
        "summary": result.get("summary", ""),
        "recommendations": result.get("recommendations", []),
        "image_filename": filename,
        "model": OLLAMA_MODEL_VISION,
        "error": error_detail,
    }



# ── GET /vision/inspections ─────────────────────────────────────────────────

@router.get("/vision/inspections")
@rls_required("ai.vision_inspections")
@catch_api_errors
async def list_inspections(
    inspection_type: Optional[str] = Query(None),
    verdict: Optional[str] = Query(None),
    pagination: PaginationParams = Depends(get_pagination),
    current_user: dict = Depends(get_current_user),
):
    """Lista inspecciones visuales recientes (paginadas, con filtros)."""
    conditions = ["1=1"]
    params: list = []

    if inspection_type:
        conditions.append("v.inspection_type = ?")
        params.append(inspection_type)
    if verdict:
        conditions.append("v.verdict = ?")
        params.append(verdict)

    where = " AND ".join(conditions)

    total = db.execute_scalar(
        "SELECT COUNT(*) FROM quality.vision_inspections v WHERE {}".format(where),
        tuple(params) if params else None,
    )

    base_sql = """
        SELECT v.id,
               CAST(v.id AS NVARCHAR(36)) AS inspection_uuid,
               v.inspection_type, v.verdict,
               v.confidence_pct AS confidence,
               v.analysis_text AS summary,
               v.image_path AS image_filename,
               v.die_id,
               CAST(NULL AS INT) AS manufacturing_order_id,
               (st.first_name + ' ' + st.last_name) AS inspector_name,
               FORMAT(v.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
        FROM quality.vision_inspections v
        LEFT JOIN box00_adn.staff st ON st.id = v.inspected_by
        WHERE {}
        ORDER BY v.created_at DESC
    """.format(where)
    rows = db.execute_query(
        paginate_query(base_sql, pagination),
        tuple(params) if params else None,
    )
    return paginated_response(rows, total or 0, pagination)


# ── GET /vision/inspections/{id} ────────────────────────────────────────────

@router.get("/vision/inspections/{inspection_id}")
@rls_required("ai.vision_inspections")
@catch_api_errors
async def get_inspection(
    inspection_id: str,
    current_user: dict = Depends(get_current_user),
):
    """Obtiene el detalle completo de una inspeccion visual."""
    rows = db.execute_query("""
        SELECT v.id,
               CAST(v.id AS NVARCHAR(36)) AS inspection_uuid,
               v.inspected_by AS staff_id,
               v.inspection_type,
               v.image_path,
               v.image_path AS image_filename,
               CAST(NULL AS INT) AS image_size_bytes,
               v.model_used, v.verdict,
               v.confidence_pct AS confidence,
               v.defect_details AS defects_json,
               v.analysis_text AS summary,
               CAST(NULL AS NVARCHAR(MAX)) AS recommendations_json,
               v.die_id,
               CAST(NULL AS INT) AS manufacturing_order_id,
               CAST(NULL AS NVARCHAR(MAX)) AS raw_response,
               CAST(NULL AS NVARCHAR(2000)) AS error_detail,
               (st.first_name + ' ' + st.last_name) AS inspector_name,
               FORMAT(v.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
        FROM quality.vision_inspections v
        LEFT JOIN box00_adn.staff st ON st.id = v.inspected_by
        WHERE v.id = ?
    """, (inspection_id,))

    if not rows:
        raise HTTPException(status_code=404, detail="Inspeccion no encontrada")

    row = rows[0]

    # Parsear JSON fields
    defects = []
    recommendations = []
    try:
        defects = json.loads(row.get("defects_json") or "[]")
    except (json.JSONDecodeError, ValueError, TypeError) as e:
        logger.debug("Vision JSON parse fallback: %s", e)
    try:
        recommendations = json.loads(row.get("recommendations_json") or "[]")
    except (json.JSONDecodeError, ValueError, TypeError) as e:
        logger.debug("Vision JSON parse fallback: %s", e)

    return {
        "id": row["id"],
        "inspection_uuid": row["inspection_uuid"],
        "inspection_type": row["inspection_type"],
        "image_filename": row["image_filename"],
        "image_size_bytes": row["image_size_bytes"],
        "model_used": row["model_used"],
        "verdict": row["verdict"],
        "confidence": row["confidence"],
        "defects": defects,
        "summary": row["summary"],
        "recommendations": recommendations,
        "die_id": row["die_id"],
        "manufacturing_order_id": row["manufacturing_order_id"],
        "inspector_name": row["inspector_name"],
        "error": row["error_detail"],
        "created_at": row["created_at"],
    }


# ── GET /vision/defect-patterns ─────────────────────────────────────────────

@router.get("/vision/defect-patterns")
@rls_required("ai.vision_inspections")
@catch_api_errors
async def list_defect_patterns(
    current_user: dict = Depends(get_current_user),
):
    """Lista patrones de defectos conocidos registrados en la BD."""
    try:
        rows = db.execute_query("""
            SELECT id, defect_code, defect_name, category, severity_default,
                   description, detection_method, corrective_action,
                   occurrences_total,
                   FORMAT(created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
            FROM ai.defect_patterns
            WHERE is_active = 1
            ORDER BY occurrences_total DESC, defect_name
        """)
    except (KeyError, TypeError, AttributeError) as e:
        logger.debug("Defect patterns data error: %s", str(e))
        # Tabla puede no existir aun; devolver lista estatica
        rows = [
            {"defect_code": "CRACK", "defect_name": "Grieta", "category": "surface", "severity_default": "critical"},
            {"defect_code": "SCRATCH", "defect_name": "Rayaduras", "category": "surface", "severity_default": "minor"},
            {"defect_code": "POROSITY", "defect_name": "Porosidad", "category": "surface", "severity_default": "major"},
            {"defect_code": "BURR", "defect_name": "Rebaba", "category": "dimensional", "severity_default": "minor"},
            {"defect_code": "DEFORMATION", "defect_name": "Deformacion", "category": "dimensional", "severity_default": "major"},
            {"defect_code": "COATING_LOSS", "defect_name": "Desprendimiento recubrimiento", "category": "coating", "severity_default": "major"},
            {"defect_code": "RUST", "defect_name": "Corrosion/Oxidacion", "category": "raw_material", "severity_default": "critical"},
            {"defect_code": "WRINKLE", "defect_name": "Pliegue/Arruga", "category": "surface", "severity_default": "major"},
            {"defect_code": "DIE_EROSION", "defect_name": "Erosion de filo de troquel", "category": "die_wear", "severity_default": "critical"},
            {"defect_code": "TOOL_MARK", "defect_name": "Marca de herramienta", "category": "surface", "severity_default": "cosmetic"},
        ]

    return {"defect_patterns": rows, "total": len(rows)}


# ── GET /vision/stats ───────────────────────────────────────────────────────

@router.get("/vision/stats")
@rls_required("ai.vision_inspections")
@catch_api_errors
async def vision_stats(
    days: int = Query(30, ge=1, le=365, description="Periodo en dias"),
    current_user: dict = Depends(get_current_user),
):
    """Estadisticas de inspecciones visuales del periodo indicado."""
    try:
        summary = db.execute_query("""
            SELECT
                COUNT(*) AS total_inspections,
                SUM(CASE WHEN verdict = 'PASS' THEN 1 ELSE 0 END) AS pass_count,
                SUM(CASE WHEN verdict = 'FAIL' THEN 1 ELSE 0 END) AS fail_count,
                SUM(CASE WHEN verdict = 'REVIEW' THEN 1 ELSE 0 END) AS review_count,
                SUM(CASE WHEN verdict = 'ERROR' THEN 1 ELSE 0 END) AS error_count,
                AVG(confidence_pct) AS avg_confidence,
                COUNT(DISTINCT inspected_by) AS unique_inspectors
            FROM quality.vision_inspections
            WHERE created_at >= DATEADD(day, -?, GETDATE())
        """, (days,))

        by_type = db.execute_query("""
            SELECT inspection_type,
                   COUNT(*) AS count,
                   SUM(CASE WHEN verdict = 'FAIL' THEN 1 ELSE 0 END) AS fail_count,
                   AVG(confidence_pct) AS avg_confidence
            FROM quality.vision_inspections
            WHERE created_at >= DATEADD(day, -?, GETDATE())
            GROUP BY inspection_type
            ORDER BY count DESC
        """, (days,))

        by_day = db.execute_query("""
            SELECT FORMAT(created_at, 'yyyy-MM-dd') AS date,
                   COUNT(*) AS count,
                   SUM(CASE WHEN verdict = 'PASS' THEN 1 ELSE 0 END) AS pass_count,
                   SUM(CASE WHEN verdict = 'FAIL' THEN 1 ELSE 0 END) AS fail_count
            FROM quality.vision_inspections
            WHERE created_at >= DATEADD(day, -?, GETDATE())
            GROUP BY FORMAT(created_at, 'yyyy-MM-dd')
            ORDER BY date DESC
        """, (days,))

    except (KeyError, TypeError, IndexError) as e:
        logger.debug("Vision stats data structure error: %s", str(e))
        return {
            "period_days": days,
            "summary": {"total_inspections": 0},
            "by_type": [],
            "by_date": [],
            "error": "Data structure error",
        }
    except Exception as e:
        _log_exception_safely("Vision stats query", e)
        logger.warning("VISION_STATS_QUERY_FAILED - returning empty stats (may indicate BD issue)")
        return {
            "period_days": days,
            "summary": {"total_inspections": 0},
            "by_type": [],
            "by_day": [],
        }

    return {
        "period_days": days,
        "summary": summary[0] if summary else {"total_inspections": 0},
        "by_type": by_type,
        "by_day": by_day,
        "inspection_types": INSPECTION_TYPES,
    }
