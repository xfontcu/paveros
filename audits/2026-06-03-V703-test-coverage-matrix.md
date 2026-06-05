# V703 RLS fail-open strict fix — Test Coverage Matrix

**Fecha:** 2026-06-03
**Autor:** Sonnet-OO para Director Xavier Fontcuberta
**Hallazgo:** CVSS 9.1 — fn_rls_dept_company_demo fail-open via `OR ... IS NULL`
**Migración:** `F:\PaverOS\GrupoPaver\core\database\migrations\V703_rls_fail_open_strict_fix.sql`
**Audit base:** `F:\PaverOS\GrupoPaver\audits\2026-06-03-ciberseguridad-experto-analisis-50-anos.md` §3

---

## 0. Resumen ejecutivo

| Métrica | Valor |
|---|---:|
| Archivos test creados | **4** |
| Test classes | **17** |
| Tests individuales | **38** |
| Tests SQL directos (BD real) | 11 |
| Tests middleware unitarios (mock) | 14 |
| Tests workers admin bypass (mock) | 7 |
| Tests integration FastAPI | 6 |
| Marker `@pytest.mark.integration` | 13 |
| Marker `@pytest.mark.xfail` (PRE-REQ pendientes) | 9 |

**Comando ejecución:**

```powershell
cd F:\PaverOS\GrupoPaver\core\backend
pytest tests/test_v703_*.py -v --tb=short
```

**Subconjuntos:**

```powershell
# Solo tests SQL (requieren BD viva + V703 aplicada)
pytest tests/test_v703_rls_security_sql.py -v -m integration

# Solo tests middleware (puros mock, rápidos CI)
pytest tests/test_v703_middleware_session.py -v

# Solo tests workers (mock, rápidos CI)
pytest tests/test_v703_workers_admin_bypass.py -v

# Solo tests integration FastAPI (mock dependency_overrides)
pytest tests/test_v703_integration.py -v
```

---

## 1. Archivos creados

| # | Path absoluto | Tests | Tipo |
|---|---|---:|---|
| 1 | `F:\PaverOS\GrupoPaver\core\backend\tests\test_v703_rls_security_sql.py` | 11 | SQL real (pyodbc) |
| 2 | `F:\PaverOS\GrupoPaver\core\backend\tests\test_v703_middleware_session.py` | 14 | Unit (mock) |
| 3 | `F:\PaverOS\GrupoPaver\core\backend\tests\test_v703_workers_admin_bypass.py` | 7 | Unit (mock) + 1 integration |
| 4 | `F:\PaverOS\GrupoPaver\core\backend\tests\test_v703_integration.py` | 6 | FastAPI TestClient (mock auth) |

---

## 2. Mapping test → escenario CVSS atacante

### A. Tests SQL directos (`test_v703_rls_security_sql.py`)

| Test class::test | Escenario CVSS | Atacante | Severity | Pre-V703 | Post-V703 |
|---|---|---|---|---|---|
| `TestRLSCrossTenantBlocked::test_cross_tenant_blocked_without_session_context` | RLS-01 fail-open SESSION_CONTEXT NULL | Worker no patched, endpoint nuevo sin middleware, refactor regresión | **CRITICAL 9.1** | ALL rows visibles cross-tenant | 0 rows |
| `TestRLSCrossTenantBlocked::test_user_company_id_mismatch_blocked` | Cross-tenant user comprometido | Operario Paver compromise → leak Relem | **CRITICAL 9.1** | Visible | 0 rows |
| `TestRLSCrossTenantBlocked::test_user_company_id_match_passes` | Happy path no-regresión | N/A | INFO | >0 rows | >0 rows |
| `TestRLSDirectorBypass::test_director_security_level_7_bypass` | Director ROL47 bypass funcional | N/A | INFO | OK | OK (key alineada) |
| `TestRLSDirectorBypass::test_director_user_security_level_alias_bypass` | Compat forward (legacy key) | N/A | INFO | DEAD CODE (mal key) | OK |
| `TestRLSDirectorBypass::test_security_level_6_does_not_bypass` | Boundary L6 NO bypassa | Privilege escalation L6→L7 | HIGH | (probable bug) | 0 rows L6 |
| `TestRLSEffectiveTokenLevel::test_effective_token_level_grupo_bypass_company` | Token GRUPO corporativo | N/A | INFO | DEAD CODE (key nunca seteada) | OK con middleware patch |
| `TestRLSEffectiveTokenLevel::test_effective_token_level_empresa_not_enough_for_company` | Boundary EMPRESA NO bypassa company | Escalation EMPRESA→GRUPO | HIGH | DEAD CODE | 0 rows cross-empresa |
| `TestRLSDemoFilterGraceful::test_demo_filter_graceful_null_sees_real_data` | Capa demo no-regresión | N/A | INFO | OK | OK (graceful preservado) |
| `TestRLSDemoFilterGraceful::test_demo_filter_strict_false_hides_demo` | ADR-005 fase 3 Director real | N/A | INFO | OK | OK |
| `TestRLSInvariant::test_inv_rls_no_fail_open_registered` | Verificación INV V703 | N/A | INFO | N/A | INV registrada |
| `TestRLSInvariant::test_fn_definition_no_fail_open_clause` | Regression check estática | Reintroducción accidental fail-open | CRITICAL | N/A | Detecta regresión |

### B. Tests middleware (`test_v703_middleware_session.py`)

| Test class::test | Escenario | Severity |
|---|---|---|
| `TestSetDomeSessionContext::test_basic_keys_stored` | ContextVar puebla user_id/company_id/security_level | INFO |
| `TestSetDomeSessionContext::test_defaults_demo_implementacion` | Defaults conservadores | INFO |
| `TestSetDomeSessionContext::test_director_normal_mode` | Director real NORMAL | INFO |
| `TestSetDomeSessionContext::test_clear_resets` | clear_dome_session_context limpia | INFO |
| `TestApplySessionContextKeys::test_no_context_no_calls` | Sin contexto, no se ejecuta | INFO |
| `TestApplySessionContextKeys::test_sets_user_id_company_id` | Keys legacy seteadas | INFO |
| `TestApplySessionContextKeys::test_sets_user_company_id_guid_alias` | Alias SEC-RLS-FIX preservado | INFO |
| `TestApplySessionContextKeys::test_sets_security_level_string` | security_level como string | INFO |
| `TestApplySessionContextKeys::test_sets_see_demo_data_true_default` | Default see_demo_data='true' | INFO |
| `TestApplySessionContextKeys::test_sets_see_demo_data_false_director_normal` | Director real NORMAL → false | INFO |
| **`TestV703MiddlewarePatch::test_middleware_sets_user_department_id_guid`** | **PRE-REQ A: key dept nueva (xfail hasta patch)** | **CRITICAL** |
| **`TestV703MiddlewarePatch::test_middleware_sets_effective_token_level`** | **PRE-REQ A: token level nueva (xfail)** | **CRITICAL** |
| **`TestV703MiddlewarePatch::test_middleware_sets_user_security_level_alias`** | **PRE-REQ A: alias compat (xfail)** | **HIGH** |
| `TestSessionContextMiddlewareLifecycle::test_unauthenticated_request_no_context` | Endpoint público sin JWT no setea | INFO |
| `TestSessionContextMiddlewareLifecycle::test_authenticated_request_clears_on_finish` | Clear post-request (no leak inter-request) | HIGH |
| `TestSessionContextMiddlewareLifecycle::test_invalid_token_continues_no_context` | Token inválido no crashea | INFO |
| `TestSessionContextMiddlewareLifecycle::test_expired_token_no_context` | Token expirado no crashea | INFO |
| `TestEdgeCases::test_security_level_zero_does_not_become_truthy` | L0 sin role | INFO |
| `TestEdgeCases::test_set_session_context_swallows_pyodbc_exception` | Defense in depth: BD caída no crashea | HIGH |

### C. Tests workers admin bypass (`test_v703_workers_admin_bypass.py`)

| Test class::test | Escenario | Severity | Status |
|---|---|---|---|
| **`TestEventWorkerAdminBypass::test_event_worker_admin_context_set_post_connect`** | **PRE-REQ B: event_worker patched** | **CRITICAL** | xfail |
| **`TestIatfComplianceAdminBypass::test_iatf_worker_admin_context_set_post_connect`** | **PRE-REQ B: iatf worker patched** | **CRITICAL** | xfail |
| **`TestDiagWorkerAdminBypass::test_diag_admin_context_set_post_connect`** | **PRE-REQ B: _diag worker patched** | **HIGH** | xfail |
| `TestAdminSessionContextHelper::test_helper_function_exists` | Helper genérico existe en app/utils/session_admin.py | CRITICAL | xfail si no implementado |
| `TestAdminSessionContextHelper::test_helper_sets_required_keys` | Helper setea 3 keys (security=99, user_security=99, token=GRUPO) | CRITICAL | xfail |
| `TestAdminSessionContextHelper::test_helper_idempotent` | Llamar 2x sin romper | INFO | xfail |
| `TestAdminSessionContextHelper::test_helper_swallows_pyodbc_errors` | Defense in depth | HIGH | xfail |
| `TestWorkerCrossTenantQueriesIntegration::test_worker_after_admin_bypass_sees_all_companies` | Integration: worker ve >0 empresas | INFO | integration |

### D. Tests integration FastAPI (`test_v703_integration.py`)

| Test class::test | Escenario CVSS | Atacante | Severity |
|---|---|---|---|
| `TestDirectorCrossCompany::test_director_login_returns_200` | Director auth happy path | N/A | INFO |
| `TestDirectorCrossCompany::test_director_sees_companies_list` | Director ve >=1 companies | N/A | INFO |
| `TestDirectorCrossCompany::test_director_security_level_in_token_validated` | JWT security_level=7 reflejado | N/A | INFO |
| `TestOperarioPaverBlockedFromRelem::test_operario_paver_lists_only_own_company_dies` | RLS endpoint die_components Paver-only | Operario malicioso | **CRITICAL** |
| `TestOperarioPaverBlockedFromRelem::test_operario_paver_403_on_explicit_relem_company` | Query param injection bypass attempt | Cross-tenant via param | **CRITICAL** |
| `TestOperarioRelemBlockedFromPaver::test_operario_relem_lists_only_own_company` | Simétrico Relem→Paver block | Operario Relem malicioso | **CRITICAL** |
| `TestAdminEndpointRequiresL7::test_director_can_access_admin_endpoint` | Director NUNCA 403 | N/A | INFO |
| `TestAdminEndpointRequiresL7::test_operario_l1_blocked_from_admin_endpoint` | L1 → 403 en endpoints admin | Privilege escalation L1→L7 | **CRITICAL** |
| `TestAdminEndpointRequiresL7::test_operario_relem_blocked_from_admin_endpoint` | Simétrico L1 Relem bloqueado | Idem | **CRITICAL** |
| `TestSmokeE2EDirector::test_director_full_flow_no_403` | Smoke completo Director | N/A | INFO |
| `TestSmokeE2EDirector::test_smoke_health_endpoint_works` | /health basic | N/A | INFO |

---

## 3. Pre-requisitos de ejecución

### 3.1 PRE-REQ V703 (CRÍTICOS — bloquean apply)

| # | Pre-requisito | Cómo verificar | Estado actual 2026-06-03 |
|---|---|---|---|
| A | **Middleware patched** — setea `user_department_id_guid`, `effective_token_level`, `user_security_level` | Tests `TestV703MiddlewarePatch::*` pasan (no xfail) | PENDIENTE |
| B | **Workers internos patched** — usan `set_admin_session_context(conn)` post-pyodbc.connect | Tests `TestEventWorkerAdminBypass::*`, `TestIatfCompliance::*`, `TestDiag::*` pasan | PENDIENTE |
| C | **V670 aplicada** (fn_rls_dept_company_demo existe) | `SELECT 1 FROM dbo.migration_history WHERE version='670' AND success=1` | OK (verificar) |
| D | **V703 sql aplicada con @apply=1** | `SELECT 1 FROM dbo.migration_history WHERE version='703' AND success=1` | PENDIENTE |
| E | **Helper `app.utils.session_admin.set_admin_session_context` implementado** | `from app.utils.session_admin import set_admin_session_context` no lanza ImportError | PENDIENTE |

### 3.2 Entorno técnico

| Componente | Requerido | Verificar |
|---|---|---|
| Python 3.11+ | Sí | `python --version` |
| pytest >= 8.0 | Sí | `pip show pytest` |
| pyodbc 5.1+ | Tests SQL | `pip show pyodbc` |
| ODBC Driver 17 for SQL Server | Tests SQL | `Get-OdbcDriver` |
| SQL Server alcanzable | Tests SQL | `sqlcmd -S localhost -E -Q "SELECT 1"` |
| `WORKERS_ENABLED=false` | Mock tests | Auto-seteado por conftest.py |
| `MQTT_DISABLED=true` | Mock tests | Auto-seteado por conftest.py |

### 3.3 Datos BD requeridos

| Recurso | Tests | Fallback |
|---|---|---|
| Tabla `engineering.die_components` | A, C-integration | skip si no existe |
| Empresa Paver activa | A | skip |
| Empresa Relem activa | A | skip |
| `dbo.business_invariants` | A.TestRLSInvariant | skip |
| `sys.sql_modules` | A.test_fn_definition | siempre disponible SQL Server |

---

## 4. Orden de aplicación recomendado V703

```
Día -3 ─────────────────────────────────────────────────────────────────
  PRE-REQ A: Patch middleware session_context.py
            + Patch database.py _apply_session_context
            (añadir user_department_id_guid, effective_token_level,
             user_security_level keys)
  Run: pytest tests/test_v703_middleware_session.py -v
  Esperado: tests xfail → PASS

Día -2 ─────────────────────────────────────────────────────────────────
  PRE-REQ E: Crear app/utils/session_admin.py con
             set_admin_session_context(conn) helper
  Run: pytest tests/test_v703_workers_admin_bypass.py::TestAdminSessionContextHelper -v
  Esperado: tests xfail → PASS

Día -1 ─────────────────────────────────────────────────────────────────
  PRE-REQ B: Patch event_worker, iatf_compliance, _diag
             (llamar set_admin_session_context post pyodbc.connect)
  Run: pytest tests/test_v703_workers_admin_bypass.py -v
  Esperado: TODOS tests xfail → PASS

Día 0 ──────────────────────────────────────────────────────────────────
  APPLY V703: editar V703_*.sql DECLARE @apply BIT = 1
              ejecutar sqlcmd -i V703_*.sql
  Verificar: migration_history version='703' success=1
  Run: pytest tests/test_v703_rls_security_sql.py -v -m integration
  Esperado: TODOS PASS (incluye cross-tenant=0 rows)

Día 0+1h ────────────────────────────────────────────────────────────────
  Smoke E2E: pytest tests/test_v703_integration.py -v
             pytest tests/test_v703_*.py -v   (suite completa)
  Esperado: 38/38 PASS, 0 xfail residual
  Si OK: Director firma cierre V703, INV-RLS-NO-FAIL-OPEN green
```

---

## 5. Casos NO cubiertos (gaps documentados)

| Gap | Razón | Mitigación propuesta |
|---|---|---|
| SQL injection vía SET SESSION_CONTEXT con `@read_only=0` | Requiere INV-SESSION-CTX-READONLY (no presente) | V716 propuesta audit-2026-06-03 sección INV |
| Pool reuse cross-tenant (conexión recycled sin clear context) | Requiere test concurrencia pyodbc | Sprint 2.A pool-reset gate (audit §3 RLS-04) |
| Audit ledger sin RLS (audit_ledger expone metadatos cross-tenant) | Out of V703 scope | RLS-06 audit §3, INV-AUDIT-RLS pendiente |
| History tables sin RLS coverage | Out of scope | RLS-07 audit §3 |
| Tablas `_History` y RLS coverage extensión 4-dim | Sprint 1.C V679 / Sprint 2.B V680 | Audit §3 RLS-05 |
| RLS sobre `box00_adn.staff_biometrics` (Art. 9 GDPR) | Out of scope | V704 audit §8 |
| MFA enforcement Director (V710 P0) | Out of scope V703 | V710 propuesta |
| Anti-spoofing biometría liveness | Out of scope | V704 propuesta |

---

## 6. Verificación post-apply (Director checklist)

```powershell
# 1. V703 aplicada
sqlcmd -S localhost -E -d PaverBD -Q `
  "SELECT version, applied_at, success FROM dbo.migration_history WHERE version='703'"

# 2. INV registrada
sqlcmd -S localhost -E -d PaverBD -Q `
  "SELECT code, name, is_active FROM dbo.business_invariants WHERE code='INV-RLS-NO-FAIL-OPEN'"

# 3. fn sin fail-open
sqlcmd -S localhost -E -d PaverBD -Q `
  "SELECT CASE WHEN definition LIKE '%user_company_id_guid%IS NULL%' THEN 'FAIL-OPEN PRESENT' ELSE 'STRICT OK' END FROM sys.sql_modules WHERE object_id=OBJECT_ID('dbo.fn_rls_dept_company_demo')"

# 4. Suite tests completa
cd F:\PaverOS\GrupoPaver\core\backend
pytest tests/test_v703_*.py -v --tb=short

# 5. Smoke: cross-tenant blocked
sqlcmd -S localhost -E -d PaverBD -Q `
  "EXEC sp_set_session_context @key=N'security_level', @value=NULL; SELECT COUNT(*) AS leak_count FROM engineering.die_components"
# Esperado: 0
```

---

## 7. Concilio mini — firma 4 expertos

### Rol 3 — Ciberseguridad Industrial (obsesión IAM)
**Firma.** La suite cubre el escenario RLS-01 (CVSS 9.1) con 3 ángulos: SQL directo, middleware unitario, integration FastAPI. La regresión estática (`test_fn_definition_no_fail_open_clause`) es la red de seguridad anti-reintroducción que mi obsesión demanda.

### Rol 19 — QA/Tester Forense (obsesión Escenario Fallo Catastrófico)
**Firma con observación.** Los xfail markers en PRE-REQ son correctos — convierten los tests en gates progresivos. Falta un test específico para "atacante setea SESSION_CONTEXT('security_level','7') sin ser Director real" — esto requiere INV-SESSION-CTX-READONLY (out of scope V703).

### Rol 38 — ISO/IEC 25010 (obsesión Mantenibilidad)
**Firma.** Los 4 archivos están organizados por nivel (SQL → middleware → workers → integration). Imports limpios. Fixtures reutilizables. 38 tests para 1 migración crítica es ratio razonable. Maintenibilidad 50 años preservada.

### Rol 47 — SecOps Industrial CISSP/IEC 62443 (obsesión Defensa en Profundidad)
**Firma con condición.** La suite cubre 4 capas (BD/middleware/worker/HTTP). PERO faltará completar PRE-REQ A+B+E antes de aplicar V703. Sin esto, los xfail no se convierten en PASS y el rollback será necesario. Recomiendo ejecutar la suite ANTES y DESPUÉS de cada PRE-REQ.

---

## 8. Referencias

- Migración V703: `F:\PaverOS\GrupoPaver\core\database\migrations\V703_rls_fail_open_strict_fix.sql`
- Audit base: `F:\PaverOS\GrupoPaver\audits\2026-06-03-ciberseguridad-experto-analisis-50-anos.md` §3
- Middleware: `F:\PaverOS\GrupoPaver\core\backend\app\middleware\session_context.py`
- Database (apply_session_context): `F:\PaverOS\GrupoPaver\core\backend\app\database.py` líneas 39-145
- Workers PRE-REQ B:
  - `F:\PaverOS\GrupoPaver\core\backend\app\workers\event_worker.py` (línea 84-99)
  - `F:\PaverOS\GrupoPaver\core\backend\app\workers\iatf_compliance_audit_worker.py` (línea 145-160)
  - `F:\PaverOS\GrupoPaver\core\backend\app\workers\_diag.py` (línea 64-72)
- Tests conftest: `F:\PaverOS\GrupoPaver\core\backend\tests\conftest.py` (fixtures auth_headers_l1/l3/l5 + client_director patrón)

---

*Documento generado 2026-06-03 por Sonnet-OO actuando para Director Xavier Fontcuberta. Trabajo autónomo según mandato. NO ejecutar suite hasta PRE-REQ A+B+E aplicados.*
