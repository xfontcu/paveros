# ADR-018 — Voice-to-Data Push-to-Talk + Whisper local + NER

**Status**: stub_v0 (esbozo — detalle completo próxima sesión)
**Date**: 2026-05-21
**Authors**: Director Xavier Fontcuberta (especificación módulo 4 doc 2026-05-21) + Opus (esbozo + barrido BD)
**Related**: ADR-015 (frontend adaptive), Norma constitucional Zero-Typing, Norma IA ubicua que aprende
**Doc origen**: "Especificaciones Técnicas Frontend Unificado PaverOS" secciones 4.A y 4.B

## Contexto

Doc Director sección 4 propone **Voice-to-Data** para taller industrial: operario habla,
IA transcribe + extrae entidades, operario valida con un clic. **Cero teclados en
planta**.

Caso de uso:

> Operario pulsa botón maestro (push-to-talk) en Widget Nexus AI.
> Dice: *"La prensa 2 se ha parado por una rebaba en el punzón 3 del troquel TR-0452"*.
> IA común transcribe en background.
> Frontend muestra tarjeta limpia con:
>  - Máquina afectada: `Prensa 02` ✓
>  - Componente: `Punzón 03 (TR-0452)` ✓
>  - Causa raíz: `Parada por mantenimiento técnico — rebaba` ✓
> Operario aprieta botón verde "Validar e indexar" → INSERT en `production.incident_quick_report`.

**Cero teclado en taller. Cero pelea con formularios. IA ubicua aprendiendo en cada validación.**

## Barrido BD obligatorio

Tablas relacionadas que YA existen:

| Necesidad | Existe en BD | Estado |
|---|---|---|
| Tabla incidencia rápida | `production.incident_quick_report` | ✅ existe — destino INSERT final tras validación |
| Audit IA | `ai.query_audit_log` + `ai.action_proposals` | ✅ ai.action_proposals como capa intermedia |
| Modelo Whisper STT | Ollama `whisper:base` en `F:/PaverOS/ai/ollama/` | ⚠️ probable disponible — verificar |
| NER model | Ollama `qwen2.5-coder:7b` o `paverbd-experts:7b` (warmup ya activo) | ✅ disponible vía ai_warmup ADR-012 |
| Audio storage | `dms` schema | ⚠️ existe pero no para audio blobs cortos |

**NO existe**: tabla específica para audio_capture pendiente de validación.

## Decisión preliminar

### Arquitectura

```
[Operario] ── push-to-talk ──> Browser MediaRecorder API
                                       │
                                       ▼
                          POST /api/v1/voice/transcribe (multipart audio)
                                       │
                                       ▼
                         backend → Ollama whisper:base (transcribe)
                                       │
                                       ▼
                         backend → Ollama paverbd-experts (NER + entity extraction)
                                       │
                                       ▼
                INSERT production.voice_capture_pending (status='pending_validation')
                                       │
                                       ▼
                         response → frontend (transcript + entities + capture_id)
                                       │
                                       ▼
              [VoiceValidationCard renderiza tarjeta limpia]
                                       │
                                       ▼
              [Operario aprieta verde] → POST /api/v1/voice/{id}/validate
                                       │
                                       ▼
        Backend mueve datos validados a production.incident_quick_report
        + log feedback IA (training signal: validated/rejected/corrected)
```

### Esquema preliminar BD

```sql
CREATE TABLE production.voice_capture_pending (
    id                  UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    operator_id         UNIQUEIDENTIFIER NOT NULL,  -- FK box00_adn.staff(id)
    workstation_id      UNIQUEIDENTIFIER NULL,       -- FK master.workstations (puesto donde habló)
    company_id          UNIQUEIDENTIFIER NOT NULL,   -- RLS scoping
    audio_storage_ref   NVARCHAR(500) NULL,          -- ruta filesystem o blob ID si guardamos
    audio_duration_ms   INT NOT NULL,
    transcription_raw   NVARCHAR(MAX) NOT NULL,      -- texto STT bruto
    transcription_lang  CHAR(2) NOT NULL DEFAULT 'es',
    entities_extracted  NVARCHAR(MAX) NULL,          -- JSON NER: {machine_id, component_id, cause_code, ...}
    confidence_overall  DECIMAL(5,4) NOT NULL,       -- 0.0000-1.0000
    status              VARCHAR(20) NOT NULL CHECK (status IN
                            ('pending_validation','validated','rejected','corrected','expired')),
    validated_at        DATETIME2(3) NULL,
    validated_by        UNIQUEIDENTIFIER NULL,        -- FK staff
    corrected_payload   NVARCHAR(MAX) NULL,           -- JSON con correcciones manuales operario
    target_table        SYSNAME NULL,                 -- 'production.incident_quick_report' u otra
    target_row_id       UNIQUEIDENTIFIER NULL,        -- ID en target tras INSERT
    created_at          DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
    expires_at          DATETIME2(3) NOT NULL DEFAULT DATEADD(MINUTE, 30, SYSDATETIME()),
    -- Self-cleanup: status='expired' cuando operario no valida en 30min

    INDEX IX_voice_pending_operator (operator_id, status, created_at),
    INDEX IX_voice_pending_expires (expires_at) WHERE status = 'pending_validation'
);

-- RLS company_id
CREATE SECURITY POLICY dbo.sp_rls_voice_capture
    ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
    ON production.voice_capture_pending
    WITH (STATE = ON);

-- Worker job: expirar capturas pendientes >30min
CREATE PROCEDURE production.sp_voice_capture_expire AS
BEGIN
    UPDATE production.voice_capture_pending
    SET status = 'expired'
    WHERE status = 'pending_validation' AND expires_at < SYSDATETIME();
END;
```

### Endpoints API

| Endpoint | Body | Response | Notas |
|---|---|---|---|
| `POST /api/v1/voice/transcribe` | multipart audio (webm/wav) | `{capture_id, transcript, entities, confidence}` | Llama Whisper + NER. Latency objetivo <3s |
| `GET /api/v1/voice/{id}` | — | capture + estado | Frontend poll si polling fallback |
| `POST /api/v1/voice/{id}/validate` | `{corrected_payload?: {...}}` | `{target_row_id}` | Mueve a target_table |
| `POST /api/v1/voice/{id}/reject` | `{reason}` | OK | Marca status=rejected, signal training IA |

### Frontend componentes

```
<VoiceCaptureButton />     ← botón gigante push-to-talk (icono micro)
   ↓ on release
<VoiceTranscriptCard />    ← muestra transcripción + entities + botones verde/rojo
   ↓ on green button
<ConfirmIndexedToast />     ← "Indexado en PaverOS ✓"
```

UX:
- Botón push-to-talk debe ser **>96px touch target** (operario con guantes)
- Audio feedback: beep al iniciar grabación, beep distinto al finalizar
- Vibración móvil/tablet (Web Vibration API) al validar OK
- Modo alto contraste auto si `ui.device_profiles.profile_code = 'industrial_press'`

## Integración con IA común local

Worker `ai_warmup` (ADR-012) ya precarga `paverbd-experts:7b` al startup. Añadir
también `whisper:base` al warmup. Endpoint Voice usa:

```python
async def transcribe_audio(audio_bytes: bytes) -> str:
    response = await ollama_client.post("/api/generate", json={
        "model": "whisper:base",
        "prompt": audio_bytes,  # binary
        ...
    })
    return response["text"]

async def extract_entities(text: str) -> dict:
    prompt = f"""Extrae entidades de: "{text}"
    Devuelve JSON: {{"machine_id": "...", "component": "...", "cause_code": "..."}}.
    Posibles cause_code: ['AVERIA','SMED','AJUSTE','MANTENIMIENTO_PROGRAMADO','CALIDAD','OTRO']."""
    response = await ollama_client.post("/api/generate", json={
        "model": "paverbd-experts:7b",
        "prompt": prompt,
        "format": "json",
    })
    return json.loads(response["text"])
```

## Aprendizaje IA continuo

Cada validación/corrección/rechazo es **training signal** para el modelo
`paverbd-experts`. Datos en `ai.action_proposals` con tag `voice_ner`. Job nocturno
re-entrena cuando hay >100 nuevas validaciones (próxima sesión definir).

## Compliance / Seguridad

- Audio cifrado en reposo (AES-256 si guardamos blob — política retención 30 días).
- Solo `current_user.security_level >= 1` puede grabar audio.
- RLS company_id sobre voice_capture_pending.
- Audit trail: cada validación queda firmada con `validated_by` + sys-versioning.
- IATF: cada incidencia indexada vía voz conserva trazabilidad forense completa.

## Pendiente próxima sesión (no en este stub)

1. Verificar `whisper:base` realmente disponible en `F:/PaverOS/ai/ollama/`.
2. Definir prompt NER exacto + few-shot examples (sintonizar con vocabulario PaverOS:
   troquel, prensa, punzón, SMED, etc.).
3. Listar exhaustivamente target_tables soportadas (incident, OT mantenimiento, etc.).
4. UX wireframe del VoiceCaptureButton + VoiceTranscriptCard.
5. Métricas dashboard: aceptación rate, latencia STT, latencia NER, idioma detectado.
6. Política retención audio (encrypt + TTL).
7. Considerar TLS local cifrado audio sobre red planta.
8. Test plan E2E con audio sintético + ruido prensa.

## Dictamen Concilio (preliminar)

- **Operario UX**: ENTUSIASMO. Felicidad operario = norma constitucional cumplida.
- **IA local**: APROBADO. Whisper local mantiene datos en planta (no API externa, sin GDPR risk).
- **Compliance IATF**: APROBADO. Audio + transcript + entities + validated_by = trazabilidad forense.
- **Backend**: caveat — necesita gestión memoria audio blobs. 30s audio ~500KB. Fine.
- **DBA**: APROBADO. Tabla pendiente + self-cleanup via expires_at.
- **Performance**: STT <3s objetivo. Si Ollama satura, queue + polling.
- **Seguridad**: AES-256 audio + RLS + audit. Estándar PaverOS.

## Referencias

- Doc Director "Especificaciones Frontend PaverOS" sección 4.A y 4.B (2026-05-21)
- ADR-012 AI warmup (Ollama startup)
- ADR-013 Portabilidad (Ollama en F:/PaverOS/ai/)
- ADR-015 Frontend Adaptive (este patrón se integra al sidebar industrial)
- Norma constitucional Zero-Typing (`[[feedback-zero-typing-constitutional]]`)
- Norma constitucional IA ubicua que aprende (`[[feedback-ia-ubicua-aprendiendo]]`)
- `production.incident_quick_report` (target INSERT final)
- `ai.action_proposals` (audit IA)
