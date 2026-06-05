"""
Rutas API para Diseno de Banda (Strip Design) — PaverBD v27 (Migracion 021)
Departamento: Ingenieria

Incluye:
  - CRUD completo strip_designs
  - Aprobacion y registro de calidad
  - Busqueda de similitud (DNA Match)
  - Upload imagen del diseno
  - Propuesta IA basada en disenos similares (Ollama)
"""

import os
import io
import csv
import re
import logging
import json
import base64
import time
from typing import Optional, List
from uuid import UUID, uuid4
from datetime import datetime

import httpx
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.config import settings
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

OLLAMA_BASE = "http://127.0.0.1:11434"
OLLAMA_MODEL_EXPERTS = "paverbd-experts:7b"

# Campos permitidos en UPDATE para evitar inyeccion SQL
_SD_UPDATE_FIELDS = {
    "die_id", "product_id", "num_stages", "strip_width_mm", "progression_mm",
    "material_thickness_mm", "material_grade", "material_utilization_pct",
    "scrap_pct", "parts_per_stroke", "stages_json", "pilots_json",
    "scrap_bridges_json", "press_force_kn", "press_speed_spm",
    "visi_file_path", "visi_file_hash", "strip_image_path",
    "design_rationale", "design_version", "status",
}

# ═══════════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ═══════════════════════════════════════════════════════════════════════════════

class StripDesignCreate(BaseModel):
    die_id: str
    product_id: Optional[str] = None
    company_id: Optional[str] = None
    num_stages: int = Field(..., ge=1)
    strip_width_mm: float = Field(..., gt=0)
    progression_mm: float = Field(..., gt=0)
    material_thickness_mm: float = Field(..., gt=0)
    material_grade: Optional[str] = None
    material_utilization_pct: Optional[float] = None
    scrap_pct: Optional[float] = None
    parts_per_stroke: int = 1
    stages_json: Optional[str] = None
    pilots_json: Optional[str] = None
    scrap_bridges_json: Optional[str] = None
    press_force_kn: Optional[float] = None
    press_speed_spm: Optional[int] = None
    visi_file_path: Optional[str] = None
    visi_file_hash: Optional[str] = None
    strip_image_path: Optional[str] = None
    designed_by: Optional[str] = None
    design_version: int = 1
    based_on_design_id: Optional[str] = None
    design_rationale: Optional[str] = None

class StripDesignUpdate(BaseModel):
    die_id: Optional[str] = None
    product_id: Optional[str] = None
    num_stages: Optional[int] = None
    strip_width_mm: Optional[float] = None
    progression_mm: Optional[float] = None
    material_thickness_mm: Optional[float] = None
    material_grade: Optional[str] = None
    material_utilization_pct: Optional[float] = None
    scrap_pct: Optional[float] = None
    parts_per_stroke: Optional[int] = None
    stages_json: Optional[str] = None
    pilots_json: Optional[str] = None
    scrap_bridges_json: Optional[str] = None
    press_force_kn: Optional[float] = None
    press_speed_spm: Optional[int] = None
    visi_file_path: Optional[str] = None
    visi_file_hash: Optional[str] = None
    strip_image_path: Optional[str] = None
    design_rationale: Optional[str] = None
    design_version: Optional[int] = None
    status: Optional[str] = None

class QualityOutcome(BaseModel):
    quality_outcome: str = Field(..., pattern=r"^(ok|con_problemas|rediseniado)$")
    quality_notes: Optional[str] = None
    problems_detected: Optional[str] = None

class IAProposalRequest(BaseModel):
    material_grade: str
    thickness_mm: float
    part_description: Optional[str] = None
    product_id: Optional[str] = None

# ═══════════════════════════════════════════════════════════════════════════════
# ENDPOINTS
# ═══════════════════════════════════════════════════════════════════════════════

@router.get("/")
@catch_api_errors
def list_strip_designs(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    die_id: Optional[str] = None,
    material_grade: Optional[str] = None,
    num_stages: Optional[int] = None,
    quality_outcome: Optional[str] = None,
    status: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar disenos de banda con filtros y paginacion (RLS por company_id)"""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "sd.")
    conditions = ["sd.is_active = 1"]
    params: list = []

    if die_id:
        conditions.append("sd.die_id = ?")
        params.append(die_id)
    if material_grade:
        conditions.append("sd.material_grade = ?")
        params.append(material_grade)
    if num_stages:
        conditions.append("sd.num_stages = ?")
        params.append(num_stages)
    if quality_outcome:
        conditions.append("sd.quality_outcome = ?")
        params.append(quality_outcome)
    if status:
        conditions.append("sd.status = ?")
        params.append(status)
    if search:
        conditions.append("(d.die_number LIKE ? OR sd.material_grade LIKE ? OR sd.design_rationale LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%", f"%{search}%"])

    where = " AND ".join(conditions)

    count_sql = f"""
        SELECT COUNT(*) AS total
        FROM engineering.strip_designs sd
        JOIN engineering.dies d ON d.id = sd.die_id
        WHERE {where}
    """
    total = db.execute_scalar(count_sql, params)

    offset = (page - 1) * page_size
    sql = f"""
        SELECT sd.id, sd.die_id, d.die_number, sd.num_stages,
               sd.strip_width_mm, sd.progression_mm,
               sd.material_thickness_mm, sd.material_grade,
               sd.material_utilization_pct, sd.scrap_pct,
               sd.parts_per_stroke, sd.press_force_kn, sd.press_speed_spm,
               sd.quality_outcome, sd.status, sd.design_version,
               sd.strip_image_path,
               CONCAT(s.first_name, ' ', s.last_name) AS disenador,
               comp.name AS empresa,
               sd.created_at, sd.modified_at
        FROM engineering.strip_designs sd
        JOIN engineering.dies d ON d.id = sd.die_id
        JOIN box00_adn.companies comp ON comp.id = sd.company_id
        LEFT JOIN box00_adn.staff s ON s.id = sd.designed_by
        WHERE {where}
        AND {rls_sql}
        ORDER BY sd.modified_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    items = db.execute_query(sql, params)

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/search-similar")
@catch_api_errors
def search_similar(
    material_grade: Optional[str] = None,
    thickness_mm: Optional[float] = None,
    num_stages: Optional[int] = None,
    limit: int = Query(10, ge=1, le=50),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Buscar disenos similares por material + espesor + n etapas (+-1)"""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "sd.")
    conditions = ["sd.is_active = 1"]
    params: list = []

    if material_grade:
        conditions.append("sd.material_grade = ?")
        params.append(material_grade)
    if thickness_mm is not None:
        conditions.append("ABS(sd.material_thickness_mm - ?) <= 0.5")
        params.append(thickness_mm)
    if num_stages is not None:
        conditions.append("ABS(sd.num_stages - ?) <= 1")
        params.append(num_stages)

    where = " AND ".join(conditions)

    sql = f"""
        SELECT TOP(?) sd.id, d.die_number, sd.num_stages,
               sd.strip_width_mm, sd.progression_mm,
               sd.material_thickness_mm, sd.material_grade,
               sd.material_utilization_pct, sd.quality_outcome,
               sd.design_version, sd.design_rationale,
               sd.press_force_kn, sd.parts_per_stroke,
               CONCAT(s.first_name, ' ', s.last_name) AS disenador,
               sd.created_at
        FROM engineering.strip_designs sd
        JOIN engineering.dies d ON d.id = sd.die_id
        LEFT JOIN box00_adn.staff s ON s.id = sd.designed_by
        WHERE {where}
        AND {rls_sql}
        ORDER BY sd.quality_outcome DESC, sd.material_utilization_pct DESC
    """
    params.insert(0, limit)
    items = db.execute_query(sql, params)
    return {"items": items, "total": len(items)}

OLLAMA_MODEL_VISION = "llama3.2-vision:latest"

# Extensiones aceptadas para analisis de archivos de strip design
_SD_IMAGE_EXTS = {'.tif', '.tiff', '.png', '.jpg', '.jpeg'}
_SD_CSV_EXTS = {'.csv'}
_SD_PDF_EXTS = {'.pdf'}
_SD_WKF_EXTS = {'.wkf'}
_SD_ALL_EXTS = _SD_IMAGE_EXTS | _SD_CSV_EXTS | _SD_PDF_EXTS | _SD_WKF_EXTS

# Colores VISI para clasificar componentes de troquel en CSV
_VISI_WIRE_EDM_COLORS = {
    'rojo', 'red', 'amarillo', 'yellow', 'magenta', 'rosa', 'pink',
    'naranja', 'orange', 'morado', 'purple', 'violeta', 'violet',
}
_VISI_COMPONENT_KEYWORDS = {
    'postizo': 'postizo_corte',
    'punzon': 'punzon',
    'insert': 'postizo_corte',
    'punch': 'punzon',
    'pilot': 'piloto',
    'stripper': 'pisador',
    'die': 'matriz',
    'lifter': 'elevador',
    'pad': 'pad',
    'cam': 'carro',
    'spring': 'muelle',
    'guide': 'guia',
    'normalizado': 'normalizado',
    'standard': 'normalizado',
}

@catch_api_errors
def _parse_csv_components(raw_content: bytes) -> dict:
    """Parsea un CSV de componentes de troquel (exportado desde VISI).
    Extrae: numero de componentes, perimetro de corte, clasificacion."""
    result = {
        "components_count": 0,
        "components_summary": "",
        "wire_edm_perimeter_mm": 0.0,
        "component_types": {},
    }
    try:
        text = raw_content.decode('utf-8', errors='replace')
        reader = csv.reader(io.StringIO(text), delimiter=';')
        rows = list(reader)
        if not rows:
            reader = csv.reader(io.StringIO(text), delimiter=',')
            rows = list(reader)
        if not rows:
            return result

        # Detectar header
        header = [h.strip().lower() for h in rows[0]]
        data_rows = rows[1:]
        result["components_count"] = len(data_rows)

        # Buscar columnas relevantes
        name_col = next((i for i, h in enumerate(header) if any(k in h for k in ['name', 'nombre', 'component', 'descripcion'])), None)
        perim_col = next((i for i, h in enumerate(header) if any(k in h for k in ['perim', 'perimeter', 'contorno', 'length'])), None)
        color_col = next((i for i, h in enumerate(header) if any(k in h for k in ['color', 'colour'])), None)
        mat_col = next((i for i, h in enumerate(header) if any(k in h for k in ['material', 'acero', 'steel'])), None)

        type_counts: dict = {}
        total_perim = 0.0
        detected_material = None

        for row in data_rows:
            # Clasificar por nombre
            if name_col is not None and name_col < len(row):
                comp_name = row[name_col].lower()
                classified = False
                for keyword, comp_type in _VISI_COMPONENT_KEYWORDS.items():
                    if keyword in comp_name:
                        type_counts[comp_type] = type_counts.get(comp_type, 0) + 1
                        classified = True
                        break
                if not classified:
                    type_counts['otro'] = type_counts.get('otro', 0) + 1

            # Perimetro de corte por hilo (si color indica wire EDM)
            if perim_col is not None and perim_col < len(row):
                try:
                    perim_val = float(row[perim_col].replace(',', '.'))
                    is_wire = True  # por defecto sumar todo
                    if color_col is not None and color_col < len(row):
                        color = row[color_col].strip().lower()
                        is_wire = any(c in color for c in _VISI_WIRE_EDM_COLORS)
                    if is_wire:
                        total_perim += perim_val
                except (ValueError, IndexError):
                    pass

            # Material
            if mat_col is not None and mat_col < len(row) and not detected_material:
                mat_val = row[mat_col].strip()
                if mat_val:
                    detected_material = mat_val

        result["wire_edm_perimeter_mm"] = round(total_perim, 1)
        result["component_types"] = type_counts

        # Summary
        summary_parts = []
        for ct, cnt in sorted(type_counts.items(), key=lambda x: -x[1]):
            summary_parts.append(f"{cnt} {ct}")
        result["components_summary"] = ", ".join(summary_parts)

        if detected_material:
            result["detected_material"] = detected_material

    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("CSV parsing: data processing — %s", e)
    except Exception as e:
        logger.exception("CSV parsing: unexpected error")

    return result

@catch_api_errors
def _extract_die_number_from_filename(filename: str) -> Optional[str]:
    """Intenta extraer un numero de troquel M-XXXX del nombre del archivo."""
    match = re.search(r'M-[\dA-Z][\dA-Z\-]{2,10}', filename, re.IGNORECASE)
    return match.group(0).upper() if match else None

@catch_api_errors
async def _analyze_image_with_vision(raw_content: bytes, filename: str) -> dict:
    """Envia imagen a llama3.2-vision para leer el cajetin del plano."""
    try:
        from PIL import Image
        buf_in = io.BytesIO(raw_content)
        img = Image.open(buf_in)
        max_dim = max(img.size)
        if max_dim > 2048:
            scale = 2048 / max_dim
            img = img.resize((int(img.size[0] * scale), int(img.size[1] * scale)), Image.LANCZOS)
        img = img.convert('RGB')
        buf_out = io.BytesIO()
        img.save(buf_out, format='PNG')
        img_b64 = base64.b64encode(buf_out.getvalue()).decode()
    except (ImportError, AttributeError, ValueError, TypeError) as e:
        logger.debug("Image processing: PIL conversion %s — %s", filename, e)
        img_b64 = base64.b64encode(raw_content).decode()
    except Exception as e:
        logger.exception("Image processing: %s — unexpected error", filename)
        img_b64 = base64.b64encode(raw_content).decode()

    prompt = (
        "Lee el cajetin (title block) de este plano de troquel de estampacion progresivo. "
        "Extrae SOLO datos que veas escritos en el plano. "
        "Responde UNICAMENTE con un JSON valido, sin texto adicional:\n"
        '{"descripcion_pieza": "...", "referencia_pieza": "...", "cliente": "...", '
        '"material": "...", "espesor_mm": null, "num_etapas": null, '
        '"paso_mm": null, "ancho_banda_mm": null}'
    )

    result = {}
    try:
        async with httpx.AsyncClient(timeout=600.0) as client:
            payload = {
                "model": OLLAMA_MODEL_VISION,
                "prompt": prompt,
                "images": [img_b64],
                "stream": False,
            }
            resp = await client.post(f"{OLLAMA_BASE}/api/generate", json=payload)
            resp.raise_for_status()
            answer = resp.json().get("response", "")
            # Extraer JSON
            json_match = re.search(r'\{[\s\S]*?\}', answer)
            if json_match:
                result = json.loads(json_match.group(0))
    except (httpx.TimeoutException, httpx.ConnectError, httpx.HTTPError) as e:
        logger.debug("Vision analysis: %s — network error: %s", filename, type(e).__name__)
    except (ValueError, KeyError, TypeError, IndexError, json.JSONDecodeError) as e:
        logger.debug("Vision analysis: %s — response parsing error: %s", filename, e)
    except Exception as e:
        logger.exception("Vision analysis: %s — unexpected error", filename)

    return result

@catch_api_errors
async def _analyze_pdf_with_ia(raw_content: bytes, filename: str) -> dict:
    """Extrae texto del PDF y lo envia al modelo experto para extraer datos."""
    text_content = ""
    try:
        from PyPDF2 import PdfReader
        reader = PdfReader(io.BytesIO(raw_content))
        for page in reader.pages[:20]:
            t = page.extract_text()
            if t:
                text_content += t + "\n"
    except (ImportError, AttributeError) as e:
        logger.debug("PDF analysis: %s — import error: %s", filename, e)
        return {}
    except (ValueError, TypeError, KeyError, IndexError) as e:
        logger.debug("PDF analysis: %s — parsing error: %s", filename, e)
        return {}
    except Exception as e:
        logger.exception("PDF analysis: %s — unexpected error", filename)
        return {}

    if not text_content.strip():
        return {}

    prompt = (
        "Eres un experto en troqueles de estampacion progresivo del Grupo Paver. "
        "Analiza este texto extraido de un documento PDF y extrae datos del diseno de banda. "
        "Responde UNICAMENTE con un JSON valido, sin texto adicional:\n"
        '{"descripcion_pieza": "...", "referencia_pieza": "...", "cliente": "...", '
        '"material": "...", "espesor_mm": null, "num_etapas": null, '
        '"paso_mm": null, "ancho_banda_mm": null}\n\n'
        f"TEXTO DEL PDF:\n{text_content[:10000]}"
    )

    result = {}
    try:
        async with httpx.AsyncClient(timeout=120.0) as client:
            payload = {
                "model": OLLAMA_MODEL_EXPERTS,
                "prompt": prompt,
                "stream": False,
                "options": {"temperature": 0.3, "num_predict": 512},
            }
            resp = await client.post(f"{OLLAMA_BASE}/api/generate", json=payload)
            resp.raise_for_status()
            answer = resp.json().get("response", "")
            json_match = re.search(r'\{[\s\S]*?\}', answer)
            if json_match:
                result = json.loads(json_match.group(0))
    except (httpx.TimeoutException, httpx.ConnectError, httpx.HTTPError) as e:
        logger.debug("PDF IA analysis: %s — network error: %s", filename, type(e).__name__)
    except (ValueError, KeyError, TypeError, IndexError, json.JSONDecodeError) as e:
        logger.debug("PDF IA analysis: %s — response parsing error: %s", filename, e)
    except Exception as e:
        logger.exception("PDF IA analysis: %s — unexpected error", filename)

    return result

@router.post("/analyze-files")
@catch_api_errors
async def analyze_strip_design_files(
    files: List[UploadFile] = File(..., description="Archivos del diseno de banda (max 5)"),
    current_user: dict = Depends(get_current_user),
):
    """Analiza hasta 5 archivos de strip design y extrae datos automaticamente.

    Tipos soportados:
    - CSV: parseo de componentes VISI (perimetro corte hilo, clasificacion)
    - TIF/PNG/JPG: vision IA lee cajetin del plano
    - PDF: extrae texto y la IA busca datos del diseno
    - WKF: archivo binario VISI, se registra como referencia sin analizar
    """
    if len(files) > 5:
        raise HTTPException(status_code=400, detail="Maximo 5 archivos")

    start_time = time.time()

    # Datos combinados de todos los archivos
    extracted: dict = {
        "descripcion_pieza": None,
        "referencia_pieza": None,
        "cliente": None,
        "material_grade": None,
        "material_thickness_mm": None,
        "num_stages": None,
        "strip_width_mm": None,
        "progression_mm": None,
        "components_count": None,
        "components_summary": None,
        "wire_edm_perimeter_mm": None,
    }
    confidence: dict = {}
    source_files: list = []
    file_details: list = []
    ia_errors: list = []

    # Guardar archivos
    staff_id = current_user.get("staff_id", "unknown")
    timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
    upload_dir = os.path.join(settings.STORAGE_ROOT, "strip_design_analysis", str(staff_id), timestamp)
    os.makedirs(upload_dir, exist_ok=True)

    for file in files:
        if not file.filename:
            continue

        raw_content = await file.read()
        if len(raw_content) == 0:
            continue
        if len(raw_content) > 50 * 1024 * 1024:
            ia_errors.append(f"{file.filename}: archivo demasiado grande (max 50MB)")
            continue

        ext = os.path.splitext(file.filename)[1].lower()
        if ext not in _SD_ALL_EXTS:
            ia_errors.append(f"{file.filename}: tipo no soportado ({ext})")
            continue

        # Guardar archivo
        file_path = os.path.join(upload_dir, file.filename)
        try:
            with open(file_path, "wb") as f:
                f.write(raw_content)
        except OSError:
            ia_errors.append(f"{file.filename}: error al guardar")
            continue

        source_files.append(file.filename)
        file_info = {"name": file.filename, "size_bytes": len(raw_content), "type": ext}

        # Detectar troquel del nombre de archivo
        die_ref = _extract_die_number_from_filename(file.filename)
        if die_ref and not extracted.get("die_reference"):
            extracted["die_reference"] = die_ref
            confidence["die_reference"] = "high"

        # Procesar segun tipo
        if ext in _SD_CSV_EXTS:
            csv_data = _parse_csv_components(raw_content)
            if csv_data.get("components_count"):
                extracted["components_count"] = csv_data["components_count"]
                extracted["components_summary"] = csv_data.get("components_summary")
                confidence["components_count"] = "high"
                confidence["components_summary"] = "high"
            if csv_data.get("wire_edm_perimeter_mm"):
                extracted["wire_edm_perimeter_mm"] = csv_data["wire_edm_perimeter_mm"]
                confidence["wire_edm_perimeter_mm"] = "high"
            if csv_data.get("detected_material") and not extracted["material_grade"]:
                extracted["material_grade"] = csv_data["detected_material"]
                confidence["material_grade"] = "medium"
            file_info["analysis"] = "csv_parsed"

        elif ext in _SD_IMAGE_EXTS:
            vision_data = await _analyze_image_with_vision(raw_content, file.filename)
            if vision_data:
                if vision_data.get("descripcion_pieza") and not extracted["descripcion_pieza"]:
                    extracted["descripcion_pieza"] = vision_data["descripcion_pieza"]
                    confidence["descripcion_pieza"] = "medium"
                if vision_data.get("referencia_pieza") and not extracted["referencia_pieza"]:
                    extracted["referencia_pieza"] = vision_data["referencia_pieza"]
                    confidence["referencia_pieza"] = "medium"
                if vision_data.get("cliente") and not extracted["cliente"]:
                    extracted["cliente"] = vision_data["cliente"]
                    confidence["cliente"] = "low"
                if vision_data.get("material") and not extracted["material_grade"]:
                    extracted["material_grade"] = vision_data["material"]
                    confidence["material_grade"] = "medium"
                if vision_data.get("espesor_mm") and not extracted["material_thickness_mm"]:
                    try:
                        extracted["material_thickness_mm"] = float(vision_data["espesor_mm"])
                        confidence["material_thickness_mm"] = "medium"
                    except (ValueError, TypeError):
                        pass
                if vision_data.get("num_etapas") and not extracted["num_stages"]:
                    try:
                        extracted["num_stages"] = int(vision_data["num_etapas"])
                        confidence["num_stages"] = "medium"
                    except (ValueError, TypeError):
                        pass
                if vision_data.get("paso_mm") and not extracted["progression_mm"]:
                    try:
                        extracted["progression_mm"] = float(vision_data["paso_mm"])
                        confidence["progression_mm"] = "medium"
                    except (ValueError, TypeError):
                        pass
                if vision_data.get("ancho_banda_mm") and not extracted["strip_width_mm"]:
                    try:
                        extracted["strip_width_mm"] = float(vision_data["ancho_banda_mm"])
                        confidence["strip_width_mm"] = "medium"
                    except (ValueError, TypeError):
                        pass
                file_info["analysis"] = "vision_completed"
            else:
                file_info["analysis"] = "vision_no_data"
                ia_errors.append(f"{file.filename}: vision no pudo extraer datos del cajetin")

        elif ext in _SD_PDF_EXTS:
            pdf_data = await _analyze_pdf_with_ia(raw_content, file.filename)
            if pdf_data:
                if pdf_data.get("descripcion_pieza") and not extracted["descripcion_pieza"]:
                    extracted["descripcion_pieza"] = pdf_data["descripcion_pieza"]
                    confidence["descripcion_pieza"] = "medium"
                if pdf_data.get("referencia_pieza") and not extracted["referencia_pieza"]:
                    extracted["referencia_pieza"] = pdf_data["referencia_pieza"]
                    confidence["referencia_pieza"] = "low"
                if pdf_data.get("cliente") and not extracted["cliente"]:
                    extracted["cliente"] = pdf_data["cliente"]
                    confidence["cliente"] = "low"
                if pdf_data.get("material") and not extracted["material_grade"]:
                    extracted["material_grade"] = pdf_data["material"]
                    confidence["material_grade"] = "low"
                if pdf_data.get("espesor_mm") and not extracted["material_thickness_mm"]:
                    try:
                        extracted["material_thickness_mm"] = float(pdf_data["espesor_mm"])
                        confidence["material_thickness_mm"] = "low"
                    except (ValueError, TypeError):
                        pass
                file_info["analysis"] = "pdf_analyzed"
            else:
                file_info["analysis"] = "pdf_no_data"

        elif ext in _SD_WKF_EXTS:
            file_info["analysis"] = "wkf_reference_only"

        file_details.append(file_info)

    # Limpiar nulos del extracted
    extracted_clean = {k: v for k, v in extracted.items() if v is not None}

    elapsed_ms = int((time.time() - start_time) * 1000)

    logger.info(
        "Strip design files analyzed: %d files, %d fields extracted in %dms by %s",
        len(source_files), len(extracted_clean), elapsed_ms, staff_id,
    )

    return {
        "extracted_data": extracted_clean,
        "source_files": source_files,
        "file_details": file_details,
        "confidence": confidence,
        "ia_status": "completado" if extracted_clean else "sin_datos",
        "ia_errors": ia_errors,
        "analysis_duration_ms": elapsed_ms,
        "storage_path": upload_dir,
    }

@router.get("/ia-proposal")
@catch_api_errors
async def ia_proposal(
    material_grade: str = Query(...),
    thickness_mm: float = Query(...),
    part_description: Optional[str] = None,
    product_id: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """IA propone diseno basado en pieza similar. Usa paverbd-experts:7b."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "sd.")
    # 1. Buscar disenos similares en BD
    similar_sql = f"""
        SELECT TOP(5) sd.id, d.die_number, sd.num_stages,
               sd.strip_width_mm, sd.progression_mm,
               sd.material_thickness_mm, sd.material_grade,
               sd.material_utilization_pct, sd.scrap_pct,
               sd.parts_per_stroke, sd.press_force_kn, sd.press_speed_spm,
               sd.quality_outcome, sd.stages_json, sd.design_rationale,
               CONCAT(s.first_name, ' ', s.last_name) AS disenador
        FROM engineering.strip_designs sd
        JOIN engineering.dies d ON d.id = sd.die_id
        LEFT JOIN box00_adn.staff s ON s.id = sd.designed_by
        WHERE sd.is_active = 1
          AND sd.material_grade = ?
          AND ABS(sd.material_thickness_mm - ?) <= 0.5
          AND {rls_sql}
        ORDER BY
            CASE sd.quality_outcome WHEN 'ok' THEN 1 WHEN 'con_problemas' THEN 2 ELSE 3 END,
            sd.material_utilization_pct DESC
    """
    similar = db.execute_query(similar_sql, [material_grade, thickness_mm] + rls_params)

    # 2. Construir contexto para la IA
    context_lines = []
    for i, ref in enumerate(similar, 1):
        context_lines.append(
            f"Ref {i}: Troquel {ref.get('die_number')}, {ref.get('num_stages')} etapas, "
            f"ancho={ref.get('strip_width_mm')}mm, paso={ref.get('progression_mm')}mm, "
            f"aprovechamiento={ref.get('material_utilization_pct')}%, "
            f"calidad={ref.get('quality_outcome')}, "
            f"fuerza={ref.get('press_force_kn')}kN, "
            f"razon: {ref.get('design_rationale') or 'sin notas'}"
        )

    references_text = "\n".join(context_lines) if context_lines else "No hay disenos de referencia."

    prompt = f"""Eres el Experto 25 (Diseno de Troqueles) del Grupo Paver.
Te piden proponer un diseno de banda (strip design) para:
- Material: {material_grade}
- Espesor: {thickness_mm} mm
- Descripcion pieza: {part_description or 'no especificada'}

Disenos de referencia encontrados en la BD:
{references_text}

Proporciona tu propuesta en JSON con estos campos:
{{
  "num_stages": int,
  "strip_width_mm": float,
  "progression_mm": float,
  "material_utilization_pct": float,
  "press_force_kn": float,
  "press_speed_spm": int,
  "parts_per_stroke": int,
  "stages": [
    {{"stage": 1, "operations": ["pilotaje"], "notes": "..."}},
    ...
  ],
  "rationale": "explicacion breve de por que esta configuracion",
  "warnings": ["advertencia 1", ...]
}}

Responde SOLO con el JSON, sin texto adicional."""

    # 3. Llamar a Ollama
    ia_response = None
    ia_model_used = None
    try:
        async with httpx.AsyncClient(timeout=60.0) as client:
            # Intentar paverbd-experts:7b primero
            for model in [OLLAMA_MODEL_EXPERTS, "qwen2.5-coder:7b"]:
                try:
                    r = await client.post(
                        f"{OLLAMA_BASE}/api/generate",
                        json={"model": model, "prompt": prompt, "stream": False},
                    )
                    if r.status_code == 200:
                        ia_response = r.json().get("response", "")
                        ia_model_used = model
                        break
                except (httpx.TimeoutException, httpx.ConnectError, httpx.HTTPError) as e:
                    logger.debug("IA proposal: model %s — network error: %s", model, type(e).__name__)
                    continue
                except (ValueError, KeyError, TypeError, IndexError, json.JSONDecodeError) as e:
                    logger.debug("IA proposal: model %s — response parsing error: %s", model, e)
                    continue
                except Exception as e:
                    logger.exception("IA proposal: model %s — unexpected error", model)
                    continue
    except (httpx.TimeoutException, httpx.ConnectError) as e:
        logger.debug("IA proposal: Ollama connection — %s", type(e).__name__)
    except Exception as e:
        logger.exception("IA proposal: Ollama communication — unexpected error")

    # 4. Parsear respuesta IA
    proposal = None
    if ia_response:
        # Intentar extraer JSON del response
        try:
            # A veces la IA envuelve el JSON en markdown
            cleaned = ia_response.strip()
            if cleaned.startswith("```"):
                cleaned = cleaned.split("\n", 1)[-1].rsplit("```", 1)[0].strip()
            proposal = json.loads(cleaned)
        except json.JSONDecodeError:
            proposal = {"raw_response": ia_response}

    return {
        "proposal": proposal,
        "model_used": ia_model_used,
        "references": similar,
        "references_count": len(similar),
        "query": {
            "material_grade": material_grade,
            "thickness_mm": thickness_mm,
            "part_description": part_description,
        },
    }

@router.get("/stamping-materials")
@catch_api_errors
def list_stamping_materials(
    family: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """List available stamping sheet materials with mechanical properties.

    Used by the Strip Analyzer to select material for force calculations.
    """
    conditions = ["is_active = 1"]
    params: list = []

    if family:
        conditions.append("material_family = ?")
        params.append(family)
    if search:
        conditions.append("(code LIKE ? OR name LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conditions)
    sql = f"""
        SELECT code, name, material_family,
               tensile_rm_mpa, yield_re_mpa, shear_tau_mpa,
               elongation_pct, density_kg_m3, hardness_hv,
               typical_thickness_min_mm, typical_thickness_max_mm, notes
        FROM engineering.stamping_material_library
        WHERE {where}
        ORDER BY material_family, code
    """
    items = db.execute_query(sql, params)
    families = db.execute_query(
        "SELECT DISTINCT material_family FROM engineering.stamping_material_library WHERE is_active = 1 ORDER BY material_family"
    )
    return {
        "items": items,
        "total": len(items),
        "families": [f['material_family'] for f in families],
    }

@router.get("/{strip_id}")
@catch_api_errors
def get_strip_design(
    strip_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener detalle completo de un diseno de banda"""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "sd.")
    sql = f"""
        SELECT sd.id, sd.die_id, sd.product_id, sd.company_id,
               sd.num_stages, sd.strip_width_mm, sd.progression_mm,
               sd.material_thickness_mm, sd.material_grade,
               sd.material_utilization_pct, sd.scrap_pct,
               sd.parts_per_stroke, sd.stages_json, sd.pilots_json,
               sd.scrap_bridges_json, sd.press_force_kn, sd.press_speed_spm,
               sd.quality_outcome, sd.quality_notes, sd.problems_detected,
               sd.visi_file_path, sd.visi_file_hash, sd.strip_image_path,
               sd.designed_by, sd.design_version, sd.based_on_design_id,
               sd.design_rationale, sd.status,
               sd.cutting_force_kn, sd.drawing_force_kn, sd.stripper_force_kn,
               sd.total_force_kn, sd.required_tonnage, sd.num_holes_detected,
               sd.weight_per_piece_g, sd.step_file_analyzed, sd.analysis_timestamp,
               sd.created_at, sd.created_by, sd.modified_at, sd.modified_by,
               d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS disenador,
               comp.name AS empresa,
               bd.die_number AS based_on_die_number,
               p.name AS product_name, p.internal_code AS product_code
        FROM engineering.strip_designs sd
        JOIN engineering.dies d ON d.id = sd.die_id
        JOIN box00_adn.companies comp ON comp.id = sd.company_id
        LEFT JOIN box00_adn.staff s ON s.id = sd.designed_by
        LEFT JOIN engineering.strip_designs bsd ON bsd.id = sd.based_on_design_id
        LEFT JOIN engineering.dies bd ON bd.id = bsd.die_id
        LEFT JOIN engineering.products p ON p.id = sd.product_id
        WHERE sd.id = ? AND sd.is_active = 1
    AND {rls_sql}
    """
    rows = db.execute_query(sql, [str(strip_id)] + rls_params)
    if not rows:
        raise HTTPException(status_code=404, detail="Diseno de banda no encontrado")
    return rows[0]

@router.post("/", status_code=201)
@catch_api_errors
def create_strip_design(
    body: StripDesignCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear un nuevo diseno de banda"""
    new_id = str(uuid4())
    user_id = current_user.get("staff_id")
    company_id = current_user["company_id"]

    sql = """
        INSERT INTO engineering.strip_designs (
            id, die_id, product_id, company_id,
            num_stages, strip_width_mm, progression_mm,
            material_thickness_mm, material_grade,
            material_utilization_pct, scrap_pct, parts_per_stroke,
            stages_json, pilots_json, scrap_bridges_json,
            press_force_kn, press_speed_spm,
            visi_file_path, visi_file_hash, strip_image_path,
            designed_by, design_version, based_on_design_id,
            design_rationale,
            status, created_by, modified_by
        ) VALUES (
            ?, ?, ?, ?,
            ?, ?, ?,
            ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?,
            'borrador', ?, ?
        )
    """
    params = [
        new_id, body.die_id, body.product_id, company_id,
        body.num_stages, body.strip_width_mm, body.progression_mm,
        body.material_thickness_mm, body.material_grade,
        body.material_utilization_pct, body.scrap_pct, body.parts_per_stroke,
        body.stages_json, body.pilots_json, body.scrap_bridges_json,
        body.press_force_kn, body.press_speed_spm,
        body.visi_file_path, body.visi_file_hash, body.strip_image_path,
        body.designed_by or user_id, body.design_version, body.based_on_design_id,
        body.design_rationale,
        user_id, user_id,
    ]
    db.execute_non_query(sql, params)
    return {"id": new_id, "message": "Diseno de banda creado"}

@router.put("/{strip_id}")
@catch_api_errors
def update_strip_design(
    strip_id: UUID,
    body: StripDesignUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualizar diseno de banda"""
    updates = body.model_dump(exclude_none=True)
    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    safe_updates = {k: v for k, v in updates.items() if k in _SD_UPDATE_FIELDS}
    if not safe_updates:
        raise HTTPException(status_code=400, detail="Campos no permitidos")

    set_clauses = [f"{k} = ?" for k in safe_updates]
    set_clauses.append("modified_at = SYSDATETIME()")
    set_clauses.append("modified_by = ?")
    params = list(safe_updates.values())
    params.append(current_user.get("staff_id"))
    params.append(str(strip_id))

    sql = f"UPDATE engineering.strip_designs SET {', '.join(set_clauses)} WHERE id = ? AND is_active = 1"
    affected = db.execute_non_query(sql, params)
    if affected == 0:
        raise HTTPException(status_code=404, detail="Diseno no encontrado")
    return {"message": "Diseno de banda actualizado"}

@router.post("/{strip_id}/approve")
@catch_api_errors
def approve_strip_design(
    strip_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Aprobar diseno de banda (status → aprobado)"""
    sql = """
        UPDATE engineering.strip_designs
        SET status = 'aprobado', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1 AND status IN ('borrador', 'en_revision')
    """
    affected = db.execute_non_query(sql, [current_user.get("staff_id"), str(strip_id)])
    if affected == 0:
        raise HTTPException(status_code=404, detail="Diseno no encontrado o ya aprobado")
    return {"message": "Diseno aprobado"}

@router.post("/{strip_id}/set-quality")
@catch_api_errors
def set_quality_outcome(
    strip_id: UUID,
    body: QualityOutcome,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Registrar resultado de calidad del diseno (ok/con_problemas/rediseniado)"""
    sql = """
        UPDATE engineering.strip_designs
        SET quality_outcome = ?, quality_notes = ?, problems_detected = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    affected = db.execute_non_query(sql, [
        body.quality_outcome, body.quality_notes, body.problems_detected,
        current_user.get("staff_id"), str(strip_id),
    ])
    if affected == 0:
        raise HTTPException(status_code=404, detail="Diseno no encontrado")
    return {"message": f"Calidad registrada: {body.quality_outcome}"}

@router.post("/{strip_id}/upload-image")
@catch_api_errors
async def upload_strip_image(
    strip_id: UUID,
    file: UploadFile = File(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Subir imagen del diseno de banda"""
    # Verificar que existe
    check = db.execute_query(
        "SELECT id FROM engineering.strip_designs WHERE id = ? AND is_active = 1",
        [str(strip_id)]
    )
    if not check:
        raise HTTPException(status_code=404, detail="Diseno no encontrado")

    # Guardar archivo
    storage_dir = os.path.join(settings.STORAGE_ROOT, "strip_designs")
    os.makedirs(storage_dir, exist_ok=True)

    ext = os.path.splitext(file.filename or "image.png")[1] or ".png"
    filename = f"{strip_id}{ext}"
    filepath = os.path.join(storage_dir, filename)

    content = await file.read()
    with open(filepath, "wb") as f:
        f.write(content)

    # Actualizar ruta en BD
    relative_path = f"strip_designs/{filename}"
    db.execute_non_query(
        "UPDATE engineering.strip_designs SET strip_image_path = ?, modified_at = SYSDATETIME() WHERE id = ?",
        [relative_path, str(strip_id)]
    )

    return {"message": "Imagen subida", "path": relative_path}

# ═══════════════════════════════════════════════════════════════════════════════
# STRIP ANALYZER — STEP-based stamping parameter extraction (M-084)
# ═══════════════════════════════════════════════════════════════════════════════

class StripAnalyzeRequest(BaseModel):
    """Request to analyze a STEP file for stamping parameters."""
    file_path: Optional[str] = None          # server-side path (if already uploaded)
    material_code: Optional[str] = None      # e.g. 'DC04', 'DP600'
    thickness_mm: Optional[float] = Field(None, gt=0, le=20)
    strip_design_id: Optional[str] = None    # link results to existing strip design

@router.post("/analyze-strip")
@catch_api_errors
async def analyze_strip_step(
    material_code: str = Form(None),
    thickness_mm: float = Form(None),
    strip_design_id: str = Form(None),
    file: UploadFile = File(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Analyze a STEP file for stamping parameters.

    Upload a STEP file (or provide server path) and optionally specify material
    and thickness. Returns full strip analysis: dimensions, holes, forces, tonnage,
    material utilization, and press recommendation.
    """
    from app.services.strip_analyzer_service import strip_analyzer

    step_path = None

    # If file uploaded, save it temporarily
    if file and file.filename:
        ext = os.path.splitext(file.filename)[1].lower()
        if ext not in ('.step', '.stp'):
            raise HTTPException(400, "Solo se aceptan archivos STEP (.step, .stp)")

        storage_dir = os.path.join(settings.STORAGE_ROOT, "strip_designs", "step_analysis")
        os.makedirs(storage_dir, exist_ok=True)

        safe_name = re.sub(r'[^\w\-.]', '_', file.filename)
        step_path = os.path.join(storage_dir, safe_name)
        content = await file.read()
        with open(step_path, "wb") as f:
            f.write(content)

    if not step_path:
        raise HTTPException(400, "Debe proporcionar un archivo STEP")

    # Try to load material props from DB library first
    material_props = None
    if material_code:
        row = db.execute_query(
            "SELECT code, name, tensile_rm_mpa, yield_re_mpa, shear_tau_mpa, "
            "elongation_pct, density_kg_m3 "
            "FROM engineering.stamping_material_library WHERE code = ? AND is_active = 1",
            [material_code.upper()]
        )
        if row:
            material_props = row[0]

    # Run analysis
    result = strip_analyzer.analyze_step(
        step_path,
        material_code=material_code,
        thickness_mm=thickness_mm,
        material_props=material_props,
    )

    # If linked to a strip design, save results
    if strip_design_id and result.get('analysis_status') == 'completed':
        try:
            analysis_json = json.dumps(result, default=str)
            db.execute_non_query(
                """UPDATE engineering.strip_designs
                   SET strip_analysis_json = ?,
                       cutting_force_kn = ?,
                       drawing_force_kn = ?,
                       stripper_force_kn = ?,
                       total_force_kn = ?,
                       required_tonnage = ?,
                       num_holes_detected = ?,
                       weight_per_piece_g = ?,
                       step_file_analyzed = ?,
                       analysis_timestamp = SYSDATETIME(),
                       press_force_kn = COALESCE(press_force_kn, ?),
                       material_utilization_pct = COALESCE(material_utilization_pct, ?),
                       scrap_pct = COALESCE(scrap_pct, ?),
                       modified_at = SYSDATETIME()
                   WHERE id = ?""",
                [
                    analysis_json,
                    result.get('cutting_force_kn'),
                    result.get('drawing_force_kn'),
                    result.get('stripper_force_kn'),
                    result.get('total_force_kn'),
                    result.get('required_press_tonnage'),
                    result.get('holes', {}).get('total'),
                    result.get('weight_per_piece_g'),
                    step_path,
                    result.get('total_force_kn'),
                    result.get('material_utilization_pct'),
                    result.get('scrap_pct'),
                    strip_design_id,
                ]
            )
            result['saved_to_strip_design'] = strip_design_id
        except Exception as e:
            logger.error(f"Failed to save analysis to strip_design {strip_design_id}: {e}")
            result['save_warning'] = "Error al guardar analisis en strip_design"

    return result

@router.get("/{strip_id}/analysis")
@catch_api_errors
def get_strip_analysis(
    strip_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Get stored strip analysis results for a strip design."""
    row = db.execute_query(
        f"""SELECT strip_analysis_json, cutting_force_kn, drawing_force_kn,
                  stripper_force_kn, total_force_kn, required_tonnage,
                  num_holes_detected, weight_per_piece_g,
                  step_file_analyzed, analysis_timestamp
           FROM engineering.strip_designs WHERE id = ? AND {rls_sql}""",
        [strip_id]
    )
    if not row:
        raise HTTPException(404, "Strip design no encontrado")

    r = row[0]
    analysis = None
    if r.get('strip_analysis_json'):
        try:
            analysis = json.loads(r['strip_analysis_json'])
        except (ValueError, TypeError):
            analysis = None

    return {
        "strip_design_id": strip_id,
        "has_analysis": analysis is not None,
        "analysis": analysis,
        "summary": {
            "cutting_force_kn": r.get('cutting_force_kn'),
            "drawing_force_kn": r.get('drawing_force_kn'),
            "stripper_force_kn": r.get('stripper_force_kn'),
            "total_force_kn": r.get('total_force_kn'),
            "required_tonnage": r.get('required_tonnage'),
            "num_holes_detected": r.get('num_holes_detected'),
            "weight_per_piece_g": r.get('weight_per_piece_g'),
            "step_file_analyzed": r.get('step_file_analyzed'),
            "analysis_timestamp": r.get('analysis_timestamp'),
        }
    }
