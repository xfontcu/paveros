# ADR-046 — Programa de Mantenimiento PaverOS (50 años PGO)

**Estado**: Proposed
**Fecha**: 2026-06-03
**Decisor final**: Director Xavier Fontcuberta
**Concilio que firma**: SecOps + DBA Senior + Reliability Engineer + IATF Auditor + Compliance Officer (5/47)
**Task**: #73 — "Programa de mantenimiento PaverOS para garantizar higiene y velocidad"
**Vincle**: ADR-040 (worker leadership lock) · ADR-045 (disk strategy)

---

## Contexto

PaverOS debe sostener **operación continua durante 50 años** (Promesa PGO — Principio de Generosidad Operativa, memoria `project_paveros_pgo_principio_generosidad_operativa`). Sin un programa de mantenimiento sistemático, la BD acumula:

- Fragmentación de índices → degradación performance (queries hot 10ms→500ms)
- Estadísticas obsoletas → query plans subóptimos
- Logs huérfanos y `__pycache__` saturando disco
- Audit ledger sin archivado → tabla activa >50M rows tras 1 año
- Certs TDE/PCI/Backup sin renovación → operativa colgando ad-hoc
- DBCC CHECKDB no corriendo → corrupciones latentes (ver incidente 2026-06-03 error 823)
- Iron Mountain shipping no programado → backup offsite tardío

El incidente 2026-06-03 (error 823 mssqlsystemresource.mdf) demostró que SIN scheduler automático, mantenimiento queda a manuales del Director — no escalable a 50 años.

**Director 2026-06-03**: *"quiero un programa de mantenimiento PaverOS para garantizar higiene y velocidad"* y *"guarda los programas de mantenimiento y seguridad en F:\PaverOS\Manteniment"*.

---

## Decisión

Implementar **Programa de Mantenimiento PaverOS** según especificación canónica:

- **Spec funcional**: `F:\PaverOS\Manteniment\PROGRAMA_MANTENIMIENTO_PAVEROS.md` (37 tareas D/W/M/Q/A redactadas por Opus)
- **Spec seguridad complementaria**: `F:\PaverOS\Manteniment\PROGRAMA_SEGURIDAD_PAVEROS.md`

### Componentes

1. **BD baseline (V712)**:
   - Schema `ops`
   - Tabla `ops.maintenance_history` (TEMPORAL SYSTEM_VERSIONING)
   - 5 SPs STUB: `dbo.sp_maint_{daily,weekly,monthly,quarterly,annual}`
   - 5 INV: `INV-MAINT-{DAILY,WEEKLY,MONTHLY,QUARTERLY,ANNUAL}-RECENT`

2. **Worker `maintenance_scheduler.py`**:
   - Patrón ADR-040 leadership lock (task name `maintenance_scheduler`)
   - pyodbc DEDICATED (memoria `feedback_pool_connection_dedicated_waitfor`)
   - Sin APScheduler: lógica `datetime` simple suficiente
   - Wake cada 60s, decide si toca daily/weekly/monthly/quarterly/annual
   - Timeout SP grande (4h por defecto)

3. **API REST `/maintenance/*`** (4 endpoints):
   - `GET /history` — últimas N ejecuciones
   - `GET /upcoming` — próximas ventanas calculadas
   - `POST /run/{frequency}` — trigger manual (sec_level≥4)
   - `GET /status` — último intento + último success por frecuencia

4. **UI Director** (futuro, no V712):
   - Calendar component `F:\PaverOS\GrupoPaver\core\frontend\src\pages\maintenance\MaintenanceCalendar.tsx`
   - Vista mensual + sign-off Director para tareas con HITL (M1, Q1-Q7, A1-A10)

---

## Plan implementación por fases

| Versión | Alcance | LOC SQL aprox. | Estado |
|---------|---------|---------------|--------|
| **V712** | Baseline: schema `ops` + tabla + 5 SPs STUB + 5 INV | ~250 | redactada 2026-06-03 |
| **V713** | Implementar D1-D10 (REORGANIZE INDEX, UPDATE STATISTICS WITH FULLSCAN, DBCC CHECKDB PHYSICAL_ONLY, audit_ledger archive, log rotation, `__pycache__` cleanup, TLog shrink, worker heartbeat, slow queries, disk audit) | ~450 | pendiente |
| **V714** | Implementar W1-W10 (DBCC CHECKDB FULL, REBUILD INDEX >70%, UPDATE STATISTICS sampling 50%, RESTORE VERIFYONLY, INV master, SMART check, telemetry rollup, RLS audit, TLS cert, partition rebuild) | ~500 | pendiente |
| **V715** | Implementar M1-M10 (Iron Mountain, compliance dossier, cert expiry 90d, capacity planning, worker baselines, log analyzer, DB growth, embedding GC, conversations archive, master tables review) | ~400 | pendiente |
| **V716** | Implementar Q1-Q7 (DR drill, pentest, Concilio 47 audit, Iron Mountain rotación, TDE cert rotación avanzada, RBAC review, capacity hardware) | ~350 | pendiente |
| **V717** | Implementar A1-A10 (cert rotation programada, schema housekeeping, ADR review, IATF audit externo, Biblias V27/V28 review, patentes/RDI, DR plan, licenses, ISO/IATF/REACH/CBAM dossier, 5S filesystem) | ~400 | pendiente |

---

## Alternativas consideradas

1. **APScheduler in-process** — descartado. Añade dependencia, mismo proceso que backend (riesgo crash conjunto), no compatible con worker leadership lock ADR-040.
2. **SQL Server Agent jobs** — descartado. SQL Server Agent no garantiza HA en single-node, mezcla scheduling-as-data con scheduling-as-code (peor auditabilidad), y mantenimiento HITL difícil.
3. **Cron externo Windows Task Scheduler** — descartado. Fuera del enjambre, sin observabilidad PaverOS, sin leadership lock cross-box, sin audit_ledger.
4. **Worker dedicado con leadership lock (ADR-040)** — **ELEGIDO**. Espejo exacto de `stt_worker.py`/`speech_worker.py`. Reutiliza patrón conocido + HA + observabilidad + auditabilidad.

---

## Dependencias

- **Bloqueantes**:
  - ADR-040 leadership lock (`dome_core.worker_leadership_lock`) — ya implementado
  - V707 TDE cert rotation — ya aplicado
  - `dbo.fn_resolve_is_demo_from_session()` — ya existe (V670+)
  - `dbo.sp_upsert_invariant` — ya existe
- **Recomendadas pero no bloqueantes**:
  - `nexus.event_bus` — usado best-effort, no bloquea si ausente
  - ADR-045 disk strategy — paralelo, no bloquea V712

---

## Compliance vinculación

- **IATF 16949** §9.1.1 Monitoring + §9.2 Internal Audit + §10.2 Nonconformity correction
- **ISO 27001** A.12.1.2 Change management + A.12.4 Logging + A.18.2 Compliance review
- **SOC 2** CC7.1-CC7.5 System operations
- **PCI-DSS** 3.5.1 cert rotation + 10.2 audit logs + 11.5 critical files monitoring
- **REACH/CBAM** quarterly reporting deadlines
- **PGO 50 años** constitutional

---

## Riesgos & Mitigaciones

| Riesgo | Probabilidad | Impacto | Mitigación |
|--------|--------------|---------|------------|
| Worker scheduler caído sin alertar | Media | Alto | INV-MAINT-*-RECENT detectan staleness |
| SP timeout durante DBCC CHECKDB FULL en BD grande (>500GB) | Baja | Medio | `MAINT_SP_TIMEOUT_S=14400` (4h) configurable |
| Conflicto con backup ventana | Baja | Alto | Daily a 03:00 vs backup 02:00 (1h gap); spec verifica |
| Falsos positivos overdue tras outage planificado | Media | Bajo | INVs tienen ventanas conservadoras (26h/8d/32d) |
| Cambio de hora local DST | Baja | Bajo | Lógica usa hora local servidor — DST se respeta nativamente |

---

## Plan de rollout

1. **Día 0** (2026-06-03 post-recovery 823): V712 redactada, archivos worker + routes + tests + ADR completos.
2. **Día 0+**: Director valida recovery 823 ok → aplicar V712 (`@apply=1`).
3. **Día 1**: Integrar worker en `main.py` lifespan (con leadership lock).
4. **Día 1+1h**: Verificar INV-MAINT-DAILY-RECENT pasa tras primera ventana 03:00.
5. **Semana 1**: V713 implementar D1-D10 real.
6. **Semana 2-4**: V714-V717 progresivos.
7. **Q3 2026**: Concilio 47 audit ratifica programa completo.

---

## Validación

- [ ] V712 aplicada en producción (post-recovery 823)
- [ ] Worker `maintenance_scheduler` integrado en `main.py` + lifespan
- [ ] Primera ejecución daily success=1 < 26h tras integración
- [ ] 5 INV registradas en `dbo.business_invariants`
- [ ] Endpoints `/maintenance/*` documentados en OpenAPI
- [ ] Tests unitarios pasan (worker + routes)
- [ ] Director firma sign-off Q1 2026

---

**Decisión final pendiente**: Director firma + Concilio 5/47 ratifica.
