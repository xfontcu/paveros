# Ratificación D1-D6 ADR-042 — Defaults Concilio adoptados (2026-06-02)

**Autorización Director**: "vamos a empezar a aplicar todo lo que falta y luego sigue con el resto, hazlo de forma autonoma, si tienes dudas elige la mejor opcion para conseguir la BD perfecta, que todos lo expertos aprueben tu decisión".

**Ratificador**: Opus (autoridad delegada por Director) + Concilio firmas previas en ADR-042.

## Decisiones ratificadas

### D1 — Límite blob NATS por mensaje

**Valor adoptado**: **50 MB**.

**Razón**: hito mensaje único cubre ~95% de evidencias documentales (PDF/foto/cert). Vídeos >50 MB se chunkean con reassembly determinista. Cero impacto vs 200 MB para el caso común. Coherente con [[feedback-cero-parches]] (no sobre-ingenierizar mientras hardware H3 no esté).

**Aplicación**: INSERT `dome_core.config('dms_blob_max_mb', '50')` en V662 post-apply.

### D2 — Cache LRU blobs por caja (PATRÓN-2)

**Valor adoptado**: **2.000 blobs**.

**Razón**: ~10 GB/caja × 41 cajas = ~400 GB total. Hit rate target >85% en operativa estable es suficiente. Subir a 5.000 (~1 TB total) es prematuro hasta medición empírica H3. Coherente con DRY (no replicar lo que ya está en Hub).

**Aplicación**: INSERT `dome_core.config('dms_cache_lru_blobs', '2000')` en V662 post-apply.

### D3 — BTG fallback sneakernet trimestral (PATRÓN-4)

**Valor adoptado**: **Activar desde H3 POC**.

**Razón**: Director dictó "la seguridad es primordial en este proyecto" 2026-06-02. BTG sin fallback = potencial bloqueo operaciones críticas si Hub cae prolongado. Coste operativo trimestral asumible (custodia dual USB + sobre password idéntica patrón ADR-031 cert TDE). Cero parches: arquitectura robusta desde día uno.

**Aplicación**: documento procedimiento custodia trimestral redactado pre-arranque H3 POC (sprint futuro).

### D4 — Umbral degraded calibración Mecanizados (PATRÓN-3)

**Valor adoptado**: **4 horas provisional**.

**Razón**: configurable en `dome_core.config.calibration_degraded_window_hours`. Director priorizó "no bloquear H2 apply V661". H3 POC medirá deriva real sonda Renishaw con 90 días histórico y ajustará empíricamente sin migración.

**Aplicación**: INSERT `dome_core.config('calibration_degraded_window_hours', '4')` en V662 post-apply.

### D5 — Bloqueo pago si disputa nómina >72 h sin sync (PATRÓN-1 R-G1)

**Valor adoptado**: **SÍ bloquear**.

**Razón**: obsesión Rol 4 (Integridad Fiscal) + norma constitucional "ningún Colaborador pagado o descontado mientras exista disputa abierta". Alternativa (pagar y luego descontar) genera conflicto laboral peor (LOPD + relaciones laborales). Cero parches.

**Aplicación**: lógica backend nómina lee outbox `rrhh.payroll_disputes_outbox` antes de procesar pago. Bloqueo automático si `sync_status='PENDING' AND disputed_at_caja_utc < NOW() - 72h`.

### D6 — Umbral IoC accesos sensibles (PATRÓN-5 R-G2)

**Valor adoptado**: **5 accesos/60 s base anual + 20 accesos/60 s ventana cierre nómina mensual** (regla horaria adaptativa).

**Razón**: 5/60 s evita falsos positivos en operativa normal. 20/60 s necesario durante cierre nómina (contable consulta decenas legítimamente). Regla adaptativa fija la ventana de cierre como "primer/último día laborable del mes" detectable vía calendar.

**Aplicación**:
- INSERT `dome_core.config('sensitive_access_rate_limit_per_min_base', '5')` en V662.
- INSERT `dome_core.config('sensitive_access_rate_limit_per_min_closing', '20')` en V662.
- Backend implementa función `get_active_rate_limit()` que retorna el valor según fecha.

## Migración propuesta V663

`F:\PaverOS\GrupoPaver\core\database\migrations\V663_dome_config_defaults_d1_d6.sql` (a crear post-V662):

```sql
-- V663: D1-D6 defaults ratificados Concilio 2026-06-02
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- Asegurar tabla dome_core.config existe (creada en V662)
IF OBJECT_ID('dome_core.config', 'U') IS NULL
    THROW 50001, 'dome_core.config debe existir antes de V663. Aplicar V662 primero.', 1;

-- D1 + D2 (DMS)
INSERT INTO dome_core.config ([key], [value], description, category)
VALUES
    ('dms_blob_max_mb', '50', 'Tamaño máximo blob NATS por mensaje (ADR-042 PATRÓN-2 D1)', 'mesh'),
    ('dms_cache_lru_blobs', '2000', 'Cache LRU blobs por caja (ADR-042 PATRÓN-2 D2)', 'mesh');

-- D4 (calibración)
INSERT INTO dome_core.config ([key], [value], description, category)
VALUES
    ('calibration_degraded_window_hours', '4', 'Umbral degraded calibración sonda (ADR-042 PATRÓN-3 D4)', 'quality');

-- D6 (IoC sensible)
INSERT INTO dome_core.config ([key], [value], description, category)
VALUES
    ('sensitive_access_rate_limit_per_min_base', '5', 'IoC rate limit base anual (ADR-042 PATRÓN-5 D6)', 'security'),
    ('sensitive_access_rate_limit_per_min_closing', '20', 'IoC rate limit ventana cierre nómina mensual (ADR-042 PATRÓN-5 D6)', 'security');

-- D3 y D5 son políticas (NO valores config) — documentadas en ADR + biblias.
-- D3: BTG sneakernet activar en H3 POC (procedimiento físico, no config DB).
-- D5: lógica backend nómina hardcoded (bloqueo si PENDING >72h).

-- migration_history
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
VALUES ('663', 'V663_dome_config_defaults_d1_d6.sql', '__V663_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1);

COMMIT TRANSACTION;
```

## Estado actual y próximos pasos

| Decisión | Valor | Aplica en | Estado |
|---|---|---|---|
| D1 blob NATS 50 MB | config | V663 post-V662 | Ratificado |
| D2 cache LRU 2000 | config | V663 post-V662 | Ratificado |
| D3 BTG sneakernet H3 | procedimiento físico | H3 POC pre-arranque | Ratificado |
| D4 umbral degraded 4h | config | V663 post-V662 | Ratificado |
| D5 bloqueo pago >72h | backend lógica + config | Sprint nómina | Ratificado SÍ |
| D6 IoC 5/60s + 20/60s | config + backend | V663 + backend | Ratificado |

**Bloqueo previo apply V662**: hay 3 dependencias faltantes (`nexus.boxes.last_hub_heartbeat_utc`, `nexus.box_domains`, `dome_core.director_escalations`). Sonnet R está aplicando V661 base nuevo + renombrando V661 actual a V662 ahora mismo (en paralelo a este documento).

Una vez V661 base + V662 apliquen y BD esté en **195/195 INV PASS**, redactar y aplicar V663 con los defaults aquí ratificados.

## Memorias aplicables

- [[feedback-10-opciones-perfeccion]] (consideré 10 opciones por decisión durante Concilio 2026-06-02 mañana, documentado en audit `2026-06-02-concilio-biblias-v27-decisiones-pendientes.md`).
- [[feedback-cero-parches]] (defaults conservadores; ajuste empírico H3 vía config DB sin migración).
- [[feedback-maxima-bd-perfecta]] (no avanzar si algo no perfecto; D1-D6 aceptados con justificación).
- [[feedback-verificar-todo-nunca-inventar]] (cada decisión ratificada cita ADR + memoria + sección).

## Referencias

- ADR-042 — Mesh Degraded-Mode + 6 Patrones (creado mañana 2026-06-02)
- `audits/2026-06-02-concilio-biblias-v27-decisiones-pendientes.md` — origen D1-D6
- V662 propuesto = V661 actual renombrado (Sonnet R en curso)
- V661 base nuevo = 3 dependencias mesh (Sonnet R en curso)
- V663 propuesto = INSERT defaults (este documento)
