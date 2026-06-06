"""
Backfill embeddings — popula ai.embeddings desde corpus PaverOS.

Actualmente: 828 vectores (sub-poblado).
Target: ~10K vectores cubriendo:
  - docs/biblias/*.md
  - docs/adr/ADR-*.md
  - audits/*.md
  - enjambre/<empresa>/<caja>/experts/BIBLIA_*.md
  - enjambre/<empresa>/<caja>/runbooks/*.md

Cada documento se chunkea (~1000 tokens) + genera embedding vía Ollama
/api/embeddings model=paverbd-experts:7b (dim 3584).

Idempotente: SHA-256 chunk → skip si ya existe en ai.embeddings.

Uso:
  python backfill_embeddings_corpus.py --dry-run
  python backfill_embeddings_corpus.py --apply
  python backfill_embeddings_corpus.py --apply --source biblias  # subset
"""
from __future__ import annotations
import argparse
import hashlib
import logging
import sys
import time
from pathlib import Path
from typing import Iterator

import httpx
import pyodbc

logger = logging.getLogger(__name__)

CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)

OLLAMA_URL = "http://localhost:11434/api/embeddings"
EMBEDDING_MODEL = "paverbd-experts:7b"
CHUNK_SIZE_CHARS = 2000  # ~500 tokens
CHUNK_OVERLAP_CHARS = 200

CORPUS_SOURCES = {
    "biblias": "F:/PaverOS/docs/biblias",
    "adrs": "F:/PaverOS/docs/adr",
    "audits": "F:/PaverOS/audits",
    "enjambre_experts": "F:/PaverOS/GrupoPaver/docs/enjambre-contracts",
    "enjambre_runbooks": "F:/PaverOS/GrupoPaver/docs/enjambre-contracts",
}


def _chunk_text(text: str) -> Iterator[str]:
    """Yields overlapping chunks de ~2000 chars."""
    if len(text) <= CHUNK_SIZE_CHARS:
        yield text
        return
    pos = 0
    while pos < len(text):
        end = min(pos + CHUNK_SIZE_CHARS, len(text))
        # Break at sentence end if possible
        if end < len(text):
            for delim in ["\n\n", ". ", "\n"]:
                last_break = text.rfind(delim, pos, end)
                if last_break > pos + 500:
                    end = last_break + len(delim)
                    break
        yield text[pos:end]
        pos = end - CHUNK_OVERLAP_CHARS if end < len(text) else end


def _hash_chunk(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _embedding_already_exists(cn, content_hash: str) -> bool:
    cur = cn.cursor()
    try:
        cur.execute("SELECT 1 FROM ai.embeddings WHERE content_hash = ?", (content_hash,))
        return cur.fetchone() is not None
    except Exception:
        return False


def _ollama_embed(text: str) -> list[float] | None:
    try:
        with httpx.Client(timeout=30.0) as client:
            r = client.post(OLLAMA_URL, json={"model": EMBEDDING_MODEL, "prompt": text})
            if r.status_code == 200:
                return r.json().get("embedding")
    except Exception as exc:
        logger.debug("Ollama embed fail: %s", type(exc).__name__)
    return None


def _persist_embedding(cn, source_path: str, chunk_index: int, content: str,
                      content_hash: str, embedding: list[float]) -> bool:
    """Inserta en ai.embeddings."""
    cur = cn.cursor()
    try:
        cur.execute(
            """INSERT INTO ai.embeddings
                (id, entity_type, entity_id, content_text, content_hash,
                 embedding_vector, model_name, created_at)
               VALUES (NEWID(), 'corpus_doc', ?, ?, ?, ?, ?, GETDATE())""",
            (
                f"{source_path}#{chunk_index}",
                content[:4000],  # truncar para NVARCHAR
                content_hash,
                str(embedding),  # JSON-like
                EMBEDDING_MODEL,
            ),
        )
        cn.commit()
        return True
    except Exception as exc:
        logger.debug("Insert ai.embeddings fail: %s", type(exc).__name__)
        cn.rollback()
        return False


def _iter_corpus_files(source_key: str | None) -> Iterator[Path]:
    """Yields archivos .md a procesar."""
    sources = [source_key] if source_key else list(CORPUS_SOURCES.keys())

    for src in sources:
        base = Path(CORPUS_SOURCES.get(src, ""))
        if not base.exists():
            continue

        if src == "biblias":
            yield from base.glob("*.md")
        elif src == "adrs":
            yield from base.glob("ADR-*.md")
        elif src == "audits":
            yield from base.rglob("*.md")
        elif src == "enjambre_experts":
            yield from base.rglob("experts/BIBLIA_*.md")
        elif src == "enjambre_runbooks":
            yield from base.rglob("runbooks/*.md")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", default=None,
                        choices=list(CORPUS_SOURCES.keys()),
                        help="Solo una fuente")
    g = parser.add_mutually_exclusive_group()
    g.add_argument("--dry-run", action="store_true", default=True)
    g.add_argument("--apply", action="store_true")
    args = parser.parse_args()

    apply = args.apply

    print(f"Mode: {'APPLY' if apply else 'DRY-RUN'}")
    print(f"Source: {args.source or 'ALL'}")
    print(f"Ollama: {OLLAMA_URL} model={EMBEDDING_MODEL}")
    print()

    if apply:
        cn = pyodbc.connect(CONN_STR, timeout=30)
    else:
        cn = None

    total_files = 0
    total_chunks = 0
    total_embedded = 0
    total_skipped = 0
    total_errors = 0
    started = time.time()

    for f in _iter_corpus_files(args.source):
        if not f.is_file():
            continue
        total_files += 1
        try:
            text = f.read_text(encoding="utf-8")
        except Exception:
            total_errors += 1
            continue

        for i, chunk in enumerate(_chunk_text(text)):
            total_chunks += 1
            ch = _hash_chunk(chunk)

            if apply:
                if _embedding_already_exists(cn, ch):
                    total_skipped += 1
                    continue
                emb = _ollama_embed(chunk)
                if emb is None:
                    total_errors += 1
                    continue
                if _persist_embedding(cn, str(f), i, chunk, ch, emb):
                    total_embedded += 1
            else:
                if total_chunks % 50 == 0:
                    print(f"  [DRY] {f.name} chunk {i}")

        if apply and total_embedded % 100 == 0 and total_embedded > 0:
            elapsed = time.time() - started
            rate = total_embedded / elapsed
            print(f"  Progress: {total_embedded} embeddings · {rate:.1f}/sec")

    elapsed = time.time() - started
    print()
    print(f"{'=' * 60}")
    print(f"Files procesados: {total_files}")
    print(f"Chunks generados: {total_chunks}")
    if apply:
        print(f"Embedded nuevo:   {total_embedded}")
        print(f"Skipped existente: {total_skipped}")
        print(f"Errors:           {total_errors}")
        print(f"Time:             {elapsed:.1f}s ({total_embedded/elapsed:.1f} emb/sec)")
    print(f"{'=' * 60}")

    if cn:
        cn.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
