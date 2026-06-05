"""
Pipeline RAG operativo para la caja LLM departamental Paver/Ingenieria.

Conecta el stack Ollama local (puerto 11435) con la caja de conocimiento
del departamento. Implementa indexado vectorial (SQLite + nomic-embed-text),
recuperacion top-k por similitud coseno, capa safety con llama-guard3 y
generacion con paverbd-experts:7b-v3.1.

ADR-036 federacion Flower/FedProx Hub<->Dept se hara en fase posterior;
este modulo trabaja exclusivamente con el corpus local + corpus replicados.

Director Xavier Fontcuberta 2026-06-02 - PaverOS GrupoPaver
"""
from __future__ import annotations

import argparse
import hashlib
import json
import logging
import os
import re
import sqlite3
import struct
import sys
import time
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable, Iterator

import requests

# -----------------------------------------------------------------------------
# Configuracion (constantes del modulo - inmutables, no hay flags de runtime)
# -----------------------------------------------------------------------------
RAIZ_DEPT: Path = Path(r"F:\PaverOS\GrupoPaver\Paver\Ingenieria")
RAIZ_LLM: Path = RAIZ_DEPT / "llm"
RAIZ_CONOCIMIENTO: Path = RAIZ_DEPT / "conocimiento"
DIR_VECTORDB: Path = RAIZ_CONOCIMIENTO / "embeddings-vector-db"
DIR_MEMORIA: Path = RAIZ_CONOCIMIENTO / "memoria"
RUTA_DB: Path = DIR_VECTORDB / "index.db"

# Corpus externos a indexar ademas de conocimiento/ del dept
# Normas/ es SSoT constitucional (DRY: NO duplicar a corpus security/02-normas/from-XX/)
CORPUS_ADICIONALES: list[Path] = [
    Path(r"F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security"),
    Path(r"F:\PaverOS\GrupoPaver\docs\adr"),
    Path(r"F:\PaverOS\GrupoPaver\Normas"),
]

# Ollama endpoint (puerto 11435 obligatorio: 11434 colisiona wslrelay+docker)
OLLAMA_BASE_URL: str = "http://127.0.0.1:11435"
MODELO_EMBEDDINGS: str = "nomic-embed-text:latest"
MODELO_EXPERTOS: str = "paverbd-experts:7b-v3.1"
MODELO_SAFETY: str = "llama-guard3:8b"

# Chunking
TAMANO_CHUNK_OBJETIVO_CHARS: int = 3000  # ~750 tokens objetivo (2-4k chars)
SOLAPAMIENTO_CHARS: int = 200
TOP_K_DEFAULT: int = 5

# Extensiones reconocidas (con su estrategia de split)
EXTENSIONES_MARKDOWN: set[str] = {".md", ".markdown", ".rst", ".txt"}
EXTENSIONES_CODIGO: set[str] = {".py", ".ps1", ".sql", ".sh", ".js", ".ts"}
EXTENSIONES_ESTRUCTURADO: set[str] = {".yaml", ".yml", ".json", ".toml"}
EXTENSIONES_TODAS: set[str] = (
    EXTENSIONES_MARKDOWN | EXTENSIONES_CODIGO | EXTENSIONES_ESTRUCTURADO
)

# Carpetas a ignorar siempre (ruido)
CARPETAS_IGNORADAS: set[str] = {
    ".git",
    "node_modules",
    "__pycache__",
    "embeddings-vector-db",  # nunca indexar la propia DB
    "venv",
    ".venv",
    "dist",
    "build",
}

# Plantilla del prompt RAG (castellano, citas obligatorias)
PROMPT_RAG: str = """Eres un asistente experto en Ingenieria PaverOS. Responde basandote en el contexto recuperado.

Contexto recuperado:
---
{chunks_with_sources}
---

Pregunta: {query}

Reglas:
- Cita la fuente de cada afirmacion como [archivo.md].
- Si el contexto no contiene la respuesta, di "No tengo esa informacion en el corpus".
- Castellano.
- Si la pregunta es sobre seguridad/IoC/incidente, sugiere consultar paverbd-security:8b en lugar de responder tu directamente.
"""

# -----------------------------------------------------------------------------
# Logging (a fichero + stdout)
# -----------------------------------------------------------------------------
DIR_MEMORIA.mkdir(parents=True, exist_ok=True)
LOG_PATH: Path = DIR_MEMORIA / "rag_pipeline.log"

logger = logging.getLogger("rag_pipeline")
logger.setLevel(logging.INFO)
if not logger.handlers:
    fmt = logging.Formatter("%(asctime)s [%(levelname)s] %(message)s")
    fh = logging.FileHandler(LOG_PATH, encoding="utf-8")
    fh.setFormatter(fmt)
    sh = logging.StreamHandler(sys.stdout)
    sh.setFormatter(fmt)
    logger.addHandler(fh)
    logger.addHandler(sh)


# -----------------------------------------------------------------------------
# Tipos
# -----------------------------------------------------------------------------
@dataclass
class Chunk:
    """Fragmento textual con metadatos y posicion en el archivo fuente."""

    source_path: str
    chunk_idx: int
    content: str
    file_type: str
    mod_time: float
    extra: dict[str, Any] = field(default_factory=dict)

    @property
    def content_hash(self) -> str:
        """Hash SHA-256 corto sobre el contenido normalizado."""
        norm = self.content.strip().encode("utf-8")
        return hashlib.sha256(norm).hexdigest()[:16]


@dataclass
class RetrievalResult:
    """Resultado de una busqueda top-k."""

    chunk_id: int
    source_path: str
    chunk_idx: int
    content: str
    similarity: float
    metadata: dict[str, Any]


# -----------------------------------------------------------------------------
# Utilidades embeddings (bytes <-> list[float])
# -----------------------------------------------------------------------------
def _embedding_a_bytes(vec: list[float]) -> bytes:
    """Serializa un embedding como float32 little-endian compacto."""
    return struct.pack(f"<{len(vec)}f", *vec)


def _bytes_a_embedding(buf: bytes) -> list[float]:
    """Deserializa un embedding desde bytes (float32 little-endian)."""
    n = len(buf) // 4
    return list(struct.unpack(f"<{n}f", buf))


def _coseno(a: list[float], b: list[float]) -> float:
    """Similitud coseno entre dos vectores. Devuelve 0.0 si alguno es nulo."""
    if not a or not b or len(a) != len(b):
        return 0.0
    dot = 0.0
    na = 0.0
    nb = 0.0
    for x, y in zip(a, b):
        dot += x * y
        na += x * x
        nb += y * y
    if na == 0.0 or nb == 0.0:
        return 0.0
    return dot / ((na**0.5) * (nb**0.5))


# -----------------------------------------------------------------------------
# Cliente Ollama (sin libs externas, requests + JSON)
# -----------------------------------------------------------------------------
class OllamaClient:
    """Cliente minimo para Ollama HTTP API (embeddings + generate)."""

    def __init__(self, base_url: str = OLLAMA_BASE_URL, timeout: int = 300) -> None:
        self.base_url: str = base_url.rstrip("/")
        self.timeout: int = timeout
        self._session: requests.Session = requests.Session()

    def embed(self, modelo: str, texto: str) -> list[float]:
        """Devuelve el embedding del texto con el modelo dado."""
        url = f"{self.base_url}/api/embeddings"
        payload = {"model": modelo, "prompt": texto}
        resp = self._session.post(url, json=payload, timeout=self.timeout)
        resp.raise_for_status()
        data = resp.json()
        emb = data.get("embedding")
        if not isinstance(emb, list) or not emb:
            raise RuntimeError(
                f"Ollama respondio sin embedding valido: {json.dumps(data)[:200]}"
            )
        return [float(x) for x in emb]

    def generate(
        self,
        modelo: str,
        prompt: str,
        temperature: float = 0.2,
        num_predict: int = 512,
    ) -> str:
        """Genera respuesta no-stream del modelo dado."""
        url = f"{self.base_url}/api/generate"
        payload = {
            "model": modelo,
            "prompt": prompt,
            "stream": False,
            "options": {
                "temperature": temperature,
                "num_predict": num_predict,
            },
        }
        resp = self._session.post(url, json=payload, timeout=self.timeout)
        resp.raise_for_status()
        data = resp.json()
        out = data.get("response", "")
        if not isinstance(out, str):
            raise RuntimeError(
                f"Ollama respondio sin 'response' string: {json.dumps(data)[:200]}"
            )
        return out.strip()


# -----------------------------------------------------------------------------
# Chunking
# -----------------------------------------------------------------------------
_RE_HEADING_MD = re.compile(r"^(#{1,6})\s+.+$", re.MULTILINE)
_RE_BLANK_LINES = re.compile(r"\n\s*\n+")


def _segmentar_por_tamano(
    texto: str,
    tamano_objetivo: int = TAMANO_CHUNK_OBJETIVO_CHARS,
    solapamiento: int = SOLAPAMIENTO_CHARS,
) -> list[str]:
    """Trocea un texto largo respetando paragrafos cuando posible."""
    texto = texto.strip()
    if len(texto) <= tamano_objetivo:
        return [texto] if texto else []

    paragrafos = [p.strip() for p in _RE_BLANK_LINES.split(texto) if p.strip()]
    resultado: list[str] = []
    actual: list[str] = []
    actual_len: int = 0
    for p in paragrafos:
        if actual_len + len(p) + 2 > tamano_objetivo and actual:
            resultado.append("\n\n".join(actual))
            # solapamiento: arrastrar ultimo paragrafo si grande
            if solapamiento > 0 and actual:
                ultimo = actual[-1]
                if len(ultimo) <= solapamiento:
                    actual = [ultimo]
                    actual_len = len(ultimo)
                else:
                    actual = []
                    actual_len = 0
            else:
                actual = []
                actual_len = 0
        actual.append(p)
        actual_len += len(p) + 2
    if actual:
        resultado.append("\n\n".join(actual))

    # Si algun chunk sigue siendo gigante (paragrafo unico), cortar duro
    salida_final: list[str] = []
    for ch in resultado:
        if len(ch) <= tamano_objetivo * 1.5:
            salida_final.append(ch)
        else:
            for i in range(0, len(ch), tamano_objetivo - solapamiento):
                salida_final.append(ch[i : i + tamano_objetivo])
    return [c for c in salida_final if c.strip()]


def _chunks_markdown(texto: str) -> list[str]:
    """Trocea Markdown por encabezados ## (level 2). Fallback por tamano."""
    headings = list(_RE_HEADING_MD.finditer(texto))
    if not headings:
        return _segmentar_por_tamano(texto)

    # Localizar fronteras por encabezado de nivel 2 o superior
    fronteras: list[int] = [0]
    for m in headings:
        nivel = len(m.group(1))
        if nivel <= 2:
            fronteras.append(m.start())
    fronteras.append(len(texto))
    fronteras = sorted(set(fronteras))

    secciones: list[str] = []
    for i in range(len(fronteras) - 1):
        secciones.append(texto[fronteras[i] : fronteras[i + 1]].strip())

    salida: list[str] = []
    for sec in secciones:
        if not sec:
            continue
        if len(sec) <= TAMANO_CHUNK_OBJETIVO_CHARS:
            salida.append(sec)
        else:
            salida.extend(_segmentar_por_tamano(sec))
    return salida


def _chunks_codigo(texto: str) -> list[str]:
    """Trocea codigo por bloques separados por lineas en blanco."""
    bloques = _RE_BLANK_LINES.split(texto)
    bloques = [b.strip() for b in bloques if b.strip()]
    if not bloques:
        return []

    salida: list[str] = []
    buffer: list[str] = []
    buffer_len: int = 0
    for b in bloques:
        if buffer_len + len(b) + 2 > TAMANO_CHUNK_OBJETIVO_CHARS and buffer:
            salida.append("\n\n".join(buffer))
            buffer = []
            buffer_len = 0
        buffer.append(b)
        buffer_len += len(b) + 2
    if buffer:
        salida.append("\n\n".join(buffer))
    # Por si algun bloque solo es enorme
    salida_final: list[str] = []
    for ch in salida:
        if len(ch) <= TAMANO_CHUNK_OBJETIVO_CHARS * 1.5:
            salida_final.append(ch)
        else:
            salida_final.extend(_segmentar_por_tamano(ch))
    return salida_final


def _chunks_estructurado(texto: str, ext: str) -> list[str]:
    """Chunks atomicos por nivel raiz para YAML/JSON; fallback por tamano."""
    try:
        if ext in {".json"}:
            obj = json.loads(texto)
            if isinstance(obj, dict):
                return [
                    json.dumps({k: v}, ensure_ascii=False, indent=2)
                    for k, v in obj.items()
                ]
            if isinstance(obj, list):
                return [json.dumps(item, ensure_ascii=False, indent=2) for item in obj]
    except (json.JSONDecodeError, ValueError):
        pass
    # YAML / TOML / fallback: trocear por tamano (sin dep PyYAML)
    return _segmentar_por_tamano(texto)


def trocear_documento(ruta: Path, contenido: str) -> list[str]:
    """Aplica la estrategia de chunking apropiada segun la extension."""
    ext = ruta.suffix.lower()
    if ext in EXTENSIONES_MARKDOWN:
        return _chunks_markdown(contenido)
    if ext in EXTENSIONES_CODIGO:
        return _chunks_codigo(contenido)
    if ext in EXTENSIONES_ESTRUCTURADO:
        return _chunks_estructurado(contenido, ext)
    # Desconocido: trato como texto plano
    return _segmentar_por_tamano(contenido)


# -----------------------------------------------------------------------------
# Vector store SQLite
# -----------------------------------------------------------------------------
DDL_SCHEMA: str = """
CREATE TABLE IF NOT EXISTS chunks (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    source_path   TEXT    NOT NULL,
    chunk_idx     INTEGER NOT NULL,
    content_hash  TEXT    NOT NULL,
    content       TEXT    NOT NULL,
    embedding     BLOB    NOT NULL,
    file_type     TEXT    NOT NULL,
    mod_time      REAL    NOT NULL,
    metadata      TEXT    NOT NULL,
    created_at    TEXT    NOT NULL,
    UNIQUE (source_path, chunk_idx, content_hash)
);

CREATE INDEX IF NOT EXISTS idx_chunks_source ON chunks(source_path);
CREATE INDEX IF NOT EXISTS idx_chunks_mod ON chunks(mod_time);

CREATE TABLE IF NOT EXISTS sources (
    source_path   TEXT PRIMARY KEY,
    mod_time      REAL NOT NULL,
    last_indexed  TEXT NOT NULL,
    num_chunks    INTEGER NOT NULL,
    file_size     INTEGER NOT NULL
);
"""


def _abrir_db(ruta: Path) -> sqlite3.Connection:
    """Abre/crea la base SQLite con el schema y la funcion coseno registrada."""
    ruta.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(ruta))
    conn.executescript(DDL_SCHEMA)
    conn.commit()
    return conn


# -----------------------------------------------------------------------------
# KnowledgeIndexer
# -----------------------------------------------------------------------------
class KnowledgeIndexer:
    """Recorre carpetas, chunkea, calcula embeddings y los persiste en SQLite.

    Idempotente: usa mod_time + UNIQUE (source_path, chunk_idx, content_hash)
    para evitar duplicados. Detecta cambios por mod_time del archivo y
    re-indexa el documento entero (delete + reinsert) si cambio.
    """

    def __init__(
        self,
        ruta_db: Path = RUTA_DB,
        ollama: OllamaClient | None = None,
        modelo_embeddings: str = MODELO_EMBEDDINGS,
    ) -> None:
        self.ruta_db: Path = ruta_db
        self.ollama: OllamaClient = ollama or OllamaClient()
        self.modelo_embeddings: str = modelo_embeddings
        self._conn: sqlite3.Connection = _abrir_db(self.ruta_db)

    # --- helpers internos
    def _necesita_reindex(self, source_path: str, mod_time: float) -> bool:
        """True si la fuente no esta indexada o cambio su mod_time."""
        row = self._conn.execute(
            "SELECT mod_time FROM sources WHERE source_path = ?",
            (source_path,),
        ).fetchone()
        if row is None:
            return True
        return abs(float(row[0]) - mod_time) > 1e-6

    def _borrar_fuente(self, source_path: str) -> None:
        self._conn.execute(
            "DELETE FROM chunks WHERE source_path = ?", (source_path,)
        )
        self._conn.execute(
            "DELETE FROM sources WHERE source_path = ?", (source_path,)
        )

    def _iterar_archivos(self, raiz: Path) -> Iterator[Path]:
        """Yield archivos validos (extension reconocida) bajo raiz."""
        if not raiz.exists():
            logger.warning("Raiz no existe (skipping): %s", raiz)
            return
        for dirpath, dirnames, filenames in os.walk(raiz):
            # filtrar in-place carpetas ignoradas
            dirnames[:] = [d for d in dirnames if d not in CARPETAS_IGNORADAS]
            for fn in filenames:
                p = Path(dirpath) / fn
                if p.suffix.lower() in EXTENSIONES_TODAS:
                    yield p

    def _leer_archivo(self, ruta: Path) -> str | None:
        """Lee texto UTF-8 (con fallback latin-1 si truena). None si error."""
        try:
            return ruta.read_text(encoding="utf-8", errors="strict")
        except UnicodeDecodeError:
            try:
                return ruta.read_text(encoding="latin-1")
            except Exception as exc:
                logger.warning("No pude leer %s: %s", ruta, exc)
                return None
        except OSError as exc:
            logger.warning("OSError leyendo %s: %s", ruta, exc)
            return None

    # --- API publica
    def indexar_archivo(self, ruta: Path) -> int:
        """Indexa un archivo unico. Devuelve numero de chunks insertados.

        Si el archivo ya esta al dia (mismo mod_time en `sources`), no-op.
        Si cambio, borra chunks previos y reinserta.
        """
        if not ruta.is_file():
            return 0
        source_path = str(ruta.resolve())
        try:
            mod_time = ruta.stat().st_mtime
            file_size = ruta.stat().st_size
        except OSError as exc:
            logger.warning("stat() fallo %s: %s", ruta, exc)
            return 0

        if not self._necesita_reindex(source_path, mod_time):
            return 0

        contenido = self._leer_archivo(ruta)
        if contenido is None or not contenido.strip():
            return 0

        # Borrar chunks previos de este source (puede haber cambiado)
        self._borrar_fuente(source_path)

        chunks_text = trocear_documento(ruta, contenido)
        if not chunks_text:
            return 0

        ext = ruta.suffix.lower()
        ahora_iso = datetime.now(timezone.utc).isoformat()
        insertados = 0
        for idx, txt in enumerate(chunks_text):
            txt_norm = txt.strip()
            if not txt_norm:
                continue
            try:
                vec = self.ollama.embed(self.modelo_embeddings, txt_norm)
            except requests.RequestException as exc:
                logger.error("Embedding fallo (%s chunk=%d): %s", ruta.name, idx, exc)
                continue
            chunk = Chunk(
                source_path=source_path,
                chunk_idx=idx,
                content=txt_norm,
                file_type=ext,
                mod_time=mod_time,
            )
            metadata = {
                "source_path": source_path,
                "chunk_idx": idx,
                "file_type": ext,
                "mod_time": mod_time,
                "file_size": file_size,
            }
            try:
                self._conn.execute(
                    """
                    INSERT INTO chunks
                        (source_path, chunk_idx, content_hash, content,
                         embedding, file_type, mod_time, metadata, created_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        source_path,
                        idx,
                        chunk.content_hash,
                        txt_norm,
                        _embedding_a_bytes(vec),
                        ext,
                        mod_time,
                        json.dumps(metadata, ensure_ascii=False),
                        ahora_iso,
                    ),
                )
                insertados += 1
            except sqlite3.IntegrityError:
                # UNIQUE colision (idempotencia): saltar
                continue

        self._conn.execute(
            """
            INSERT INTO sources (source_path, mod_time, last_indexed, num_chunks, file_size)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(source_path) DO UPDATE SET
                mod_time = excluded.mod_time,
                last_indexed = excluded.last_indexed,
                num_chunks = excluded.num_chunks,
                file_size = excluded.file_size
            """,
            (source_path, mod_time, ahora_iso, insertados, file_size),
        )
        self._conn.commit()
        return insertados

    def indexar_carpeta(self, raiz: Path) -> dict[str, int]:
        """Indexa recursivamente todos los archivos validos bajo `raiz`."""
        total_archivos = 0
        total_chunks = 0
        archivos_skipped = 0
        for ruta in self._iterar_archivos(raiz):
            n = self.indexar_archivo(ruta)
            if n > 0:
                total_archivos += 1
                total_chunks += n
                logger.info("  indexado %s -> %d chunks", ruta, n)
            else:
                archivos_skipped += 1
        return {
            "archivos_indexados": total_archivos,
            "archivos_sin_cambios": archivos_skipped,
            "chunks_insertados": total_chunks,
        }

    def estadisticas(self) -> dict[str, Any]:
        """Resumen del estado actual del indice."""
        n_chunks = self._conn.execute("SELECT COUNT(*) FROM chunks").fetchone()[0]
        n_sources = self._conn.execute("SELECT COUNT(*) FROM sources").fetchone()[0]
        size = self.ruta_db.stat().st_size if self.ruta_db.exists() else 0
        return {
            "chunks": n_chunks,
            "sources": n_sources,
            "db_path": str(self.ruta_db),
            "db_size_bytes": size,
        }

    def cerrar(self) -> None:
        self._conn.close()


# -----------------------------------------------------------------------------
# KnowledgeRetriever
# -----------------------------------------------------------------------------
class KnowledgeRetriever:
    """Recuperador top-k por similitud coseno sobre el vector store."""

    def __init__(
        self,
        ruta_db: Path = RUTA_DB,
        ollama: OllamaClient | None = None,
        modelo_embeddings: str = MODELO_EMBEDDINGS,
    ) -> None:
        self.ruta_db: Path = ruta_db
        self.ollama: OllamaClient = ollama or OllamaClient()
        self.modelo_embeddings: str = modelo_embeddings
        self._conn: sqlite3.Connection = _abrir_db(self.ruta_db)

    def buscar(self, query: str, top_k: int = TOP_K_DEFAULT) -> list[RetrievalResult]:
        """Devuelve los top_k chunks mas similares a la query.

        Implementacion: SELECT all + scoring en Python. Para corpus < 50k
        chunks el coste es despreciable; cuando supere ese umbral conviene
        migrar a sqlite-vec o FAISS.
        """
        if not query.strip():
            return []
        try:
            qvec = self.ollama.embed(self.modelo_embeddings, query)
        except requests.RequestException as exc:
            logger.error("No pude embebir query: %s", exc)
            return []

        cur = self._conn.execute(
            "SELECT id, source_path, chunk_idx, content, embedding, metadata FROM chunks"
        )
        candidatos: list[tuple[float, int, str, int, str, str]] = []
        for cid, src, idx, content, emb_blob, meta_json in cur:
            vec = _bytes_a_embedding(emb_blob)
            sim = _coseno(qvec, vec)
            candidatos.append((sim, cid, src, idx, content, meta_json))

        candidatos.sort(key=lambda t: t[0], reverse=True)
        salida: list[RetrievalResult] = []
        for sim, cid, src, idx, content, meta_json in candidatos[:top_k]:
            try:
                meta = json.loads(meta_json)
            except json.JSONDecodeError:
                meta = {}
            salida.append(
                RetrievalResult(
                    chunk_id=cid,
                    source_path=src,
                    chunk_idx=idx,
                    content=content,
                    similarity=float(sim),
                    metadata=meta,
                )
            )
        return salida

    def cerrar(self) -> None:
        self._conn.close()


# -----------------------------------------------------------------------------
# IngenieriaLLM (composicion: safety + retrieval + generation + log)
# -----------------------------------------------------------------------------
class IngenieriaLLM:
    """Orquestador del flujo RAG completo para la caja Paver/Ingenieria.

    Flujo:
      1. Safety check con llama-guard3:8b (rechaza si 'unsafe').
      2. Retrieval top-k via KnowledgeRetriever.
      3. Generacion con paverbd-experts:7b-v3.1 + prompt RAG.
      4. Log estructurado a conocimiento/memoria/queries.jsonl.
    """

    def __init__(
        self,
        retriever: KnowledgeRetriever | None = None,
        ollama: OllamaClient | None = None,
        modelo_experts: str = MODELO_EXPERTOS,
        modelo_safety: str = MODELO_SAFETY,
        top_k: int = TOP_K_DEFAULT,
    ) -> None:
        self.ollama: OllamaClient = ollama or OllamaClient()
        self.retriever: KnowledgeRetriever = retriever or KnowledgeRetriever(
            ollama=self.ollama
        )
        self.modelo_experts: str = modelo_experts
        self.modelo_safety: str = modelo_safety
        self.top_k: int = top_k
        DIR_MEMORIA.mkdir(parents=True, exist_ok=True)
        self.ruta_log_queries: Path = DIR_MEMORIA / "queries.jsonl"

    # --- pasos individuales (utiles para tests y diagnostico)
    def safety_check(self, query: str) -> tuple[bool, str]:
        """True si la query es 'safe'. Devuelve (ok, raw_response)."""
        try:
            raw = self.ollama.generate(
                modelo=self.modelo_safety,
                prompt=query,
                temperature=0.0,
                num_predict=64,
            )
        except requests.RequestException as exc:
            logger.error("Safety check fallo: %s", exc)
            # Politica conservadora: si la guardia no responde, denegar.
            return False, f"<error: {exc}>"
        lower = raw.lower()
        es_safe = "unsafe" not in lower
        return es_safe, raw

    def _formato_chunks(self, resultados: list[RetrievalResult]) -> str:
        """Renderiza chunks con cita [archivo.md]."""
        if not resultados:
            return "(no se encontraron fragmentos relevantes)"
        partes: list[str] = []
        for r in resultados:
            nombre = Path(r.source_path).name
            partes.append(
                f"[{nombre}] (sim={r.similarity:.3f}, chunk={r.chunk_idx})\n{r.content}"
            )
        return "\n\n---\n\n".join(partes)

    def _log_query(
        self,
        query: str,
        safe: bool,
        safety_raw: str,
        chunks: list[RetrievalResult],
        respuesta: str,
        ms_total: float,
    ) -> None:
        entrada = {
            "ts": datetime.now(timezone.utc).isoformat(),
            "query": query,
            "safety_ok": safe,
            "safety_raw": safety_raw,
            "num_chunks_retrieved": len(chunks),
            "sources": [
                {
                    "source": Path(c.source_path).name,
                    "chunk_idx": c.chunk_idx,
                    "similarity": round(c.similarity, 4),
                }
                for c in chunks
            ],
            "respuesta": respuesta,
            "ms_total": round(ms_total, 1),
            "modelo_experts": self.modelo_experts,
            "modelo_safety": self.modelo_safety,
        }
        try:
            with self.ruta_log_queries.open("a", encoding="utf-8") as fh:
                fh.write(json.dumps(entrada, ensure_ascii=False) + "\n")
        except OSError as exc:
            logger.warning("No pude escribir log de query: %s", exc)

    # --- flujo principal
    def responder(self, query: str) -> dict[str, Any]:
        """Pipeline RAG end-to-end. Devuelve dict estructurado."""
        t0 = time.time()
        query = query.strip()
        if not query:
            return {
                "ok": False,
                "error": "Query vacia",
            }

        # 1. Safety
        es_safe, safety_raw = self.safety_check(query)
        if not es_safe:
            ms = (time.time() - t0) * 1000
            respuesta = (
                "Tu pregunta no ha pasado el filtro de seguridad "
                "(llama-guard3:8b). Si crees que es un falso positivo, "
                "consulta al Director."
            )
            self._log_query(query, False, safety_raw, [], respuesta, ms)
            return {
                "ok": False,
                "blocked_by_safety": True,
                "safety_raw": safety_raw,
                "respuesta": respuesta,
                "ms_total": ms,
            }

        # 2. Retrieval
        chunks = self.retriever.buscar(query, top_k=self.top_k)

        # 3. Generacion
        prompt = PROMPT_RAG.format(
            chunks_with_sources=self._formato_chunks(chunks),
            query=query,
        )
        try:
            respuesta = self.ollama.generate(
                modelo=self.modelo_experts,
                prompt=prompt,
                temperature=0.2,
                num_predict=512,
            )
        except requests.RequestException as exc:
            respuesta = f"<error de generacion: {exc}>"

        ms = (time.time() - t0) * 1000
        self._log_query(query, True, safety_raw, chunks, respuesta, ms)
        return {
            "ok": True,
            "blocked_by_safety": False,
            "respuesta": respuesta,
            "num_chunks": len(chunks),
            "fuentes": [Path(c.source_path).name for c in chunks],
            "similitudes": [round(c.similarity, 4) for c in chunks],
            "ms_total": ms,
        }


# -----------------------------------------------------------------------------
# CLI
# -----------------------------------------------------------------------------
def _accion_index(extra_paths: Iterable[Path] | None = None) -> int:
    """Ejecuta indexado completo: corpus dept + corpus adicionales."""
    logger.info("=== RAG INDEX START ===")
    logger.info("DB destino: %s", RUTA_DB)

    indexer = KnowledgeIndexer()
    raices: list[Path] = [RAIZ_CONOCIMIENTO]
    raices.extend(CORPUS_ADICIONALES)
    if extra_paths:
        raices.extend(Path(p) for p in extra_paths)

    resumen_total = {
        "archivos_indexados": 0,
        "archivos_sin_cambios": 0,
        "chunks_insertados": 0,
    }
    for raiz in raices:
        logger.info("Indexando raiz: %s", raiz)
        t0 = time.time()
        r = indexer.indexar_carpeta(raiz)
        dt = time.time() - t0
        logger.info(
            "  resultado: %d archivos, %d chunks, %d sin cambios (%.1fs)",
            r["archivos_indexados"],
            r["chunks_insertados"],
            r["archivos_sin_cambios"],
            dt,
        )
        for k, v in r.items():
            resumen_total[k] += v

    stats = indexer.estadisticas()
    indexer.cerrar()
    logger.info("=== RAG INDEX DONE ===")
    logger.info("Resumen: %s", json.dumps(resumen_total, ensure_ascii=False))
    logger.info("Estado DB: %s", json.dumps(stats, ensure_ascii=False))
    return 0


def _accion_query(query: str, top_k: int) -> int:
    """Ejecuta una query RAG completa contra la caja LLM Ingenieria."""
    logger.info("=== RAG QUERY ===")
    logger.info("Query: %s", query)
    ing = IngenieriaLLM(top_k=top_k)
    resultado = ing.responder(query)
    print("\n" + "=" * 72)
    print("PREGUNTA:", query)
    print("=" * 72)
    print(json.dumps(resultado, ensure_ascii=False, indent=2))
    print("=" * 72)
    return 0 if resultado.get("ok") else 1


def _accion_stats() -> int:
    """Imprime estadisticas del vector store."""
    indexer = KnowledgeIndexer()
    stats = indexer.estadisticas()
    indexer.cerrar()
    print(json.dumps(stats, ensure_ascii=False, indent=2))
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="rag_pipeline",
        description="Pipeline RAG operativo Paver/Ingenieria (PaverOS)",
    )
    parser.add_argument(
        "--index",
        action="store_true",
        help="Indexa el corpus dept + corpus adicionales (security hub, ADRs)",
    )
    parser.add_argument(
        "--query",
        type=str,
        default=None,
        help="Pregunta a responder via flujo RAG completo (safety + retrieve + gen)",
    )
    parser.add_argument(
        "--top-k",
        type=int,
        default=TOP_K_DEFAULT,
        help="Numero de chunks a recuperar (default %(default)s)",
    )
    parser.add_argument(
        "--extra-path",
        action="append",
        default=[],
        help="Ruta adicional a indexar (puede repetirse)",
    )
    parser.add_argument(
        "--stats",
        action="store_true",
        help="Imprime estadisticas del vector store y sale",
    )
    args = parser.parse_args(argv)

    if not (args.index or args.query or args.stats):
        parser.print_help()
        return 2

    rc = 0
    if args.stats:
        rc = _accion_stats() or rc
    if args.index:
        rc = _accion_index([Path(p) for p in args.extra_path]) or rc
    if args.query:
        rc = _accion_query(args.query, args.top_k) or rc
    return rc


if __name__ == "__main__":
    sys.exit(main())
