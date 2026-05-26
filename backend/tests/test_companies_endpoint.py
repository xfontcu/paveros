"""Tests para /api/v1/companies y /api/v1/departments (MDM-backed).
Mockea la BD para no requerir SQL Server vivo."""
from unittest.mock import patch, MagicMock
import pytest


def _mock_user(security_level=5, company_id="00000000-0000-0000-0000-000000000001"):
    return {
        "email": "test@paver.es",
        "staff_id": "11111111-1111-1111-1111-111111111111",
        "company_id": company_id,
        "full_name": "Test User",
        "nickname": "test",
        "role_code": "ROL01",
        "role_name": "Test Role",
        "security_level": security_level,
        "permissions": ["dome.admin"],
        "department_id": None,
        "department_code": None,
        "department_name": None,
        "box_id": None,
        "box_code": None,
        "cupula_scope_id": None,
        "cupula_scope": None,
    }


@pytest.fixture
def authed_client():
    """TestClient con get_current_user mockeado a usuario L5."""
    from fastapi.testclient import TestClient
    from app.main import app
    from app.api.dependencies import get_current_user

    app.dependency_overrides[get_current_user] = lambda: _mock_user()
    client = TestClient(app)
    yield client
    app.dependency_overrides.clear()


def test_companies_requires_auth():
    """Sin autenticación, /companies devuelve 401/403."""
    from fastapi.testclient import TestClient
    from app.main import app
    # Sin override → get_current_user real → 401/403 por falta de token
    client = TestClient(app)
    r = client.get("/api/v1/companies")
    assert r.status_code in (401, 403)


def test_departments_requires_auth():
    from fastapi.testclient import TestClient
    from app.main import app
    client = TestClient(app)
    r = client.get("/api/v1/departments")
    assert r.status_code in (401, 403)


def test_companies_returns_list_shape(authed_client):
    """El endpoint mapea filas de mdm.v_companies_active al shape esperado por el frontend."""
    with patch("app.api.routes.companies.Database") as mock_db:
        instance = MagicMock()
        instance.execute_query.return_value = [
            {
                "id": "GRUPO-UUID-1",
                "name": "Grupo Páver",
                "tax_id": "B12345678",
                "is_headquarters": True,
                "tier": "GROUP",
            },
            {
                "id": "PAVER-UUID-2",
                "name": "Páver",
                "tax_id": "B22345678",
                "is_headquarters": False,
                "tier": "OPERATIVE",
            },
        ]
        mock_db.return_value = instance

        r = authed_client.get("/api/v1/companies")
        assert r.status_code == 200, r.text
        data = r.json()
        assert isinstance(data, list)
        assert len(data) == 2
        first = data[0]
        for required in ("id", "code", "name", "short_name", "tax_id", "is_headquarters", "tier"):
            assert required in first, f"Falta campo {required} en respuesta /companies"
        assert first["id"] == "GRUPO-UUID-1"
        assert first["is_headquarters"] is True


def test_departments_maps_columns(authed_client):
    with patch("app.api.routes.companies.Database") as mock_db:
        instance = MagicMock()
        instance.execute_query.return_value = [
            {
                "id": "DEPT-1",
                "code": "DEPT-PROD",
                "name": "Producción",
                "company_id": "PAVER-UUID-2",
                "is_active": True,
            },
        ]
        mock_db.return_value = instance

        r = authed_client.get("/api/v1/departments")
        assert r.status_code == 200, r.text
        data = r.json()
        assert isinstance(data, list)
        assert len(data) == 1
        assert data[0]["code"] == "DEPT-PROD"
        assert data[0]["company_id"] == "PAVER-UUID-2"
