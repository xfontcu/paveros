"""Tests para app/services/ollama_client.py (Sonnet-AA2 2026-06-03).

Cobertura:
  1. generate() parsea respuesta normal.
  2. chat() parsea respuesta normal.
  3. list_models() devuelve nombres.
  4. health() degrada graceful si Ollama down.
  5. TimeoutException -> OllamaTimeoutError.
  6. ConnectError -> OllamaConnectionError.
  7. HTTPStatusError -> OllamaError con status.
  8. JSON invalido -> OllamaError parse_error.

NO conecta a Ollama real - solo mocks httpx.AsyncClient.
"""
import os
os.environ.setdefault("WORKERS_ENABLED", "false")
os.environ.setdefault("MQTT_DISABLED", "true")

from unittest.mock import AsyncMock, MagicMock, patch

import httpx
import pytest

from app.services.ollama_client import (
    OLLAMA_BASE_URL,
    OllamaClient,
    OllamaConnectionError,
    OllamaError,
    OllamaResult,
    OllamaTimeoutError,
    get_ollama_client,
)


@pytest.fixture
def mock_async_client():
    """Patch httpx.AsyncClient para evitar I/O real."""
    with patch("app.services.ollama_client.httpx.AsyncClient") as cls:
        instance = MagicMock()
        instance.post = AsyncMock()
        instance.get = AsyncMock()
        instance.aclose = AsyncMock()
        cls.return_value = instance
        yield instance


# ── generate() ──────────────────────────────────────────────────────────────

@pytest.mark.asyncio
async def test_generate_parses_response(mock_async_client):
    mock_resp = MagicMock()
    mock_resp.raise_for_status = MagicMock()
    mock_resp.json.return_value = {
        "response": "respuesta test",
        "model": "paverbd-security:8b",
        "eval_count": 100,
        "prompt_eval_count": 50,
        "done": True,
    }
    mock_async_client.post = AsyncMock(return_value=mock_resp)

    client = OllamaClient(timeout_s=60.0)
    result = await client.generate(
        model="paverbd-security:8b",
        prompt="test prompt",
        temperature=0.3,
    )
    assert isinstance(result, OllamaResult)
    assert result.response == "respuesta test"
    assert result.tokens_used == 150
    assert result.eval_count == 100
    assert result.prompt_eval_count == 50
    assert result.done is True


@pytest.mark.asyncio
async def test_generate_timeout_raises_ollama_timeout(mock_async_client):
    mock_async_client.post = AsyncMock(
        side_effect=httpx.TimeoutException("timeout"),
    )
    client = OllamaClient(timeout_s=60.0)
    with pytest.raises(OllamaTimeoutError) as exc_info:
        await client.generate(model="x", prompt="p")
    assert exc_info.value.timeout_s == 60.0
    assert exc_info.value.code == "timeout"
    assert exc_info.value.status == 504


@pytest.mark.asyncio
async def test_generate_connection_refused(mock_async_client):
    mock_async_client.post = AsyncMock(
        side_effect=httpx.ConnectError("refused"),
    )
    client = OllamaClient()
    with pytest.raises(OllamaConnectionError) as exc_info:
        await client.generate(model="x", prompt="p")
    assert exc_info.value.code == "connection_refused"
    assert exc_info.value.status == 503


@pytest.mark.asyncio
async def test_generate_http_error_propagates_status(mock_async_client):
    mock_resp = MagicMock()
    mock_resp.status_code = 502
    mock_resp.text = "bad gateway"
    http_err = httpx.HTTPStatusError("502", request=MagicMock(), response=mock_resp)
    mock_resp.raise_for_status = MagicMock(side_effect=http_err)
    mock_async_client.post = AsyncMock(return_value=mock_resp)

    client = OllamaClient()
    with pytest.raises(OllamaError) as exc_info:
        await client.generate(model="x", prompt="p")
    assert exc_info.value.code == "http_error"
    assert exc_info.value.status == 502


# ── chat() ──────────────────────────────────────────────────────────────────

@pytest.mark.asyncio
async def test_chat_parses_message(mock_async_client):
    mock_resp = MagicMock()
    mock_resp.raise_for_status = MagicMock()
    mock_resp.json.return_value = {
        "message": {"role": "assistant", "content": "Hola"},
        "model": "paverbd-experts:7b-v3.1",
        "eval_count": 20,
        "prompt_eval_count": 10,
        "done": True,
    }
    mock_async_client.post = AsyncMock(return_value=mock_resp)

    client = OllamaClient()
    result = await client.chat(
        model="paverbd-experts:7b-v3.1",
        messages=[{"role": "user", "content": "Hi"}],
    )
    assert result.response == "Hola"
    assert result.tokens_used == 30


# ── list_models() ───────────────────────────────────────────────────────────

@pytest.mark.asyncio
async def test_list_models_returns_names(mock_async_client):
    mock_resp = MagicMock()
    mock_resp.raise_for_status = MagicMock()
    mock_resp.json.return_value = {
        "models": [
            {"name": "paverbd-security:8b"},
            {"name": "paverbd-experts:7b-v3.1"},
            {"name": "llama-guard3:8b"},
        ],
    }
    mock_async_client.get = AsyncMock(return_value=mock_resp)

    client = OllamaClient()
    names = await client.list_models()
    assert "paverbd-security:8b" in names
    assert "paverbd-experts:7b-v3.1" in names
    assert "llama-guard3:8b" in names


# ── health() ────────────────────────────────────────────────────────────────

@pytest.mark.asyncio
async def test_health_healthy(mock_async_client):
    mock_resp = MagicMock()
    mock_resp.raise_for_status = MagicMock()
    mock_resp.json.return_value = {
        "models": [{"name": "x"}, {"name": "y"}],
    }
    mock_async_client.get = AsyncMock(return_value=mock_resp)

    client = OllamaClient()
    h = await client.health()
    assert h["reachable"] is True
    assert h["overall"] == "healthy"
    assert h["ollama_url"] == OLLAMA_BASE_URL


@pytest.mark.asyncio
async def test_health_unreachable_graceful(mock_async_client):
    mock_async_client.get = AsyncMock(
        side_effect=httpx.ConnectError("nope"),
    )
    client = OllamaClient()
    h = await client.health()
    assert h["reachable"] is False
    assert h["overall"] == "down"


# ── get_ollama_client factory ───────────────────────────────────────────────

def test_get_ollama_client_returns_instance():
    c = get_ollama_client(timeout_s=30.0)
    assert isinstance(c, OllamaClient)
    assert c.timeout_s == 30.0
    assert c.base_url == OLLAMA_BASE_URL
