"""Tests — Modulos Concilio (Gobernanza de Fabricacion) — PaverBD v27

Validates:
- Manufacturing Orders (OF): auth, security levels, HERMES/time-sessions endpoints
- Incidents (ACR): auth, root cause resolution, restart approval
- OEE: auth, snapshots, press-line, trends endpoints
- Traceability: auth, create, validate, spectrometry
- IoT Heartbeat: dual auth (API key / JWT), status, anomalies, gaps
- Work Cells: auth, create, assign, saturation
- CNC Programs: auth, create, approve, validate
- Emergency Break-the-Glass: generate, use, audit codes
"""
import pytest
from app.config import settings

# Marker para tests que necesitan SQL Server activo
integration = pytest.mark.integration

PREFIX = settings.API_PREFIX


# ── Manufacturing Orders (OF) ───────────────────────────────────────────────


class TestManufacturingOrders:
    """Verifica control de acceso en /manufacturing-orders."""

    def test_list_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/manufacturing-orders/")
        assert resp.status_code == 401

    def test_create_requires_level2(self, client_l1):
        """L1 no puede crear OF (requiere L2+)."""
        body = {
            "die_id": "00000000-0000-0000-0000-000000000001",
            "description": "Test manufacturing order",
        }
        resp = client_l1.post(
            f"{PREFIX}/manufacturing-orders/", json=body
        )
        assert resp.status_code == 403

    @integration
    def test_create_success(self, client_l2):
        """L2 puede crear OF (pasa autorizacion)."""
        body = {
            "die_id": "00000000-0000-0000-0000-000000000001",
            "description": "Test manufacturing order from L2",
            "batch_size": 100,
            "priority": 3,
        }
        resp = client_l2.post(
            f"{PREFIX}/manufacturing-orders/", json=body
        )
        # 201 si BD OK, 422 si faltan campos requeridos, 500 si BD no disponible — pero nunca 403
        assert resp.status_code in (201, 422, 500)

    def test_activate_requires_level2(self, client_l1):
        """L1 no puede activar OF (requiere L2+)."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l1.post(
            f"{PREFIX}/manufacturing-orders/{fake_id}/activate",
        )
        assert resp.status_code == 403

    @integration
    def test_hermes_endpoint_exists(self, client_l1):
        """El endpoint HERMES existe y requiere auth (no 404/405)."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l1.get(
            f"{PREFIX}/manufacturing-orders/{fake_id}/hermes",
        )
        # Con auth valido: 500 (BD) o 404 (OF no existe), nunca 403/405
        assert resp.status_code in (404, 500)

    @integration
    def test_time_sessions_endpoint_exists(self, client_l1):
        """El endpoint time-sessions existe y acepta GET."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l1.get(
            f"{PREFIX}/manufacturing-orders/{fake_id}/time-sessions",
        )
        # Auth valido → 200 (empty list) o 500 (BD) o 404 (OF no existe), nunca 405
        assert resp.status_code in (200, 404, 500)


# ── Incidents (ACR) ─────────────────────────────────────────────────────────


class TestIncidents:
    """Verifica control de acceso en /incidents."""

    def test_list_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/incidents/")
        assert resp.status_code == 401

    def test_create_requires_auth(self, client):
        """Sin token → 401."""
        body = {
            "of_id": "00000000-0000-0000-0000-000000000001",
            "incident_type": "mechanical",
            "severity": "high",
            "description": "Test incident description for auth check",
        }
        resp = client.post(f"{PREFIX}/incidents/", json=body)
        assert resp.status_code == 401

    @integration
    def test_resolve_requires_root_cause(self, client_l2):
        """Resolver incidencia requiere root_cause obligatorio (ACR Concilio)."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        # Intentar resolver sin root_cause → 422
        body = {
            "corrective_action": "Fixed it",
        }
        resp = client_l2.post(
            f"{PREFIX}/incidents/{fake_id}/resolve", json=body
        )
        assert resp.status_code == 422

    @integration
    def test_stats_endpoint_exists(self, client_l1):
        """El endpoint /incidents/stats existe y responde."""
        resp = client_l1.get(
            f"{PREFIX}/incidents/stats"
        )
        # Auth valido → 200/500 (BD), nunca 404/405
        assert resp.status_code in (200, 500)

    def test_approve_restart_requires_level4(self, client_l3):
        """L3 no puede aprobar reinicio (requiere L4+)."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l3.post(
            f"{PREFIX}/incidents/{fake_id}/approve-restart",
        )
        assert resp.status_code == 403


# ── OEE ─────────────────────────────────────────────────────────────────────


class TestOEE:
    """Verifica control de acceso en /oee."""

    def test_snapshots_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/oee/snapshots")
        assert resp.status_code == 401

    def test_create_snapshot_requires_level3(self, client_l2):
        """L2 no puede crear snapshot OEE (requiere L3+)."""
        body = {
            "press_line_id": "00000000-0000-0000-0000-000000000001",
            "snapshot_date": "2026-03-14",
            "shift": "morning",
        }
        resp = client_l2.post(
            f"{PREFIX}/oee/snapshots", json=body
        )
        assert resp.status_code == 403

    @integration
    def test_by_press_line_endpoint_exists(self, client_l1):
        """El endpoint /oee/by-press-line existe y acepta GET."""
        resp = client_l1.get(
            f"{PREFIX}/oee/by-press-line"
        )
        # Auth valido → 200/500, nunca 404/405
        assert resp.status_code in (200, 500)

    @integration
    def test_trends_endpoint_exists(self, client_l1):
        """El endpoint /oee/trends existe y acepta GET."""
        resp = client_l1.get(
            f"{PREFIX}/oee/trends"
        )
        # Auth valido → 200/500, nunca 404/405
        assert resp.status_code in (200, 500)


# ── Traceability ────────────────────────────────────────────────────────────


class TestTraceability:
    """Verifica control de acceso en /traceability."""

    def test_list_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/traceability/")
        assert resp.status_code == 401

    def test_create_requires_level2(self, client_l1):
        """L1 no puede crear registro trazabilidad (requiere L2+)."""
        body = {
            "component_instance_id": "00000000-0000-0000-0000-000000000001",
            "material_code": "1.2379",
            "heat_lot": "LOT-2026-001",
            "hardness_hrc": 60.0,
        }
        resp = client_l1.post(
            f"{PREFIX}/traceability/", json=body
        )
        assert resp.status_code == 403

    @integration
    def test_validate_endpoint_exists(self, client_l1):
        """El endpoint /traceability/validate/{id} existe."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l1.get(
            f"{PREFIX}/traceability/validate/{fake_id}",
        )
        # Auth valido → 404 (no existe) o 500 (BD), nunca 405
        assert resp.status_code in (404, 500)

    def test_spectrometry_requires_level3(self, client_l2):
        """L2 no puede actualizar espectrometria (requiere L3+)."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        body = {
            "spectrometry_result": '{"C": 1.55, "Cr": 12.0, "Mo": 0.8}',
        }
        resp = client_l2.put(
            f"{PREFIX}/traceability/{fake_id}/spectrometry",
            json=body,
        )
        assert resp.status_code == 403


# ── IoT Heartbeat ───────────────────────────────────────────────────────────


class TestIoT:
    """Verifica control de acceso en /iot."""

    @integration
    def test_heartbeat_without_auth_or_key(self, client, monkeypatch):
        """Sin token ni API key, con IOT_API_KEY configurada → 401."""
        monkeypatch.setattr(settings, "IOT_API_KEY", "test-secret-key", raising=False)
        body = {
            "press_line_id": "00000000-0000-0000-0000-000000000001",
            "device_id": "SENSOR-001",
            "temperature_c": 45.0,
        }
        resp = client.post(f"{PREFIX}/iot/heartbeat", json=body)
        assert resp.status_code == 401

    def test_status_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/iot/status")
        assert resp.status_code == 401

    def test_anomalies_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/iot/anomalies")
        assert resp.status_code == 401

    def test_heartbeat_gaps_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/iot/heartbeat-gaps")
        assert resp.status_code == 401


# ── Work Cells ──────────────────────────────────────────────────────────────


class TestWorkCells:
    """Verifica control de acceso en /work-cells."""

    def test_list_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/work-cells/")
        assert resp.status_code == 401

    def test_create_requires_level3(self, client_l2):
        """L2 no puede crear celula (requiere L3+)."""
        body = {
            "cell_code": "CELL-TEST-01",
            "cell_name": "Celula de prueba",
        }
        resp = client_l2.post(
            f"{PREFIX}/work-cells/", json=body
        )
        assert resp.status_code == 403

    def test_assign_requires_level2(self, client_l1):
        """L1 no puede asignar operario a celula (requiere L2+)."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        body = {
            "press_line_id": "00000000-0000-0000-0000-000000000001",
            "operator_id": "00000000-0000-0000-0000-000000000002",
        }
        resp = client_l1.post(
            f"{PREFIX}/work-cells/{fake_id}/assign",
            json=body,
        )
        assert resp.status_code == 403

    @integration
    def test_saturation_endpoint_exists(self, client_l1):
        """El endpoint /work-cells/{id}/saturation existe."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l1.get(
            f"{PREFIX}/work-cells/{fake_id}/saturation",
        )
        # Auth valido → 404/500, nunca 405
        assert resp.status_code in (404, 500)


# ── CNC Programs ────────────────────────────────────────────────────────────


class TestCncPrograms:
    """Verifica control de acceso en /cnc-programs."""

    def test_list_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{PREFIX}/cnc-programs/")
        assert resp.status_code == 401

    def test_create_requires_level2(self, client_l1):
        """L1 no puede crear programa CNC (requiere L2+)."""
        body = {
            "program_number": "CNC-TEST-001",
            "die_id": "00000000-0000-0000-0000-000000000001",
            "version_id": "v1.0",
            "machine_type": "cnc_mill",
        }
        resp = client_l1.post(
            f"{PREFIX}/cnc-programs/", json=body
        )
        assert resp.status_code == 403

    def test_approve_requires_level4(self, client_l3):
        """L3 no puede aprobar programa CNC (requiere L4+)."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        body = {
            "approval_method": "digital_signature",
        }
        resp = client_l3.post(
            f"{PREFIX}/cnc-programs/{fake_id}/approve",
            json=body,
        )
        assert resp.status_code == 403

    @integration
    def test_validate_endpoint_exists(self, client_l1):
        """El endpoint /cnc-programs/{id}/validate existe."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l1.get(
            f"{PREFIX}/cnc-programs/{fake_id}/validate",
        )
        # Auth valido → 404/500, nunca 405
        assert resp.status_code in (404, 500)


# ── Emergency Break-the-Glass ───────────────────────────────────────────────


class TestEmergency:
    """Verifica control de acceso en /emergency."""

    def test_generate_requires_level5(self, client_l3):
        """L3 no puede generar codigos de emergencia (requiere L5)."""
        body = {
            "authorized_for": "00000000-0000-0000-0000-000000000001",
            "reason": "Test emergency code generation for audit",
        }
        resp = client_l3.post(
            f"{PREFIX}/emergency/generate-code",
            json=body,
        )
        assert resp.status_code == 403

    def test_use_code_requires_auth(self, client):
        """Sin token → 401."""
        body = {
            "code": "TESTCODE",
            "reason": "Test use of emergency code without auth",
        }
        resp = client.post(f"{PREFIX}/emergency/use-code", json=body)
        assert resp.status_code == 401

    def test_audit_requires_level5(self, client_l3):
        """L3 no puede ver audit de emergencia (requiere L5)."""
        resp = client_l3.get(
            f"{PREFIX}/emergency/audit"
        )
        assert resp.status_code == 403
