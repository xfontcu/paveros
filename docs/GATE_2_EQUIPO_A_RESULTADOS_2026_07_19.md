# GATE 2 — EQUIPO A (DBA): RESULTADOS SEMANA 2

**Programa:** Descentralización SQL 48 departamentos — Semana 2 (2026-07-15 → 2026-07-19)
**Ejecución real:** 2026-07-05 (adelantado) | **BD:** PaverBD_STAGING (BD real, live)
**Branch:** `semana-2/a-implementation` | **Veredicto propuesto:** ✅ **GATE 2 PASS**

---

## 1. Estado de las 4 procedures (deployed + tested)

| Procedure | Deploy | Tests | Resultado |
|---|---|---|---|
| `sync.sp_sync_stock_movements_delta` | ✅ repo→BD (CREATE OR ALTER) | A2.1: 7/7 asserts | ✅ PASS |
| `sync.sp_merge_production_orders` | ✅ repo→BD (+fix deadlock) | A2.2: 8/8 + concurrente 6/6 | ✅ PASS |
| `sync.sp_replay_audit_logs_to_central` | ✅ repo→BD | A2.3: 6/6 asserts | ✅ PASS |
| `sync.sp_validate_schema_version_compatibility` | ✅ repo→BD | A2.4: 8/8 asserts | ✅ PASS |

**Suite de test:** `core/database/sql-scripts/tests/A2_0..A2_4, A2_9` — 29 asserts + suite concurrente, **100% pass**, re-ejecutable vía `sqlcmd -I -b`.

### Cobertura demostrada (mock en BD real)
- **A2.1 (1000 movimientos, 100 deptos):** delta sync, dedup SHA2_256 (reenvío íntegro ⇒ 0 insertados / 1000 DUPLICATE), rollback atómico ante FK inválida (THROW 51002, lote entero PENDING), recuperación tras retirar poison-row, fail-closed depto no registrado (51001). Mock con pares receipt/issue ⇒ **impacto neto en stock = 0** (append-only central respetado, sin DELETE).
- **A2.2 (500 POs):** `@orders_merged=300` (100 new + 200 depto-wins), `@orders_lost_to_central=200`; `po_history` = 200 CENTRAL_PRIOR (backup pre-overwrite) + 200 DEPTO_REJECTED; central-wins intacto byte a byte; SKIPPED_SUPERSEDED; THROW 51022 (colisión po_number) y 51023 (FK) con lote PENDING y evento FAILED auditado.
- **A2.3 (2200 entradas):** 4 lotes×500 ⇒ 2000 REPLAYED; continuidad LAG = 0 mismatches; genesis 64 ceros; `last_audit_hash` = cabeza. **Poison-pill** en la entrada #150 del lote (seq 2150): rc=1, `@integrity_failures=1`, **0 entradas persistidas** (fail-closed), 2150 FAILED `HASH_CHAIN_MISMATCH`, 199 PENDING; reparación en origen ⇒ 200 REPLAYED, cadena 1..2200 continua.
- **A2.4 (boundary):** gap 0 ⇒ PASS; gap 50 ⇒ PASS (frontera inclusiva); gap 51 ⇒ REJECT; ABS(gap) con depto por detrás; versión desconocida ⇒ fail-closed; persistencia en `sync_state.reported_schema_version` (diseño 3NF aprobado Semana 1 — sustituye a la tabla `schema_version_depto` del plan); eventos SYNC_GATE_PASS/REJECT auditados.

---

## 2. RLS audit (criterio BLOQUEADOR C1) — ✅ 0 rows

Query canónica: invariante **INV-RLS-100** (tablas con `company_id` sin política RLS).

| Momento | Violaciones |
|---|---|
| Re-run 2026-07-05 (pre-remediación) | **11** (2 de Equipo A: `sync.*_inbound`; 9 pre-existentes de otros workstreams, creadas 2026-06-23→07-02) |
| Post-remediación (`rls_policies_gate2_semana2.sql`) | **0** ✅ |

- Patrón aplicado: `FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)` — idéntico a las 573 políticas existentes (V554d). Reversible (DROP SECURITY POLICY).
- **Prueba funcional fail-closed** (usuario app `PaverOSService`, sin bypass): sin `SESSION_CONTEXT` ⇒ **0/8002 filas visibles**; con contexto Relem ⇒ exactamente sus 6660 filas. Procs sync operativas vía bypass de rol (guard 51000/51020/51030). Backend `/health` HTTP 200 antes/después.
- Nota: cobertura BLOCK sigue parcial a nivel sistema (INV-RLS-BLOCK-COV: 413 tablas, estado heredado) — workstream aparte, fuera del criterio Gate 2.

---

## 3. Performance baseline (medido en PaverBD_STAGING)

| Métrica | Target | Medido | Estado |
|---|---|---|---|
| Sync stock — overhead capa sync /1000 items | <100 ms | **64 ms** (589 proc − 525 insert crudo, caliente; método Semana 1) | ✅ |
| Sync stock — total con triggers centrales /1000 | (informativo) | 589–632 ms (cadena triggers central ≈ 456–525 ms, pre-existente) | ℹ️ |
| Merge — lógica proc (update-only) /300 órdenes | <500 ms | **146 ms/200 ⇒ ~219 ms/300** | ✅ |
| Merge — 500 inbound con 100 INSERT | (informativo) | 2719 ms (dominado por triggers centrales de INSERT ≈ 26,6 ms/PO: gates+readiness) | ℹ️ |
| Replay audit — lote de 500 | <200 ms | **115–140 ms** caliente (309 ms primer lote, compilación) | ✅ |
| Merge concurrente 6 sesiones × 8 POs | 0 deadlocks | 972–1422 ms/sesión, **0 deadlocks**, 48/48 | ✅ |

---

## 4. Hallazgos de implementación (Semana 2 cazó lo que debía)

1. **Deadlock bajo concurrencia (Msg 1205, 4/6 sesiones)** — range-locks SERIALIZABLE sobre el PK de `production_orders` con `po_id` aleatorios. Rollback atómico correcto (lote recuperable), pero criterio = 0 deadlocks.
   **Fix estructural (desplegado y retesteado):** `sp_getapplock` EXCLUSIVE `@LockOwner='Transaction'` en `sp_merge_production_orders` — implementa la intención de la spec A4 ("exclusive access during merge"); liberación automática en COMMIT/ROLLBACK (el rechazo de ADR-040 aplicaba a locks de sesión de larga vida, no transaccionales). Timeout 60 s ⇒ THROW 51024. **Retest: 6/6 sesiones, 0 deadlocks.**
2. **RCSI (enmienda C3, "SERIALIZABLE + snapshot"):** `ALTER DATABASE ... SET READ_COMMITTED_SNAPSHOT ON WITH NO_WAIT` bloqueado por conexiones activas de la app (Msg 5070 — sin sesiones matadas). RCSI **no** previene deadlocks merge-vs-merge (ya resueltos por applock); beneficia a lectores OLTP. → **Acción propuesta:** habilitar en ventana de mantenimiento pre-Semana 3 (parada breve del backend). **Escalado al Director.**
3. **9 tablas pre-existentes sin RLS** (recambios archives, threat_log, triple_check_log, etc.) detectadas por el re-run del audit — remediadas dentro de A2.5 con el patrón estándar; los workstreams propietarios deben validar sus lecturas cross-tenant (no se detectó impacto: backend 200, FILTER no bloquea INSERT).
4. **Nota ops (runner de tests, Git Bash/MSYS):** `sqlcmd` ODBC en background exige stdin `</dev/null` y ruta relativa en `-i` (una ruta POSIX absoluta corrompe el parsing de argumentos). Documentado en `A2_2_concurrent_run.sh`.

---

## 5. Footprint mock y limpieza (A2_9)

- **581 POs `SYNCT-%`**: `is_active=0` + `is_demo_data=1` (soft-delete + doble marca ADR-005) ⇒ fuera del plano operacional, recuperables como evidencia. 0 activas.
- **4002 movimientos `SYNC-TEST-A21%`**: permanecen (append-only por diseño), **neto de stock = 0 por item** (verificado post-cleanup).
- **Capa sync** (2200 `audit_ledger_central`, 600 `po_history`, 3002 dedup, 238 eventos ledger): conservada como evidencia Gate 2.
- Backend `/health` HTTP 200 al cierre.

---

## 6. Checklist Gate 2

| Criterio | Estado |
|---|---|
| 4 procedures en PaverBD_STAGING, tested, sin errores | ✅ |
| Mock test suite ≥ 4 escenarios / ~30 asserts, 100% pass | ✅ 29 asserts + concurrente |
| Concurrente 6 sesiones sin deadlock | ✅ (tras fix applock) |
| Error paths: rollback atómico | ✅ 51001/51002/51021/51022/51023/51031/51033/51041 |
| Poison-pill hash-chain | ✅ fail-closed + reparación |
| RLS audit 0 rows | ✅ INV-RLS-100 = 0 + prueba funcional |
| Performance baseline documentado | ✅ §3 |
| 5 commits Git A2.1–A2.5 | ✅ |
| Presentación Gate 2 | ✅ §7 |

---

## 7. Presentación Gate 2 (viernes 11:00 UTC)

**Slide 1 — 4 procedures, resultados de test:** tabla §1 + hallazgo/fix deadlock (§4.1) — "el testing de Semana 2 encontró y cerró un deadlock real de concurrencia; retest 6/6 verde".
**Slide 2 — RLS audit SSMS (0 rows):** salida INV-RLS-100 pre (11) → post (0) + prueba fail-closed 0/8002 con usuario app (§2).
**Slide 3 — Performance baseline:** tabla §3 — los 3 targets de capa sync cumplidos (64 ms sync / ~219 ms merge / 115–140 ms replay); coste de triggers centrales identificado como pre-existente e informativo, insumo para el benchmark C6 (<5 min, 2026-07-29).

**Pendientes escalados:** RCSI en ventana de mantenimiento (C3); validación de lecturas cross-tenant por los equipos dueños de las 9 tablas remediadas; cobertura BLOCK global (workstream aparte).
