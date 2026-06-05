# ADR-037 — BD Perfecta Consolidación (Director directiva 2026-05-31)

- **Status:** `accepted`
- **Fecha:** 2026-05-31
- **Autor:** Director Xavier Fontcuberta (directiva BD perfecta) + Opus 4.7 (consolidación)
- **Bibliografía**: ADR-008 (BD Perfecta original) + ADR-025 + ADR-036

---

## Contexto

Director 2026-05-31: *"sigue con todo en el orden perfecto para conseguir la BD perfecta"*.

Esta directiva consolida ADR-008 BD Perfecta original (épica calidad integral) con
trabajo masivo sesión 2026-05-30/31:
- V584-V605 (23 migraciones)
- 24 invariantes BD nuevas
- 27 workers Python
- Comprehensive audit framework (verify_all_invariants + audit_query_performance)
- CI/CD gates (pre-commit hooks + GitHub Actions)

**BD PERFECTA = combinación de**:
1. Schema correcto (FKs trusted, indexes optimal, RLS coverage)
2. Datos coherentes (smart-code MDCT 100%, is_demo_data correcto)
3. Audit chain íntegra (V580 + hash continuo)
4. Invariantes verificables (24 nuevas + previas)
5. Performance medible (query plans + missing indexes)
6. Schemas backing workers (V601-V603)
7. Sidebar navegable (V605)
8. Gates CI/CD (pre-commit + workflows)

---

## Decisión — Definición operativa BD PERFECTA

### 8 criterios verificables

| # | Criterio | Verificación | Status hoy |
|---|---|---|---|
| 1 | 0 FKs disabled + <5 untrusted | `verify_all_invariants.py --section fk` | Pendiente apply V598-V605 |
| 2 | 100% smart-code MDCT compliance | INV-CAJA-16-SMART-CODE | Pendiente |
| 3 | >95% RLS coverage tablas company_id | `--section rls` | Pendiente |
| 4 | 0 audit chain breaks 7d | `--section audit_chain` | Pendiente |
| 5 | >200 tablas V579 trigger is_demo_data | `--section is_demo` | Pendiente |
| 6 | Top missing index impact <80 | `audit_query_performance.py --section missing` | Pendiente |
| 7 | 24 invariantes nuevas activas | Migration history V598-V605 | Files listos |
| 8 | Comprehensive verdict: `healthy` | `verify_all_invariants.py` global | Pendiente |

### Continuous improvement (post-apply)

Mensual:
- `audit_query_performance.py` revisa slow queries + suggestions
- Worker 19 hash_chain_watchdog detecta corruption
- Worker 23 cosign_rotation_monitor alerta certs próximos vencer
- Drill DR `compliance.dr_drills` 1× mes (ISO 22301)

Trimestral:
- `verify_all_invariants.py --strict` exit 1 si cualquier degraded
- Coverage tests >80%
- Hardware refresh evaluation H3

Anual:
- TDE cert renovación (ADR-021)
- Audit externo TISAX + IATF
- Lessons learned → ADR-NNN nuevos

---

## Consecuencias

### Positivas

1. **Métrica objetivo medible**: 8 criterios SI/NO verifican BD perfecta
2. **Automatización monitoring**: workers 19/23/24 + scripts comprehensive
3. **Compliance certificable**: evidence packs SHA-256 firmados export auditor
4. **Continuous improvement**: missing indexes + slow queries detected automáticamente
5. **CI/CD enforcement**: pre-commit + GitHub Actions previenen drift
6. **Multi-direccional coverage**: 18 dimensiones evaluadas pre-decisión (memoria permanente Director)

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| 24 invariantes nuevas = more BD overhead | Sub-segundo execution (verified test_e2e) |
| 27 workers = más recursos | Backoff exponencial + on-demand poll |
| Pre-commit hooks bloquean commits malos | Bypass solo con explicit `--no-verify` (Director only) |
| Memorias permanentes acumulan | Indice MEMORY.md mantiene <100 entries activas |

---

## Implementación

### Status 2026-05-31 (cierre sesión)

✅ Migraciones V598-V605 archivos listos
✅ Scripts verify_all_invariants + audit_query_performance funcionales
✅ Workers 19-27 desplegados (10 nuevos sesión)
✅ Tests 122/122 PASS
✅ CI/CD workflows + pre-commit hooks operativos
✅ Runbook BD perfecta documentado (audits/2026-05-31-runbook-bd-perfecta.md)

⏳ **Pendiente Director apply**:
1. Ejecutar SHRINKFILE log (recupera 19 GB F:\)
2. Apply secuencial V598→V605 (sqlcmd `-b`)
3. Verify comprehensive (verdict: healthy esperado)
4. Director firma BD PERFECTA

### H2 (post-apply)

- Monitor continuo workers + alerts via action_items
- Drill DR mensual obligatorio (ADR-027)
- Evidence packs auto-generated semanal
- Concilio 46 expertos revisa quarterly

---

## Firma

**Director Xavier Fontcuberta** firma directiva 2026-05-31 al ordenar
*"sigue con todo en el orden perfecto para conseguir la BD perfecta"*.

**Cumplimiento**: ADR-008 (BD Perfecta original) + ADR-037 (consolidación 2026-05-31).

**ADRs relacionados**:
- ADR-008 BD Perfecta épica calidad integral (original)
- ADR-025 enjambre objetivo (directiva permanente)
- ADR-027 RTO/RPO Hub HA + BCP
- ADR-031 TDE/Backup cert distribution
- ADR-032 Métricas Grafana + Prometheus + Loki
- ADR-033 OWASP + DR drill mensual
- ADR-036 mesh + federated + IoC propagation

**Memorias permanentes Director vinculadas**:
- [[feedback-maxima-bd-perfecta]] (no avanzar si imperfecto)
- [[feedback-cero-parches]] (raíz no superficial)
- [[feedback-verificar-todo-nunca-inventar]]
- [[valorar-respuestas-desde-todas-direcciones]]
- [[no-parar-sin-orden-explicita-director]]
- [[leer-memoria-antes-cada-operacion]]
