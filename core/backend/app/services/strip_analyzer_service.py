"""
Strip Design Analyzer for Stamping Dies — PaverBD (M-084)

Extracts stamping parameters from STEP files of strip layouts (esquemas de banda):
  - Strip width and progression (pitch)
  - Number of stations (estimated from pilot hole spacing)
  - Holes: pilots, piercing, mounting — classified by diameter & position
  - Cutting perimeters
  - Drawing/embossing features
  - Material properties (from stamping_material_library)
  - Force calculations: cutting, drawing, stripper, total → press tonnage
  - Material utilization %
  - Weight per piece

Usage:
    from app.services.strip_analyzer_service import strip_analyzer
    result = strip_analyzer.analyze_step("path/to/strip.step", "DC04", 1.5)
"""

import math
import logging
from datetime import datetime
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)

# ── Engine detection ──────────────────────────────────────────────────────────

_HAS_CADQUERY = None


def _check_cadquery() -> bool:
    global _HAS_CADQUERY
    if _HAS_CADQUERY is not None:
        return _HAS_CADQUERY
    try:
        import cadquery as cq  # noqa: F401
        from OCP.GProp import GProp_GProps  # noqa: F401
        _HAS_CADQUERY = True
    except ImportError:
        _HAS_CADQUERY = False
    return _HAS_CADQUERY


# ── Hole classification ──────────────────────────────────────────────────────

def _classify_hole(diameter: float, center_x: float, center_y: float, center_z: float,
                   bbox_ymin: float, bbox_ymax: float, bbox_ylen: float) -> str:
    """Classify hole type based on diameter and Y-position relative to strip edges.

    Convention for strip layout STEP files:
      - X axis = feed direction (progression)
      - Y axis = strip width
      - Pilot holes: 8-14mm dia, near top/bottom edges of strip
      - Mounting holes: > 15mm diameter
      - Everything else: piercing
    """
    edge_band = bbox_ylen * 0.15
    near_edge = (center_y < bbox_ymin + edge_band) or (center_y > bbox_ymax - edge_band)

    if 7.0 <= diameter <= 14.0 and near_edge:
        return 'pilot'
    if diameter > 15.0:
        return 'mounting'
    return 'piercing'


# ── Main analyzer class ──────────────────────────────────────────────────────

class StripDesignAnalyzer:
    """Analyzes strip layout STEP files and computes all stamping parameters."""

    def analyze_step(self, step_path: str, material_code: str = None,
                     thickness_mm: float = None,
                     material_props: Dict = None) -> Dict[str, Any]:
        """
        Full strip design analysis from STEP file.

        Args:
            step_path: Absolute path to the STEP file
            material_code: Material grade code (e.g. 'DC04', 'DP600')
            thickness_mm: Sheet thickness in mm
            material_props: Optional dict with keys: tensile_rm_mpa, yield_re_mpa,
                           shear_tau_mpa, elongation_pct, density_kg_m3.
                           If None, will try to look up from code in built-in library.

        Returns:
            Dict with all analysis results + 'analysis_status' ('completed'|'failed')
        """
        result: Dict[str, Any] = {
            'file_path': step_path,
            'analysis_status': 'pending',
            'analysis_timestamp': datetime.utcnow().isoformat(),
            'engine': 'none',
        }

        if not _check_cadquery():
            result['analysis_status'] = 'failed'
            result['error'] = ('cadquery/OCP not installed. '
                               'Install with: conda install -c cadquery cadquery')
            logger.warning("Strip analyzer: cadquery not available")
            return result

        try:
            result['engine'] = 'cadquery'
            self._analyze_geometry(step_path, result)
            self._compute_forces(result, material_code, thickness_mm, material_props)
            result['analysis_status'] = 'completed'
        except Exception as e:
            result['analysis_status'] = 'failed'
            result['error'] = str(e)[:500]
            logger.error(f"Strip analysis failed for {step_path}: {e}", exc_info=True)

        return result

    # ── Geometry extraction ───────────────────────────────────────────────────

    def _analyze_geometry(self, step_path: str, result: Dict[str, Any]) -> None:
        """Extract all geometric features from STEP file."""
        import cadquery as cq
        from OCP.GProp import GProp_GProps
        from OCP.BRepGProp import BRepGProp
        from OCP.TopExp import TopExp_Explorer
        from OCP.TopAbs import TopAbs_FACE, TopAbs_EDGE, TopAbs_SOLID
        from OCP.BRepAdaptor import BRepAdaptor_Surface, BRepAdaptor_Curve
        from OCP.GeomAbs import GeomAbs_Cylinder, GeomAbs_Plane
        from OCP.TopoDS import TopoDS

        shape = cq.importers.importStep(step_path)
        solid = shape.val()
        wrapped = solid.wrapped

        # ── 1. Bounding box → strip dimensions ──
        bb = solid.BoundingBox()
        result['strip_length_mm'] = round(bb.xlen, 2)
        result['strip_width_mm'] = round(bb.ylen, 2)
        result['strip_height_mm'] = round(bb.zlen, 2)
        result['bbox'] = {
            'xmin': round(bb.xmin, 2), 'xmax': round(bb.xmax, 2),
            'ymin': round(bb.ymin, 2), 'ymax': round(bb.ymax, 2),
            'zmin': round(bb.zmin, 2), 'zmax': round(bb.zmax, 2),
        }

        # ── 2. Topology counts ──
        from OCP.TopAbs import TopAbs_VERTEX
        result['num_solids'] = self._count_shapes(wrapped, TopAbs_SOLID)
        result['num_faces'] = self._count_shapes(wrapped, TopAbs_FACE)
        result['num_edges'] = self._count_shapes(wrapped, TopAbs_EDGE)
        result['num_vertices'] = self._count_shapes(wrapped, TopAbs_VERTEX)

        # ── 3. Detect holes (cylindrical faces) ──
        holes: List[Dict[str, Any]] = []
        face_count = 0
        planar_faces = 0
        cylindrical_faces = 0
        other_faces = 0

        explorer = TopExp_Explorer(wrapped, TopAbs_FACE)
        while explorer.More():
            face_count += 1
            try:
                face = TopoDS.Face_s(explorer.Current())
                adaptor = BRepAdaptor_Surface(face)

                if adaptor.GetType() == GeomAbs_Cylinder:
                    cylindrical_faces += 1
                    cyl = adaptor.Cylinder()
                    radius = cyl.Radius()
                    diameter = round(radius * 2, 3)
                    center = cyl.Location()

                    hole_type = _classify_hole(
                        diameter, center.X(), center.Y(), center.Z(),
                        bb.ymin, bb.ymax, bb.ylen
                    )
                    holes.append({
                        'diameter_mm': diameter,
                        'position': {
                            'x': round(center.X(), 2),
                            'y': round(center.Y(), 2),
                            'z': round(center.Z(), 2),
                        },
                        'type': hole_type,
                    })
                elif adaptor.GetType() == GeomAbs_Plane:
                    planar_faces += 1
                else:
                    other_faces += 1
            except Exception as e:
                logger.debug("Strip analyzer non-critical: %s", e)
            explorer.Next()

        result['face_stats'] = {
            'total': face_count,
            'planar': planar_faces,
            'cylindrical': cylindrical_faces,
            'other': other_faces,
        }

        # ── 4. Classify and summarize holes ──
        pilot_holes = [h for h in holes if h['type'] == 'pilot']
        piercing_holes = [h for h in holes if h['type'] == 'piercing']
        mounting_holes = [h for h in holes if h['type'] == 'mounting']

        result['holes'] = {
            'total': len(holes),
            'pilots': len(pilot_holes),
            'piercing': len(piercing_holes),
            'mounting': len(mounting_holes),
            'details': holes[:100],  # limit for JSON storage
        }

        # Unique diameters
        unique_diameters = sorted(set(h['diameter_mm'] for h in holes))
        result['unique_hole_diameters_mm'] = unique_diameters

        # ── 5. Estimate progression (pitch) from pilot hole spacing ──
        if len(pilot_holes) >= 2:
            x_positions = sorted(set(round(h['position']['x'], 1) for h in pilot_holes))
            if len(x_positions) >= 2:
                spacings = [x_positions[i + 1] - x_positions[i]
                            for i in range(len(x_positions) - 1)]
                avg_pitch = sum(spacings) / len(spacings)
                if avg_pitch > 1.0:
                    result['progression_estimated_mm'] = round(avg_pitch, 2)
                    result['num_stations_estimated'] = len(x_positions)

        # ── 6. Edge perimeter (total) ──
        total_perimeter = 0.0
        edge_explorer = TopExp_Explorer(wrapped, TopAbs_EDGE)
        while edge_explorer.More():
            edge = edge_explorer.Current()
            props = GProp_GProps()
            BRepGProp.LinearProperties_s(edge, props)
            total_perimeter += props.Mass()
            edge_explorer.Next()

        result['total_perimeter_mm'] = round(total_perimeter, 2)

        # Cutting perimeter heuristic: ~30% of total perimeter for strip layouts
        # (rest is bounding edges, fold lines, etc.)
        result['cutting_perimeter_estimated_mm'] = round(total_perimeter * 0.30, 2)

        # ── 7. Volume and surface area ──
        vprops = GProp_GProps()
        BRepGProp.VolumeProperties_s(wrapped, vprops)
        result['volume_mm3'] = round(abs(vprops.Mass()), 3)

        sprops = GProp_GProps()
        BRepGProp.SurfaceProperties_s(wrapped, sprops)
        result['surface_area_mm2'] = round(abs(sprops.Mass()), 3)

        # ── 8. Embossing/drawing detection ──
        result['has_embossing'] = other_faces > 2
        result['non_planar_faces'] = other_faces

    # ── Force calculations ────────────────────────────────────────────────────

    def _compute_forces(self, result: Dict[str, Any], material_code: str,
                        thickness_mm: float, material_props: Dict) -> None:
        """Compute cutting/drawing/total forces and press tonnage."""
        if not material_code and not material_props:
            return

        # Resolve material properties
        mat = material_props or {}
        if not mat and material_code:
            mat = self._lookup_material(material_code)
        if not mat:
            result['material_warning'] = f'Material code {material_code} not found in library'
            return

        result['material'] = {
            'code': material_code or mat.get('code', ''),
            'name': mat.get('name', ''),
            'Rm_mpa': mat.get('tensile_rm_mpa', 0),
            'Re_mpa': mat.get('yield_re_mpa', 0),
            'tau_mpa': mat.get('shear_tau_mpa', 0),
            'elongation_pct': mat.get('elongation_pct', 0),
            'density_kg_m3': mat.get('density_kg_m3', 7850),
        }

        if not thickness_mm or thickness_mm <= 0:
            return

        result['thickness_mm'] = thickness_mm
        tau = mat.get('shear_tau_mpa', 0)
        Rm = mat.get('tensile_rm_mpa', 0)
        density = mat.get('density_kg_m3', 7850)

        cutting_perimeter = result.get('cutting_perimeter_estimated_mm', 0)
        volume = result.get('volume_mm3', 0)

        # ── Cutting force: F = L × t × tau ──
        cutting_force = cutting_perimeter * thickness_mm * tau / 1000  # kN
        result['cutting_force_kn'] = round(cutting_force, 1)

        # ── Hole cutting forces (individual) ──
        hole_force = 0.0
        for h in result.get('holes', {}).get('details', []):
            d = h.get('diameter_mm', 0)
            perimeter = math.pi * d
            hole_force += perimeter * thickness_mm * tau / 1000
        result['hole_cutting_force_kn'] = round(hole_force, 1)

        # ── Drawing force (if embossing detected) ──
        drawing_force = 0.0
        if result.get('has_embossing') and Rm > 0:
            strip_width = result.get('strip_width_mm', 0)
            avg_draw_diameter = strip_width * 0.5  # rough estimate
            drawing_force = math.pi * avg_draw_diameter * thickness_mm * Rm * 0.5 / 1000
        result['drawing_force_kn'] = round(drawing_force, 1)

        # ── Stripper force (~10% of cutting) ──
        stripper_force = cutting_force * 0.10
        result['stripper_force_kn'] = round(stripper_force, 1)

        # ── Total with 30% safety margin ──
        raw_total = cutting_force + hole_force + drawing_force + stripper_force
        total_with_safety = raw_total * 1.30
        result['total_force_kn'] = round(total_with_safety, 1)
        result['required_press_tonnage'] = round(total_with_safety / 9.81, 0)

        # ── Force breakdown for diagram ──
        result['force_breakdown'] = {
            'cutting_kn': result['cutting_force_kn'],
            'hole_cutting_kn': result['hole_cutting_force_kn'],
            'drawing_kn': result['drawing_force_kn'],
            'stripper_kn': result['stripper_force_kn'],
            'subtotal_kn': round(raw_total, 1),
            'safety_margin_pct': 30,
            'total_kn': result['total_force_kn'],
            'tonnage': result['required_press_tonnage'],
        }

        # ── Material utilization ──
        progression = result.get('progression_estimated_mm') or result.get('strip_width_mm', 0)
        strip_width = result.get('strip_width_mm', 0)
        if progression > 0 and strip_width > 0 and thickness_mm > 0:
            strip_area = progression * strip_width
            part_area = volume / thickness_mm if volume > 0 else 0
            utilization = (part_area / strip_area * 100) if strip_area > 0 else 0
            result['material_utilization_pct'] = round(min(utilization, 100.0), 1)
            result['scrap_pct'] = round(100.0 - result['material_utilization_pct'], 1)

        # ── Weight per piece ──
        if volume > 0 and density > 0:
            result['weight_per_piece_g'] = round(volume * density / 1e6, 2)

        # ── Press recommendation ──
        tonnage = result.get('required_press_tonnage', 0)
        if tonnage > 0:
            # Round up to standard press sizes
            standard_presses = [25, 40, 60, 80, 100, 125, 160, 200, 250, 315,
                                400, 500, 630, 800, 1000, 1250, 1600, 2000]
            recommended = next((p for p in standard_presses if p >= tonnage), None)
            result['recommended_press_tn'] = recommended or f'>{standard_presses[-1]}'

    # ── Material lookup (built-in library) ────────────────────────────────────

    @staticmethod
    def _lookup_material(code: str) -> Optional[Dict]:
        """Look up material from built-in library."""
        _LIBRARY = {
            'DC01':    {'name': 'DC01 (St12)',         'tensile_rm_mpa': 280, 'yield_re_mpa': 280, 'shear_tau_mpa': 224, 'elongation_pct': 28, 'density_kg_m3': 7850},
            'DC03':    {'name': 'DC03 (St13)',         'tensile_rm_mpa': 270, 'yield_re_mpa': 240, 'shear_tau_mpa': 216, 'elongation_pct': 34, 'density_kg_m3': 7850},
            'DC04':    {'name': 'DC04 (St14)',         'tensile_rm_mpa': 270, 'yield_re_mpa': 210, 'shear_tau_mpa': 216, 'elongation_pct': 38, 'density_kg_m3': 7850},
            'DC05':    {'name': 'DC05 (St15)',         'tensile_rm_mpa': 270, 'yield_re_mpa': 180, 'shear_tau_mpa': 216, 'elongation_pct': 40, 'density_kg_m3': 7850},
            'DC06':    {'name': 'DC06 (St16)',         'tensile_rm_mpa': 270, 'yield_re_mpa': 170, 'shear_tau_mpa': 216, 'elongation_pct': 41, 'density_kg_m3': 7850},
            'DX51D':   {'name': 'DX51D+Z',            'tensile_rm_mpa': 270, 'yield_re_mpa': 140, 'shear_tau_mpa': 216, 'elongation_pct': 22, 'density_kg_m3': 7850},
            'DX52D':   {'name': 'DX52D+Z',            'tensile_rm_mpa': 270, 'yield_re_mpa': 140, 'shear_tau_mpa': 216, 'elongation_pct': 26, 'density_kg_m3': 7850},
            'HC300LA': {'name': 'HC300LA',             'tensile_rm_mpa': 380, 'yield_re_mpa': 300, 'shear_tau_mpa': 304, 'elongation_pct': 20, 'density_kg_m3': 7850},
            'HC340LA': {'name': 'HC340LA',             'tensile_rm_mpa': 410, 'yield_re_mpa': 340, 'shear_tau_mpa': 328, 'elongation_pct': 19, 'density_kg_m3': 7850},
            'HC420LA': {'name': 'HC420LA',             'tensile_rm_mpa': 480, 'yield_re_mpa': 420, 'shear_tau_mpa': 384, 'elongation_pct': 16, 'density_kg_m3': 7850},
            'DP600':   {'name': 'DP600 (Dual Phase)',  'tensile_rm_mpa': 600, 'yield_re_mpa': 340, 'shear_tau_mpa': 480, 'elongation_pct': 20, 'density_kg_m3': 7850},
            'DP780':   {'name': 'DP780',               'tensile_rm_mpa': 780, 'yield_re_mpa': 450, 'shear_tau_mpa': 624, 'elongation_pct': 14, 'density_kg_m3': 7850},
            'DP980':   {'name': 'DP980',               'tensile_rm_mpa': 980, 'yield_re_mpa': 600, 'shear_tau_mpa': 784, 'elongation_pct': 10, 'density_kg_m3': 7850},
            'TRIP780': {'name': 'TRIP780',             'tensile_rm_mpa': 780, 'yield_re_mpa': 450, 'shear_tau_mpa': 624, 'elongation_pct': 23, 'density_kg_m3': 7850},
            'CP800':   {'name': 'CP800',               'tensile_rm_mpa': 800, 'yield_re_mpa': 680, 'shear_tau_mpa': 640, 'elongation_pct': 10, 'density_kg_m3': 7850},
            'HSLA340': {'name': 'HSLA340',             'tensile_rm_mpa': 410, 'yield_re_mpa': 340, 'shear_tau_mpa': 328, 'elongation_pct': 21, 'density_kg_m3': 7850},
            'AISI304': {'name': 'AISI 304 (Inox)',     'tensile_rm_mpa': 520, 'yield_re_mpa': 210, 'shear_tau_mpa': 416, 'elongation_pct': 45, 'density_kg_m3': 7930},
            'AISI316': {'name': 'AISI 316L',           'tensile_rm_mpa': 530, 'yield_re_mpa': 220, 'shear_tau_mpa': 424, 'elongation_pct': 40, 'density_kg_m3': 7990},
            'CU-ETP':  {'name': 'Cobre ETP',           'tensile_rm_mpa': 220, 'yield_re_mpa': 69,  'shear_tau_mpa': 176, 'elongation_pct': 45, 'density_kg_m3': 8940},
            'CUZN37':  {'name': 'Laton CuZn37',        'tensile_rm_mpa': 350, 'yield_re_mpa': 130, 'shear_tau_mpa': 280, 'elongation_pct': 36, 'density_kg_m3': 8470},
            'AL5052':  {'name': 'Al 5052-H32',         'tensile_rm_mpa': 230, 'yield_re_mpa': 195, 'shear_tau_mpa': 138, 'elongation_pct': 12, 'density_kg_m3': 2680},
            'AL6061':  {'name': 'Al 6061-T6',          'tensile_rm_mpa': 310, 'yield_re_mpa': 275, 'shear_tau_mpa': 207, 'elongation_pct': 12, 'density_kg_m3': 2700},
        }
        normalized = code.upper().replace(' ', '').replace('-', '')
        for key, val in _LIBRARY.items():
            if key.upper().replace('-', '') == normalized:
                return val
        # Try partial match
        for key, val in _LIBRARY.items():
            if normalized.startswith(key.upper().replace('-', '')):
                return val
        return None

    # ── Helpers ───────────────────────────────────────────────────────────────

    @staticmethod
    def _count_shapes(wrapped, shape_type) -> int:
        from OCP.TopExp import TopExp_Explorer
        explorer = TopExp_Explorer(wrapped, shape_type)
        count = 0
        while explorer.More():
            count += 1
            explorer.Next()
        return count


# ── Singleton ─────────────────────────────────────────────────────────────────

strip_analyzer = StripDesignAnalyzer()
