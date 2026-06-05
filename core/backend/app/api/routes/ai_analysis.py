"""
AI Analysis Router - PaverBD
Subrouter de ai.py: Analisis de archivos (v2.0), multi-upload, import CSV/Excel,
natural query, capacity simulation.
"""
import logging
import os
import re
import hashlib
import base64
from datetime import datetime
import httpx
from fastapi import APIRouter, Depends, HTTPException, UploadFile, File, Form, Request
from pydantic import BaseModel, Field
from typing import Any, Dict, List, Optional
from app.api.dependencies import get_current_user, require_security_level
from app.config import settings
from app.database import db
from app.middleware.rate_limit import limiter
from app.api.error_handler_fixed import catch_api_errors
from app.security.rls_decorator import rls_required

# Import shared constants and helpers from main ai module
from app.api.routes.ai import (
    OLLAMA_BASE, OLLAMA_MODEL, OLLAMA_MODEL_EXPERTS, OLLAMA_MODEL_VISION,
    OLLAMA_MODEL_EXPERTS, MODEL_ALIAS_MAP, SYSTEM_PROMPT,
    _call_ollama, _call_ollama_32b,
    _TEXT_EXTENSIONS, _EXCEL_EXTENSIONS, _WORD_EXTENSIONS, _PDF_EXTENSIONS,
    _IMAGE_EXTENSIONS, _CAD_EXTENSIONS, _ALL_SUPPORTED_EXTENSIONS,
    _AI_UPLOADS_DIR, _MAX_FILE_SIZE, _MAX_TEXT_CONTENT, _LARGE_FILE_THRESHOLD,
    _file_analysis_store,
)

logger = logging.getLogger(__name__)

router = APIRouter()


# ════════════════════════════════════════════════════════════════════════
#  ANALISIS DE ARCHIVOS CON IA — v2.0 (9 mejoras)
# ════════════════════════════════════════════════════════════════════════


# -- IMPROVEMENT 2: Auto-link die by filename --
_DIE_PATTERNS = [
    re.compile(r'M[-_]?(\d{4})', re.IGNORECASE),
    re.compile(r'troquel[-_]?(\d+)', re.IGNORECASE),
    re.compile(r'die[-_]?(\d{4})', re.IGNORECASE),
]


@catch_api_errors
def _extract_die_number(filename: str) -> Optional[str]:
    """Extract die number from filename pattern M-XXXX, M_XXXX, MXXXX, troquel-XXXX."""
    for p in _DIE_PATTERNS:
        match = p.search(filename)
        if match:
            num = match.group(1).zfill(4)
            return f"M-{num}"
    return None


@catch_api_errors
def _get_die_context(die_number: str) -> Optional[dict]:
    """Query BD for die info to enrich AI prompt."""
    try:
        rows = db.execute_query(
            "SELECT TOP 1 d.id, d.die_number, d.description, d.status, "
            "d.current_strokes, d.max_strokes, d.location, d.material_grade, "
            "d.client_name, d.piece_name "
            "FROM engineering.dies d WHERE d.die_number = ? AND d.is_active = 1",
            [die_number]
        )
        if rows:
            return dict(rows[0])
    except (KeyError, IndexError) as e:
        logger.warning(f"Die context key/index error for {die_number}: {e}")
    except Exception as e:  # Tier 1: catch specific types first, generic last with logging
        logger.error(f"Unexpected error querying die {die_number}: {e}", exc_info=True)
    return None


# -- IMPROVEMENT 3: SHA-256 cache --
@catch_api_errors
def _compute_file_hash(content: bytes) -> str:
    """Compute SHA-256 hash of file content."""
    return hashlib.sha256(content).hexdigest()


@catch_api_errors
def _get_cached_analysis(file_hash: str) -> Optional[dict]:
    """Check if file was already analyzed in the last 30 days."""
    try:
        rows = db.execute_query(
            "SELECT TOP 1 response_text, model_used, created_at "
            "FROM integration.ai_interactions "
            "WHERE file_hash = ? AND created_at > DATEADD(DAY, -30, GETDATE()) "
            "ORDER BY created_at DESC",
            [file_hash]
        )
        if rows:
            return dict(rows[0])
    except (KeyError, IndexError):
        logger.debug(f"Cache lookup: key/index error for hash {file_hash}")
    except Exception as e:  # Tier 1: table may not exist, DB unavailable, etc.
        logger.debug(f"Cache lookup failed (table may not exist yet): {e}")
    return None


@catch_api_errors
def _store_analysis_cache(file_hash: str, filename: str, response_text: str,
                          model_used: str, staff_id, die_number: Optional[str] = None):
    """Store analysis result in cache."""
    try:
        db.execute_query(
            "INSERT INTO integration.ai_interactions "
            "(staff_id, interaction_type, request_text, response_text, model_used, file_hash, file_name, die_number, created_at) "
            "VALUES (?, 'file_analysis', ?, ?, ?, ?, ?, ?, GETDATE())",
            [staff_id, filename, response_text[:8000], model_used, file_hash, filename, die_number]
        )
    except ValueError as e:
        logger.warning(f"Cache store validation error: {e}")
    except Exception as e:
        logger.debug(f"Cache store failed (table may not exist yet): {e}")


# -- IMPROVEMENT 6: Excel/CSV preprocessing --
@catch_api_errors
def _preprocess_tabular(file_path: str, ext: str) -> str:
    """Summarize large Excel/CSV for LLM consumption instead of raw dump."""
    try:
        import pandas as pd
        if ext in ('.xlsx', '.xls'):
            df = pd.read_excel(file_path, engine='openpyxl' if ext == '.xlsx' else None)
        else:
            df = pd.read_csv(file_path, encoding='utf-8', encoding_errors='replace')

        parts = [
            f"Filas: {len(df)} | Columnas: {len(df.columns)}",
            f"Columnas: {', '.join(df.columns.tolist())}",
            "",
            "Tipos de datos:",
        ]
        for col in df.columns:
            parts.append(f"  {col}: {df[col].dtype}")

        null_counts = df.isnull().sum()
        has_nulls = null_counts[null_counts > 0]
        if len(has_nulls) > 0:
            parts.append("\nColumnas con valores nulos:")
            for col, cnt in has_nulls.items():
                parts.append(f"  {col}: {cnt} nulos ({cnt*100//len(df)}%)")

        numeric_cols = df.select_dtypes('number').columns
        if len(numeric_cols) > 0:
            parts.append("\nEstadisticas numericas:")
            desc = df[numeric_cols].describe()
            for col in numeric_cols[:10]:  # max 10 columns
                stats = desc[col]
                parts.append(f"  {col}: min={stats['min']:.2f}, max={stats['max']:.2f}, "
                           f"media={stats['mean']:.2f}, std={stats['std']:.2f}")

        parts.append("\nPrimeras 5 filas (muestra):")
        for _, row in df.head(5).iterrows():
            row_str = " | ".join(f"{col}={row[col]}" for col in df.columns[:15])
            parts.append(f"  {row_str}")

        if len(df) > 5:
            parts.append(f"\n... y {len(df) - 5} filas mas")

        return "\n".join(parts)
    except (ImportError, ModuleNotFoundError) as e:
        logger.warning(f"Pandas not installed: {e}, falling back to raw")
        return ""
    except (ValueError, KeyError) as e:
        logger.warning(f"Data validation failed: {e}, falling back to raw")
        return ""
    except Exception as e:
        logger.warning(f"Pandas preprocessing unexpected error: {e}, falling back to raw")
        return ""


# -- IMPROVEMENT 8: Vision stamping prompt --
VISION_STAMPING_PROMPT = """Analiza esta imagen de un plano/esquema de matriceria de estampacion en frio.
Identifica:
1. Tipo de documento (plano conjunto, plano detalle, esquema banda, ficha parametros, foto pieza, foto troquel)
2. Numero de troquel si visible (M-XXXX)
3. Cotas principales (mm)
4. Material si indicado
5. Operaciones de estampacion visibles (corte, doblado, embuticion, punzonado, calibrado)
6. Numero de estaciones/pasos si es esquema de banda
7. Cualquier nota tecnica relevante (tolerancias, acabados, tratamientos termicos)
8. Estado del troquel/pieza si es una foto (desgaste, grietas, rebabas, OK)

Responde en espanol con datos concretos, no generalidades.
Si detectas un numero de troquel M-XXXX, mencionalo al principio de la respuesta."""


@catch_api_errors
def _extract_cad_content(file_path: str, ext: str, raw_content: bytes, filename: str) -> tuple:
    """Extrae metadatos de archivos CAD/CAM (WKF, STEP, DXF, etc.). Retorna (contenido, modelo_sugerido)."""
    file_content = f"[Archivo CAD/CAM: {filename}]\n"
    file_content += f"Extension: {ext}\n"
    file_content += f"Tamano: {len(raw_content):,} bytes\n\n"

    if ext == '.wkf':
        try:
            header_bytes = raw_content[:4096]
            header_text = header_bytes.decode('latin-1', errors='replace')

            if header_text.startswith('VISI-CAD'):
                file_content += "Formato: VISI-CAD (Hexagon Manufacturing Intelligence)\n"

            created_match = re.search(r'Created by[:\s]+(\S+)', header_text)
            if created_match:
                file_content += f"Creado por: {created_match.group(1)}\n"

            date_match = re.search(r'Date[:\s]+(\d{4}[-/]\d{2}[-/]\d{2})', header_text)
            if date_match:
                file_content += f"Fecha: {date_match.group(1)}\n"

            rev_match = re.search(r'Revision[:\s]+(\d+)', header_text)
            if rev_match:
                file_content += f"Revision: {rev_match.group(1)}\n"

            elem_match = re.search(r'N\.?\s*Elements?[:\s]+(\d+)', header_text)
            if elem_match:
                file_content += f"Elementos: {elem_match.group(1)}\n"

            release_match = re.search(r'Release[:\s]+([\d.]+)', header_text)
            if release_match:
                file_content += f"Version VISI: {release_match.group(1)}\n"

            fname_upper = filename.upper()
            proj_match = re.search(r'M-(\d{4})', fname_upper)
            if proj_match:
                file_content += f"Proyecto troquel: M-{proj_match.group(1)}\n"

            if 'WATERBOX' in fname_upper:
                file_content += "Pieza: WATERBOX (caja de agua de radiador)\n"
            if 'ESQUEMA' in fname_upper and 'BANDA' in fname_upper:
                file_content += "Tipo: Esquema de banda (strip layout / tira de estampacion)\n"
            if 'BRACKET' in fname_upper:
                file_content += "Pieza: Bracket (soporte)\n"

            readable_strings = re.findall(r'[A-Za-z0-9_.-]{5,50}', header_text)
            unique_strings = list(dict.fromkeys(readable_strings))[:30]
            if unique_strings:
                file_content += f"\nStrings identificados en header:\n"
                file_content += ", ".join(unique_strings) + "\n"

        except (UnicodeDecodeError, AttributeError) as e:
            logger.warning("WKF header parse: decode/attr error: %s", e)
            file_content += f"[Error de decodificacion en header WKF]\n"
        except Exception as e:
            logger.warning("Error parsing WKF header: %s", e)
            file_content += f"[Error al parsear header WKF: {e}]\n"

    elif ext in ('.step', '.stp'):
        try:
            text_content = raw_content[:50000].decode('ascii', errors='replace')
            file_content += "Formato: STEP (ISO 10303-21)\n"
            desc_match = re.search(r"FILE_DESCRIPTION\(([^)]+)\)", text_content)
            if desc_match:
                file_content += f"Descripcion: {desc_match.group(1)}\n"
            name_match = re.search(r"FILE_NAME\(([^)]+)\)", text_content)
            if name_match:
                file_content += f"Nombre STEP: {name_match.group(1)}\n"
            entity_count = text_content.count('#')
            file_content += f"Entidades aprox.: {entity_count}\n"
        except (UnicodeDecodeError, AttributeError) as e:
            logger.warning("STEP parse: decode/attr error: %s", e)
        except Exception as e:
            logger.warning("Error parsing STEP: %s", e)
            file_content += f"[Error al parsear STEP: {e}]\n"

    elif ext == '.dxf':
        try:
            text_content = raw_content[:30000].decode('utf-8', errors='replace')
            file_content += "Formato: DXF (AutoCAD Drawing Exchange Format)\n"
            file_content += text_content[:10000]
        except (UnicodeDecodeError, AttributeError) as e:
            logger.warning("DXF parse: decode/attr error: %s", e)
        except Exception as e:
            logger.warning("Error parsing DXF: %s", e)
            file_content += f"[Error al leer DXF: {e}]\n"

    elif ext in ('.igs', '.iges'):
        file_content += "Formato: IGES (Initial Graphics Exchange Specification)\n"
        try:
            text_content = raw_content[:20000].decode('ascii', errors='replace')
            file_content += text_content[:5000]
        except (UnicodeDecodeError, AttributeError) as e:
            logger.debug("IGES parse: decode/attr error: %s", e)
        except Exception as e:
            logger.debug("File content parse fallback: %s", e)

    return file_content, OLLAMA_MODEL_EXPERTS


@catch_api_errors
def _extract_text_content(file_path: str, ext: str, raw_content: bytes) -> tuple:
    """Extrae contenido de texto de un archivo. Retorna (contenido, modelo_sugerido)."""
    if ext == '.csv':
        preprocessed = _preprocess_tabular(file_path, ext)
        if preprocessed and len(preprocessed) > 100:
            return preprocessed, OLLAMA_MODEL_EXPERTS

    file_content = raw_content.decode('utf-8', errors='replace')
    if len(file_content) > _MAX_TEXT_CONTENT:
        file_content = file_content[:_MAX_TEXT_CONTENT] + "\n... [TRUNCADO a 50.000 caracteres]"
    suggested = OLLAMA_MODEL_EXPERTS if len(file_content) > _LARGE_FILE_THRESHOLD else OLLAMA_MODEL_EXPERTS
    return file_content, suggested


@catch_api_errors
def _extract_excel_content(file_path: str) -> tuple:
    """Extrae contenido de un archivo Excel con preprocessing inteligente."""
    ext = os.path.splitext(file_path)[1].lower()

    preprocessed = _preprocess_tabular(file_path, ext)
    if preprocessed and len(preprocessed) > 100:
        # Usar 7B (paverbd-experts) para tabular — el 72B requiere 48GB RAM (PC solo tiene 31.6GB)
        return preprocessed, OLLAMA_MODEL_EXPERTS

    try:
        import openpyxl
        wb = openpyxl.load_workbook(file_path, read_only=True, data_only=True)
        file_content = ""
        for sheet_name in wb.sheetnames:
            ws = wb[sheet_name]
            file_content += f"\n=== Hoja: {sheet_name} ===\n"
            for row in ws.iter_rows(max_row=200, values_only=True):
                file_content += " | ".join([str(c) if c is not None else "" for c in row]) + "\n"
        wb.close()
        if len(file_content) > _MAX_TEXT_CONTENT:
            file_content = file_content[:_MAX_TEXT_CONTENT] + "\n... [TRUNCADO]"
        return file_content, OLLAMA_MODEL_EXPERTS
    except ImportError as e:
        logger.debug("openpyxl not installed: %s", e)
        return "[No se pudo leer el Excel. Instalar openpyxl: pip install openpyxl]", OLLAMA_MODEL_EXPERTS
    except (ValueError, KeyError) as e:
        logger.warning("Excel data validation error: %s", e)
        return f"[Error en datos del Excel: {e}]", OLLAMA_MODEL_EXPERTS
    except Exception as e:
        logger.warning("Error extracting Excel content: %s", e)
        return f"[Error al leer Excel: {e}]", OLLAMA_MODEL_EXPERTS


@catch_api_errors
def _extract_word_content(file_path: str) -> tuple:
    """Extrae contenido de un archivo Word (.docx/.doc). Retorna (contenido, modelo_sugerido)."""
    try:
        from docx import Document
        doc = Document(file_path)
        parts = []

        try:
            if doc.core_properties.title:
                parts.append(f"[Titulo: {doc.core_properties.title}]\n")
        except (AttributeError, TypeError, KeyError) as e:
            logger.debug("Document title extraction error: %s", str(e))
        except Exception as e:
            logger.warning("Unexpected error reading document title: %s", str(e))

        for para in doc.paragraphs:
            if para.text.strip():
                if para.style and 'Heading' in para.style.name:
                    parts.append(f"\n## {para.text.strip()}")
                else:
                    parts.append(para.text.strip())

        for i, table in enumerate(doc.tables):
            parts.append(f"\n=== Tabla {i + 1} ===")
            for row in table.rows:
                row_text = " | ".join(cell.text.strip() for cell in row.cells if cell.text.strip())
                if row_text:
                    parts.append(row_text)

        file_content = "\n".join(parts)
        if len(file_content) > _MAX_TEXT_CONTENT:
            file_content = file_content[:_MAX_TEXT_CONTENT] + "\n... [TRUNCADO]"
        model = OLLAMA_MODEL_EXPERTS if len(file_content) > _LARGE_FILE_THRESHOLD else OLLAMA_MODEL_EXPERTS
        return file_content, model
    except ImportError as e:
        logger.debug("python-docx not installed: %s", e)
        return "[No se pudo leer el Word. Instalar python-docx: pip install python-docx]", OLLAMA_MODEL_EXPERTS
    except (ValueError, AttributeError) as e:
        logger.warning("Word extraction format error: %s", e)
        return f"[Error de formato en documento Word: {e}]", OLLAMA_MODEL_EXPERTS
    except Exception as e:
        logger.warning("Error extracting Word content: %s", e)
        return f"[Error al leer Word: {e}]", OLLAMA_MODEL_EXPERTS


@catch_api_errors
def _extract_pdf_content(file_path: str) -> tuple:
    """Extrae texto de un PDF. Si es escaneado (sin texto), usa OCR."""
    try:
        import fitz  # PyMuPDF
        doc = fitz.open(file_path)
        file_content = ""
        ocr_pages = 0

        for page_num, page in enumerate(doc):
            if page_num >= 30:
                file_content += f"\n... [TRUNCADO a 30 paginas de {len(doc)}]"
                break

            page_text = page.get_text()

            if len(page_text.strip()) > 20:
                file_content += f"\n--- Pagina {page_num + 1} ---\n{page_text}"
            else:
                ocr_pages += 1
                try:
                    import pytesseract
                    from PIL import Image
                    pytesseract.pytesseract.tesseract_cmd = r'C:\Program Files\Tesseract-OCR\tesseract.exe'
                    pix = page.get_pixmap(dpi=300)
                    img = Image.frombytes("RGB", [pix.width, pix.height], pix.samples)
                    ocr_text = pytesseract.image_to_string(img, lang='spa+eng', config='--psm 6')
                    if ocr_text.strip():
                        file_content += f"\n--- Pagina {page_num + 1} (OCR) ---\n{ocr_text}"
                    else:
                        file_content += f"\n--- Pagina {page_num + 1} (OCR: sin texto legible) ---\n"
                except (ImportError, ModuleNotFoundError) as ocr_import:
                    logger.info(f"OCR module not installed (page {page_num + 1}): {ocr_import}")
                    file_content += f"\n--- Pagina {page_num + 1} (escaneada, OCR no disponible) ---\n"
                except (OSError, IOError) as ocr_io:
                    logger.info(f"OCR IO error for page {page_num + 1}: {ocr_io}")
                    file_content += f"\n--- Pagina {page_num + 1} (escaneada, OCR error) ---\n"
                except Exception as ocr_err:
                    logger.info(f"OCR fallback no disponible para pagina {page_num + 1}: {ocr_err}")
                    file_content += f"\n--- Pagina {page_num + 1} (escaneada, OCR no disponible) ---\n"

        doc.close()

        if ocr_pages > 0:
            file_content = f"[PDF con {ocr_pages} paginas escaneadas procesadas por OCR]\n{file_content}"

        if not file_content.strip():
            file_content = "[PDF sin texto extraible — ni texto digital ni OCR legible]"
        elif len(file_content) > _MAX_TEXT_CONTENT:
            file_content = file_content[:_MAX_TEXT_CONTENT] + "\n... [TRUNCADO]"

        return file_content, OLLAMA_MODEL_EXPERTS

    except ImportError as import_err:
        logger.debug("PyMuPDF not available: %s, trying PyPDF2", import_err)
        try:
            from PyPDF2 import PdfReader
            reader = PdfReader(file_path)
            file_content = ""
            for page in reader.pages[:20]:
                text = page.extract_text()
                if text:
                    file_content += text + "\n"
            if not file_content.strip():
                file_content = "[PDF escaneado. Instalar PyMuPDF para OCR: pip install PyMuPDF]"
            elif len(file_content) > _MAX_TEXT_CONTENT:
                file_content = file_content[:_MAX_TEXT_CONTENT] + "\n... [TRUNCADO]"
            return file_content, OLLAMA_MODEL_EXPERTS
        except ImportError as pdf2_import:
            logger.debug("PyPDF2 not available: %s", pdf2_import)
            return "[Instalar PyMuPDF o PyPDF2 para leer PDFs]", OLLAMA_MODEL_EXPERTS
        except (ValueError, KeyError) as pdf_err:
            logger.warning("PDF parsing error: %s", pdf_err)
            return f"[Error de parseo en PDF: {pdf_err}]", OLLAMA_MODEL_EXPERTS
        except Exception as e:
            logger.warning("Error extracting PDF (fallback): %s", e)
            return f"[Error al leer PDF: {e}]", OLLAMA_MODEL_EXPERTS
    except (ValueError, KeyError) as parse_err:
        logger.warning("PDF parsing error: %s", parse_err)
        return f"[Error de parseo en PDF: {parse_err}]", OLLAMA_MODEL_EXPERTS
    except Exception as e:
        logger.warning("Error extracting PDF: %s", e)
        return f"[Error al leer PDF: {e}]", OLLAMA_MODEL_EXPERTS


@router.post("/analyze-file")
@rls_required("ai.analysis_results")
@limiter.limit("20/minute")
@catch_api_errors
async def analyze_file(
    request: Request,
    file: UploadFile = File(..., description="Archivo a analizar"),
    question: str = Form(default="Analiza este archivo y dame un resumen detallado"),
    model: str = Form(default="auto"),
    current_user: dict = Depends(get_current_user),
):
    """Sube un archivo y la IA lo analiza. v2.0 con 9 mejoras."""
    if not file.filename:
        raise HTTPException(status_code=400, detail="Nombre de archivo requerido")

    steps = []
    steps.append("Validando archivo...")

    ext = os.path.splitext(file.filename)[1].lower()
    if ext not in _ALL_SUPPORTED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de archivo no soportado: '{ext}'. "
                   f"Soportados: {', '.join(sorted(_ALL_SUPPORTED_EXTENSIONS))}"
        )

    raw_content = await file.read()
    if len(raw_content) == 0:
        raise HTTPException(status_code=400, detail="Archivo vacio")
    if len(raw_content) > _MAX_FILE_SIZE:
        raise HTTPException(
            status_code=400,
            detail=f"Archivo demasiado grande ({len(raw_content)} bytes). Maximo: {_MAX_FILE_SIZE} bytes (50 MB)"
        )

    staff_id = current_user.get("staff_id", "unknown")
    timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')

    # IMPROVEMENT 3: SHA-256 cache check
    steps.append("Calculando hash del archivo...")
    file_hash = _compute_file_hash(raw_content)
    cached = _get_cached_analysis(file_hash)
    if cached and question == "Analiza este archivo y dame un resumen detallado":
        logger.info(f"Cache hit para {file.filename} (hash={file_hash[:12]}...)")
        steps.append("Resultado encontrado en cache (analisis previo identico)")
        return {
            "answer": cached["response_text"],
            "model_used": cached.get("model_used", "cache"),
            "file_name": file.filename,
            "file_type": ext,
            "file_size_bytes": len(raw_content),
            "file_stored_at": "(cached)",
            "analysis_duration_ms": 0,
            "session_id": f"{staff_id}_{timestamp}",
            "from_cache": True,
            "cache_date": str(cached.get("created_at", "")),
            "steps": steps,
        }

    # IMPROVEMENT 2: Auto-link die by filename
    steps.append("Detectando troquel en nombre de archivo...")
    die_number = _extract_die_number(file.filename)
    die_context = None
    die_context_str = ""
    if die_number:
        die_context = _get_die_context(die_number)
        if die_context:
            steps.append(f"Troquel {die_number} encontrado en BD")
            die_context_str = (
                f"\n== CONTEXTO DEL TROQUEL {die_number} (detectado en nombre de archivo) ==\n"
                f"Descripcion: {die_context.get('description', '?')}\n"
                f"Estado: {die_context.get('status', '?')}\n"
                f"Golpes: {die_context.get('current_strokes', '?')}/{die_context.get('max_strokes', '?')}\n"
                f"Ubicacion: {die_context.get('location', '?')}\n"
                f"Material: {die_context.get('material_grade', '?')}\n"
                f"Cliente: {die_context.get('client_name', '?')}\n"
                f"Pieza: {die_context.get('piece_name', '?')}\n"
            )
        else:
            steps.append(f"Patron {die_number} detectado pero no encontrado en BD")

    # Guardar archivo
    steps.append("Guardando archivo...")
    upload_dir = os.path.join(_AI_UPLOADS_DIR, str(staff_id), timestamp)
    os.makedirs(upload_dir, exist_ok=True)
    file_path = os.path.join(upload_dir, file.filename)
    try:
        with open(file_path, "wb") as f:
            f.write(raw_content)
    except (IOError, OSError) as e:
        logger.error("File write error during AI analysis: %s", e)
        raise HTTPException(status_code=500, detail="Error al guardar el archivo") from e
    except Exception as e:
        logger.error("Unexpected error saving file: %s", e, exc_info=True)
        raise HTTPException(status_code=500, detail="Error inesperado al guardar el archivo") from e

    # Extraer contenido segun tipo
    steps.append("Extrayendo contenido del archivo...")
    file_content = ""
    file_content_b64 = ""
    selected_model = OLLAMA_MODEL_EXPERTS
    is_image = False

    if ext in _TEXT_EXTENSIONS:
        file_content, selected_model = _extract_text_content(file_path, ext, raw_content)
    elif ext in _EXCEL_EXTENSIONS:
        steps.append("Preprocesando datos tabulares...")
        file_content, selected_model = _extract_excel_content(file_path)
    elif ext in _WORD_EXTENSIONS:
        steps.append("Extrayendo texto del documento Word...")
        file_content, selected_model = _extract_word_content(file_path)
    elif ext in _PDF_EXTENSIONS:
        steps.append("Extrayendo texto del PDF (con OCR si necesario)...")
        file_content, selected_model = _extract_pdf_content(file_path)
    elif ext in _CAD_EXTENSIONS:
        file_content, selected_model = _extract_cad_content(file_path, ext, raw_content, file.filename)
    elif ext in _IMAGE_EXTENSIONS:
        steps.append("Procesando imagen...")
        try:
            from PIL import Image as PILImage
            import io as _io
            pil_img = PILImage.open(_io.BytesIO(raw_content))
            orig_size = f"{pil_img.width}x{pil_img.height}"
            max_dim = 1024
            if pil_img.width > max_dim or pil_img.height > max_dim:
                ratio = min(max_dim / pil_img.width, max_dim / pil_img.height)
                new_size = (int(pil_img.width * ratio), int(pil_img.height * ratio))
                pil_img = pil_img.resize(new_size, PILImage.LANCZOS)
            buf = _io.BytesIO()
            pil_img.convert('RGB').save(buf, format='PNG', optimize=True)
            file_content_b64 = base64.b64encode(buf.getvalue()).decode()
        except (ImportError, ModuleNotFoundError) as e:
            logger.warning(f"PIL not installed, using raw image: {e}")
            file_content_b64 = base64.b64encode(raw_content).decode()
            orig_size = "desconocido"
        except (ValueError, OSError) as e:
            logger.warning(f"Image format error with PIL: {e}. Using raw.")
            file_content_b64 = base64.b64encode(raw_content).decode()
            orig_size = "desconocido"
        except Exception as e:
            logger.warning(f"Unexpected PIL error: {e}. Using raw.")
            file_content_b64 = base64.b64encode(raw_content).decode()
            orig_size = "desconocido"

        # Intentar OCR como fallback
        ocr_text = ""
        try:
            import pytesseract
            from PIL import Image as PILImage2
            import io as _io2
            pytesseract.pytesseract.tesseract_cmd = r'C:\Program Files\Tesseract-OCR\tesseract.exe'
            ocr_img = PILImage2.open(_io2.BytesIO(raw_content))
            ocr_text = pytesseract.image_to_string(ocr_img, lang='spa+eng', config='--psm 6')
            ocr_text = ocr_text.strip()
            if ocr_text:
                steps.append(f"OCR extrajo {len(ocr_text)} caracteres")
        except (ImportError, ModuleNotFoundError) as e:
            logger.info(f"Pytesseract/dependencies not available: {e}")
        except (OSError, IOError) as e:
            logger.info(f"OCR file IO error: {e}")
        except Exception as e:
            logger.info(f"OCR processing error: {e}")

        if len(ocr_text) > 50:
            file_content = (
                f"[Imagen: {file.filename}, tamano original: {orig_size}]\n"
                f"[Texto extraido por OCR:]\n{ocr_text[:15000]}"
            )
            selected_model = OLLAMA_MODEL_EXPERTS
            is_image = False
        else:
            selected_model = OLLAMA_MODEL_VISION
            is_image = True

    # Override manual del modelo
    if model != "auto":
        override = MODEL_ALIAS_MAP.get(model)
        if override:
            selected_model = override

    # Llamar a Ollama
    steps.append(f"Analizando con {selected_model}...")
    try:
        async with httpx.AsyncClient(timeout=600.0) as client:
            if is_image or selected_model == OLLAMA_MODEL_VISION:
                if not file_content_b64:
                    file_content_b64 = base64.b64encode(raw_content).decode()

                vision_prompt = (
                    VISION_STAMPING_PROMPT + "\n\n"
                    f"PREGUNTA ADICIONAL DEL USUARIO: {question}"
                )
                if die_context_str:
                    vision_prompt += f"\n\n{die_context_str}"

                payload = {
                    "model": selected_model,
                    "prompt": vision_prompt,
                    "images": [file_content_b64],
                    "stream": False,
                    "options": {"num_predict": 1024},
                }
                try:
                    async with httpx.AsyncClient(timeout=90.0) as vision_client:
                        response = await vision_client.post(f"{OLLAMA_BASE}/api/generate", json=payload)
                except httpx.TimeoutException:
                    logger.warning(f"Vision timeout para {file.filename}. Fallback a analisis por metadatos.")
                    steps.append("Vision timeout — usando metadatos + texto")
                    try:
                        from PIL import Image as _PILFallback
                        import io as _iofb
                        _fbimg = _PILFallback.open(_iofb.BytesIO(raw_content))
                        img_info = (
                            f"Imagen: {file.filename}\n"
                            f"Formato: {_fbimg.format or ext}\n"
                            f"Tamano: {_fbimg.width}x{_fbimg.height} px\n"
                            f"Modo: {_fbimg.mode}\n"
                            f"DPI: {_fbimg.info.get('dpi', 'desconocido')}\n"
                            f"Tamano archivo: {len(raw_content):,} bytes\n"
                        )
                        fname_upper = file.filename.upper()
                        if 'WATERBOX' in fname_upper:
                            img_info += "Pieza identificada por nombre: WATERBOX (caja de agua)\n"
                        if 'ESQUEMA' in fname_upper and 'BANDA' in fname_upper:
                            img_info += "Tipo: Esquema de banda (strip layout)\n"
                    except (AttributeError, TypeError, KeyError, ValueError) as e:
                        logger.debug("Image metadata extraction error: %s", str(e))
                        img_info = f"Imagen: {file.filename}, {len(raw_content):,} bytes"
                    except Exception as e:
                        logger.warning("Unexpected error reading image metadata: %s", str(e))
                        img_info = f"Imagen: {file.filename}, {len(raw_content):,} bytes"

                    file_content = img_info
                    is_image = False
                    selected_model = OLLAMA_MODEL_EXPERTS
                    payload = {
                        "model": selected_model,
                        "prompt": (
                            "Eres un experto en fabricacion de troqueles de estampacion para automocion (Grupo Paver).\n"
                            "El modelo de vision no pudo analizar la imagen a tiempo. "
                            "Analiza basandote en los metadatos disponibles:\n\n"
                            f"{file_content}\n\n"
                            f"{die_context_str}\n\n"
                            f"PREGUNTA: {question}\n\n"
                            "Da la mejor respuesta posible con la informacion disponible. "
                            "Indica que el analisis visual no estuvo disponible."
                        ),
                        "stream": False,
                        "options": {"temperature": 0.5, "num_predict": 1024},
                    }
                    response = await client.post(f"{OLLAMA_BASE}/api/generate", json=payload)
            else:
                prompt = (
                    "Eres un experto en fabricacion de troqueles de estampacion para automocion (Grupo Paver).\n"
                    "Analiza el siguiente archivo:\n\n"
                    f"Nombre: {file.filename}\n"
                    f"Tipo: {ext}\n"
                    f"Tamano: {len(raw_content):,} bytes\n\n"
                    f"{die_context_str}\n"
                    f"CONTENIDO:\n{file_content}\n\n"
                    f"PREGUNTA DEL USUARIO: {question}\n\n"
                    "Responde en espanol, de forma profesional y concisa. "
                    "Si detectas datos relevantes para PaverBD (troqueles, componentes, costes, materiales, "
                    "fases de fabricacion, maquinaria, calidad), mencionalos especificamente."
                )
                payload = {
                    "model": selected_model,
                    "prompt": prompt,
                    "stream": False,
                    "options": {
                        "temperature": 0.5,
                        "num_predict": 2048,
                    },
                }
                response = await client.post(f"{OLLAMA_BASE}/api/generate", json=payload)

            response.raise_for_status()
            result = response.json()

    except httpx.ConnectError as conn_err:
        logger.error("Ollama connection failed: %s", conn_err)
        raise HTTPException(
            status_code=503,
            detail="Ollama no esta disponible. Verifica que el servicio esta activo en 127.0.0.1:11434"
        ) from conn_err
    except httpx.TimeoutException as timeout_err:
        logger.error("Ollama request timeout: %s", timeout_err)
        raise HTTPException(
            status_code=504,
            detail=f"Timeout al analizar el archivo con {selected_model}. "
                   "El archivo puede ser demasiado grande o el modelo demasiado lento."
        ) from timeout_err
    except httpx.HTTPError as http_err:
        logger.error("Ollama HTTP error: %s", http_err)
        raise HTTPException(status_code=502, detail="Error HTTP comunicando con Ollama") from http_err
    except (ValueError, KeyError) as parse_err:
        logger.error("Ollama response parsing error: %s", parse_err)
        raise HTTPException(status_code=502, detail="Error en respuesta de Ollama") from parse_err
    except Exception as e:
        logger.error("Unexpected error analyzing file with AI: %s", e, exc_info=True)
        raise HTTPException(status_code=500, detail="Error inesperado al procesar archivo") from e

    answer = result.get("response", "Sin respuesta del modelo.")
    duration_ns = result.get("total_duration", 0)
    duration_ms = duration_ns // 1_000_000 if duration_ns else 0
    steps.append("Analisis completado")

    logger.info(
        "Archivo analizado: %s (%s, %d bytes) con %s en %d ms por %s",
        file.filename, ext, len(raw_content), selected_model, duration_ms, staff_id,
    )

    _store_analysis_cache(file_hash, file.filename, answer, selected_model, staff_id, die_number)

    session_id = f"{staff_id}_{timestamp}"
    _file_analysis_store[session_id] = {
        "file_name": file.filename,
        "file_content": file_content[:30000] if file_content else "(imagen)",
        "analysis": answer,
        "model": selected_model,
        "timestamp": timestamp,
        "die_number": die_number,
        "die_context": die_context,
    }

    return {
        "answer": answer,
        "model_used": selected_model,
        "file_name": file.filename,
        "file_type": ext,
        "file_size_bytes": len(raw_content),
        "file_stored_at": file_path,
        "analysis_duration_ms": duration_ms,
        "session_id": session_id,
        "file_hash": file_hash,
        "die_number": die_number,
        "die_context": die_context,
        "from_cache": False,
        "steps": steps,
    }


class ChatFileContextRequest(BaseModel):
    session_id: str = Field(default="", max_length=200)
    question: str = Field(..., min_length=1, max_length=5000)
    corrections: Optional[Dict[str, Any]] = None


@router.post("/chat-file-context")
@rls_required("ai.analysis_results")
@limiter.limit("20/minute")
@catch_api_errors
async def chat_with_file_context(
    request: Request,
    body: ChatFileContextRequest,
    current_user: dict = Depends(get_current_user),
):
    """Conversacion continua sobre un archivo previamente analizado."""
    session_id = body.session_id
    question = body.question
    corrections = body.corrections

    if not question:
        raise HTTPException(status_code=400, detail="Pregunta requerida")

    context = _file_analysis_store.get(session_id)
    if not context:
        staff_id = str(current_user.get("staff_id", ""))
        matching = [v for k, v in _file_analysis_store.items() if k.startswith(staff_id)]
        if matching:
            context = matching[-1]
        else:
            context = {"file_name": "desconocido", "file_content": "", "analysis": "No hay análisis previo."}

    prompt_parts = [
        "Eres un experto en fabricacion de troqueles de estampacion para automocion (Grupo Paver).",
        "",
        f"ARCHIVO ANALIZADO: {context.get('file_name', '?')}",
        "",
        "CONTENIDO DEL ARCHIVO:",
        context.get("file_content", "")[:20000],
        "",
        "ANÁLISIS PREVIO DE LA IA:",
        context.get("analysis", "")[:5000],
    ]

    if corrections:
        prompt_parts.append("")
        prompt_parts.append("CORRECCIONES DEL USUARIO (el usuario ha modificado estos valores y explica por qué):")
        for campo, datos in corrections.items():
            motivo = datos.get("motivo", "sin motivo especificado")
            prompt_parts.append(
                f"  - {campo}: IA propuso '{datos.get('valor_ia')}' → usuario corrigió a '{datos.get('valor_usuario')}'. Motivo: {motivo}"
            )
        prompt_parts.append("IMPORTANTE: Ten en cuenta estas correcciones para futuras estimaciones similares.")

    prompt_parts.append("")
    prompt_parts.append(f"PREGUNTA DEL USUARIO: {question}")
    prompt_parts.append("")
    prompt_parts.append("Responde en español, citando datos específicos del archivo cuando sea posible.")
    prompt_parts.append("Si el usuario explica un motivo de corrección, confirma que lo entiendes y explica cómo afecta al cálculo.")

    full_prompt = "\n".join(prompt_parts)

    try:
        async with httpx.AsyncClient(timeout=300.0) as client:
            response = await client.post(f"{OLLAMA_BASE}/api/generate", json={
                "model": context.get("model", OLLAMA_MODEL_EXPERTS),
                "prompt": full_prompt,
                "stream": False,
                "options": {"temperature": 0.3, "num_predict": 2048},
            })
            response.raise_for_status()
            result = response.json()
    except httpx.ConnectError as conn_err:
        logger.error("Ollama connection error in chat: %s", conn_err)
        raise HTTPException(status_code=503, detail="Ollama no disponible") from conn_err
    except httpx.TimeoutException as timeout_err:
        logger.error("Ollama timeout in chat: %s", timeout_err)
        raise HTTPException(status_code=504, detail="Timeout en Ollama") from timeout_err
    except (ValueError, KeyError) as parse_err:
        logger.error("Response parsing error: %s", parse_err)
        raise HTTPException(status_code=502, detail="Error en respuesta de Ollama") from parse_err
    except Exception as e:
        logger.warning("Unexpected error in chat-file-context: %s", e, exc_info=True)
        raise HTTPException(status_code=503, detail=f"Error procesando chat") from e

    answer = result.get("response", "Sin respuesta")

    if context and session_id in _file_analysis_store:
        prev_analysis = _file_analysis_store[session_id].get("analysis", "")
        _file_analysis_store[session_id]["analysis"] = (
            prev_analysis + f"\n\nPregunta: {question}\nRespuesta: {answer[:1000]}"
        )[:15000]

    return {
        "answer": answer,
        "session_id": session_id,
        "file_name": context.get("file_name", "?"),
        "corrections_received": bool(corrections),
    }


@router.get("/models")
@rls_required("ai.analysis_results")
@catch_api_errors
async def list_ai_models():
    """Lista los modelos disponibles en Ollama con su tamano."""
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get(f"{OLLAMA_BASE}/api/tags")
            resp.raise_for_status()
            models = resp.json().get("models", [])
            return [
                {
                    "name": m["name"],
                    "size_gb": round(m.get("size", 0) / 1e9, 1),
                    "modified_at": m.get("modified_at", ""),
                }
                for m in models
            ]
    except httpx.ConnectError as conn_err:
        logger.error("Ollama connection error listing models: %s", conn_err)
        raise HTTPException(status_code=503, detail="Ollama no disponible") from conn_err
    except httpx.TimeoutException as timeout_err:
        logger.error("Ollama timeout listing models: %s", timeout_err)
        raise HTTPException(status_code=504, detail="Timeout Ollama") from timeout_err
    except (ValueError, KeyError) as parse_err:
        logger.error("Model list parsing error: %s", parse_err)
        raise HTTPException(status_code=502, detail="Error en datos de modelos") from parse_err
    except Exception as e:
        logger.warning("Unexpected error listing Ollama models: %s", e, exc_info=True)
        raise HTTPException(status_code=500, detail="Error listando modelos") from e


# ── AI Natural Query — Acceso directo a BD con autenticación (M37) ────────

class NaturalQueryRequest(BaseModel):
    question: str
    model: str = "paverbd-experts:7b"


@router.post("/natural-query")
@rls_required("ai.analysis_results")
@limiter.limit("20/minute")
@catch_api_errors
async def ai_natural_query(
    request: Request,
    req: NaturalQueryRequest,
    current_user: dict = Depends(get_current_user),
):
    """Consulta en lenguaje natural traducida a SQL por la IA local."""
    user_id = current_user.get("staff_id")
    if not user_id:
        raise HTTPException(status_code=401, detail="staff_id no disponible en token")

    user_row = db.execute_query(
        "SELECT id, company_id FROM dome_iam.users WHERE staff_id = ? AND is_active = 1",
        (user_id,),
    )
    if not user_row:
        raise HTTPException(status_code=403, detail="Usuario no registrado en dome_iam")
    db_user_id = user_row[0]["id"]

    try:
        context_rows = db.execute_query(
            """SELECT sc.schema_name, sc.table_name, sc.column_name, sc.description_es
               FROM ai.schema_catalog sc
               JOIN ai.schema_access_rules sar ON sc.schema_name = sar.schema_name
               WHERE sar.is_active = 1 AND sar.allow_ai_read = 1 AND sc.is_active = 1
               ORDER BY sc.schema_name, sc.table_name, sc.id"""
        )
    except (KeyError, IndexError) as e:
        logger.debug("Schema catalog key/index error: %s", e)
        context_rows = []
    except Exception as e:
        logger.debug("Schema catalog query failed (table may not exist): %s", e)
        context_rows = []

    schema_text = "Tablas disponibles en PaverBD:\n"
    for row in context_rows:
        col = row.get("column_name")
        if col:
            schema_text += f"  - {row['schema_name']}.{row['table_name']}.{col}: {row['description_es']}\n"
        else:
            schema_text += f"  - {row['schema_name']}.{row['table_name']}: {row['description_es']}\n"

    system_prompt = f"""Eres un experto en SQL Server que traduce preguntas en lenguaje natural a queries SQL.
Base de datos: PaverBD (SQL Server 2022).
REGLAS ESTRICTAS:
- Solo genera SELECT o WITH...SELECT
- NUNCA uses INSERT, UPDATE, DELETE, DROP, ALTER, EXEC
- NUNCA accedas a dome_iam, sys, INFORMATION_SCHEMA
- NUNCA selecciones columnas con 'password', 'token', 'secret', 'biometric'
- Usa TOP 100 para limitar resultados
- Responde SOLO con el SQL, sin explicaciones ni markdown

{schema_text}"""

    generated_sql = None
    try:
        async with httpx.AsyncClient(timeout=30.0) as client:
            resp = await client.post(
                f"{OLLAMA_BASE}/api/generate",
                json={
                    "model": req.model or OLLAMA_MODEL_EXPERTS,
                    "prompt": req.question,
                    "system": system_prompt,
                    "stream": False,
                    "options": {"temperature": 0.1, "num_predict": 500},
                },
            )
            resp.raise_for_status()
            generated_sql = resp.json().get("response", "").strip()
    except httpx.ConnectError as conn_err:
        logger.error("Ollama connection failed for natural-query: %s", conn_err)
        raise HTTPException(status_code=503, detail="IA local no disponible. Intente de nuevo.") from conn_err
    except httpx.TimeoutException as timeout_err:
        logger.error("Ollama timeout for natural-query: %s", timeout_err)
        raise HTTPException(status_code=504, detail="Timeout en IA local (>30s). Intente de nuevo.") from timeout_err
    except (ValueError, KeyError) as parse_err:
        logger.error("SQL generation parsing error: %s", parse_err)
        raise HTTPException(status_code=502, detail="Error al procesar respuesta de IA") from parse_err
    except Exception as e:
        logger.error("Unexpected error in natural-query SQL generation: %s", e, exc_info=True)
        raise HTTPException(status_code=503, detail="IA local no disponible. Intente de nuevo.") from e

    if not generated_sql:
        raise HTTPException(status_code=422, detail="La IA no generó SQL válido")

    if generated_sql.startswith("```"):
        lines = generated_sql.split("\n")
        generated_sql = "\n".join(
            l for l in lines if not l.startswith("```")
        ).strip()

    ip_address = request.client.host if request.client else None
    try:
        result = db.execute_query(
            """DECLARE @status NVARCHAR(10), @reason NVARCHAR(500);
               EXEC ai.sp_execute_safe_query
                   @user_id = ?,
                   @natural_question = ?,
                   @generated_sql = ?,
                   @model_used = ?,
                   @ip_address = ?""",
            (str(db_user_id), req.question, generated_sql, req.model, ip_address),
        )
    except (KeyError, IndexError) as e:
        logger.warning("Safe query execution key/index error: %s", e)
        return {
            "status": "error",
            "question": req.question,
            "generated_sql": generated_sql,
            "error": "Error al acceder a datos de consulta",
        }
    except ValueError as e:
        logger.warning("Safe query validation error: %s", e)
        return {
            "status": "error",
            "question": req.question,
            "generated_sql": generated_sql,
            "error": "Error de validacion en consulta",
        }
    except Exception as e:
        logger.error("Unexpected error executing natural query: %s", e, exc_info=True)
        return {
            "status": "error",
            "question": req.question,
            "generated_sql": generated_sql,
            "error": "Error interno al ejecutar consulta",
        }

    if result and result[0].get("status") == "BLOCKED":
        return {
            "status": "blocked",
            "question": req.question,
            "generated_sql": generated_sql,
            "reason": result[0].get("reason"),
        }

    return {
        "status": "ok",
        "question": req.question,
        "generated_sql": generated_sql,
        "result": result,
        "model_used": req.model,
    }


# ════════════════════════════════════════════════════════════════════════
#  IMPROVEMENT 4: Multi-upload endpoint
# ════════════════════════════════════════════════════════════════════════

@router.post("/analyze-files")
@rls_required("ai.analysis_results")
@limiter.limit("20/minute")
@catch_api_errors
async def analyze_multiple_files(
    request: Request,
    files: List[UploadFile] = File(..., description="Archivos a analizar (multi-upload)"),
    question: str = Form(default="Analiza estos archivos y dame un resumen detallado"),
    model: str = Form(default="auto"),
    current_user: dict = Depends(get_current_user),
):
    """IMPROVEMENT 4: Analiza multiples archivos en secuencia."""
    if len(files) > 20:
        raise HTTPException(status_code=400, detail="Maximo 20 archivos por lote")

    results = []
    die_numbers_found = set()
    total_steps = []
    total_steps.append(f"Procesando {len(files)} archivos...")

    for i, f in enumerate(files):
        total_steps.append(f"Archivo {i + 1}/{len(files)}: {f.filename}")

        try:
            await f.seek(0)
            # Llamada directa sin pasar por el rate-limiter de slowapi:
            # analyze_file.__wrapped__ es la función original antes de @limiter.limit
            _inner_fn = getattr(analyze_file, "__wrapped__", analyze_file)
            single_result = await _inner_fn(
                request,
                file=f,
                question=question,
                model=model,
                current_user=current_user,
            )
            results.append(single_result)

            if single_result.get("die_number"):
                die_numbers_found.add(single_result["die_number"])

        except HTTPException as he:
            results.append({
                "file_name": f.filename,
                "error": he.detail,
                "answer": f"Error al analizar {f.filename}: {he.detail}",
            })
        except (ValueError, KeyError, IndexError) as e:
            logger.warning("Multi-file analysis data error for %s: %s", f.filename, e)
            results.append({
                "file_name": f.filename,
                "error": "Error en datos del archivo",
                "answer": f"Error al analizar {f.filename}: datos invalidos",
            })
        except (IOError, OSError) as e:
            logger.warning("Multi-file analysis IO error for %s: %s", f.filename, e)
            results.append({
                "file_name": f.filename,
                "error": "Error al leer archivo",
                "answer": f"Error al leer {f.filename}",
            })
        except Exception as e:  # SAFE: admin L4+/L5 endpoint
            logger.exception("Unexpected error analyzing file %s: %s", f.filename, e)
            results.append({
                "file_name": f.filename,
                "error": "Error interno al analizar archivo",
                "answer": f"Error al analizar {f.filename}",
            })

    unified_die = None
    if len(die_numbers_found) == 1:
        unified_die = die_numbers_found.pop()
        total_steps.append(f"Todos los archivos pertenecen al troquel {unified_die}")

    total_steps.append("Analisis completo")

    return {
        "file_count": len(files),
        "results": results,
        "unified_die": unified_die,
        "die_numbers": list(die_numbers_found) if len(die_numbers_found) != 1 else [unified_die],
        "steps": total_steps,
    }


# ════════════════════════════════════════════════════════════════════════
#  IMPROVEMENT 7: Import CSV/Excel data to BD
# ════════════════════════════════════════════════════════════════════════

# Whitelist of tables allowed for CSV import
_IMPORT_ALLOWED_TABLES = {
    "quality.spc_measurements": {
        "description": "Mediciones dimensionales SPC",
        "required_columns": ["measurement_value"],
        "optional_columns": ["die_id", "characteristic_name", "usl", "lsl", "target_value",
                            "measured_at", "operator_id", "machine_id", "sample_number"],
    },
    "master.materials": {
        "description": "Materiales (catalogo)",
        "required_columns": ["name", "material_type"],
        "optional_columns": ["grade", "density_kg_m3", "hardness_hrc", "tensile_strength_mpa"],
    },
}


class ImportPreviewRequest(BaseModel):
    target_table: str
    column_mapping: dict  # {csv_column: db_column}


@router.post("/import-preview")
@rls_required("ai.analysis_results")
@limiter.limit("20/minute")
@catch_api_errors
async def import_preview(
    request: Request,
    file: UploadFile = File(...),
    target_table: str = Form(...),
    current_user: dict = Depends(require_security_level(3)),
):
    """Preview first 5 rows of a CSV/Excel mapped to target table."""
    if target_table not in _IMPORT_ALLOWED_TABLES:
        raise HTTPException(
            status_code=400,
            detail=f"Tabla no permitida para importacion. Permitidas: {', '.join(_IMPORT_ALLOWED_TABLES.keys())}"
        )

    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext not in ('.csv', '.xlsx', '.xls'):
        raise HTTPException(status_code=400, detail="Solo se aceptan archivos CSV o Excel para importacion")

    raw = await file.read()
    staff_id = current_user.get("staff_id", "unknown")
    tmp_path = os.path.join(_AI_UPLOADS_DIR, f"import_{staff_id}_{datetime.now().strftime('%H%M%S')}{ext}")
    os.makedirs(os.path.dirname(tmp_path), exist_ok=True)
    with open(tmp_path, "wb") as f:
        f.write(raw)

    try:
        import pandas as pd
        if ext in ('.xlsx', '.xls'):
            df = pd.read_excel(tmp_path)
        else:
            df = pd.read_csv(tmp_path, encoding='utf-8', errors='replace')

        table_config = _IMPORT_ALLOWED_TABLES[target_table]

        return {
            "file_name": file.filename,
            "target_table": target_table,
            "table_description": table_config["description"],
            "total_rows": len(df),
            "csv_columns": list(df.columns),
            "required_db_columns": table_config["required_columns"],
            "optional_db_columns": table_config.get("optional_columns", []),
            "preview_rows": df.head(5).fillna("").to_dict("records"),
            "tmp_path": tmp_path,
        }
    except (ImportError, ModuleNotFoundError) as e:
        logger.warning("Import preview pandas not available: %s", e)
        raise HTTPException(status_code=400, detail="Pandas no disponible para procesar archivos") from e
    except (ValueError, KeyError) as e:
        logger.warning("Import preview data validation error: %s", e)
        raise HTTPException(status_code=400, detail=f"Error al validar datos del archivo: {e}") from e
    except (IOError, OSError) as e:
        logger.warning("Import preview file read error: %s", e)
        raise HTTPException(status_code=400, detail=f"Error al leer archivo: {e}") from e
    except Exception as e:
        logger.error("Unexpected error in import preview: %s", e, exc_info=True)
        raise HTTPException(status_code=500, detail="Error interno al procesar archivo") from e


class ImportToBdRequest(BaseModel):
    tmp_path: str = Field(..., min_length=1, max_length=500)
    target_table: str = Field(..., min_length=1, max_length=200)
    column_mapping: Dict[str, str] = Field(default_factory=dict)


@router.post("/import-to-bd")
@rls_required("ai.analysis_results")
@limiter.limit("20/minute")
@catch_api_errors
async def import_to_bd(
    request: Request,
    body: ImportToBdRequest,
    current_user: dict = Depends(require_security_level(3)),
):
    """Execute the actual import after user confirms preview."""
    tmp_path = body.tmp_path
    target_table = body.target_table
    column_mapping = body.column_mapping

    if target_table not in _IMPORT_ALLOWED_TABLES:
        raise HTTPException(status_code=400, detail="Tabla no permitida")

    if not os.path.exists(tmp_path):
        raise HTTPException(status_code=400, detail="Archivo temporal no encontrado. Repita el preview.")

    table_config = _IMPORT_ALLOWED_TABLES[target_table]

    # SECURITY: Validate column names against whitelist to prevent SQL injection
    allowed_columns = set(table_config["required_columns"]) | set(table_config.get("optional_columns", [])) | {"company_id"}
    mapped_db_cols = set(column_mapping.values())
    invalid_cols = mapped_db_cols - allowed_columns
    if invalid_cols:
        raise HTTPException(status_code=400, detail=f"Columnas no permitidas: {', '.join(invalid_cols)}")
    import re as _re_import
    for col_name in mapped_db_cols:
        if not _re_import.match(r'^[a-zA-Z_][a-zA-Z0-9_]*$', col_name):
            raise HTTPException(status_code=400, detail=f"Nombre de columna invalido: {col_name}")
    for req_col in table_config["required_columns"]:
        if req_col not in mapped_db_cols:
            raise HTTPException(status_code=400, detail=f"Columna requerida no mapeada: {req_col}")

    try:
        import pandas as pd
        ext = os.path.splitext(tmp_path)[1].lower()
        if ext in ('.xlsx', '.xls'):
            df = pd.read_excel(tmp_path)
        else:
            df = pd.read_csv(tmp_path, encoding='utf-8', errors='replace')

        mapped_df = df.rename(columns=column_mapping)
        db_cols = list(column_mapping.values())
        mapped_df = mapped_df[db_cols]

        company_id = current_user.get("company_id", 10)
        if "company_id" not in db_cols:
            mapped_df["company_id"] = company_id
            db_cols.append("company_id")

        inserted = 0
        errors = []
        cols_str = ", ".join(db_cols)
        placeholders = ", ".join(["?" for _ in db_cols])

        for idx, row in mapped_df.iterrows():
            try:
                values = [None if str(v) == 'nan' else v for v in row[db_cols].tolist()]
                db.execute_non_query(
                    f"INSERT INTO {target_table} ({cols_str}) VALUES ({placeholders})",
                    values
                )
                inserted += 1
            except (ValueError, TypeError) as row_val_err:
                logger.debug("CSV row %d: validation error: %s", idx + 1, row_val_err)
                if len(errors) < 10:
                    errors.append(f"Fila {idx + 1}: error de tipo/valor")
            except Exception as row_err:  # SAFE: admin L5 csv_import inner row
                logger.debug("CSV row %d: insertion error: %s", idx + 1, row_err)
                if len(errors) < 10:
                    errors.append(f"Fila {idx + 1}: {str(row_err)[:100]}")

        try:
            os.remove(tmp_path)
        except FileNotFoundError as e:
            logger.debug("Temp file already removed: %s", e)
        except (PermissionError, OSError) as e:
            logger.debug("Temp file cleanup permission error: %s", e)
        except Exception as e:
            logger.debug("Unexpected error during temp file cleanup: %s", e)

        staff_id = current_user.get("staff_id", "unknown")
        logger.info(f"Import completado: {inserted}/{len(df)} filas en {target_table} por staff {staff_id}")

        return {
            "status": "ok",
            "target_table": target_table,
            "total_rows": len(df),
            "inserted": inserted,
            "errors": errors,
            "message": f"Importacion completada: {inserted} de {len(df)} filas insertadas en {target_table}",
        }

    except (ImportError, ModuleNotFoundError) as e:
        logger.warning("Import to BD: pandas not available: %s", e)
        raise HTTPException(status_code=500, detail="Pandas no disponible para importar datos") from e
    except (ValueError, KeyError) as e:
        logger.warning("Import to BD: data validation error: %s", e)
        raise HTTPException(status_code=400, detail=f"Error de validacion en datos: {e}") from e
    except (IOError, OSError) as e:
        logger.warning("Import to BD: file read error: %s", e)
        raise HTTPException(status_code=500, detail=f"Error al leer archivo de importacion: {e}") from e
    except Exception as e:
        logger.error("Unexpected error in import to BD: %s", e, exc_info=True)
        raise HTTPException(status_code=500, detail=f"Error en importacion: error interno") from e


# ── CAPACITY SIMULATION (32B) ──────────────────────────────────────────────────

class CapacitySimulationRequest(BaseModel):
    period_months: int = Field(default=12, ge=1, le=120)
    target_oee: float = Field(default=80, ge=0, le=100)
    new_dies: int = Field(default=0, ge=0)
    new_machines: int = Field(default=0, ge=0)
    question: str = Field(default="", max_length=2000)


@router.post("/ai/capacity-simulation")
@rls_required("ai.analysis_results")
@limiter.limit("20/minute")
@catch_api_errors
async def capacity_simulation(
    request: Request,
    data: CapacitySimulationRequest,
    current_user: dict = Depends(require_security_level(3)),
):
    """Simulacion de capacidad con IA 32B (fallback 7B)."""
    period_months = data.period_months
    target_oee = data.target_oee
    new_dies = data.new_dies
    new_machines = data.new_machines
    question = data.question

    oee_data = []
    try:
        oee_data = db.execute_query("""
            SELECT TOP 6 month_start, avg_oee, total_strokes, total_good_parts
            FROM (
                SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, shift_date), 0) as month_start,
                       AVG(oee_pct) as avg_oee,
                       SUM(total_strokes) as total_strokes,
                       SUM(good_parts) as total_good_parts
                FROM telemetry.oee_shifts
                GROUP BY DATEADD(MONTH, DATEDIFF(MONTH, 0, shift_date), 0)
            ) sub ORDER BY month_start DESC
        """)
    except (KeyError, IndexError) as e:
        logger.debug("OEE data query: key/index error (table may not exist): %s", e)
        oee_data = []
    except Exception as e:
        logger.debug("OEE data query failed (fallback to empty): %s", e)
        oee_data = []

    machines_info = {"total": 0, "active": 0}
    try:
        rows = db.execute_query(
            "SELECT COUNT(*) as total, SUM(CASE WHEN status='active' THEN 1 ELSE 0 END) as active FROM master.machines"
        )
        if rows:
            machines_info = {"total": rows[0].get("total", 0), "active": rows[0].get("active", 0)}
    except (KeyError, IndexError) as e:
        logger.debug("Machines query: key/index error (table may not exist): %s", e)
        machines_info = {"total": 0, "active": 0}
    except Exception as e:
        logger.debug("Machines query failed (fallback to defaults): %s", e)
        machines_info = {"total": 0, "active": 0}

    dies_info = {"total": 0, "active": 0}
    try:
        rows = db.execute_query(
            "SELECT COUNT(*) as total, SUM(CASE WHEN status='active' THEN 1 ELSE 0 END) as active FROM engineering.dies"
        )
        if rows:
            dies_info = {"total": rows[0].get("total", 0), "active": rows[0].get("active", 0)}
    except (KeyError, IndexError) as e:
        logger.debug("Dies query: key/index error (table may not exist): %s", e)
        dies_info = {"total": 0, "active": 0}
    except Exception as e:
        logger.debug("Dies query failed (fallback to defaults): %s", e)
        dies_info = {"total": 0, "active": 0}

    oee_summary = ""
    for row in (oee_data or []):
        month = row.get("month_start", "?")
        oee_val = row.get("avg_oee", "?")
        strokes = row.get("total_strokes", "?")
        parts = row.get("total_good_parts", "?")
        oee_summary += f"  - {month}: OEE={oee_val}%, golpes={strokes}, piezas_ok={parts}\n"

    if not oee_summary:
        oee_summary = "  (sin datos de OEE disponibles)\n"

    user_question = f"\nPregunta adicional del usuario: {question}" if question else ""

    prompt = f"""Eres el experto en planificacion de capacidad del Grupo Paver (estampacion metalica, troqueles y matrices).

Datos actuales reales de la base de datos:

OEE ultimos 6 meses:
{oee_summary}
Maquinas: {machines_info['total']} total, {machines_info['active']} activas
Troqueles: {dies_info['total']} total, {dies_info['active']} activos

Parametros de simulacion solicitados:
- Periodo de simulacion: {period_months} meses
- OEE objetivo: {target_oee}%
- Nuevos troqueles planificados: {new_dies}
- Nuevas maquinas planificadas: {new_machines}
{user_question}

Genera una proyeccion detallada con:
1. **Produccion estimada por mes** (golpes y piezas buenas)
2. **Cuellos de botella identificados** (maquinas, troqueles, turnos, mantenimiento)
3. **Inversion necesaria estimada** (nuevas maquinas, troqueles, personal)
4. **Recomendaciones PGO** (Pasion, Generosidad, Obsesion) para alcanzar el objetivo
5. **Riesgos** y plan de mitigacion

Responde en castellano. Se concreto con numeros y plazos."""

    model_used = OLLAMA_MODEL_EXPERTS
    result_text = ""
    try:
        async with httpx.AsyncClient(timeout=120.0) as client:
            r = await client.post(
                f"{OLLAMA_BASE}/api/generate",
                json={"model": model_used, "prompt": prompt, "stream": False},
            )
            if r.status_code != 200:
                model_used = OLLAMA_MODEL_EXPERTS
                r = await client.post(
                    f"{OLLAMA_BASE}/api/generate",
                    json={"model": model_used, "prompt": prompt, "stream": False},
                )
            if r.status_code == 200:
                result_text = r.json().get("response", "")
            else:
                return {
                    "error": f"Ollama respondio con status {r.status_code}",
                    "model": model_used,
                }
    except httpx.ConnectError:
        return {"error": "Ollama no disponible (conexion rechazada)", "model": model_used}
    except httpx.TimeoutException:
        return {"error": "Ollama timeout (>120s)", "model": model_used}
    except Exception as e:
        logger.warning("Capacity simulation error: %s", e)
        return {"error": f"Error Ollama: {e}", "model": model_used}

    staff_id = current_user.get("staff_id", "unknown")
    logger.info("Capacity simulation by staff=%s model=%s period=%d target_oee=%d",
                staff_id, model_used, period_months, target_oee)

    return {
        "simulation": result_text,
        "model": model_used,
        "parameters": {
            "period_months": period_months,
            "target_oee": target_oee,
            "new_dies": new_dies,
            "new_machines": new_machines,
        },
        "data_used": {
            "oee": oee_data,
            "machines": machines_info,
            "dies": dies_info,
        },
    }
