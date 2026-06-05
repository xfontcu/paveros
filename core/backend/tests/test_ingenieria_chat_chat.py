"""Tests para POST /api/v1/ingenieria-chat/chat (Sonnet-AA2 2026-06-03).

Cobertura:
  1. Auth + dept check: dept=Ingenieria OK.
  2. Dept != Ingenieria + L<5 -> 403.
  3. L5+ sovereign bypass aunque no sea Ingenieria.
  4. Safety OK + retrieval vacio -> respuesta directa.
  5. Safety OK + retrieval con sources -> respuesta cita fuentes.
  6. Safety unsafe -> 422.
  7. Ollama timeout -> respuesta con error embebido.
  8. Ollama connection refused -> 503.
  9. Schema validation: prompt vacio -> 422.
 10. top_k clamped a 1..20.

NO conecta a Ollama real ni BD real - todo mockeado.
"""
import os
os.environ.setdefault("WORKERS_ENABLED", "false")
os.environ.setdefault("MQTT_DISABLED", "true")

from typing import Any, Dict
from unittest.mock import AsyncMock, MagicMock, patch

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.api.dependencies import get_current_user, set_session_context_dept_aware
from app.services.ollama_client import (
    OllamaConnectionError,
    OllamaResult,
    OllamaTimeoutError,
)


# ── Fakes ───────────────────────────────────────────────────────────────────

def _fake_user(
    security_level: int = 2,
    department_code: str = "ingenieria",
    staff_id: str = "STAFF-ING-001",
    company_id: str = "co-001",
) -> Dict[str, Any]:
    return {
        "email": "ing@paver.es",
        "staff_id": staff_id,
        "company_id": company_id,
        "full_name": "Ingeniero Test",
        "employee_code": "ING01",
        "role_code": "ROL05",
        "role_name": "Ingeniero",
        "security_level": security_level,
        "permissions": [],
        "department_id": "dept-ing",
        "department_code": department_code,
        "department_name": "Ingenieria",
        "box_id": None,
        "box_code": None,
        "cupula_scope_id": None,
        "cupula_scope": None,
        "is_demo_data": False,
        "system_mode": "NORMAL",
    }


def _ollama_result(text: str = "Respuesta experta sobre troqueles", tokens: int = 80
                   ) -> OllamaResult:
    return OllamaResult(
        response=text,
        model="paverbd-experts:7b-v3.1",
        tokens_used=tokens,
        eval_count=tokens // 2,
        prompt_eval_count=tokens // 2,
        ms_total=150,
        done=True,
        raw={},
    )


def _safety_result(safe: bool = True) -> OllamaResult:
    return OllamaResult(
        response="safe" if safe else "unsafe",
        model="llama-guard3:8b",
        tokens_used=4,
        eval_count=2,
        prompt_eval_count=2,
        ms_total=10,
        done=True,
        raw={},
    )


# ── Fixtures ────────────────────────────────────────────────────────────────

@pytest.fixture(autouse=True)
def _reset_rate_limit_counters():
    """Reset path-based rate limit counters entre tests para evitar 429."""
    from app.middleware.rate_limit import _rate_counters
    _rate_counters.clear()
    yield
    _rate_counters.clear()


@pytest.fixture
def client_ing():
    """Usuario dept Ingenieria L2 (tipico)."""
    user = _fake_user(security_level=2, department_code="ingenieria")
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[set_session_context_dept_aware] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)
    app.dependency_overrides.pop(set_session_context_dept_aware, None)


@pytest.fixture
def client_calidad_l2():
    """Usuario dept Calidad L2 - NO debe acceder."""
    user = _fake_user(security_level=2, department_code="calidad")
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[set_session_context_dept_aware] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)
    app.dependency_overrides.pop(set_session_context_dept_aware, None)


@pytest.fixture
def client_l5_no_ing():
    """L5 sovereign cualquier dept - bypass dept check."""
    user = _fake_user(security_level=5, department_code="rrhh")
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[set_session_context_dept_aware] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)
    app.dependency_overrides.pop(set_session_context_dept_aware, None)


@pytest.fixture
def mock_db_safe():
    with patch("app.api.routes.ingenieria_chat.db") as mdb:
        mdb.execute_query = MagicMock(return_value=[])
        mdb.execute_scalar = MagicMock(return_value=None)
        mdb.execute_non_query = MagicMock(return_value=None)
        mdb.execute_insert_returning_id = MagicMock(return_value=2001)
        yield mdb


@pytest.fixture
def mock_sanitize():
    with patch("app.api.routes.ingenieria_chat.sanitize_prompt_multi_layer",
               side_effect=lambda txt, _uid="": txt):
        yield


@pytest.fixture
def mock_no_rag_retrieve():
    """Patch para que _rag_retrieve_sources devuelva [] sin tocar rag_pipeline."""
    with patch("app.api.routes.ingenieria_chat._rag_retrieve_sources",
               return_value=[]):
        yield


# ── Tests dept access ───────────────────────────────────────────────────────

class TestIngenieriaChatDeptAccess:

    def test_ingenieria_l2_can_access(
        self, client_ing, mock_db_safe, mock_sanitize, mock_no_rag_retrieve,
    ):
        with patch("app.api.routes.ingenieria_chat.get_ollama_client") as mclient:
            instance = MagicMock()
            instance.generate = AsyncMock(side_effect=[
                _safety_result(safe=True),
                _ollama_result("Para troquel M-2395 usa acero AISI D2"),
            ])
            mclient.return_value = instance

            resp = client_ing.post(
                "/api/v1/ingenieria-chat/chat",
                json={"prompt": "Que material uso para troquel M-2395?", "top_k": 4},
            )
        assert resp.status_code == 200, resp.text
        data = resp.json()
        assert "troquel" in data["response"].lower() or "AISI" in data["response"]
        assert data["model"] == "paverbd-experts:7b-v3.1"
        assert data["safety_verdict"] == "safe"
        assert isinstance(data["sources"], list)
        assert data["num_chunks"] == 0
        assert len(data["cosign_signature"]) == 64

    def test_calidad_l2_rejected(
        self, client_calidad_l2, mock_db_safe, mock_sanitize, mock_no_rag_retrieve,
    ):
        """Dept Calidad L2 sin L5+ -> 403."""
        with patch("app.api.routes.ingenieria_chat.get_ollama_client"):
            resp = client_calidad_l2.post(
                "/api/v1/ingenieria-chat/chat",
                json={"prompt": "test"},
            )
        assert resp.status_code == 403

    def test_l5_sovereign_bypass(
        self, client_l5_no_ing, mock_db_safe, mock_sanitize, mock_no_rag_retrieve,
    ):
        """L5 (sovereign) en cualquier dept puede acceder."""
        with patch("app.api.routes.ingenieria_chat.get_ollama_client") as mclient:
            instance = MagicMock()
            instance.generate = AsyncMock(side_effect=[
                _safety_result(safe=True),
                _ollama_result("Respuesta L5"),
            ])
            mclient.return_value = instance

            resp = client_l5_no_ing.post(
                "/api/v1/ingenieria-chat/chat",
                json={"prompt": "Pregunta cross-dept"},
            )
        assert resp.status_code == 200


class TestIngenieriaChatSafety:

    def test_unsafe_returns_422(
        self, client_ing, mock_db_safe, mock_sanitize, mock_no_rag_retrieve,
    ):
        with patch("app.api.routes.ingenieria_chat.get_ollama_client") as mclient:
            instance = MagicMock()
            instance.generate = AsyncMock(return_value=_safety_result(safe=False))
            mclient.return_value = instance

            resp = client_ing.post(
                "/api/v1/ingenieria-chat/chat",
                json={"prompt": "contenido peligroso"},
            )
        assert resp.status_code == 422
        detail = resp.json()["detail"]
        assert detail["error"] == "blocked_by_safety"


class TestIngenieriaChatOllamaErrors:

    def test_timeout_graceful(
        self, client_ing, mock_db_safe, mock_sanitize, mock_no_rag_retrieve,
    ):
        with patch("app.api.routes.ingenieria_chat.get_ollama_client") as mclient:
            instance = MagicMock()
            instance.generate = AsyncMock(side_effect=[
                _safety_result(safe=True),
                OllamaTimeoutError("timeout", timeout_s=60.0),
            ])
            mclient.return_value = instance

            resp = client_ing.post(
                "/api/v1/ingenieria-chat/chat",
                json={"prompt": "Pregunta normal"},
            )
        assert resp.status_code == 200
        assert "[Error:" in resp.json()["response"]

    def test_connection_refused_503(
        self, client_ing, mock_db_safe, mock_sanitize, mock_no_rag_retrieve,
    ):
        with patch("app.api.routes.ingenieria_chat.get_ollama_client") as mclient:
            instance = MagicMock()
            instance.generate = AsyncMock(side_effect=[
                _safety_result(safe=True),
                OllamaConnectionError("ollama down"),
            ])
            mclient.return_value = instance

            resp = client_ing.post(
                "/api/v1/ingenieria-chat/chat",
                json={"prompt": "test"},
            )
        assert resp.status_code == 503


class TestIngenieriaChatRAG:
    """Verifica que sources se incluyen cuando rag_pipeline retrieve devuelve chunks."""

    def test_rag_sources_in_response(
        self, client_ing, mock_db_safe, mock_sanitize,
    ):
        fake_sources = [
            {
                "source_path": "manual-mdct.md",
                "chunk_idx": 3,
                "similarity": 0.87,
                "content": "MDCT format spec...",
            },
            {
                "source_path": "ADR-042.md",
                "chunk_idx": 0,
                "similarity": 0.72,
                "content": "PATRON-6 degraded mode...",
            },
        ]
        with patch(
            "app.api.routes.ingenieria_chat._rag_retrieve_sources",
            return_value=fake_sources,
        ), patch(
            "app.api.routes.ingenieria_chat.get_ollama_client"
        ) as mclient:
            instance = MagicMock()
            instance.generate = AsyncMock(side_effect=[
                _safety_result(safe=True),
                _ollama_result("Segun [manual-mdct.md] el formato es..."),
            ])
            mclient.return_value = instance

            resp = client_ing.post(
                "/api/v1/ingenieria-chat/chat",
                json={"prompt": "Que dice el manual MDCT?", "top_k": 5},
            )
        assert resp.status_code == 200, resp.text
        data = resp.json()
        assert data["num_chunks"] == 2
        assert len(data["sources"]) == 2
        # Verificar que NO se expone 'content' (data ownership)
        for src in data["sources"]:
            assert "content" not in src
            assert "source_path" in src
            assert "similarity" in src


class TestIngenieriaChatSchema:

    def test_empty_prompt_rejected(self, client_ing, mock_db_safe, mock_sanitize):
        resp = client_ing.post(
            "/api/v1/ingenieria-chat/chat",
            json={"prompt": ""},
        )
        assert resp.status_code == 422

    def test_top_k_out_of_range(self, client_ing, mock_db_safe, mock_sanitize):
        resp = client_ing.post(
            "/api/v1/ingenieria-chat/chat",
            json={"prompt": "ok", "top_k": 50},  # max 20
        )
        assert resp.status_code == 422

    def test_top_k_zero_rejected(self, client_ing, mock_db_safe, mock_sanitize):
        resp = client_ing.post(
            "/api/v1/ingenieria-chat/chat",
            json={"prompt": "ok", "top_k": 0},
        )
        assert resp.status_code == 422
