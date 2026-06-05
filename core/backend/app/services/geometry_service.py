"""
Geometry Analysis Service — PaverBD (M-081)

Extrae métricas geométricas de archivos STEP/VISI/STL y las almacena en
engineering.geometry_analysis.

Estrategia de motores:
  1. cadquery + OCP  → análisis STEP completo (bounding box, volumen, área,
                       topología, detección de agujeros cilíndricos)
  2. visi+cadquery   → para .wkf: VISI BatchConverter/COM convierte a STEP,
                       luego cadquery analiza el STEP resultante
  3. visi_cached     → para .wkf si conversión falla: lee bbox cacheado de
                       los config files de VISI (C:\\Hexagon\\*.cfg)
  4. metadata        → para .wkf sin VISI: extrae solo tamaño y sugiere
                       exportar como STEP
  5. manual          → si no hay ningún motor CAD instalado

Uso:
    from app.services.geometry_service import geometry_service
    result = geometry_service.analyze_file("path/to/file.step")
    geometry_service.save_analysis(result)       # INSERT en BD
    geometry_service.save_analysis(result, db)   # con instancia de BD explícita
"""

import hashlib
import json
import logging
import math
import os
import re
from datetime import datetime
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)

# ── Detección de motor CAD ──────────────────────────────────────────────────

_ENGINE: Optional[str] = None


def _detect_engine() -> str:
    """Detecta qué motor CAD está disponible en el sistema."""
    global _ENGINE
    if _ENGINE is not None:
        return _ENGINE

    try:
        import cadquery as cq  # noqa: F401
        from OCP.GProp import GProp_GProps  # noqa: F401
        _ENGINE = "cadquery"
        logger.info("Geometry engine: cadquery + OCP disponible.")
        return _ENGINE
    except ImportError:
        pass

    try:
        from OCC.Core.STEPControl import STEPControl_Reader  # noqa: F401
        _ENGINE = "pythonocc"
        logger.info("Geometry engine: pythonocc disponible.")
        return _ENGINE
    except ImportError:
        pass

    _ENGINE = "manual"
    logger.warning("No hay motor CAD disponible. Solo análisis de metadatos.")
    return _ENGINE


# ── Utilidades ──────────────────────────────────────────────────────────────

def _sha256_file(path: str) -> str:
    """SHA-256 de un archivo, lectura en bloques de 64KB."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _detect_format(path: str) -> str:
    """Detecta el formato del archivo por extensión."""
    ext = os.path.splitext(path)[1].lower().lstrip(".")
    return {"stp": "step"}.get(ext, ext)


def _count_shapes(shape, shape_type) -> int:
    """Cuenta entidades topológicas de un tipo dado en un shape OCP."""
    from OCP.TopExp import TopExp_Explorer
    explorer = TopExp_Explorer(shape, shape_type)
    count = 0
    while explorer.More():
        count += 1
        explorer.Next()
    return count


def _extract_die_number(filename: str) -> Optional[str]:
    """Intenta extraer un número de troquel del nombre del archivo.
    Patrones: M-2503, M-2503-00, TROQUEL-123, etc."""
    patterns = [
        r"(M-\d{4}(?:-\d{2})?)",          # M-2503 o M-2503-00
        r"(TROQUEL[_-]?\d+)",             # TROQUEL-123
        r"(DIE[_-]?\d+)",                 # DIE-456
        r"(TR\d{4,})",                    # TR2503
    ]
    for pat in patterns:
        m = re.search(pat, filename, re.IGNORECASE)
        if m:
            return m.group(1).upper()
    return None


# ── Análisis STEP con cadquery ──────────────────────────────────────────────

def _analyze_step_cadquery(path: str, result: Dict[str, Any]) -> Dict[str, Any]:
    """Análisis completo de archivo STEP usando cadquery + OCP."""
    import cadquery as cq
    from OCP.GProp import GProp_GProps
    from OCP.BRepGProp import BRepGProp
    from OCP.TopAbs import (
        TopAbs_FACE, TopAbs_EDGE, TopAbs_VERTEX, TopAbs_SOLID
    )
    from OCP.TopExp import TopExp_Explorer
    from OCP.BRepAdaptor import BRepAdaptor_Surface
    from OCP.GeomAbs import GeomAbs_Cylinder

    start = datetime.now()
    try:
        shape = cq.importers.importStep(path)
        solid = shape.val()
        wrapped = solid.wrapped

        # ── Bounding Box ──
        bb = solid.BoundingBox()
        result["bbox_length_mm"] = round(bb.xlen, 3)
        result["bbox_width_mm"] = round(bb.ylen, 3)
        result["bbox_height_mm"] = round(bb.zlen, 3)

        # ── Volumen ──
        vprops = GProp_GProps()
        BRepGProp.VolumeProperties_s(wrapped, vprops)
        result["total_volume_mm3"] = round(abs(vprops.Mass()), 3)

        # ── Área superficial ──
        sprops = GProp_GProps()
        BRepGProp.SurfaceProperties_s(wrapped, sprops)
        result["total_surface_area_mm2"] = round(abs(sprops.Mass()), 3)

        # ── Topología ──
        result["num_solids"] = _count_shapes(wrapped, TopAbs_SOLID)
        result["num_faces"] = _count_shapes(wrapped, TopAbs_FACE)
        result["num_edges"] = _count_shapes(wrapped, TopAbs_EDGE)
        result["num_vertices"] = _count_shapes(wrapped, TopAbs_VERTEX)

        # ── Detección de agujeros cilíndricos ──
        from OCP.TopoDS import TopoDS
        holes: List[Dict[str, Any]] = []
        min_radius = None
        explorer = TopExp_Explorer(wrapped, TopAbs_FACE)
        while explorer.More():
            try:
                face = TopoDS.Face_s(explorer.Current())
                adaptor = BRepAdaptor_Surface(face)
                if adaptor.GetType() == GeomAbs_Cylinder:
                    cylinder = adaptor.Cylinder()
                    radius = cylinder.Radius()
                    diameter = round(radius * 2.0, 3)
                    loc = cylinder.Location()
                    holes.append({
                        "diameter_mm": diameter,
                        "type": "cylindrical",
                        "position": {
                            "x": round(loc.X(), 3),
                            "y": round(loc.Y(), 3),
                            "z": round(loc.Z(), 3),
                        },
                    })
                    if min_radius is None or radius < min_radius:
                        min_radius = radius
            except Exception as e:
                pass  # Cara no analizable, skip
            explorer.Next()

        result["num_holes"] = len(holes)
        if holes:
            result["holes_json"] = json.dumps(holes, ensure_ascii=False)
        if min_radius is not None:
            result["min_radius_mm"] = round(min_radius, 3)

        result["analysis_status"] = "completed"
        result["analysis_engine"] = "cadquery"

    except Exception as e:
        result["analysis_status"] = "failed"
        result["error_message"] = str(e)[:500]
        logger.error("Error analizando STEP %s: %s", path, e)

    elapsed = (datetime.now() - start).total_seconds() * 1000
    result["analysis_duration_ms"] = int(elapsed)
    result["analyzed_at"] = datetime.now().isoformat(timespec="milliseconds")
    return result


# ── Análisis WKF (propietario VISI) ────────────────────────────────────────

def _analyze_wkf(path: str, result: Dict[str, Any]) -> Dict[str, Any]:
    """Análisis parcial de archivo .wkf (formato propietario VISI).
    Solo extrae metadatos de archivo; sugiere exportar como STEP."""
    result["analysis_engine"] = "metadata"
    result["analysis_status"] = "partial"
    result["error_message"] = (
        "WKF es formato propietario VISI. "
        "Exportar como STEP desde VISI para análisis geométrico completo."
    )
    size = os.path.getsize(path)
    if size > 10_000_000:
        result["ai_description"] = (
            "Archivo VISI grande (>10MB) — probable ensamblaje completo "
            "o troquel complejo con múltiples componentes."
        )
    elif size > 1_000_000:
        result["ai_description"] = (
            "Archivo VISI medio (1-10MB) — probable componente individual "
            "o sub-ensamblaje de troquel."
        )
    else:
        result["ai_description"] = (
            "Archivo VISI pequeño (<1MB) — probable pieza simple, "
            "esquema de banda o sketch 2D."
        )
    result["ai_suggestions"] = (
        "Abrir en VISI y exportar como .step para obtener análisis geométrico "
        "completo (volumen, área, agujeros, bounding box)."
    )
    result["analyzed_at"] = datetime.now().isoformat(timespec="milliseconds")
    return result


# ── Servicio principal ──────────────────────────────────────────────────────

class GeometryAnalysisService:
    """Servicio de análisis geométrico para archivos STEP/VISI/STL."""

    def __init__(self):
        self.engine = _detect_engine()

    def analyze_file(self, file_path: str) -> Dict[str, Any]:
        """Analiza un archivo CAD y retorna diccionario de métricas.

        Args:
            file_path: Ruta absoluta al archivo CAD.

        Returns:
            dict con todas las métricas extraídas, listo para INSERT en BD.
        """
        if not os.path.isfile(file_path):
            return {
                "source_file_path": file_path,
                "source_file_name": os.path.basename(file_path),
                "analysis_status": "failed",
                "error_message": f"Archivo no encontrado: {file_path}",
            }

        file_format = _detect_format(file_path)
        file_size = os.path.getsize(file_path)

        result: Dict[str, Any] = {
            "source_file_path": file_path,
            "source_file_name": os.path.basename(file_path),
            "source_file_hash": _sha256_file(file_path),
            "file_format": file_format,
            "file_size_bytes": file_size,
            "analysis_status": "processing",
            "analysis_engine": self.engine,
        }

        # Intentar resolver die_number
        die_num = _extract_die_number(result["source_file_name"])
        if die_num:
            result["_die_number_hint"] = die_num

        # Dispatch por formato + motor
        if file_format in ("step", "stp") and self.engine == "cadquery":
            return _analyze_step_cadquery(file_path, result)
        elif file_format == "wkf":
            return self._analyze_wkf_with_visi(file_path, result)
        else:
            result["analysis_status"] = "partial"
            result["analysis_engine"] = "metadata"
            result["error_message"] = (
                f"Motor '{self.engine}' no soporta formato '.{file_format}'. "
                "Exportar como STEP para análisis completo."
            )
            result["analyzed_at"] = datetime.now().isoformat(timespec="milliseconds")
            return result

    def _analyze_wkf_with_visi(
        self, file_path: str, result: Dict[str, Any]
    ) -> Dict[str, Any]:
        """Analyze a .wkf file using VISI engines + cadquery fallback.

        Pipeline:
          1. Try VISI conversion WKF→STEP (COM or BatchConverter)
          2. If STEP obtained → full cadquery analysis on the converted STEP
          3. If conversion fails → try reading cached VISI bbox from config
          4. Final fallback → metadata-only analysis
        """
        from app.services.visi_engine_service import visi_engine

        if not visi_engine.is_available():
            logger.info("VISI not available — falling back to metadata for %s", file_path)
            return _analyze_wkf(file_path, result)

        # Step 1: Try WKF → STEP conversion
        import tempfile
        convert_dir = os.path.join(
            os.path.dirname(file_path), "_visi_converted"
        )
        os.makedirs(convert_dir, exist_ok=True)

        step_path = visi_engine.convert_wkf_to_step(file_path, convert_dir)

        if step_path and os.path.isfile(step_path) and self.engine == "cadquery":
            # Full cadquery analysis on the converted STEP
            logger.info(
                "VISI WKF→STEP conversion succeeded — analyzing with cadquery: %s",
                step_path,
            )
            result["analysis_engine"] = "visi+cadquery"
            result["visi_converted_step"] = step_path
            result = _analyze_step_cadquery(step_path, result)
            # Restore original WKF format info
            result["file_format"] = "wkf"
            result["source_file_path"] = file_path
            result["source_file_name"] = os.path.basename(file_path)
            if result.get("analysis_status") == "completed":
                result["ai_description"] = (
                    "Archivo VISI .wkf convertido automáticamente a STEP por "
                    "VISI BatchConverter/COM y analizado con cadquery. "
                    "Análisis geométrico completo disponible."
                )
            return result

        # Step 2: Try reading cached VISI bbox from config files
        cached_bbox = visi_engine.read_cached_bbox()
        if cached_bbox:
            logger.info(
                "Using VISI cached bbox for %s (from %s)",
                file_path,
                cached_bbox.get("cfg_file"),
            )
            result["analysis_engine"] = "visi_cached"
            result["analysis_status"] = "partial"
            result["bbox_length_mm"] = cached_bbox.get("bbox_length_mm")
            result["bbox_width_mm"] = cached_bbox.get("bbox_width_mm")
            result["bbox_height_mm"] = cached_bbox.get("bbox_height_mm")
            result["ai_description"] = (
                "Archivo VISI .wkf — bounding box obtenido de la caché de VISI "
                f"(última computación: {cached_bbox.get('cfg_modified', 'desconocido')}). "
                "Para análisis completo, abrir en VISI y exportar como STEP, "
                "o asegurar que VISI esté abierto para conversión automática."
            )
            result["ai_suggestions"] = (
                "Opciones para análisis completo: "
                "1) Abrir VISI y reintentar (COM automation). "
                "2) Exportar manualmente como .step desde VISI. "
                "3) Usar BatchConverter con VISI GUI activo."
            )
            result["analyzed_at"] = datetime.now().isoformat(timespec="milliseconds")
            return result

        # Step 3: Fallback to metadata-only
        logger.info(
            "VISI conversion failed and no cached bbox — metadata-only for %s",
            file_path,
        )
        result = _analyze_wkf(file_path, result)
        result["ai_suggestions"] = (
            "VISI 2025.2 está instalado pero no se pudo convertir el archivo. "
            "Opciones: 1) Abrir VISI GUI para habilitar COM automation. "
            "2) Exportar manualmente como .step. "
            "3) Usar BatchConverter con display activo."
        )
        return result

    def save_analysis(self, analysis: Dict[str, Any], database=None) -> Optional[str]:
        """Guarda un resultado de análisis en engineering.geometry_analysis.

        Tras guardar, si el análisis fue exitoso y hay agujeros/features,
        ejecuta la clasificación automática con FeatureClassifier (M-082).

        Args:
            analysis: dict retornado por analyze_file().
            database: instancia de Database (usa app.database.db por defecto).

        Returns:
            ID del registro creado, o None si error.
        """
        if database is None:
            from app.database import db as database

        # Resolver die_id desde die_number hint
        die_id = analysis.get("die_id")
        die_hint = analysis.pop("_die_number_hint", None)
        if die_id is None and die_hint:
            row = database.execute_query(
                "SELECT TOP 1 id FROM engineering.dies WHERE die_number = ? AND is_active = 1",
                (die_hint,),
            )
            if row:
                die_id = row[0].get("id")

        try:
            result = database.execute_query(
                """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                   INSERT INTO engineering.geometry_analysis
                   (id, source_file_path, source_file_name, source_file_hash,
                    file_format, file_size_bytes, die_id, component_def_id, strip_design_id,
                    num_solids, num_faces, num_edges, num_vertices,
                    bbox_length_mm, bbox_width_mm, bbox_height_mm,
                    total_volume_mm3, total_surface_area_mm2, total_perimeter_mm,
                    num_holes, num_slots, num_bends, num_embosses,
                    min_radius_mm, max_thickness_mm, min_thickness_mm,
                    holes_json, features_json,
                    analysis_status, analysis_engine, analysis_duration_ms,
                    error_message, analyzed_at, analyzed_by,
                    ai_description, ai_suggestions)
                OUTPUT INSERTED.id INTO @tmp
                VALUES
                   (NEWID(), ?, ?, ?,
                    ?, ?, ?, ?, ?,
                    ?, ?, ?, ?,
                    ?, ?, ?,
                    ?, ?, ?,
                    ?, ?, ?, ?,
                    ?, ?, ?,
                    ?, ?,
                    ?, ?, ?,
                    ?, ?, ?,
                    ?, ?);
                   SELECT id FROM @tmp;""",
                (
                    analysis.get("source_file_path"),
                    analysis.get("source_file_name"),
                    analysis.get("source_file_hash"),
                    analysis.get("file_format"),
                    analysis.get("file_size_bytes"),
                    die_id,
                    analysis.get("component_def_id"),
                    analysis.get("strip_design_id"),
                    analysis.get("num_solids"),
                    analysis.get("num_faces"),
                    analysis.get("num_edges"),
                    analysis.get("num_vertices"),
                    analysis.get("bbox_length_mm"),
                    analysis.get("bbox_width_mm"),
                    analysis.get("bbox_height_mm"),
                    analysis.get("total_volume_mm3"),
                    analysis.get("total_surface_area_mm2"),
                    analysis.get("total_perimeter_mm"),
                    analysis.get("num_holes"),
                    analysis.get("num_slots"),
                    analysis.get("num_bends"),
                    analysis.get("num_embosses"),
                    analysis.get("min_radius_mm"),
                    analysis.get("max_thickness_mm"),
                    analysis.get("min_thickness_mm"),
                    analysis.get("holes_json"),
                    analysis.get("features_json"),
                    analysis.get("analysis_status", "pending"),
                    analysis.get("analysis_engine"),
                    analysis.get("analysis_duration_ms"),
                    analysis.get("error_message"),
                    analysis.get("analyzed_at"),
                    analysis.get("analyzed_by"),
                    analysis.get("ai_description"),
                    analysis.get("ai_suggestions"),
                ),
            )
            if result and len(result) > 0:
                new_id = str(result[0].get("id", ""))
                logger.info(
                    "Geometry analysis guardado: %s → %s (%s)",
                    analysis.get("source_file_name"),
                    analysis.get("analysis_status"),
                    new_id[:8],
                )

                # M-082: Auto-classify features if analysis completed with geometry
                if analysis.get("analysis_status") == "completed":
                    self._auto_classify_features(analysis, new_id, database)

                return new_id
        except Exception as e:
            logger.error("Error guardando geometry analysis: %s", e)
        return None

    def _auto_classify_features(
        self, analysis: Dict[str, Any], analysis_id: str, database
    ) -> None:
        """Classify detected features using FeatureClassifier (M-082).

        Called automatically after saving a completed analysis.
        """
        try:
            from app.services.feature_classifier import feature_classifier

            has_holes = analysis.get("holes_json")
            has_features = analysis.get("features_json")
            if not has_holes and not has_features:
                return

            feature_classifier.load_rules(database)
            features = feature_classifier.classify_features(analysis)
            if features:
                saved = feature_classifier.save_detected_features(
                    features, analysis_id, database
                )
                logger.info(
                    "M-082: %d features auto-clasificados para analysis %s",
                    saved, analysis_id[:8],
                )
        except Exception as e:
            logger.warning("M-082: Error en auto-clasificacion: %s", e)

    def is_already_analyzed(self, file_hash: str, database=None) -> bool:
        """Comprueba si un archivo ya fue analizado (por SHA-256)."""
        if database is None:
            from app.database import db as database
        row = database.execute_scalar(
            """SELECT COUNT(*) FROM engineering.geometry_analysis
               WHERE source_file_hash = ? AND is_active = 1""",
            (file_hash,),
        )
        return (row or 0) > 0


# Instancia global (singleton)
geometry_service = GeometryAnalysisService()
