"""
debug_embedding_worker.py — Diagnóstico manual embedding worker (V457, 2026-05-24)

Ejecuta UNA iteración completa sin loop infinito:
1. Dequeue 1 item de ai.embedding_queue
2. Llama Ollama
3. Serializa vector
4. Llama sp_mark_embedding_done (con execute_non_query)
5. Verifica que ai.embeddings tiene +1 fila

Uso:
    cd F:/PaverOS/backend
    python scripts/debug_embedding_worker.py

NO requiere backend corriendo. Accede directamente a BD y Ollama.
"""

from __future__ import annotations

import struct
import sys
import time

sys.path.insert(0, str(__import__("pathlib").Path(__file__).resolve().parent.parent))

import httpx

from app.database import db

OLLAMA_URL = "http://127.0.0.1:11434"
EMBEDDING_MODEL = "paverbd-experts:7b"
EXPECTED_DIMS = 3584


def step(label: str) -> None:
    print(f"\n{'='*60}")
    print(f"  {label}")
    print(f"{'='*60}")


def ok(msg: str) -> None:
    print(f"  [OK] {msg}")


def fail(msg: str) -> None:
    print(f"  [FAIL] {msg}")
    sys.exit(1)


def warn(msg: str) -> None:
    print(f"  [WARN] {msg}")


# ── Paso 0: Estado inicial ────────────────────────────────────────────────────

step("0. Estado inicial ai.embedding_queue y ai.embeddings")
rows_init = db.execute_query(
    "SELECT status, COUNT(*) as cnt FROM ai.embedding_queue GROUP BY status"
)
for r in rows_init:
    print(f"  embedding_queue status={r['status']} count={r['cnt']}")

emb_init = db.execute_query("SELECT COUNT(*) as cnt FROM ai.embeddings")[0]["cnt"]
print(f"  ai.embeddings rows = {emb_init}")


# ── Paso 1: Dequeue 1 item ────────────────────────────────────────────────────

step("1. Dequeue 1 item via sp_dequeue_for_processing")
t0 = time.monotonic()
rows = db.execute_query(
    "EXEC ai.sp_dequeue_for_processing @batch_size = ?",
    (1,),
)
elapsed = time.monotonic() - t0
print(f"  Tiempo dequeue: {elapsed:.3f}s")
print(f"  Rows returned: {len(rows)}")

if not rows:
    warn("Cola vacía — no hay items pending. Verifica que V457 hizo el reset.")
    sys.exit(0)

row = rows[0]
print(f"  Row keys: {list(row.keys())}")

queue_id = row.get("queue_id") or row.get("id")
text_content = row.get("text_content") or row.get("content") or ""

print(f"  queue_id = {queue_id!r}  type={type(queue_id).__name__}")
print(f"  text_content[:80] = {text_content[:80]!r}")

if not queue_id:
    fail("queue_id es None/vacío. El SP devuelve columna 'id', no 'queue_id'.")

if isinstance(queue_id, int):
    fail(
        f"queue_id es int ({queue_id!r}) — BUG: BD devuelve UNIQUEIDENTIFIER como str, "
        "pyodbc debería devolver str UUID. Revisar pyodbc version."
    )

ok(f"queue_id={queue_id!r} es str UUID correcto")

if not text_content.strip():
    fail("text_content vacío — no se puede generar embedding.")

ok(f"text_content OK ({len(text_content)} chars)")


# ── Paso 2: Verificar estado 'processing' en BD ───────────────────────────────

step("2. Verificar que el item está en status='processing' en BD")
check = db.execute_query(
    "SELECT id, status, retry_count FROM ai.embedding_queue WHERE id = ?",
    (queue_id,),
)
if not check:
    fail(f"Item {queue_id} no encontrado en BD tras dequeue.")
r_check = check[0]
print(f"  status={r_check['status']}  retry_count={r_check['retry_count']}")
if r_check["status"] != "processing":
    warn(f"status esperado='processing', actual={r_check['status']!r}")
else:
    ok("status='processing' correcto")


# ── Paso 3: Llamar Ollama ─────────────────────────────────────────────────────

step(f"3. Llamar Ollama model={EMBEDDING_MODEL}")
t0 = time.monotonic()
try:
    with httpx.Client(timeout=httpx.Timeout(connect=10.0, read=60.0, write=10.0, pool=5.0)) as client:
        resp = client.post(
            f"{OLLAMA_URL}/api/embeddings",
            json={"model": EMBEDDING_MODEL, "prompt": text_content},
        )
        resp.raise_for_status()
        data = resp.json()
except Exception as e:
    fail(f"Error llamando Ollama: {type(e).__name__}: {e}")

elapsed_ollama = time.monotonic() - t0
embedding = data.get("embedding", [])

print(f"  HTTP status: {resp.status_code}")
print(f"  Tiempo Ollama: {elapsed_ollama:.3f}s")
print(f"  Embedding dims: {len(embedding)}")

if not embedding:
    fail("Ollama devolvió vector vacío.")

if len(embedding) != EXPECTED_DIMS:
    warn(f"Dims={len(embedding)} != esperado={EXPECTED_DIMS}. Continuando.")

ok(f"Ollama OK — {len(embedding)} dims en {elapsed_ollama:.3f}s")


# ── Paso 4: Serializar vector ─────────────────────────────────────────────────

step("4. _vector_to_varbinary (float32 little-endian)")
embedding_bytes = struct.pack(f"<{len(embedding)}f", *embedding)
expected_bytes = len(embedding) * 4
expected_dims_back = len(embedding_bytes) // 4  # float32 = 4 bytes

print(f"  len(embedding)       = {len(embedding)}")
print(f"  len(embedding_bytes) = {len(embedding_bytes)}  (esperado={expected_bytes})")
print(f"  dims reconstruidos   = {expected_dims_back}  (bytes/4, float32)")
print(f"  dims incorrecto SP v = {len(embedding_bytes) // 8}  (bytes/8, float64 — bug original)")
print(f"  type(embedding_bytes)= {type(embedding_bytes).__name__}")

if len(embedding_bytes) != expected_bytes:
    fail(f"Serialización incorrecta: {len(embedding_bytes)} bytes, esperado {expected_bytes}.")

ok(f"Serialización OK — {len(embedding_bytes)} bytes")


# ── Paso 5: Llamar sp_mark_embedding_done (execute_non_query) ─────────────────

step("5. Llamar sp_mark_embedding_done via execute_non_query")
t0 = time.monotonic()
try:
    rowcount = db.execute_non_query(
        "EXEC ai.sp_mark_embedding_done @queue_id = ?, @embedding_vector = ?, @model_name = ?",
        (queue_id, embedding_bytes, EMBEDDING_MODEL),
    )
    elapsed_sp = time.monotonic() - t0
    print(f"  rowcount={rowcount}  tiempo={elapsed_sp:.3f}s")
    ok("sp_mark_embedding_done OK")
except Exception as e:
    fail(f"sp_mark_embedding_done FALLÓ: {type(e).__name__}: {e}")


# ── Paso 6: Verificar ai.embeddings y queue status ───────────────────────────

step("6. Verificar resultado en BD")
check2 = db.execute_query(
    "SELECT id, status, processed_at FROM ai.embedding_queue WHERE id = ?",
    (queue_id,),
)
if check2:
    rc2 = check2[0]
    print(f"  embedding_queue status={rc2['status']}  processed_at={rc2['processed_at']}")
    if rc2["status"] == "done":
        ok("queue item marcado 'done'")
    else:
        warn(f"queue item status={rc2['status']!r} (esperado 'done')")

emb_after = db.execute_query(
    "SELECT COUNT(*) as cnt, MAX(created_at) as last_at FROM ai.embeddings"
)[0]
emb_count = emb_after["cnt"]
print(f"  ai.embeddings rows     = {emb_count}  (antes={emb_init})")
print(f"  ai.embeddings last_at  = {emb_after['last_at']}")

if emb_count > emb_init:
    ok(f"ai.embeddings aumentó de {emb_init} a {emb_count}")
else:
    fail(
        f"ai.embeddings NO aumentó (sigue en {emb_count}). "
        "Revisar sp_mark_embedding_done o el MERGE."
    )

# Verificar embedding guardado
emb_row = db.execute_query(
    """SELECT source_table, source_id, source_field, embedding_model,
              embedding_dimensions, DATALENGTH(embedding_vector) as vec_bytes
       FROM ai.embeddings
       ORDER BY created_at DESC
       OFFSET 0 ROWS FETCH NEXT 1 ROWS ONLY"""
)
if emb_row:
    er = emb_row[0]
    print(f"\n  Embedding guardado:")
    print(f"    source_table={er['source_table']} source_id={er['source_id']}")
    print(f"    embedding_model={er['embedding_model']}")
    print(f"    embedding_dimensions={er['embedding_dimensions']}  vec_bytes={er['vec_bytes']}")
    if er['embedding_dimensions'] == len(embedding):
        ok(f"embedding_dimensions={er['embedding_dimensions']} correcto (float32 fix V457)")
    else:
        warn(f"embedding_dimensions={er['embedding_dimensions']} != {len(embedding)}")


# ── Resumen ───────────────────────────────────────────────────────────────────

step("RESUMEN")
print(f"  queue_id procesado : {queue_id}")
print(f"  ai.embeddings antes: {emb_init}")
print(f"  ai.embeddings ahora: {emb_count}")
print(f"  Bug raíz V457      : execute_query→execute_non_query + %d→%s para UUID")
print(f"  SP fix V457        : dims=bytes/4 (float32) en lugar de bytes/8 (float64)")
print()
print("  RESULTADO: OK — embedding worker V457 funciona correctamente.")
