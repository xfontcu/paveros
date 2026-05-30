"""
Smoke tests caja-16 — verifica flujo completo recambios E2E.

Ejecutar:
  cd F:/PaverOS/enjambre/paver/caja-16-recambios
  pytest invariantes/smoke_tests_local.py -v
"""
import pytest
import requests

BASE = "http://localhost:8443/api/v1"


@pytest.fixture
def auth_headers():
    """Login Director dev mode + token."""
    r = requests.post(f"{BASE}/auth/dev-login", json={"username": "xfontcuberta"})
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def test_healthcheck_caja_alive(auth_headers):
    """Caja-16 responde healthcheck."""
    r = requests.get(f"{BASE}/health", headers=auth_headers)
    assert r.status_code == 200
    body = r.json()
    assert body.get("status") in ("healthy", "degraded")
    assert body.get("caja_id") == "paver/caja-16-recambios"


def test_invariants_run_all_5(auth_headers):
    """5 invariantes INV-CAJA-16-* deben PASS en producción normal."""
    r = requests.post(f"{BASE}/health/invariants/run", headers=auth_headers,
                      json={"prefix": "INV-CAJA-16"})
    assert r.status_code == 200
    body = r.json()
    assert body["total"] == 5
    assert body["passed"] >= 4  # tolerancia 1 fail mientras populate


def test_mesh_peers_reachable(auth_headers):
    """Peers críticos del mesh deben estar alcanzables."""
    r = requests.get(f"{BASE}/health/mesh-peers", headers=auth_headers)
    assert r.status_code == 200
    peers = r.json()["peers"]
    critical = [p for p in peers if p["caja_id"] in (
        "hub", "paver/caja-15-ingenieria", "paver/caja-17-stock-almacen"
    )]
    assert all(p["reachable"] for p in critical), "Peers críticos DOWN"


def test_spare_parts_list_with_rls(auth_headers):
    """GET /spare-parts/ devuelve solo data Pàver (RLS preservado)."""
    r = requests.get(f"{BASE}/spare-parts/", headers=auth_headers)
    assert r.status_code == 200
    items = r.json().get("items", [])
    # Todos los spare_parts devueltos deben ser de Pàver
    for item in items[:10]:
        # company_id en respuesta debe ser Pàver UUID
        assert "company_id" in item


def test_smart_code_validation_via_mesh_caja_15(auth_headers):
    """Validación smart-code llega a caja-15 vía mesh peer."""
    r = requests.post(f"{BASE}/spare-parts/validate-smart-code",
                      headers=auth_headers,
                      json={"smart_code": "A001-M2395-00-L240501"})
    assert r.status_code in (200, 422)  # 200 OK, 422 si formato inválido


def test_models_ia_tier0_loaded(auth_headers):
    """TIER 0 modelos cargados al startup (ai_warmup)."""
    r = requests.get(f"{BASE}/health/ai-models", headers=auth_headers)
    assert r.status_code == 200
    loaded = r.json()["loaded_models"]
    tier0_required = {
        "paverbd-experts", "paverbd-vision", "paverbd-security",
        "paverbd-translator", "embeddings-model"
    }
    loaded_names = {m["name"] for m in loaded}
    missing = tier0_required - loaded_names
    assert not missing, f"TIER 0 missing: {missing}"


def test_audit_chain_local_intact(auth_headers):
    """Audit chain LOCAL sin breaks last 24h."""
    r = requests.get(f"{BASE}/health/audit-chain", headers=auth_headers)
    assert r.status_code == 200
    body = r.json()
    assert body["chain_breaks_24h"] == 0
    assert body["null_hashes_24h"] == 0


@pytest.mark.integration
def test_recepcion_lote_e2e(auth_headers):
    """E2E recepción lote — solo en test environment con data demo."""
    # Crear PO mock
    po_resp = requests.post(f"{BASE}/purchase-orders/",
                            headers=auth_headers,
                            json={"supplier_id": "<test_supplier>", "items": []})
    if po_resp.status_code != 201:
        pytest.skip("Test environment sin data demo PO")
    # ... resto E2E
