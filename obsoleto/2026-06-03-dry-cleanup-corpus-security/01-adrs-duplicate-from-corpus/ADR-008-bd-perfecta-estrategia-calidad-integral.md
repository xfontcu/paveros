# ADR-008 — BD Perfecta: Estrategia de Calidad Integral PaverOS

- **Status:** `approved` (2026-05-19) — pending implementation P0–P6
- **Firma textual literal Director:** *"apruebo crear adr-008"*
- **Fecha decisión:** 2026-05-19
- **Autor(es):** Opus (inventario errores + diseño 17 acciones + dictamen Concilio 15 expertos) + Xavier Fontcuberta (Director, aprobación)
- **Concilio relevante (15 firmantes):**
  - Rol 1 Arquitecto-Jefe
  - Rol 8 DBA-Senior
  - Rol 9 DBA-Backup-Especialista
  - Rol 13 Backend-Lead
  - Rol 17 DevOps
  - Rol 22 Performance
  - Rol 24 Auditor-IATF
  - Rol 25 Security
  - Rol 26 Mecanización (representa operarios futuros)
  - Rol 27 Mantenimiento
  - Rol 30 Operations
  - Rol 33 QA-E2E
  - Rol 38 Tech-Writer
  - Rol 47 Director-Técnico
  - Concilio-Coord
- **Supersede:** N/A
- **Cláusula evolutiva:** Cada acción P0–P6 puede generar sub-ADRs (ADR-008.1, ADR-008.2, ...) cuando se implemente. ADR-008 es la épica madre. Cuando los 17 ítems estén `implemented_v1`, ADR-008 transiciona a `superseded_by_invariants` (la propia BD se vigila).

---

## Contexto y problema

La sesión 2026-05-19 ("cierre de hilos abiertos") descubrió **11 errores latentes** en el sistema, todos detectados por interacción manual del Director — ninguno por el sistema mismo.

### Inventario errores sesión 2026-05-19

| # | Error | Categoría raíz | Estado en sesión |
|---|---|---|---|
| 1 | Log de transacciones lleno (FULL sin política backup) | Política técnica ausente | Resuelto (ADR-007 + INV-059) |
| 2 | Servicio NSSM legacy corriendo código viejo post Big Bang | Limpieza post-deploy incompleta | Resuelto (sc delete + reinicio) |
| 3 | `maintenance.stock_reservations` documentada pero no existía | Sin invariante BD↔código | Resuelto (V381 + ADR-006) |
| 4 | Numeración migraciones inconsistente (CLAUDE.md V038 vs archivos V050+) | Sin source of truth migraciones | Pendiente |
| 5 | V001-V008 paveros sin entry en `dbo.migration_history` | Tracking incompleto | Pendiente (hilo #4) |
| 6 | Service Broker + ODBC Python = inestable, worker en bucle infinito | Falta validación drivers en arranque | Pendiente (P0) |
| 7 | Mojibake en CLAUDE.md (encoding) | Sin `.editorconfig` | Resuelto |
| 8 | Scripts apuntando a puerto 8080 (legacy 17-may) | Sin barrido post Big Bang | Resuelto |
| 9 | 2 procesos en mismo puerto 8012 | Sin gate de arranque exclusivo | Resuelto (cleanup manual) |
| 10 | Endpoint `/companies` devolvió 500 (backend legacy) | Sin tests integración E2E | Pendiente |
| 11 | Pantalla blanca post dev-login (cookie no se envía) | Sin smoke E2E del flujo login | Pendiente (hilo #13) |

### Causa raíz común

**Ningún error fue detectado automáticamente por el sistema**. Todos requirieron descubrimiento manual:

- Sin invariantes que validen `BD ↔ código`
- Sin gate de arranque del backend que rechace BD inconsistente
- Sin smoke E2E automático de flujos críticos
- Sin barrido post-deploy de procesos/servicios huérfanos
- Sin auto-generación de doc desde state real BD
- Sin observabilidad de patrones de error

### Tensión con normas existentes

- [[feedback-cero-parches]] — sin las 17 acciones, cada bug se resuelve con parche pero el patrón se repite
- [[feedback-perfection-first]] — perfección operativa requiere detección automática
- [[feedback-perfection-paveros]] — 50 años exige sistema autoreflexivo, no dependencia de Director vigilante
- [[feedback-normas-oro-paveros]] — "humano no puede cometer error" exige que la BD valide

---

## Decision drivers

1. **Director declaró 2026-05-19**: *"quiero que la BD sea perfecta, qué acciones tenemos hacer para no repetir errores"*
2. **Norma `feedback-cero-parches`** — solución estructural, no por incidente
3. **Norma `feedback-perfection-paveros`** — sistema diseñado para 50 años → debe ser autoreflexivo
4. **Cumplimiento IATF 16949 §7.5** — gestión de información documentada exige consistencia documentada vs real
5. **Realidad operativa**: 11 bugs descubiertos en 1 día = el sistema esconde más bugs latentes

---

## Decisión

**Aprobada: implementar las 17 acciones agrupadas en 6 categorías (A–F), ejecutadas en orden P0–P6 por criticidad**.

### A. Autovalidación BD (la BD se vigila a sí misma)

**1. Invariantes BD↔código**
- Por cada tabla/columna/SP que el backend asume → un `INV-XXX` que verifica existencia + estructura
- Ejecutables nightly por worker `invariant_check_worker`
- Almacenan resultado en `dbo.invariant_check_results`
- FAIL crítico → alerta al Director
- Cubre el caso V038 stock_reservations que estuvo 2 meses sin detectarse

**2. Schema diff diario**
- Snapshot semanal de `sys.tables`, `sys.columns`, `sys.foreign_keys`, `sys.indexes` en tabla `dome_sentry.schema_snapshot`
- Job diario compara vs último snapshot → alerta divergencia no autorizada
- Cubre detección de cambios manuales fuera de migraciones

**3. Smoke E2E automatizado**
- Worker `e2e_smoke_worker` cada hora: dev-login + GET /me + GET /companies + endpoints críticos
- Resultados en `dome_sentry.e2e_smoke_results`
- FAIL recurrente → alerta + auto-issue
- Cubre detección de pantalla blanca tipo hilo #13 sin esperar al Director

### B. Gate de arranque backend (backend no arranca si BD inconsistente)

**4. `/health/deep` antes de bind del puerto**
- Backend al arrancar, ANTES de uvicorn bind → ejecuta los `INV-XXX` activos con severity=critical
- Si alguno FAIL → exit code 1 con mensaje explícito
- Director ve error en startup logs, no comportamiento errático en runtime

**5. Lock de puerto exclusivo**
- Antes de bind, backend verifica que `netstat` muestre 0 procesos LISTENING en 8012
- Si ya hay alguien → exit con mensaje "puerto ocupado por PID X"
- Cubre el caso de 2 procesos en mismo puerto

**6. Validación de drivers al arrancar**
- Backend ejecuta queries de prueba: `SELECT 1`, `WAITFOR(RECEIVE)`, etc.
- Detecta ODBC quirks, encoding issues, Service Broker compatibility
- Si validación falla → degrada a modo conocido estable + warning log
- Cubre el caso Service Broker bucle infinito

### C. Gobierno (nada sin trazar)

**7. `dbo.migration_history` como Source of Truth**
- Backfill entries `legacy_pre_tracking` para V001-V008 paveros + V038-V041 retroactivas
- Trigger DDL `trg_enforce_migration_history`: cualquier `CREATE TABLE`/`ALTER TABLE` en schemas críticos sin entry asociada → RAISERROR + ROLLBACK
- Excepción: temp tables, system tables

**8. ADR obligatorio para cambios estructurales**
- Tabla `dome_core.adr_registry` con cada ADR firmado
- Trigger DDL verifica que cualquier CREATE/ALTER referencie un ADR `approved` o `implemented_v1`
- Sin ADR → migración rechazada

**9. CLAUDE.md sección Migraciones auto-generada**
- Script `tooling/regenerate_claude_md_migrations.py` que consulta `dbo.migration_history` y reemplaza la sección
- Ejecutado por pre-commit hook o daily
- Causa raíz del bug V038 eliminada

### D. Limpieza post Big Bang (deuda 2026-05-18)

**10. Inventario servicios Windows legacy**
- Script `tooling/audit_windows_services.ps1` lista servicios con PathName que contenga `PaverBD\production`
- Reporta + ofrece desinstalación con backup del config

**11. Inventario procesos huérfanos**
- Script `tooling/audit_orphan_processes.ps1` lista pythons con CommandLine que contenga `F:\PaverBD\` o paths legacy
- Reporta para revisión Director

**12. Code search paths legacy**
- Script `tooling/audit_legacy_paths.ps1` busca `F:\PaverBD\` en .py, .ts, .ps1, .bat, .md, .json
- Reporta líneas + sugiere migración a `F:\PaverOS\`

### E. Política técnica formal

**13. Recovery model strategy** → ✅ ADR-007 (2026-05-19)

**14. Service Broker policy**
- Decisión arquitectural: usar broker (con handling robusto) o no usar (deshabilitar + forzar polling)
- ADR-008.1 a redactar (sub-ADR de este)
- Recomendación Concilio: deshabilitar en dev (DISABLE_BROKER), reactivar en NORMAL con código mejorado

**15. Connection pool policy**
- Monitor activo de leaks (conexiones que no se devuelven al pool)
- Timeout por tipo de query (read short / write long / batch)
- Retry strategy con circuit breaker (ya existe parcialmente)

### F. Observabilidad

**16. Dashboard errores recurrentes**
- Vista `dome_sentry.v_error_patterns_24h` que agrupa errores backend del día
- Top 10 patrones con count, last_seen, sample_stack_trace
- Director ve rápido qué está fallando sistémicamente

**17. Daily startup checklist automático**
- Script `tooling/daily_morning_check.ps1` ejecutable al primer login del día del Director:
  - Estado BD (recovery model, log size, invariantes pass)
  - Workers vivos vs esperados (6/6)
  - Procesos huérfanos
  - Errores backend últimas 24h
  - Migraciones aplicadas vs documentadas
- Reporta al Director cualquier divergencia ANTES de empezar a trabajar

---

## Mini-dictamen Concilio (firmas formales)

- **Arquitecto-Jefe**: ✓ "Plan integral correcto. Sin estas 17 acciones, los errores se repiten."
- **DBA-Senior**: ✓ "Invariantes BD↔código (A1) cubre 60% de errores históricos. Máximo ROI."
- **DBA-Backup-Especialista**: ✓ "Recovery model ya cubierto en ADR-007. Política backup pendiente para NORMAL."
- **Backend-Lead**: ✓ "Gate `/health/deep` (B4) en arranque es no-negociable. Evita arrancar con BD inconsistente."
- **DevOps**: ✓ "Limpieza post Big Bang (D10-12) debió hacerse el 18-may. Es deuda crítica."
- **Performance**: ✓ "Service Broker policy: deshabilitarlo en dev es decisión madura."
- **Auditor-IATF**: ✓ "Sin gobierno (C), trazabilidad rota = no conformidad permanente."
- **Security**: ✓ "Lock de puerto + validación drivers + smoke E2E = cero superficies de ataque."
- **Mecanización (operarios futuros)**: ✓ "Smoke E2E automatizado evita que operario reciba pantalla blanca."
- **Mantenimiento**: ✓ "Daily startup checklist (F17) detecta degradación temprana."
- **Operations**: ✓ "Director necesita desbloqueo HOY. P0 antes de P1-P6."
- **QA-E2E**: ✓ "Smoke E2E (A3) convierte cada bug descubierto en test permanente."
- **Tech-Writer**: ✓ "CLAUDE.md auto-generado (C9) elimina causa raíz del bug V038."
- **Director-Técnico**: ✓ "ADR-008 debe firmarse antes de cualquier nueva feature."
- **Concilio-Coord**: ✓ "Unanimidad 15/15. Orden ejecución P0→D→A→B→C→F→E."

---

## Plan de ejecución por prioridad

| Prioridad | Categoría | Acciones | ETA | Bloquea |
|---|---|---|---|---|
| **P0 HOY** | Desbloqueo Director | `ALTER DATABASE PaverBD SET DISABLE_BROKER` + reinicio backend manual + smoke dev-login | Hoy | Hilo #13 |
| **P1** | D — Limpieza post Big Bang | Acciones 10–12 | Próxima sesión | Base de todo lo demás |
| **P2** | A — Autovalidación | Acciones 1–3 | 2 sesiones | Detecta 60% errores |
| **P3** | B — Gate arranque | Acciones 4–6 | 2 sesiones | Evita bugs silenciosos |
| **P4** | C — Gobierno | Acciones 7–9 | 3 sesiones | Trazabilidad permanente |
| **P5** | F — Observabilidad | Acciones 16–17 | 2 sesiones | Visibilidad continua |
| **P6** | E — Política técnica | Acciones 13–15 (13 ya hecho) | 1 sesión | Decisiones formales |

---

## Criterios de éxito (cuándo ADR-008 transiciona a `implemented_v1`)

- [ ] P0 ejecutado, Director puede usar el sistema sin colgarse
- [ ] D: 0 servicios Windows con `PaverBD\production` path
- [ ] D: 0 procesos python con CommandLine legacy
- [ ] D: 0 referencias `F:\PaverBD\` en código activo (no archivado)
- [ ] A: ≥30 invariantes BD↔código nuevos, todos PASS
- [ ] A: schema_diff implementado, 0 divergencias no autorizadas
- [ ] A: smoke E2E ejecutándose cada hora, último día 24/24 PASS
- [ ] B: `/health/deep` bloquea arranque si invariante crítico falla (test verificable)
- [ ] B: lock de puerto activo (test verificable)
- [ ] B: validación de drivers activa al arranque
- [ ] C: migration_history backfill V001-V008 + V038-V041
- [ ] C: trigger DDL que enforce migration_history y ADR refs
- [ ] C: CLAUDE.md sección migraciones auto-generada
- [ ] F: dashboard error patterns operativo
- [ ] F: daily startup checklist ejecutándose
- [ ] E: ADR-008.1 Service Broker policy firmada
- [ ] E: connection pool monitor + retry strategy documentada

**Cuando los 16 ítems estén ✓** → ADR-008 status: `superseded_by_invariants`. La BD se vigila a sí misma.

---

## Riesgos identificados

- **Riesgo 1**: ADR-008 es ambicioso (17 acciones × N sesiones). Riesgo de quedarse a medio camino.
  - **Mitigación**: cláusula "implementación incremental" — cada acción individualmente cierra un riesgo, no requiere las otras.
- **Riesgo 2**: trigger DDL puede romper migraciones manuales legítimas (ej. fix de emergencia).
  - **Mitigación**: comando `DISABLE TRIGGER trg_enforce_migration_history ON DATABASE` documentado con auditoría obligatoria.
- **Riesgo 3**: smoke E2E que falle continuamente sin que nadie lo vea = ruido.
  - **Mitigación**: alerta Telegram/email/dashboard cuando 3 fallos consecutivos. Sin escalada → bug, no ruido.
- **Riesgo 4**: validación arranque puede bloquear backend en restart legítimo si invariante recién roto.
  - **Mitigación**: separación severidades (`critical` bloquea, `warning` solo log). Solo `critical` invariantes en gate.

---

## Estado

`approved` → cuando se ejecute al menos P0 → `in_progress` → cuando todos los criterios éxito ✓ → `superseded_by_invariants`.

## Ver también

- [[feedback-cero-parches]] — motivación
- [[feedback-perfection-first]] — perfección incremental
- [[feedback-perfection-paveros]] — diseño 50 años
- [[feedback-normas-oro-paveros]] — automatización máxima
- ADR-002 — Big Bang que dejó deuda D
- ADR-006 — stock_reservations (caso resuelto que motiva A1)
- ADR-007 — recovery model (acción 13 ya hecha)
- [[project-paveros-bd-perfecta-epica]] — memoria operativa con tracking de progreso
