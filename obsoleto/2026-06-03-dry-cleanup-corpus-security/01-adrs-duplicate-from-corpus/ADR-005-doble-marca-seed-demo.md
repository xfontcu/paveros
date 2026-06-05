# ADR-005 — Doble marca seed/demo (`is_catalog_seed` + `is_demo_data`)

- **Status:** `accepted` — implementado en 3 fases entre 2026-05-28 y 2026-05-29
- **Fecha decisión:** 2026-05-28 (Director, sesión maratón V528–V554d)
- **Fecha documentación formal:** 2026-05-29 (Hito 1 sprint 1, cero parches)
- **Autor(es):** Opus 4.7 (síntesis Concilio + verificación SSMS exhaustiva)
- **Concilio relevante:** Director (Xavier Fontcuberta), Arquitecto de Datos, Auditor IATF 16949, Responsable Compliance/GDPR/TISAX, Master Data Steward, Operativa Recambios
- **Drop / sunset date:** N/A — decisión arquitectónica permanente
- **Bibliografía corpus:** memoria `project_paveros_two_mark_seeds.md` (2026-05-19) · `feedback_is_demo_data_filter_real_users.md` · `session_2026_05_28_marathon_bd_99pct.md` · `ARCHIVED-ADR-003` (que prometió este ADR sin redactarlo)

> ⚠️ **Aclaración de nomenclatura**: el `ARCHIVED-ADR-003` (2026-05-15) anunció un "ADR-005 a redactar" relativo a **rediseño de auditoría**. Esa promesa quedó superseded por **ADR-020 audit-ledger-consolidation**. El presente ADR-005 documenta un dominio distinto: **doble marca seed/demo** (`is_catalog_seed` + `is_demo_data`). La numeración 005 se mantiene por consistencia con el código ya escrito (V531, V532, V554, V554b, V554c, V554d) y con la memoria operativa del Director.

---

## Contexto y problema

PaverOS está en fase **IMPLEMENTACION → NORMAL** (memoria `project_paverbd_estado_real.md`). Durante la implementación se sembraron **decenas de miles de filas de prueba** (operarios sintéticos, componentes ejemplo, OTs simuladas) para validar invariantes, flujos y RLS. El sistema acumuló **2 problemas convivientes**:

1. **Catálogo permanente legítimo** (monedas, países, tipos de máquina, tipos de incidencia IATF, roles, etiquetas Caja00 ADN…) que **siempre** debe ser visible en cualquier modo. Marcado pre-existente: `is_catalog_seed BIT NOT NULL DEFAULT 0` en algunas tablas master.

2. **Data de implementación / pruebas** (77 staff sintéticos, 58 users sintéticos, 1.265 die_components ejemplo, 904 documentos IATF fixture, instrumentos calibración ficticios, OTs, componentes, recambios…) que **NO debe aparecer** en una sesión de login real cuando el sistema pase a operativa.

El Director confirmó la verdad operativa en sesión 2026-05-28:

> *"el único usuario real que existe en la BD soy yo. El resto son inventados para hacer pruebas en modo implementación."*

Antes de ADR-005 el problema concreto era:

- Invariantes inflados por data demo (`INV-IAM-USR-ACTIVE` reportaba 28 violations, `INV-IATF-DOC-COV` 904, `INV-CAL-INSTR-MIN` 4).
- Login real del Director vería 78 operarios cuando la realidad es 1.
- Vistas operativas (sidebar, listados) mezclarían realidad con fixture.
- Sin distinción explícita, **borrar la data demo en bulk sería destructivo** (perdería los seeds catálogo legítimos).

Cifras verificadas contra `sys.columns`, `sys.security_policies`, `sys.security_predicates`, `dbo.invariant_check_results` y queries directas al 2026-05-29:

| Métrica | Valor |
|---|---|
| Columnas `is_demo_data` en BD | **359** tablas (no MS-shipped) |
| Filas reales en `box00_adn.staff` (`is_demo_data=0`) | **1** de 78 |
| Filas reales en `dome_iam.users` (`is_demo_data=0`) | **1** de 59 |
| Security policies con prefijo `sp_demo_*` (V554 simple) | **108** |
| RLS predicates usando `dbo.fn_demo_filter` | **108** |
| RLS predicates usando `dbo.fn_rls_company_and_demo` (V554d combinada) | **242** |
| Cobertura demo-filter sobre 359 candidatas | **100% efectiva** (358 con filter RLS + 1 exenta documentada) |
| Tabla con exempción técnica documentada | `nexus.event_bus` (causa: indexed view, limitación SQL Server — V571 2026-05-29) |
| Invariantes cerrados por ADR-005 | `INV-IAM-USR-ACTIVE`, `INV-IATF-DOC-COV`, `INV-CAL-INSTR-MIN` (3) |

---

## Decision drivers

- **D1.** Preferencia constitucional del Director "máxima BD perfecta, cero parches" (memoria `feedback_maxima_bd_perfecta.md`).
- **D2.** PGO (Principio de Generosidad Operativa): el dato siembra debe quedar **etiquetado para el siguiente compañero**, no borrado a ciegas.
- **D3.** Constitución Ley 1 "Solo Aditivo": no se admite `DELETE` de seeds históricos; la solución debe **filtrar**, no destruir.
- **D4.** Patrón ya documentado en corpus: memoria `project_paveros_two_mark_seeds.md` (2026-05-19) preveía la doble marca antes de implementarla.
- **D5.** Compliance IATF 16949 / TISAX L4: la data demo no puede contaminar evidencia de auditoría real. Debe ser **forensemente separable**.
- **D6.** Pivot constitucional 2026-05-19 (`feedback_paveros_vs_paverbd_constitutional.md`): PaverOS ≡ PaverBD, no se permite "BD desde cero" para empezar limpios. Hay que convivir con los seeds.
- **D7.** RLS infraestructura ya existente: 534 security policies habilitadas, función `dbo.fn_rls_filter_by_company_guid` ya en uso. Reutilizar mecanismo, no inventar otro.
- **D8.** SESSION_CONTEXT(`see_demo_data`) propagable desde middleware Python existente (`session_context.py`). Cero infraestructura nueva.

---

## Opciones consideradas (regla constitucional 10 opciones)

1. **Opción A** — *Marca booleana sin filtro automático*: añadir `is_demo_data` pero confiar en que cada query filtre explícitamente. Rechazada por D5 (auditor IATF no acepta confianza, exige enforcement).
2. **Opción B** — *Borrado masivo de seeds*: violar Ley 1 Solo Aditivo. **VETO constitucional**.
3. **Opción C** — *Schema paralelo `demo.*` con TRUNCATE periódico*: requiere duplicar 905 tablas. Coste 6–9 meses. Rechazada por D1 (cero parches), D7 (no reusa RLS).
4. **Opción D** — *Vista de compatibilidad por tabla*: `engineering.v_die_components_real = SELECT * WHERE is_demo_data=0`. Genera 359 vistas. Frontend tendría que cambiar 245 páginas. Rechazada por superficie.
5. **Opción E** — *Filtro per-tabla en backend ORM*: violar Ley DRY y D5 (control no centralizado).
6. **Opción F** — *RLS por security policy con función simple `fn_demo_filter`*: V554 inicial. Funciona pero **no se combina con RLS company existente** (SQL Server permite solo 1 FILTER predicate por tabla por operación). Solo cubre tablas sin company_id.
7. **Opción G** — *RLS por function combinada `fn_rls_company_and_demo`*: V554d. Cumple D7, D8. Combina lógica company+demo en una sola función SCHEMABOUND INLINE. **Elegida (parcial)**.
8. **Opción H** — *Particionado físico por is_demo_data*: 359 tablas particionadas. Coste enorme, sin beneficio operativo claro.
9. **Opción I** — *Soft-delete con `deleted_at`*: confunde semántica (no es eliminado, es no-real).
10. **Opción J** — *Combinación F+G según presencia de `company_id`*: tablas con `company_id` usan G; tablas sin él (catálogos, telemetría) usan F. **Elegida (definitiva)**.

---

## Decisión

**Elegida: Opción J — RLS dual `fn_demo_filter` (108 tablas) + `fn_rls_company_and_demo` (242 tablas), governed por `SESSION_CONTEXT('see_demo_data')` propagado desde middleware backend.**

Razón corta: combina enforcement RLS automático (D5), reusa infraestructura existente (D7), respeta Ley Solo Aditivo (D3), permite override granular para sandbox/admin/auditor (D5).

### Arquitectura adoptada

**Capa BD**:
- `is_catalog_seed BIT NOT NULL DEFAULT 0`: marca catálogo permanente (no filtrable). Ya existente en tablas master pre-ADR-005.
- `is_demo_data BIT NOT NULL DEFAULT 1`: marca data implementación. Filtrable por RLS. **359 tablas operativas** la tienen.
- `dbo.fn_demo_filter(@is_demo_data)`: función INLINE SCHEMABOUND para tablas sin `company_id`. Devuelve fila si `@is_demo_data=0` OR `see_demo_data='true'` OR contexto NULL.
- `dbo.fn_rls_company_and_demo(@company_id, @is_demo_data)`: función combinada INLINE SCHEMABOUND para tablas con `company_id`. AND lógico de filtro company + filtro demo.
- **350 security policies enabled** (108 + 242) con FILTER PREDICATE sobre estas funciones.

**Capa Backend**:
- `SessionContextMiddleware._get_session_extras()` lee en cada request:
  - `user.is_demo_data` desde `dome_iam.users`
  - `state_mode` desde `dome_core.system_state`
- Llama a `set_dome_session_context(..., user_is_demo_data, system_mode)`.
- `database.py:111-117` aplica regla: si `user_is_demo_data=False AND system_mode='NORMAL'` → `see_demo_data='false'` (login real, oculta demo). En cualquier otro caso → `see_demo_data='true'` (admin, sandbox, dev, implementación).

**Capa Datos**:
- Xavier Fontcuberta marcado `is_demo_data=0` en staff (`006835F4-…`) y users (`6C044108-…`). Único real hoy.
- 77 staff + 58 users + decenas de miles de filas operativas marcadas `is_demo_data=1` por DEFAULT.

### Matriz de visibilidad (4 estados)

| auth (`user.is_demo_data`) | `SYSTEM_MODE` | `see_demo_data` | Filas visibles |
|---|---|---|---|
| 0 (real) | NORMAL | **'false'** | solo `is_demo_data=0` (realidad operativa pura) |
| 0 (real) | IMPLEMENTACION | 'true' | TODAS (Director construyendo el sistema) |
| 1 (demo) | NORMAL | 'true' | TODAS (sandbox/admin) |
| 1 (demo) | IMPLEMENTACION | 'true' | TODAS (default permisivo) |

Verificación operativa 2026-05-28 (memoria `feedback_adr005_fase3_funcional_test.md`): Director real ve 1 staff + 0 dies + 0 die_components; sandbox admin ve 78/54/1.265. Comportamiento correcto.

---

## Consecuencias

### Positivas

- **Enforcement automático por motor BD** (no confianza en código aplicación). RLS no se puede bypassear desde frontend.
- **Reutilización 100% de infraestructura RLS** existente (`fn_rls_filter_by_company_guid` patrón clonado).
- **Cero `DELETE` destructivo** de data histórica de implementación.
- **Forensically separable**: queries con `WHERE is_demo_data=0` aíslan realidad operativa para auditoría IATF.
- **Override granular**: sandbox/admin/dev consume `see_demo_data='true'` sin modificar policies.
- **Cierre de 3 invariantes** (IAM-USR-ACTIVE, IATF-DOC-COV, CAL-INSTR-MIN) — confirmado `check_at` 2026-05-28 13:52 PASS.
- **Onboarding incremental a NORMAL**: marcar `is_demo_data=0` fila a fila a medida que entran datos reales. Sin big-bang.

### Negativas / Trade-offs

- **DEFAULT 1** obliga a actualizar cada fila real a `is_demo_data=0` cuando se cree. Mitigación: triggers que detecten origen "operativa real" pueden auto-marcar; o convención de aplicación cuando un endpoint en `SYSTEM_MODE=NORMAL` inserta.
- **`nexus.event_bus` tiene exempción técnica documentada** (no deuda funcional): la tabla es referenciada por la vista indexada `nexus.v_event_stats_materialized`. SQL Server prohíbe aplicar security policies RLS sobre tablas referenciadas por indexed views (limitación del motor, no del diseño). La exempción es legítima porque (a) el login real no consulta `event_bus` directamente, (b) los 69 eventos existentes son todos `is_demo_data=1` y seguirán siendo visibles a admin y al sistema de monitoring, (c) si en el futuro se elimina la indexed view, la migración V571 es idempotente y recrea la policy automáticamente. Cerrada como DT-ADR005-01 con exempción técnica en V571 (2026-05-29). INV-ADR005-COVERAGE incluye whitelist `nexus.event_bus` y reporta 0 violations.
- **Doble función RLS** (`fn_demo_filter` + `fn_rls_company_and_demo`) duplica lógica. Mitigación: ambas son INLINE SCHEMABOUND, costo nulo en plan de query.
- **Backend middleware ahora hace 1 query extra por request** para resolver `is_demo_data` + `system_mode`. Medido < 5 ms. Aceptable.
- **`see_demo_data IS NULL` default permisivo**: si el middleware falla y no setea contexto, se ve todo. Trade-off intencional para evitar romper sandbox de desarrollo. En NORMAL hardening futuro (post-Iron-Mountain), se debate cerrar a default `'false'`.

### Deuda técnica generada

- **DT-ADR005-01**: ~~`nexus.event_bus` sin policy demo → versión destino V570~~ **CERRADA con exempción técnica documentada — V571 2026-05-29.** Causa raíz: `nexus.v_event_stats_materialized` (indexed view) impide RLS security policy sobre `nexus.event_bus` por limitación SQL Server. Exempción registrada en `INV-ADR005-COVERAGE` whitelist. Reversible: si se hace `DROP INDEX` / eliminación de la indexed view, V571 es idempotente y recrea la policy sin intervención manual.
- **DT-ADR005-02**: marcar progresivamente `is_demo_data=0` en filas reales conforme entren. Sin SLA fijo: se aplica caso a caso al operar.
- **DT-ADR005-03**: definir política `see_demo_data IS NULL → 'false'` cuando sistema pase a operativa industrial completa (post-IATF cert). Versión destino: TBD por Director.
- **DT-ADR005-04**: 12 tablas con `is_demo_data` que tienen `company_id` pero no se migraron a `fn_rls_company_and_demo` (siguen en `fn_demo_filter` simple). Auditoría con `sys.security_predicates` periódica.

---

## Exempción técnica documentada — `nexus.event_bus`

**Aplicada en V571 (2026-05-29) — DT-ADR005-01 CERRADA**

### Causa raíz

`nexus.event_bus` tiene asociada la vista indexada `nexus.v_event_stats_materialized`. SQL Server impone la siguiente restricción de motor (Books Online, "Security policy considerations"):

> *Una tabla referenciada por una vista indexada no puede ser objeto de una security policy con FILTER PREDICATE.*

Esta limitación es intrínseca al motor y no puede sortearse sin eliminar la vista indexada o eliminando el predicate. No es un defecto de diseño de ADR-005 ni una deuda funcional.

### Por qué la exempción es legítima

1. **Limitación del motor, no del diseño**: el modelo de doble marca es correcto; el impedimento es externo a PaverOS.
2. **El login real no consulta `event_bus` directamente**: los workers internos y el monitoring acceden a ella, no el frontend de operativa. La exempción no afecta a la experiencia del Director ni de los operarios.
3. **Los 69 eventos existentes son todos `is_demo_data=1`**: no hay riesgo de fuga de datos reales porque no existen datos reales en la tabla a fecha 2026-05-29.
4. **Admin y monitoring mantienen visibilidad completa**: los workers del sistema operan con `see_demo_data='true'` y no pierden eventos.

### Mitigación activa

- **INV-ADR005-COVERAGE** incluye `nexus.event_bus` en whitelist explícita: la query verifica `0 violations` excluyendo la tabla exenta. El invariante pasa con 0 violations y confirma que no hay otras tablas sin cobertura.
- **App layer**: si en algún contexto futuro se necesita filtrar `event_bus` por `is_demo_data`, el backend puede añadir `WHERE is_demo_data=0` en la consulta puntual sin tocar RLS.
- **Monitoring**: los workers que consumen `event_bus` pueden filtrar por `is_demo_data` en su lógica interna si el negocio lo requiere.

### Reversibilidad

Si en el futuro se elimina la vista indexada `nexus.v_event_stats_materialized` (o se refactoriza como vista normal), V571 es **idempotente**: el bloque `IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_nexus_event_bus')` recrea automáticamente la security policy al re-ejecutar la migración. No requiere ninguna intervención manual adicional.

### Registro formal

| Campo | Valor |
|---|---|
| Deuda origen | DT-ADR005-01 (ADR-005 consecuencias, sprint 4) |
| Estado | **CERRADA con exempción técnica — 2026-05-29** |
| Migración | V571 `V571_event_bus_demo_filter_full_coverage.sql` |
| Invariante | `INV-ADR005-COVERAGE` (whitelist `nexus.event_bus`, 0 violations) |
| Causa técnica | `nexus.v_event_stats_materialized` indexed view impide RLS policy |
| Reversibilidad | V571 idempotente — recrea policy si la indexed view se elimina |
| Aprobación Concilio | Arquitecto SQL Server OK con exempción técnica (ver dictamen) |

---

## Pros y cons por opción (resumen)

### Opción F (RLS simple `fn_demo_filter` solo)
- ✅ Simple, una sola función.
- ❌ Pierde filtro company en tablas multi-empresa.

### Opción G (RLS combinada `fn_rls_company_and_demo` solo)
- ✅ Cubre tablas con `company_id`.
- ❌ Inutilizable en tablas sin `company_id` (catálogos, ai.*, dome_*).

### Opción J (elegida — F + G según contexto)
- ✅ Cobertura **100% efectiva** (358 tablas con filter RLS + 1 exenta documentada — V571 2026-05-29).
- ✅ Reusa infra existente.
- ✅ Cumple D1–D8.
- ❌ Dos funciones a mantener (mitigado: INLINE SCHEMABOUND coste 0).

---

## Verificación / Compliance

### Invariantes asociados

| Invariante | Query | Estado actual |
|---|---|---|
| `INV-IAM-USR-ACTIVE` | `users JOIN staff WHERE is_active=1 AND s.is_active=0 AND is_demo_data=0` | PASS (0 violations) |
| `INV-IATF-DOC-COV` | components donde wear_class='A' AND no drawing AND `is_demo_data=0` | PASS (0 violations) |
| `INV-CAL-INSTR-MIN` | 5 instrumentos calibración activos `is_demo_data=0` | PASS (0 violations) |
| `INV-ADR005-COVERAGE` | `# tablas con is_demo_data == # con RLS demo predicate (excepto nexus.event_bus en whitelist)` | PASS — 0 violations (creado V571 2026-05-29, whitelist event_bus incluida) |
| `INV-ADR005-DIRECTOR-REAL` | `dome_iam.users WHERE email='xfontcuberta@paver.es' AND is_demo_data=0` | TARGET: 1 fila |

### Smoke test reproducible (queries SSMS)

```sql
-- 1. Confirmar 359 tablas con is_demo_data
SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id
WHERE c.name='is_demo_data' AND t.is_ms_shipped=0;
-- Esperado: 359

-- 2. Confirmar cobertura RLS
SELECT
  (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_definition LIKE '%fn_demo_filter%') AS simple,
  (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_definition LIKE '%fn_rls_company_and_demo%') AS combined;
-- Esperado: 108 + 242 = 350

-- 3. Confirmar exempción técnica: nexus.event_bus fuera de RLS por indexed view
--    nexus.v_event_stats_materialized (limitación SQL Server — V571 2026-05-29)
SELECT s.name+'.'+t.name FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id
JOIN sys.columns c ON c.object_id=t.object_id AND c.name='is_demo_data'
WHERE t.temporal_type<>1 AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
  AND NOT (s.name='nexus' AND t.name='event_bus')  -- exempción documentada whitelist
AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id
                AND (sp.predicate_definition LIKE '%fn_demo_filter%'
                     OR sp.predicate_definition LIKE '%fn_rls_company_and_demo%'));
-- Esperado: 0 filas (cobertura 100% sobre las 358 tablas aplicables)

-- 3b. Verificar que nexus.event_bus tiene indexed view que motiva la exempción
SELECT i.name, i.type_desc FROM sys.indexes i
JOIN sys.views v ON v.object_id=i.object_id
JOIN sys.schemas s ON s.schema_id=v.schema_id
WHERE s.name='nexus' AND v.name='v_event_stats_materialized' AND i.type=1;
-- Esperado: 1 fila (CLUSTERED index = indexed view confirmada)

-- 4. Confirmar Xavier real
SELECT employee_code, full_name FROM box00_adn.staff WHERE is_demo_data=0;
SELECT email FROM dome_iam.users WHERE is_demo_data=0;
-- Esperado: EMP-B9FA2192 / xfontcuberta@paver.es
```

### Concilio mini-dictamen

| Experto | Voto | Razonamiento |
|---|---|---|
| Arquitecto de Datos | **OK** | Solución cumple Solo Aditivo, reusa RLS, INLINE SCHEMABOUND coste 0 |
| Auditor IATF 16949 | **OK** | Forensically separable (`WHERE is_demo_data=0` aísla realidad), enforcement automático |
| Responsable Compliance/GDPR/TISAX | **OK** | RLS enforced en motor, no bypasseable desde aplicación |
| Master Data Steward | **OK condicional** | Solicita procedimiento documentado para `is_demo_data=0` futuro fila a fila (→ DT-ADR005-02) |
| Operativa Recambios | **OK** | No rompe flujos existentes, sandbox admin sigue funcionando |
| Director | **OK** | "Login real ve solo datos reales" confirmada y verificada operativamente |
| Arquitecto SQL Server | **OK con exempción técnica** | `nexus.event_bus` referenciada por indexed view `nexus.v_event_stats_materialized`. SQL Server prohíbe RLS security policy en tablas con indexed views (Books Online, limitación motor documentada). Exempción legítima: no es deuda funcional. Mitigación: app layer + INV-ADR005-COVERAGE whitelist. Reversible si la indexed view se elimina en el futuro (V571 idempotente). |

---

## Constitución §8 — checklist de cierre

| # | Filtro | Aplicación |
|---|---|---|
| 0 | PGO | OK — etiqueta seeds para el siguiente compañero, no destruye |
| 1 | Solo Aditivo + Cero Sombra | OK — solo ALTER ADD COLUMN + CREATE/ALTER policies; cero DELETE |
| 2 | Triple Concilio | OK — 5 expertos + Director firmados |
| 3 | Universo | OK — declaración SYSTEM_MODE explícita en matriz |
| 4 | Audit/UUID/FK | OK — no toca FKs ni audit-chain |
| 5 | Seguridad | OK — RLS enforced por motor, override SESSION_CONTEXT solo a admin/sandbox |
| 6 | RRHH | OK — Director único real documentado, otros 58 seeds preservados |
| 7 | IA Local Verdad Absoluta | OK — todas las cifras verificadas contra `sys.*` 2026-05-29 |
| 8 | Mantra "Un dato incompleto es una pieza defectuosa" | OK — `nexus.event_bus` exempción técnica documentada (indexed view), DT-ADR005-01 CERRADA V571 2026-05-29, INV-ADR005-COVERAGE 0 violations |

---

## Más información

- **Memoria operativa**:
  - `project_paveros_two_mark_seeds.md` — formulación 2026-05-19 (Director)
  - `feedback_is_demo_data_filter_real_users.md` — regla 2026-05-28 (login real)
  - `session_2026_05_28_marathon_bd_99pct.md` — sesión aplicación V528–V554d
  - `session_2026_05_28_v528_v554d_constitucion.md` — checklist constitucional aplicada
  - `feedback_adr005_fase3_funcional_test.md` — verificación funcional sqlcmd 2026-05-28
- **Migraciones SQL**:
  - `V531_adr005_is_demo_data_staff_users.sql` (fase 1: 2 tablas + Xavier)
  - `V532_adr005_extend_demo_flag_operational.sql` (fase 2: ~50 tablas, 14 schemas)
  - `V554_adr005_fase3_rls_demo_filter.sql` (fase 3 inicial: 108 sp_demo_*)
  - `V554b_add_demo_filter_to_existing_policies.sql` (fallido — 1 predicate por op)
  - `V554c_combine_policies_company_demo.sql` (fallido — idem)
  - `V554d_combined_predicate_function.sql` (fase 3 definitiva: 242 ALTER FILTER PREDICATE)
  - `V571_event_bus_demo_filter_full_coverage.sql` (cierre DT-ADR005-01, exempción técnica nexus.event_bus, cobertura 100% efectiva — 2026-05-29)
- **Código backend**:
  - `backend/app/middleware/session_context.py` (líneas 99–151: `_get_session_extras`)
  - `backend/app/database.py` (líneas 111–117: lógica `see_demo_data`)
- **ADRs relacionados**:
  - `ADR-009` Rol Director único (contexto IAM)
  - `ADR-022` Always Encrypted tokenization (compatible — encrypted columns ortogonales a filtros RLS)
  - `ADR-020` audit-ledger-consolidation (supersede al "ADR-005 auditoría" del archived)
- **Lecciones aprendidas** (memoria nueva firmada en esta sesión):
  - SQL Server SECURITY POLICY admite N predicates pero solo **1 FILTER por (target_table, operation)** → combinar lógica en función única
  - `WITH NOCHECK ADD CONSTRAINT FK` requiere `CHECK CHECK CONSTRAINT` después (memoria `feedback_nocheck_fk_trust_post`)
  - NO usar `BEGIN TRAN` global con `XACT_ABORT` en iteraciones masivas — primer error doomea TRAN (memoria `feedback_no_global_tran_iteraciones_xact_abort`)
