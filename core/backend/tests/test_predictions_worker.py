"""
Tests unitarios para predictions_worker.py (sin Ollama real, sin BD real).

Cobertura:
  1. _build_prompt — construcción correcta del prompt para cada model_type
  2. _parse_prediction_response — parseo JSON directo + JSON embebido en texto
  3. _extract_from_dict — validación confidence clamp + campos ausentes
  4. _call_ollama_generate — mock HTTP, prediction_value + confidence devueltos
  5. _process_single_item — mock BD + Ollama, sp_predictions_record invocado
  6. Flujo failed — timeout Ollama → sp_predictions_failed tras N reintentos
  7. predictions_worker_loop — ciclo único con dequeue mock, verifica done
  8. Loop deshabilitado — PREDICTION_WORKER_ENABLED=False termina sin BD

Diseño:
  - unittest.mock para httpx y funciones de BD (db.execute_query).
  - No requiere SQL Server. No requiere Ollama.
  - Los tests son síncronos o usan IsolatedAsyncioTestCase / asyncio.run().

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_predictions_worker.py -v
"""

import asyncio
import json
import unittest
from decimal import Decimal
from unittest.mock import AsyncMock, MagicMock, patch

import pytest

# ── Importar módulo bajo test ────────────────────────────────────────────────

from app.workers.predictions_worker import (
    PREDICTION_MAX_RETRIES,
    PREDICTION_MODEL,
    _build_prompt,
    _parse_prediction_response,
    _extract_from_dict,
    _call_ollama_generate,
    _process_single_item,
    predictions_worker_loop,
)


# ════════════════════════════════════════════════════════════════════════════
# 1. Test _build_prompt
# ════════════════════════════════════════════════════════════════════════════

class TestBuildPrompt(unittest.TestCase):
    """Verifica que el prompt contiene todos los elementos requeridos."""

    def _base_prompt(self, model_type: str = "die_wear") -> str:
        return _build_prompt(
            model_type=model_type,
            input_entity_type="die",
            input_entity_id="123",
            input_features_json='{"cycles": 15000, "material": "D2"}',
            target="desgaste estimado",
        )

    def test_contains_model_type(self):
        prompt = self._base_prompt("die_wear")
        self.assertIn("die_wear", prompt)

    def test_contains_entity(self):
        prompt = self._base_prompt()
        self.assertIn("die/123", prompt)

    def test_contains_features_json(self):
        prompt = self._base_prompt()
        self.assertIn("cycles", prompt)

    def test_contains_target(self):
        prompt = self._base_prompt()
        self.assertIn("desgaste estimado", prompt)

    def test_contains_json_format_instruction(self):
        """El prompt debe pedir formato JSON con los campos requeridos."""
        prompt = self._base_prompt()
        self.assertIn("prediction_value", prompt)
        self.assertIn("confidence_0_to_1", prompt)

    def test_all_five_model_types_produce_description(self):
        """Todos los 5 model_types deben producir prompts distintos y no vacíos."""
        model_types = [
            "die_wear", "quality_defect", "oee_anomaly",
            "component_failure", "maintenance_time",
        ]
        prompts = set()
        for mt in model_types:
            p = _build_prompt(
                model_type=mt,
                input_entity_type="machine",
                input_entity_id="42",
                input_features_json="{}",
                target=mt,
            )
            self.assertGreater(len(p), 50, f"Prompt demasiado corto para {mt}")
            prompts.add(p)
        # Los 5 prompts deben ser diferentes entre sí
        self.assertEqual(len(prompts), 5, "Todos los prompts deben ser distintos")


# ════════════════════════════════════════════════════════════════════════════
# 2. Test _parse_prediction_response
# ════════════════════════════════════════════════════════════════════════════

class TestParsePredictionResponse(unittest.TestCase):
    """Verifica parseo de distintos formatos de respuesta Ollama."""

    def test_direct_json(self):
        """JSON válido directo → parseo correcto."""
        raw = '{"prediction_value": "85%", "confidence_0_to_1": 0.87, "reasoning": "datos históricos"}'
        pv, conf = _parse_prediction_response(raw)
        self.assertEqual(pv, "85%")
        self.assertEqual(conf, Decimal("0.87"))

    def test_json_embedded_in_text(self):
        """JSON embebido en texto — estrategia 2 con regex."""
        raw = (
            'Aquí está mi análisis: '
            '{"prediction_value": "42 horas", "confidence_0_to_1": 0.75, '
            '"reasoning": "basado en MTBF"} '
            'Espero que sea útil.'
        )
        pv, conf = _parse_prediction_response(raw)
        self.assertEqual(pv, "42 horas")
        self.assertEqual(conf, Decimal("0.75"))

    def test_confidence_field_alias(self):
        """'confidence' como alias de 'confidence_0_to_1' debe funcionar."""
        raw = '{"prediction_value": "ALTO", "confidence": 0.9, "reasoning": "prueba"}'
        pv, conf = _parse_prediction_response(raw)
        self.assertEqual(pv, "ALTO")
        self.assertEqual(conf, Decimal("0.9"))

    def test_raises_on_invalid_json(self):
        """Texto sin JSON → ValueError."""
        with self.assertRaises(ValueError):
            _parse_prediction_response("No hay JSON aquí, solo texto libre.")

    def test_raises_on_missing_prediction_value(self):
        """JSON sin prediction_value → ValueError."""
        raw = '{"confidence_0_to_1": 0.5, "reasoning": "algo"}'
        with self.assertRaises(ValueError):
            _parse_prediction_response(raw)


# ════════════════════════════════════════════════════════════════════════════
# 3. Test _extract_from_dict — confidence clamp
# ════════════════════════════════════════════════════════════════════════════

class TestExtractFromDict(unittest.TestCase):
    """Verifica clamp de confidence y manejo de campos ausentes."""

    def test_confidence_above_1_clamped(self):
        data = {"prediction_value": "OK", "confidence_0_to_1": 1.05}
        pv, conf = _extract_from_dict(data)
        self.assertEqual(conf, Decimal("1"))

    def test_confidence_below_0_clamped(self):
        data = {"prediction_value": "BAJO", "confidence_0_to_1": -0.1}
        pv, conf = _extract_from_dict(data)
        self.assertEqual(conf, Decimal("0"))

    def test_normal_confidence_unchanged(self):
        data = {"prediction_value": "MEDIO", "confidence_0_to_1": 0.65}
        pv, conf = _extract_from_dict(data)
        self.assertEqual(conf, Decimal("0.65"))

    def test_missing_confidence_raises(self):
        data = {"prediction_value": "X"}
        with self.assertRaises(ValueError):
            _extract_from_dict(data)

    def test_non_numeric_confidence_raises(self):
        data = {"prediction_value": "Y", "confidence_0_to_1": "alto"}
        with self.assertRaises(ValueError):
            _extract_from_dict(data)

    def test_empty_prediction_value_raises(self):
        data = {"prediction_value": "   ", "confidence_0_to_1": 0.5}
        with self.assertRaises(ValueError):
            _extract_from_dict(data)


# ════════════════════════════════════════════════════════════════════════════
# 4. Test _call_ollama_generate (mock HTTP)
# ════════════════════════════════════════════════════════════════════════════

class TestCallOllamaGenerate(unittest.TestCase):
    """Verifica que _call_ollama_generate parsea la respuesta Ollama."""

    @patch("app.workers.predictions_worker.httpx.Client")
    def test_returns_prediction_value_and_confidence(self, mock_client_cls):
        """Mock Ollama devuelve JSON válido → función devuelve tupla correcta."""
        ollama_json = json.dumps({
            "prediction_value": "78%",
            "confidence_0_to_1": 0.82,
            "reasoning": "análisis de ciclos",
        })
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {"response": ollama_json}
        mock_resp.raise_for_status = MagicMock()

        mock_client = MagicMock()
        mock_client.__enter__ = MagicMock(return_value=mock_client)
        mock_client.__exit__ = MagicMock(return_value=False)
        mock_client.post.return_value = mock_resp
        mock_client_cls.return_value = mock_client

        pv, conf = _call_ollama_generate("prompt de prueba", PREDICTION_MODEL)

        self.assertEqual(pv, "78%")
        self.assertEqual(conf, Decimal("0.82"))

    @patch("app.workers.predictions_worker.httpx.Client")
    def test_raises_on_missing_response_field(self, mock_client_cls):
        """Si Ollama no devuelve 'response', debe levantar ValueError."""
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
            _call_ollama_generate("prompt", PREDICTION_MODEL)

    @patch("app.workers.predictions_worker.httpx.Client")
    def test_raises_on_empty_response(self, mock_client_cls):
        """Si Ollama devuelve 'response' vacío, debe levantar ValueError."""
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {"response": "   "}
        mock_resp.raise_for_status = MagicMock()

        mock_client = MagicMock()
        mock_client.__enter__ = MagicMock(return_value=mock_client)
        mock_client.__exit__ = MagicMock(return_value=False)
        mock_client.post.return_value = mock_resp
        mock_client_cls.return_value = mock_client

        with self.assertRaises(ValueError):
            _call_ollama_generate("prompt", PREDICTION_MODEL)


# ════════════════════════════════════════════════════════════════════════════
# 5. Test _process_single_item — sp_predictions_record invocado
# ════════════════════════════════════════════════════════════════════════════

class TestProcessSingleItemDone(unittest.IsolatedAsyncioTestCase):
    """Verifica que _process_single_item llama sp_predictions_record en éxito."""

    async def test_calls_record_on_success(self):
        fake_prediction = ("85%", Decimal("0.88"))

        # FIX V457: queue_id debe ser str UUID, no int
        fake_queue_id = "a1b2c3d4-0000-0000-0000-000000000001"

        with patch(
            "app.workers.predictions_worker._call_ollama_generate",
            return_value=fake_prediction,
        ):
            with patch(
                "app.workers.predictions_worker._record_prediction"
            ) as mock_record:
                client = MagicMock()
                ok = await _process_single_item(
                    queue_id=fake_queue_id,
                    model_type="die_wear",
                    input_entity_type="die",
                    input_entity_id="123",
                    input_features_json='{"cycles": 15000}',
                    target="desgaste estimado",
                    http_client=client,
                )

        self.assertTrue(ok, "_process_single_item debe retornar True en éxito")
        mock_record.assert_called_once()
        call_args = mock_record.call_args
        # Verificar queue_id como str UUID (FIX V457)
        self.assertEqual(call_args[0][0], fake_queue_id)
        # prediction_value
        self.assertEqual(call_args[0][1], "85%")
        # confidence como Decimal
        self.assertEqual(call_args[0][2], Decimal("0.88"))
        # model_used
        self.assertEqual(call_args[0][3], PREDICTION_MODEL)

    async def test_queue_id_is_str_not_int(self):
        """Verificación explícita del FIX V457: queue_id debe ser str, no int."""
        fake_prediction = ("BAJO", Decimal("0.55"))
        str_uuid = "b2c3d4e5-1111-2222-3333-444444444444"

        with patch(
            "app.workers.predictions_worker._call_ollama_generate",
            return_value=fake_prediction,
        ):
            with patch(
                "app.workers.predictions_worker._record_prediction"
            ) as mock_record:
                client = MagicMock()
                await _process_single_item(
                    queue_id=str_uuid,
                    model_type="quality_defect",
                    input_entity_type="component",
                    input_entity_id="456",
                    input_features_json="{}",
                    target="defecto",
                    http_client=client,
                )

        call_args = mock_record.call_args
        recorded_queue_id = call_args[0][0]
        self.assertIsInstance(recorded_queue_id, str, "FIX V457: queue_id debe ser str UUID")
        self.assertEqual(recorded_queue_id, str_uuid)


# ════════════════════════════════════════════════════════════════════════════
# 6. Test flujo failed — timeout → sp_predictions_failed
# ════════════════════════════════════════════════════════════════════════════

class TestProcessSingleItemFailed(unittest.IsolatedAsyncioTestCase):
    """Verifica que tras agotar reintentos se llama sp_predictions_failed."""

    async def test_calls_mark_failed_on_http_timeout(self):
        import httpx as _httpx

        fake_queue_id = "c3d4e5f6-0000-0000-0000-000000000099"

        # Simular timeout HTTP en todos los intentos
        with patch(
            "app.workers.predictions_worker._call_ollama_generate",
            side_effect=_httpx.TimeoutException("connection timeout"),
        ):
            with patch(
                "app.workers.predictions_worker._mark_failed"
            ) as mock_mark_failed:
                with patch("asyncio.sleep", new_callable=AsyncMock):
                    client = MagicMock()
                    ok = await _process_single_item(
                        queue_id=fake_queue_id,
                        model_type="oee_anomaly",
                        input_entity_type="machine",
                        input_entity_id="7",
                        input_features_json='{"oee": 0.72}',
                        target="anomalía",
                        http_client=client,
                    )

        self.assertFalse(ok, "_process_single_item debe retornar False si falla")
        mock_mark_failed.assert_called_once()
        call_args = mock_mark_failed.call_args
        # FIX V457: queue_id debe ser str UUID, no int
        self.assertEqual(call_args[0][0], fake_queue_id)
        error_msg: str = call_args[0][1]
        self.assertIn(str(PREDICTION_MAX_RETRIES), error_msg)

    async def test_calls_mark_failed_on_invalid_json_response(self):
        """ValueError (JSON inválido) → no reintentar → marcar failed."""
        fake_queue_id = "d4e5f6a7-0000-0000-0000-000000000077"

        with patch(
            "app.workers.predictions_worker._call_ollama_generate",
            side_effect=ValueError("Respuesta sin JSON"),
        ):
            with patch(
                "app.workers.predictions_worker._mark_failed"
            ) as mock_mark_failed:
                with patch("asyncio.sleep", new_callable=AsyncMock):
                    client = MagicMock()
                    ok = await _process_single_item(
                        queue_id=fake_queue_id,
                        model_type="component_failure",
                        input_entity_type="component",
                        input_entity_id="99",
                        input_features_json="{}",
                        target="fallo",
                        http_client=client,
                    )

        self.assertFalse(ok)
        mock_mark_failed.assert_called_once()
        # ValueError no reintenta → se llama _mark_failed exactamente 1 vez
        self.assertEqual(mock_mark_failed.call_count, 1)


# ════════════════════════════════════════════════════════════════════════════
# 7. Test predictions_worker_loop — ciclo único mock
# ════════════════════════════════════════════════════════════════════════════

class TestPredictionsWorkerLoopCycle(unittest.IsolatedAsyncioTestCase):
    """Verifica que el loop procesa un batch y llama a _record_prediction."""

    async def test_single_cycle_processes_batch(self):
        """Simula 3 items en queue → verifica 3 llamadas a _record_prediction."""
        fake_rows = [
            {
                "queue_id": "a0000001-0000-0000-0000-000000000001",
                "model_type": "die_wear",
                "input_entity_type": "die",
                "input_entity_id": "101",
                "input_features_json": '{"cycles": 10000}',
                "target": "desgaste",
            },
            {
                "queue_id": "a0000002-0000-0000-0000-000000000002",
                "model_type": "quality_defect",
                "input_entity_type": "component",
                "input_entity_id": "202",
                "input_features_json": '{"roughness": 0.8}',
                "target": "defecto",
            },
            {
                "queue_id": "a0000003-0000-0000-0000-000000000003",
                "model_type": "maintenance_time",
                "input_entity_type": "machine",
                "input_entity_id": "303",
                "input_features_json": '{"age_years": 5}',
                "target": "tiempo",
            },
        ]
        fake_result = ("OK", Decimal("0.90"))

        call_count = {"done": 0, "failed": 0, "cycles": 0}

        def fake_dequeue(batch_size):
            call_count["cycles"] += 1
            if call_count["cycles"] == 1:
                return fake_rows
            # Segunda llamada → CancelledError para terminar el loop
            raise asyncio.CancelledError()

        def fake_record(queue_id, prediction_value, confidence, model_used):
            call_count["done"] += 1

        def fake_mark_failed(queue_id, error):
            call_count["failed"] += 1

        with patch(
            "app.workers.predictions_worker._dequeue_batch",
            side_effect=fake_dequeue,
        ):
            with patch(
                "app.workers.predictions_worker._call_ollama_generate",
                return_value=fake_result,
            ):
                with patch(
                    "app.workers.predictions_worker._record_prediction",
                    side_effect=fake_record,
                ):
                    with patch(
                        "app.workers.predictions_worker._mark_failed",
                        side_effect=fake_mark_failed,
                    ):
                        with patch("asyncio.sleep", new_callable=AsyncMock):
                            with pytest.raises(asyncio.CancelledError):
                                await predictions_worker_loop()

        self.assertEqual(call_count["done"], 3, "Deben procesarse los 3 items")
        self.assertEqual(call_count["failed"], 0, "No debe haber failed con Ollama OK")

    async def test_model_type_empty_marks_failed(self):
        """Row con model_type vacío debe marcarse failed sin llamar Ollama."""
        fake_rows = [
            {
                "queue_id": "b0000001-0000-0000-0000-000000000001",
                "model_type": "",
                "input_entity_type": "die",
                "input_entity_id": "1",
                "input_features_json": "{}",
                "target": "",
            },
        ]

        call_count = {"dequeue_calls": 0, "failed": 0, "ollama_calls": 0}

        def fake_dequeue(batch_size):
            call_count["dequeue_calls"] += 1
            if call_count["dequeue_calls"] == 1:
                return fake_rows
            raise asyncio.CancelledError()

        def fake_mark_failed(queue_id, error):
            call_count["failed"] += 1

        def fake_ollama(prompt, model):
            call_count["ollama_calls"] += 1
            return ("X", Decimal("0.5"))

        with patch("app.workers.predictions_worker._dequeue_batch", side_effect=fake_dequeue):
            with patch("app.workers.predictions_worker._call_ollama_generate", side_effect=fake_ollama):
                with patch("app.workers.predictions_worker._mark_failed", side_effect=fake_mark_failed):
                    with patch("asyncio.sleep", new_callable=AsyncMock):
                        with pytest.raises(asyncio.CancelledError):
                            await predictions_worker_loop()

        self.assertEqual(call_count["failed"], 1, "Item sin model_type debe marcarse failed")
        self.assertEqual(call_count["ollama_calls"], 0, "Ollama no debe llamarse para model_type vacío")


# ════════════════════════════════════════════════════════════════════════════
# 8. Test loop deshabilitado
# ════════════════════════════════════════════════════════════════════════════

class TestPredictionsWorkerLoopDisabled(unittest.IsolatedAsyncioTestCase):
    """Verifica que PREDICTION_WORKER_ENABLED=False termina inmediatamente."""

    async def test_loop_disabled_returns_immediately(self):
        """Si PREDICTION_WORKER_ENABLED=False el loop termina sin tocar BD."""
        with patch("app.workers.predictions_worker.PREDICTION_WORKER_ENABLED", False):
            with patch(
                "app.workers.predictions_worker._dequeue_batch"
            ) as mock_dequeue:
                await predictions_worker_loop()
                mock_dequeue.assert_not_called()


# ════════════════════════════════════════════════════════════════════════════
# Comprobación mitocondrial (diagnóstico manual — no automatizado)
# ════════════════════════════════════════════════════════════════════════════
#
# Para ejecutar la verificación real contra BD + Ollama:
#
#   1. Pre-condición:
#      SELECT model_type, status, COUNT(*) FROM ai.prediction_queue
#      GROUP BY model_type, status ORDER BY model_type, status;
#      -- Esperado: 557 rows pending (5 model_types)
#
#   2. Arrancar backend (si no está corriendo):
#      cd F:/PaverOS/backend && python -m uvicorn app.main:app --port 8005
#
#   3. Esperar ~120s y ejecutar:
#      SELECT model_type, status, COUNT(*) FROM ai.prediction_queue
#      GROUP BY model_type, status ORDER BY model_type, status;
#      SELECT COUNT(*) FROM ai.predictions;
#      -- Post: pending<557, done>0
#
#   4. Si Ollama no responde:
#      -- failed>0, retry_count incrementado en ai.prediction_queue
#
# ════════════════════════════════════════════════════════════════════════════


if __name__ == "__main__":
    unittest.main(verbosity=2)
