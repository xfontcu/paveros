"""Tests para POST /api/v1/ai/chat-nlrag — V468 pipeline NL→RAG completo.

Cobertura:
  1. Ollama responde con SQL SELECT inocuo → approved + ejecutado
  2. Ollama responde con DROP TABLE → rejected, sin resultados
  3. Pregunta sin tablas explícitas → schema_catalog general
  4. Pregunta con conversation_id → historial recuperado
  5. Ollama timeout → respuesta de error amigable (no 500)
  6. SQL sin bloque marcado → intento de extracción por regex
  7. execute_sql=False → approved pero sin resultados ejecutados
  8. Helpers: _extract_sql, _quick_forbidden_check, _compute_confidence
"""
from __future__ import annotations

import time
import uuid
from typing import Any, Dict, List, Optional
from unittest.mock import AsyncMock, MagicMock, patch

import pytest


# ── Helpers puro-Python (sin BD) ─────────────────────────────────────────────

from app.api.routes.ai.nlrag import (
    _compute_confidence,
    _extract_sql,
    _quick_forbidden_check,
)


class TestExtractSQL:
    def test_markdown_sql_block(self):
        text = "Aqui tienes:\n```sql\nSELECT * FROM engineering.dies\n```\nEso es todo."
        result = _extract_sql(text)
        assert result == "SELECT * FROM engineering.dies"

    def test_generic_code_block(self):
        text = "```\nSELECT id FROM master.machines WHERE status='active'\n```"
        result = _extract_sql(text)
        assert result is not None
        assert "SELECT" in result.upper()

    def test_inline_select_no_block(self):
        text = "La consulta sería: SELECT count(*) FROM engineering.dies"
        result = _extract_sql(text)
        assert result is not None
        assert "SELECT" in result.upper()

    def test_no_sql_returns_none(self):
        text = "No hay ninguna consulta aquí, solo texto descriptivo."
        result = _extract_sql(text)
        assert result is None

    def test_with_block(self):
        text = "```sql\nWITH cte AS (SELECT 1 AS n) SELECT * FROM cte\n```"
        result = _extract_sql(text)
        assert result is not None
        assert "WITH" in result.upper()


class TestQuickForbiddenCheck:
    def test_drop_table_detected(self):
        assert _quick_forbidden_check("DROP TABLE engineering.dies") is True

    def test_delete_detected(self):
        assert _quick_forbidden_check("DELETE FROM box00_adn.staff") is True

    def test_select_ok(self):
        assert _quick_forbidden_check("SELECT * FROM engineering.dies WHERE is_active=1") is False

    def test_with_select_ok(self):
        assert _quick_forbidden_check("WITH cte AS (SELECT 1) SELECT * FROM cte") is False

    def test_xp_cmdshell_detected(self):
        assert _quick_forbidden_check("EXEC xp_cmdshell 'dir'") is True

    def test_truncate_detected(self):
        assert _quick_forbidden_check("TRUNCATE TABLE ai.embeddings") is True

    def test_insert_detected(self):
        assert _quick_forbidden_check("INSERT INTO master.materials VALUES (1,2,3)") is True


class TestComputeConfidence:
    def test_approved_with_results(self):
        c = _compute_confidence("approved", has_results=True, sql="SELECT 1 FROM t")
        assert c == 1.0

    def test_approved_no_results(self):
        c = _compute_confidence("approved", has_results=False, sql="SELECT 1 FROM t")
        assert 0.8 <= c < 1.0

    def test_rejected(self):
        c = _compute_confidence("rejected", has_results=False, sql="DROP TABLE x")
        assert c == 0.10

    def test_no_sql(self):
        c = _compute_confidence("no_sql", has_results=False, sql=None)
        assert c < 0.5


# ── Tests endpoint con mocks ──────────────────────────────────────────────────

def _make_user(staff_id: str = "staff-001", company_id: str = "co-001") -> Dict:
    return {
        "staff_id": staff_id,
        "company_id": company_id,
        "full_name": "Test User",
        "security_level": 3,
        "role_name": "Tecnico",
    }


def _ollama_response(sql: str, explanation: str = "Resultado correcto.") -> Dict:
    """Simula respuesta Ollama con bloque SQL."""
    content = f"```sql\n{sql}\n```\n{explanation}"
    return {"message": {"content": content}}


class TestNLRAGEndpoint:
    """Tests del endpoint /chat-nlrag usando mocks de BD y Ollama."""

    # ── 1. SQL inocuo → approved + ejecutado ─────────────────────────────────
    @pytest.mark.asyncio
    async def test_innocent_sql_approved_and_executed(self):
        from fastapi.testclient import TestClient
        from app.api.routes.ai.nlrag import router as nlrag_router, NLRAGRequest

        innocent_sql = "SELECT TOP 10 die_number, status FROM engineering.dies WHERE is_active=1"

        with (
            patch("app.api.routes.ai.nlrag._get_system_prompt", return_value="sys prompt"),
            patch("app.api.routes.ai.nlrag._search_embeddings", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_schema_context", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_few_shots", return_value=[]),
            patch("app.api.routes.ai.nlrag._get_conv_history", return_value=[]),
            patch("app.api.routes.ai.nlrag._ensure_conversation", return_value="conv-001"),
            patch("app.api.routes.ai.nlrag._insert_message"),
            patch("app.api.routes.ai.nlrag._insert_nl_sql_audit", return_value="qid-001"),
            patch("app.api.routes.ai.nlrag._update_nl_sql_executed"),
            patch("app.api.routes.ai.nlrag._validate_sql_via_proc",
                  return_value={"verdict": "approved", "reason": "OK"}),
            patch("app.api.routes.ai.nlrag._execute_query_direct",
                  return_value={"success": True, "data": [{"die_number": "M-2395"}],
                                "row_count": 1, "execution_time_ms": 5, "error": None}),
            patch("httpx.AsyncClient") as mock_client_cls,
        ):
            mock_resp = MagicMock()
            mock_resp.raise_for_status = MagicMock()
            mock_resp.json.return_value = _ollama_response(innocent_sql)
            mock_client = AsyncMock()
            mock_client.__aenter__ = AsyncMock(return_value=mock_client)
            mock_client.__aexit__ = AsyncMock(return_value=False)
            mock_client.post = AsyncMock(return_value=mock_resp)
            mock_client_cls.return_value = mock_client

            req = NLRAGRequest(question="Dame los 10 primeros troqueles activos")
            from app.api.routes.ai.nlrag import ai_chat_nlrag

            # Simular current_user
            mock_request = MagicMock()
            mock_request.state = MagicMock()
            result = await ai_chat_nlrag.__wrapped__(
                mock_request, req, _make_user()
            )
            # El resultado es la respuesta Pydantic o dict
            if hasattr(result, "sql_validation"):
                assert result.sql_validation["verdict"] == "approved"
                assert result.results is not None
                assert len(result.results) == 1
            else:
                assert result["sql_validation"]["verdict"] == "approved"

    # ── 2. DROP TABLE → rejected ──────────────────────────────────────────────
    @pytest.mark.asyncio
    async def test_drop_table_rejected(self):
        from app.api.routes.ai.nlrag import NLRAGRequest, ai_chat_nlrag

        dangerous_sql = "DROP TABLE engineering.die_components"

        with (
            patch("app.api.routes.ai.nlrag._get_system_prompt", return_value="sys"),
            patch("app.api.routes.ai.nlrag._search_embeddings", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_schema_context", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_few_shots", return_value=[]),
            patch("app.api.routes.ai.nlrag._get_conv_history", return_value=[]),
            patch("app.api.routes.ai.nlrag._ensure_conversation", return_value="conv-002"),
            patch("app.api.routes.ai.nlrag._insert_message"),
            patch("app.api.routes.ai.nlrag._insert_nl_sql_audit", return_value=None),
            patch("app.api.routes.ai.nlrag._validate_sql_via_proc",
                  return_value={"verdict": "rejected",
                                "reason": "SQL contiene DROP TABLE"}),
            patch("app.api.routes.ai.nlrag._execute_query_direct") as mock_exec,
            patch("httpx.AsyncClient") as mock_client_cls,
        ):
            mock_resp = MagicMock()
            mock_resp.raise_for_status = MagicMock()
            mock_resp.json.return_value = _ollama_response(dangerous_sql, "Ejecuta esto")
            mock_client = AsyncMock()
            mock_client.__aenter__ = AsyncMock(return_value=mock_client)
            mock_client.__aexit__ = AsyncMock(return_value=False)
            mock_client.post = AsyncMock(return_value=mock_resp)
            mock_client_cls.return_value = mock_client

            req = NLRAGRequest(question="Borra la tabla de componentes")
            mock_request = MagicMock()
            result = await ai_chat_nlrag.__wrapped__(mock_request, req, _make_user())

            if hasattr(result, "sql_validation"):
                assert result.sql_validation["verdict"] == "rejected"
                assert result.results is None
                # sql_generated no se expone al usuario en rejected
                assert result.sql_generated is None
            else:
                assert result["sql_validation"]["verdict"] == "rejected"

            # execute_query_direct nunca debe llamarse
            mock_exec.assert_not_called()

    # ── 3. Sin tablas explícitas → schema_catalog general ────────────────────
    @pytest.mark.asyncio
    async def test_no_explicit_tables_loads_general_schema(self):
        from app.api.routes.ai.nlrag import _load_schema_context

        with patch("app.api.routes.ai.nlrag.db") as mock_db:
            mock_db.execute_query.return_value = [
                {"schema_name": "engineering", "table_name": "dies",
                 "column_name": "id", "data_type": "UNIQUEIDENTIFIER",
                 "description": "PK", "is_primary_key": True, "is_foreign_key": False}
            ]
            rows = _load_schema_context("¿Cuántos troqueles hay en total?", top_k=5)
            assert isinstance(rows, list)
            # Debe haber hecho al menos una query
            assert mock_db.execute_query.called

    # ── 4. conversation_id → historial recuperado ────────────────────────────
    @pytest.mark.asyncio
    async def test_conversation_id_loads_history(self):
        from app.api.routes.ai.nlrag import _get_conv_history

        conv_id = str(uuid.uuid4())
        fake_history = [
            {"role": "user", "content": "¿Cuántos troqueles hay?"},
            {"role": "assistant", "content": "Hay 42 troqueles activos."},
        ]

        with patch("app.api.routes.ai.nlrag.db") as mock_db:
            # BD devuelve ORDER BY created_at DESC → más reciente primero
            # _get_conv_history hace list(reversed(...)) → más antiguo primero
            mock_db.execute_query.return_value = list(reversed(fake_history))
            history = _get_conv_history(conv_id)
            assert len(history) == 2
            # Tras reversed: el más antiguo queda primero → "user" está en [0]
            assert history[0]["role"] == "user"
            assert history[-1]["role"] == "assistant"

    # ── 5. Ollama timeout → respuesta amigable ───────────────────────────────
    @pytest.mark.asyncio
    async def test_ollama_timeout_returns_friendly_message(self):
        import httpx
        from app.api.routes.ai.nlrag import NLRAGRequest, ai_chat_nlrag

        with (
            patch("app.api.routes.ai.nlrag._get_system_prompt", return_value="sys"),
            patch("app.api.routes.ai.nlrag._search_embeddings", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_schema_context", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_few_shots", return_value=[]),
            patch("app.api.routes.ai.nlrag._get_conv_history", return_value=[]),
            patch("app.api.routes.ai.nlrag._insert_nl_sql_audit", return_value=None),
            patch("httpx.AsyncClient") as mock_client_cls,
        ):
            mock_client = AsyncMock()
            mock_client.__aenter__ = AsyncMock(return_value=mock_client)
            mock_client.__aexit__ = AsyncMock(return_value=False)
            mock_client.post = AsyncMock(side_effect=httpx.TimeoutException("timeout"))
            mock_client_cls.return_value = mock_client

            req = NLRAGRequest(question="Dame todos los troqueles")
            mock_request = MagicMock()
            result = await ai_chat_nlrag.__wrapped__(mock_request, req, _make_user())

            if hasattr(result, "answer"):
                assert "no disponible" in result.answer.lower() or "inténtalo" in result.answer.lower()
                assert result.results is None
            else:
                assert "no disponible" in result["answer"].lower()

    # ── 6. SQL sin bloque markdown → extracción por regex ────────────────────
    def test_sql_extraction_no_markdown(self):
        text = "Puedes usar: SELECT die_number FROM engineering.dies WHERE status = 'active'"
        sql = _extract_sql(text)
        assert sql is not None
        assert "engineering.dies" in sql

    # ── 7. execute_sql=False → aprobado pero no ejecutado ────────────────────
    @pytest.mark.asyncio
    async def test_execute_sql_false_skips_execution(self):
        from app.api.routes.ai.nlrag import NLRAGRequest, ai_chat_nlrag

        innocent_sql = "SELECT COUNT(*) FROM engineering.dies"

        with (
            patch("app.api.routes.ai.nlrag._get_system_prompt", return_value="sys"),
            patch("app.api.routes.ai.nlrag._search_embeddings", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_schema_context", return_value=[]),
            patch("app.api.routes.ai.nlrag._load_few_shots", return_value=[]),
            patch("app.api.routes.ai.nlrag._get_conv_history", return_value=[]),
            patch("app.api.routes.ai.nlrag._ensure_conversation", return_value="conv-003"),
            patch("app.api.routes.ai.nlrag._insert_message"),
            patch("app.api.routes.ai.nlrag._insert_nl_sql_audit", return_value=None),
            patch("app.api.routes.ai.nlrag._validate_sql_via_proc",
                  return_value={"verdict": "approved", "reason": "OK"}),
            patch("app.api.routes.ai.nlrag._execute_query_direct") as mock_exec,
            patch("httpx.AsyncClient") as mock_client_cls,
        ):
            mock_resp = MagicMock()
            mock_resp.raise_for_status = MagicMock()
            mock_resp.json.return_value = _ollama_response(innocent_sql)
            mock_client = AsyncMock()
            mock_client.__aenter__ = AsyncMock(return_value=mock_client)
            mock_client.__aexit__ = AsyncMock(return_value=False)
            mock_client.post = AsyncMock(return_value=mock_resp)
            mock_client_cls.return_value = mock_client

            req = NLRAGRequest(question="¿Cuántos troqueles hay?", execute_sql=False)
            mock_request = MagicMock()
            result = await ai_chat_nlrag.__wrapped__(mock_request, req, _make_user())

            # _execute_query_direct NO debe llamarse
            mock_exec.assert_not_called()
            if hasattr(result, "results"):
                assert result.results is None  # no ejecutado

    # ── 8. few_shots: categoría troquel devuelve shots relevantes ─────────────
    def test_few_shots_troquel_category(self):
        from app.api.routes.ai.nlrag import _load_few_shots

        fake_shots = [
            {"category": "troquel", "user_input": "troqueles activos",
             "ideal_response": "SELECT * FROM engineering.dies WHERE status='active'",
             "context_tags": None},
        ]
        with patch("app.api.routes.ai.nlrag.db") as mock_db:
            mock_db.execute_query.return_value = fake_shots
            shots = _load_few_shots("¿Cuáles son los troqueles activos?", top_k=5)
            assert len(shots) == 1
            assert shots[0]["category"] == "troquel"
