# LLM Stack Paver/Ingenieria

Caja LLM departamental piloto (ADR-043 + directiva Director 2026-06-02 "solo Ingenieria primero, clonamos despues"). Cuando esta caja valide perfecta + conectada a Hub 32b, su layout se clona al resto de departamentos (Calidad, Produccion, Administracion x3 empresas).

## Contenido

| Fichero | Proposito |
|---|---|
| `manifest.yaml` | Inventario stack TIER 0+1 + hub federation + mesh config |
| `rag_pipeline.py` | Pipeline RAG operativo Python (safety + retrieval + generation) |
| `README.md` | Este documento (uso operativo) |

## Modelos del stack (Ollama, puerto 11435)

Stack TIER 0 (base obligatoria todas las cajas):

- `paverbd-experts:7b-v3.1` - razonamiento dominio PaverOS
- `paverbd-vision:11b` - vision planos VISI/STEP, OCR
- `paverbd-security:8b` - anomalias mesh, IoC, validacion cosign (custom build sobre granite3.1-dense:8b)
- `llama-guard3:8b` - safety classification (defensa en profundidad)
- `mistral:7b` - translator + completion (es/en/ca/pt)
- `nomic-embed-text:latest` - embeddings para RAG

Stack TIER 1 especializado Ingenieria:

- `qwen2.5-coder:7b` - CNC scripts, VISI Python, SQL helpers

> Importante: la API Ollama de PaverOS escucha en `http://127.0.0.1:11435` (NO 11434 — colision con `wslrelay` + docker). La var `OLLAMA_HOST` esta fijada a nivel de usuario.

## Pipeline RAG (`rag_pipeline.py`)

### Arquitectura

```
              query
                |
                v
        +-------------------+
        | llama-guard3:8b   |   <-- safety (denegar si 'unsafe')
        +-------------------+
                |
                v
        +-------------------+
        | nomic-embed-text  |   <-- embebe la query
        +-------------------+
                |
                v
        +-------------------+
        | SQLite vector DB  |   <-- top-k coseno (Python in-process)
        | embeddings-       |
        | vector-db/        |
        | index.db          |
        +-------------------+
                |
                v
        +-------------------+
        | paverbd-experts   |   <-- genera respuesta con prompt RAG
        | :7b-v3.1          |       (citas obligatorias, castellano)
        +-------------------+
                |
                v
        conocimiento/memoria/queries.jsonl (log estructurado)
```

### Uso CLI

```powershell
# 1. Indexar todo el corpus (dept + corpus adicionales hub/ADRs)
python rag_pipeline.py --index

# 2. Indexar tambien una ruta extra puntual
python rag_pipeline.py --index --extra-path "F:\PaverOS\GrupoPaver\Paver\Ingenieria\Recambios"

# 3. Hacer una pregunta (safety + retrieval + generation)
python rag_pipeline.py --query "Que es ADR-042 PATRON-6 mesh degraded-but-operational?"

# 4. Ajustar top-k
python rag_pipeline.py --query "Politica de cosign en Hub" --top-k 8

# 5. Ver estadisticas del indice
python rag_pipeline.py --stats
```

### Uso como libreria

```python
from rag_pipeline import IngenieriaLLM, KnowledgeIndexer, KnowledgeRetriever

# Indexar
idx = KnowledgeIndexer()
idx.indexar_carpeta(Path(r"F:\PaverOS\GrupoPaver\Paver\Ingenieria\conocimiento"))
idx.cerrar()

# Consultar (flujo completo)
ing = IngenieriaLLM()
out = ing.responder("Como propagar weights entre Hub y dept sin filtrar GDPR?")
print(out["respuesta"])
print("Fuentes:", out["fuentes"])
```

## Como anadir nuevos documentos al corpus

1. Colocar el archivo en la subcarpeta apropiada:
   - `F:\PaverOS\GrupoPaver\Paver\Ingenieria\conocimiento\memoria\` (historico operativo)
   - `F:\PaverOS\GrupoPaver\Paver\Ingenieria\conocimiento\lecciones-aprendidas\` (corpus federable)
   - `F:\PaverOS\GrupoPaver\Paver\Ingenieria\conocimiento\security-local\` (replica security Hub - solo lectura)
2. Ejecutar `python rag_pipeline.py --index`.
3. El indexer detecta el archivo nuevo por mod_time y lo agrega.

Extensiones reconocidas: `.md .markdown .rst .txt .py .ps1 .sql .sh .js .ts .yaml .yml .json .toml`.

Carpetas ignoradas siempre: `.git`, `node_modules`, `__pycache__`, `embeddings-vector-db`, `venv`, `.venv`, `dist`, `build`.

## Deteccion de cambios (idempotencia)

El indexador compara `mod_time` del archivo contra el ultimo `mod_time` almacenado en `sources.mod_time`. Si:

- archivo nuevo (no esta en `sources`) -> indexa
- mod_time identico -> skip (no-op)
- mod_time diferente -> borra todos los chunks previos del archivo + re-indexa

Ademas hay una restriccion `UNIQUE (source_path, chunk_idx, content_hash)` que protege contra colisiones residuales: si por algun motivo el delete + insert no se aplico, el INSERT colisiona y se salta.

## Estrategia de chunking

| Tipo | Estrategia |
|---|---|
| Markdown (`.md`, `.rst`, `.txt`) | Split por encabezados nivel <=2, fallback por tamano |
| Codigo (`.py`, `.ps1`, `.sql`, `.sh`, `.js`, `.ts`) | Split por bloques separados por linea en blanco |
| JSON | Chunks atomicos por clave/elemento raiz |
| YAML/TOML | Split por tamano (sin dep PyYAML) |
| Generico | Split por paragrafos + tamano objetivo |

Tamano objetivo: ~3000 chars/chunk (~750 tokens), solapamiento 200 chars cuando aplica.

## Vector store local

- Motor: SQLite stdlib (sin deps).
- Esquema: tabla `chunks (id, source_path, chunk_idx, content_hash, content, embedding BLOB, file_type, mod_time, metadata, created_at)`.
- Embeddings: serializados como `float32` little-endian via `struct.pack` (mismo formato que NumPy expone con `.tobytes()` para `float32`).
- Busqueda: similitud coseno calculada en Python (carga todos los chunks, sort). Apto para corpus <50k chunks. Si superamos ese umbral conviene migrar a `sqlite-vec`, FAISS o Chroma.

Ruta: `F:\PaverOS\GrupoPaver\Paver\Ingenieria\conocimiento\embeddings-vector-db\index.db`.

## Log de queries

Cada llamada a `IngenieriaLLM.responder(...)` escribe una linea JSON en:

```
F:\PaverOS\GrupoPaver\Paver\Ingenieria\conocimiento\memoria\queries.jsonl
```

Campos: `ts`, `query`, `safety_ok`, `safety_raw`, `num_chunks_retrieved`, `sources` (top-k con similarity), `respuesta`, `ms_total`, `modelo_experts`, `modelo_safety`.

Este log servira como corpus de fine-tuning futuro (patron teacher-student descrito en `feedback_claude_es_ia_local_interim.md`).

## Conexion Hub federation (fase posterior)

ADR-036 define federacion bidireccional Hub <-> dept via Flower/FedProx. Este sprint NO incluye el codigo Flower; el manifest.yaml declara la intencion (`hub_federation:` block). Cuando se implemente:

- Solo se intercambiaran weights agregados, NUNCA datos crudos (GDPR preserved).
- Heartbeat Hub cada 30s + outbox local (ADR-042 PATRON-1 + PATRON-6).
- SLA propagacion <60s segun ADR-036.

Hasta entonces, el corpus de seguridad Hub (`F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security\`) se indexa directamente en local como replica de solo lectura. Esto cumple [[feedback-ia-secundaria-todas-cajas-tier-completo]] (resiliencia 100% offline en cada caja).

## Comprobacion rapida

```powershell
# Verificar que Ollama responde en 11435
curl http://127.0.0.1:11435/api/tags

# Test embeddings
python -c "from rag_pipeline import OllamaClient; print(len(OllamaClient().embed('nomic-embed-text:latest', 'hola')))"
# Esperado: 768
```

## Referencias

- ADR-036 enjambre mesh bidireccional aprendizaje federado + ciberseguridad compartida
- ADR-042 mesh degraded-but-operational + outbox + log acceso sensible
- ADR-043 reorganizacion GrupoPaver + auth 3 capas (Dept -> Empresa -> Grupo)
- `[[feedback-ia-secundaria-todas-cajas-tier-completo]]` resiliencia mesh
- `[[feedback-enjambre-mesh-aprendizaje-bidireccional-seguridad]]` federacion bidireccional
- `[[project-paveros-arquitectura-enjambre-objetivo]]` arquitectura Hub-Cajas air-gapped
