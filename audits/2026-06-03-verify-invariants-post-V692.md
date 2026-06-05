# Verify All Invariants - Post Apply V678-V692

**Fecha**: 2026-06-03 06:14 UTC
**Runner**: `F:\PaverOS\GrupoPaver\core\backend\scripts\invariants\verify_all_invariants.py`
**Output JSON**: `F:\PaverOS\audits\2026-06-03-verify-all-invariants.json`
**SHA-256**: `39864e31351dd49f38ed99162ea156d4...`
**Operador**: Sonnet-JJ (autonomo)

---

## 1. Verdict Global

**DEGRADED**

| Seccion                 | Status   |
|-------------------------|----------|
| business_invariants     | degraded |
| fk_trust                | healthy  |
| smart_code_mdct         | healthy  |
| rls_coverage            | healthy  |
| audit_chain             | healthy  |
| is_demo_trigger         | healthy  |
| missing_indexes         | healthy  |

Causa unica del DEGRADED: seccion `business_invariants` con 11 INV failed + 2 INV errored.

---

## 2. Resumen invariantes

| Metrica          | Valor |
|------------------|-------|
| Total invariantes activas | 220   |
| Passed                    | 207   |
| Failed                    | 11    |
| Errored                   | 2     |
| Coverage (passed/total)   | 94.1% |

---

## 3. INV failed (11)

### CRITICAL (3)

| Code              | Violations | Causa raiz                                                                                              | Fix sugerido (no aplicado) |
|-------------------|-----------|---------------------------------------------------------------------------------------------------------|----------------------------|
| INV-DOC-100       | 3          | Faltan `MS_Description` extended_properties en: `sustainability.cbam_certificates`, `sustainability.cbam_declarations`, `sustainability.cbam_embedded_emissions` | Migracion V693+: `sp_addextendedproperty` para las 3 tablas CBAM |
| INV-RLS-100       | 2          | Tablas creadas post-2026-05-24 sin RLS policy: `dome_dr.offsite_custody`, `quality.ppap_retention_overrides` | Migracion V693+: `CREATE SECURITY POLICY` con FILTER+BLOCK |
| INV-RLS-BLOCK-COV | 2          | Mismas tablas que INV-RLS-100 sin BLOCK predicate (predicate_type=1) | Mismo fix unico que INV-RLS-100 (FILTER+BLOCK simultaneo) |

### HIGH (4)

| Code                            | Violations | Causa raiz | Fix sugerido |
|---------------------------------|-----------|------------|--------------|
| INV-059                         | 1 | Recovery=FULL + mode=NORMAL + operarios=0 + ultimo log backup `2026-06-02 19:30:32` (>30 min). Tecnicamente NORMAL+0 operarios deberia permitir SIMPLE; o si FULL exige LOG cada 30 min | (a) Verificar policy real: si NORMAL+0 op deberia ser SIMPLE -> `ALTER DATABASE PaverBD SET RECOVERY SIMPLE`. (b) Si FULL es definitivo -> programar SQL Agent job log backup cada 15 min |
| INV-AUTH-DEPT-RLS-COVERAGE-FULL | 3 | `box00_adn.staff_department_assignments` tiene 3 predicates (2 BLOCK + 1 FILTER) apuntando a `fn_rls_company_and_demo` en vez de `fn_rls_dept_company_demo`. Tabla pertenece a la lista piloto 4-dim pero quedo en el RLS 3-dim heredado | Migracion V693+: DROP las 3 security_predicates legacy + recrear con `fn_rls_dept_company_demo` |
| INV-BACKUP-ENC                  | 1 | 1 backup type D (DATA) finalizado `2026-06-03 07:56:25` con `encryptor_type=NULL`. Backup full SIN AES_256 | Investigar quien lanzo backup manual y rehacerlo con `WITH ENCRYPTION (ALGORITHM = AES_256, ...)`. O programar job SQL Agent always-encrypted |
| INV-TRG-XACT                    | 5 | 5 triggers DML sin `SET XACT_ABORT ON`: `dome_dr.offsite_custody.tr_oc_deny_delete_7y`, `quality.ppap_elements.tr_ppap_elements_retention_5y`, `quality.ppap_spc_evidence.tr_ppap_spc_evidence_retention_5y`, `quality.ppap_submissions.tr_ppap_submissions_retention_5y`, `engineering.spare_part_approvals.tr_spa_deny_delete` | Migracion V693+: `ALTER TRIGGER` anadir `SET XACT_ABORT ON;` como primera linea de cada uno |

### MEDIUM (4)

| Code                       | Violations | Causa raiz | Fix sugerido |
|----------------------------|-----------|------------|--------------|
| INV-AUTO-IS-DEMO-DEFAULT   | 8 | 8 tablas con `DEFAULT ((0))` literal en `is_demo_data` en vez de `dbo.fn_resolve_is_demo_from_session()`: `sustainability.cbam_certificates`, `cbam_declarations`, `cbam_embedded_emissions`, `dome_dr.offsite_custody`, `quality.ppap_retention_overrides`, `quality.run_at_rate_cards`, `engineering.spare_part_approvals`, `maintenance.spare_part_lot_traceability` | Migracion V693+: DROP DEFAULT + ADD CONSTRAINT con UDF V579 |
| INV-DR-IRON-MOUNTAIN-FRESH | 1 | `dome_dr.offsite_custody` total rows=0, `shipped_at=NULL`. INV exige envio < 90 dias | Insertar primera fila tracking offsite cuando se haga primer envio fisico; o mientras tanto registrar envio simbolico Director + evidencia |
| INV-NO-HEAP                | 1 | `archive.roles_backup_v671_archived_20260603` (51 rows) es heap. INV-NO-HEAP excluye `archive` schema en otras INV pero esta lo verifica | Anadir CLUSTERED INDEX o anadir `archive` al filtro de exclusion. Probable fix: `CREATE CLUSTERED INDEX IX_clust ON archive.roles_backup_v671_archived_20260603(snapshot_id)` |
| INV-NO-HEAP-TABLES-USER    | 1 | Misma tabla `archive.roles_backup_v671_archived_20260603` | Mismo fix unico |

---

## 4. INV errored (2)

| Code                            | Severity | Error                                                                                | Causa raiz                                                                                                                                                  | Fix sugerido |
|---------------------------------|----------|--------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------|
| INV-DR-DRILL-LAST-12-MONTHS     | medium   | `Invalid column name 'status'. Invalid column name 'drill_date'`                     | La verification_query usa `status='COMPLETED'` y `drill_date` pero la tabla `compliance.dr_drills` tiene `verdict`, `scheduled_at`, `executed_at` | Migracion V693+: UPDATE `business_invariants.verification_query` -> usar `WHERE executed_at IS NOT NULL AND verdict = N'PASS' AND executed_at >= DATEADD(MONTH, -12, SYSUTCDATETIME())` |
| INV-DR-DRILL-SCHEDULE-COMPLETE  | high     | `Invalid column name 'status'. Invalid column name 'drill_date'`                     | Mismo bug schema mismatch                                                                                                                                   | UPDATE query -> `WHERE executed_at IS NULL AND scheduled_at > SYSUTCDATETIME()` |

Schema real `compliance.dr_drills`: `drill_id, drill_type, scope_description, scheduled_at, executed_at, executed_by_staff_id, director_present, director_signature, success, rto_minutes_actual, rto_minutes_target, rpo_minutes_actual, rpo_minutes_target, verdict, observations, lessons_learned, evidence_path, evidence_sha256, next_drill_due, is_active, notes, created_at, created_by, modified_at, modified_by, is_demo_data` (26 cols).

---

## 5. Estado 17 INV nuevas hoy (V678-V692)

| Code                              | Estado   | Violations | Observacion |
|-----------------------------------|----------|-----------|-------------|
| INV-AUTH-DEPT-PILOT-FILTER-4DIM   | **PASS** | 0         | 6 FILTER predicate OK |
| INV-AUTH-DEPT-PILOT-BLOCK-4DIM    | **PASS** | 0         | 24 BLOCK predicate OK |
| INV-AUTH-DEPT-RLS-COVERAGE-FULL   | **FAIL** | 3         | `box00_adn.staff_department_assignments` aun con RLS 3-dim legacy |
| INV-IATF-R3-LOT-TRACE             | **PASS** | 0         | spare_part_lot_traceability poblada FK valida |
| INV-IATF-R9-ENG-SIGNOFF           | **PASS** | 0         | Sign-off Concilio Ingenieria OK |
| INV-IATF-R13-PPAP-RETENTION       | **PASS** | 0         | Triggers retention 5y activos (aunque les falta XACT_ABORT - cubierto por INV-TRG-XACT) |
| INV-IATF-R14-RUN-AT-RATE          | **PASS** | 0         | run_at_rate_cards cumple targets |
| INV-IATF-R18-8D-SPARE-LINK        | **PASS** | 0         | 8D linkeable a spare_part |
| INV-DR-RTO-RPO-DEFINED            | **PASS** | 0         | 10 keys RTO/RPO formalizados |
| INV-DR-DRILL-SCHEDULE-COMPLETE    | **ERROR** | -         | verification_query usa col `status`/`drill_date` inexistentes |
| INV-DR-DRILL-LAST-12-MONTHS       | **ERROR** | -         | Mismo bug schema |
| INV-DR-IRON-MOUNTAIN-FRESH        | **FAIL** | 1         | `dome_dr.offsite_custody` vacia (0 rows) |
| INV-NO-HEAP-TABLES-USER           | **FAIL** | 1         | `archive.roles_backup_v671_archived_20260603` heap |
| INV-RLS-HISTORY-DENY-DIRECT       | **PASS** | 0         | 12 History tables DENY OK |
| INV-CBAM-DECLARATION-QUARTERLY    | **PASS** | 0         | Declaration trimestral OK |
| INV-CBAM-CERTIFICATES-MATCH       | **PASS** | 0         | total_certificates >= total_co2e_tons OK |
| INV-CBAM-VERIFIED-BY-ACCREDITED   | **PASS** | 0         | verifier_id NOT NULL en VERIFIED OK |

**Resumen 17 INV nuevas**: 12 PASS, 3 FAIL, 2 ERROR, 0 NOT_FOUND.

---

## 6. Secciones cross-dominio (healthy)

| Seccion         | Detalle |
|-----------------|---------|
| fk_trust        | 0 disabled, 0 untrusted |
| smart_code_mdct | 0 componentes reales (todos demo); 0 missing 0 bad fmt |
| rls_coverage    | 477 tablas con company_id, 571 con RLS policy (>100% = otras tablas tambien tienen RLS). Coverage 119.71% |
| audit_chain     | 77.356 rows ultimos 7d, 21 null_hashes legacy exempt, net_nulls=0 |
| is_demo_trigger | 376 tablas con DEFAULT UDF V579 (minimo esperado 200) |
| missing_indexes | Top: `engineering.die_components` impact 94.17, uses 1 (no critico) |

---

## 7. Plan accion sugerido (NO ejecutado - Opus aplica)

Migracion **V693** consolidada que cierre 13 fallos en orden:

1. **INV-DOC-100**: `sp_addextendedproperty` MS_Description en 3 tablas CBAM
2. **INV-RLS-100 + INV-RLS-BLOCK-COV**: `CREATE SECURITY POLICY` FILTER+BLOCK en `dome_dr.offsite_custody` y `quality.ppap_retention_overrides`
3. **INV-AUTH-DEPT-RLS-COVERAGE-FULL**: DROP+RECREATE security_predicates de `box00_adn.staff_department_assignments` apuntando a `fn_rls_dept_company_demo`
4. **INV-AUTO-IS-DEMO-DEFAULT**: DROP DEFAULT literal + ADD CONSTRAINT UDF V579 en 8 tablas
5. **INV-TRG-XACT**: ALTER 5 triggers anadir `SET XACT_ABORT ON`
6. **INV-NO-HEAP / INV-NO-HEAP-TABLES-USER**: CREATE CLUSTERED INDEX en `archive.roles_backup_v671_archived_20260603`
7. **INV-DR-DRILL-SCHEDULE-COMPLETE + INV-DR-DRILL-LAST-12-MONTHS**: UPDATE `business_invariants.verification_query` corregir nombres columna (`executed_at`/`scheduled_at`/`verdict` en vez de `status`/`drill_date`)
8. **INV-059**: decidir SIMPLE vs FULL + log backup job (decision Director)
9. **INV-BACKUP-ENC**: investigar backup manual no cifrado del `07:56:25` + reforzar policy
10. **INV-DR-IRON-MOUNTAIN-FRESH**: Director registra primer envio offsite (puede ser placeholder hasta envio fisico real)

Tras V693 esperado: 220/220 PASS -> **HEALTHY**.

---

## 8. Evidencia tamper-evident

- JSON report: `F:\PaverOS\audits\2026-06-03-verify-all-invariants.json`
- SHA-256: `F:\PaverOS\audits\2026-06-03-verify-all-invariants.json.sha256`
- Generated_at: `2026-06-03T06:14:13.296035Z`

---

## 9. Constraints respetados

- No se modifico BD
- No se crearon migraciones (Opus paralelo las redacta)
- Runner termino en <30s (no rebaso 5min)
- Probe queries adicionales solo SELECT, ningun DML
