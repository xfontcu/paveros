"""Tests de wiring para los 11 routers Sprint 1-4 + companies + workers health.

Estrategia:
- Validamos que cada router está montado en main.py comprobando OpenAPI schema
- Validamos que NO desaparecieron endpoints tras el split de ai.py / spare_parts.py
- Smoke test de health endpoints
- Sin necesidad de SQL Server vivo
"""
import pytest
from fastapi.testclient import TestClient


@pytest.fixture(scope="module")
def client():
    from app.main import app
    return TestClient(app)


@pytest.fixture(scope="module")
def openapi_schema(client):
    r = client.get("/openapi.json")
    assert r.status_code == 200
    return r.json()


# Prefixes reales de los routers Sprint según main.py.
# tipificacion_tiempo y ai_hitl se montan con prefix=API_PREFIX (sin sub-prefix propio),
# así que sus endpoints quedan directamente bajo /api/v1/sessions/... y /api/v1/ai/suggestions/...
SPRINT_PREFIXES = [
    "/api/v1/triple-check",
    "/api/v1/andon",
    "/api/v1/visual",
    "/api/v1/plc",
    "/api/v1/nexus",
    "/api/v1/notary",
    "/api/v1/dashboard",
    "/api/v1/webauthn",
    "/api/v1/gdpr",
    "/api/v1/sessions",            # tipificacion_tiempo monta /sessions/* bajo API_PREFIX
    "/api/v1/ai/suggestions",      # ai_hitl monta /ai/suggestions/* bajo API_PREFIX
]


@pytest.mark.parametrize("prefix", SPRINT_PREFIXES)
def test_sprint_prefix_has_endpoints(openapi_schema, prefix):
    """Cada router Sprint debe tener al menos 1 endpoint montado bajo su prefix."""
    paths = openapi_schema["paths"].keys()
    matching = [p for p in paths if p.startswith(prefix)]
    assert len(matching) > 0, (
        f"Sprint router con prefix {prefix} no tiene ningún endpoint montado. "
        f"Probable: no incluido en main.py o include_router con prefix incorrecto."
    )


def test_ai_package_split_preserved(openapi_schema):
    """Después del split de ai.py → ai/ package, los 7 endpoints deben seguir presentes."""
    paths = list(openapi_schema["paths"].keys())
    expected_ai = ["/api/v1/ai/chat", "/api/v1/ai/chat-rag", "/api/v1/ai/contextual-query",
                    "/api/v1/ai/experts", "/api/v1/ai/status", "/api/v1/ai/model-recheck"]
    for ep in expected_ai:
        assert ep in paths, f"Endpoint AI desaparecido tras split: {ep}"


def test_spare_parts_split_preserved(openapi_schema):
    """Después del split de spare_parts.py → spare_parts/ package, todos los endpoints deben seguir."""
    paths = list(openapi_schema["paths"].keys())
    sample_endpoints = [
        "/api/v1/spare-parts/",
        "/api/v1/spare-parts/dashboard",
        "/api/v1/spare-parts/alerts",
        "/api/v1/spare-parts/below-minimum",
        "/api/v1/spare-parts/locations",
        "/api/v1/spare-parts/minimum-rules",
        "/api/v1/spare-parts/cycle-counts",
        "/api/v1/spare-parts/reorder-drafts",
        "/api/v1/spare-parts/certificates",
        "/api/v1/spare-parts/wear-prediction",
        "/api/v1/spare-parts/obsolescence",
        "/api/v1/spare-parts/weibull-validations",
    ]
    for ep in sample_endpoints:
        assert ep in paths, f"Endpoint spare-parts desaparecido tras split: {ep}"


def test_health_workers_endpoint(client):
    r = client.get("/healthz/workers")
    assert r.status_code == 200
    j = r.json()
    assert "total" in j and "healthy" in j and "workers" in j
    assert isinstance(j["workers"], list)


def test_health_workers_metrics_prometheus_format(client):
    r = client.get("/healthz/workers/metrics")
    assert r.status_code == 200
    body = r.text
    # Prometheus exposition format keywords
    assert "# HELP" in body
    assert "# TYPE" in body
    assert "paverbd_worker_up" in body
    assert "paverbd_worker_total" in body
    assert r.headers.get("content-type", "").startswith("text/plain")


def test_openapi_total_paths_count(openapi_schema):
    """Sanity: nº total de paths estable tras splits (esperamos ~1554)."""
    total = len(openapi_schema["paths"])
    assert total >= 1500, f"OpenAPI tiene solo {total} paths — algún router se perdió"
    assert total <= 1700, f"OpenAPI tiene {total} paths — explosión inesperada"


def test_gap7_compliance_registered(openapi_schema):
    """Validar fix de gap7 endpoint missing (hecho en sprint anterior)."""
    paths = openapi_schema["paths"].keys()
    gap7_paths = [p for p in paths if p.startswith("/api/gap7")]
    assert len(gap7_paths) > 0, "gap7_compliance no registrado en main.py"


def test_gap6_clustering_correct_prefix(openapi_schema):
    """Validar fix de gap6 prefix mismatch (debe estar bajo /api/gap6/, no /api/v1/gap6/)."""
    paths = openapi_schema["paths"].keys()
    gap6_under_api = [p for p in paths if p.startswith("/api/gap6")]
    gap6_under_v1 = [p for p in paths if p.startswith("/api/v1/gap6")]
    assert len(gap6_under_api) > 0, "gap6 no está bajo /api/gap6/"
    assert len(gap6_under_v1) == 0, f"gap6 sigue duplicado bajo /api/v1/gap6: {gap6_under_v1}"


def test_companies_mdm_registered(openapi_schema):
    paths = openapi_schema["paths"].keys()
    assert "/api/v1/companies" in paths, "Endpoint /api/v1/companies (MDM) no registrado"
    assert "/api/v1/departments" in paths, "Endpoint /api/v1/departments (MDM) no registrado"
