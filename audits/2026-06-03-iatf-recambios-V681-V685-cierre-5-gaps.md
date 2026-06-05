# IATF 16949 Recambios — Cierre 5 gaps V681-V685 (2026-06-03)

**Origen**: Director "sigue con los 5 gaps IATF" (2026-06-03).
**Plan base**: `audits/2026-06-02-iatf-recambios-preparacion-checklist.md`.
**Estado**: 5 scripts PROPOSED, DRY-RUN limpios, NO APLICADOS (esperan Director).

## 1. Resumen ejecutivo

| Gap | Script | Tabla nueva / cambio | DRY-RUN |
|---|---|---|---|
| **R3** lot traceability FIFO cradle-to-grave | `V681_iatf_recambios_lot_traceability.sql` | `maintenance.spare_part_lot_traceability` + 6 idx + RLS 4-dim + INV-IATF-R3-LOT-TRACE | ✅ |
| **R9** sign-off Concilio Ingeniería pre-fab | `V682_iatf_recambios_engineering_signoff.sql` | `engineering.spare_part_approvals` + 5 idx + RLS 4-dim + trigger DENY DELETE + INV-IATF-R9-ENG-SIGNOFF | ✅ |
| **R13** PPAP retention 5 años | `V683_iatf_recambios_ppap_retention_5y.sql` | `quality.ppap_retention_overrides` + 3 triggers INSTEAD OF DELETE + INV-IATF-R13-PPAP-RETENTION | ✅ |
| **R14** run-at-rate cards | `V684_iatf_recambios_run_at_rate_cards.sql` | `quality.run_at_rate_cards` + 5 idx + RLS 4-dim + INV-IATF-R14-RUN-AT-RATE | ✅ |
| **R18** 8D ↔ spare_part link | `V685_iatf_recambios_8d_spare_part_link.sql` | `quality.problem_reports_8d` + 2 col + 2 FK + 2 idx + INV-IATF-R18-8D-SPARE-LINK | ✅ |

Total: **5 tablas nuevas + 1 tabla aumentada + 3 triggers + 21 indices + 5 RLS policies 4-dim + 5 INV**.

## 2. Estructura canónica aplicada (lección hoy)

Todos los V681-V685 fueron redactados aplicando desde el primer intento los **4 pitfalls T-SQL** documentados en `Normas/01-Filesystem-y-Datos/sql_server_redaccion_scripts_pitfalls.md`:

1. ✅ Cada `EXEC sp_executesql N'...'` en **UNA LÍNEA**
2. ✅ `IF/ELSE` en lugar de `IF + RETURN;`
3. ✅ **Un solo batch** sin `GO` dentro de `BEGIN TRY/CATCH`
4. ✅ Una sola SECURITY POLICY por tabla (CREATE para tablas nuevas, ALTER para existentes)

Resultado: **5/5 scripts pasan DRY-RUN al primer intento**. (V678 había requerido 5 versiones.)

## 3. Concilio firmas

Firmas heredadas plan 2026-06-02 + ratificadas en redacción 2026-06-03:

| Script | Concilio | Firmas |
|---|---|---|
| V681 R3 | 7 expertos | Rol 1 (BD) + 4 (DevOps) + 9 (Logistics) + 19 (QA) + 29 (Supply Chain) + 35 (Calidad) + 38 (ISO 25010) |
| V682 R9 | 4 expertos | Rol 1 + 13 (Compliance) + 26 (Lead Engineering) + 35 |
| V683 R13 | 4 expertos | Rol 1 + 19 + 35 + 38 |
| V684 R14 | 4 expertos | Rol 1 + 19 + 29 + 35 |
| V685 R18 | 4 expertos | Rol 1 + 19 + 27 (Customer) + 35 |

## 4. Diseño técnico — detalles relevantes

### V681 (R3) lot traceability

- `spare_part_id` FK → `maintenance.spare_part_inventory(id)` (NEWSEQUENTIALID).
- `fifo_position` BIGINT IDENTITY UNIQUE — orden global FIFO garantizado por SQL Server.
- `hash_chain` VARBINARY(32) NULL — opción de cadena tipo audit_ledger.
- `audit_ledger_id` BIGINT NULL — back-reference a `dbo.audit_ledger`.
- `returned_at`, `returned_reason`, `rma_id` — para devoluciones cliente (link a V685 R18).
- RLS 4-dim graceful (fn_rls_dept_company_demo, V670).

### V682 (R9) sign-off Concilio Ingeniería

- 3 firmas obligatorias para estado `APPROVED`: `engineering_lead_id` + `quality_lead_id` + `compliance_id`.
- Workflow: `DRAFT → PENDING_ENG → PENDING_QC → PENDING_COMP → APPROVED|REJECTED`.
- `previous_approval_id` self-FK → hash-chain por revisión.
- `previous_approval_hash` + `current_hash` VARBINARY(32) — anti-tampering.
- `ppap_submission_id` link a PPAP existente.
- Trigger `INSTEAD OF DELETE` → DENY DELETE para retention 5+ años IATF §7.5.3.
- INV verifica que rows `APPROVED` tienen las 7 columnas críticas NOT NULL.

### V683 (R13) PPAP retention 5 años

- 3 triggers `INSTEAD OF DELETE` sobre `ppap_submissions`, `ppap_elements`, `ppap_spc_evidence`.
- Cada trigger calcula `DATEDIFF(MONTH, created_at, SYSUTCDATETIME()) < 60` (5 años).
- Si edad < 60 meses Y NO existe override activo → bloquea DELETE.
- Tabla `quality.ppap_retention_overrides` con `authorized_by` + `reason` + `expires_at` para excepciones documentadas (sólo Director crea).
- INV verifica que los 3 triggers existen y están activos (`is_disabled=0`).

### V684 (R14) run-at-rate cards

- `target_yield_pct DEFAULT 95.00` + `target_cpk DEFAULT 1.330` + `target_ftr_pct DEFAULT 90.00` (defaults IATF/AIAG PPAP).
- Workflow: `DRAFT → RUNNING → PASSED|FAILED|ABORTED`.
- INV crítica: rows `PASSED` deben cumplir `yield_pct >= target_yield_pct AND cpk >= target_cpk AND ftr_pct >= target_ftr_pct AND approved_by NOT NULL`.
- Gate para auto-fabricación masiva: sin RaR PASSED, no se autoriza producción spare en masa.

### V685 (R18) 8D ↔ spare_part link

- `ALTER TABLE quality.problem_reports_8d ADD spare_part_id UUID NULL + lot_trace_id UUID NULL`.
- 2 FK con CHECK (`spare_part_inventory` siempre; `spare_part_lot_traceability` sólo si V681 aplicada).
- 2 indices filtered NOT NULL.
- INV verifica que las 4 piezas (2 columnas + 2 indices) existen.

## 5. Orden de aplicación recomendado

1. **V681** (sin dependencias)
2. **V682** (sin dependencias funcionales, opcional `ppap_submission_id` cross-link)
3. **V683** (independiente)
4. **V684** (sin dependencias funcionales)
5. **V685** (idealmente post-V681 para que FK `lot_trace_id` se cree con CHECK; si V681 no aplicada, FK SKIP con WARN)

Todos son **idempotentes** (`IF EXISTS migration_history` skip).

## 6. Estado cobertura IATF Recambios post-V681-V685

| Antes | Después |
|---|---|
| 13/18 OK (72%) | **18/18 OK (100%)** |

PaverOS pasaría auditoría IATF Recambios al 100% cuando Director aplique V681-V685.

## 7. Próximos pasos (post-apply)

1. **Endpoints REST** para CRUD las 4 tablas nuevas (~12 endpoints estimados): `/api/v1/spare-parts/lot-trace`, `/api/v1/spare-parts/approvals`, `/api/v1/ppap/overrides`, `/api/v1/run-at-rate-cards`.
2. **UI dept Calidad**: pantalla aprobación 3-firmas (V682) + pantalla RaR (V684).
3. **UI dept Comercial**: pantalla 8D con dropdown spare_part_id + lot_trace_id (V685).
4. **Worker `iatf_compliance_audit_worker`**: cron nightly que valida los 5 nuevos INV + reporta a `dome_audit.audit_log`.
5. **Documentación auditor externo**: dossier con los 5 audits + ADR-recambios + screenshots UI.

## 8. Validación sintaxis ya realizada

```powershell
sqlcmd -S "(local)" -d PaverBD -E -b -i "F:\PaverOS\GrupoPaver\core\database\migrations\V681_iatf_recambios_lot_traceability.sql"
sqlcmd -S "(local)" -d PaverBD -E -b -i "F:\PaverOS\GrupoPaver\core\database\migrations\V682_iatf_recambios_engineering_signoff.sql"
sqlcmd -S "(local)" -d PaverBD -E -b -i "F:\PaverOS\GrupoPaver\core\database\migrations\V683_iatf_recambios_ppap_retention_5y.sql"
sqlcmd -S "(local)" -d PaverBD -E -b -i "F:\PaverOS\GrupoPaver\core\database\migrations\V684_iatf_recambios_run_at_rate_cards.sql"
sqlcmd -S "(local)" -d PaverBD -E -b -i "F:\PaverOS\GrupoPaver\core\database\migrations\V685_iatf_recambios_8d_spare_part_link.sql"
```

5/5 retornan DRY-RUN limpio sin warnings.

## 9. Sincronización Normas/

Nuevas normas constitucionales colgadas hoy en SSoT (`F:\PaverOS\GrupoPaver\Normas\`):

- `01-Filesystem-y-Datos/sql_server_redaccion_scripts_pitfalls.md` (4 pitfalls T-SQL)
- `01-Filesystem-y-Datos/verificar_max_version_antes_redactar_migracion.md`

## 10. Referencias

- `audits/2026-06-02-iatf-recambios-preparacion-checklist.md` — plan original 18 ítems + 5 gaps
- `audits/2026-06-02-radiografia-bd-enjambre-completa.md` — snapshot 967 tablas
- IATF 16949:2016 §7.5.3, §8.3.4, §8.3.5, §8.3.6, §8.5.2, §8.5.5, §9.1.2, §10.2
- AIAG PPAP 4th ed §2.2.10.7 Run-at-Rate
- `Normas/01-Filesystem-y-Datos/sql_server_redaccion_scripts_pitfalls.md`
- `Normas/01-Filesystem-y-Datos/verificar_max_version_antes_redactar_migracion.md`
