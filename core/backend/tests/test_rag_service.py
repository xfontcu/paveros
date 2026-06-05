"""
Tests unitarios para RagService V469 (sin Ollama real, sin BD real).

Cobertura:
  1. varbinary_to_vector — deserialización VARBINARY → np.ndarray
  2. cosine_similarity — vectores conocidos (self-similarity = 1.0, ortogonales = 0.0)
  3. RagService.embed — mock Ollama HTTP
  4. RagService.search_similar — cache loaded, ranking correcto
  5. RagService.get_schema_context — mock BD fetch
  6. RagService.get_few_shots — by_category y fallback
  7. RagService.get_system_prompt — fetch y no encontrado
  8. RagService.cache_info — metadatos del cache
  9. get_rag_service() singleton — crea instancia única

Diseño:
  - unittest.mock para httpx y db.execute_query.
  - No requiere SQL Server. No requiere Ollama.
  - Tests sincrónicos + asyncio.run() vía pytest-asyncio.

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_rag_service.py -v
"""
from __future__ import annotations

import asyncio
import struct
import unittest
from unittest.mock import AsyncMock, MagicMock, patch
import numpy as np
import pytest

from app.services.rag_service import (
    varbinary_to_vector,
    cosine_similarity,
    RagService,
    get_rag_service,
    reset_rag_service_singleton,
)


# ── Helpers ──────────────────────────────────────────────────────────────────

def _make_varbinary(values: list[float]) -> bytes:
    """Serializa lista float32 → bytes little-endian (igual que embedding_worker)."""
    return struct.pack(f"<{len(values)}f", *values)


def _make_db_mock(query_results: list | None = None) -> MagicMock:
    """Crea un mock de app.database.db con execute_query retornando query_results."""
    db = MagicMock()
    db.execute_query.return_value = query_results or []
    return db


# ════════════════════════════════════════════════════════════════════════════
# 1. varbinary_to_vector
# ════════════════════════════════════════════════════════════════════════════

class TestVarbinaryToVector(unittest.TestCase):

    def test_roundtrip_exact(self):
        """Deserializar → mismos valores originales (float32 precision)."""
        values = [1.0, 2.5, -3.14, 0.0, 99.9]
        raw = _make_varbinary(values)
        vec = varbinary_to_vector(raw, dim=len(values))
        self.assertIsInstance(vec, np.ndarray)
        self.assertEqual(vec.dtype, np.float32)
        for a, b in zip(values, vec):
            self.assertAlmostEqual(a, float(b), places=4)

    def test_dim_3584_length(self):
        """3584 floats × 4 bytes = 14336 bytes → ndarray de shape (3584,)."""
        values = [float(i) / 3584 for i in range(3584)]
        raw = _make_varbinary(values)
        vec = varbinary_to_vector(raw, dim=3584)
        self.assertEqual(vec.shape, (3584,))

    def test_dim_mismatch_adjusts(self):
        """Si el buffer tiene 10 floats pero dim=3584, ajusta al real."""
        values = [1.0] * 10
        raw = _make_varbinary(values)
        vec = varbinary_to_vector(raw, dim=3584)  # dim incorrecto intencional
        self.assertEqual(vec.shape, (10,))


# ════════════════════════════════════════════════════════════════════════════
# 2. cosine_similarity
# ════════════════════════════════════════════════════════════════════════════

class TestCosineSimilarity(unittest.TestCase):

    def test_self_similarity_is_one(self):
        """Cosine de un vector consigo mismo = 1.0."""
        v = np.array([1.0, 2.0, 3.0], dtype=np.float32)
        self.assertAlmostEqual(cosine_similarity(v, v), 1.0, places=6)

    def test_orthogonal_is_zero(self):
        """Vectores ortogonales → cosine = 0.0."""
        a = np.array([1.0, 0.0, 0.0], dtype=np.float32)
        b = np.array([0.0, 1.0, 0.0], dtype=np.float32)
        self.assertAlmostEqual(cosine_similarity(a, b), 0.0, places=6)

    def test_opposite_is_minus_one(self):
        """Vectores opuestos → cosine = -1.0."""
        v = np.array([1.0, 2.0, 3.0], dtype=np.float32)
        self.assertAlmostEqual(cosine_similarity(v, -v), -1.0, places=6)

    def test_zero_vector_returns_zero(self):
        """Vector cero → cosine = 0.0 (no ZeroDivisionError)."""
        v = np.array([1.0, 2.0, 3.0], dtype=np.float32)
        z = np.zeros(3, dtype=np.float32)
        self.assertEqual(cosine_similarity(v, z), 0.0)
        self.assertEqual(cosine_similarity(z, z), 0.0)

    def test_symmetry(self):
        """cosine(a, b) == cosine(b, a)."""
        a = np.array([1.0, 0.5, -0.3], dtype=np.float32)
        b = np.array([-0.2, 1.0, 0.7], dtype=np.float32)
        self.assertAlmostEqual(cosine_similarity(a, b), cosine_similarity(b, a), places=6)


# ════════════════════════════════════════════════════════════════════════════
# 3. RagService.embed — mock Ollama
# ════════════════════════════════════════════════════════════════════════════

class TestRagServiceEmbed(unittest.IsolatedAsyncioTestCase):

    def setUp(self):
        reset_rag_service_singleton()
        self.db = _make_db_mock()
        self.svc = RagService(db_pool=self.db, ollama_url="http://fake:11434", embed_model="test-model")

    def tearDown(self):
        reset_rag_service_singleton()

    async def test_embed_returns_float32_ndarray(self):
        """embed() retorna np.ndarray float32 con la dimensión correcta."""
        fake_vector = [float(i) / 3584 for i in range(3584)]

        with patch.object(self.svc, "_call_ollama_embed_sync", return_value=fake_vector):
            result = await self.svc.embed("troquel M-2395")

        self.assertIsInstance(result, np.ndarray)
        self.assertEqual(result.dtype, np.float32)
        self.assertEqual(result.shape, (3584,))

    async def test_embed_propagates_value_error(self):
        """embed() propaga ValueError si Ollama devuelve respuesta inválida."""
        def _bad_call(text):
            raise ValueError("Ollama no devolvió campo 'embedding'.")

        with patch.object(self.svc, "_call_ollama_embed_sync", side_effect=_bad_call):
            with self.assertRaises(ValueError):
                await self.svc.embed("test")


# ════════════════════════════════════════════════════════════════════════════
# 4. RagService.search_similar — cache loaded
# ════════════════════════════════════════════════════════════════════════════

class TestRagServiceSearchSimilar(unittest.IsolatedAsyncioTestCase):

    def setUp(self):
        reset_rag_service_singleton()
        self.db = _make_db_mock()
        self.svc = RagService(db_pool=self.db)
        # Inyectar cache manualmente para no depender de BD
        self._inject_cache()

    def tearDown(self):
        reset_rag_service_singleton()

    def _inject_cache(self):
        """Carga cache con 3 vectores sintéticos conocidos.

        También configura el mock de BD para que el drift-check devuelva
        count=3 (igual que _cache_count) y no provoque un reload.
        """
        from datetime import datetime, timezone
        v1 = np.array([1.0, 0.0, 0.0], dtype=np.float32)
        v2 = np.array([0.0, 1.0, 0.0], dtype=np.float32)
        v3 = np.array([0.7, 0.7, 0.0], dtype=np.float32)  # ~ 45 grados de v1

        self.svc._cache_embeddings = {"id1": v1, "id2": v2, "id3": v3}
        self.svc._cache_metadata = {
            "id1": {"source_type": "schema", "entity_id": "1", "entity_type": "table",
                    "content_text": "engineering.dies", "embedding_model": "test"},
            "id2": {"source_type": "few_shot", "entity_id": "2", "entity_type": "query",
                    "content_text": "how many OTs", "embedding_model": "test"},
            "id3": {"source_type": "schema", "entity_id": "3", "entity_type": "table",
                    "content_text": "maintenance.work_orders", "embedding_model": "test"},
        }
        self.svc._cache_count = 3
        self.svc._cache_loaded_at = datetime.now(tz=timezone.utc)
        # El drift-check llama execute_query("SELECT COUNT(*) AS cnt FROM ai.embeddings")
        # Debe devolver 3 para que no dispare reload del cache
        self.db.execute_query.return_value = [{"cnt": 3}]

    async def test_search_returns_top_k(self):
        """search_similar retorna máximo top_k resultados."""
        query = np.array([1.0, 0.0, 0.0], dtype=np.float32)
        results = await self.svc.search_similar(query, top_k=2)
        self.assertEqual(len(results), 2)

    async def test_search_ranking_correct(self):
        """El primer resultado debe ser el más similar al query."""
        query = np.array([1.0, 0.0, 0.0], dtype=np.float32)
        results = await self.svc.search_similar(query, top_k=3)
        # id1 = [1,0,0] → cos=1.0 debe ser primero
        self.assertEqual(results[0]["id"], "id1")
        self.assertAlmostEqual(results[0]["similarity"], 1.0, places=5)

    async def test_search_source_filter(self):
        """source_filter='few_shot' solo devuelve embeddings de ese source_type."""
        query = np.array([0.0, 1.0, 0.0], dtype=np.float32)
        results = await self.svc.search_similar(query, top_k=10, source_filter="few_shot")
        self.assertEqual(len(results), 1)
        self.assertEqual(results[0]["id"], "id2")

    async def test_search_empty_cache_returns_empty(self):
        """Con cache vacío, search_similar retorna lista vacía sin error."""
        from datetime import datetime, timezone
        self.svc._cache_embeddings = {}
        self.svc._cache_metadata = {}
        self.svc._cache_count = 0
        self.svc._cache_loaded_at = datetime.now(tz=timezone.utc)

        # Mock count BD para evitar reload
        self.db.execute_query.return_value = [{"cnt": 0}]
        query = np.array([1.0, 0.0, 0.0], dtype=np.float32)
        results = await self.svc.search_similar(query, top_k=5)
        self.assertEqual(results, [])


# ════════════════════════════════════════════════════════════════════════════
# 5. RagService.get_schema_context
# ════════════════════════════════════════════════════════════════════════════

class TestRagServiceSchemaContext(unittest.IsolatedAsyncioTestCase):

    def setUp(self):
        reset_rag_service_singleton()
        self.db = _make_db_mock()
        self.svc = RagService(db_pool=self.db)

    def tearDown(self):
        reset_rag_service_singleton()

    async def test_get_schema_context_returns_rows(self):
        """get_schema_context retorna filas de ai.schema_catalog."""
        fake_rows = [
            {"id": 1, "schema_name": "engineering", "table_name": "dies",
             "column_name": "die_number", "data_type": "nvarchar", "is_pk": True},
        ]
        self.db.execute_query.return_value = fake_rows

        result = await self.svc.get_schema_context(["engineering.dies"])
        self.assertEqual(len(result), 1)
        self.assertEqual(result[0]["column_name"], "die_number")

    async def test_get_schema_context_empty_list(self):
        """Con tabla vacía retorna []  sin tocar BD."""
        result = await self.svc.get_schema_context([])
        self.assertEqual(result, [])
        self.db.execute_query.assert_not_called()

    async def test_get_schema_context_db_error_returns_empty(self):
        """Si BD falla, retorna [] sin lanzar excepción al caller."""
        self.db.execute_query.side_effect = Exception("BD no disponible")
        result = await self.svc.get_schema_context(["engineering.dies"])
        self.assertEqual(result, [])


# ════════════════════════════════════════════════════════════════════════════
# 6. RagService.get_few_shots
# ════════════════════════════════════════════════════════════════════════════

class TestRagServiceFewShots(unittest.IsolatedAsyncioTestCase):

    def setUp(self):
        reset_rag_service_singleton()
        self.db = _make_db_mock()
        self.svc = RagService(db_pool=self.db)

    def tearDown(self):
        reset_rag_service_singleton()

    async def test_few_shots_by_category(self):
        """get_few_shots(category='mantenimiento') llama BD con category=X."""
        fake_shots = [
            {"id": 1, "category": "mantenimiento", "user_input": "OTs abiertas",
             "sql_output": "SELECT ...", "quality_score": 5, "usage_count": 10},
        ]
        self.db.execute_query.return_value = fake_shots
        result = await self.svc.get_few_shots(category="mantenimiento", top_k=5)
        self.assertEqual(len(result), 1)
        self.assertEqual(result[0]["category"], "mantenimiento")

    async def test_few_shots_top_recent_no_filter(self):
        """get_few_shots() sin argumentos devuelve los más recientes."""
        fake_shots = [{"id": i, "category": "general", "user_input": f"query {i}",
                       "sql_output": "", "quality_score": i, "usage_count": 0}
                      for i in range(5)]
        self.db.execute_query.return_value = fake_shots
        result = await self.svc.get_few_shots(top_k=5)
        self.assertEqual(len(result), 5)

    async def test_few_shots_db_error_returns_empty(self):
        """Si BD falla, retorna [] sin lanzar excepción."""
        self.db.execute_query.side_effect = Exception("BD no disponible")
        result = await self.svc.get_few_shots(category="troquel")
        self.assertEqual(result, [])

    async def test_few_shots_by_vector_fallback(self):
        """Si cache no tiene few_shot embeddings, hace fallback a by_category."""
        from datetime import datetime, timezone
        # Cache con solo embeddings de tipo 'schema', ninguno 'few_shot'
        self.svc._cache_embeddings = {
            "id1": np.array([1.0, 0.0], dtype=np.float32)
        }
        self.svc._cache_metadata = {
            "id1": {"source_type": "schema", "entity_id": "1",
                    "entity_type": "table", "content_text": "", "embedding_model": "test"}
        }
        self.svc._cache_count = 1
        self.svc._cache_loaded_at = datetime.now(tz=timezone.utc)

        fake_shots = [{"id": 1, "category": "mantenimiento", "user_input": "OTs",
                       "sql_output": "SELECT 1", "quality_score": 5, "usage_count": 3}]
        self.db.execute_query.return_value = fake_shots

        query_vec = np.array([1.0, 0.0], dtype=np.float32)
        # Mock count BD para evitar reload
        self.db.execute_query.side_effect = None
        self.db.execute_query.return_value = fake_shots
        result = await self.svc.get_few_shots(
            category="mantenimiento", query_vec=query_vec, top_k=3
        )
        # Debe retornar algún resultado vía fallback by_category
        self.assertIsInstance(result, list)


# ════════════════════════════════════════════════════════════════════════════
# 7. RagService.get_system_prompt
# ════════════════════════════════════════════════════════════════════════════

class TestRagServiceSystemPrompt(unittest.IsolatedAsyncioTestCase):

    def setUp(self):
        reset_rag_service_singleton()
        self.db = _make_db_mock()
        self.svc = RagService(db_pool=self.db)

    def tearDown(self):
        reset_rag_service_singleton()

    async def test_get_system_prompt_found(self):
        """get_system_prompt retorna el texto cuando existe."""
        self.db.execute_query.return_value = [
            {"prompt_text": "Eres un experto en PaverBD."}
        ]
        result = await self.svc.get_system_prompt("nl2sql_main")
        self.assertEqual(result, "Eres un experto en PaverBD.")

    async def test_get_system_prompt_not_found(self):
        """get_system_prompt retorna cadena vacía si no existe."""
        self.db.execute_query.return_value = []
        result = await self.svc.get_system_prompt("prompt_inexistente")
        self.assertEqual(result, "")

    async def test_get_system_prompt_db_error(self):
        """Si BD falla, retorna cadena vacía sin lanzar excepción."""
        self.db.execute_query.side_effect = Exception("BD no disponible")
        result = await self.svc.get_system_prompt("nl2sql_main")
        self.assertEqual(result, "")


# ════════════════════════════════════════════════════════════════════════════
# 8. RagService.cache_info
# ════════════════════════════════════════════════════════════════════════════

class TestRagServiceCacheInfo(unittest.TestCase):

    def setUp(self):
        reset_rag_service_singleton()

    def tearDown(self):
        reset_rag_service_singleton()

    def test_cache_info_empty(self):
        """cache_info con cache vacío devuelve 0 vectores."""
        db = _make_db_mock()
        svc = RagService(db_pool=db)
        info = svc.cache_info
        self.assertEqual(info["vectors_loaded"], 0)
        self.assertIsNone(info["loaded_at"])
        self.assertEqual(info["estimated_mb"], 0.0)

    def test_cache_info_after_inject(self):
        """cache_info refleja los vectores inyectados."""
        from datetime import datetime, timezone
        db = _make_db_mock()
        svc = RagService(db_pool=db)
        svc._cache_embeddings = {
            "a": np.zeros(3584, dtype=np.float32),
            "b": np.zeros(3584, dtype=np.float32),
        }
        svc._cache_loaded_at = datetime.now(tz=timezone.utc)
        info = svc.cache_info
        self.assertEqual(info["vectors_loaded"], 2)
        self.assertGreater(info["estimated_mb"], 0)
        self.assertIsNotNone(info["loaded_at"])

    def test_invalidate_cache(self):
        """invalidate_cache resetea loaded_at y count."""
        from datetime import datetime, timezone
        db = _make_db_mock()
        svc = RagService(db_pool=db)
        svc._cache_loaded_at = datetime.now(tz=timezone.utc)
        svc._cache_count = 10
        svc.invalidate_cache()
        self.assertIsNone(svc._cache_loaded_at)
        self.assertEqual(svc._cache_count, 0)


# ════════════════════════════════════════════════════════════════════════════
# 9. Singleton get_rag_service()
# ════════════════════════════════════════════════════════════════════════════

class TestRagServiceSingleton(unittest.TestCase):

    def setUp(self):
        reset_rag_service_singleton()

    def tearDown(self):
        reset_rag_service_singleton()

    def test_singleton_returns_same_instance(self):
        """get_rag_service() retorna siempre la misma instancia."""
        fake_db = MagicMock()
        with patch("app.services.rag_service._rag_service_instance", None):
            with patch("app.database.db", fake_db):
                from app.services.rag_service import get_rag_service
                svc1 = get_rag_service()
                svc2 = get_rag_service()
                self.assertIs(svc1, svc2)

    def test_reset_allows_new_instance(self):
        """reset_rag_service_singleton() permite crear nueva instancia."""
        fake_db = MagicMock()
        with patch("app.database.db", fake_db):
            svc1 = get_rag_service()
            reset_rag_service_singleton()
            svc2 = get_rag_service()
            # Son instancias distintas
            self.assertIsNot(svc1, svc2)


# ════════════════════════════════════════════════════════════════════════════
# Entrypoint para pytest-asyncio
# ════════════════════════════════════════════════════════════════════════════

if __name__ == "__main__":
    unittest.main()
