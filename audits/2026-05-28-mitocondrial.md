# ANÁLISIS FORENSE MITOCONDRIAL — PaverOS

**Fecha**: 2026-05-28
**Modalidad**: equipo Opus+Sonnet+Haiku (5 agentes paralelos + 3 capas Opus directo)
**Alcance**: F:/PaverOS (working tree + BD PaverBD + workers + IA + RLS)
**Plantilla**: 8 capas Director (invariantes, drift, working tree, deps, RLS, workers/IA, performance, veredicto)

---

## RESUMEN EJECUTIVO

**Estado global**: 🟡 **CONDITIONAL** (operativo pero con 7 regresiones y 2 fantasmas tracking)

- ✅ Infraestructura BD: sólida (Service Broker ON, 423 policies, 1682 BLOCK predicates, 2055 triggers todos habilitados, 10 tablas temporales con RLS)
- ✅ Working tree git: limpio (gap2_* eliminado intencional V503, sin imports huérfanos)
- 🟡 **Invariantes**: 140/151 PASS — **7 invariantes nuevos vs cierre 2026-05-26 (140/144)** + **3 regresiones reales** (INV-RLS-BLOCK-COV, INV-DOC-100, INV-TRG-XACT cerrados → vuelven a fallar)
- 🟡 **Migraciones**: V527_final.sql aplicado sin archivo en disco (phantom) + V516/V507/V520 en disco sin tracking
- 🟡 **Workers**: 0/15 corriendo en este momento, 6 zombies BD acumulándose sin pool_watchdog
- 🟡 **Performance**: 1 sesión bloqueada activa, fragmentación 6.02% audit_ledger IX secundarios
- 🟡 **IA**: Ollama UP pero 0 modelos cargados; última embedding 2026-05-26 16:26 (36h sin actualizar)

---

## CAPA 1 — INVARIANTES BD (Opus directo)

**Fuente**: `dbo.sp_check_all_invariants` ejecutado 2026-05-28 ~07:30

| Métrica | Valor | Δ vs 2026-05-26 |
|---|---|---|
| Definidas | 153 | +9 |
| Evaluadas | 151 | +7 |
| **PASS** | **140** | =0 |
| **FAIL** | **11** | +7 |
| Huérfanas no evaluadas | 2 (INV-058 operations, INV-GUEST-EXISTS arquitectura) | nuevo gap |

**Fallos actuales con tipificación**:

| Invariante | Violations | Estado vs memoria 2026-05-26 |
|---|---|---|
| INV-IATF-DOC-COV | 904 | deuda Director (memoria 907 → -3 leve progreso) |
| **INV-BACKUP-ENC** | **544** | 🔴 **REGRESIÓN** memoria 275 → +269 |
| INV-NO-FREE-TEXT | 43 | deuda Director (45 zero-typing pendientes) |
| **INV-DOC-100** | **42** | 🔴 **REGRESIÓN** V493 cerró a 0 |
| INV-IAM-USR-ACTIVE | 28 | esperado (V516 28 seeds residuales conocidos) |
| INV-CAL-INSTR-MIN | 4 | deuda Director metrología |
| **INV-RLS-BLOCK-COV** | **3** | 🔴 **REGRESIÓN** V488 cerró a 0 |
| **INV-COMP-CRITICAL** | **2** | 🆕 nuevo |
| **INV-COMP-SHARED-OK** | **2** | 🆕 nuevo |
| INV-034 | 1 | conocido |
| **INV-TRG-XACT** | **1** | 🔴 **REGRESIÓN** V490 cerró a 0 |

**VEREDICTO Capa 1**: 🟡 **CONDITIONAL** — 3 regresiones reales requieren forense raíz; 4 deudas Director sin cambio; 2 invariantes huérfanos sin evaluar (gap de cobertura).

---

## CAPA 2 — DRIFT MIGRACIONES (Sonnet)

**Fuente autoritativa**: `dbo.migration_history` (273 success + 6 failed = 279 entradas, rango V93–V527).

**Total disco**: 202 archivos `.sql` (171 números base distintos, rango V226–V526).

### Fantasmas críticos (aplicados sin archivo)

| Versión | Aplicado | Archivo |
|---|---|---|
| **V527_final.sql** | 2026-05-27 20:53:27 | 🔴 **NO EXISTE en F:/PaverOS/database/migrations/** |
| V499 | success=1 | 🔴 solo V499b en disco (renombre/borrado post-apply) |

V527 no creó objetos detectables (0 objetos en sys.objects ventana 20:50-21:00). Riesgo de **no reproducibilidad** ante recreación BD desde migrations.

### Huérfanos (disco sin aplicar)

19 archivos en disco sin entrada en migration_history. Críticos post-V500:

- **V516_fix_dome_iam_users_staff_drift.sql** — archivo en disco, NO en migration_history. **Pero `dbo.business_invariants.INV-IAM-USR-ACTIVE.created_at = 2026-05-27 13:25:35`** confirma que la migración SÍ se ejecutó (creó la invariante). Es **drift de tracking, no de aplicación**.
- V507 (`audit_compression_page`) — no aplicado; V508 (`per_index`) sí. Posible reemplazo deliberado.
- V520 (`drop_zero_row_artifacts`) — no aplicado.
- V414 (`tde_setup_PREPARED_NOT_APPLIED`) — sufijo indica intencional.

### Sub-variantes y normalización

Sub-variantes `V512b/c/d/e`, `V450c/d`, `V458b/c` trackadas con notación mixta decimal y alfabética (`310b`, `450c`, `512.1`). **Sin normalización formal** → riesgo de colisión.

**Últimas 72h**: 55 migraciones aplicadas (V474 → V527).

**VEREDICTO Capa 2**: 🟡 **CONDITIONAL** — V527 phantom es el hallazgo más grave (reproducibilidad rota). V516 tracking-drift es menor pero indica que el TRIGGER `TR_migration_history_concilio_enqueue` o el procedimiento de aplicación no garantiza atomicidad apply+register.

---

## CAPA 3 — WORKING TREE GIT (Haiku)

| Item | Valor |
|---|---|
| Modificados | 26 |
| Deleted | 3 (gap2_notifications.py, gap2_schemas.py, gap2_service.py) |
| Untracked | 51 |
| Sensibles modificados | auth.py (313 líneas refactor biométrico → 410 Gone) |
| Días sin commit | 1 |
| Riesgo pérdida | 🟡 MEDIO |

**HEAVY**: `auth.py` (-313), `visi_import_v479.py` (+348), `main.py` (+48)
**MEDIUM**: `andon_iot.py`, `geometry.py`, `notary_timestamps.py`, `simulations.py`, `cannibalism.py`, `ai_voice.py`
**LIGHT**: 13 archivos cosméticos (imports, ajustes)

`gap2_*` eliminación **intencional** confirmada (V503 sub-segura DROP biométricas zombi). HEAD commit 2026-05-27 08:07 coherente.

**VEREDICTO Capa 3**: ✅ **PASS** — cambios coherentes con sprint V503. Sin sensibles comprometidos. Acción recomendada antes de cualquier filter-repo/reset: stash o commit en rama topic.

---

## CAPA 4 — DEPENDENCIAS BACKEND (Sonnet)

- **gap2 referencias huérfanas**: ninguna (grep limpio en backend/, excluyendo tests-historic)
- **Rutas montadas main.py**: 63 (antes 64, -1 por gap2_notifications)
- **Rutas con firma rota**: ninguna
- **Cambios en routes**: mayoritariamente correcciones de schema BD (`production.*` → `visual_management.*`, `notary.*` → `security.*`, `master.*` → `engineering.*`, `commercial.*` → `engineering.*`). Coherente con reorganización schemas del sprint V482-V493.
- **Backend proceso vivo**: ❌ NO (ningún python/uvicorn corriendo)

**VEREDICTO Capa 4**: ✅ **PASS** — si se arranca backend ahora con `boot.ps1`, montará limpio. Las 14 modificaciones son schema-fixes coherentes, no rupturas.

---

## CAPA 5 — RLS + PERMISOS + TRIGGERS (Opus directo)

| Métrica | Valor | Δ vs memoria |
|---|---|---|
| security_policies | 423 (todas enabled) | — |
| security_predicates total | 2105 | — |
| **BLOCK predicates** | **1682** | +26 vs 1656 (V423) |
| Triggers DML | 2055 (0 deshabilitados) | — |
| Temporal tables con RLS | 10 | — |

**Triggers críticos**:
- ✅ `TR_staff_dept_required` ACTIVE (memoria 2026-05-24 enforce staff↔dept)
- ✅ `trg_protect_critical_tables` ACTIVE (V489 restablecido tras V488)
- ✅ `TR_migration_history_concilio_enqueue` ACTIVE en `dbo.migration_history` (V523/V525/V526 — diseño correcto: encola concilio al registrarse migración, no DDL trigger)

**INV-RLS-BLOCK-COV=3**: 3 tablas que deberían tener BLOCK predicate y no lo tienen — investigar qué 3 tablas durante remediación.

**VEREDICTO Capa 5**: ✅ **PASS estructural** — la cobertura crítica está; solo 3 tablas pendientes de BLOCK predicate.

---

## CAPA 6 — WORKERS + IA (Sonnet)

| Item | Valor |
|---|---|
| Service Broker | ✅ ON |
| Procesos python.exe | ❌ 0 (de 15 workers esperados) |
| Conexiones BD activas | 8 |
| **Conexiones zombi (>60s sleeping)** | **6** |
| ai.embeddings | 276 (5 sources, última 2026-05-26 16:26 — 36h sin update) |
| ai.models | 12 registrados |
| Ollama API | UP en :11434 pero **0 modelos cargados** |
| ai.claude_session_log | 44 entradas (última 2026-05-27 10:32) |

**VEREDICTO Capa 6**: 🟡 **CONDITIONAL** — infraestructura intacta, pero **toda la capa Python parada**. Sin worker 7 (pool_watchdog) los 6 zombies crecerán; sin worker 8 (ai_warmup) Ollama responde vacío; sin worker 15 captura sesiones rota desde ayer. Acción correctiva: `boot.ps1`.

---

## CAPA 7 — PERFORMANCE + CONCURRENCIA (Haiku)

| Métrica | Valor | Umbral |
|---|---|---|
| DBCC OPENTRAN | 0 | 0 ✅ |
| Sesiones bloqueadas | **1** | 0 🟡 |
| PaverBD data | ~15 GB | — |
| **PaverBD log** | **20 GB** | data * 1.33 🟡 |
| tempdb | 64 MB | — |
| audit_ledger fragmentación PK | 0-0.79% | <5% ✅ |
| **audit_ledger IX secundarios max** | **6.02%** (IX_audit_ledger_company_id part 18) | <5% 🟡 |
| audit_ledger particiones | 37/37 ✅ | 37 esperadas |

**Wait types top**:
- SOS_WORK_DISPATCHER 81.6s (626k tareas)
- DISPATCHER_QUEUE_SEMAPHORE 6.59s
- LOGMGR_QUEUE 3.28s (24k waits) — log contention en recovery FULL

**VEREDICTO Capa 7**: 🟡 **CONDITIONAL** — log ratio 1.33:1 indica que checkpoint/log backups no están funcionando óptimamente bajo recovery FULL. Una sesión bloqueada activa requiere investigar quién bloquea a quién.

---

## CAPA 8 — VEREDICTO CONSOLIDADO

### 🔴 P0 — Críticos (resolver primero)

1. **V527_final.sql phantom**: encontrar el script (¿archivado?, ¿en .git stash?, ¿perdido en filter-repo 2026-05-27?) o **reconstruir desde nexus.change_log + sys.objects diff** y guardarlo en disco. Sin esto, la BD no es reproducible.
2. **3 regresiones invariantes** (INV-DOC-100, INV-TRG-XACT, INV-RLS-BLOCK-COV): forense raíz — ¿qué migración post-cierre 2026-05-26 reintrodujo violaciones?
3. **INV-BACKUP-ENC +269 violations**: regresión grande, probablemente nuevos backups generados sin encryption tras SYSTEM_MODE=NORMAL.

### 🟡 P1 — Importantes (próxima sesión)

4. **6 zombies BD acumulándose**: arrancar `boot.ps1` para reactivar worker 7 pool_watchdog (y los otros 14 workers).
5. **V516 tracking drift**: el invariante se creó pero migration_history no tiene la entrada. Insertar registro de auditoría o investigar si el procedimiento de aplicación se interrumpió.
6. **2 invariantes huérfanos** (INV-058, INV-GUEST-EXISTS): añadir a la rotación de `sp_check_all_invariants` o documentar exclusión.
7. **INV-COMP-CRITICAL=2 + INV-COMP-SHARED-OK=2**: nuevos fallos sin precedente — investigar qué componentes están en estado crítico/compartido inconsistente.

### 🟢 P2 — Optimización (cuando idle)

8. **Reorganize 2 IX secundarios audit_ledger** part 18 (6.02% frag).
9. **Log backup automatizado** para reducir log 20 GB → ~5 GB bajo recovery FULL.
10. **Investigar sesión bloqueada actual** (sys.dm_exec_requests blocking_session_id ≠ 0).

### Acciones que NO se deben tomar sin Director

- `git reset --hard` o `git stash drop` sobre el working tree (la sesión 2026-05-27 ya perdió 19 archivos por filter-repo descuidado)
- Reintentar V516/V520 sin validar que no causen colisión con estado actual
- Modificar configuración invariantes/sp_check_all_invariants

### Veredicto final

**🟡 CONDITIONAL** — Sistema operativo y BD íntegra, pero con regresiones reales en invariantes y un phantom V527 que afecta reproducibilidad. La epica "BD Perfecta" (ADR-008) regresó de 140/144→140/151 con 3 regresiones a forense. Recomendación: cerrar P0 antes de aplicar nuevas migraciones.

---

## Equipo y tiempos

| Capa | Modelo | Duración |
|---|---|---|
| 1 — Invariantes | Opus directo | ~30s |
| 2 — Drift migraciones | Sonnet (agente) | 177s |
| 3 — Working tree | Haiku (agente) | 73s |
| 4 — Dependencias backend | Sonnet (agente) | 95s |
| 5 — RLS+triggers | Opus directo | ~40s |
| 6 — Workers+IA | Sonnet (agente) | 85s |
| 7 — Performance | Haiku (agente) | 42s |
| 8 — Síntesis | Opus directo | — |

5 agentes en paralelo + 3 capas directas Opus. Total wall-clock ~3 min frente a ~12 min secuencial.
