"""
Tests unitarios para concilio_worker.py (sin Ollama real, sin BD real).

Cobertura:
  1. _build_prompt — prompt correcto por dominio, SQL truncado si >6000 chars
  2. _parse_llm_verdict — JSON válido, JSON inválido, verdict normalización
  3. _call_ollama_generate_sync — mock HTTP, respuesta válida + respuesta vacía
  4. _process_domain — Ollama OK → record_opinion invocado; Ollama timeout → concern
  5. _process_review — 9 dominios en gather, idempotencia domains pending
  6. concilio_worker_loop — ciclo único mock; DISABLED retorna inmediatamente

Diseño:
  - unittest.mock para httpx y funciones de BD (db.execute_non_query).
  - No requiere SQL Server. No requiere Ollama.
  - Tests síncronos o usan IsolatedAsyncioTestCase.

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_concilio_worker.py -v
"""

import asyncio
import unittest
from unittest.mock import AsyncMock, MagicMock, patch

import pytest

# ── Importar módulo bajo test ────────────────────────────────────────────────

from app.workers.concilio_worker import (
    CONCILIO_MODEL,
    _DOMAINS,
    _build_prompt,
    _parse_llm_verdict,
    _call_ollama_generate_sync,
    _process_domain,
    _process_review,
    concilio_worker_loop,
)

# ════════════════════════════════════════════════════════════════════════════
# 1. Test _build_prompt
# ════════════════════════════════════════════════════════════════════════════


class TestBuildPrompt(unittest.TestCase):
    """Verifica que el prompt por dominio sea correcto."""

    def test_contains_domain_name(self):
        for domain in _DOMAINS:
            prompt = _build_prompt(domain, "SELECT 1")
            self.assertIn(domain, prompt, f"Prompt de {domain} debe contener el dominio")

    def test_contains_sql_snippet(self):
        sql = "CREATE TABLE test (id INT PRIMARY KEY);"
        prompt = _build_prompt("engineering", sql)
        self.assertIn(sql, prompt)

    def test_sql_truncated_at_6000(self):
        """SQL de 7000 chars debe quedar truncado a 6000 en el prompt."""
        long_sql = "A" * 7000
        prompt = _build_prompt("data", long_sql)
        self.assertIn("A" * 6000, prompt)
        self.assertIn("truncado", prompt.lower())

    def test_sql_not_truncated_under_6000(self):
        """SQL de 5999 chars NO debe estar truncado."""
        sql = "B" * 5999
        prompt = _build_prompt("quality", sql)
        self.assertNotIn("truncado", prompt.lower())
        self.assertIn(sql, prompt)

    def test_prompt_contains_json_spec(self):
        """El prompt siempre incluye la spec JSON para el modelo."""
        prompt = _build_prompt("security", "DROP TABLE x")
        self.assertIn("verdict", prompt)
        self.assertIn("score", prompt)
        self.assertIn("reasoning", prompt)

    def test_all_9_domains_have_unique_context(self):
        """Cada dominio debe producir un prompt distinto."""
        prompts = {d: _build_prompt(d, "SELECT 1") for d in _DOMAINS}
        unique_prompts = set(prompts.values())
        self.assertEqual(
            len(unique_prompts), len(_DOMAINS),
            "Cada dominio debe tener contexto único en su prompt"
        )


# ════════════════════════════════════════════════════════════════════════════
# 2. Test _parse_llm_verdict
# ════════════════════════════════════════════════════════════════════════════


class TestParseLlmVerdict(unittest.TestCase):
    """Verifica el parseo tolerante de la respuesta JSON del LLM."""

    def test_valid_json_approve(self):
        raw = '{"verdict": "approve", "score": 95, "reasoning": "OK", "specific_concerns": [], "alternatives": []}'
        result = _parse_llm_verdict(raw, "engineering")
        self.assertEqual(result["verdict"], "approve")
        self.assertAlmostEqual(result["score"], 95.0)
        self.assertEqual(result["reasoning"], "OK")

    def test_valid_json_reject(self):
        raw = '{"verdict": "reject", "score": 10, "reasoning": "Problema crítico", "specific_concerns": ["FK falta"], "alternatives": ["Añadir FK"]}'
        result = _parse_llm_verdict(raw, "quality")
        self.assertEqual(result["verdict"], "reject")
        self.assertIn("FK falta", result["specific_concerns"])

    def test_verdict_normalize_uppercase(self):
        """Verdict en mayúsculas debe normalizarse a minúsculas válido."""
        raw = '{"verdict": "APPROVE", "score": 80, "reasoning": "ok"}'
        result = _parse_llm_verdict(raw, "data")
        self.assertEqual(result["verdict"], "approve")

    def test_invalid_verdict_becomes_concern(self):
        """Verdict fuera del rango válido debe convertirse en 'concern'."""
        raw = '{"verdict": "maybe", "score": 50, "reasoning": "no sé"}'
        result = _parse_llm_verdict(raw, "ai")
        self.assertEqual(result["verdict"], "concern")

    def test_invalid_json_returns_concern(self):
        """JSON malformado → verdict='concern' con reasoning de error."""
        raw = "esto no es json { broken"
        result = _parse_llm_verdict(raw, "finance")
        self.assertEqual(result["verdict"], "concern")
        self.assertIsNotNone(result["reasoning"])
        self.assertIn("ERROR PARSE", result["reasoning"])

    def test_empty_response_returns_concern(self):
        """Respuesta vacía → concern."""
        result = _parse_llm_verdict("", "hr")
        self.assertEqual(result["verdict"], "concern")

    def test_score_clamped_to_0_100(self):
        """Score fuera de rango debe quedar acotado a [0, 100]."""
        raw = '{"verdict": "approve", "score": 150, "reasoning": "ok"}'
        result = _parse_llm_verdict(raw, "security")
        self.assertLessEqual(result["score"], 100.0)
        self.assertGreaterEqual(result["score"], 0.0)

    def test_score_null_when_invalid(self):
        """Score no numérico debe quedar como None."""
        raw = '{"verdict": "concern", "score": "no-aplica", "reasoning": "x"}'
        result = _parse_llm_verdict(raw, "maintenance")
        self.assertIsNone(result["score"])

    def test_json_with_preamble_text(self):
        """LLM puede añadir texto antes del JSON — debe extraerse correctamente."""
        raw = 'Aquí está mi respuesta JSON:\n{"verdict": "question", "score": 60, "reasoning": "necesito más contexto"}'
        result = _parse_llm_verdict(raw, "commercial")
        self.assertEqual(result["verdict"], "question")

    def test_concerns_list_joined(self):
        """Lista de concerns se une con '; '."""
        raw = '{"verdict": "concern", "score": 55, "reasoning": "x", "specific_concerns": ["A", "B", "C"]}'
        result = _parse_llm_verdict(raw, "data")
        self.assertIn("A", result["specific_concerns"])
        self.assertIn("B", result["specific_concerns"])

    def test_concerns_truncated_at_2000(self):
        """Concerns muy largas deben truncarse a 2000 chars."""
        long_concern = "X" * 3000
        raw = f'{{"verdict": "concern", "score": 50, "reasoning": "x", "specific_concerns": ["{long_concern}"]}}'
        result = _parse_llm_verdict(raw, "quality")
        self.assertLessEqual(len(result["specific_concerns"] or ""), 2000)


# ════════════════════════════════════════════════════════════════════════════
# 3. Test _call_ollama_generate_sync (mock HTTP)
# ════════════════════════════════════════════════════════════════════════════


class TestCallOllamaGenerateSync(unittest.TestCase):
    """Verifica que _call_ollama_generate_sync parsea la respuesta Ollama."""

    @patch("app.workers.concilio_worker.httpx.Client")
    def test_returns_raw_response(self, mock_client_cls):
        """Mock Ollama devuelve respuesta JSON → función devuelve raw_response."""
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {"response": '{"verdict":"approve","score":90}'}
        mock_resp.raise_for_status = MagicMock()

        mock_client = MagicMock()
        mock_client.__enter__ = MagicMock(return_value=mock_client)
        mock_client.__exit__ = MagicMock(return_value=False)
        mock_client.post.return_value = mock_resp
        mock_client_cls.return_value = mock_client

        result = _call_ollama_generate_sync("test prompt", CONCILIO_MODEL)

        self.assertIn("raw_response", result)
        self.assertIn("approve", result["raw_response"])

    @patch("app.workers.concilio_worker.httpx.Client")
    def test_raises_on_empty_response(self, mock_client_cls):
        """Si Ollama devuelve 'response' vacío → ValueError."""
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
            _call_ollama_generate_sync("prompt", CONCILIO_MODEL)

    @patch("app.workers.concilio_worker.httpx.Client")
    def test_uses_generate_endpoint(self, mock_client_cls):
        """Verifica que se llama a /api/generate, no a /api/embeddings."""
        mock_resp = MagicMock()
        mock_resp.json.return_value = {"response": "ok"}
        mock_resp.raise_for_status = MagicMock()

        mock_client = MagicMock()
        mock_client.__enter__ = MagicMock(return_value=mock_client)
        mock_client.__exit__ = MagicMock(return_value=False)
        mock_client.post.return_value = mock_resp
        mock_client_cls.return_value = mock_client

        _call_ollama_generate_sync("test", CONCILIO_MODEL)

        call_url = mock_client.post.call_args[0][0]
        self.assertIn("/api/generate", call_url)


# ════════════════════════════════════════════════════════════════════════════
# 4. Test _process_domain — sp_concilio_record_opinion invocado
# ════════════════════════════════════════════════════════════════════════════


class TestProcessDomain(unittest.IsolatedAsyncioTestCase):
    """Verifica que _process_domain llama a _record_opinion siempre."""

    _FAKE_REVIEW_ID = "11111111-1111-1111-1111-111111111111"
    _FAKE_SQL = "ALTER TABLE x ADD COLUMN y INT;"

    async def test_ollama_ok_calls_record_opinion(self):
        """Ollama devuelve verdict OK → _record_opinion invocado con verdict correcto."""
        fake_llm_response = '{"verdict": "approve", "score": 92, "reasoning": "Correcto"}'

        with patch(
            "app.workers.concilio_worker._call_ollama_generate_sync",
            return_value={"raw_response": fake_llm_response},
        ):
            with patch(
                "app.workers.concilio_worker._record_opinion"
            ) as mock_record:
                ok = await _process_domain(
                    self._FAKE_REVIEW_ID, "engineering", self._FAKE_SQL
                )

        self.assertTrue(ok)
        mock_record.assert_called_once()
        args = mock_record.call_args[0]
        self.assertEqual(args[0], self._FAKE_REVIEW_ID)   # review_request_id
        self.assertEqual(args[1], "engineering")           # domain
        self.assertEqual(args[2], "approve")               # verdict
        self.assertAlmostEqual(args[3], 92.0)             # score

    async def test_ollama_timeout_records_concern(self):
        """Timeout en Ollama → _record_opinion con verdict='concern'."""
        import asyncio as _asyncio

        with patch(
            "app.workers.concilio_worker._call_ollama_generate_sync",
            side_effect=_asyncio.TimeoutError,
        ):
            with patch(
                "app.workers.concilio_worker._record_opinion"
            ) as mock_record:
                with patch("asyncio.wait_for", side_effect=_asyncio.TimeoutError):
                    ok = await _process_domain(
                        self._FAKE_REVIEW_ID, "security", self._FAKE_SQL
                    )

        mock_record.assert_called_once()
        args = mock_record.call_args[0]
        self.assertEqual(args[2], "concern")  # verdict siempre concern en error

    async def test_ollama_http_error_records_concern(self):
        """Error HTTP de Ollama → _record_opinion con verdict='concern'."""
        import httpx

        mock_resp = MagicMock()
        mock_resp.status_code = 503
        mock_resp.text = "Service Unavailable"

        with patch(
            "app.workers.concilio_worker._call_ollama_generate_sync",
            side_effect=httpx.HTTPStatusError("503", request=MagicMock(), response=mock_resp),
        ):
            with patch(
                "app.workers.concilio_worker._record_opinion"
            ) as mock_record:
                ok = await _process_domain(
                    self._FAKE_REVIEW_ID, "finance", self._FAKE_SQL
                )

        mock_record.assert_called_once()
        args = mock_record.call_args[0]
        self.assertEqual(args[2], "concern")

    async def test_bd_failure_returns_false(self):
        """Si _record_opinion lanza excepción → _process_domain retorna False."""
        fake_llm_response = '{"verdict": "approve", "score": 80, "reasoning": "OK"}'

        with patch(
            "app.workers.concilio_worker._call_ollama_generate_sync",
            return_value={"raw_response": fake_llm_response},
        ):
            with patch(
                "app.workers.concilio_worker._record_opinion",
                side_effect=Exception("BD connection error"),
            ):
                ok = await _process_domain(
                    self._FAKE_REVIEW_ID, "data", self._FAKE_SQL
                )

        self.assertFalse(ok)

    async def test_all_9_domains_can_be_processed(self):
        """Los 9 dominios deben poder procesarse sin error."""
        fake_llm_response = '{"verdict": "approve", "score": 75, "reasoning": "OK"}'

        results = []
        for domain in _DOMAINS:
            with patch(
                "app.workers.concilio_worker._call_ollama_generate_sync",
                return_value={"raw_response": fake_llm_response},
            ):
                with patch("app.workers.concilio_worker._record_opinion"):
                    ok = await _process_domain(
                        self._FAKE_REVIEW_ID, domain, self._FAKE_SQL
                    )
                    results.append(ok)

        self.assertTrue(all(results), "Los 9 dominios deben procesarse con éxito")


# ════════════════════════════════════════════════════════════════════════════
# 5. Test _process_review — gather paralelo de N dominios
# ════════════════════════════════════════════════════════════════════════════


class TestProcessReview(unittest.IsolatedAsyncioTestCase):
    """Verifica que _process_review lanza N coroutines en paralelo."""

    _FAKE_REVIEW_ID = "22222222-2222-2222-2222-222222222222"
    _FAKE_SQL = "CREATE INDEX IX_test ON test_table (col1);"

    async def test_all_9_domains_called_in_parallel(self):
        """Con los 9 dominios pending, asyncio.gather debe lanzar 9 coroutines."""
        domain_calls = []

        async def fake_process_domain(review_id, domain, sql):
            domain_calls.append(domain)
            return True

        with patch(
            "app.workers.concilio_worker._fetch_review_sql_content",
            return_value=self._FAKE_SQL,
        ):
            with patch(
                "app.workers.concilio_worker._fetch_pending_domains",
                return_value=list(_DOMAINS),
            ):
                with patch(
                    "app.workers.concilio_worker._process_domain",
                    side_effect=fake_process_domain,
                ):
                    await _process_review(self._FAKE_REVIEW_ID, "453")

        self.assertEqual(len(domain_calls), 9, "Deben procesarse los 9 dominios")
        self.assertEqual(set(domain_calls), set(_DOMAINS), "Deben cubrirse todos los dominios")

    async def test_subset_domains_pending(self):
        """Si solo 3 dominios están pending, solo se procesan esos 3."""
        pending = ["engineering", "quality", "security"]
        domain_calls = []

        async def fake_process_domain(review_id, domain, sql):
            domain_calls.append(domain)
            return True

        with patch(
            "app.workers.concilio_worker._fetch_review_sql_content",
            return_value=self._FAKE_SQL,
        ):
            with patch(
                "app.workers.concilio_worker._fetch_pending_domains",
                return_value=pending,
            ):
                with patch(
                    "app.workers.concilio_worker._process_domain",
                    side_effect=fake_process_domain,
                ):
                    await _process_review(self._FAKE_REVIEW_ID, "453")

        self.assertEqual(len(domain_calls), 3)
        self.assertEqual(set(domain_calls), set(pending))

    async def test_empty_sql_content_skips(self):
        """Si sql_content es vacío, no se llama a _process_domain."""
        with patch(
            "app.workers.concilio_worker._fetch_review_sql_content",
            return_value="",
        ):
            with patch(
                "app.workers.concilio_worker._process_domain"
            ) as mock_pd:
                await _process_review(self._FAKE_REVIEW_ID, "453")

        mock_pd.assert_not_called()

    async def test_no_pending_domains_skips(self):
        """Si no hay dominios pending, no se llama a _process_domain."""
        with patch(
            "app.workers.concilio_worker._fetch_review_sql_content",
            return_value=self._FAKE_SQL,
        ):
            with patch(
                "app.workers.concilio_worker._fetch_pending_domains",
                return_value=[],
            ):
                with patch(
                    "app.workers.concilio_worker._process_domain"
                ) as mock_pd:
                    await _process_review(self._FAKE_REVIEW_ID, "453")

        mock_pd.assert_not_called()

    async def test_one_domain_failure_does_not_abort_others(self):
        """Si un dominio falla, los demás continúan (return_exceptions=True)."""
        call_count = {"ok": 0, "error": 0}

        async def fake_process_domain(review_id, domain, sql):
            if domain == "security":
                raise Exception("Fallo simulado en security")
            call_count["ok"] += 1
            return True

        with patch(
            "app.workers.concilio_worker._fetch_review_sql_content",
            return_value=self._FAKE_SQL,
        ):
            with patch(
                "app.workers.concilio_worker._fetch_pending_domains",
                return_value=list(_DOMAINS),
            ):
                with patch(
                    "app.workers.concilio_worker._process_domain",
                    side_effect=fake_process_domain,
                ):
                    # No debe lanzar excepción
                    await _process_review(self._FAKE_REVIEW_ID, "453")

        self.assertEqual(call_count["ok"], 8, "Los 8 dominios buenos deben completarse")


# ════════════════════════════════════════════════════════════════════════════
# 6. Test concilio_worker_loop — ciclo único mock + DISABLED
# ════════════════════════════════════════════════════════════════════════════


class TestConcilioWorkerLoop(unittest.IsolatedAsyncioTestCase):
    """Verifica el ciclo principal del worker."""

    async def test_loop_disabled_returns_immediately(self):
        """Si CONCILIO_WORKER_ENABLED=False el loop termina sin tocar BD."""
        with patch("app.workers.concilio_worker.CONCILIO_WORKER_ENABLED", False):
            with patch(
                "app.workers.concilio_worker._fetch_pending_reviews"
            ) as mock_fetch:
                await concilio_worker_loop()
                mock_fetch.assert_not_called()

    async def test_single_cycle_processes_review(self):
        """Simula 1 review pending → verifica que _process_review se llama."""
        fake_reviews = [
            {
                "review_request_id": "33333333-3333-3333-3333-333333333333",
                "migration_version": "453",
                "migration_path": "F:/PaverOS/database/migrations/V453_test.sql",
                "status": "reviewing",
                "pending_opinions": 9,
            }
        ]

        process_review_calls = []

        async def fake_process_review(review_id, migration_version):
            process_review_calls.append(review_id)

        cycle_count = {"n": 0}

        def fake_fetch_reviews():
            cycle_count["n"] += 1
            if cycle_count["n"] == 1:
                return fake_reviews
            # Segunda llamada → cola vacía → CancelledError para terminar el loop
            raise asyncio.CancelledError()

        with patch("app.workers.concilio_worker.CONCILIO_WORKER_ENABLED", True):
            with patch(
                "app.workers.concilio_worker._fetch_pending_reviews",
                side_effect=fake_fetch_reviews,
            ):
                with patch(
                    "app.workers.concilio_worker._process_review",
                    side_effect=fake_process_review,
                ):
                    with patch("asyncio.sleep", new_callable=AsyncMock):
                        with pytest.raises(asyncio.CancelledError):
                            await concilio_worker_loop()

        self.assertEqual(len(process_review_calls), 1)
        self.assertEqual(
            process_review_calls[0],
            "33333333-3333-3333-3333-333333333333",
        )

    async def test_loop_empty_queue_sleeps(self):
        """Cola vacía → no llama a _process_review y duerme."""
        cycle_count = {"n": 0}

        def fake_fetch_reviews():
            cycle_count["n"] += 1
            if cycle_count["n"] == 1:
                return []
            raise asyncio.CancelledError()

        with patch("app.workers.concilio_worker.CONCILIO_WORKER_ENABLED", True):
            with patch(
                "app.workers.concilio_worker._fetch_pending_reviews",
                side_effect=fake_fetch_reviews,
            ):
                with patch(
                    "app.workers.concilio_worker._process_review"
                ) as mock_process:
                    with patch("asyncio.sleep", new_callable=AsyncMock) as mock_sleep:
                        with pytest.raises(asyncio.CancelledError):
                            await concilio_worker_loop()

        mock_process.assert_not_called()
        mock_sleep.assert_called()  # debe dormir cuando cola vacía

    async def test_loop_bd_timeout_backsoff(self):
        """Timeout en fetch BD → worker hace backoff y continúa (no rompe)."""
        call_count = {"n": 0}

        def fake_fetch_reviews():
            call_count["n"] += 1
            if call_count["n"] == 1:
                raise asyncio.TimeoutError()
            # Segunda llamada → CancelledError para salir
            raise asyncio.CancelledError()

        with patch("app.workers.concilio_worker.CONCILIO_WORKER_ENABLED", True):
            with patch(
                "app.workers.concilio_worker._fetch_pending_reviews",
                side_effect=fake_fetch_reviews,
            ):
                with patch("asyncio.sleep", new_callable=AsyncMock):
                    # El loop no debe romper con TimeoutError — aplica backoff
                    with pytest.raises(asyncio.CancelledError):
                        await concilio_worker_loop()

        # Debe haber llamado fetch 2 veces (timeout + CancelledError)
        self.assertGreaterEqual(call_count["n"], 1)


# ════════════════════════════════════════════════════════════════════════════
# 7. Test constantes y configuración
# ════════════════════════════════════════════════════════════════════════════


class TestConcilioWorkerConstants(unittest.TestCase):
    """Verifica que las constantes del worker son correctas."""

    def test_9_domains_defined(self):
        self.assertEqual(len(_DOMAINS), 9)

    def test_all_expected_domains_present(self):
        expected = {
            "engineering", "quality", "maintenance", "commercial",
            "finance", "hr", "security", "data", "ai",
        }
        self.assertEqual(set(_DOMAINS), expected)

    def test_model_has_default(self):
        self.assertIsInstance(CONCILIO_MODEL, str)
        self.assertGreater(len(CONCILIO_MODEL), 0)

    def test_domains_tuple_not_mutable(self):
        """_DOMAINS es tuple para evitar mutaciones accidentales."""
        self.assertIsInstance(_DOMAINS, tuple)


# ════════════════════════════════════════════════════════════════════════════
# Comprobación mitocondrial (diagnóstico manual — no automatizado)
# ════════════════════════════════════════════════════════════════════════════
#
# Para verificar el worker contra BD real + Ollama:
#
#   1. Pre-condición: encolar una review de prueba
#      EXEC ai.sp_concilio_enqueue_review
#        @migration_version = 'test001',
#        @migration_path    = N'test_manual',
#        @sql_content       = N'SELECT 1 AS ok',
#        @requested_by      = NULL;
#
#   2. Verificar que está en cola:
#      SELECT * FROM ai.v_concilio_pending;
#
#   3. Arrancar backend:
#      cd F:/PaverOS/backend && python -m uvicorn app.main:app --port 8005
#
#   4. Esperar ~60s y verificar:
#      SELECT * FROM ai.v_concilio_pending;     -- debe quedar vacío
#      SELECT * FROM ai.v_concilio_recent;      -- debe tener 1 row con aggregate
#      SELECT expert_domain, verdict, score     -- 9 rows con verdicts reales
#      FROM ai.concilio_expert_opinions
#      WHERE review_request_id = '<id-de-test>';
#
# ════════════════════════════════════════════════════════════════════════════


if __name__ == "__main__":
    unittest.main(verbosity=2)
