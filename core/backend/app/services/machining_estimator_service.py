"""Machining Estimator Service - PaverBD
Estima tiempos de mecanizado por fase usando:
- Geometría del componente (part_analysis o bounding box)
- Rate factors configurables (costing.machining_rate_factors)
- Plantillas de mecanizado (engineering.machining_templates, Mig 097)

Migración 098: Estimación tiempos por fase.
"""
import logging
from typing import Optional, Dict, Any, List
from uuid import UUID
from app.database import Database

logger = logging.getLogger(__name__)


def estimate_phases_for_component(
    db: Database,
    die_id: str,
    component_def_id: Optional[str] = None,
    component_category: Optional[str] = None,
    material_group: str = "acero_herramienta",
    template_type: str = "fabricacion",
) -> Dict[str, Any]:
    """Estima tiempos de mecanizado para un componente.

    Flujo:
    1. Obtener plantilla de fases (machining_templates por category)
    2. Obtener geometría del componente (part_analysis)
    3. Para cada fase, calcular tiempo usando rate_factors + geometría
    4. Devolver estimación por fase con confianza

    Returns dict con phases[], total_min, total_cost_eur, confidence
    """

    # 1. Resolver component_category si solo tenemos component_def_id
    if component_def_id and not component_category:
        row = db.execute_query(
            "SELECT component_category FROM engineering.die_components WHERE id = ?",
            [component_def_id],
        )
        if row:
            component_category = row[0]["component_category"]

    if not component_category:
        return {"phases": [], "error": "No se pudo determinar la categoría del componente"}

    # 2. Obtener plantilla de fases
    template_phases = db.execute_query("""
        SELECT mt.id AS template_id, mt.phase_type_id, mt.sequence_order,
               mt.estimated_minutes AS template_minutes,
               mt.default_machine_category, mt.is_mandatory, mt.notes,
               pt.code AS phase_code, pt.name AS phase_name,
               pt.machine_rate_eur_hour
        FROM engineering.machining_templates mt
        JOIN master.manufacturing_phase_types pt ON pt.id = mt.phase_type_id
        WHERE mt.component_category = ? AND mt.template_type = ? AND mt.is_active = 1
        ORDER BY mt.sequence_order
    """, [component_category, template_type])

    if not template_phases:
        return {"phases": [], "error": f"No hay plantilla para {component_category}/{template_type}"}

    # 3. Obtener geometría si existe
    geometry = None
    confidence = "medium"  # default: usamos tiempos de plantilla
    if component_def_id:
        geo_rows = db.execute_query("""
            SELECT TOP 1 bbox_x_mm, bbox_y_mm, bbox_z_mm,
                   raw_volume_cm3, finished_volume_cm3, material_to_remove_cm3,
                   total_surface_area_cm2, grinding_area_cm2,
                   wire_cut_perimeter_mm, wire_cut_thickness_mm,
                   num_holes, num_pockets, num_complex_features,
                   source_type
            FROM engineering.part_analysis
            WHERE component_def_id = ? AND is_active = 1
            ORDER BY analyzed_at DESC
        """, [component_def_id])
        if geo_rows:
            geometry = geo_rows[0]
            confidence = "high" if geometry.get("source_type") == "visi" else "medium"

    # 4. Obtener rate factors
    rate_factors = {}
    rf_rows = db.execute_query("""
        SELECT id, operation_type, material_group, machine_type,
               rate_per_unit, rate_unit, setup_time_minutes
        FROM costing.machining_rate_factors
        WHERE material_group = ? AND is_active = 1
    """, [material_group])
    for rf in rf_rows:
        key = rf["operation_type"]
        rate_factors[key] = rf

    # 5. Estimar cada fase
    phases = []
    for tp in template_phases:
        phase_code = tp["phase_code"]
        est = _estimate_phase_time(
            phase_code=phase_code,
            template_minutes=tp["template_minutes"] or 0,
            geometry=geometry,
            rate_factor=rate_factors.get(phase_code),
            machine_category=tp["default_machine_category"],
        )

        machine_rate = tp.get("machine_rate_eur_hour") or 0
        # Override with machine_category specific rate if available
        if tp["default_machine_category"]:
            cat_rate = db.execute_query("""
                SELECT TOP 1 machine_rate_eur_hour
                FROM master.machines
                WHERE machine_category = ? AND is_active = 1 AND machine_rate_eur_hour > 0
                ORDER BY machine_rate_eur_hour
            """, [tp["default_machine_category"]])
            if cat_rate and cat_rate[0].get("machine_rate_eur_hour"):
                machine_rate = float(cat_rate[0]["machine_rate_eur_hour"])

        total_min = est["setup_min"] + est["machining_min"]
        cost_eur = round(total_min / 60.0 * machine_rate, 2) if machine_rate else 0

        phases.append({
            "template_id": str(tp["template_id"]),
            "phase_type_code": phase_code,
            "phase_name": tp["phase_name"],
            "phase_sequence": tp["sequence_order"],
            "machine_category": tp["default_machine_category"],
            "is_mandatory": tp["is_mandatory"],
            "est_setup_min": est["setup_min"],
            "est_machining_min": est["machining_min"],
            "est_total_min": total_min,
            "machine_rate_eur_hr": machine_rate,
            "est_cost_eur": cost_eur,
            "confidence_level": est["confidence"],
            "estimation_method": est["method"],
            "volume_input_cm3": est.get("volume_cm3"),
            "area_input_cm2": est.get("area_cm2"),
            "perimeter_input_mm": est.get("perimeter_mm"),
            "rate_factor_id": est.get("rate_factor_id"),
            "rate_value": est.get("rate_value"),
            "rate_unit": est.get("rate_unit"),
            "notes": tp["notes"],
        })

    total_min = sum(p["est_total_min"] for p in phases)
    total_cost = sum(p["est_cost_eur"] for p in phases)

    return {
        "component_category": component_category,
        "template_type": template_type,
        "material_group": material_group,
        "phases": phases,
        "total_phases": len(phases),
        "total_min": round(total_min, 1),
        "total_cost_eur": round(total_cost, 2),
        "confidence": confidence,
        "has_geometry": geometry is not None,
    }


def _estimate_phase_time(
    phase_code: str,
    template_minutes: int,
    geometry: Optional[Dict],
    rate_factor: Optional[Dict],
    machine_category: Optional[str],
) -> Dict[str, Any]:
    """Estima tiempo de una fase individual.

    Prioridad:
    1. Si hay geometría + rate_factor → cálculo por fórmula (high confidence)
    2. Si solo template_minutes → usar tiempo de plantilla (medium confidence)
    3. Si nada → 0 (low confidence)
    """

    result = {
        "setup_min": 0,
        "machining_min": 0,
        "confidence": "low",
        "method": "template",
    }

    # Setup time del rate factor o default
    if rate_factor:
        result["setup_min"] = rate_factor.get("setup_time_minutes") or 0
        result["rate_factor_id"] = str(rate_factor["id"])
        result["rate_value"] = float(rate_factor.get("rate_per_unit") or 0)
        result["rate_unit"] = rate_factor.get("rate_unit")

    # Si hay geometría y rate factor, calcular por fórmula
    if geometry and rate_factor and rate_factor.get("rate_per_unit"):
        rate = float(rate_factor["rate_per_unit"])
        unit = rate_factor.get("rate_unit", "cm3")

        calculated = False

        if phase_code in ("rough", "roughing") and geometry.get("material_to_remove_cm3"):
            vol = float(geometry["material_to_remove_cm3"])
            result["machining_min"] = round(vol * rate, 1)
            result["volume_cm3"] = vol
            calculated = True

        elif phase_code == "finish_mill" and geometry.get("total_surface_area_cm2"):
            area = float(geometry["total_surface_area_cm2"])
            result["machining_min"] = round(area * rate, 1)
            result["area_cm2"] = area
            calculated = True

        elif phase_code in ("edm_wire", "edm") and geometry.get("wire_cut_perimeter_mm"):
            perim = float(geometry["wire_cut_perimeter_mm"])
            thick = float(geometry.get("wire_cut_thickness_mm") or geometry.get("bbox_z_mm") or 20)
            # EDM: perimeter × thickness / 100 × rate
            input_val = perim * thick / 100.0
            result["machining_min"] = round(input_val * rate, 1)
            result["perimeter_mm"] = perim
            calculated = True

        elif phase_code == "grind" and geometry.get("grinding_area_cm2"):
            area = float(geometry["grinding_area_cm2"])
            result["machining_min"] = round(area * rate, 1)
            result["area_cm2"] = area
            calculated = True

        elif phase_code == "prep_raw" and geometry.get("raw_volume_cm3"):
            vol = float(geometry["raw_volume_cm3"])
            result["machining_min"] = round(vol * rate, 1)
            result["volume_cm3"] = vol
            calculated = True

        if calculated:
            result["confidence"] = "high"
            result["method"] = "formula"
            return result

    # Fallback: usar tiempo de plantilla
    if template_minutes > 0:
        result["machining_min"] = template_minutes
        # Si no hay setup del rate factor, estimar
        if result["setup_min"] == 0:
            result["setup_min"] = _default_setup(phase_code)
        result["confidence"] = "medium"
        result["method"] = "template"
    else:
        # Fases sin tiempo (heat, coat = subcontratadas)
        result["confidence"] = "low"
        result["method"] = "template"

    return result


def _default_setup(phase_code: str) -> int:
    """Setup time por defecto según fase (minutos)."""
    defaults = {
        "prep_raw": 5, "prog_cnc": 0, "rough": 20, "finish_mill": 15,
        "turn": 15, "drill": 10, "heat": 0, "coat": 0,
        "grind": 15, "edm": 20, "edm_wire": 15, "prog_edm": 0,
        "metro": 5, "fitting": 5, "tryout": 10,
    }
    return defaults.get(phase_code, 10)


def save_estimates_to_db(
    db: Database,
    die_id: str,
    component_def_id: Optional[str],
    estimates: Dict[str, Any],
) -> int:
    """Guarda las estimaciones en engineering.machining_phase_estimates.
    Devuelve el número de filas insertadas."""

    # Desactivar estimaciones anteriores
    db.execute_non_query("""
        UPDATE engineering.machining_phase_estimates
        SET is_active = 0, modified_at = SYSDATETIME()
        WHERE die_id = ? AND (component_def_id = ? OR (? IS NULL AND component_def_id IS NULL))
          AND is_active = 1
    """, [die_id, component_def_id, component_def_id])

    count = 0
    for phase in estimates.get("phases", []):
        db.execute_non_query("""
            INSERT INTO engineering.machining_phase_estimates
                (die_id, component_def_id, phase_template_id,
                 phase_type_code, phase_name, phase_sequence, machine_category,
                 est_setup_min, est_machining_min, machine_rate_eur_hr,
                 volume_input_cm3, area_input_cm2, perimeter_input_mm,
                 rate_factor_id, rate_value, rate_unit,
                 confidence_level, estimation_method)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, [
            die_id, component_def_id, phase.get("template_id"),
            phase["phase_type_code"], phase["phase_name"],
            phase["phase_sequence"], phase.get("machine_category"),
            phase["est_setup_min"], phase["est_machining_min"],
            phase.get("machine_rate_eur_hr"),
            phase.get("volume_input_cm3"), phase.get("area_input_cm2"),
            phase.get("perimeter_input_mm"),
            phase.get("rate_factor_id"), phase.get("rate_value"),
            phase.get("rate_unit"),
            phase["confidence_level"], phase["estimation_method"],
        ])
        count += 1

    return count
