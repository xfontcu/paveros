"""
Tests endpoints V613-V631 audit-readiness — PaverOS backend.

Cubre:
  - GET /components/{id}/audit-readiness   (TestAuditReadiness — 6 tests)
  - GET /components/{id}/sensors           (TestComponentSensors — 4 tests)
  - GET /components/{id}/failure-history   (TestFailureHistory — 4 tests)

Sin conexión BD real — todo con MagicMock.
Director 2026-05-31: V613-V631.
"""
import unittest
import uuid
from unittest.mock import MagicMock
from fastapi import HTTPException
import sys
from pathlib import Path

# ─────────────────────────────────────────────────────────────────────────────
# Bootstrap path
# ─────────────────────────────────────────────────────────────────────────────

BACKEND = Path("F:/PaverOS/backend")
if str(BACKEND) not in sys.path:
    sys.path.insert(0, str(BACKEND))


# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────

def _make_user(company_id="COMP-001", staff_id="STAFF-001", email="test@paver.es"):
    return {
        "company_id": company_id,
        "staff_id": staff_id,
        "email": email,
        "permissions": ["gmao.write", "gmao.read"],
    }


def _make_db_multi(side_effects):
    """DB mock con execute_query retornando valores sucesivos (side_effect list)."""
    db = MagicMock()
    db.execute_query.side_effect = side_effects
    db.execute_non_query.return_value = None
    return db


def _make_db_single(return_value):
    """DB mock con execute_query retornando siempre el mismo valor."""
    db = MagicMock()
    db.execute_query.return_value = return_value
    db.execute_non_query.return_value = None
    return db


def _import_mod():
    from app.api.routes import components as mod
    return mod


def _uid():
    return uuid.uuid4()


# ─────────────────────────────────────────────────────────────────────────────
# Componente base (todos los campos posibles)
# ─────────────────────────────────────────────────────────────────────────────

def _full_component(**overrides):
    """Componente con todos los campos de auditoría rellenos (score 100)."""
    base = {
        "id": str(_uid()),
        "die_id": str(_uid()),
        "position_code": "A001",
        "revision_code": "00",
        "component_category": "punch",
        # V613-V631 audit fields — todos completos para score máximo
        "characteristic_class": "KPC",
        "nominal_value": "12.500",
        "tolerance_plus_um": 10,
        "tolerance_minus_um": 10,
        "tolerance_method": "bilateral",
        "gd_t_callout": "⌀0.05 A",
        "surface_finish_ra_um": "0.8",
        "safe_launch_status": "released",
        "action_priority": "L",
        "kraljic_position": "estrategico",
        "is_dual_sourced": True,
        "supply_risk_score": 80,
        "profit_impact_score": 70,
        "reach_svhc_declared": False,
        "conflict_minerals_status": "not_applicable",
        "cbam_applicable": False,
        "mtbf_strokes_nominal": 500000,
        "mttr_minutes_nominal": 45,
        "fmeca_severity": 7,
        "fmeca_occurrence": 3,
        "fmeca_detection": 4,
        "pcf_carbon_kg_cradle_to_gate": "1.25",
        "recycled_content_pct": "30.0",
        # normalized ref
        "paver_internal_code": "PAV-N-000042",
        "is_active": 1,
    }
    base.update(overrides)
    return base


# ─────────────────────────────────────────────────────────────────────────────
# TestAuditReadiness
# ─────────────────────────────────────────────────────────────────────────────

class TestAuditReadiness(unittest.TestCase):
    """GET /{component_id}/audit-readiness — 6 escenarios."""

    def setUp(self):
        self.mod = _import_mod()
        self.user = _make_user()

    def _call(self, component_id, db):
        return self.mod.component_audit_readiness(
            component_id=component_id, db=db, current_user=self.user
        )

    # helper: db con componente + attachments (N) + instancias (M)
    def _db_full(self, comp, attachments=1, instances=1):
        return _make_db_multi([
            [comp],                              # SELECT die_components
            [{"cnt": attachments}],              # COUNT attachments
            [{"cnt": instances}],                # COUNT instances
        ])

    def test_score_perfecto_100_ready(self):
        """Componente con todos los campos OK → score=100 READY."""
        cid = _uid()
        comp = _full_component()
        db = self._db_full(comp, attachments=2, instances=3)

        result = self._call(cid, db)

        self.assertEqual(result["audit_score"], 100)
        self.assertEqual(result["verdict"], "READY")
        self.assertEqual(result["max_score"], 100)
        self.assertEqual(result["component_id"], str(cid))
        self.assertEqual(len(result["checks"]), 11)

    def test_score_parcial_75_partial(self):
        """Componente sin MTBF/MTTR, sin paver_internal_code, sin attachment → PARTIAL (75 pts)."""
        cid = _uid()
        comp = _full_component(
            mtbf_strokes_nominal=None,   # -10
            mttr_minutes_nominal=None,   # -10 (mismo check: MTBF+MTTR juntos)
            paver_internal_code=None,    # -5
        )
        db = self._db_full(comp, attachments=0, instances=1)  # att=0 → -10

        result = self._call(cid, db)

        # 100 - 10 (MTBF/MTTR) - 5 (paver_internal_code) - 10 (attachments) = 75
        # 75 >= 50 pero < 80 → PARTIAL
        self.assertEqual(result["audit_score"], 75)
        self.assertEqual(result["verdict"], "PARTIAL")

    def test_score_bloqueado_menos_50_blocked(self):
        """Componente con muchos campos vacíos → BLOCKED."""
        cid = _uid()
        comp = _full_component(
            characteristic_class=None,   # -15
            nominal_value=None,          # -15 (mismo check)
            safe_launch_status=None,     # -10
            action_priority=None,        # OK (None != 'H') → no resta
            reach_svhc_declared=None,    # -10
            conflict_minerals_status=None,  # -10
            cbam_applicable=None,        # -5
            mtbf_strokes_nominal=None,   # -10
            mttr_minutes_nominal=None,
            paver_internal_code=None,    # -5
        )
        db = self._db_full(comp, attachments=0, instances=0)  # att -10, inst -5

        result = self._call(cid, db)

        # Perdemos: KPC(15) + safe_launch(10) + REACH(10) + conflict_minerals(10)
        #           + CBAM(5) + MTBF(10) + attachments(10) + paver_ref(5) + instances(5) = 80
        # Quedan: PFMEA(10, action_priority=None ok) + dual(10) = 20
        self.assertEqual(result["audit_score"], 20)
        self.assertEqual(result["verdict"], "BLOCKED")

    def test_kpc_missing_no_suma_15(self):
        """Sin characteristic_class + nominal_value, el check KPC falla."""
        cid = _uid()
        comp = _full_component(characteristic_class=None, nominal_value=None)
        db = self._db_full(comp, attachments=1, instances=1)

        result = self._call(cid, db)

        kpc_check = next(ch for ch in result["checks"] if ch["item"] == "KPC tolerances assigned")
        self.assertFalse(kpc_check["passed"])
        self.assertEqual(kpc_check["weight"], 15)
        self.assertEqual(result["audit_score"], 100 - 15)

    def test_dual_sourcing_missing_si_estrategico(self):
        """Kraljic=estrategico + is_dual_sourced=False → check dual_sourcing falla."""
        cid = _uid()
        comp = _full_component(kraljic_position="estrategico", is_dual_sourced=False)
        db = self._db_full(comp, attachments=1, instances=1)

        result = self._call(cid, db)

        dual_check = next(ch for ch in result["checks"] if "Dual" in ch["item"])
        self.assertFalse(dual_check["passed"])
        self.assertEqual(result["audit_score"], 100 - 10)

    def test_componente_no_encontrado_404(self):
        """Si BD devuelve lista vacía → HTTPException 404."""
        cid = _uid()
        db = _make_db_multi([[]])  # componente no encontrado

        with self.assertRaises(HTTPException) as ctx:
            self._call(cid, db)

        self.assertEqual(ctx.exception.status_code, 404)


# ─────────────────────────────────────────────────────────────────────────────
# TestComponentSensors
# ─────────────────────────────────────────────────────────────────────────────

class TestComponentSensors(unittest.TestCase):
    """GET /{component_id}/sensors — 4 tests."""

    def setUp(self):
        self.mod = _import_mod()
        self.user = _make_user()

    def _call(self, component_id, db):
        return self.mod.component_sensors(
            component_id=component_id, db=db, current_user=self.user
        )

    def test_lista_sensores_activos(self):
        """Devuelve items + total correctos cuando hay 2 sensores activos."""
        cid = _uid()
        fake_sensors = [
            {
                "id": str(_uid()),
                "sensor_serial_number": "SN-001",
                "mount_position": "top",
                "mount_orientation": "vertical",
                "assigned_at": "2026-01-15T08:00:00",
                "last_data_received_at": "2026-05-30T23:59:00",
                "sensor_code": "S-VIB-001",
                "sensor_type": "vibration",
                "manufacturer": "Bosch",
                "model": "BMI160",
                "measurement_range_min": -16,
                "measurement_range_max": 16,
                "unit": "g",
                "sampling_rate_hz": 200,
            },
            {
                "id": str(_uid()),
                "sensor_serial_number": "SN-002",
                "mount_position": "side",
                "mount_orientation": "horizontal",
                "assigned_at": "2026-02-01T08:00:00",
                "last_data_received_at": "2026-05-31T00:00:00",
                "sensor_code": "S-TEMP-002",
                "sensor_type": "temperature",
                "manufacturer": "Dallas",
                "model": "DS18B20",
                "measurement_range_min": -55,
                "measurement_range_max": 125,
                "unit": "°C",
                "sampling_rate_hz": 1,
            },
        ]
        db = _make_db_single(fake_sensors)

        result = self._call(cid, db)

        self.assertEqual(result["total"], 2)
        self.assertEqual(len(result["items"]), 2)
        self.assertEqual(result["items"][0]["sensor_type"], "vibration")

    def test_sin_sensores_devuelve_lista_vacia(self):
        """Sin sensores asignados → items=[] total=0."""
        cid = _uid()
        db = _make_db_single([])

        result = self._call(cid, db)

        self.assertEqual(result["total"], 0)
        self.assertIsInstance(result["items"], list)
        self.assertEqual(len(result["items"]), 0)

    def test_sensor_fields_presentes(self):
        """La respuesta incluye todos los campos del perfil de sensor."""
        cid = _uid()
        sensor = {
            "id": str(_uid()),
            "sensor_serial_number": "SN-XYZ",
            "mount_position": "top",
            "mount_orientation": None,
            "assigned_at": "2026-05-01T10:00:00",
            "last_data_received_at": None,
            "sensor_code": "S-PRESS-010",
            "sensor_type": "pressure",
            "manufacturer": "Kistler",
            "model": "6175A",
            "measurement_range_min": 0,
            "measurement_range_max": 200,
            "unit": "bar",
            "sampling_rate_hz": 50,
        }
        db = _make_db_single([sensor])

        result = self._call(cid, db)

        row = result["items"][0]
        for field in ("sensor_code", "sensor_type", "manufacturer", "model",
                      "measurement_range_min", "measurement_range_max", "unit", "sampling_rate_hz"):
            self.assertIn(field, row, f"Campo '{field}' ausente en respuesta sensor")

    def test_query_filtra_solo_activos(self):
        """Verifica que la SQL ejecutada incluye is_active = 1."""
        cid = _uid()
        db = _make_db_single([])

        self._call(cid, db)

        call_args = db.execute_query.call_args
        sql_used = call_args[0][0]
        self.assertIn("is_active = 1", sql_used)


# ─────────────────────────────────────────────────────────────────────────────
# TestFailureHistory
# ─────────────────────────────────────────────────────────────────────────────

class TestFailureHistory(unittest.TestCase):
    """GET /{component_id}/failure-history — 4 tests."""

    def setUp(self):
        self.mod = _import_mod()
        self.user = _make_user()

    def _call(self, component_id, db):
        return self.mod.component_failure_history(
            component_id=component_id, db=db, current_user=self.user
        )

    def test_historial_con_fallos(self):
        """Devuelve items + total cuando hay 3 fallos registrados."""
        cid = _uid()
        fake_failures = [
            {
                "id": str(_uid()),
                "detected_at": "2026-04-15T14:22:00",
                "strokes_at_failure": 480000,
                "notes": "Rotura inesperada en producción",
                "failure_mode_code": "FM-001",
                "failure_mode_name": "Rotura por fatiga",
                "iso_14224_category": "mechanical",
                "typical_severity": 8,
                "root_cause_code": "RC-MAINT-001",
                "root_cause_name": "Mantenimiento insuficiente",
            },
            {
                "id": str(_uid()),
                "detected_at": "2026-03-02T09:10:00",
                "strokes_at_failure": 200000,
                "notes": None,
                "failure_mode_code": "FM-003",
                "failure_mode_name": "Desgaste abrasivo",
                "iso_14224_category": "wear",
                "typical_severity": 5,
                "root_cause_code": "RC-MAT-002",
                "root_cause_name": "Material incorrecto",
            },
            {
                "id": str(_uid()),
                "detected_at": "2026-01-20T16:00:00",
                "strokes_at_failure": 50000,
                "notes": "Fallo en primera puesta en marcha",
                "failure_mode_code": "FM-010",
                "failure_mode_name": "Defecto de fabricación",
                "iso_14224_category": "manufacturing",
                "typical_severity": 9,
                "root_cause_code": None,
                "root_cause_name": None,
            },
        ]
        db = _make_db_single(fake_failures)

        result = self._call(cid, db)

        self.assertEqual(result["total"], 3)
        self.assertEqual(len(result["items"]), 3)
        # Primer fallo (más reciente) debe ser el de Rotura por fatiga
        self.assertEqual(result["items"][0]["failure_mode_code"], "FM-001")

    def test_sin_fallos_devuelve_lista_vacia(self):
        """Componente nuevo sin fallos → items=[] total=0."""
        cid = _uid()
        db = _make_db_single([])

        result = self._call(cid, db)

        self.assertEqual(result["total"], 0)
        self.assertIsInstance(result["items"], list)

    def test_fallo_sin_root_cause_incluido(self):
        """Fallos sin root_cause_code (LEFT JOIN) se devuelven igualmente."""
        cid = _uid()
        failure = {
            "id": str(_uid()),
            "detected_at": "2026-05-01T10:00:00",
            "strokes_at_failure": 100000,
            "notes": None,
            "failure_mode_code": "FM-007",
            "failure_mode_name": "Corrosión",
            "iso_14224_category": "corrosion",
            "typical_severity": 6,
            "root_cause_code": None,
            "root_cause_name": None,
        }
        db = _make_db_single([failure])

        result = self._call(cid, db)

        self.assertEqual(result["total"], 1)
        self.assertIsNone(result["items"][0]["root_cause_code"])

    def test_query_ordena_desc_por_detected_at(self):
        """La SQL ejecutada incluye ORDER BY detected_at DESC."""
        cid = _uid()
        db = _make_db_single([])

        self._call(cid, db)

        call_args = db.execute_query.call_args
        sql_used = call_args[0][0]
        self.assertIn("detected_at DESC", sql_used)


if __name__ == "__main__":
    unittest.main()
