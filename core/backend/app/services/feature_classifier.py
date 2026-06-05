"""
Feature Classifier — PaverBD (M-082)

Sistema de aprendizaje para clasificar features geometricos CAD.
Empieza con reglas basicas de expertos matriceros y mejora
conforme los matriceros validan/corrigen las predicciones.

Uso:
    from app.services.feature_classifier import feature_classifier
    feature_classifier.load_rules(db)
    features = feature_classifier.classify_features(raw_geometry)
"""

import json
import logging
import uuid
from datetime import datetime
from typing import Any, Dict, List, Optional, Tuple

logger = logging.getLogger(__name__)


# Feature types recognized by the system (must match CHECK constraint)
FEATURE_TYPES = [
    'agujero_pasador', 'agujero_tornillo', 'agujero_expulsor', 'agujero_guia_banda',
    'agujero_refrigeracion', 'agujero_sensor', 'agujero_generico',
    'alojamiento_muelle', 'alojamiento_nitro', 'alojamiento_casquillo',
    'corte_exterior', 'corte_interior', 'corte_notch',
    'doblado', 'embuticion', 'acunado', 'estampado_relieve',
    'superficie_pisador', 'superficie_guia_banda', 'superficie_apoyo',
    'radio_entrada', 'radio_matriz', 'chaflan',
    'ranura_t', 'ranura_guia', 'canal_refrigeracion',
    'rosca', 'avellanado', 'centrado',
    'otro',
]

# Human-readable labels for display
FEATURE_LABELS: Dict[str, str] = {
    'agujero_pasador': 'Agujero pasador guia',
    'agujero_tornillo': 'Agujero tornillo',
    'agujero_expulsor': 'Agujero expulsor',
    'agujero_guia_banda': 'Agujero guia de banda',
    'agujero_refrigeracion': 'Agujero refrigeracion',
    'agujero_sensor': 'Agujero sensor',
    'agujero_generico': 'Agujero generico',
    'alojamiento_muelle': 'Alojamiento muelle',
    'alojamiento_nitro': 'Alojamiento nitrogeno',
    'alojamiento_casquillo': 'Alojamiento casquillo',
    'corte_exterior': 'Corte exterior',
    'corte_interior': 'Corte interior',
    'corte_notch': 'Corte notch',
    'doblado': 'Doblado',
    'embuticion': 'Embuticion',
    'acunado': 'Acunado',
    'estampado_relieve': 'Estampado en relieve',
    'superficie_pisador': 'Superficie pisador',
    'superficie_guia_banda': 'Superficie guia banda',
    'superficie_apoyo': 'Superficie apoyo',
    'radio_entrada': 'Radio de entrada',
    'radio_matriz': 'Radio de matriz',
    'chaflan': 'Chaflan',
    'ranura_t': 'Ranura T',
    'ranura_guia': 'Ranura guia',
    'canal_refrigeracion': 'Canal refrigeracion',
    'rosca': 'Rosca',
    'avellanado': 'Avellanado',
    'centrado': 'Centrado',
    'otro': 'Otro',
}


class FeatureClassifier:
    """Classifies CAD geometry features using expert-defined rules.

    Rules are loaded from engineering.feature_rules and matched against
    raw geometry data extracted by OCC/cadquery. The system improves
    over time as die-makers validate or correct predictions.
    """

    def __init__(self):
        self.rules: List[Dict[str, Any]] = []

    def load_rules(self, database) -> int:
        """Load active rules sorted by priority (lower = higher priority).

        Returns:
            Number of rules loaded.
        """
        rows = database.execute_query(
            """SELECT id, rule_name, feature_type, surface_type,
                      min_diameter_mm, max_diameter_mm,
                      min_depth_mm, max_depth_mm,
                      is_through,
                      min_radius_mm, max_radius_mm,
                      position_zone, orientation,
                      confidence_threshold, priority,
                      times_matched, times_confirmed, times_rejected,
                      accuracy_pct
               FROM engineering.feature_rules
               WHERE is_active = 1
               ORDER BY priority ASC"""
        )
        self.rules = rows or []
        logger.info("FeatureClassifier: %d reglas cargadas", len(self.rules))
        return len(self.rules)

    def classify_features(self, geometry_data: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Classify features from raw OCC geometry data.

        Takes the holes_json and features from geometry_analysis and returns
        a list of classified features with confidence scores.

        Args:
            geometry_data: Dict with keys like 'holes_json', 'features_json',
                          'bbox_length_mm', 'bbox_width_mm', 'bbox_height_mm', etc.

        Returns:
            List of dicts, each representing a detected feature with prediction.
        """
        features: List[Dict[str, Any]] = []
        idx = 0

        # Parse holes from OCC cylinder detection
        holes_raw = geometry_data.get("holes_json")
        if holes_raw:
            try:
                holes = json.loads(holes_raw) if isinstance(holes_raw, str) else holes_raw
            except (json.JSONDecodeError, TypeError):
                holes = []

            for hole in holes:
                idx += 1
                feature = self._hole_to_feature(hole, idx, geometry_data)
                pred_type, confidence, rule_id = self.match_rule(feature)
                feature["predicted_feature_type"] = pred_type
                feature["predicted_confidence"] = confidence
                feature["matched_rule_id"] = rule_id
                features.append(feature)

        # Parse additional features_json if present
        features_raw = geometry_data.get("features_json")
        if features_raw:
            try:
                extra = json.loads(features_raw) if isinstance(features_raw, str) else features_raw
            except (json.JSONDecodeError, TypeError):
                extra = []

            for feat in extra:
                idx += 1
                feature = self._generic_to_feature(feat, idx)
                pred_type, confidence, rule_id = self.match_rule(feature)
                feature["predicted_feature_type"] = pred_type
                feature["predicted_confidence"] = confidence
                feature["matched_rule_id"] = rule_id
                features.append(feature)

        logger.info("FeatureClassifier: %d features clasificados", len(features))
        return features

    def _hole_to_feature(
        self, hole: Dict[str, Any], idx: int, geometry_data: Dict[str, Any]
    ) -> Dict[str, Any]:
        """Convert an OCC hole dict to a feature dict."""
        pos = hole.get("position", {})
        diameter = hole.get("diameter_mm", 0)

        # Infer orientation from axis or position
        axis = hole.get("axis", {})
        orientation = self._infer_orientation(axis)

        # Infer position zone from coordinates relative to bounding box
        bbox_l = geometry_data.get("bbox_length_mm", 0) or 0
        bbox_w = geometry_data.get("bbox_width_mm", 0) or 0
        position_zone = self._infer_position_zone(pos, bbox_l, bbox_w)

        return {
            "feature_index": idx,
            "surface_type": hole.get("type", "cylindrical"),
            "diameter_mm": diameter,
            "depth_mm": hole.get("depth_mm"),
            "radius_mm": round(diameter / 2.0, 3) if diameter else None,
            "length_mm": hole.get("length_mm"),
            "width_mm": None,
            "angle_deg": None,
            "area_mm2": None,
            "position_x": pos.get("x"),
            "position_y": pos.get("y"),
            "position_z": pos.get("z"),
            "axis_x": axis.get("x"),
            "axis_y": axis.get("y"),
            "axis_z": axis.get("z"),
            "is_through": hole.get("is_through"),
            "_orientation": orientation,
            "_position_zone": position_zone,
        }

    def _generic_to_feature(self, feat: Dict[str, Any], idx: int) -> Dict[str, Any]:
        """Convert a generic feature dict to normalized form."""
        return {
            "feature_index": idx,
            "surface_type": feat.get("surface_type", "planar"),
            "diameter_mm": feat.get("diameter_mm"),
            "depth_mm": feat.get("depth_mm"),
            "radius_mm": feat.get("radius_mm"),
            "length_mm": feat.get("length_mm"),
            "width_mm": feat.get("width_mm"),
            "angle_deg": feat.get("angle_deg"),
            "area_mm2": feat.get("area_mm2"),
            "position_x": feat.get("position_x"),
            "position_y": feat.get("position_y"),
            "position_z": feat.get("position_z"),
            "axis_x": feat.get("axis_x"),
            "axis_y": feat.get("axis_y"),
            "axis_z": feat.get("axis_z"),
            "is_through": feat.get("is_through"),
            "_orientation": feat.get("orientation"),
            "_position_zone": feat.get("position_zone"),
        }

    def _infer_orientation(self, axis: Dict[str, Any]) -> Optional[str]:
        """Infer orientation from axis direction vector."""
        if not axis:
            return None
        ax = abs(axis.get("x", 0))
        ay = abs(axis.get("y", 0))
        az = abs(axis.get("z", 0))
        if az > 0.8:
            return "vertical"
        if ax > 0.8 or ay > 0.8:
            return "horizontal"
        return "angular"

    def _infer_position_zone(
        self, pos: Dict[str, Any], bbox_l: float, bbox_w: float
    ) -> Optional[str]:
        """Infer position zone from coordinates relative to bounding box."""
        if not pos or not bbox_l or not bbox_w:
            return None
        px = abs(pos.get("x", 0))
        py = abs(pos.get("y", 0))

        half_l = bbox_l / 2.0
        half_w = bbox_w / 2.0

        # If near edges, classify as periferia
        if half_l > 0 and half_w > 0:
            rel_x = px / half_l if half_l > 0 else 0
            rel_y = py / half_w if half_w > 0 else 0
            if rel_x > 0.8 or rel_y > 0.8:
                return "periferia"
            if rel_x < 0.3 and rel_y < 0.3:
                return "centro"
        return None

    def match_rule(self, feature: Dict[str, Any]) -> Tuple[Optional[str], Optional[float], Optional[str]]:
        """Match a single feature against all rules.

        Returns:
            Tuple of (feature_type, confidence, rule_id).
            If no rule matches, returns ('agujero_generico', 0.30, None) for
            cylindrical features, or ('otro', 0.20, None) for others.
        """
        best_type: Optional[str] = None
        best_confidence: float = 0.0
        best_rule_id: Optional[str] = None

        for rule in self.rules:
            score = self._score_rule(rule, feature)
            if score is not None and score > best_confidence:
                best_confidence = score
                best_type = rule["feature_type"]
                best_rule_id = str(rule["id"])

        # Fallback if no rule matched
        if best_type is None:
            surface = feature.get("surface_type", "")
            if surface == "cylindrical":
                return ("agujero_generico", 0.30, None)
            return ("otro", 0.20, None)

        # Apply accuracy bonus: rules with high historical accuracy get a boost
        accuracy = 0
        for rule in self.rules:
            if str(rule["id"]) == best_rule_id:
                accuracy = float(rule.get("accuracy_pct", 0) or 0)
                break
        if accuracy > 90 and best_confidence < 0.95:
            best_confidence = min(best_confidence + 0.05, 0.99)

        return (best_type, round(best_confidence, 2), best_rule_id)

    def _score_rule(self, rule: Dict[str, Any], feature: Dict[str, Any]) -> Optional[float]:
        """Score how well a feature matches a rule. Returns None if mismatch."""
        score = float(rule.get("confidence_threshold", 0.70))
        conditions_checked = 0
        conditions_matched = 0

        # Surface type
        if rule.get("surface_type"):
            conditions_checked += 1
            if feature.get("surface_type") == rule["surface_type"]:
                conditions_matched += 1
            else:
                return None  # Hard mismatch

        # Diameter range
        if rule.get("min_diameter_mm") is not None or rule.get("max_diameter_mm") is not None:
            conditions_checked += 1
            diameter = feature.get("diameter_mm")
            if diameter is not None:
                min_d = float(rule["min_diameter_mm"]) if rule.get("min_diameter_mm") is not None else 0
                max_d = float(rule["max_diameter_mm"]) if rule.get("max_diameter_mm") is not None else 99999
                if min_d <= diameter <= max_d:
                    conditions_matched += 1
                    # Bonus for being in the middle of the range
                    range_size = max_d - min_d
                    if range_size > 0:
                        center = (min_d + max_d) / 2.0
                        distance = abs(diameter - center) / (range_size / 2.0)
                        score += (1.0 - distance) * 0.05
                else:
                    return None  # Hard mismatch

        # Depth range
        if rule.get("min_depth_mm") is not None or rule.get("max_depth_mm") is not None:
            depth = feature.get("depth_mm")
            if depth is not None:
                conditions_checked += 1
                min_dep = float(rule["min_depth_mm"]) if rule.get("min_depth_mm") is not None else 0
                max_dep = float(rule["max_depth_mm"]) if rule.get("max_depth_mm") is not None else 99999
                if min_dep <= depth <= max_dep:
                    conditions_matched += 1
                else:
                    return None

        # Radius range
        if rule.get("min_radius_mm") is not None or rule.get("max_radius_mm") is not None:
            radius = feature.get("radius_mm")
            if radius is not None:
                conditions_checked += 1
                min_r = float(rule["min_radius_mm"]) if rule.get("min_radius_mm") is not None else 0
                max_r = float(rule["max_radius_mm"]) if rule.get("max_radius_mm") is not None else 99999
                if min_r <= radius <= max_r:
                    conditions_matched += 1
                else:
                    return None

        # Is through
        if rule.get("is_through") is not None:
            conditions_checked += 1
            feat_through = feature.get("is_through")
            if feat_through is not None:
                if bool(rule["is_through"]) == bool(feat_through):
                    conditions_matched += 1
                else:
                    return None  # Hard mismatch on through/blind

        # Orientation
        if rule.get("orientation"):
            conditions_checked += 1
            feat_orient = feature.get("_orientation")
            if feat_orient and feat_orient == rule["orientation"]:
                conditions_matched += 1
            elif feat_orient and feat_orient != rule["orientation"]:
                return None

        # Position zone
        if rule.get("position_zone"):
            feat_zone = feature.get("_position_zone")
            if feat_zone:
                conditions_checked += 1
                if feat_zone == rule["position_zone"]:
                    conditions_matched += 1
                    score += 0.05  # Bonus for zone match

        # Calculate final score based on how many conditions matched
        if conditions_checked == 0:
            return None  # Rule has no conditions, skip

        match_ratio = conditions_matched / conditions_checked
        if match_ratio < 0.5:
            return None

        final_score = score * match_ratio
        return min(round(final_score, 2), 0.99)

    def save_detected_features(
        self, features: List[Dict[str, Any]], analysis_id: str, database
    ) -> int:
        """Save classified features to engineering.detected_features.

        Returns:
            Number of features saved.
        """
        saved = 0
        for f in features:
            try:
                database.execute_query(
                    """INSERT INTO engineering.detected_features
                       (id, geometry_analysis_id, feature_index, surface_type,
                        diameter_mm, depth_mm, radius_mm, length_mm, width_mm,
                        angle_deg, area_mm2,
                        position_x, position_y, position_z,
                        axis_x, axis_y, axis_z,
                        is_through,
                        predicted_feature_type, predicted_confidence, matched_rule_id)
                    VALUES
                       (NEWID(), ?, ?, ?,
                        ?, ?, ?, ?, ?,
                        ?, ?,
                        ?, ?, ?,
                        ?, ?, ?,
                        ?,
                        ?, ?, ?)""",
                    (
                        analysis_id,
                        f.get("feature_index"),
                        f.get("surface_type", "cylindrical"),
                        f.get("diameter_mm"),
                        f.get("depth_mm"),
                        f.get("radius_mm"),
                        f.get("length_mm"),
                        f.get("width_mm"),
                        f.get("angle_deg"),
                        f.get("area_mm2"),
                        f.get("position_x"),
                        f.get("position_y"),
                        f.get("position_z"),
                        f.get("axis_x"),
                        f.get("axis_y"),
                        f.get("axis_z"),
                        f.get("is_through"),
                        f.get("predicted_feature_type"),
                        f.get("predicted_confidence"),
                        f.get("matched_rule_id"),
                    ),
                )
                saved += 1
            except Exception as e:
                logger.error("Error guardando feature #%d: %s", f.get("feature_index", 0), e)

        # Update match counts on rules
        rule_hits: Dict[str, int] = {}
        for f in features:
            rid = f.get("matched_rule_id")
            if rid:
                rule_hits[rid] = rule_hits.get(rid, 0) + 1

        for rid, count in rule_hits.items():
            try:
                database.execute_query(
                    """UPDATE engineering.feature_rules
                       SET times_matched = times_matched + ?,
                           modified_at = SYSDATETIME()
                       WHERE id = ?""",
                    (count, rid),
                )
            except Exception as e:
                logger.error("Error actualizando rule %s: %s", rid[:8], e)

        logger.info("FeatureClassifier: %d/%d features guardados (analysis %s)",
                     saved, len(features), analysis_id[:8] if analysis_id else "?")
        return saved

    def learn_from_validation(
        self,
        feature_id: str,
        validated_type: str,
        was_correct: bool,
        expert_notes: Optional[str],
        staff_id: Optional[str],
        database,
    ) -> Dict[str, Any]:
        """Process an expert's validation of a detected feature.

        When the expert confirms or corrects a feature:
        - Updates rule stats (times_confirmed / times_rejected)
        - If corrected and no existing rule covers the pattern, suggests a new rule
        - Logs the learning event

        Returns:
            Dict with learning outcome details.
        """
        result: Dict[str, Any] = {"feature_id": feature_id, "action": "unknown"}

        # Get the feature details
        rows = database.execute_query(
            """SELECT df.*, fr.rule_name, fr.feature_type AS rule_feature_type
               FROM engineering.detected_features df
               LEFT JOIN engineering.feature_rules fr ON fr.id = df.matched_rule_id
               WHERE df.id = ?""",
            (feature_id,),
        )
        if not rows:
            return {"error": "Feature not found"}

        feature = rows[0]
        rule_id = feature.get("matched_rule_id")

        if was_correct:
            # Expert confirmed the prediction
            validation_status = "confirmed"
            result["action"] = "confirmed"

            if rule_id:
                database.execute_query(
                    """UPDATE engineering.feature_rules
                       SET times_confirmed = times_confirmed + 1,
                           modified_at = SYSDATETIME()
                       WHERE id = ?""",
                    (rule_id,),
                )
                result["rule_updated"] = str(rule_id)
        else:
            # Expert corrected the prediction
            validation_status = "corrected"
            result["action"] = "corrected"
            result["original_prediction"] = feature.get("predicted_feature_type")
            result["corrected_to"] = validated_type

            if rule_id:
                database.execute_query(
                    """UPDATE engineering.feature_rules
                       SET times_rejected = times_rejected + 1,
                           modified_at = SYSDATETIME()
                       WHERE id = ?""",
                    (rule_id,),
                )

            # Check if there is an existing rule that would match the corrected type
            new_rule_needed = self._check_if_new_rule_needed(feature, validated_type)
            if new_rule_needed:
                result["new_rule_suggested"] = True
                result["suggested_rule"] = new_rule_needed

        # Update the feature record
        database.execute_query(
            """UPDATE engineering.detected_features
               SET validated_feature_type = ?,
                   validated_by = ?,
                   validated_at = SYSDATETIME(),
                   validation_status = ?,
                   expert_notes = ?
               WHERE id = ?""",
            (validated_type, staff_id, validation_status, expert_notes, feature_id),
        )

        # Log learning event
        database.execute_query(
            """INSERT INTO engineering.feature_learning_log
               (id, event_type, rule_id, feature_id, details, staff_id)
               VALUES (NEWID(), 'validation', ?, ?, ?, ?)""",
            (
                rule_id,
                feature_id,
                json.dumps(result, default=str),
                staff_id,
            ),
        )

        return result

    def _check_if_new_rule_needed(
        self, feature: Dict[str, Any], correct_type: str
    ) -> Optional[Dict[str, Any]]:
        """Check if a new rule should be created for this correction.

        Returns a suggested rule dict if no existing rule covers this pattern,
        or None if an existing rule already handles it.
        """
        # Check existing rules for the correct type
        for rule in self.rules:
            if rule["feature_type"] != correct_type:
                continue
            # Check if existing rule would match this feature
            score = self._score_rule(rule, {
                "surface_type": feature.get("surface_type"),
                "diameter_mm": feature.get("diameter_mm"),
                "depth_mm": feature.get("depth_mm"),
                "radius_mm": feature.get("radius_mm"),
                "is_through": feature.get("is_through"),
                "_orientation": None,
                "_position_zone": None,
            })
            if score is not None:
                return None  # Existing rule covers it

        # No existing rule covers this pattern — suggest new rule
        return {
            "feature_type": correct_type,
            "surface_type": feature.get("surface_type"),
            "diameter_mm": feature.get("diameter_mm"),
            "depth_mm": feature.get("depth_mm"),
            "is_through": feature.get("is_through"),
        }

    def create_rule_from_suggestion(
        self, suggestion: Dict[str, Any], staff_id: Optional[str], database
    ) -> Optional[str]:
        """Create a new rule from a learning suggestion.

        Returns the new rule ID if created, None on error.
        """
        feature_type = suggestion.get("feature_type", "otro")
        diameter = suggestion.get("diameter_mm")
        label = FEATURE_LABELS.get(feature_type, feature_type)

        rule_name = f"Auto-learned: {label}"
        if diameter:
            rule_name += f" O{diameter}mm"

        # Set range around the observed value (+-15%)
        min_d = round(diameter * 0.85, 3) if diameter else None
        max_d = round(diameter * 1.15, 3) if diameter else None

        try:
            rows = database.execute_query(
                """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                   INSERT INTO engineering.feature_rules
                   (id, rule_name, feature_type, surface_type,
                    min_diameter_mm, max_diameter_mm,
                    min_depth_mm, max_depth_mm,
                    is_through, confidence_threshold, priority, created_by)
                   OUTPUT INSERTED.id INTO @tmp
                   VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, 0.65, 80, ?);
                   SELECT id FROM @tmp;""",
                (
                    rule_name,
                    feature_type,
                    suggestion.get("surface_type"),
                    min_d, max_d,
                    round(suggestion["depth_mm"] * 0.8, 3) if suggestion.get("depth_mm") else None,
                    round(suggestion["depth_mm"] * 1.2, 3) if suggestion.get("depth_mm") else None,
                    suggestion.get("is_through"),
                    staff_id,
                ),
            )

            if rows:
                new_id = str(rows[0].get("id", ""))
                # Log the creation
                database.execute_query(
                    """INSERT INTO engineering.feature_learning_log
                       (id, event_type, rule_id, details, staff_id)
                       VALUES (NEWID(), 'rule_created', ?, ?, ?)""",
                    (new_id, json.dumps(suggestion, default=str), staff_id),
                )
                # Reload rules
                self.load_rules(database)
                logger.info("Nueva regla auto-creada: %s (%s)", rule_name, new_id[:8])
                return new_id
        except Exception as e:
            logger.error("Error creando regla auto-learned: %s", e)
        return None


# Singleton instance
feature_classifier = FeatureClassifier()
