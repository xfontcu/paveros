# FORENSE-6: Concurrencia · Resiliencia · Backup · Infraestructura
**PaverBD @ PAVER-TEC-6** — SQL Server 2022 RTM-GDR 16.0.1180.1 Developer Edition  
**Fecha auditoría:** 2026-05-24 00:47 UTC  
**Auditor:** FORENSE-6 / Claude Code Sonnet 4.6  

---

## RESUMEN EJECUTIVO

| Severidad | Hallazgos | Temas |
|-----------|-----------|-------|
| **P0** | 3 | Backup log job con ruta muerta, Service Broker OFF en producción, CHECK constraint sabotea mantenimiento diario |
| **P1** | 4 | RCSI OFF con 2046 triggers, MAXDOP 12 + CTP 5 agresivo, 4 jobs críticos sin schedule, sin HA/DR (SPOF total) |
| **P2** | 4 | optimize-for-adhoc-workloads OFF, backup compression OFF, sin test restore, 18456 login failures masivos |
| **P3** | 3 | Filegroups FG_AI/FG_ANALYTICS/FG_GOVERNANCE/FG_NEXUS vacíos, tempdb 8MB × 8, pool watchdog sin rastro en BD |

---

## HALLAZGOS P0 — ACCIÓN INMEDIATA

### P0-1: `PaverBD_Hourly_LogBackup` escribe en ruta muerta `F:\PaverBD\backups\log\`

**Detección:**
```
BackupDiskFile::CreateMedia: Backup device 'F:\PaverBD\backups\log\PaverBD_LOG_20260524_001000.trn'
  failed to create. Operating system error 3 (El sistema no puede encontrar la ruta especificada.)
```

**Evidencia:**
- La ruta `F:\PaverBD\backups\log\` no existe (confirmado `Test-Path = False`).
- La ruta correcta post ADR-002 Big Bang es `F:\PaverOS\database\backups\`.
- Hay **25 fallos** del job en los últimos 7 días (desde 2026-05-22 00:10).
- Las rutas Task Scheduler (`critical` + `operational`) sí funcionan: escriben en `F:\PaverOS\database\backups\critical\` y `\operational\` con éxito (16 log backups en msdb).
- **Conclusión:** el job SQL Agent `PaverBD_Hourly_LogBackup` NO fue actualizado en el ADR-002 migration. Tiene dos jobs paralelos para log backup: uno Task Scheduler (funciona) y uno SQL Agent (roto desde siempre).

**Impacto:** Riesgo aparente moderado porque Task Scheduler suplanta la función, pero el SQL Agent job falla silenciosamente 25 veces en 7 días, llenando el error log y generando falsa confianza en el monitoring.

**Job también afectado:** `PaverBD_Daily_Backup` escribe en `F:\PaverBD\backups\diff\` (idem ruta muerta, 3 fallos en 7 días). Y adicionalmente este job falla con **Error 3006** ("No se permite copia diferencial porque se basaría en más de una copia base") cuando recovery=SIMPLE, lo que ocurrió durante el periodo previo a SYSTEM_MODE=NORMAL.

---

### P0-2: Service Broker DESHABILITADO en `PaverBD` (is_broker_enabled = 0)

**Detección:**
```sql
SELECT name, is_broker_enabled FROM sys.databases WHERE name = 'PaverBD';
-- PaverBD → 0
```

**Evidencia:**
- `is_broker_enabled = 0` en PaverBD.
- Existen colas `nexus.NexusEventQueue` y `nexus.NexusInitiatorQueue` con `is_activation_enabled = 0`.
- El trigger `TR_event_bus_notify_broker` existe en `nexus.event_bus` (6 triggers) pero el Broker está OFF — el trigger intenta encolar mensajes en un broker inhabilitado.
- Cola `NexusEventQueue` muestra 0 mensajes, coherente con broker OFF.
- ADR-008.1 (service broker policy) está en vigor pero el objeto subyacente está desactivado.
- Último registered timestamp de queue monitors: 2026-05-23 05:47 (INACTIVE), sin tasks activadas.

**Impacto:** Toda la arquitectura de event bus asíncrono de PaverOS está inoperativa. Los triggers de nexus pueden fallar silenciosamente o acumular errores. El pilar IA-Observabilidad (4 capas) depende del Broker.

---

### P0-3: CHECK constraint sabotea `maintenance.sp_update_statistics` — job falla 4+ veces

**Detección:**
```
Instrucción INSERT en conflicto con la restricción CHECK 'CK__maintenan__task___52B16FCF'.
Tabla 'maintenance.maintenance_log', columna 'task_type'.
```

**Evidencia:**
- El CHECK constraint `CK__maintenan__task___52B16FCF` define:
  ```sql
  task_type IN ('ARCHIVE_DATA','TEMPDB_CLEANUP','LOG_CLEANUP',
                'INTEGRITY_CHECK','STATISTICS_UPDATE','INDEX_MAINTENANCE')
  ```
- El procedimiento `maintenance.sp_update_statistics` inserta `task_type = 'statistics'` (minúscula, nombre diferente).
- Este bug bloquea la actualización de estadísticas automática desde **2026-05-17** (primera falla registrada).
- Sin estadísticas actualizadas automáticamente → degradación progresiva de planes de ejecución.
- Afecta también al job `PaverBD_Daily_Maintenance` que llama a este SP como Step 1.

---

## HALLAZGOS P1 — ALTA PRIORIDAD

### P1-1: RCSI OFF + 2046 DML triggers = máxima contención lectores/escritores

**Detección:**
```sql
SELECT is_read_committed_snapshot_on FROM sys.databases WHERE name='PaverBD';
-- 0
SELECT COUNT(*) FROM sys.objects WHERE type = 'TR'; 
-- 2046
```

**Evidencia:**
- Con RCSI=OFF, los lectores bajo READ COMMITTED bloquean escritores y viceversa (bloqueo compartido).
- Las 20 tablas con mayor trigger count tienen entre 5 y 12 triggers cada una. Cada INSERT/UPDATE dispara entre 5-12 triggers adicionales que hacen SUBSELECTs (validaciones, auditoría), bloqueando lectores concurrentes en las mismas páginas.
- Las tablas más expuestas (todas bajo READ COMMITTED sin RCSI):
  - `production.operator_machine_sessions` — 12 triggers, 30 filas (muy activa, OT operativas)
  - `engineering.component_instances` — 10 triggers, 1.619 filas
  - `maintenance.spare_part_movements` — 9 triggers, 92 filas
  - `maintenance.manufacturing_orders` — 8 triggers, 1.090 filas
  - `maintenance.work_orders` — 8 triggers, 409 filas
- Wait type `LCK_M_SCH_M` registra **351 seg acumulados, máximo 344 seg por wait** — indica que el ALTER TABLE/trigger DDL durante sesión estuvo bloqueado casi 6 minutos en un único evento.
- Sin RCSI, cada trigger de auditoría que hace SELECT en la misma tabla provoca self-deadlock potencial.

**Nota:** Actualmente 0 deadlocks en ring buffer (sistema en reposo, sin carga real de planta), pero el riesgo estructural es P1 en cuanto lleguen operarios.

---

### P1-2: MAXDOP=12 + Cost Threshold for Parallelism=5 (default) — paralelismo agresivo sin tuning

**Detección:**
```sql
SELECT name, value_in_use FROM sys.configurations 
WHERE name IN ('max degree of parallelism','cost threshold for parallelism');
-- MAXDOP: 12 | CTP: 5
```

**Evidencia:**
- Wait stats acumuladas muestran paralelismo como fuente dominante de espera:
  - `CXCONSUMER`: 1.520.903 ms (62.083 waits) — consumidor paralelo bloqueado esperando productor
  - `CXPACKET`: 387.552 ms (239.554 waits, 27% es signal wait) — skew de paralelismo
- Con CTP=5, cualquier query con coste estimado >5 units genera plan paralelo con hasta 12 threads. Para OLTP transaccional con triggers, esto genera hilos innecesarios y overhead de sincronización.
- El Resource Governor define `wg_oltp` (pool_oltp) con `max_dop=0` (sin límite propio) entre 40-70% CPU.
- Recomendación estándar OLTP: MAXDOP = número de cores físicos por socket / 2, CTP = 25-50.

---

### P1-3: 4 jobs ENABLED sin schedule — NUNCA han corrido

**Detección:**
```sql
SELECT j.name FROM msdb.dbo.sysjobs j
WHERE j.job_id NOT IN (SELECT job_id FROM msdb.dbo.sysjobschedules)
-- PaverBD_Index_Maintenance, PaverBD_Integrity_Check,
-- PaverBD_Log_Cleanup, PaverBD_Update_Statistics
```

**Evidencia:**
- Los 4 jobs están `ENABLED = 1` pero no tienen schedule asignado.
- Columna `last_run`: "NEVER RUN" en todos.
- `PaverBD_Integrity_Check` — DBCC CHECKDB nunca corrió via job (el último CHECKDB conocido fue manual: 2026-05-20 11:44).
- `PaverBD_Index_Maintenance` — fragmentación de índices sin control automatizado.
- `PaverBD_Update_Statistics` — duplica función del SP del Daily_Maintenance que ya está roto (P0-3).
- `PaverBD_Log_Cleanup` — sin ejecutar, volumen de logs no controlado.

---

### P1-4: Sin HA/DR activo — Single Point of Failure total

**Detección:**
```sql
SELECT COUNT(*) FROM sys.dm_hadr_database_replica_states;   -- 0
SELECT COUNT(*) FROM sys.database_mirroring WHERE mirroring_state IS NOT NULL; -- 0
SELECT COUNT(*) FROM msdb.dbo.log_shipping_primary_databases WHERE primary_database='PaverBD'; -- 0
```

**Evidencia:**
- Ningún mecanismo de HA/DR activo: sin AlwaysOn AG, sin Mirroring, sin Log Shipping.
- La instancia es Developer Edition (no soporta AG en producción real sin licencia Standard/Enterprise).
- El único backup reciente completo está en local (`F:\PaverOS\database\backups\`) — sin backup remoto/offsite.
- RTO en caso de fallo de disco: horas (restore manual desde local). RPO: hasta 15 min (frecuencia log backup Task Scheduler).
- Memoria ADR-007 define estrategia recovery FULL cuando SYSTEM_MODE=NORMAL — implementado, pero sin réplica secondary.

---

## HALLAZGOS P2 — MEDIA PRIORIDAD

### P2-1: `optimize for ad hoc workloads = 0` — Plan Cache contaminado con adhoc single-use

**Detección:**
```sql
SELECT name, value_in_use FROM sys.configurations 
WHERE name = 'optimize for ad hoc workloads';
-- 0
```

**Evidencia:**
- Plan cache contiene **207 planes Adhoc de uso único** consumiendo **51 MB** de buffer pool (de 2.261 MB total).
- Total de 261 planes Adhoc con solo 997 usecounts acumulados = ratio medio de 3.8 uses/plan.
- Con `optimize for ad hoc workloads = 1`, la primera ejecución de un plan adhoc guarda solo el stub (8 bytes) en lugar del plan completo, reduciendo la contaminación del plan cache drásticamente.

---

### P2-2: `backup compression default = 0` — Backups sin compresión

**Detección:**
```sql
SELECT value_in_use FROM sys.configurations WHERE name = 'backup compression default';
-- 0
```

**Evidencia:**
- Los backups completos muestran tamaños de ~7.8 GB por cada FULL backup.
- Con compresión habilitada (ratio típico 3:1 para SQL Server sobre datos de este tipo), los backups ocuparían ~2.6 GB.
- Los 14 FULL backups de los últimos 30 días suman 88 GB sin compresión vs ~29 GB estimados con compresión.
- La ausencia de compresión también aumenta el tiempo de backup y el I/O stall durante la operación.
- `backup checksum default = 0` — backups sin checksum de verificación (riesgo adicional de corrupción silenciosa).

---

### P2-3: Sin restore test automatizado — `168_monthly_restore_test_job` ausente

**Detección:**
```sql
SELECT * FROM msdb.dbo.sysjobs WHERE name LIKE '%restore%' OR name LIKE '%168%';
-- 0 filas
```

**Evidencia:**
- La memoria del sistema referencia un `168_monthly_restore_test_job` pero no existe en SQL Agent.
- El único DBCC CHECKDB registrado fue manual el 2026-05-20 11:44 — hace 4 días.
- Sin restore test, no hay garantía de que los backups sean restaurables. Los 88 GB de backups pueden ser inutilizables sin verificación.
- Sospecha: la búsqueda de "168" hace referencia a una convención de nombre no implementada aún.

---

### P2-4: Error 18456 masivo — login failures `DOMINIO\PAVER-TEC-6$` cada ~90 segundos

**Detección:**
```
Error: 18456, gravedad: 14, estado: 5.
Login failed for user 'DOMINIO\PAVER-TEC-6$'. 
Motivo: no se encontró un inicio de sesión que coincida con el nombre proporcionado.
```

**Evidencia:**
- La cuenta de máquina `DOMINIO\PAVER-TEC-6$` intenta autenticarse en SQL Server aprox. cada 90 segundos.
- Estado 5 = login no encontrado (el login de la cuenta de máquina no existe en SQL Server).
- Probablemente es un servicio de Windows (posiblemente el backend Python/FastAPI, o un servicio de monitoreo) configurado con Windows auth de cuenta de máquina en lugar de cuenta de servicio explícita.
- Saturación del error log: decenas de entradas por hora impiden ver errores reales.
- `remote admin connections = 0` — DAC solo local, correcto.

---

## HALLAZGOS P3 — BAJA PRIORIDAD

### P3-1: Filegroups FG_AI, FG_ANALYTICS, FG_GOVERNANCE, FG_NEXUS vacíos (0 MB usados)

**Detección:**
```sql
SELECT fg.name, used_mb FROM sys.filegroups fg ... 
-- FG_AI: 0/32MB, FG_ANALYTICS: 0/32MB, FG_GOVERNANCE: 0/255MB, FG_NEXUS: 0/255MB
```

**Evidencia:**
- FG_ARCHIVE: 2.458/3.072 MB (80% utilizado — este sí funciona).
- FG_GOVERNANCE y FG_NEXUS tienen límite de 524.288 MB (512 GB) — correctamente acotados.
- Los filegroups específicos existen (ADR creados en sesión 2026-05-23) pero ninguna tabla ha migrado aún a ellos.
- FG_GOVERNANCE y FG_NEXUS: tablas críticas de governance/nexus siguen en PRIMARY (11.272 MB, 4.802 MB usados = 43%).
- FG_AI (32 MB asignados) y FG_ANALYTICS (32 MB) para datos de IA/Analytics — correctamente pequeños para futuro.

---

### P3-2: TempDB 8 archivos × 8 MB — no pre-dimensionado para carga real

**Detección:**
```sql
SELECT name, size_mb, growth FROM sys.master_files WHERE database_id = DB_ID('tempdb');
-- 8 archivos ROWS de 8 MB c/u + 1 LOG de 8 MB. Autogrow en páginas fijas (8192 × 8KB = 64MB).
```

**Evidencia:**
- TempDB configurado con 8 archivos (correcto para 12 CPUs, ratio 1:1.5 cores) pero tamaño inicial 8 MB es muy pequeño.
- Con autogrow fijo de 64 MB (8192 páginas × 8KB), cada evento de autogrow es manejable, pero los eventos frecuentes añaden overhead.
- Actualmente wait `PAGELATCH_*` en TempDB = 0 (sin contención) — el sistema está en reposo. Escalar a 256 MB por archivo antes de carga real.

---

### P3-3: Pool Watchdog ADR-011 sin rastro activo en BD ni sessions

**Detección:**
```sql
SELECT * FROM sys.dm_exec_sessions WHERE program_name LIKE '%watchdog%'; -- 0 filas
SELECT * FROM sys.objects WHERE schema_id=SCHEMA_ID('ai') AND name LIKE '%pool%'; -- 0 filas
```

**Evidencia:**
- El ADR-011 (pool_watchdog worker que mata threads zombie con conn checked-out >60s) opera desde Python (asyncio worker 7), no desde SQL Server.
- La vista INV-POOL-NO-ZOMB (V394 mencionada en memoria) no existe como objeto de BD (`sys.views` no contiene ningún nombre con 'pool', 'watchdog' o 'zombie').
- No hay sessions activas de FastAPI/backend Python — el backend no está corriendo en este momento.
- Sin backend corriendo, el pool watchdog tampoco opera. El INV-POOL-NO-ZOMB como vista de BD que "observa desde BD" no se ha materializado.

---

## CONCURRENCIA — ANÁLISIS DETALLADO

### Resumen wait stats (desde último reinicio)

| Wait Type | Wait ms acum. | Waits | Max ms | Signal % | Interpretación |
|-----------|--------------|-------|--------|----------|----------------|
| `PAGEIOLATCH_SH` | 1.921.292 | 99.782 | 6.818 | 0.38% | I/O lectura datos — dominado por scans |
| `CXCONSUMER` | 1.520.903 | 62.083 | 350.337 | 1.38% | Paralelismo: consumidor espera productor |
| `WRITELOG` | 952.182 | 25.952 | 6.386 | 0.76% | Flush log a disco — I/O log normal |
| `PAGEIOLATCH_EX` | 649.602 | 40.006 | 4.560 | 1.29% | I/O escritura datos — normal en OLTP |
| `ASYNC_IO_COMPLETION` | 390.565 | 16 | 212.837 | ~0% | 16 eventos de 212s cada uno — backup/checkpoint bulk |
| `CXPACKET` | 387.552 | 239.554 | 1.695 | 27.43% | Paralelismo skew — signal wait alto |
| `LCK_M_SCH_M` | 351.009 | 43 | 344.142 | ~0% | Schema modify lock — DDL durante sesion activa |
| `IO_COMPLETION` | 302.042 | 64.215 | 682 | 0.48% | Disk I/O finalización normal |
| `BACKUPBUFFER` | 293.063 | 65.777 | 333 | 3.95% | Backup I/O — coherente con 9 backup jobs |
| `BACKUPIO` | 259.186 | 36.751 | 347 | 0.41% | Backup I/O |
| `PREEMPTIVE_OS_WRITEFILE` | 248.987 | 1.377 | 19.845 | 0% | SO write — log/backup |

**Hallazgo clave concurrencia:** Los waits de `BACKUPBUFFER` + `BACKUPIO` totalizan ~552 seg. El sistema lleva haciendo backups continuamente (16 log backups en últimas horas) lo que explica parte del I/O stall. `LCK_M_SCH_M` con 344 seg en un único evento sugiere que durante una migración o ALTER, alguien consultó la tabla con lock abierto durante casi 6 minutos.

---

## FILES / I/O — ANÁLISIS DETALLADO

### Top I/O stall por archivo

| Archivo | Tipo | Read stall ms | Write stall ms | Total stall ms | Reads | Writes |
|---------|------|-------------|----------------|---------------|-------|--------|
| `PaverBD_v27.mdf` | DATA | 76.243.974 | 86.899.326 | 163.143.300 | 254.448 | 218.170 |
| `PaverBD_Archive.ndf` | DATA | 13.282.202 | 844.751 | 14.126.953 | 6.853 | 15.360 |
| `PaverBD_v27_log.ldf` | LOG | 7.484 | 4.932.887 | 4.940.371 | 249 | 101.616 |
| `PaverBD_STAGING.mdf` | DATA | 310.350 | 79.978 | 390.328 | 14.071 | 1.208 |
| `tempdb.mdf` | TEMPDB | 43.731 | 76.490 | 120.221 | 2.965 | 850 |

**Análisis:** 163 segundos de I/O stall acumulado en el archivo de datos principal es elevado pero distribuido en 254K lecturas — promedio ~0.3ms por read (aceptable para HDD, excelente para SSD). El stall es acumulativo desde el último reinicio.

**VLF count:** 20 VLFs en log de 1.032 MB → excelente (muy por debajo del umbral P1 de 1.000). Log file: 1.032 MB asignados, solo 22 MB en uso (2.1%) — oversized post SHRINKFILE de sesión anterior.

---

## BACKUP / RESILIENCIA — ANÁLISIS DETALLADO

### Estado cobertura backup (últimos 30 días)

| Tipo | Count | Rango | Frecuencia real | Política | Cumple |
|------|-------|-------|----------------|----------|--------|
| FULL (D) | 14 | 2026-05-04 → 2026-05-23 | ~1/semana (irregular) | ≥1/semana | Parcial |
| DIFF (F en msdb) | 2 | 2026-05-23 | 2 en 1 día | no definida | N/A |
| LOG (L) | 16 | 2026-05-05 → 2026-05-24 | cada 15 min (Task Scheduler) | ≥1/hora | SI |

**Anomalías backup:**
1. **Gap masivo en logs:** el primer log backup registrado data de 2026-05-05, con un gap de **26.662 minutos** (~18.5 días) hasta 2026-05-23. Durante ese periodo el recovery era SIMPLE (BACKUP LOG bloqueado por SQL Agent, Task Scheduler no corría o no existía).
2. **Sin encrytpor_type** en ningún backup — todos los 32 backups del período son `encryptor_type = NULL` (sin cifrado). P2 para datos de empresa, pero en entorno dev/pre-prod es aceptable transitoriamente.
3. **Rutas heterogéneas:** los 14 FULL backups están distribuidos en 4 rutas distintas (`F:\PaverOS\database\backups\`, `F:\SqlServer\...\Backup\`, `F:\PaverBD\...`) — fragmentación de backups complica recovery.

### Page verify: CHECKSUM — correcto

```sql
page_verify_option_desc = 'CHECKSUM'  -- OK
```

### Último CHECKDB: 2026-05-20 11:44 — hace 4 días. Aceptable para dev, P2 en prod.

---

## SERVICE BROKER — ANÁLISIS DETALLADO

### Estado actual

```
PaverBD.is_broker_enabled = 0  (CRÍTICO - P0)
Colas: nexus.NexusEventQueue (0 msgs), nexus.NexusInitiatorQueue (0 msgs)
Queue monitors: 3 entradas INACTIVE (última actividad: 2026-05-23 05:47)
Activated tasks: 0
Transmission errors: 0
```

La ADR-008.1 service broker policy establece el broker como infraestructura central del event bus. Con `is_broker_enabled = 0`, cualquier llamada a `SEND ON CONVERSATION` o `BEGIN DIALOG CONVERSATION` generará un error silencioso. El trigger `TR_event_bus_notify_broker` tiene guard pero la lógica de encolado nunca se ejecuta.

---

## CONFIG NIVEL SERVIDOR — ANÁLISIS DETALLADO

| Parámetro | Valor actual | Recomendado | Gap |
|-----------|-------------|-------------|-----|
| `max server memory (MB)` | 26.624 MB | 26.624 MB (80% de 32.368 MB físicos) | OK |
| `max degree of parallelism` | 12 | 4-6 para OLTP | P1 — demasiado alto |
| `cost threshold for parallelism` | 5 | 25-50 para OLTP | P1 — demasiado bajo |
| `optimize for ad hoc workloads` | 0 | 1 | P2 |
| `backup compression default` | 0 | 1 | P2 |
| `backup checksum default` | 0 | 1 | P2 |
| `blocked process threshold (s)` | 0 | 5 | P3 — sin alertas de blocking |
| `remote admin connections` | 0 | 0 | OK (DAC local only) |
| `default trace enabled` | 1 | 1 | OK |
| `nested triggers` | 1 | 1 | OK (requerido por arquitectura trigger-chain) |

**Memory:** SQL Server usa 2.938 MB de 32.368 MB físicos (9%) — sistema claramente en reposo. `min server memory` está en 16 MB (efectivo en runtime) lo que es correcto.

**Trace flags activos:** Ninguno (DBCC TRACESTATUS devuelve 0 filas).

**Resource Governor:** Correctamente configurado con 3 pools custom:
- `wg_oltp` → `pool_oltp` (40-70% CPU, 40-60% mem) — 28.199 requests procesadas
- `wg_analytics` → `pool_analytics` (10-40% CPU, 15-30% mem) — 45 requests
- `wg_ai_batch` → `pool_ai_batch` (5-30% CPU, 10-25% mem) — 9 requests

---

## SQL AGENT JOBS — ANÁLISIS DETALLADO

### Jobs con fallos en últimos 7 días

| Job | Fallos | Causa raíz |
|-----|--------|-----------|
| `PaverBD_Hourly_LogBackup` | 25 | Ruta muerta `F:\PaverBD\backups\log\` (post ADR-002) |
| `PaverBD_Daily_Maintenance` | 4 | CHECK constraint task_type='statistics' vs 'STATISTICS_UPDATE' |
| `PaverBD_Daily_Backup` | 3 | Ruta muerta `F:\PaverBD\backups\diff\` + Error 3006 pre-NORMAL |
| `PaverBD_Cleanup_Old_Backups` | 2 | Probablemente misma ruta muerta (no investigado) |
| `PaverBD_Weekly_Maintenance` | 1 | Pendiente investigar |

### Jobs sin schedule (NEVER RUN)

| Job | Estado | Impacto |
|-----|--------|---------|
| `PaverBD_Index_Maintenance` | ENABLED, sin schedule | Fragmentación índices sin control |
| `PaverBD_Integrity_Check` | ENABLED, sin schedule | DBCC CHECKDB no automatizado |
| `PaverBD_Log_Cleanup` | ENABLED, sin schedule | Logs no limpiados automáticamente |
| `PaverBD_Update_Statistics` | ENABLED, sin schedule | Redundante con Daily_Maintenance (roto) |

### Jobs "fantasma" en sysjobactivity

Se detectan 10 entradas de `PaverBD_Hourly_LogBackup` con `start_execution_date` desde 2026-04-13 sin `stop_execution_date` — esto es artefacto de sysjobactivity cuando el SQL Agent se reinicia sin limpiar actividad pendiente. No indica jobs realmente corriendo.

---

## MÉTRICAS BASELINE

*(Para comparativas futuras — capturadas 2026-05-24 00:47 UTC, sistema en reposo)*

### Concurrencia
```
Deadlocks (últimos 7 días):     0
Blocking actual:                0
Lock escalations:               0
Long-running queries (>30s):    1 (SSMS auditando, no aplicación)
Active user sessions:           8 (4 SQL Agent + 1 SSMS + 1 TELEMETRY + 2 SQLCMD forense)
```

### Wait stats snapshot
```
PAGEIOLATCH_SH:     1.921.292 ms | 99.782 waits
CXCONSUMER:         1.520.903 ms | 62.083 waits
WRITELOG:             952.182 ms | 25.952 waits
PAGEIOLATCH_EX:       649.602 ms | 40.006 waits
CXPACKET:             387.552 ms | 239.554 waits | signal_pct=27.4%
LCK_M_SCH_M:          351.009 ms |     43 waits | max_wait=344.142 ms
```

### Memoria
```
Total RAM físico:   32.368 MB
SQL max_server_mem: 26.624 MB (82% físico)
SQL memoria usada:   2.938 MB (9% del máximo)
Buffer pool:         2.261 MB
Plan cache total:      267 MB (58+35+26 MB principales)
Adhoc single-use:       51 MB (207 planes)
```

### Archivos de BD
```
PRIMARY (PaverBD_v27.mdf):      11.272 MB | usado 4.802 MB (43%)
FG_ARCHIVE (Archive.ndf):        3.072 MB | usado 2.458 MB (80%)
FG_GOVERNANCE:                     256 MB | usado 0 MB
FG_NEXUS:                          256 MB | usado 0 MB
FG_AI:                              32 MB | usado 0 MB
FG_ANALYTICS:                       32 MB | usado 0 MB
FG_TELEMETRY:                       64 MB | usado 0 MB
LOG (PaverBD_v27_log.ldf):       1.032 MB | usado 22 MB (2%)
VLFs:                               20
```

### Backup (últimos 30 días)
```
FULL backups:       14 (88 GB total sin compresión)
DIFF backups:        2 (Task Scheduler vía Critical jobs)
LOG backups:        16 (15 min frecuencia actual)
Máx gap log:    26.662 min (~18.5 días, previo a NORMAL mode)
Encryption:         NINGUNA (encryptor_type=NULL en todos)
Restore test:       NINGUNO automatizado
```

### TempDB
```
Archivos datos:     8 × 8 MB = 64 MB total (sin contención actual)
Archivo log:        1 × 8 MB
Autogrow:           64 MB fijo (correcto)
Contención LATCH:   0 (sin carga)
```

### Config servidor
```
MAXDOP:             12
CTP:                5
max_server_memory:  26.624 MB
optimize_adhoc:     0 (OFF)
backup_compression: 0 (OFF)
backup_checksum:    0 (OFF)
Resource Governor:  3 pools activos (wg_oltp/wg_analytics/wg_ai_batch)
Trace flags:        0 activos
RCSI:               OFF
Broker PaverBD:     DISABLED
```

---

## MAPA DE ACCIONES PRIORIZADAS

| ID | Prioridad | Acción | Tiempo estimado |
|----|-----------|--------|----------------|
| A1 | P0 | Actualizar rutas jobs SQL Agent (`log`, `diff`) a `F:\PaverOS\database\backups\` | 5 min |
| A2 | P0 | Habilitar Service Broker: `ALTER DATABASE PaverBD SET ENABLE_BROKER` (verificar si hay implicaciones de snapshot) | 2 min |
| A3 | P0 | Fix `sp_update_statistics`: cambiar `'statistics'` → `'STATISTICS_UPDATE'` en INSERT | 2 min |
| A4 | P1 | `ALTER SERVER CONFIGURATION SET MAXDOP = 4; ALTER SERVER CONFIGURATION SET cost_threshold... = 25` | 5 min |
| A5 | P1 | Asignar schedules a 4 jobs sin schedule (Index_Maintenance, Integrity_Check, Log_Cleanup) | 10 min |
| A6 | P1 | Plan HA/DR: evaluar AlwaysOn Basic AG con licencia o Log Shipping a segunda instancia | Estratégico |
| A7 | P2 | `EXEC sp_configure 'optimize for ad hoc workloads', 1; RECONFIGURE` | 1 min |
| A8 | P2 | `EXEC sp_configure 'backup compression default', 1; RECONFIGURE` | 1 min |
| A9 | P2 | Crear login `DOMINIO\PAVER-TEC-6$` o identificar y corregir el servicio que se autentica | 10 min |
| A10 | P2 | Implementar restore test mensual automatizado | 30 min |
| A11 | P1* | Habilitar RCSI: `ALTER DATABASE PaverBD SET READ_COMMITTED_SNAPSHOT ON` (requiere ventana) | 15 min ventana |
| A12 | P3 | Pre-dimensionar TempDB a 256 MB por archivo antes de carga real de planta | 5 min |

*A11 requiere que no haya conexiones activas durante el ALTER.

---

*Generado por FORENSE-6 — Auditoría destructiva mitocondrial PaverBD 2026-05-24*  
*Persistido en: `F:\PaverOS\audits\2026-05-24_forense_mitocondrial\forense_6_concurrencia_resiliencia.md`*
