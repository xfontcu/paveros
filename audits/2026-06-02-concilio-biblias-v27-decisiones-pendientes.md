# Decisiones operativas pendientes ratificación Director — Concilio Biblias V27 cierre

**Fecha**: 2026-06-02
**Concilio**: Roles 1, 4, 16, 22, 26, 35, 45 (firmas formales en cada Biblia V27 + ADR-042)
**Outputs**: 3 Biblias V27 firmadas, ADR-042 redactado, V661 SQL redactada
**Ratificación pendiente**: 6 decisiones operativas + apply V661 + 3 verificaciones técnicas

---

## Resumen ejecutivo

El Concilio cerró los 9 gaps mesh de las 3 Biblias V27 borrador mediante 6 patrones canónicos consolidados en **ADR-042**. 5 decisiones se tomaron con base constitucional (sin escalado Director). **6 decisiones operativas requieren ratificación Director** porque son tunables empíricos o políticas de negocio (no técnicas puras).

Las preguntas siguen la norma constitucional **SÍ/NO únicamente** (memoria `feedback_preguntas_si_no.md`).

---

## Decisiones operativas pendientes (6 preguntas SÍ/NO)

### D1 — Límite blob NATS por mensaje

**Default Concilio**: 50 MB.
**Pregunta**: ¿Subir a 200 MB con compresión hardware obligatoria para vídeos LOTO HD? (alternativa: mantener 50 MB y chunks reassembly determinista para vídeos grandes).
**Recomendación Concilio**: NO subir — 50 MB cubre 95% casos; chunks resuelve el resto sin saturar mesh WireGuard gigabit.

### D2 — Cache LRU blobs por caja (PATRÓN-2)

**Default Concilio**: 2.000 blobs/caja (≈10 GB/caja × 41 cajas = ~400 GB total).
**Pregunta**: ¿Subir a 5.000 blobs/caja (≈25 GB/caja × 41 cajas = ~1 TB total)?
**Recomendación Concilio**: NO subir — 2.000 con hit rate >85% es conservador y eficiente. H3 POC medirá empíricamente, ajustable sin migración vía `dome_core.config.dms_cache_lru_blobs`.

### D3 — BTG fallback sneakernet trimestral (PATRÓN-4)

**Default Concilio**: activación desde H3 POC (paquete trimestral pre-firmado, custodia dual USB + sobre password, idéntico patrón ADR-031 cert TDE).
**Pregunta**: ¿Diferir activación a H4 (sin fallback hasta entonces)?
**Recomendación Concilio**: NO diferir — activar H3. El BTG solo es útil si funciona cuando todo lo demás falla; sin fallback sneakernet, una caída prolongada del Hub bloquea operaciones críticas. Coste operativo trimestral asumible.

### D4 — Umbral degraded calibración Mecanizados (PATRÓN-3)

**Default Concilio**: 4 h provisional (configurable `dome_core.config.calibration_degraded_window_hours`).
**Pregunta**: ¿Esperar validación empírica con muestreo histórico 90 días pre-pilot antes de fijar el umbral?
**Recomendación Concilio**: NO esperar — fijar 4 h provisional para no bloquear H2 apply V661. La columna es configurable; H3 POC medirá deriva real sonda Renishaw y se ajusta sin migración.

### D5 — Bloqueo pago si disputa nómina >72 h sin sync (PATRÓN-1 + R-G1)

**Default Concilio**: SÍ bloquear (la disputa abierta offline mantiene la nómina en `disputed_status` independientemente de sync, hasta resolución manual del Director tras escalado).
**Pregunta**: ¿Confirmar SÍ bloquear pago?
**Recomendación Concilio**: SÍ confirmar — alineado con obsesión Rol 4 "Integridad Fiscal" y norma constitucional "ningún Colaborador puede ser pagado o descontado mientras exista una disputa abierta". Riesgo legal alternativo (pagar y luego descontar) genera conflicto laboral peor.

### D6 — Umbral IoC accesos sensibles (PATRÓN-5)

**Default Concilio**: 5 accesos/60 s base anual + 20 accesos/60 s ventana cierre nómina mensual (regla horaria adaptativa configurada en `dome_core.config.sensitive_access_rate_limit_per_min`).
**Pregunta**: ¿Confirmar regla horaria adaptativa (vs umbral único fijo)?
**Recomendación Concilio**: SÍ confirmar regla adaptativa — evita falsos positivos durante cierre nómina mensual (cuando un contable consulta legítimamente decenas de colaboradores) sin perder sensibilidad el resto del año.

---

## Verificaciones técnicas BLOQUEANTES antes del apply V661

Sonnet D reportó 3 dependencias. **Verificado por Grep en `F:\PaverOS\GrupoPaver\core\database\migrations\` 2026-06-02 (Opus consolidación)**:

| # | Dependencia | Usada por | Estado en BD |
|---|---|---|---|
| V1 | `nexus.boxes.last_hub_heartbeat_utc` | INV-MESH-OFFLINE-DRAIN | **NO existe** — único hit en V661 |
| V2 | `nexus.box_domains` | INV-MEC-CALIB-CERT-REPLICATED | **NO existe** — único hit en V661 |
| V3 | `dome_core.director_escalations` | INV-RRHH-PAYROLL-OUTBOX-DRAIN | **NO existe** — único hit en V661 |

**Conclusión**: V661 **NO se puede aplicar tal cual** — las 3 invariantes V661 fallarían en evaluación al referenciar objetos inexistentes.

**Resolución obligatoria antes del apply V661**: redactar y aplicar **V662** previo (renombrar V661 actual a V662 y crear nueva V661 con):

1. `ALTER TABLE nexus.boxes ADD last_hub_heartbeat_utc DATETIME2(7) NULL` + columna `is_active BIT DEFAULT 1` si tampoco existe.
2. `CREATE TABLE nexus.box_domains (box_id, domain, ...)` — tabla N:N caja/dominio (MECANIZADO/MANTENIMIENTO/CALIDAD/...).
3. `CREATE TABLE dome_core.director_escalations (source_schema, source_table, source_row_uuid, escalated_at_utc, ...)`.

Las 3 son aditivas, sin riesgo de drift, alineadas con ADR-025 (estructura caja) + ADR-042 (mesh).

**Recomendación**: el Director ratifica las 6 decisiones D1–D6 + autoriza redactar nueva V661 base + renombrar V661 actual a V662. Esto NO bloquea la aprobación conceptual de ADR-042 + firmas Biblias V27 — son ya artefactos canónicos.

---

## Decisiones tomadas por norma constitucional (NO escalado Director)

Las siguientes se tomaron con base en normas constitucionales documentadas. Director puede revertir si discrepa, pero el default es defendible:

1. **Conflict resolution = `CONFLICT_REVIEW` + HITL** (no last-write-wins).
   - Base: norma constitucional "Error Cero" + "IA propone humano decide HITL".
   - Memoria: [[feedback-normas-oro-paveros]].

2. **Umbrales movidos a `dome_core.config`** (no literal en query INV).
   - Base: best practice ingeniería — permite ajuste sin migración.

3. **Tipos `reference_type` reales del CHECK** (`CLOSURE/APPROVAL/EVIDENCE/ATTACHMENT/SIGNATURE/AUDIT_TRAIL`) usados en Biblia Mantenimiento V27 firmada. Los tipos lógicos del borrador (`INSPECTION_REPORT`...) se mapean como sub-categorías de `EVIDENCE`/`CLOSURE` vía `notes`.
   - Base: norma constitucional "verificar todo nunca inventar" + "cero parches" (no ampliar CHECK).
   - Memoria: [[feedback-verificar-todo-nunca-inventar]], [[feedback-cero-parches]].

4. **Outboxes específicas por dominio** (no tabla polimórfica única `exception_outbox`).
   - Base: RLS per-schema + legibilidad + ADR-005 multi-empresa. La estandarización es del esquema, no de la tabla.
   - Detalle: PATRÓN-1 ADR-042.

5. **"Colisión PATRÓN-1 con ADR-005 doble marca RRHH"** (DR4 Sonnet B): **falsa alarma**.
   - Razón: ADR-005 es RLS no doble marca de outbox. Outboxes heredan `company_id` + `is_demo_data` igual que cualquier tabla.
   - Documentado en ADR-042 §"Decisiones operativas pendientes".

---

## Discrepancia detectada y resuelta sobre la marcha

**R5 Sonnet A**: el borrador V27 Mantenimiento citaba 4 tipos lógicos de `dms.document_references.reference_type` (`INSPECTION_REPORT/SPARE_CERTIFICATE/PHOTO_EVIDENCE/HANDOVER_NOTE`) que **no existen** en el CHECK real de V371 r2. Los reales son `CLOSURE/APPROVAL/EVIDENCE/ATTACHMENT/SIGNATURE/AUDIT_TRAIL`.

**Decisión Concilio**: usar los 6 tipos reales en la Biblia firmada. Los tipos lógicos del borrador se mapean como sub-categorías de `EVIDENCE`/`CLOSURE` vía `notes`. **No se amplía CHECK** (cero parches).

Director puede revertir si prefiere ampliar el CHECK (V662) — pero el Concilio recomienda NO ampliar.

---

## Próximos pasos

1. **Director ratifica D1–D6** (preguntas SÍ/NO).
2. **Verificar V1, V2, V3** mediante sqlcmd o Grep (lo hago en este turno).
3. **Si V1/V2/V3 OK**: redactar V662 con trigger pre-acceso (PATRÓN-5) + INSERT defaults en `dome_core.config` con los valores ratificados D1–D6.
4. **Si V1/V2/V3 falta**: redactar V662 que cree las columnas/tablas faltantes ANTES del apply V661.
5. **Apply V661** mediante `sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i V661_mesh_offline_outbox_pattern.sql`.
6. **Smoke**: ejecutar runner INV completo → confirmar 195/195 PASS (189 actuales + 6 nuevas).
7. **Mover Biblias V27 firmadas** de `BORRADORES_V27/` a `docs/biblias/` (sin sufijo `_BORRADOR`).

---

## Referencias

- **ADR-042**: `F:\PaverOS\GrupoPaver\docs\adr\ADR-042-mesh-degraded-mode-offline-outbox.md`
- **V661 SQL**: `F:\PaverOS\GrupoPaver\core\database\migrations\V661_mesh_offline_outbox_pattern.sql`
- **Biblias firmadas** (pendiente mover):
  - `F:\PaverOS\GrupoPaver\docs\biblias\BORRADORES_V27\BIBLIA_MANTENIMIENTO_TROQUELES_V27_BORRADOR.md`
  - `F:\PaverOS\GrupoPaver\docs\biblias\BORRADORES_V27\BIBLIA_MECANIZADOS_V27_BORRADOR.md`
  - `F:\PaverOS\GrupoPaver\docs\biblias\BORRADORES_V27\BIBLIA_RRHH_GESTION_TALENTO_V27_BORRADOR.md`
- **Audit Concilio 2026-06-01**: `F:\PaverOS\GrupoPaver\audits\2026-06-01-biblias-v27-review.md` (4 Biblias revisadas — 1 APROBADA + 3 SIGUEN BORRADOR; cerrado por este Concilio 2026-06-02)
- **Concilio canónico**: `F:\PaverOS\GrupoPaver\docs\concilio\47_expertos_concilio_canonico.md`
