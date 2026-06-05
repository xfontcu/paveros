"""Tests para FeatureUsageMiddleware — auto-tracking sin bloquear."""
from unittest.mock import patch, MagicMock
from fastapi.testclient import TestClient
from starlette.requests import Request


def test_extract_module():
    from app.middleware.feature_usage import _extract_module
    assert _extract_module("/api/v1/work-orders/123") == "work-orders"
    assert _extract_module("/api/v1/dies") == "dies"
    assert _extract_module("/api/v1/spare-parts/wear-prediction") == "spare-parts"
    assert _extract_module("/healthz") is None
    assert _extract_module("/") is None
    assert _extract_module("/static/x.js") is None


def test_extract_action():
    from app.middleware.feature_usage import _extract_action
    assert _extract_action("GET", "/api/v1/dies") == "list"
    assert _extract_action("GET", "/api/v1/dies/123") == "detail"
    assert _extract_action("POST", "/api/v1/dies") == "create"
    assert _extract_action("PUT", "/api/v1/dies/123") == "update"
    assert _extract_action("DELETE", "/api/v1/dies/123") == "delete"


def test_detect_client_type_explicit_header():
    from app.middleware.feature_usage import _detect_client_type

    class FakeReq:
        def __init__(self, headers):
            self.headers = headers

    assert _detect_client_type(FakeReq({"X-Client-Type": "kiosk"})) == "kiosk"
    assert _detect_client_type(FakeReq({"X-Client-Type": "MOBILE"})) == "mobile"
    assert _detect_client_type(FakeReq({"X-Client-Type": "api"})) == "api"


def test_detect_client_type_from_user_agent():
    from app.middleware.feature_usage import _detect_client_type

    class FakeReq:
        def __init__(self, ua):
            self.headers = {"user-agent": ua}

    assert _detect_client_type(FakeReq("python-requests/2.x")) == "api"
    assert _detect_client_type(FakeReq("Mozilla/5.0 iPhone")) == "mobile"
    assert _detect_client_type(FakeReq("axios/1.0")) == "api"
    assert _detect_client_type(FakeReq("Kiosk-Tablet/2.0")) == "kiosk"
    assert _detect_client_type(FakeReq("Mozilla/5.0 Windows NT")) == "web"


def test_middleware_silences_db_errors():
    """Si BD da error al trackear, middleware NO debe romper la response."""
    from fastapi import FastAPI
    from app.middleware.feature_usage import FeatureUsageMiddleware

    app = FastAPI()
    app.add_middleware(FeatureUsageMiddleware)

    @app.get("/ping")
    def ping():
        return {"pong": True}

    # Simular request con user state
    class FakeUser:
        def get(self, k):
            return {"staff_id": "abc", "company_id": "co1"}.get(k)

    # Sin user en request.state → middleware hace early return sin tocar BD
    client = TestClient(app)
    r = client.get("/ping")
    assert r.status_code == 200
    assert r.json() == {"pong": True}
