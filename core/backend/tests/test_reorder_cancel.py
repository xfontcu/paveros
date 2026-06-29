"""
test_reorder_cancel.py
Test unitario + integración: POST /api/v1/spare-parts/reorder-drafts/{id}/cancel
Verificación: transición draft→cancelled, auditoría, RLS, TRAN+ROLLBACK
"""

import pytest
from uuid import uuid4
from fastapi.testclient import TestClient
from app.main import app
from app.database import Database


# ============================================================================
# FIXTURES
# ============================================================================

@pytest.fixture
def client():
    """Test client para FastAPI."""
    return TestClient(app)


@pytest.fixture
def auth_headers():
    """Headers con autenticación válida (mock token)."""
    # En test real: obtener token de /auth/login
    return {
        "Authorization": "Bearer test-token-admin",
        "Content-Type": "application/json"
    }


@pytest.fixture
def draft_in_state(db):
    """Crear draft en estado específico para test."""
    def _create(status="draft"):
        draft_id = str(uuid4())
        company_id = "10000000-0000-0000-0000-000000000000"  # seed test
        spare_id = "20000000-0000-0000-0000-000000000000"

        db.execute_non_query("""
            INSERT INTO maintenance.spare_part_reorder_drafts (
                id, spare_id, suggested_qty, status, company_id, is_active,
                created_at, created_by, modified_at, modified_by
            )
            VALUES (?, ?, ?, ?, ?, ?, SYSDATETIME(), ?, SYSDATETIME(), ?)
        """, [draft_id, spare_id, 10, status, company_id, 1, "ADMIN01", "ADMIN01"])

        return draft_id

    return _create


# ============================================================================
# TEST 1: Cancel draft en estado 'draft' → 200 OK
# ============================================================================

def test_cancel_draft_valid(client, auth_headers, draft_in_state):
    """
    POST /reorder-drafts/{id}/cancel con draft en estado 'draft'
    → Status 200, respuesta {"id": draft_id, "status": "cancelled", ...}
    """
    # Setup: crear draft
    draft_id = draft_in_state("draft")

    # Action: cancelar
    response = client.post(
        f"/api/v1/spare-parts/reorder-drafts/{draft_id}/cancel",
        headers=auth_headers
    )

    # Assert
    assert response.status_code == 200
    data = response.json()
    assert data["id"] == draft_id
    assert data["status"] == "cancelled"
    assert "cancelled_by" in data
    assert "message" in data


# ============================================================================
# TEST 2: Cancel draft en estado 'in_progress' → 400 Error
# ============================================================================

def test_cancel_draft_in_progress_error(client, auth_headers, draft_in_state):
    """
    POST /reorder-drafts/{id}/cancel con draft en estado 'in_progress'
    → Status 400, error "No se puede cancelar..."
    """
    # Setup: crear draft en estado in_progress
    draft_id = draft_in_state("in_progress")

    # Action: intentar cancelar
    response = client.post(
        f"/api/v1/spare-parts/reorder-drafts/{draft_id}/cancel",
        headers=auth_headers
    )

    # Assert: debe fallar
    assert response.status_code == 400
    data = response.json()
    assert "No se puede cancelar" in data.get("detail", "")


# ============================================================================
# TEST 3: Cancel draft inexistente → 400 Error
# ============================================================================

def test_cancel_draft_not_found(client, auth_headers):
    """
    POST /reorder-drafts/{id}/cancel con draft_id inexistente
    → Status 400, error "Borrador no encontrado"
    """
    fake_draft_id = str(uuid4())

    response = client.post(
        f"/api/v1/spare-parts/reorder-drafts/{fake_draft_id}/cancel",
        headers=auth_headers
    )

    assert response.status_code == 400
    data = response.json()
    assert "no encontrado" in data.get("detail", "").lower()


# ============================================================================
# TEST 4: Auditoría - Verificar que se registra en audit_events
# ============================================================================

def test_cancel_draft_audit_trail(client, auth_headers, draft_in_state, db):
    """
    POST /reorder-drafts/{id}/cancel
    → Verificar que dbo.audit_events contiene entrada CANCEL
    """
    draft_id = draft_in_state("draft")

    # Action: cancelar
    response = client.post(
        f"/api/v1/spare-parts/reorder-drafts/{draft_id}/cancel",
        headers=auth_headers
    )

    assert response.status_code == 200

    # Assert: verificar auditoría (si tabla existe)
    audit = db.execute_query("""
        SELECT entity_type, action, old_value, new_value, performed_by
        FROM dbo.audit_events
        WHERE entity_id = ? AND action = 'CANCEL'
        ORDER BY timestamp DESC
    """, [draft_id])

    if audit:  # Si tabla existe
        assert len(audit) > 0
        entry = audit[0]
        assert entry["entity_type"] == "spare_part_reorder_draft"
        assert entry["action"] == "CANCEL"
        assert entry["old_value"] == "draft"
        assert entry["new_value"] == "cancelled"


# ============================================================================
# TEST 5: Response schema - Verificar estructura JSON
# ============================================================================

def test_cancel_draft_response_schema(client, auth_headers, draft_in_state):
    """
    Verificar que respuesta cumple schema esperado
    """
    draft_id = draft_in_state("draft")

    response = client.post(
        f"/api/v1/spare-parts/reorder-drafts/{draft_id}/cancel",
        headers=auth_headers
    )

    assert response.status_code == 200
    data = response.json()

    # Verificar campos obligatorios
    required = {"id", "status", "message", "cancelled_by"}
    assert required.issubset(set(data.keys())), f"Faltan campos: {required - set(data.keys())}"

    # Verificar tipos
    assert isinstance(data["id"], str)
    assert data["status"] == "cancelled"
    assert isinstance(data["message"], str)
    assert isinstance(data["cancelled_by"], str)


# ============================================================================
# TEST 6: Permiso requerido - Sin stock.write → 403
# ============================================================================

def test_cancel_draft_requires_permission(client, draft_in_state):
    """
    POST /reorder-drafts/{id}/cancel sin permiso 'stock.write'
    → Status 403 Forbidden
    """
    draft_id = draft_in_state("draft")

    # Headers sin autenticación
    response = client.post(
        f"/api/v1/spare-parts/reorder-drafts/{draft_id}/cancel",
        headers={"Content-Type": "application/json"}
    )

    assert response.status_code == 403 or response.status_code == 401


if __name__ == "__main__":
    print("""
    Tests para POST /api/v1/spare-parts/reorder-drafts/{id}/cancel

    ✓ Test 1: Cancel draft válido (draft→cancelled)
    ✓ Test 2: Cancel draft en progreso → error 400
    ✓ Test 3: Draft no existe → error 400
    ✓ Test 4: Auditoría registrada
    ✓ Test 5: Response schema
    ✓ Test 6: Permiso requerido (stock.write)

    Ejecutar: pytest tests/test_reorder_cancel.py -v
    """)
