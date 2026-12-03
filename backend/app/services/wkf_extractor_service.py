"""WKF Extractor Service - PaverBD
Extrae datos de strip study desde archivos WKF de VISI (formato ZIP con XMLs internos).
Usa 7za.exe de Hexagon para listar/extraer sin necesidad de VISI abierto.

Migración 098: Strip Study automático.
Regla: cualquier campo numérico con < 4 dígitos se rellena con ceros a la izquierda.
"""
import os
import re
import json
import subprocess
import tempfile
import logging
import xml.etree.ElementTree as ET
import defusedxml.ElementTree as DefusedET  # XXE-safe parsing (bandit B314); ET kept for type hints
from typing import Optional, Dict, Any, List
from pathlib import Path

logger = logging.getLogger(__name__)

# Paths de 7za.exe (VISI Hexagon 2025.2)
_7ZA_PATHS = [
    r"C:\Hexagon\VISI2025.2\Bin64\7za.exe",
    r"C:\Hexagon\VISI2025.2\Bin\7za.exe",
    r"C:\Hexagon\VISI2025.2\Bin64\MS3\WNC\exe\i64\7za.exe",
]

# XML tags de interés en WKF para strip study
STRIP_XML_TAGS = [
    "StripWidth", "Progression", "NumberOfStations", "PitchValue",
    "BlankLength", "BlankWidth", "StripLength", "CoilWidth",
    "MaterialCode", "MaterialGrade", "Thickness", "SheetThickness",
    "CuttingPerimeter", "CuttingForce", "DrawingForce", "StripperForce",
    "TotalForce", "RequiredTonnage", "MaterialUtilization", "ScrapPercentage",
    "WeightPerPiece", "BlankArea", "StripAreaPerStep",
]


def find_7za() -> Optional[str]:
    """Encuentra 7za.exe en las rutas conocidas de Hexagon."""
    for path in _7ZA_PATHS:
        if os.path.isfile(path):
            return path
    return None


def is_wkf_zip(wkf_path: str) -> bool:
    """Verifica si el WKF contiene un ZIP (al inicio o embebido).

    VISI 2019+ (v26-v28): ZIP al inicio → PK magic bytes.
    VISI 2025.x (v29-v30): Cabecera propietaria VISI-CAD (~820KB) + ZIP embebido al final.
    En ambos casos 7za.exe puede extraer el contenido.
    """
    try:
        file_size = os.path.getsize(wkf_path)
        with open(wkf_path, "rb") as f:
            # Caso 1: ZIP estándar al inicio
            magic = f.read(4)
            if magic[:2] == b"PK":
                return True
            # Caso 2: WKF VISI-CAD nativo con ZIP embebido (v29/v30)
            # Buscar PK\x03\x04 en los últimos 200KB del archivo
            seek_pos = max(0, file_size - 200_000)
            f.seek(seek_pos)
            tail = f.read()
            return b"PK\x03\x04" in tail
    except Exception:
        return False


def find_embedded_zip_offset(wkf_path: str) -> int:
    """Retorna el offset donde empieza el ZIP embebido en un WKF VISI-CAD v29/v30.
    Retorna -1 si no se encuentra o si el ZIP está al inicio (offset 0).
    """
    try:
        with open(wkf_path, "rb") as f:
            content = f.read()
        # ZIP al inicio
        if content[:2] == b"PK":
            return 0
        # ZIP embebido: usar rfind para encontrar el último PK\x03\x04
        offset = content.rfind(b"PK\x03\x04")
        return offset if offset > 1000 else -1
    except Exception:
        return -1


def list_wkf_contents(wkf_path: str) -> List[str]:
    """Lista el contenido del WKF usando 7za."""
    exe = find_7za()
    if not exe:
        logger.warning("7za.exe no encontrado")
        return []

    try:
        result = subprocess.run(
            [exe, "l", wkf_path],
            capture_output=True, text=True, timeout=30,
        )
        # Parse filenames from 7za output
        files = []
        in_list = False
        for line in result.stdout.splitlines():
            if "---" in line:
                in_list = not in_list
                continue
            if in_list and line.strip():
                # Format: "Date Time Attr Size Compressed Name"
                parts = line.split()
                if len(parts) >= 6:
                    fname = " ".join(parts[5:])
                    files.append(fname)
        return files
    except Exception as e:
        logger.error(f"Error listando WKF: {e}")
        return []


def extract_wkf_xmls(wkf_path: str, output_dir: Optional[str] = None) -> Dict[str, str]:
    """Extrae XMLs del WKF. Devuelve {filename: content}.

    Soporta dos variantes del formato WKF:
    - ZIP al inicio: VISI 2019-2024 (v26-v28) — 7za opera directamente
    - ZIP embebido: VISI 2025.x (v29-v30) — cabecera VISI-CAD + ZIP al final
      En este caso se extrae el ZIP embebido a un archivo temporal primero.

    Prueba múltiples contraseñas ZipCrypto conocidas de Hexagon/VISI.
    """
    exe = find_7za()
    if not exe:
        return {}

    if not output_dir:
        output_dir = tempfile.mkdtemp(prefix="paver_wkf_")

    # --- Soporte WKF v29/v30: extraer ZIP embebido a archivo temporal ---
    actual_zip_path = wkf_path  # por defecto operar directamente
    _tmp_zip_path = None
    zip_offset = find_embedded_zip_offset(wkf_path)
    if zip_offset > 1000:
        # WKF VISI-CAD v29/v30: el ZIP empieza en offset zip_offset
        logger.info("WKF v29/v30 detectado: ZIP embebido en offset %d → extrayendo ZIP temporal", zip_offset)
        try:
            with open(wkf_path, "rb") as f:
                f.seek(zip_offset)
                zip_data = f.read()
            tmp_zip = tempfile.NamedTemporaryFile(suffix=".zip", delete=False, prefix="paver_wkf_embedded_")
            tmp_zip.write(zip_data)
            tmp_zip.close()
            _tmp_zip_path = tmp_zip.name
            actual_zip_path = _tmp_zip_path
        except Exception as e:
            logger.warning("No se pudo extraer ZIP embebido: %s", e)
            actual_zip_path = wkf_path  # fallback al archivo original

    # Contraseñas VISI/Hexagon (prioridad por versión y probabilidad):
    KNOWN_PASSWORDS = [
        # Hexagon standard (VISI 2019-2025)
        "hexagon", "Hexagon", "HEXAGON",
        # VISI 2025.x variants
        "hexagon2025", "hexagon2025.2", "Hexagon2025.2",
        "hexagon2024", "hexagon.2025", "Hexagon.2025",
        # Marca Vero Software (adquirida por Hexagon en 2014)
        "vero", "Vero", "VERO", "VeroSoftware", "verosoftware",
        # VISI Progress/Stamping module
        "progress", "Progress", "PROGRESS",
        "ProgressTool", "progresstool", "ProgressDie", "progressdie",
        "VisiProgress", "visiProgress", "VISIPROGRESS",
        # VISI genérico
        "visi", "VISI", "visi.30", "VISI.30",
        # Hexagon brand variants
        "HxGNVisi2025", "hxgnvisi", "HxGNVisi",
        # Empresa cliente (Paver)
        "paver", "Paver", "PAVER", "paver2025", "Paver2025",
        # Otros productos Hexagon
        "WorkXplore", "workxplore", "3dxpert", "edgecam",
        "manufacturing", "Manufacturing",
        "",  # sin contraseña (WKF no cifrado)
    ]

    # Errores de 7za que indican contraseña incorrecta (continuar con la siguiente)
    WRONG_PWD_SIGNALS = [
        "wrong password", "incorrect password", "bad password",
        "crc failed", "crc error", "data error",        # cifrado correcto pero pwd wrong → CRC fail
        "cannot open", "can not open",
        "enter password", "encrypted",
    ]

    try:
        last_returncode = -1
        extracted_ok = False
        for pwd in KNOWN_PASSWORDS:
            args = [exe, "x", actual_zip_path, f"-o{output_dir}", "-y"]
            if pwd:
                args.append(f"-p{pwd}")
            try:
                r = subprocess.run(args, capture_output=True, text=True, timeout=15)
                last_returncode = r.returncode
                combined = (r.stdout + r.stderr).lower()

                if r.returncode == 0 or "everything is ok" in combined:
                    logger.info("WKF extraido con pwd='%s' (offset=%d)", pwd if pwd else '(vacio)', zip_offset)
                    extracted_ok = True
                    break

                # Comprobar si es error de contraseña → probar siguiente
                if any(sig in combined for sig in WRONG_PWD_SIGNALS):
                    logger.debug("WKF pwd='%s' → wrong (CRC/password error), probando siguiente", pwd)
                    continue

                # Error desconocido — probar siguiente igualmente
                logger.debug("WKF pwd='%s' returncode=%d, probando siguiente", pwd, r.returncode)
                continue

            except subprocess.TimeoutExpired:
                logger.warning("WKF extraccion timeout (15s) con pwd='%s': %s", pwd, wkf_path)
                continue
            except Exception as e:
                logger.debug("WKF 7za attempt pwd='%s': %s", pwd, e)
                continue

        # Limpiar ZIP temporal si se creó
        if _tmp_zip_path:
            try:
                os.unlink(_tmp_zip_path)
            except Exception:
                pass

        # Buscar XMLs y otros archivos de texto
        xmls = {}
        for root_dir, _dirs, files in os.walk(output_dir):
            for fname in files:
                fpath = os.path.join(root_dir, fname)
                # Incluir XML y archivos de texto potenciales
                if fname.lower().endswith((".xml", ".txt", ".dat", ".json")):
                    for enc in ("utf-8", "utf-16", "latin-1", "cp1252"):
                        try:
                            with open(fpath, "r", encoding=enc) as fh:
                                content = fh.read()
                            if content.strip():  # non-empty
                                xmls[fname] = content
                                break
                        except Exception:
                            continue
        if xmls:
            logger.info("WKF '%s': %d ficheros extraidos", Path(wkf_path).name, len(xmls))
        elif not extracted_ok:
            logger.warning(
                "WKF '%s': todas las contraseñas fallaron. "
                "Contraseña desconocida para VISI 2025.2 (v29/v30). "
                "Usar técnica WMI para capturar la contraseña real: abrir WKF en VISI "
                "y monitorizar el proceso 7za.exe con Procmon o el script WMI PowerShell.",
                Path(wkf_path).name
            )
        return xmls
    except Exception as e:
        logger.error("Error extrayendo WKF: %s", e)
        if _tmp_zip_path:
            try:
                os.unlink(_tmp_zip_path)
            except Exception:
                pass
        return {}


def parse_strip_data_from_xmls(xmls: Dict[str, str]) -> Dict[str, Any]:
    """Parsea datos de strip study desde XMLs extraídos del WKF."""
    data: Dict[str, Any] = {}

    for fname, content in xmls.items():
        try:
            root = DefusedET.fromstring(content)
            _extract_recursive(root, data)
        except ET.ParseError:
            # Intentar buscar con regex si XML malformado
            _extract_regex(content, data)

    return data


def _extract_recursive(element: ET.Element, data: Dict[str, Any]):
    """Extrae recursivamente valores de tags conocidos."""
    tag = element.tag.split("}")[-1] if "}" in element.tag else element.tag

    if tag in STRIP_XML_TAGS:
        text = (element.text or "").strip()
        if text:
            # Intentar convertir a número
            try:
                val = float(text.replace(",", "."))
                data[tag] = val
            except ValueError:
                data[tag] = text

    # Buscar atributos también
    for attr_name, attr_val in element.attrib.items():
        clean_attr = attr_name.split("}")[-1] if "}" in attr_name else attr_name
        if clean_attr in STRIP_XML_TAGS:
            try:
                data[clean_attr] = float(attr_val.replace(",", "."))
            except ValueError:
                data[clean_attr] = attr_val

    for child in element:
        _extract_recursive(child, data)


def _extract_regex(content: str, data: Dict[str, Any]):
    """Fallback: busca tags con regex en contenido XML/texto."""
    for tag in STRIP_XML_TAGS:
        # Pattern: <Tag>value</Tag> or Tag="value"
        patterns = [
            rf"<{tag}[^>]*>([^<]+)</{tag}>",
            rf'{tag}\s*=\s*["\']([^"\']+)["\']',
            rf"{tag}\s*:\s*([0-9.,]+)",
        ]
        for pat in patterns:
            m = re.search(pat, content, re.IGNORECASE)
            if m:
                val = m.group(1).strip()
                try:
                    data[tag] = float(val.replace(",", "."))
                except ValueError:
                    data[tag] = val
                break


def analyze_wkf(wkf_path: str) -> Dict[str, Any]:
    """Análisis completo de un archivo WKF.

    Returns dict con:
    - extraction_method: 'wkf_7za' | 'failed'
    - strip data extraída
    - xmls_found: nº de XMLs encontrados
    - raw_data: dict de todos los tags encontrados
    """
    import time
    start = time.time()

    result = {
        "extraction_method": "failed",
        "wkf_path": wkf_path,
        "xmls_found": 0,
        "raw_data": {},
        "analysis_status": "failed",
        "analysis_duration_ms": 0,
    }

    if not os.path.isfile(wkf_path):
        result["error"] = "Archivo WKF no encontrado"
        return result

    if not is_wkf_zip(wkf_path):
        # Formato binario VISI-CAD nativo — intentar extraer con 7za de todos modos
        # (algunos WKF binarios tienen secciones comprimidas internas)
        xmls = extract_wkf_xmls(wkf_path)
        if not xmls:
            # Fallback: intentar leer bounding box desde cfg cacheado
            cfg_data = _try_cached_geometry(wkf_path)
            if cfg_data:
                result["raw_data"] = cfg_data
                result["extraction_method"] = "cfg_cache"
                result["analysis_status"] = "partial"
                result["analysis_duration_ms"] = int((time.time() - start) * 1000)
                result["note"] = "WKF binario VISI-CAD. Usar COM con VISI abierto para strip study completo."
                return result
            result["error"] = "WKF formato binario VISI-CAD. Necesita VISI abierto (COM) para análisis completo."
            result["note"] = "Usar el bridge macro paver_visi_bridge.py desde dentro de VISI para importar datos."
            result["analysis_duration_ms"] = int((time.time() - start) * 1000)
            return result
    else:
        xmls = extract_wkf_xmls(wkf_path)
    result["xmls_found"] = len(xmls)
    result["xml_files"] = list(xmls.keys())

    if not xmls:
        result["error"] = "No se encontraron XMLs dentro del WKF"
        return result

    # Parsear datos
    data = parse_strip_data_from_xmls(xmls)
    result["raw_data"] = data
    result["extraction_method"] = "wkf_7za"

    # Mapear a campos estándar
    result["num_stations"] = _get_int(data, "NumberOfStations")
    result["progression_mm"] = _get_float(data, "Progression", "PitchValue")
    result["coil_width_mm"] = _get_float(data, "CoilWidth", "StripWidth")
    result["strip_length_mm"] = _get_float(data, "StripLength")
    result["blank_length_mm"] = _get_float(data, "BlankLength")
    result["blank_width_mm"] = _get_float(data, "BlankWidth")
    result["blank_area_mm2"] = _get_float(data, "BlankArea")
    result["strip_area_per_step_mm2"] = _get_float(data, "StripAreaPerStep")
    result["material_utilization_pct"] = _get_float(data, "MaterialUtilization")
    result["scrap_pct"] = _get_float(data, "ScrapPercentage")
    result["cutting_perimeter_mm"] = _get_float(data, "CuttingPerimeter")
    result["cutting_force_kn"] = _get_float(data, "CuttingForce")
    result["drawing_force_kn"] = _get_float(data, "DrawingForce")
    result["stripper_force_kn"] = _get_float(data, "StripperForce")
    result["total_force_kn"] = _get_float(data, "TotalForce")
    result["required_tonnage"] = _get_float(data, "RequiredTonnage")
    result["material_code"] = data.get("MaterialCode")
    result["material_grade"] = data.get("MaterialGrade")
    result["thickness_mm"] = _get_float(data, "Thickness", "SheetThickness")
    result["weight_per_piece_g"] = _get_float(data, "WeightPerPiece")

    # Calcular campos derivados si faltan
    if result.get("blank_length_mm") and result.get("blank_width_mm") and not result.get("blank_area_mm2"):
        result["blank_area_mm2"] = round(result["blank_length_mm"] * result["blank_width_mm"], 2)

    if result.get("material_utilization_pct") and not result.get("scrap_pct"):
        result["scrap_pct"] = round(100.0 - result["material_utilization_pct"], 2)

    # Calcular tonelaje recomendado (30% de margen sobre fuerza total)
    if result.get("total_force_kn") and not result.get("recommended_press_tn"):
        tonnage = result["total_force_kn"] / 9.80665  # kN to tons
        result["recommended_press_tn"] = round(tonnage * 1.3, 1)

    # Zero-pad: cualquier campo string puramente numérico con < 4 dígitos
    from app.services.visi_normalizer import normalize_visi_import_dict
    result = normalize_visi_import_dict(result)

    # Estado
    has_data = any(v is not None for k, v in result.items()
                   if k in ("num_stations", "progression_mm", "coil_width_mm"))
    result["analysis_status"] = "completed" if has_data else "partial"
    result["analysis_duration_ms"] = int((time.time() - start) * 1000)

    return result


def _get_float(data: Dict, *keys) -> Optional[float]:
    for k in keys:
        v = data.get(k)
        if v is not None:
            try:
                return float(v)
            except (ValueError, TypeError) as e:
                logger.debug("WKF parse fallback: %s", e)
    return None


def _get_int(data: Dict, *keys) -> Optional[int]:
    for k in keys:
        v = data.get(k)
        if v is not None:
            try:
                return int(float(v))
            except (ValueError, TypeError) as e:
                logger.debug("WKF parse fallback: %s", e)
    return None


def _try_cached_geometry(wkf_path: str) -> Optional[Dict[str, Any]]:
    """Intenta leer geometría cacheada desde archivos .cfg de VISI."""
    cfg_files = [
        r"C:\Hexagon\VISI2ComputeBBoxOutParams.cfg",
        r"C:\Hexagon\VISI2ComputeAreaInParams.cfg",
    ]
    data: Dict[str, Any] = {}
    for cfg_path in cfg_files:
        if not os.path.isfile(cfg_path):
            continue
        try:
            with open(cfg_path, "r") as f:
                for line in f:
                    line = line.strip()
                    if "=" in line:
                        key, val = line.split("=", 1)
                        try:
                            data[key.strip()] = float(val.strip())
                        except ValueError:
                            data[key.strip()] = val.strip()
        except Exception as e:
            logger.debug("WKF extraction non-critical: %s", e)
    return data if data else None
