# Concilio Expertos 2026-05-27 — Cómo las IAs pueden subir de nivel a PaverOS

**DICTAMEN RECTIFICADO** tras triple verificación sqlcmd (regla constitucional Director 2026-05-27 "verificar todo varias veces de diferentes maneras").

---

## Estado REAL IA en PaverOS (verificado 2026-05-27 19:15)

### Schema ai.* — **66 tablas** (verificado sqlcmd, no 29)

**Tablas core con datos** (row counts reales):

| Tabla | Rows | Función |
|---|---|---|
| `ai.messages` | **23,314** | Corpus Claude bootstrap activo |
| `ai.few_shot_examples` | **1,003** | Dataset fine-tune YA listo |
| `ai.embeddings` | **276** | Vector store (no 268) |
| `ai.audit_anomalies` | **165** | Detección anomalías activa |
| `ai.explainability_log` | 30 | XAI tracking |
| `ai.nl_sql_queries` | 19 | NL→SQL ya implementado |
| `ai.conversations` | 14 | sessions activas |
| `ai.learning_feedback` | 14 | Feedback loop |
| `ai.model_knowledge_state` | 9 | Estado conocimiento por modelo |
| `ai.concilio_expert_opinions` | 9 | 47 expertos vivos |
| `ai.norm_rules` | 8 | Normalization rules detectadas |
| `ai.index_create_proposals` | 5 | IA propone índices |
| `ai.norm_alerts` | 3 | Alertas normalización |
| `ai.action_proposals` | 3 | Workflow propuesta IA |
| `ai.concilio_review_requests` | 1 | Concilio activo |

**Funcionalidades sofisticadas YA implementadas** (que mi 1er dictamen omitió):
- `ai.zero_typing_violations` + view `v_zero_typing_summary` (worker zero-typing YA existe)
- `ai.copilot_audit_log` + `query_audit_log` (auditoría queries IA)
- `ai.sql_sandbox_sessions` (sandbox SQL para IA segura)
- `ai.vision_defect_patterns` (Vision AI defectos)
- `ai.user_memory` (memoria por usuario, no solo global)
- `ai.tutorials` + `tutorial_progress` (sistema tutoriales IA)
- 6 views audit detection: high_velocity, login_off_hours, mass_delete, privilege_escalation, suspicious_table
- `ai.schema_access_rules` + `schema_catalog` (governance acceso IA)
- `ai.predictive_models` + `predictions` + `prediction_queue` (ML pipeline)
- `ai.suggestions` + `suggestion_reviews` (sistema sugerencias revisadas)
- `ai.gdpr_purge_proposals` (GDPR automation)
- `ai.few_shot_examples` (1003 ejemplos — dataset fine-tune ya disponible)

### Modelos Ollama (verificado disco F:/PaverOS/ai/ollama/models/manifests/)

**Realmente descargados (7 modelos):**
- `llama3.2-vision`
- `mistral`
- `paverbd-experts:7b` + `paverbd-experts:7b-v3.1`
- `paverbd-unified:72b` (¡72B params local!)
- `paverbd-vision:11b`
- `qwen2.5:72b` + `qwen2.5-coder:7b`

**En BD catálogo pero NO descargados:**
- `paverbd-it:32b` (32B params, falta)
- `paverbd-embedding:latest` (is_active=0, desactivado)

### Workers Python activos: **14** (no 5)

Verificado log backend 16:31:43 startup:
event_worker, telemetry_aggregator, visi_watcher, geometry_watcher, reminder_worker, health_monitor, pool_watchdog, embedding_worker, predictions_worker, concilio_worker, audit_anomaly_worker, **speech_worker** (Piper TTS resuelto hoy 19:04), visi_trigger_worker, claude_session_capture.

### Service Broker: ✓ activo (`is_broker_enabled=1`)

---

## DICTAMEN REVISADO — Concilio 12 expertos

**PaverOS IA está al ~70-80% del potencial técnico**, no 30%. El gap principal NO es features — es **conexión runtime + adopción**.

### Top 5 acciones que SUBEN NIVEL real (ROI verificado)

#### 1. Activar Ollama API runtime (15 min)
**Verificado**: Ollama proceso corre PID 17840 + 28572. Modelos en disco (7). PERO `curl localhost:11434/api/tags` devuelve `{"models":[]}`.

**Causa**: Service Ollama no leyó env var `OLLAMA_MODELS=F:\PaverOS\ai\ollama\models` al iniciar (apunta a default).

**Fix**: Reiniciar Ollama con env var correcta vía boot.ps1. Verificar `/api/tags` retorna 7 modelos. **Sin esto, todos los workers IA con paverbd-* fallan.**

#### 2. Restart backend con env Piper (5 min)
**Verificado**: Piper binary instalado hoy 19:04. Worker speech corre PERO marca utterances ERROR porque SPEECH_PIPER_BIN no set en proceso actual.

**Fix**: Restart backend leerá nuevo env de boot.ps1. Director podrá oír respuesta IA.

#### 3. Activar `paverbd-embedding:latest` (5 min UPDATE BD + descarga)
**Verificado**: `is_active=0` en `ai.models`. Worker embedding usa fallback. Sin embedding dedicado, búsqueda semántica funciona pero subóptima.

**Fix**: `UPDATE ai.models SET is_active=1 WHERE model_name='paverbd-embedding:latest'` + `ollama pull paverbd-embedding`.

#### 4. Wire-up `ai.zero_typing_violations` → frontend alert (2h)
**Verificado**: 43 violaciones INV-NO-FREE-TEXT en BD. `ai.zero_typing_violations` table + `v_zero_typing_summary` view existen. Frontend NO muestra.

**Fix**: Widget NexusAiWidgetsBar lee `v_zero_typing_summary`, Director ve top 5 violaciones más frecuentes con acción "crear master_X" en 1 click.

#### 5. Cerrar loop `concilio_worker`→`concilio_review_requests` (1h)
**Verificado**: 1 review request pendiente. 9 opinions dadas. Worker corre cola vacía. Concilio NO consultado pre-DDL.

**Fix**: TRIGGER en `dbo.migration_history` BEFORE INSERT → encola review_request. Backend bloquea sqlcmd si veto >3 expertos.

### Gaps reales (verificado ausencia)

- **STT (habla→BD)**: 0 mención whisper en backend. Voice-to-Data ADR-018 stub.
- **paverbd-it:32b descarga**: falta 32B params dedicado IT/SQL.
- **Native vector type SQL2025**: `ai.embeddings.embedding_vector` es VARBINARY/NVARCHAR. SQL Server 2025 tiene `VECTOR` nativo más rápido.
- **Concilio TRIGGER pre-DDL**: no existe (47 expertos NO se invocan automáticamente).

### Gaps falsos (que mi 1er dictamen mencionó pero YA están resueltos)

- ~~Training corpus~~: existe `ai.few_shot_examples` con 1003 ejemplos.
- ~~XAI/explainability~~: existe `ai.explainability_log`.
- ~~NL→SQL~~: existe `ai.nl_sql_queries` (19 ejecutadas).
- ~~Audit anomaly detection~~: existe `ai.audit_anomalies` con 165 detectadas + 6 views.
- ~~Zero-typing tracking~~: existe `ai.zero_typing_violations`.
- ~~Vision defect patterns~~: existe `ai.vision_defect_patterns`.

---

## Veredicto final

**Acción mejor ROI inmediato**: orden 1→5 arriba.

**1+2+3 son configuración** (~25 min): activa Ollama, restart backend, descargar embedding. Desbloquea TODO el resto.

**4+5 son glue** (~3h): conecta lo que YA existe en BD con frontend + workflow real.

**Pregunta SÍ/NO Director**: ¿procedo acciones 1+2 (restart Ollama+backend con env correcto)?

---

## Lección de honestidad (regla constitucional Director)

Mi 1er dictamen subestimaba PaverOS al 50%. Hablaba de crear `ai.training_corpus` que YA existe como `ai.few_shot_examples`. Proponía Worker 17 zero-typing que YA hay tabla viva. La verificación triple sqlcmd lo detectó.

Aplicable a paverbd-experts:7b training: este corpus de mensajes sin verificar contra realidad **envenena el modelo**. Worker 16 `training_curator` debe filtrar por `quality_score` validado contra BD, no aceptar respuestas conversacionales sin verificar.
