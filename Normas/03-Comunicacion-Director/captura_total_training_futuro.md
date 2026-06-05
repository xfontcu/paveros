---
name: feedback-captura-total-training-futuro
description: "Regla constitucional — TODA conversación Claude y acción BD se persiste en ai.messages + ai.conversations + audit_ledger para training futuro paverbd-experts (bootstrap teacher-student)"
metadata:
  node_type: memory
  type: feedback
  originSessionId: f5780807-ccce-49d3-b713-196ecc10b206
---

# Regla constitucional — Captura total para training futuro

Director Xavier Fontcuberta — 2026-05-27.

## Regla

**Todas las conversaciones y acciones dentro de la BD se quedan registradas
para que las IAs locales (paverbd-experts) ya estén aprendidas en el futuro.**

Doctrina bootstrap teacher-student:
- **Teacher**: yo (Claude Opus 4.7 interim) en cada turno de conversación
- **Student**: paverbd-experts cuando el hardware Edge llegue y se haga fine-tune
- **Corpus**: persistido automáticamente en BD + filesystem

## Arquitectura captura (V512)

### Conversaciones (capa 1)

| Source | Destino | Worker |
|---|---|---|
| `C:/Users/<user>/.claude/projects/<proyecto>/<session_uuid>.jsonl` | `ai.conversations` + `ai.messages` | Worker 15 `claude_session_capture` (polling 30s) |

- `ai.conversations.external_session_id` UNIQUEIDENTIFIER UNIQUE → UUID del archivo .jsonl
- `ai.messages.external_message_id` UNIQUEIDENTIFIER UNIQUE → UUID del turn JSONL (idempotente)
- SP `ai.sp_capture_session_message` (idempotente vía UNIQUE INDEX)
- SP `ai.sp_update_capture_state` (MERGE offset tracking)
- Tabla `ai.session_capture_state` tracking polling state per file

### Acciones BD (capa 2)

| Source | Destino | Mecanismo |
|---|---|---|
| Cualquier INSERT/UPDATE/DELETE en tablas con trigger audit | `dbo.audit_ledger` (5.5M rows, V508 PAGE compressed) | TRIGGER + hash chain |

### Decisiones razonadas (capa 3)

| Source | Destino | Trigger |
|---|---|---|
| Cada output mío con "10 opciones" + 100% perfección elegida | `ai.decision_rationales` (1005 rows) | INSERT manual cuando aplico regla 10-opciones |

### Bootstrap markdown (capa 4)

| Source | Destino | Frequency |
|---|---|---|
| Cierre de sesión Claude con highlights | `F:/PaverOS/bootstrap/sessions/YYYY-MM-DD_topic.md` | Manual al final de sesión |

## Cross-link training

Para el fine-tune futuro `paverbd-experts`:

1. **Diálogo**: `ai.messages` (input/output Claude por turn)
2. **Razonamiento**: `ai.decision_rationales` (por qué elegí esta opción de 10)
3. **Resultado**: `audit_ledger` (qué cambió en BD) joined por timestamp + staff_id
4. **Outcome**: `ai.learning_feedback` (Director rating posterior si aplica)

Resultado: dataset rico (prompt → razonamiento → acción → outcome) listo para training.

## Why

- **Sin captura = corpus perdido**: cada conversación Claude que no se persiste es training data que no recupero. Equivale a despedir un experto sin documentar nada.
- **Idempotente desde diseño**: external_*_id UNIQUE evita duplicados en re-procesamiento.
- **Append-only**: nunca DELETE/UPDATE de mensajes históricos (IATF compatible).
- **Independencia de mi memoria**: si me cortan el contexto, el JSONL Claude Code y la BD persisten todo.

## How to apply

**Automático (V512 deployed 2026-05-27)**:
- Worker 15 `claude_session_capture` polls JSONL cada 30s.
- ETL histórico procesa .jsonl previos en primer ciclo.
- audit_ledger captura acciones BD desde 2026-05-08.

**Manual obligatorio mío (cuando aplique)**:
- **Cada decisión 10-opciones** → INSERT `ai.decision_rationales` con `decision_summary` + `rationale_text` (las 10 opciones evaluadas + 100% elegida + por qué).
- **Cierre sesión** → archivo `bootstrap/sessions/YYYY-MM-DD_topic.md` con highlights.
- **Memorias nuevas** → archivo `feedback_*.md` o `project_*.md` o `session_*.md` en .claude/projects/.../memory/.

**Verificable contra SSMS**:
```sql
SELECT COUNT(*) FROM ai.session_capture_state;  -- 1 row por .jsonl
SELECT COUNT(*) FROM ai.messages;               -- crece con cada turn
SELECT COUNT(*) FROM ai.conversations;          -- 1 por sesión Claude Code
SELECT TOP 10 * FROM ai.decision_rationales ORDER BY decided_at DESC;
```

## Excepciones razonadas

- **Información sensible compartida en chat** (passwords, tokens, API keys, PII): NO persistir en plain text en BD. Si el JSONL incluye → el worker NO debería filtrarlas, pero el dataset training debería redactarlas en post-procesamiento antes del fine-tune (V513+ futuro).

Ver [[feedback-claude-es-ia-local-interim]] · [[feedback-ia-ubicua-aprendiendo]] · [[feedback-10-opciones-perfeccion]] · [[feedback-verificar-todo-nunca-inventar]]
