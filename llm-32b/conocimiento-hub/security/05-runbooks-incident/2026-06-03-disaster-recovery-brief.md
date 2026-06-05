# Brief Disaster Recovery completo PaverOS

**Origen**: gap detectado 2026-06-03 — `compliance.dr_drills = 0` filas.
**Estado**: brief técnico + plan ejecución.
**Concilio**: 6 expertos firma (Rol 1/4/16/22/23/35).

## 1. Estado actual

| Componente | Estado | Detalle |
|---|---|---|
| Recovery model BD | ✅ FULL | Permite point-in-time recovery |
| Backup full mensual | ✅ | Última: 2026-06-02 14:22 (pre-GrupoPaver reorg) |
| Backup diff | ⚠️ | Nightly automated, verificar última via `backup.backup_catalog` |
| Backup log | ✅ | Última: 2026-06-02 19:30 |
| Encryption AES_256 | ✅ V529 | Cert vigente hasta 2076 |
| TDE | ✅ V414 | Filesystem-level encryption |
| Tablas DR | ✅ | `dome_dr.backup_catalog`, `replication_status`, `restore_log` |
| **DR drills documentados** | ❌ | `compliance.dr_drills = 0` filas |
| Iron Mountain offsite custody | ❌ | Pendiente, certs locales únicamente |
| RTO/RPO objetivos definidos | ⚠️ | No documentado en `dome_core.config_kv` |
| Runbook DR | ⚠️ | Disperso, falta consolidar |

## 2. Gaps críticos

1. **0 DR drills ejecutados**: violación implícita IATF §6.1 (riesgos y oportunidades) + SOC2 CC9.1 (BCP).
2. **Iron Mountain offsite missing**: certs solo en local. Catastrofe física → BD perdida.
3. **RTO/RPO no formalizados**: sin objetivos, no se puede medir cumplimiento.
4. **Runbook DR no centralizado**: Director sería único capaz de recuperar.

## 3. Objetivos RTO/RPO propuestos

| Servicio | RPO (max data loss) | RTO (max downtime) | Mecanismo |
|---|---|---|---|
| BD PaverBD producción | 15 min | 4h | Log backup cada 15 min + full nightly + restore |
| Frontend + backend API | 1h | 2h | NSSM service restart + nginx config from git |
| Ollama LLM stack | 24h | 4h | Modelos re-descarga from registry (ollama pull) |
| Storage attachments (DMS) | 1h | 8h | Replicación rsync nightly a NAS interno (futuro Iron Mountain) |
| audit_ledger histórico | 0 (zero loss) | 4h | TDE + log backup 5 min + offsite quincenal |

Estos targets se persisten en `dome_core.config_kv` como `dr_rto_<servicio>_hours` y `dr_rpo_<servicio>_minutes`.

## 4. Plan acción 4 fases

### Fase 1 — V686 RTO/RPO formalizados (~1h)

Migración nueva: `V686_dr_rto_rpo_config.sql`

- INSERT en `dome_core.config_kv` 10 keys RPO/RTO.
- Trigger validación: si nuevo backup full registrado, comprobar gap vs RPO target.
- INV `INV-DR-RTO-RPO-DEFINED` verifica las 10 keys existen + values numéricos válidos.

### Fase 2 — V687 DR drill scheduler + INV (~2h)

Migración nueva: `V687_dr_drill_scheduler.sql`

- Insertar 4 DR drill scheduled futuros (trimestral) en `compliance.dr_drills`:
  - 2026-09-01: restore BD a entorno sandbox (RTO test)
  - 2026-12-01: full BCP simulation (restore + apps + workers)
  - 2027-03-01: Iron Mountain offsite retrieval test
  - 2027-06-01: anniversary review IATF compliance
- INV `INV-DR-DRILL-SCHEDULE-COMPLETE` verifica 4+ drills programados futuros.
- INV `INV-DR-DRILL-LAST-12-MONTHS` verifica al menos 1 drill ejecutado últimos 12 meses (warn si 0).

### Fase 3 — V688 Iron Mountain offsite custody (~2h)

Migración nueva: `V688_iron_mountain_offsite.sql`

- Tabla `dome_dr.offsite_custody` (registro envíos offsite):
  - `custody_id UUID PK`
  - `vendor VARCHAR(60)` ('Iron Mountain' | 'AWS S3 Glacier' | ...)
  - `vendor_ref VARCHAR(120)` (tracking number)
  - `assets_inventory NVARCHAR(MAX)` (JSON listing files)
  - `shipped_at DATETIME2(7)`
  - `received_at DATETIME2(7) NULL`
  - `retrieved_at DATETIME2(7) NULL`
  - `retention_until DATE`
  - `cert_link VARCHAR(800)` (chain of custody cert)
  - `hash_chain VARBINARY(32)` (audit integration)
- INV `INV-DR-IRON-MOUNTAIN-FRESH` warn si última envío > 90 días (target trimestral).
- Trigger DENY DELETE retention 7 años (auditoría externa).

### Fase 4 — Runbook DR consolidado (~3h)

Doc consolidado en `F:\PaverOS\GrupoPaver\docs\runbooks\disaster_recovery_master_runbook.md`:

- Esceña 1: BD corrupción tabla individual → restore selectivo
- Esceña 2: BD instance failure → restore full + log replay
- Esceña 3: filesystem PaverOS corrupto → reinstall + restore BD
- Esceña 4: ransomware → offline backup retrieval + isolated restore
- Esceña 5: catastrofe física (incendio/inundación) → Iron Mountain retrieval
- Esceña 6: cyberataque mesh → quarantine + clean rebuild
- Para cada esceña: pre-requisitos, comandos exactos, validación post, INV checks.

## 5. Concilio firmas 6-0

| Rol | Firma | Comentario |
|---|---|---|
| 1 Arquitecto BD | ✅ | TDE + recovery FULL ya OK, falta drills |
| 4 DevOps | ✅ | Runbook centralizado mejora reliability |
| 16 Mantenimiento (continuidad) | ✅ | DR drills trimestrales alineados con calendario calibración |
| 22 Compliance IATF | ✅ | Cierra §6.1 riesgos y §9.3 management review BCP |
| 23 Continuidad Digital | ✅ | Iron Mountain offsite es gap crítico — alta prioridad |
| 35 Calidad/Compliance | ✅ | SOC2 CC9.1 + ISO 27001 A.17 cubiertos |

## 6. Estimación total

| Fase | Horas |
|---|---|
| V686 RTO/RPO config | 1h |
| V687 drill scheduler + 2 INV | 2h |
| V688 Iron Mountain offsite tabla + INV + trigger | 2h |
| Runbook DR maestro 6 escenas | 3h |
| Tests pytest DR scenarios (mocked) | 2h |
| **Total** | **10h** |

## 7. Pre-requisitos Director

- Confirmar vendor offsite (Iron Mountain vs alternativa).
- Confirmar RTO/RPO targets (§3) — ajustar si necesario.
- Programar primera ejecución DR drill real (sandbox restore).

## 8. Referencias

- ADR-007 Recovery model strategy (2026-05-19)
- V414 TDE BD encryption
- V529 Backup encryption certs hasta 2076
- IATF 16949 §6.1 + §9.3
- SOC2 CC9.1 BCP
- ISO 27001 A.17 Information security aspects of business continuity
