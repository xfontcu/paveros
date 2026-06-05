---
session: 2026-05-26
topic: BD habla — TTS + AI local + corpus training
director: xfontcuberta@paver.es
teacher: claude_opus_4_7_1m_interim
target_student: paverbd-experts:7b
status: implemented_v501
---

# Decisión arquitectónica: BD habla via Piper TTS + AI local

## Contexto
Director 2026-05-26: "quiero que la BD hable, que las AIs locales puedan leer lo que responden". Norma constitucional zero-typing + AI ubicua aprendiendo.

## Diseño aprobado (Concilio implícito + Director)

### Stack
- **TTS engine**: **Piper TTS** (offline, español neutral, CPU, ~200ms/oración, MIT). Sin GPU. Modelo es-MX-claude-medium ~60MB.
- **AI local**: Ollama (paverbd-experts:7b, qwen2.5:72b ya disponibles). Mientras hardware limita → Claude interim genera respuestas.
- **Storage audio**: `F:/PaverOS/storage/audio/spoken/{date}/{id}.wav` (WAV canónico, MP3 opcional).

### Flujo end-to-end
```
[Disparador] (alert/manual/disparador/low_stock/oee_drop/quality_ncr)
  ↓
[Generación texto] AI local (Ollama) o Claude interim
  ↓
[ai.sp_speak] INSERT ai.spoken_responses status=pending
  ↓
[Worker Python voice_speaker_worker.py] poll cada 5s
  ├─ ai.sp_speech_dequeue (batch 10)
  ├─ subprocess piper-tts → WAV
  └─ ai.sp_speech_mark_ready (audio_path + duration_ms)
  ↓
[Frontend audio player o speaker físico planta]
  ↓
[Status='spoken' + spoken_at=NOW]
```

### Casos de uso operativos
1. **Operario planta**: pregunta voz/texto → Ollama consulta BD → respuesta natural por voz
2. **Alerta proactiva**: prensa OEE<70 → AI anuncia "Atención prensa 3, OEE 65, investigar"
3. **Reporte fin turno**: AI lee resumen producción + recambios consumidos
4. **Disparador recambios + low stock**: habla automáticamente "Stock muelles M-2395 crítico, 2 unidades"

## Componentes creados (V501)

| # | Objeto BD | Función |
|---|---|---|
| 1 | `ai.spoken_responses` | Audit completo + corpus training |
| 2 | `ai.sp_rls_ai_spoken_responses` | RLS empresa (FILTER+4 BLOCK) |
| 3 | `ai.sp_speak` | Encolar utterance |
| 4 | `ai.sp_speech_dequeue` | Worker pop batch (status pending→synthesizing) |
| 5 | `ai.sp_speech_mark_ready` | Callback worker (audio_path+duration_ms) |

## Schema crítico `ai.spoken_responses`

- `prompt` NVARCHAR(MAX) — texto entrada generación
- `response_text` NVARCHAR(MAX) — texto a hablar
- `model_used` VARCHAR(80) — `claude_opus_4_7_interim`, `paverbd-experts:7b`, etc.
- `language` VARCHAR(8) CHECK in ('es-ES','es-MX','ca-ES','en-US','pt-PT','en-GB')
- `audio_path` NVARCHAR(500) — ruta WAV/MP3 generado
- `audio_format` VARCHAR(10) CHECK in ('wav','mp3','ogg')
- `duration_ms` INT — para UI player progress bar
- `status` CHECK in ('pending','synthesizing','ready','spoken','error','cancelled')
- `triggered_by` CHECK in ('manual','alert','report','assistant','disparador','low_stock','oee_drop','quality_ncr')
- `is_training_eligible` BIT — corpus filtering (excluir test/sensible)
- `staff_id`/`company_id`/`created_at`/`spoken_at`/`error_message`/`concurrency_token`

## Corpus para training paverbd-experts

Patrón teacher-student:
1. Claude_opus_4_7 (interim) genera response_text en consultas BD
2. Cada fila con `is_training_eligible=1` se exporta a JSONL diario
3. Cuando hardware permita, training paverbd-experts con corpus
4. paverbd-experts toma sobre el `model_used` autónomamente
5. Claude interim queda como fallback solo en queries complejas

Export script futuro (fase 3): `bootstrap_voice_corpus_export.py` → JSONL prompt+response+model

## Pendiente fases siguientes
- **F2 Backend**: `/api/v1/ai/speak` endpoint (POST text→audio URL)
- **F3 Worker Python**: `voice_speaker_worker.py` (Piper subprocess + sp callbacks)
- **F4 Frontend**: audio player en `ComponentDetail`/`AlertsPanel` con auto-play config
- **F5 Director TTS**: opcional voice cloning Coqui XTTS con muestra Director 6s
- **F6 INV-VOICE-COV**: invariante cobertura (% utterances con audio_path tras 5min)

## Gotchas registrados
- VISI Hexagon no funciona headless puro (memoria 2026-05-22) — requiere sesión interactiva. AI workers Ollama sí headless.
- ROWVERSION `concurrency_token` automanaged — NO mencionar en INSERT.
- SET QUOTED_IDENTIFIER ON sistemático en cualquier SP (lección V499).
- CHECK constraints whitelist específico — añadir 'disparador'/'low_stock'/etc explícitamente, no genéricos.

## Referencias
- [[feedback_claude_es_ia_local_interim]] — Claude interim + bootstrap teacher-student
- [[feedback_ia_ubicua_aprendiendo]] — IA presente en todas las acciones BD
- [[feedback_zero_typing_constitutional]] — voz es zero-typing perfecto
- ADR-018 Voice-to-Data (inverso: voz → datos)
