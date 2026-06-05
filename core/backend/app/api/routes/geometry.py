"""
Geometry Analysis Router — PaverBD (M-081 + M-082 + M-083)

Endpoints para gestionar análisis geométrico de archivos STEP/VISI:
  GET  /geometry/analyses              — Lista todos los análisis
  GET  /geometry/analyses/{id}         — Detalle con métricas
  POST /geometry/analyze               — Disparar análisis de un archivo
  GET  /geometry/die/{die_id}          — Análisis asociados a un troquel
  GET  /geometry/stats                 — Estadísticas globales

M-082 Feature Learning:
  GET  /geometry/analyses/{id}/features — Features detectados con predicción
  PUT  /geometry/features/{id}/validate — Experto valida/corrige un feature
  GET  /geometry/learning-stats         — Estadísticas de aprendizaje
  GET  /geometry/rules                  — Reglas de clasificación con accuracy

M-083 Version Comparison (IMPROVEMENT 9):
  GET  /geometry/compare/{id1}/{id2}   — Compara dos análisis geométricos
  GET  /geometry/die/{die_id}/versions — Lista versiones de análisis de un troquel
"""

import json
import logging
import os
from fastapi import APIRouter, Depends, HTTPException, Query, UploadFile, File
from pydantic import BaseModel
from typing import List, Optional

from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.database import db
from app.config import settings
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Modelos ─────────────────────────────────────────────────────────────────

class AnalyzeRequest(BaseModel):
    """Solicitud de análisis por ruta de archivo."""
    file_path: str
    die_id: Optional[str] = None
    strip_design_id: Optional[str] = None


# ── GET /geometry/visi-engines ──────────────────────────────────────────────

@router.get("/visi-engines")
@catch_api_errors
async def visi_engine_status(
    current_user: dict = Depends(require_security_level(2)),
):
    """Returns VISI Hexagon engine availability, version, and capabilities.

    Reports which compute engines are installed, COM registration status,
    supported formats, cached computation results, and known limitations.
    """
    from app.services.visi_engine_service import visi_engine
    return {"visi": visi_engine.get_engine_info()}


# ── GET /geometry/analyses ──────────────────────────────────────────────────

@router.get("/analyses")
@catch_api_errors
async def list_geometry_analyses(
    status: Optional[str] = Query(None, description="Filtrar por estado"),
    file_format: Optional[str] = Query(None, description="Filtrar por formato"),
    die_id: Optional[str] = Query(None, description="Filtrar por troquel"),
    limit: int = Query(50, ge=1, le=200),
    offset: int = Query(0, ge=0),
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista análisis geométricos con filtros opcionales."""
    # RLS: filtra por company_id del usuario (engineering.geometry_analysis tiene company_id)
    rls_sql, rls_params = rls_company_filter(current_user, "")
    base = f"""SELECT id, source_file_name, file_format, file_size_bytes,
                     analysis_status, analysis_engine,
                     bbox_length_mm, bbox_width_mm, bbox_height_mm,
                     total_volume_mm3, total_surface_area_mm2,
                     num_solids, num_faces, num_edges, num_holes,
                     min_radius_mm, analysis_duration_ms,
                     die_id, ai_description, analyzed_at, created_at
              FROM engineering.geometry_analysis
              WHERE is_active = 1 AND {rls_sql}"""
    params = list(rls_params)

    if status:
        base += " AND analysis_status = ?"
        params.append(status)
    if file_format:
        base += " AND file_format = ?"
        params.append(file_format)
    if die_id:
        base += " AND die_id = ?"
        params.append(die_id)

    base += " ORDER BY created_at DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, limit])

    rows = db.execute_query(base, tuple(params))

    # Count total (con mismo RLS)
    count_q = f"""SELECT COUNT(*) AS total FROM engineering.geometry_analysis
                 WHERE is_active = 1 AND {rls_sql}"""
    count_params = list(rls_params)
    if status:
        count_q += " AND analysis_status = ?"
        count_params.append(status)
    if file_format:
        count_q += " AND file_format = ?"
        count_params.append(file_format)
    if die_id:
        count_q += " AND die_id = ?"
        count_params.append(die_id)

    total_row = db.execute_query(count_q, tuple(count_params) if count_params else None)
    total = total_row[0]["total"] if total_row else 0

    return {"analyses": rows, "count": len(rows), "total": total}


# ── GET /geometry/analyses/{id} ─────────────────────────────────────────────

@router.get("/analyses/{analysis_id}")
@catch_api_errors
async def get_geometry_analysis(
    analysis_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    """Detalle completo de un análisis geométrico."""
    # RLS: filtra por company_id del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "ga.")
    rows = db.execute_query(
        f"""SELECT ga.*,
                  d.die_number, d.notes AS die_notes
           FROM engineering.geometry_analysis ga
           LEFT JOIN engineering.dies d ON d.id = ga.die_id
           WHERE ga.id = ? AND ga.is_active = 1 AND {rls_sql}""",
        tuple([analysis_id, *rls_params]),
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Análisis no encontrado.")
    return {"analysis": rows[0]}


# ── POST /geometry/analyze ──────────────────────────────────────────────────

@router.post("/analyze")
@catch_api_errors
async def trigger_analysis(
    req: AnalyzeRequest,
    current_user: dict = Depends(require_security_level(3)),
):
    """Dispara análisis geométrico de un archivo por ruta.

    El archivo debe existir en el servidor (dentro de storage/).
    """
    from app.services.geometry_service import geometry_service

    # Validar que la ruta esté dentro de storage (seguridad)
    storage_root = os.path.abspath(settings.STORAGE_ROOT)
    abs_path = os.path.abspath(req.file_path)
    if not abs_path.startswith(storage_root):
        # También permitir rutas absolutas dentro del VISI storage
        visi_root = os.path.abspath(settings.VISI_STORAGE_ROOT)
        strip_root = os.path.abspath(settings.VISI_STRIP_DESIGNS_PATH)
        if not (abs_path.startswith(visi_root) or abs_path.startswith(strip_root)):
            raise HTTPException(
                status_code=400,
                detail="La ruta debe estar dentro del directorio de almacenamiento.",
            )

    if not os.path.isfile(abs_path):
        raise HTTPException(status_code=404, detail=f"Archivo no encontrado: {req.file_path}")

    # Analizar
    result = geometry_service.analyze_file(abs_path)

    # Inyectar die_id y strip_design_id si proporcionados
    if req.die_id:
        result["die_id"] = req.die_id
    if req.strip_design_id:
        result["strip_design_id"] = req.strip_design_id

    result["analyzed_by"] = current_user.get("staff_id")

    # Guardar
    new_id = geometry_service.save_analysis(result, db)
    if not new_id:
        raise HTTPException(status_code=500, detail="Error guardando análisis en BD.")

    return {
        "status": "analyzed",
        "id": new_id,
        "analysis_status": result.get("analysis_status"),
        "analysis_engine": result.get("analysis_engine"),
        "bbox": {
            "length_mm": result.get("bbox_length_mm"),
            "width_mm": result.get("bbox_width_mm"),
            "height_mm": result.get("bbox_height_mm"),
        },
        "volume_mm3": result.get("total_volume_mm3"),
        "surface_area_mm2": result.get("total_surface_area_mm2"),
        "num_faces": result.get("num_faces"),
        "num_holes": result.get("num_holes"),
        "duration_ms": result.get("analysis_duration_ms"),
    }


# ── POST /geometry/upload-and-analyze ───────────────────────────────────────

@router.post("/upload-and-analyze")
@catch_api_errors
async def upload_and_analyze(
    file: UploadFile = File(...),
    die_id: Optional[str] = Query(None),
    current_user: dict = Depends(require_security_level(3)),
):
    """Sube un archivo STEP/WKF y dispara análisis inmediato."""
    from app.services.geometry_service import geometry_service

    # Validar extensión
    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext not in {".step", ".stp", ".wkf", ".stl", ".iges"}:
        raise HTTPException(
            status_code=400,
            detail=f"Formato no soportado: {ext}. Use .step, .stp, .wkf, .stl o .iges.",
        )

    # Guardar archivo en strip_designs
    dest_dir = settings.VISI_STRIP_DESIGNS_PATH
    os.makedirs(dest_dir, exist_ok=True)
    dest_path = os.path.join(dest_dir, file.filename)

    # Si ya existe, añadir sufijo
    if os.path.exists(dest_path):
        base, fext = os.path.splitext(file.filename)
        from datetime import datetime
        ts = datetime.now().strftime("%Y%m%d_%H%M%S")
        dest_path = os.path.join(dest_dir, f"{base}_{ts}{fext}")

    content = await file.read()
    with open(dest_path, "wb") as f:
        f.write(content)

    logger.info("Archivo subido para análisis: %s (%d bytes)", dest_path, len(content))

    # Analizar
    result = geometry_service.analyze_file(dest_path)
    if die_id:
        result["die_id"] = die_id
    result["analyzed_by"] = current_user.get("staff_id")

    new_id = geometry_service.save_analysis(result, db)
    if not new_id:
        raise HTTPException(status_code=500, detail="Error guardando análisis en BD.")

    # Auto-classify component type
    from app.services.component_classifier import classify_component
    classification = classify_component(
        filename=file.filename or "",
        bbox_length_mm=result.get("bbox_length_mm"),
        bbox_width_mm=result.get("bbox_width_mm"),
        bbox_height_mm=result.get("bbox_height_mm"),
        total_volume_mm3=result.get("total_volume_mm3"),
        num_holes=result.get("num_holes"),
        num_solids=result.get("num_solids"),
    )

    return {
        "status": "uploaded_and_analyzed",
        "id": new_id,
        "file_path": dest_path,
        "analysis_status": result.get("analysis_status"),
        "analysis_engine": result.get("analysis_engine"),
        "bbox": {
            "length_mm": result.get("bbox_length_mm"),
            "width_mm": result.get("bbox_width_mm"),
            "height_mm": result.get("bbox_height_mm"),
        },
        "volume_mm3": result.get("total_volume_mm3"),
        "num_faces": result.get("num_faces"),
        "num_holes": result.get("num_holes"),
        "component_classification": classification,
    }


# ── GET /geometry/die/{die_id} ──────────────────────────────────────────────

@router.get("/die/{die_id}")
@catch_api_errors
async def get_geometry_by_die(
    die_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista análisis geométricos asociados a un troquel específico."""
    rows = db.execute_query(
        """SELECT id, source_file_name, file_format, analysis_status,
                  bbox_length_mm, bbox_width_mm, bbox_height_mm,
                  total_volume_mm3, total_surface_area_mm2,
                  num_faces, num_holes, min_radius_mm,
                  analysis_engine, analyzed_at, ai_description
           FROM engineering.geometry_analysis
           WHERE die_id = ? AND is_active = 1
           ORDER BY analyzed_at DESC""",
        (die_id,),
    )
    return {"analyses": rows, "count": len(rows), "die_id": die_id}


# ── GET /geometry/stats ─────────────────────────────────────────────────────

@router.get("/stats")
@catch_api_errors
async def geometry_stats(
    current_user: dict = Depends(require_security_level(2)),
):
    """Estadísticas globales de análisis geométrico."""
    rows = db.execute_query(
        """SELECT
              COUNT(*) AS total_analyses,
              SUM(CASE WHEN analysis_status = 'completed' THEN 1 ELSE 0 END) AS completed,
              SUM(CASE WHEN analysis_status = 'partial' THEN 1 ELSE 0 END) AS partial,
              SUM(CASE WHEN analysis_status = 'failed' THEN 1 ELSE 0 END) AS failed,
              SUM(CASE WHEN analysis_status = 'pending' THEN 1 ELSE 0 END) AS pending,
              SUM(CASE WHEN file_format IN ('step','stp') THEN 1 ELSE 0 END) AS step_files,
              SUM(CASE WHEN file_format = 'wkf' THEN 1 ELSE 0 END) AS wkf_files,
              AVG(analysis_duration_ms) AS avg_duration_ms,
              AVG(total_volume_mm3) AS avg_volume_mm3,
              SUM(num_holes) AS total_holes_detected
           FROM engineering.geometry_analysis
           WHERE is_active = 1"""
    )
    engines = db.execute_query(
        """SELECT analysis_engine, COUNT(*) AS count
           FROM engineering.geometry_analysis
           WHERE is_active = 1
           GROUP BY analysis_engine"""
    )
    return {
        "stats": rows[0] if rows else {},
        "engines": engines,
    }


# ==============================================================================
# M-082: Feature Learning Endpoints
# ==============================================================================


class ValidateFeatureRequest(BaseModel):
    """Solicitud de validación de un feature por un experto."""
    validated_feature_type: str
    expert_notes: Optional[str] = None


# ── GET /geometry/analyses/{id}/features ─────────────────────────────────────

@router.get("/analyses/{analysis_id}/features")
@catch_api_errors
async def list_detected_features(
    analysis_id: str,
    status: Optional[str] = Query(None, description="Filtrar por validation_status"),
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista features detectados de un análisis con sus predicciones."""
    base = """SELECT df.id, df.feature_index, df.surface_type,
                     df.diameter_mm, df.depth_mm, df.radius_mm,
                     df.length_mm, df.width_mm, df.angle_deg, df.area_mm2,
                     df.position_x, df.position_y, df.position_z,
                     df.axis_x, df.axis_y, df.axis_z,
                     df.is_through,
                     df.predicted_feature_type, df.predicted_confidence,
                     df.matched_rule_id,
                     df.validated_feature_type, df.validated_by, df.validated_at,
                     df.validation_status, df.expert_notes,
                     fr.rule_name AS matched_rule_name,
                     fr.accuracy_pct AS rule_accuracy
              FROM engineering.detected_features df
              LEFT JOIN engineering.feature_rules fr ON fr.id = df.matched_rule_id
              WHERE df.geometry_analysis_id = ? AND df.is_active = 1"""
    params: list = [analysis_id]

    if status:
        base += " AND df.validation_status = ?"
        params.append(status)

    base += " ORDER BY df.feature_index"
    rows = db.execute_query(base, tuple(params))

    # Summary stats
    total = len(rows) if rows else 0
    pending = sum(1 for r in (rows or []) if r.get("validation_status") == "pending")
    confirmed = sum(1 for r in (rows or []) if r.get("validation_status") == "confirmed")
    corrected = sum(1 for r in (rows or []) if r.get("validation_status") == "corrected")

    return {
        "features": rows or [],
        "total": total,
        "pending": pending,
        "confirmed": confirmed,
        "corrected": corrected,
        "analysis_id": analysis_id,
    }


# ── PUT /geometry/features/{id}/validate ─────────────────────────────────────

@router.put("/features/{feature_id}/validate")
@catch_api_errors
async def validate_feature(
    feature_id: str,
    req: ValidateFeatureRequest,
    current_user: dict = Depends(require_security_level(3)),
):
    """Experto valida o corrige la clasificación de un feature.

    Si validated_feature_type coincide con la predicción → confirmación.
    Si difiere → corrección (el sistema aprende del error).
    """
    from app.services.feature_classifier import feature_classifier, FEATURE_TYPES

    # Validate feature_type
    if req.validated_feature_type not in FEATURE_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"feature_type no válido: {req.validated_feature_type}",
        )

    # Get current prediction
    rows = db.execute_query(
        "SELECT predicted_feature_type FROM engineering.detected_features WHERE id = ?",
        (feature_id,),
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Feature no encontrado.")

    predicted = rows[0].get("predicted_feature_type")
    was_correct = (predicted == req.validated_feature_type)

    # Load rules and process learning
    feature_classifier.load_rules(db)
    result = feature_classifier.learn_from_validation(
        feature_id=feature_id,
        validated_type=req.validated_feature_type,
        was_correct=was_correct,
        expert_notes=req.expert_notes,
        staff_id=current_user.get("staff_id"),
        database=db,
    )

    # If system suggests a new rule, auto-create it
    if result.get("new_rule_suggested") and result.get("suggested_rule"):
        new_rule_id = feature_classifier.create_rule_from_suggestion(
            result["suggested_rule"],
            current_user.get("staff_id"),
            db,
        )
        if new_rule_id:
            result["new_rule_created"] = new_rule_id

    return {
        "status": "confirmed" if was_correct else "corrected",
        "feature_id": feature_id,
        "validated_type": req.validated_feature_type,
        "was_correct": was_correct,
        "learning": result,
    }


# ── GET /geometry/learning-stats ─────────────────────────────────────────────

@router.get("/learning-stats")
@catch_api_errors
async def learning_stats(
    current_user: dict = Depends(require_security_level(2)),
):
    """Estadísticas de cómo el sistema de aprendizaje está mejorando."""
    # Overall stats
    overall = db.execute_query(
        """SELECT
              COUNT(*) AS total_features,
              SUM(CASE WHEN validation_status = 'confirmed' THEN 1 ELSE 0 END) AS confirmed,
              SUM(CASE WHEN validation_status = 'corrected' THEN 1 ELSE 0 END) AS corrected,
              SUM(CASE WHEN validation_status = 'rejected' THEN 1 ELSE 0 END) AS rejected,
              SUM(CASE WHEN validation_status = 'pending' THEN 1 ELSE 0 END) AS pending,
              CASE WHEN SUM(CASE WHEN validation_status IN ('confirmed','corrected') THEN 1 ELSE 0 END) > 0
                   THEN CAST(SUM(CASE WHEN validation_status = 'confirmed' THEN 1 ELSE 0 END) * 100.0
                             / SUM(CASE WHEN validation_status IN ('confirmed','corrected') THEN 1 ELSE 0 END)
                             AS DECIMAL(5,1))
                   ELSE 0 END AS overall_accuracy_pct
           FROM engineering.detected_features
           WHERE is_active = 1"""
    )

    # Rule performance
    rules = db.execute_query(
        """SELECT TOP 20 rule_name, feature_type, times_matched,
                  times_confirmed, times_rejected, accuracy_pct, priority
           FROM engineering.feature_rules
           WHERE is_active = 1
           ORDER BY times_matched DESC"""
    )

    # Recent learning events
    events = db.execute_query(
        """SELECT TOP 20 event_type, details, created_at
           FROM engineering.feature_learning_log
           ORDER BY created_at DESC"""
    )

    # Accuracy trend by type
    by_type = db.execute_query(
        """SELECT predicted_feature_type,
                  COUNT(*) AS total,
                  SUM(CASE WHEN validation_status = 'confirmed' THEN 1 ELSE 0 END) AS confirmed,
                  SUM(CASE WHEN validation_status = 'corrected' THEN 1 ELSE 0 END) AS corrected
           FROM engineering.detected_features
           WHERE validation_status IN ('confirmed','corrected') AND is_active = 1
           GROUP BY predicted_feature_type
           ORDER BY total DESC"""
    )

    return {
        "overall": overall[0] if overall else {},
        "rules": rules or [],
        "recent_events": events or [],
        "accuracy_by_type": by_type or [],
    }


# ── GET /geometry/rules ──────────────────────────────────────────────────────

@router.get("/rules")
@catch_api_errors
async def list_feature_rules(
    feature_type: Optional[str] = Query(None),
    active_only: bool = Query(True),
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista reglas de clasificación con estadísticas de accuracy."""
    base = """SELECT id, rule_name, feature_type, surface_type,
                     min_diameter_mm, max_diameter_mm,
                     min_depth_mm, max_depth_mm,
                     is_through, min_radius_mm, max_radius_mm,
                     position_zone, orientation,
                     confidence_threshold, priority,
                     times_matched, times_confirmed, times_rejected,
                     accuracy_pct, created_by, created_at, modified_at, is_active
              FROM engineering.feature_rules
              WHERE 1=1"""
    params: list = []

    if active_only:
        base += " AND is_active = 1"
    if feature_type:
        base += " AND feature_type = ?"
        params.append(feature_type)

    base += " ORDER BY priority ASC"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"rules": rows or [], "count": len(rows or [])}


# ── IMPROVEMENT 9: Version Comparison ────────────────────────────────────

@router.get("/compare/{id1}/{id2}")
@catch_api_errors
async def compare_geometry_analyses(
    id1: str,
    id2: str,
    current_user: dict = Depends(require_security_level(2)),
):
    """Compara dos analisis geometricos y devuelve un diff de cambios.

    IMPROVEMENT 9: Permite comparar dimensiones, features y topologia
    entre dos versiones de analisis del mismo troquel o distintos.
    """
    # Fetch both analyses (V519 refactor: schema real engineering.geometry_analysis singular)
    a1 = db.execute_query(
        "SELECT id, die_id, source_file_name, source_file_hash, analysis_status, "
        "bbox_length_mm, bbox_width_mm, bbox_height_mm, "
        "total_volume_mm3, total_surface_area_mm2, "
        "num_solids, num_faces, num_edges, num_vertices, "
        "created_at "
        "FROM engineering.geometry_analysis WHERE id = ? AND is_active = 1", [id1]
    )
    a2 = db.execute_query(
        "SELECT id, die_id, source_file_name, source_file_hash, analysis_status, "
        "bbox_length_mm, bbox_width_mm, bbox_height_mm, "
        "total_volume_mm3, total_surface_area_mm2, "
        "num_solids, num_faces, num_edges, num_vertices, "
        "created_at "
        "FROM engineering.geometry_analysis WHERE id = ? AND is_active = 1", [id2]
    )

    if not a1:
        raise HTTPException(status_code=404, detail=f"Analisis {id1} no encontrado")
    if not a2:
        raise HTTPException(status_code=404, detail=f"Analisis {id2} no encontrado")

    a1 = dict(a1[0])
    a2 = dict(a2[0])

    # Calculate diffs for numeric fields (V519 schema real)
    numeric_fields = [
        "bbox_length_mm", "bbox_width_mm", "bbox_height_mm",
        "total_volume_mm3", "total_surface_area_mm2",
        "num_solids", "num_faces", "num_edges", "num_vertices",
    ]

    diffs = {}
    for field in numeric_fields:
        v1 = a1.get(field)
        v2 = a2.get(field)
        if v1 is not None and v2 is not None:
            delta = float(v2) - float(v1)
            pct = (delta / float(v1) * 100) if float(v1) != 0 else 0
            diffs[field] = {
                "version_1": v1,
                "version_2": v2,
                "delta": round(delta, 4),
                "delta_pct": round(pct, 2),
                "changed": abs(delta) > 0.001,
            }

    # Compare features (V519 refactor: schema real engineering.detected_features,
    # FK geometry_analysis_id, feature_type derivado de validated/predicted)
    f1 = db.execute_query(
        "SELECT COALESCE(validated_feature_type, predicted_feature_type) AS feature_type, "
        "surface_type, diameter_mm, depth_mm, radius_mm "
        "FROM engineering.detected_features "
        "WHERE geometry_analysis_id = ? AND is_active = 1 "
        "ORDER BY COALESCE(validated_feature_type, predicted_feature_type), diameter_mm", [id1]
    ) or []
    f2 = db.execute_query(
        "SELECT COALESCE(validated_feature_type, predicted_feature_type) AS feature_type, "
        "surface_type, diameter_mm, depth_mm, radius_mm "
        "FROM engineering.detected_features "
        "WHERE geometry_analysis_id = ? AND is_active = 1 "
        "ORDER BY COALESCE(validated_feature_type, predicted_feature_type), diameter_mm", [id2]
    ) or []

    # Feature count by type
    @catch_api_errors
    def feature_summary(features):
        summary = {}
        for f in features:
            ft = f.get("feature_type", "unknown")
            summary[ft] = summary.get(ft, 0) + 1
        return summary

    fs1 = feature_summary(f1)
    fs2 = feature_summary(f2)
    all_types = set(list(fs1.keys()) + list(fs2.keys()))
    feature_diffs = {}
    for ft in all_types:
        c1 = fs1.get(ft, 0)
        c2 = fs2.get(ft, 0)
        feature_diffs[ft] = {
            "version_1": c1,
            "version_2": c2,
            "delta": c2 - c1,
            "changed": c1 != c2,
        }

    # Determine if same die
    same_die = a1.get("die_id") == a2.get("die_id") and a1.get("die_id") is not None
    changes_detected = any(d.get("changed") for d in diffs.values()) or any(d.get("changed") for d in feature_diffs.values())

    return {
        "analysis_1": {"id": id1, "file_name": a1.get("source_file_name"), "created_at": str(a1.get("created_at", ""))},
        "analysis_2": {"id": id2, "file_name": a2.get("source_file_name"), "created_at": str(a2.get("created_at", ""))},
        "same_die": same_die,
        "die_id": a1.get("die_id") if same_die else None,
        "dimension_diffs": diffs,
        "feature_diffs": feature_diffs,
        "changes_detected": changes_detected,
        "total_changed_dimensions": sum(1 for d in diffs.values() if d.get("changed")),
        "total_changed_features": sum(1 for d in feature_diffs.values() if d.get("changed")),
    }


@router.get("/die/{die_id}/versions")
@catch_api_errors
async def list_die_analysis_versions(
    die_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista todas las versiones de analisis geometrico para un troquel.

    IMPROVEMENT 9: Permite ver el historial y seleccionar dos para comparar.
    """
    rows = db.execute_query(
        "SELECT id, source_file_name, source_file_hash, analysis_status, "
        "bbox_length_mm, bbox_width_mm, bbox_height_mm, "
        "total_volume_mm3, num_solids, num_faces, "
        "created_at "
        "FROM engineering.geometry_analysis "
        "WHERE die_id = ? AND is_active = 1 "
        "ORDER BY created_at DESC",
        [die_id]
    )
    return {
        "die_id": die_id,
        "versions": rows or [],
        "count": len(rows or []),
        "can_compare": len(rows or []) >= 2,
    }
