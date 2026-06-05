"""
Tests endpoints STT (Speech-to-Text) — V710 speech.heard_audio
Sonnet-VV 2026-06-03.

Cubre:
  - POST /stt/upload          (upload + smart_code via SP)
  - GET  /stt/{audio_id}      (404 inexistente)
  - GET  /stt/                (filtros, exclude DELETED)
  - DELETE /stt/{audio_id}    (soft delete + audit_ledger)

Sin conexión BD real — todo con MagicMock (mismo patrón que
test_components_mdct_endpoints.py).
"""
import unittest
from datetime import datetime, timezone
from unittest.mock import AsyncMock, MagicMock

from fastapi import HTTPException

# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────


def _make_db(query_side_effect=None, non_query_return=None):
    """Crea un Database mock con execute_query / execute_non_query.

    query_side_effect puede ser:
      - lista de listas (cada llamada devuelve la siguiente lista)
      - lista plana → única respuesta
      - None → no se configura
    """
    db = MagicMock()
    if isinstance(query_side_effect, list) and query_side_effect and isinstance(query_side_effect[0], list):
        db.execute_query.side_effect = query_side_effect
    elif query_side_effect is not None:
        db.execute_query.return_value = query_side_effect
    db.execute_non_query.return_value = non_query_return
    return db


def _make_user(
    staff_id="11111111-1111-1111-1111-111111111111",
    company_id="22222222-2222-2222-2222-222222222222",
    department_id="33333333-3333-3333-3333-333333333333",
    email="vv@paver.es",
):
    return {
        "staff_id": staff_id,
        "user_id": staff_id,
        "company_id": company_id,
        "department_id": department_id,
        "email": email,
        "security_level": 3,
    }


def _make_upload_file(filename="op.wav", content=b"RIFFxxxxWAVE", content_type="audio/wav"):
    uf = MagicMock()
    uf.filename = filename
    uf.content_type = content_type
    uf.read = AsyncMock(return_value=content)
    return uf


# ─────────────────────────────────────────────────────────────────────────────
# Import módulo bajo test
# ─────────────────────────────────────────────────────────────────────────────


def _import_route_module():
    from app.api.routes import stt as mod
    return mod


# ─────────────────────────────────────────────────────────────────────────────
# 1. POST /stt/upload
# ─────────────────────────────────────────────────────────────────────────────


class TestSTTUpload(unittest.IsolatedAsyncioTestCase):
    """POST /stt/upload — validaciones + INSERT + smart_code."""

    def setUp(self):
        self.mod = _import_route_module()
        self.user = _make_user()

    async def test_upload_returns_201_with_smart_code(self):
        """WAV pequeño valido → devuelve audio_id + smart_code STT-YYYYMMDD-NNNNNN."""
        now = datetime.now(timezone.utc)
        db = _make_db(query_side_effect=[
            [{"smart_code": "STT-20260603-000001"}],  # sp_next_smart_code
            [{  # INSERT OUTPUT
                "audio_id": 42,
                "smart_code": "STT-20260603-000001",
                "processing_status": "PENDING",
                "recorded_at": now,
            }],
        ])
        file = _make_upload_file(content=b"RIFF" + b"X" * 100, content_type="audio/wav")

        result = await self.mod.upload_audio(file=file, db=db, current_user=self.user)

        self.assertEqual(result.audio_id, 42)
        self.assertEqual(result.smart_code, "STT-20260603-000001")
        self.assertEqual(result.processing_status, "PENDING")
        self.assertEqual(result.recorded_at, now)

        # Verificar sp_next_smart_code se ejecutó
        first_call_sql = db.execute_query.call_args_list[0][0][0]
        self.assertIn("speech.sp_next_smart_code", first_call_sql)

        # Verificar INSERT pasa audio_blob (no NULL) y file_path NULL
        insert_sql = db.execute_query.call_args_list[1][0][0]
        self.assertIn("INSERT INTO speech.heard_audio", insert_sql)
        self.assertIn("audio_blob", insert_sql)
        self.assertIn("OUTPUT inserted", insert_sql)

    async def test_upload_rejects_invalid_content_type_400(self):
        """Content-Type text/plain → 400 antes de leer payload."""
        db = MagicMock()
        file = _make_upload_file(content_type="text/plain")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_audio(file=file, db=db, current_user=self.user)

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Content-Type", ctx.exception.detail)
        # NO debería haber llamado a BD
        db.execute_query.assert_not_called()

    async def test_upload_rejects_file_too_large_413(self):
        """Audio > 5MB → 413 Request Entity Too Large."""
        db = MagicMock()
        big = b"X" * (5 * 1024 * 1024 + 1)  # 5MB + 1 byte
        file = _make_upload_file(content=big, content_type="audio/wav")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_audio(file=file, db=db, current_user=self.user)

        self.assertEqual(ctx.exception.status_code, 413)
        self.assertIn("5MB", ctx.exception.detail)
        db.execute_query.assert_not_called()

    async def test_upload_rejects_empty_audio_400(self):
        """Audio vacío (0 bytes) → 400."""
        db = MagicMock()
        file = _make_upload_file(content=b"", content_type="audio/wav")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_audio(file=file, db=db, current_user=self.user)

        self.assertEqual(ctx.exception.status_code, 400)
        db.execute_query.assert_not_called()

    async def test_upload_accepts_mp3(self):
        """audio/mpeg (mp3) → 201, audio_format = mp3."""
        now = datetime.now(timezone.utc)
        db = _make_db(query_side_effect=[
            [{"smart_code": "STT-20260603-000002"}],
            [{
                "audio_id": 43,
                "smart_code": "STT-20260603-000002",
                "processing_status": "PENDING",
                "recorded_at": now,
            }],
        ])
        file = _make_upload_file(filename="op.mp3", content=b"ID3" + b"Y" * 200, content_type="audio/mpeg")

        result = await self.mod.upload_audio(file=file, db=db, current_user=self.user)
        self.assertEqual(result.audio_id, 43)

        # Verificar audio_format propagado al INSERT
        insert_params = db.execute_query.call_args_list[1][0][1]
        self.assertIn("mp3", insert_params)


# ─────────────────────────────────────────────────────────────────────────────
# 2. GET /stt/{audio_id}
# ─────────────────────────────────────────────────────────────────────────────


class TestSTTGetAudio(unittest.IsolatedAsyncioTestCase):
    """GET /stt/{audio_id} — detalle + 404."""

    def setUp(self):
        self.mod = _import_route_module()
        self.user = _make_user()

    async def test_get_audio_returns_404_when_not_found(self):
        """RLS filtra o audio inexistente → 404."""
        db = _make_db(query_side_effect=[])

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.get_audio(audio_id=999, db=db, current_user=self.user)

        self.assertEqual(ctx.exception.status_code, 404)
        self.assertIn("999", ctx.exception.detail)

        # Verificar que la query excluye DELETED
        sql_called = db.execute_query.call_args[0][0]
        self.assertIn("DELETED", sql_called)
        self.assertIn("<>", sql_called)  # NOT EQUAL

    async def test_get_audio_returns_full_detail(self):
        """Audio existe DONE → devuelve transcript + confidence + duration_ms."""
        now = datetime.now(timezone.utc)
        db = MagicMock()
        # Primera execute_query: SELECT detail. Segunda (audit log): no-op.
        db.execute_query.return_value = [{
            "audio_id": 10,
            "smart_code": "STT-20260603-000010",
            "processing_status": "DONE",
            "recorded_at": now,
            "audio_format": "wav",
            "duration_ms": 1500,
            "sample_rate": 16000,
            "transcript": "Pedido recambio M-2395",
            "confidence": 0.9234,
            "language": "es",
            "error_message": None,
            "retry_count": 0,
            "file_path": None,
            "created_at": now,
            "modified_at": now,
        }]
        db.execute_non_query.return_value = None

        result = await self.mod.get_audio(audio_id=10, db=db, current_user=self.user)

        self.assertEqual(result.audio_id, 10)
        self.assertEqual(result.transcript, "Pedido recambio M-2395")
        self.assertEqual(result.processing_status, "DONE")
        self.assertEqual(result.duration_ms, 1500)


# ─────────────────────────────────────────────────────────────────────────────
# 3. GET /stt/ (recent)
# ─────────────────────────────────────────────────────────────────────────────


class TestSTTListRecent(unittest.IsolatedAsyncioTestCase):
    """GET /stt/ — listado paginado RLS auto + filtros."""

    def setUp(self):
        self.mod = _import_route_module()
        self.user = _make_user()

    async def test_recent_filters_DELETED_out(self):
        """SQL incluye 'processing_status <> DELETED' siempre."""
        now = datetime.now(timezone.utc)
        db = _make_db(query_side_effect=[[
            {
                "audio_id": 1, "smart_code": "STT-20260603-000001",
                "recorded_at": now, "transcript": "hola",
                "confidence": 0.95, "processing_status": "DONE",
            },
            {
                "audio_id": 2, "smart_code": "STT-20260603-000002",
                "recorded_at": now, "transcript": None,
                "confidence": None, "processing_status": "PENDING",
            },
        ]])

        result = await self.mod.list_recent(
            limit=20, status_filter=None, db=db, current_user=self.user,
        )

        self.assertEqual(len(result), 2)
        sql = db.execute_query.call_args[0][0]
        self.assertIn("DELETED", sql)
        self.assertIn("<>", sql)
        self.assertIn("ORDER BY recorded_at DESC", sql)

    async def test_recent_status_filter_validated(self):
        """status='INVALID' → 400 sin ejecutar BD."""
        db = MagicMock()

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.list_recent(
                limit=20, status_filter="INVALID", db=db, current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        db.execute_query.assert_not_called()

    async def test_recent_status_done_filter_applied(self):
        """status='DONE' → SQL incluye 'processing_status = ?' con DONE."""
        db = _make_db(query_side_effect=[[]])

        result = await self.mod.list_recent(
            limit=5, status_filter="done", db=db, current_user=self.user,
        )

        self.assertEqual(result, [])
        sql = db.execute_query.call_args[0][0]
        self.assertIn("processing_status = ?", sql)
        params = db.execute_query.call_args[0][1]
        self.assertIn("DONE", params)


# ─────────────────────────────────────────────────────────────────────────────
# 4. DELETE /stt/{audio_id}
# ─────────────────────────────────────────────────────────────────────────────


class TestSTTDelete(unittest.IsolatedAsyncioTestCase):
    """DELETE /stt/{audio_id} — soft delete + audit_ledger."""

    def setUp(self):
        self.mod = _import_route_module()
        self.user = _make_user()

    async def test_delete_soft_deletes_and_logs_audit(self):
        """DELETE → UPDATE processing_status='DELETED' + audit_ledger INSERT."""
        db = MagicMock()
        # 1ª execute_query: pre-check existe + status != DELETED
        db.execute_query.return_value = [
            {"audio_id": 7, "processing_status": "DONE"},
        ]
        db.execute_non_query.return_value = None

        result = await self.mod.delete_audio(audio_id=7, db=db, current_user=self.user)

        self.assertEqual(result.audio_id, 7)
        self.assertIsNotNone(result.deleted_at)
        self.assertEqual(result.deleted_by, self.user["email"])

        # Verificar que execute_non_query se llamó al menos 2 veces: UPDATE + audit
        self.assertGreaterEqual(db.execute_non_query.call_count, 2)

        # Verificar UPDATE sets processing_status='DELETED'
        update_sql = db.execute_non_query.call_args_list[0][0][0]
        self.assertIn("UPDATE speech.heard_audio", update_sql)
        self.assertIn("DELETED", update_sql)

        # Verificar audit_ledger INSERT
        audit_sql = db.execute_non_query.call_args_list[1][0][0]
        self.assertIn("audit_ledger", audit_sql)
        audit_params = db.execute_non_query.call_args_list[1][0][1]
        self.assertIn("DELETE", audit_params)
        self.assertIn("heard_audio", audit_params)
        self.assertIn("speech", audit_params)

    async def test_delete_returns_404_when_not_found(self):
        db = _make_db(query_side_effect=[[]])  # pre-check vacío

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.delete_audio(audio_id=999, db=db, current_user=self.user)

        self.assertEqual(ctx.exception.status_code, 404)

    async def test_delete_returns_404_when_already_deleted(self):
        """Si ya estaba DELETED → 404 (idempotencia API)."""
        db = MagicMock()
        db.execute_query.return_value = [
            {"audio_id": 7, "processing_status": "DELETED"},
        ]

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.delete_audio(audio_id=7, db=db, current_user=self.user)

        self.assertEqual(ctx.exception.status_code, 404)
        # No debe haber llamado UPDATE
        db.execute_non_query.assert_not_called()


# ─────────────────────────────────────────────────────────────────────────────
# 5. Constantes
# ─────────────────────────────────────────────────────────────────────────────


class TestSTTConstants(unittest.TestCase):
    """Verificación constantes _VALID_CONTENT_TYPES y _MAX_FILE_SIZE_BYTES."""

    def setUp(self):
        self.mod = _import_route_module()

    def test_max_file_size_is_5mb(self):
        self.assertEqual(self.mod._MAX_FILE_SIZE_BYTES, 5 * 1024 * 1024)

    def test_valid_content_types_includes_wav_mp3(self):
        self.assertIn("audio/wav", self.mod._VALID_CONTENT_TYPES)
        self.assertIn("audio/x-wav", self.mod._VALID_CONTENT_TYPES)
        self.assertIn("audio/mpeg", self.mod._VALID_CONTENT_TYPES)

    def test_router_prefix_is_stt(self):
        self.assertEqual(self.mod.router.prefix, "/stt")


if __name__ == "__main__":
    unittest.main()
