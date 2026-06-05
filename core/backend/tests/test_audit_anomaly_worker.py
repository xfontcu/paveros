"""
Tests unitarios para audit_anomaly_worker.py (sin Ollama real, sin BD real).

Cobertura:
  1. _parse_llm_response — JSON válido, JSON malformado, fallback seguro
  2. _build_prompt — campos incluidos en el prompt generado
  3. _call_ollama_generate — mock HTTP, campo 'response' devuelto
  4. _process_single_anomaly — mock BD + Ollama, UPDATE invocado en éxito
  5. Flujo error — timeout Ollama → _mark_anomaly_llm_error tras N reintentos
  6. audit_anomaly_worker_loop — ciclo único con fetch mock, verifica refinadas
  7. Loop desactivado — AUDIT_ANOMALY_WORKER_ENABLED=False retorna inmediatamente

Diseño:
  - unittest.mock para httpx y funciones de BD.
  - No requiere SQL Server. No requiere Ollama.
  - IsolatedAsyncioTestCase para tests async.

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_audit_anomaly_worker.py -v
"""

from __future__ import annotations

import asyncio
import json
import unittest
from unittest.mock import AsyncMock, MagicMock, patch

import pytest

from app.workers.audit_anomaly_worker import (
    AUDIT_ANOMALY_MAX_RETRIES,
    AUDIT_ANOMALY_MODEL,
    _SCORE_LLM_ERROR,
    _VALID_SEVERITIES,
    _VALID_VERDICTS,
    _build_prompt,
    _call_ollama_generate,
    _parse_llm_response,
    _process_single_anomaly,
    audit_anomaly_worker_loop,
)


# ── Helpers ──────────────────────────────────────────────────────────────────

def _make_anomaly(
    anomaly_id: int = 1,
    anomaly_type: str = "high_velocity",
    severity: str = "high",
    context_json: str = '{"user_id": 5, "events_per_minute": 120}',
) -> dict:
    return {
        "id": anomaly_id,
        "audit_event_id": 1000 + anomaly_id,
        "anomaly_type": anomaly_type,
        "severity": severity,
        "score": None,
        "reason": "Rule: high_velocity > 100 events/min",
        "detected_at": "2026-05-24T10:00:00Z",
        "context_json": context_json,
    }


def _make_llm_json_response(
    score: int = 25,
    severity: str = "low",
    verdict: str = "false_positive",
    suggested_action: str = "Monitorear pero no bloquear",
    reasoning: str = "Patrón normal de carga masiva en turno de mantenimiento.",
) -> str:
    return json.dumps({
        "score": score,
        "severity": severity,
        "verdict": verdict,
        "suggested_action": suggested_action,
        "reasoning": reasoning,
    })


# ════════════════════════════════════════════════════════════════════════════
# 1. Tests _parse_llm_response
# ════════════════════════════════════════════════════════════════════════════

class TestParseLlmResponse(unittest.TestCase):
    """Verifica el parseo de respuesta LLM con casos normales y degradados."""

    def test_valid_json_parsed_correctly(self):
        raw = _make_llm_json_response(score=75, severity="high", verdict="threat_real")
        result = _parse_llm_response(raw, anomaly_id=1)

        self.assertEqual(result["score"], 75)
        self.assertEqual(result["severity"], "high")
        self.assertEqual(result["verdict"], "threat_real")
        self.assertIn("suggested_action", result)
        self.assertIn("reasoning", result)

    def test_score_clamped_to_0_100(self):
        """Score fuera de rango debe clamparse."""
        raw = json.dumps({"score": 150, "severity": "critical", "verdict": "threat_real",
                          "suggested_action": "test", "reasoning": "test"})
        result = _parse_llm_response(raw, anomaly_id=2)
        self.assertEqual(result["score"], 100)

        raw_neg = json.dumps({"score": -50, "severity": "low", "verdict": "false_positive",
                              "suggested_action": "test", "reasoning": "test"})
        result_neg = _parse_llm_response(raw_neg, anomaly_id=2)
        self.assertEqual(result_neg["score"], 0)

    def test_invalid_severity_falls_back_to_medium(self):
        raw = json.dumps({"score": 50, "severity": "extreme", "verdict": "uncertain",
                          "suggested_action": "test", "reasoning": "test"})
        result = _parse_llm_response(raw, anomaly_id=3)
        self.assertEqual(result["severity"], "medium")
        self.assertIn(result["severity"], _VALID_SEVERITIES)

    def test_invalid_verdict_falls_back_to_uncertain(self):
        raw = json.dumps({"score": 50, "severity": "medium", "verdict": "definitely_evil",
                          "suggested_action": "test", "reasoning": "test"})
        result = _parse_llm_response(raw, anomaly_id=4)
        self.assertEqual(result["verdict"], "uncertain")
        self.assertIn(result["verdict"], _VALID_VERDICTS)

    def test_malformed_json_returns_fallback(self):
        """JSON inválido → fallback con score=50, severity='medium'."""
        raw = "Esto no es JSON válido { foo bar }"
        result = _parse_llm_response(raw, anomaly_id=5)
        self.assertEqual(result["score"], 50)
        self.assertEqual(result["severity"], "medium")
        self.assertEqual(result["verdict"], "uncertain")

    def test_json_embedded_in_text_extracted(self):
        """JSON dentro de texto libre debe extraerse."""
        raw = 'Aquí está mi análisis: {"score": 80, "severity": "high", "verdict": "threat_real", "suggested_action": "Bloquear", "reasoning": "Acceso fuera de horas."} Fin.'
        result = _parse_llm_response(raw, anomaly_id=6)
        self.assertEqual(result["score"], 80)
        self.assertEqual(result["verdict"], "threat_real")

    def test_empty_response_returns_fallback(self):
        result = _parse_llm_response("", anomaly_id=7)
        self.assertEqual(result["score"], 50)
        self.assertEqual(result["severity"], "medium")

    def test_all_valid_severities_accepted(self):
        for sev in _VALID_SEVERITIES:
            raw = json.dumps({"score": 50, "severity": sev, "verdict": "uncertain",
                              "suggested_action": "test", "reasoning": "test"})
            result = _parse_llm_response(raw, anomaly_id=99)
            self.assertEqual(result["severity"], sev)

    def test_all_valid_verdicts_accepted(self):
        for verdict in _VALID_VERDICTS:
            raw = json.dumps({"score": 50, "severity": "medium", "verdict": verdict,
                              "suggested_action": "test", "reasoning": "test"})
            result = _parse_llm_response(raw, anomaly_id=99)
            self.assertEqual(result["verdict"], verdict)

    def test_score_as_float_string_converted(self):
        """Score como float debe convertirse a int."""
        raw = json.dumps({"score": 67.8, "severity": "medium", "verdict": "uncertain",
                          "suggested_action": "test", "reasoning": "test"})
        result = _parse_llm_response(raw, anomaly_id=10)
        self.assertEqual(result["score"], 67)
        self.assertIsInstance(result["score"], int)

    def test_reasoning_truncated_at_1000_chars(self):
        long_reasoning = "x" * 2000
        raw = json.dumps({"score": 50, "severity": "medium", "verdict": "uncertain",
                          "suggested_action": "test", "reasoning": long_reasoning})
        result = _parse_llm_response(raw, anomaly_id=11)
        self.assertLessEqual(len(result["reasoning"]), 1000)

    def test_suggested_action_truncated_at_500_chars(self):
        long_action = "y" * 1000
        raw = json.dumps({"score": 50, "severity": "medium", "verdict": "uncertain",
                          "suggested_action": long_action, "reasoning": "test"})
        result = _parse_llm_response(raw, anomaly_id=12)
        self.assertLessEqual(len(result["suggested_action"]), 500)


# ════════════════════════════════════════════════════════════════════════════
# 2. Tests _build_prompt
# ════════════════════════════════════════════════════════════════════════════

class TestBuildPrompt(unittest.TestCase):
    """Verifica que el prompt incluye los campos clave de la anomalía."""

    def test_prompt_contains_anomaly_type(self):
        anomaly = _make_anomaly(anomaly_type="login_off_hours")
        prompt = _build_prompt(anomaly)
        self.assertIn("login_off_hours", prompt)

    def test_prompt_contains_severity(self):
        anomaly = _make_anomaly(severity="critical")
        prompt = _build_prompt(anomaly)
        self.assertIn("critical", prompt)

    def test_prompt_contains_context(self):
        ctx = '{"user_id": 42, "ip": "10.0.0.1"}'
        anomaly = _make_anomaly(context_json=ctx)
        prompt = _build_prompt(anomaly)
        self.assertIn("user_id", prompt)

    def test_prompt_long_context_truncated(self):
        """Contexto muy largo debe truncarse a 2000 chars."""
        ctx = "x" * 5000
        anomaly = _make_anomaly(context_json=ctx)
        prompt = _build_prompt(anomaly)
        # El prompt completo puede ser largo pero context fue truncado
        self.assertIn("truncado", prompt)

    def test_prompt_contains_json_template(self):
        """El prompt debe incluir la instrucción de responder con JSON."""
        anomaly = _make_anomaly()
        prompt = _build_prompt(anomaly)
        self.assertIn("score", prompt)
        self.assertIn("severity", prompt)
        self.assertIn("verdict", prompt)


# ════════════════════════════════════════════════════════════════════════════
# 3. Tests _call_ollama_generate (mock HTTP)
# ════════════════════════════════════════════════════════════════════════════

class TestCallOllamaGenerate(unittest.TestCase):
    """Verifica que _call_ollama_generate parsea la respuesta Ollama."""

    @patch("app.workers.audit_anomaly_worker.httpx.Client")
    def test_returns_response_text(self, mock_client_cls):
        expected_text = _make_llm_json_response()
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {"response": expected_text, "done": True}
        mock_resp.raise_for_status = MagicMock()

        mock_client = MagicMock()
        mock_client.__enter__ = MagicMock(return_value=mock_client)
        mock_client.__exit__ = MagicMock(return_value=False)
        mock_client.post.return_value = mock_resp
        mock_client_cls.return_value = mock_client

        result = _call_ollama_generate("prompt de prueba", AUDIT_ANOMALY_MODEL)
        self.assertEqual(result, expected_text)

    @patch("app.workers.audit_anomaly_worker.httpx.Client")
    def test_raises_on_missing_response_field(self, mock_client_cls):
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {"error": "model not found"}
        mock_resp.raise_for_status = MagicMock()

        mock_client = MagicMock()
        mock_client.__enter__ = MagicMock(return_value=mock_client)
        mock_client.__exit__ = MagicMock(return_value=False)
        mock_client.post.return_value = mock_resp
        mock_client_cls.return_value = mock_client

        with self.assertRaises(ValueError):
            _call_ollama_generate("prompt", AUDIT_ANOMALY_MODEL)

    @patch("app.workers.audit_anomaly_worker.httpx.Client")
    def test_raises_on_empty_response(self, mock_client_cls):
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {"response": ""}
        mock_resp.raise_for_status = MagicMock()

        mock_client = MagicMock()
        mock_client.__enter__ = MagicMock(return_value=mock_client)
        mock_client.__exit__ = MagicMock(return_value=False)
        mock_client.post.return_value = mock_resp
        mock_client_cls.return_value = mock_client

        with self.assertRaises(ValueError):
            _call_ollama_generate("prompt", AUDIT_ANOMALY_MODEL)


# ════════════════════════════════════════════════════════════════════════════
# 4. Tests _process_single_anomaly — UPDATE invocado en éxito
# ════════════════════════════════════════════════════════════════════════════

class TestProcessSingleAnomalySuccess(unittest.IsolatedAsyncioTestCase):
    """Verifica que _process_single_anomaly llama _update_anomaly_llm en éxito."""

    async def test_calls_update_on_success(self):
        anomaly = _make_anomaly(anomaly_id=10, anomaly_type="high_velocity")
        llm_response = _make_llm_json_response(score=30, severity="low", verdict="false_positive")

        with patch(
            "app.workers.audit_anomaly_worker._call_ollama_generate",
            return_value=llm_response,
        ):
            with patch(
                "app.workers.audit_anomaly_worker._update_anomaly_llm"
            ) as mock_update:
                ok = await _process_single_anomaly(anomaly)

        self.assertTrue(ok)
        mock_update.assert_called_once()
        call_kwargs = mock_update.call_args[0]
        # anomaly_id correcto
        self.assertEqual(call_kwargs[0], 10)
        # score correcto
        self.assertEqual(call_kwargs[1], 30)
        # severity correcta
        self.assertEqual(call_kwargs[2], "low")
        # verdict correcto
        self.assertEqual(call_kwargs[3], "false_positive")

    async def test_no_mark_error_on_success(self):
        anomaly = _make_anomaly(anomaly_id=11)
        llm_response = _make_llm_json_response(score=85, severity="high", verdict="threat_real")

        with patch(
            "app.workers.audit_anomaly_worker._call_ollama_generate",
            return_value=llm_response,
        ):
            with patch("app.workers.audit_anomaly_worker._update_anomaly_llm"):
                with patch(
                    "app.workers.audit_anomaly_worker._mark_anomaly_llm_error"
                ) as mock_err:
                    ok = await _process_single_anomaly(anomaly)

        self.assertTrue(ok)
        mock_err.assert_not_called()

    async def test_reason_extended_with_llm_suffix(self):
        """El reason original debe preservarse y extenderse con '| LLM:'."""
        anomaly = _make_anomaly(anomaly_id=12)
        anomaly["reason"] = "Rule: original_rule_based_reason"
        llm_response = _make_llm_json_response(
            verdict="false_positive",
            reasoning="Actividad de carga masiva nocturna normal."
        )

        captured_reason = {}

        def capture_update(anomaly_id, score, severity, verdict, suggested_action, reasoning, original_reason):
            captured_reason["original"] = original_reason
            captured_reason["reasoning"] = reasoning

        with patch(
            "app.workers.audit_anomaly_worker._call_ollama_generate",
            return_value=llm_response,
        ):
            with patch(
                "app.workers.audit_anomaly_worker._update_anomaly_llm",
                side_effect=capture_update,
            ):
                await _process_single_anomaly(anomaly)

        self.assertEqual(captured_reason["original"], "Rule: original_rule_based_reason")
        self.assertIn("normal", captured_reason["reasoning"])


# ════════════════════════════════════════════════════════════════════════════
# 5. Tests flujo error — timeout → _mark_anomaly_llm_error
# ════════════════════════════════════════════════════════════════════════════

class TestProcessSingleAnomalyFailed(unittest.IsolatedAsyncioTestCase):
    """Verifica que tras agotar reintentos se llama _mark_anomaly_llm_error."""

    async def test_calls_mark_error_on_timeout(self):
        import httpx as _httpx

        anomaly = _make_anomaly(anomaly_id=20)

        with patch(
            "app.workers.audit_anomaly_worker._call_ollama_generate",
            side_effect=_httpx.TimeoutException("connection timeout"),
        ):
            with patch(
                "app.workers.audit_anomaly_worker._mark_anomaly_llm_error"
            ) as mock_err:
                with patch("asyncio.sleep", new_callable=AsyncMock):
                    ok = await _process_single_anomaly(anomaly)

        self.assertFalse(ok)
        mock_err.assert_called_once()
        call_args = mock_err.call_args[0]
        self.assertEqual(call_args[0], 20)  # anomaly_id correcto
        # Mensaje de error menciona número de reintentos agotados
        error_msg: str = call_args[1]
        self.assertIn(str(AUDIT_ANOMALY_MAX_RETRIES), error_msg)

    async def test_calls_mark_error_on_http_error(self):
        import httpx as _httpx

        anomaly = _make_anomaly(anomaly_id=21)
        mock_response = MagicMock()
        mock_response.status_code = 503
        mock_response.text = "Service Unavailable"
        http_error = _httpx.HTTPStatusError(
            "503", request=MagicMock(), response=mock_response
        )

        with patch(
            "app.workers.audit_anomaly_worker._call_ollama_generate",
            side_effect=http_error,
        ):
            with patch(
                "app.workers.audit_anomaly_worker._mark_anomaly_llm_error"
            ) as mock_err:
                with patch("asyncio.sleep", new_callable=AsyncMock):
                    ok = await _process_single_anomaly(anomaly)

        self.assertFalse(ok)
        mock_err.assert_called_once()

    async def test_score_llm_error_constant_is_minus_1(self):
        """_SCORE_LLM_ERROR debe ser -1 para diferenciarlo de scores válidos."""
        self.assertEqual(_SCORE_LLM_ERROR, -1)

    async def test_no_update_on_failure(self):
        """Si falla Ollama, _update_anomaly_llm NO debe llamarse."""
        import httpx as _httpx

        anomaly = _make_anomaly(anomaly_id=22)

        with patch(
            "app.workers.audit_anomaly_worker._call_ollama_generate",
            side_effect=_httpx.TimeoutException("timeout"),
        ):
            with patch("app.workers.audit_anomaly_worker._mark_anomaly_llm_error"):
                with patch(
                    "app.workers.audit_anomaly_worker._update_anomaly_llm"
                ) as mock_update:
                    with patch("asyncio.sleep", new_callable=AsyncMock):
                        await _process_single_anomaly(anomaly)

        mock_update.assert_not_called()


# ════════════════════════════════════════════════════════════════════════════
# 6. Tests audit_anomaly_worker_loop — ciclo único mock
# ════════════════════════════════════════════════════════════════════════════

class TestAuditAnomalyWorkerLoop(unittest.IsolatedAsyncioTestCase):
    """Verifica que el loop procesa un batch y actualiza correctamente."""

    async def test_single_cycle_processes_batch(self):
        """Simula 2 anomalías pending → verifica 2 llamadas a _update_anomaly_llm."""
        fake_anomalies = [
            _make_anomaly(anomaly_id=100, anomaly_type="high_velocity"),
            _make_anomaly(anomaly_id=101, anomaly_type="login_off_hours"),
        ]
        llm_resp = _make_llm_json_response(score=20, verdict="false_positive")

        call_count = {"done": 0, "error": 0, "cycles": 0}

        def fake_fetch(batch_size):
            call_count["cycles"] += 1
            if call_count["cycles"] == 1:
                return fake_anomalies
            raise asyncio.CancelledError()

        def fake_update(*args, **kwargs):
            call_count["done"] += 1

        def fake_error(*args, **kwargs):
            call_count["error"] += 1

        with patch(
            "app.workers.audit_anomaly_worker._fetch_pending_anomalies",
            side_effect=fake_fetch,
        ):
            with patch(
                "app.workers.audit_anomaly_worker._call_ollama_generate",
                return_value=llm_resp,
            ):
                with patch(
                    "app.workers.audit_anomaly_worker._update_anomaly_llm",
                    side_effect=fake_update,
                ):
                    with patch(
                        "app.workers.audit_anomaly_worker._mark_anomaly_llm_error",
                        side_effect=fake_error,
                    ):
                        with patch("asyncio.sleep", new_callable=AsyncMock):
                            with pytest.raises(asyncio.CancelledError):
                                await audit_anomaly_worker_loop()

        self.assertEqual(call_count["done"], 2, "Deben refinarse las 2 anomalías")
        self.assertEqual(call_count["error"], 0, "No debe haber errores con Ollama OK")

    async def test_empty_queue_sleeps(self):
        """Si no hay anomalías pending, el worker duerme y no llama a Ollama."""
        call_count = {"fetch": 0, "ollama": 0}

        def fake_fetch(batch_size):
            call_count["fetch"] += 1
            if call_count["fetch"] == 1:
                return []  # Cola vacía
            raise asyncio.CancelledError()

        with patch(
            "app.workers.audit_anomaly_worker._fetch_pending_anomalies",
            side_effect=fake_fetch,
        ):
            with patch(
                "app.workers.audit_anomaly_worker._call_ollama_generate"
            ) as mock_ollama:
                with patch("asyncio.sleep", new_callable=AsyncMock):
                    with pytest.raises(asyncio.CancelledError):
                        await audit_anomaly_worker_loop()

        mock_ollama.assert_not_called()

    async def test_loop_skips_anomaly_without_id(self):
        """Anomalía sin 'id' debe saltarse sin error."""
        anomaly_without_id = {
            "audit_event_id": 999,
            "anomaly_type": "high_velocity",
            "severity": "high",
            "score": None,
            "reason": "Rule",
            "context_json": "{}",
        }

        call_count = {"cycles": 0, "done": 0}

        def fake_fetch(batch_size):
            call_count["cycles"] += 1
            if call_count["cycles"] == 1:
                return [anomaly_without_id]
            raise asyncio.CancelledError()

        def fake_update(*args, **kwargs):
            call_count["done"] += 1

        with patch(
            "app.workers.audit_anomaly_worker._fetch_pending_anomalies",
            side_effect=fake_fetch,
        ):
            with patch(
                "app.workers.audit_anomaly_worker._update_anomaly_llm",
                side_effect=fake_update,
            ):
                with patch("asyncio.sleep", new_callable=AsyncMock):
                    with pytest.raises(asyncio.CancelledError):
                        await audit_anomaly_worker_loop()

        # La anomalía sin id debe saltarse — ninguna actualización
        self.assertEqual(call_count["done"], 0)

    async def test_bd_timeout_triggers_backoff(self):
        """Timeout en fetch BD → backoff y no crash."""
        call_count = {"attempts": 0}

        def fake_fetch(batch_size):
            call_count["attempts"] += 1
            if call_count["attempts"] == 1:
                raise asyncio.TimeoutError()
            raise asyncio.CancelledError()

        with patch(
            "app.workers.audit_anomaly_worker._fetch_pending_anomalies",
            side_effect=fake_fetch,
        ):
            with patch("asyncio.sleep", new_callable=AsyncMock):
                with pytest.raises(asyncio.CancelledError):
                    await audit_anomaly_worker_loop()

        # El worker sobrevivió al timeout y reintentó
        self.assertGreaterEqual(call_count["attempts"], 2)


# ════════════════════════════════════════════════════════════════════════════
# 7. Test loop desactivado
# ════════════════════════════════════════════════════════════════════════════

class TestAuditAnomalyWorkerDisabled(unittest.IsolatedAsyncioTestCase):
    """Verifica que AUDIT_ANOMALY_WORKER_ENABLED=False retorna sin tocar BD."""

    async def test_disabled_returns_immediately(self):
        with patch("app.workers.audit_anomaly_worker.AUDIT_ANOMALY_WORKER_ENABLED", False):
            with patch(
                "app.workers.audit_anomaly_worker._fetch_pending_anomalies"
            ) as mock_fetch:
                await audit_anomaly_worker_loop()
                mock_fetch.assert_not_called()


# ════════════════════════════════════════════════════════════════════════════
# Smoke: verificación mitocondrial manual (no automatizada)
# ════════════════════════════════════════════════════════════════════════════
#
# Para verificar contra BD + Ollama real:
#
#   1. Pre-condición:
#      SELECT COUNT(*) FROM ai.audit_anomalies
#      WHERE status = 'pending' AND score IS NULL;
#      -- Esperado: 165 (161 high_velocity + 4 login_off_hours de V443)
#
#   2. Activar en .env (o usar default true):
#      AUDIT_ANOMALY_WORKER_ENABLED=true
#      AUDIT_ANOMALY_INTERVAL_S=300
#      AUDIT_ANOMALY_MODEL=paverbd-experts:7b
#
#   3. Reiniciar backend:
#      cd F:/PaverOS/backend && python -m uvicorn app.main:app --port 8005
#      -- Log esperado: "Worker [audit_anomaly_worker] iniciado."
#
#   4. Esperar primer ciclo (~5 min o manual si interval_s reducido):
#      SELECT anomaly_type, severity, score, LEFT(reason,200) as reason_snippet,
#             reviewed_at
#      FROM ai.audit_anomalies
#      WHERE reviewed_at IS NOT NULL
#      ORDER BY reviewed_at DESC;
#      -- Post: score NOT NULL, reason incluye '| LLM [verdict]:', reviewed_at set
#
#   5. Verificar distribución de verdicts:
#      SELECT verdict_llm = CASE
#          WHEN reason LIKE '%false_positive%' THEN 'false_positive'
#          WHEN reason LIKE '%threat_real%' THEN 'threat_real'
#          ELSE 'uncertain'
#      END, COUNT(*)
#      FROM ai.audit_anomalies
#      WHERE reviewed_at IS NOT NULL
#      GROUP BY CASE
#          WHEN reason LIKE '%false_positive%' THEN 'false_positive'
#          WHEN reason LIKE '%threat_real%' THEN 'threat_real'
#          ELSE 'uncertain'
#      END;
#
# ════════════════════════════════════════════════════════════════════════════


if __name__ == "__main__":
    unittest.main(verbosity=2)
