# ADR-042 — Mesh Degraded-Mode Behavior + Offline Outbox + Replicación Selectiva + BTG mesh-bound + Log canónico Hub

- **Status:** accepted (Concilio 7 expertos firmantes 2026-06-02 + Director Xavier Fontcuberta ratificación pendiente)
- **Sponsors:** Director Xavier Fontcuberta · Concilio 7 expertos (Roles 1, 4, 16, 22, 26, 35, 45) · Sonnets A/B/C cierre 2026-06-02 + Opus consolidación
- **Date:** 2026-06-02
- **Supersedes:** N/A
- **Superseded by:** N/A
- **Bibliografía:** ADR-005 RLS doble marca · ADR-008 BD Perfecta · ADR-025 enjambre Hub-Cajas air-gapped · ADR-029 matriz réplica · ADR-030 Hub Sync Service · ADR-031 TDE backup + cert distribution · ADR-033 OWASP A1–A10 + DR drill · ADR-036 mesh federated learning bidireccional · ADR-037 BD Perfecta Consolidación · ADR-038 audit-readiness automotive

---

## Contexto

El Concilio Forense 2026-06-01 revisó las 4 Biblias V27 en borrador desde 2026-05-12/15 (audit `2026-06-01-biblias-v27-review.md`). Resultado: 1 APROBADA, 3 SIGUEN BORRADOR con 9 gaps mesh documentados. El Director ordenó 2026-06-02 convocar Concilio de los Roles 1/4/16/22/26/35/45 para firmar los 3 borradores y cerrar los 9 gaps.

Disparados 3 Sonnets en paralelo (A=Mantenimiento, B=Mecanizados, C=RRHH) cada uno aplicando la norma constitucional **10 opciones / 100% perfección** por gap. Los 3 convergieron en **6 patrones canónicos transversales** que se solapan entre Biblias. Para cumplir **DRY constitucional** (no duplicar normas en 3 Biblias) y la **norma de ownership** (cada dept dueño de SU info, el resto consulta), este ADR consolida los 6 patrones en una única fuente de verdad. Las 3 Biblias V27 referencian este ADR en lugar de duplicar la especificación.

### Gaps cubiertos (9 en total, agrupados por patrón)

| Biblia | Gap | Descripción corta | Patrón aplicable |
|---|---|---|---|
| Mantenimiento Troqueles | M-G1 | Lights-out 24/7 sin Hub | PATRÓN-1 + PATRÓN-6 |
| Mantenimiento Troqueles | M-G2 | Replicación mesh `dms.document_references` | PATRÓN-2 |
| Mantenimiento Troqueles | M-G3 | Firma Roles 1/16/26/35 | Concilio 2026-06-02 |
| Mecanizados | C-G1 | Certificado calibración sonda <24h offline | PATRÓN-3 |
| Mecanizados | C-G2 | Break-the-Glass alcance mesh | PATRÓN-4 |
| Mecanizados | C-G3 | Firma Roles 1/26/35 | Concilio 2026-06-02 |
| RRHH | R-G1 | Disputa nómina offline | PATRÓN-1 (instancia RRHH) |
| RRHH | R-G2 | Log acceso LOPD/RGPD ubicación mesh | PATRÓN-5 |
| RRHH | R-G3 | Firma Roles 1/4/22/45 | Concilio 2026-06-02 |

---

## Decisión

Se establecen **6 patrones canónicos** de comportamiento mesh que toda Biblia, módulo backend y caja del enjambre deben respetar. Cada patrón es DRY: una sola especificación normativa aplicable a múltiples dominios.

### PATRÓN-1 — Outbox transaccional offline append-only + drenaje NATS al Hub Sync

**Aplicable a:** cualquier escritura crítica originada en una caja del mesh cuando el Hub no es alcanzable (apertura/cierre OF mantenimiento, fase CNC, disputa nómina, disputa PGO, evaluación, fichaje biométrico, registro IoT, etc.).

**Especificación canónica** (TODA tabla outbox MUST):

1. Tabla `<schema>.<entity>_outbox` separada de la tabla maestra del Hub. **Outboxes específicas por dominio** (no polimórficas) — preservan RLS per-schema y legibilidad.
2. PK `id BIGINT IDENTITY` + columna `<entity>_uuid UNIQUEIDENTIFIER UNIQUE` (idempotencia exactly-once en reconciliación).
3. `caja_id UNIQUEIDENTIFIER NOT NULL FK nexus.boxes(id)` — quién originó.
4. `local_timestamp_utc DATETIME2(7) NOT NULL` + `local_sequence_no BIGINT NOT NULL` — orden determinista al drenar.
5. `cosign_signature VARBINARY(MAX) NOT NULL` — firmado por la caja antes de salir (ADR-031 patrón).
6. `sync_status NVARCHAR(20) NOT NULL CHECK IN ('PENDING','SYNCED','REJECTED','CONFLICT_REVIEW')`.
7. `synced_at_hub_utc DATETIME2(7) NULL` + `hub_<entity>_id BIGINT NULL`.
8. `company_id UNIQUEIDENTIFIER NOT NULL` + `is_demo_data BIT NOT NULL DEFAULT 0` (ADR-005).
9. Append-only: ningún UPDATE retroactivo del payload. Cambios = nuevas filas.
10. Canal NATS JetStream: `paveros.<dominio>.v1.<caja_id>.outbox` con QoS at-least-once + cosign verify obligatorio en Hub antes de UPSERT maestra.
11. **SLA reconciliación: <60 s** desde restablecer heartbeat Hub (ADR-036 §B).
12. **Resolución de conflictos: `CONFLICT_REVIEW` + HITL obligatorio** (no last-write-wins). Notificación P2 al rol responsable del dominio; ratificación humana cierra el conflicto.
13. **Escalado obligatorio a Director si una fila queda `PENDING` >72h** sin sincronizar. Recurso disputado permanece bloqueado hasta resolución manual.
14. INV asociada `INV-<DOMINIO>-OUTBOX-DRAIN`: prohibido `PENDING > {umbral_config}` sin escalado. Umbral leído de `dome_core.config` (no literal en query) — permite ajuste empírico H3 sin migración.

**Instancias V27 definidas en V661:**

- `dome_core.mesh_offline_queue` (genérica para Mantenimiento Troqueles + otros dominios sin tabla específica) → cierre M-G1.
- `rrhh.payroll_disputes_outbox` → cierre R-G1.

**Instancias propuestas futuras (V663–V668, opcionales tras ratificación Director):**

- `maintenance.maintenance_order_disputes_outbox` (simetría con disputa OF V357).
- `manufacturing.cnc_run_disputes_outbox` (cierre fase mecanizado offline).
- `rrhh.pgo_evaluation_disputes_outbox` (PGO offline).

---

### PATRÓN-2 — Replicación selectiva binarios (metadatos AG + binarios NATS + cache LRU + cosign)

**Aplicable a:** cualquier blob documental adjunto a tablas que se repliquen mesh (`dms.document_references`, `docvault.document_links`, planos VISI, fotos forenses, vídeos LOTO, contratos PDF firmados, PPAP packs).

**Especificación canónica:**

1. **Metadatos** se replican vía Always On Availability Group según matriz ADR-029. Latencia objetivo <1 s.
2. **Binarios** viajan por canal propio NATS JetStream topic `paveros.dms.v1.<caja_id>.documents` con payload cosign-firmado (clave privada en HSM Hub, distribución pública ADR-031).
3. **Replicación selectiva por matriz ADR-029**: solo cajas con el schema asociado replicado reciben los blobs de ese dominio. Resto recibe únicamente metadatos. Ahorro storage estimado ~85%.
4. **Cache LRU local por caja**: configurable `dome_core.config.dms_cache_lru_blobs` (default propuesto: **2.000 blobs**, ratificación Director pendiente). Hit rate objetivo >85% en operativa estable.
5. **Verificación cosign obligatoria** antes de aceptar blob entrante. Firma inválida = rechazado + alerta P1 + IoC publicado al mesh (ADR-036 §D).
6. **Continuidad lights-out**: si Hub cae y blob no está en cache local, UI muestra placeholder "Evidencia en Hub — disponible al restablecer enlace" pero NO bloquea cierre de OF si los metadatos están replicados (el blob se reconcilia junto con la cola offline PATRÓN-1 al volver Hub).
7. **Límite tamaño payload NATS por mensaje**: configurable `dome_core.config.dms_blob_max_mb` (default propuesto: **50 MB**, ratificación Director pendiente). Vídeos >50 MB en chunks con reassembly determinista.
8. INV `INV-DMS-MESH-REPLICATED`: toda fila `dms.document_references` con `reference_type IN ('CLOSURE','EVIDENCE','SIGNATURE')` y `created_at_utc > {cutoff V661}` debe tener `replication_state='REPLICATED'` en todas las cajas con el schema replicado en <5 min. Legacy-exempt para filas pre-V661.

**Discrepancia detectada y resuelta** (R5 Sonnet A): el borrador V27 Mantenimiento citaba tipos lógicos `INSPECTION_REPORT/SPARE_CERTIFICATE/PHOTO_EVIDENCE/HANDOVER_NOTE` que **no existen** en el CHECK real de `dms.document_references.reference_type`. Los tipos canónicos son `CLOSURE/APPROVAL/EVIDENCE/ATTACHMENT/SIGNATURE/AUDIT_TRAIL` (V371 r2). Decisión: los tipos lógicos del borrador se mapean como sub-categorías de `EVIDENCE`/`CLOSURE` vía columna `notes` (no se amplía CHECK — cero parches). La Biblia Mantenimiento V27 firmada usa los 6 tipos reales.

---

### PATRÓN-3 — Cert-Replicated TTL-Ladder (credenciales operativas <24h)

**Aplicable a:** certificado calibración sonda Mecanizados, calibración par apriete Mantenimiento, vigencia EPI/formación L4 lights-out, vigencia firma planos VISI, vigencia revisión safety LOTO.

**Especificación canónica:**

1. Tabla canónica: `quality.calibration_records` (existente) o `<schema>.validity_records` por dominio con columnas `cert_valid_until_utc DATETIME2(7) NOT NULL` y `degraded_threshold_utc DATETIME2(7) NOT NULL` (verificar existencia antes — V662 si requieren ALTER).
2. **Replicación AG SÍNCRONO** (matriz ADR-029) — confirma para `quality.calibration_records`, `quality.control_plans`, `quality.dimensional_measurements`.
3. **Ladder operativo**:
   - `[0, degraded_threshold_utc)` → modo NORMAL.
   - `[degraded_threshold_utc, cert_valid_until_utc)` → modo **DEGRADED-WARN**: alerta visible operario, umbral inspección reforzado, ítems de alta criticidad (e.g. tolerancia ≤ IT6, EPI tipo III) bloqueados.
   - `>= cert_valid_until_utc` → BLOQUEADO. Solo PATRÓN-4 (BTG) permite override.
4. **Hub Sync NATS heartbeat de renovación**: topic `paveros.<schema>.v1.cert.refresh` cada 6 h. Caja pull + cosign verify + hot-swap atómico.
5. **Federación deltas a Hub** (ADR-036 §C): cada renovación genera `<dominio>_drift_delta` que viaja por telemetría inversa al Hub. Flower/FedProx agrega y broadcast — cajas aprenden patrones cross-caja sin compartir datos crudos (GDPR preserved).
6. **Default umbral degraded**: configurable `dome_core.config.<dominio>_degraded_window_hours` (default propuesto: **4 h** para calibración sonda Mecanizados, ratificación Director pendiente con medición empírica H3).
7. INV `INV-MEC-CALIB-CERT-REPLICATED` + análogas por dominio: por cada caja activa con dominio dependiente, existe cert con `cert_valid_until_utc > SYSUTCDATETIME() - 24h`.

---

### PATRÓN-4 — Break-the-Glass mesh-bound single-use cosign + biometric

**Aplicable a:** cualquier excepción operativa crítica que requiera override de un bloqueo del sistema (override calibración expirada, override LOTO mantenimiento, override autorización RRHH, override firma ausente, forensic override).

**Especificación canónica:**

1. Tabla canónica única: `dome_core.btg_redemption_log` (V661). **No** tabla polimórfica genérica `exception_redemption_log` — DRY conserva el esquema, no exige tabla única (decisión: outboxes específicas por dominio fueron preferidas en PATRÓN-1; BTG tiene un único uso transversal así que tabla única es adecuada).
2. Payload firmado con cinco campos obligatorios:
   - `caja_id_emitter` (FK `nexus.boxes`) — caja donde Rol 1 firma biométricamente.
   - `caja_id_target` (FK `nexus.boxes`) — caja donde se redime (puede ser la misma).
   - `nonce_uuid UNIQUEIDENTIFIER UNIQUE` — single-use absoluto.
   - `ttl_utc DATETIME2(7)` — máximo **15 minutos** desde emisión.
   - `reason_code NVARCHAR(40) CHECK IN ('CALIB_EXPIRED','BIOMETRIC_FAIL','HUB_UNREACHABLE','FORENSIC_OVERRIDE')`.
3. **Quorum doble obligatorio**: firma biométrica Rol 1 (FIDO2/WebAuthn) + firma cosign HSM Hub. Si Hub no alcanzable, fallback **paquete trimestral pre-firmado sneakernet** (custodia dual USB + sobre password idéntica patrón ADR-031 cert TDE) — solo activable tras biometría Rol 1 in-situ en caja target.
4. **Single-use absoluto**: UNIQUE index sobre `nonce_uuid`. Segundo intento = bloqueo caja target + alarma roja Caja 01 + escalado P0 Director.
5. **Mesh-bound, no mesh-wide**: la verificación `caja_id_target == caja_local.id` se hace localmente antes de aceptar. Mismatch = rechazo silencioso + alerta forensic + entrada `ai.audit_anomalies severity='CRITICAL'`.
6. **IoC propagation** (ADR-036 §D): cada redención publica evento `paveros.security.v1.btg.redeemed` al mesh. Si caja registra ≥2 BTG en 30 min, mesh eleva nivel a `AMBER` y exige re-confirmación Director antes de aceptar nuevos códigos.
7. **Zero-Typing**: operario nunca tipea código — escanea QR firmado o pulsa botón pre-autorizado emitido por la sesión biométrica Rol 1.
8. INV `INV-MEC-BTG-SINGLE-USE`: `COUNT(*) GROUP BY nonce_uuid HAVING COUNT > 1` esperado = 0. Severity=critical, category=security.

**Fallback sneakernet trimestral** (DR1 Sonnet B): activación recomendada desde **H3 POC** con coste operativo trimestral asumido (paridad ADR-031 cert TDE). Ratificación Director pendiente.

---

### PATRÓN-5 — Log auditable mesh: Hub canónico + outbox cifrado caja + RO Compliance + INV pre-acceso

**Aplicable a:** acceso a cualquier dato sensible bajo LOPD/RGPD/IATF confidencialidad — datos médicos, salariales, biométricos, evaluaciones PGO, planos VISI clasificados, fórmulas químicas, programas CNC propiedad OEM con NDA.

**Especificación canónica:**

1. **Tabla maestra ÚNICA en Hub** (canónico legal AEPD/DPO/ENS): `<schema>.sensitive_data_access_log` con `access_uuid UNIQUE`, `accessor_user_id`, `accessed_staff_id` (o `accessed_entity_id`), `data_category NVARCHAR(30) CHECK IN ('MEDICO','SALARIAL','BIOMETRICO','EVAL_PGO','PLANO_CONF','PROG_OEM_NDA','FORMULA')`, `access_reason`, `accessed_at_utc`, `caja_id`, `company_id`, `is_demo_data`, `cosign_signature`.
2. **Outbox local cifrada en caja consultante**: estructura espejo con `sync_status`, drena vía Hub Sync Service en <60 s (ADR-036). TDE caja (ADR-031). Purga automática 24 h post-`SYNCED` (mínimo strict need GDPR).
3. **Réplica RO en caja Compliance/Auditoría** según matriz ADR-029. El Auditor IATF/TISAX/AEPD trabaja sobre réplica sin cargar al Hub.
4. **Trigger pre-acceso obligatorio** (V662): toda SELECT sobre columnas marcadas con extended property `data_sensitivity IN ('MEDICO','SALARIAL','BIOMETRICO','PLANO_CONF','PROG_OEM_NDA','FORMULA')` requiere INSERT previo en outbox local. Sin INSERT → consulta rechazada con HTTP 451.
5. **RLS obligatorio** `fn_rls_company_and_demo` sobre maestra + outbox.
6. **INV-018 preserva `id`**: derecho de olvido GDPR pseudonimiza PII libre pero conserva trazabilidad financiera/legal del acceso.
7. **IoC propagation umbral configurable**: `dome_core.config.sensitive_access_rate_limit_per_min` con dos ventanas:
   - Base anual: **5 accesos/60 s** (default propuesto, ratificación Director).
   - Ventana cierre nómina mensual: **20 accesos/60 s** (regla horaria adaptativa) — eleva alerta DPO/Director si se supera.
8. INV `INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT`: por cada SELECT registrado a campo sensible (trigger V662), debe existir fila correspondiente en sensitive_data_access_log. Severity=critical, category=gdpr.

---

### PATRÓN-6 — Mesh Degraded-But-Operational + Split-Brain Quorum + Director Override L7

**Aplicable a:** todo el comportamiento de las 41 Cajas constitucionales cuando el Hub no responde o hay split-brain.

**Especificación canónica:**

1. **Heartbeat Hub**: cada caja envía heartbeat 30 s al Hub. Sin respuesta >30 s → caja entra modo `DEGRADED_OPERATIONAL`.
2. **Operación peer-to-peer entre cajas** (ADR-025 + ADR-036 §A): cajas con WireGuard VPN mesh siguen comunicando entre sí. Patrón mesh, NUNCA federación P2P para escribir a tablas maestras (ADR-029 master-slave preservado) — los peers se usan para coordinación, cache LRU compartida y propagación IoC, no para escritura de verdad.
3. **Escritura en degraded**: solo permitido en outboxes locales (PATRÓN-1). Tablas maestras del Hub no se escriben hasta que Hub vuelve.
4. **Split-brain detección**: dos sub-redes mesh desconectadas detectadas vía gossip protocol. Sub-red con **quorum mayoritario de cajas declaradas como autoridad** sigue operativa; sub-red minoritaria entra read-only automáticamente.
5. **Director Override L7**: con doble firma biométrica + cosign HSM, el Director puede override quorum decision (transferir autoridad, forzar reconciliación manual, declarar incident response). Cada override genera fila `ai.audit_anomalies` y notificación P0 a stakeholders.
6. **Reconciliación al recuperar Hub**: SLA <60 s. Drenaje determinista por orden `(local_timestamp_utc, caja_id, local_sequence_no)` para outboxes; verificación cosign; UPSERT idempotente por UUID.
7. **Quarantine automática mesh** (ADR-036 §D): si caja detectada comprometida (failed integrity, anomaly behavior), Hub revoca cert + mesh peers stop accepting traffic + caja aislada <30 s + Director notificado P0.

---

## Implementación

### Migración V661 (en redacción por Sonnet D, 2026-06-02)

- `dome_core.mesh_offline_queue` (PATRÓN-1 genérica)
- `dms.document_replication_status` (PATRÓN-2)
- `dome_core.btg_redemption_log` (PATRÓN-4)
- `rrhh.payroll_disputes_outbox` (PATRÓN-1 instancia RRHH, cierre R-G1)
- `rrhh.sensitive_data_access_log` + `_outbox` (PATRÓN-5, cierre R-G2 — DDL en V661; trigger pre-acceso en V662)
- 6 invariantes: `INV-MESH-OFFLINE-DRAIN`, `INV-DMS-MESH-REPLICATED`, `INV-MEC-BTG-SINGLE-USE`, `INV-MEC-CALIB-CERT-REPLICATED`, `INV-RRHH-PAYROLL-OUTBOX-DRAIN`, `INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT`.
- Legacy-exempt cutoff = `SYSUTCDATETIME()` aplicación V661 (patrón V650–V654).

### Migración V662 propuesta (post-ratificación Director)

- Trigger `trg_sensitive_select_requires_log` (PATRÓN-5 §4).
- ALTER de `quality.calibration_records` si faltan columnas `cert_valid_until_utc` / `degraded_threshold_utc` (verificar).
- INSERT defaults en `dome_core.config` (umbrales, blob_max_mb, cache_lru_blobs).

### Migraciones V663–V668 propuestas (opcionales, ratificación caso a caso)

- V663 `maintenance.maintenance_order_disputes_outbox`
- V664 `manufacturing.cnc_run_disputes_outbox`
- V665 `rrhh.pgo_evaluation_disputes_outbox`
- V666 `maintenance.medical_history_access_log` (PATRÓN-5 acceso histórico médico ajustador)
- V667 `engineering.cnc_program_oem_access_log` (PATRÓN-5 acceso programa OEM NDA)
- V668 `engineering.visi_confidential_access_log` (PATRÓN-5 acceso planos CONFIDENCIAL)

### Calendario

- **H2 (próximas 4 semanas)**: V661 apply tras ratificación Director + smoke INV.
- **H3 POC**: medición empírica `dms.cache.hit_rate`, `dms.blob.size_p99`, `calibration.degraded_window` con datos reales → ajuste defaults en `dome_core.config` sin migración.
- **H3 prod**: V662 trigger pre-acceso + V663–V668 según prioridad Director.

---

## Consecuencias

### Positivas

1. **Resiliencia 100% lights-out**: las 3 Biblias V27 cubren turno desatendido sin Hub con outboxes append-only firmadas. Cero pérdida de eventos.
2. **DRY constitucional preservado**: una sola especificación en este ADR, 3 Biblias y N módulos backend referencian. Cero duplicación.
3. **Auditabilidad IATF 16949 §8.4.3 + LOPD/RGPD Art. 30 + ISO 17025 §6.4**: cada acceso sensible y cada intervención cripto-firmada con timestamp HSM-certificado.
4. **Velocidad reconciliación**: SLA <60 s tras heartbeat recuperado.
5. **GDPR compliant**: federated learning (ADR-036 §C) + soberanía dato 100% on-prem + RLS ADR-005.
6. **Verificabilidad**: 6 invariantes nuevas elevan el total de 189 a **195/195 PASS target** post-V661.

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Complejidad esquemas outbox por dominio | Patrón canónico documentado aquí + boilerplate copiable |
| Storage cache LRU 2.000 blobs × 41 cajas ≈ 400 GB total | Cache configurable; default conservador |
| NATS JetStream payload <50 MB | Chunks reassembly determinista; compresión hardware si Director aprueba 200 MB |
| Conflict review HITL ralentiza vs last-write-wins | Cero margen Error Cero — HITL alineado constitución |
| BTG fallback sneakernet trimestral coste operativo | Paridad ADR-031 cert TDE; trimestral aceptable |
| Trigger pre-acceso V662 puede penalizar SELECTs | Indexes optimizados sobre outbox + cache statement |

### Riesgos identificados

- **Cardinalidad log sensible**: cierre nómina mensual puede generar >100 accesos/min legítimos. Mitigación: regla horaria adaptativa (5/60 s base, 20/60 s ventana cierre).
- **Volume vídeos lights-out**: cámara forense puede generar vídeos >500 MB. Mitigación: chunks + límite blob 50 MB por mensaje NATS.
- **Conflictos cola offline simultánea Caja A + Caja B sobre misma OF**: `CONFLICT_REVIEW` + ratificación Rol responsable.

---

## Decisiones operativas pendientes ratificación Director

Documentadas en `F:\PaverOS\GrupoPaver\audits\2026-06-02-concilio-biblias-v27-decisiones-pendientes.md` (preguntas SÍ/NO):

| # | Decisión | Default Concilio | Pendiente Director |
|---|---|---|---|
| D1 | Límite blob NATS por mensaje | 50 MB | ¿Subir a 200 MB con compresión hardware? |
| D2 | Cache LRU blobs por caja | 2.000 | ¿Subir a 5.000? |
| D3 | BTG fallback sneakernet trimestral | Activar H3 POC | ¿Diferir a H4? |
| D4 | Umbral degraded calibración | 4 h provisional | ¿Validación empírica antes de fijar? |
| D5 | Bloqueo pago si disputa >72 h sin sync | SÍ recomendado | ¿Confirmar SÍ? |
| D6 | Umbral IoC accesos sensibles | 5/60 s base + 20/60 s ventana cierre | ¿Confirmar regla horaria adaptativa? |

Decisiones tomadas por norma constitucional (sin escalado Director):

- Conflict resolution: `CONFLICT_REVIEW` + HITL (no last-write-wins) — Error Cero + HITL constitución.
- Umbrales movidos a `dome_core.config` (no literal en query INV) — best practice ingeniería.
- Tipos `reference_type` reales del CHECK (`CLOSURE/APPROVAL/EVIDENCE/ATTACHMENT/SIGNATURE/AUDIT_TRAIL`) usados en Biblia Mantenimiento V27 firmada — verificar todo nunca inventar.
- Outboxes específicas por dominio (no polimórfica) — RLS per-schema + legibilidad.
- "Colisión PATRÓN-1 con ADR-005 doble marca en RRHH" (DR4 Sonnet B): falsa alarma — ADR-005 es RLS no doble marca de outbox. Outboxes heredan `company_id` + `is_demo_data` igual que cualquier tabla.

---

## Voto del Concilio (firmas formales)

- **Rol 1 (Arquitecto de Bases de Datos — Normalización y Diccionario de Datos)** firma — las 6 tablas nuevas (V661) están en 3NF estricta, reutilizan diccionario canónico V27 (`company_id`, `is_demo_data`, UUID idempotencia, timestamps UTC, cosign_signature), respetan ADR-005 RLS y son aditivas. Cero parches, cero duplicación.
- **Rol 4 (Ingeniero DevOps — Automatización Backups y Recuperación)** firma — todas las tablas nuevas heredan TDE (V529, ADR-031) y entran en Always On AG ADR-029 con RTO/RPO ADR-027. Outbox locales incluidos en backup AES-256 por caja. Drift bloqueable por hooks CI.
- **Rol 16 (Analista de Negocio — Relevancia del Dato)** firma — ninguna pérdida de relevancia funcional por la cola offline; replicación selectiva ADR-029 garantiza que cada caja ve solo lo que necesita; trazabilidad lecciones aprendidas Rol 35 (V366/V376) opera idéntica online/offline.
- **Rol 22 (Facilitador Formación L&D — Brecha de Conocimiento)** firma — Zero-Typing preservado, IA local guía paso a paso con HITL, log sensible permite instruir formaciones LOPD basadas en patrones reales (no anécdotas).
- **Rol 26 (Mecanización CNC — Precisión Micrónica. Cero margen)** firma — firma biométrica preserva timestamp HSM-certificado en cola offline sin retroactividad; metrología en AG SÍNCRONO ADR-029 sin lag; cosign garantiza evidencia bit-a-bit.
- **Rol 35 (Mejora Continua y MTM — Economía de Movimientos)** firma — ajustador nocturno no realiza movimiento adicional, cola transparente, cache LRU elimina latencia evidencias históricas, federación `metrology_drift_delta` alimenta `v_spc_phase_durations` (V367) sin movimiento físico de datos.
- **Rol 45 (Arquitecto Automatización VISI y Scripting Python — Traducción sin Errores)** firma — outbox transaccional con UUID UNIQUE = idempotencia exact-once en reconciliación Hub Sync (ADR-030); cosign impide tampering NATS (ADR-031); scripts sync deterministas y testeables.

**Estado:** APROBADO por Concilio 7 expertos 2026-06-02. Pendiente ratificación final Director Xavier Fontcuberta de las 6 decisiones operativas listadas + apply V661.
