---
type: procedure
category: ai_local_setup
status: approved_pending_execution
director_approved: 2026-05-16 "1 si"
priority: high
estimated_time_min: 10
estimated_disk_mb: 704
estimated_ram_mb: 600
estimated_gpu_required: false
---

# Procedimiento: Instalar embeddings para RAG local

**Aprobado por Director 2026-05-16** ("1 sí" a Decisión γ: instalar AMBOS modelos).

## Por qué

Sin embeddings, la IA local **NO puede aprender de la BD** semánticamente (no hay similitud, no hay RAG real). Esto viola la norma constitucional [[feedback-ia-ubicua-aprendiendo]] ("IA tiene que aprender de la BD").

## Modelos a instalar

| Modelo | Tamaño | Idioma | Uso óptimo |
|---|---|---|---|
| `nomic-embed-text` | 137 MB | Español puro | Queries usuarios en castellano (consultas operario, búsqueda interna) |
| `bge-m3` | 567 MB | Multi (ES/CA/EN/IT) | Catálogo normalizados (dedup spring/muelle), corpus mezclado |

**Total**: 704 MB en disco + ~600 MB RAM cuando uno está activo. **No requiere GPU dedicada** (CPU es suficiente para embeddings — son operaciones simples vs LLM generativo).

## Ejecución

### Pre-requisito
Servidor Ollama corriendo:
```powershell
ollama serve
# o como servicio Windows (ver procedure: levantar_servicio_ollama.md cuando exista)
```

### Comandos

```powershell
# Modelo 1: nomic-embed-text (ES)
ollama pull nomic-embed-text

# Modelo 2: bge-m3 (multilingüe)
ollama pull bge-m3

# Verificación
ollama list | Select-String -Pattern "nomic|bge-m3"
```

### Verificación funcional

```powershell
# Test nomic-embed-text
$body = @{ model = "nomic-embed-text"; prompt = "componente normalizado tornillo M8" } | ConvertTo-Json
Invoke-RestMethod -Uri "http://localhost:11434/api/embeddings" -Method Post -Body $body -ContentType "application/json"
# Debe devolver array de 768 floats (vector embedding)

# Test bge-m3
$body = @{ model = "bge-m3"; prompt = "spring muelle resorte" } | ConvertTo-Json
Invoke-RestMethod -Uri "http://localhost:11434/api/embeddings" -Method Post -Body $body -ContentType "application/json"
# Debe devolver array de 1024 floats
```

## Configuración backend

Tras instalar, actualizar `F:\PaverBD\production\backend\app\core\config.py`:

```python
# Añadir:
OLLAMA_MODEL_EMBED_ES = "nomic-embed-text"        # 768 dim, ES
OLLAMA_MODEL_EMBED_MULTI = "bge-m3"               # 1024 dim, multi
```

## Próximos pasos tras instalar

1. **Decidir vector DB** (decisión #4 pendiente del Director):
   - α) pgvector (no nativo SQL Server)
   - **β) Qdrant local Docker** (recomendación Concilio)
   - γ) Chroma
   - δ) VARBINARY(MAX) en tabla `ai.embeddings`

2. **Crear schema/tabla embeddings** en BD para persistir vectores (si δ) o conectar con Qdrant (si β).

3. **Backfill inicial**: generar embeddings para:
   - `master.normalized_components.description` (deduplicación EN/ES)
   - `engineering.die_components` (búsqueda similares)
   - `commercial.quotations` (RAG cotizaciones similares — Caso 4)
   - `engineering.product_versions` (búsqueda piezas similares — Caso 5)

## Casos de uso desbloqueados

- ✅ Quick Win #3 — Dedup EN/ES catálogo normalizado
- ✅ Quick Win #1 — Lista recambios consensuada (RAG sobre histórico)
- ✅ Caso 4 — Cotización IA (RAG cotizaciones similares)
- ✅ Cumple norma constitucional [[feedback-ia-ubicua-aprendiendo]]

## Estado de ejecución

- [x] Aprobado por Director (2026-05-16)
- [ ] Servidor Ollama operativo (BLOQUEANTE — actualmente caído)
- [ ] Pull nomic-embed-text
- [ ] Pull bge-m3
- [ ] Verificación funcional
- [ ] Actualización config.py
- [ ] Decisión vector DB
- [ ] Backfill inicial

## Riesgo identificado

**Bloqueante actual**: servidor Ollama caído + hardware no soporta IA local en producción continua. Mientras tanto, esto queda **aprobado y documentado pero pendiente de ejecución**.

Cuando hardware permita correr Ollama estable → ejecutar este procedimiento (10 min total).
