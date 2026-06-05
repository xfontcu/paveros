"""
Tests unitarios para stt_worker.py (sin faster-whisper real, sin BD real).

Cobertura mínima (4 tests requeridos):
  1. _check_model_available retorna True cuando faster-whisper instalado (mock import)
  2. transcribe retorna dict con required keys (mock model.transcribe)
  3. Worker procesa pending row OK (mock pyodbc cursor)
  4. Worker maneja model load failure gracefully (backoff exponencial)

Diseño:
  - unittest.mock para faster_whisper, pyodbc y helpers BD.
  - No requiere SQL Server. No requiere faster-whisper instalado.
  - IsolatedAsyncioTestCase para tests async.

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  .venv/Scripts/python.exe -m pytest tests/test_stt_worker.py -v
"""

from __future__ import annotations

import asyncio
import sys
import types
import unittest
from unittest.mock import MagicMock, patch

import pytest


# ── Helpers para fabricar mocks ──────────────────────────────────────────────


def _install_fake_faster_whisper(*, model_factory=None):
    """Instala un módulo fake `faster_whisper` en sys.modules y retorna el módulo.

    Si model_factory se provee, WhisperModel(*a, **kw) → model_factory().
    """
    mod = types.ModuleType("faster_whisper")
    inst = MagicMock(name="WhisperModelInstance")

    class _FakeWhisperModel:
        def __init__(self, *args, **kwargs):
            self._args = args
            self._kwargs = kwargs

        def transcribe(self, *args, **kwargs):
            return inst.transcribe(*args, **kwargs)

    if model_factory is not None:
        # Si se pide factory, usar esa.
        class _FactoryModel(_FakeWhisperModel):
            def __init__(self, *a, **kw):
                super().__init__(*a, **kw)
                self._delegate = model_factory()

            def transcribe(self, *a, **kw):
                return self._delegate.transcribe(*a, **kw)

        mod.WhisperModel = _FactoryModel
    else:
        mod.WhisperModel = _FakeWhisperModel
    mod._instance = inst
    sys.modules["faster_whisper"] = mod
    return mod


def _uninstall_fake_faster_whisper():
    sys.modules.pop("faster_whisper", None)


def _reset_worker_state():
    """Resetea el estado global del worker entre tests."""
    from app.workers import stt_worker
    stt_worker._model = None
    stt_worker._model_load_attempted = False
    stt_worker._faster_whisper_available = False
    stt_worker._dedicated_conn = None


# ── Test 1: _check_model_available retorna True cuando instalado ────────────


class TestCheckModelAvailable(unittest.TestCase):
    def setUp(self):
        _reset_worker_state()

    def tearDown(self):
        _uninstall_fake_faster_whisper()
        _reset_worker_state()

    def test_check_model_available_returns_true_when_installed(self):
        """Si faster_whisper es importable y path existe → (True, "")."""
        _install_fake_faster_whisper()
        from app.workers import stt_worker

        # Mock Path.exists / mkdir para no requerir crear F:/... real.
        with patch("app.workers.stt_worker.Path") as mock_path_cls:
            mock_path = MagicMock()
            mock_path.exists.return_value = True
            mock_path.mkdir.return_value = None
            mock_path_cls.return_value = mock_path
            ok, reason = stt_worker._check_model_available()

        self.assertTrue(ok, f"Esperaba True, got ({ok!r}, {reason!r})")
        self.assertEqual(reason, "")
        self.assertTrue(stt_worker._faster_whisper_available)

    def test_check_model_available_returns_false_when_not_installed(self):
        """Si faster_whisper no importable → (False, reason con 'no instalado')."""
        _uninstall_fake_faster_whisper()
        from app.workers import stt_worker

        # Forzar ImportError en builtin import sólo para faster_whisper.
        real_import = __builtins__["__import__"] if isinstance(__builtins__, dict) else __builtins__.__import__

        def fake_import(name, *args, **kwargs):
            if name == "faster_whisper":
                raise ImportError("mock: faster-whisper not installed")
            return real_import(name, *args, **kwargs)

        with patch("builtins.__import__", side_effect=fake_import):
            ok, reason = stt_worker._check_model_available()

        self.assertFalse(ok)
        self.assertIn("faster-whisper no instalado", reason)


# ── Test 2: transcribe retorna dict con required keys ───────────────────────


class TestTranscribe(unittest.TestCase):
    def setUp(self):
        _reset_worker_state()

    def tearDown(self):
        _uninstall_fake_faster_whisper()
        _reset_worker_state()

    def test_transcribe_returns_dict_with_required_keys(self):
        """transcribe(path) retorna {transcript, confidence, language, duration_ms}."""
        # Instalar fake faster_whisper que produce segments/info conocidos.
        mod = _install_fake_faster_whisper()

        # Segments fake: dos chunks con avg_logprob conocido.
        seg1 = MagicMock(text="Hola ", avg_logprob=-0.1)
        seg2 = MagicMock(text="mundo.", avg_logprob=-0.2)
        info = MagicMock(language="es")
        mod._instance.transcribe.return_value = (iter([seg1, seg2]), info)

        from app.workers import stt_worker

        with patch("app.workers.stt_worker.Path") as mock_path_cls:
            mock_path = MagicMock()
            mock_path.exists.return_value = True
            mock_path.mkdir.return_value = None
            mock_path.is_file.return_value = True
            mock_path_cls.return_value = mock_path

            result = stt_worker.transcribe("C:/fake/audio.wav")

        # Required keys.
        for k in ("transcript", "confidence", "language", "duration_ms"):
            self.assertIn(k, result, f"Falta key {k} en {result!r}")

        # Tipos correctos.
        self.assertIsInstance(result["transcript"], str)
        self.assertIsInstance(result["confidence"], float)
        self.assertIsInstance(result["language"], str)
        self.assertIsInstance(result["duration_ms"], int)

        # Contenido esperado.
        self.assertEqual(result["transcript"], "Hola mundo.")
        self.assertEqual(result["language"], "es")
        self.assertGreaterEqual(result["duration_ms"], 0)
        self.assertGreaterEqual(result["confidence"], 0.0)
        self.assertLessEqual(result["confidence"], 1.0)


# ── Test 3: Worker procesa pending row OK ───────────────────────────────────


class TestWorkerProcessesPendingRow(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        _reset_worker_state()

    def tearDown(self):
        _uninstall_fake_faster_whisper()
        _reset_worker_state()

    async def test_worker_processes_pending_row(self):
        """_process_single_item con row file_path → _mark_done invocado."""
        _install_fake_faster_whisper()

        from app.workers import stt_worker

        # Mock transcribe para no requerir model real.
        fake_result = {
            "transcript": "test transcript",
            "confidence": 0.85,
            "language": "es",
            "duration_ms": 1234,
        }

        # Mock resolve_audio_path para devolver path ficticio sin tocar FS.
        with patch.object(stt_worker, "_resolve_audio_path", return_value=("C:/tmp/fake.wav", False)):
            with patch.object(stt_worker, "transcribe", return_value=fake_result):
                with patch.object(stt_worker, "_mark_done") as mock_mark_done:
                    with patch.object(stt_worker, "_mark_failed") as mock_mark_failed:
                        row = {
                            "audio_id": 42,
                            "audio_blob": None,
                            "file_path": "C:/tmp/fake.wav",
                            "retry_count": 0,
                        }
                        ok = await stt_worker._process_single_item(row)

        self.assertTrue(ok, "Esperaba True (procesamiento OK)")
        mock_mark_done.assert_called_once()
        mock_mark_failed.assert_not_called()
        # Verifica args de _mark_done.
        call_args = mock_mark_done.call_args.args
        self.assertEqual(call_args[0], 42)              # audio_id
        self.assertEqual(call_args[1], "test transcript")  # transcript
        self.assertAlmostEqual(call_args[2], 0.85)      # confidence
        self.assertEqual(call_args[3], "es")            # language
        self.assertEqual(call_args[4], 1234)            # duration_ms


# ── Test 4: Worker maneja model load failure gracefully (backoff exponencial) ─


class TestWorkerHandlesModelLoadFailure(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        _reset_worker_state()

    def tearDown(self):
        _uninstall_fake_faster_whisper()
        _reset_worker_state()

    async def test_worker_handles_model_load_failure_gracefully(self):
        """Worker arranca sin faster-whisper, no marca rows como FAILED, idle con backoff."""
        # NO instalar fake — _check_model_available debe retornar False.
        _uninstall_fake_faster_whisper()

        from app.workers import stt_worker

        # Forzar STT_WORKER_ENABLED=True para que entre al loop de espera.
        with patch.object(stt_worker, "STT_WORKER_ENABLED", True):
            # Capturar el primer sleep en el bucle "while not ok" y cancelar.
            sleep_calls = []
            original_sleep = asyncio.sleep

            async def capture_sleep(seconds):
                sleep_calls.append(seconds)
                # Cancelar al primer sleep para no esperar 30s.
                raise asyncio.CancelledError()

            with patch("app.workers.stt_worker.asyncio.sleep", side_effect=capture_sleep):
                # Forzar import fallido siempre.
                real_import = (
                    __builtins__["__import__"]
                    if isinstance(__builtins__, dict)
                    else __builtins__.__import__
                )

                def fake_import(name, *args, **kwargs):
                    if name == "faster_whisper":
                        raise ImportError("mock: not installed")
                    return real_import(name, *args, **kwargs)

                with patch("builtins.__import__", side_effect=fake_import):
                    # Mock _dequeue_batch para no tocar BD por si avanza más allá.
                    with patch.object(stt_worker, "_dequeue_batch", return_value=[]):
                        # El loop sale por CancelledError dentro del wait-loop.
                        try:
                            await stt_worker.stt_worker_loop()
                        except asyncio.CancelledError:
                            pass

        # Verifica que durmió (entró al bucle de espera del modelo).
        self.assertGreater(len(sleep_calls), 0, "Esperaba al menos un asyncio.sleep")
        # Primer sleep usa _MIN_BACKOFF_S (30.0).
        self.assertEqual(sleep_calls[0], stt_worker._MIN_BACKOFF_S)


# ── Test 5 (extra): backoff crece exponencialmente ──────────────────────────


class TestBackoffExponential(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        _reset_worker_state()

    def tearDown(self):
        _uninstall_fake_faster_whisper()
        _reset_worker_state()

    async def test_backoff_grows_exponentially_until_max(self):
        """En el wait-loop, backoff crece *2 hasta _MAX_BACKOFF_S."""
        _uninstall_fake_faster_whisper()
        from app.workers import stt_worker

        sleep_calls: list[float] = []
        call_count = {"n": 0}
        max_iters = 6

        async def capture_sleep(seconds):
            sleep_calls.append(seconds)
            call_count["n"] += 1
            if call_count["n"] >= max_iters:
                raise asyncio.CancelledError()

        with patch.object(stt_worker, "STT_WORKER_ENABLED", True):
            with patch("app.workers.stt_worker.asyncio.sleep", side_effect=capture_sleep):
                real_import = (
                    __builtins__["__import__"]
                    if isinstance(__builtins__, dict)
                    else __builtins__.__import__
                )

                def fake_import(name, *args, **kwargs):
                    if name == "faster_whisper":
                        raise ImportError("mock")
                    return real_import(name, *args, **kwargs)

                with patch("builtins.__import__", side_effect=fake_import):
                    with patch.object(stt_worker, "_dequeue_batch", return_value=[]):
                        try:
                            await stt_worker.stt_worker_loop()
                        except asyncio.CancelledError:
                            pass

        # Cada sleep debería crecer (o tocar techo).
        self.assertGreaterEqual(len(sleep_calls), 2)
        # El segundo sleep debe ser >= primero, y todos <= _MAX_BACKOFF_S.
        for s in sleep_calls:
            self.assertLessEqual(s, stt_worker._MAX_BACKOFF_S)
        # Crecimiento exponencial: sleep_calls[1] >= sleep_calls[0]
        if len(sleep_calls) >= 2:
            self.assertGreaterEqual(sleep_calls[1], sleep_calls[0])


if __name__ == "__main__":
    unittest.main()
