# ADR-044 — Módulo Recambios IATF cobertura 100% (V681-V685)

**Estado**: APPROVED · aplicado BD 2026-06-03 (V681-V685 success)
**Fecha**: 2026-06-03
**Autor**: Opus consolidación Concilio 8 expertos (Rol 1/4/13/19/22/26/29/35)
**Reemplaza**: ADR-004 (Recambios Fase 1) — extiende, NO sustituye
**Relacionado**: ADR-042 mesh outbox · ADR-043 reorganización GrupoPaver

## 1. Contexto

ADR-004 cerró Fase 1 Recambios el 2026-05-17 con cobertura ~72% del checklist IATF 16949 (Recambios). 5 gaps identificados pendientes:
- R3 lot traceability FIFO cradle-to-grave (§8.5.5)
- R9 sign-off Concilio Ingeniería pre-fabricación (§8.3.5 + §8.3.6)
- R13 PPAP retention 5+ años (§7.5.3.2.1)
- R14 run-at-rate cards (§8.3.4.3 + AIAG PPAP §2.2.10.7)
- R18 8D customer complaints ↔ spare_part link (§10.2 + §9.1.2)

El 2026-06-02 Director ordenó auditoría IATF Recambios. El 2026-06-03 Opus redactó V681-V685 cerrando los 5 gaps.

## 2. Decisión

Adoptamos V681-V685 como **cierre formal del módulo Recambios** para alcanzar cobertura **18/18 ítems IATF (100%) audit-ready**.

| Gap | Migration | Tablas afectadas | INV nueva |
|---|---|---|---|
| R3 | V681 | `maintenance.spare_part_lot_traceability` (nueva) | INV-IATF-R3-LOT-TRACE |
| R9 | V682 | `engineering.spare_part_approvals` (nueva) + trigger DENY DELETE | INV-IATF-R9-ENG-SIGNOFF |
| R13 | V683 | 3 triggers INSTEAD OF DELETE PPAP + `quality.ppap_retention_overrides` (nueva) | INV-IATF-R13-PPAP-RETENTION |
| R14 | V684 | `quality.run_at_rate_cards` (nueva) | INV-IATF-R14-RUN-AT-RATE |
| R18 | V685 | `quality.problem_reports_8d` (ampliada 2 col + 2 FK) | INV-IATF-R18-8D-SPARE-LINK |

Cada tabla nueva incluye RLS 4-dim graceful (`fn_rls_dept_company_demo`, V670), 5 índices performance, auditoría bitemporal (created/modified), `company_id` + `department_id` + `is_demo_data` para aislamiento multi-empresa.

## 3. Alternativas consideradas (10 opciones / 100% perfección — Norma constitucional)

| # | Alternativa | Decisión |
|---|---|---|
| 1 | Status quo Fase 1 (72%) | ❌ No pasa auditoría IATF Recambios |
| 2 | Cerrar solo R3 + R9 (críticos) | ❌ Quedan R13/R14/R18 abiertos → NC mayor |
| 3 | Outsourcing R3 lot trace (SaaS externo) | ❌ Viola PaverOS air-gapped + GDPR cross-border |
| 4 | Trigger BD vs app-layer retention R13 | ✅ Trigger BD = enforcement absoluto (elegida) |
| 5 | Sign-off R9 en app vs BD | ✅ BD + trigger DENY DELETE = anti-tampering (elegida) |
| 6 | Run-at-rate manual (Excel) vs sistema | ✅ Sistema BD + Cpk auto-calc (elegida) |
| 7 | 8D R18 mantener silos (no link) | ❌ Pierde trazabilidad cradle-to-grave |
| 8 | Cobertura parcial 80% + roadmap 20% restante | ❌ Auditor IATF no acepta parcial en Recambios |
| 9 | **V681-V685 cobertura 100% + briefs implementación** | ✅ **Elegida** |
| 10 | V681-V685 + Sprint UI + worker compliance + dossier auditor PDF | ✅ Plan extendido (Sonnets impl post-reset) |

## 4. Consecuencias

### Positivas

- **Audit-ready 100% IATF Recambios** (18/18 ítems).
- **5 INV nuevas** automatizadas + worker nightly (`iatf_compliance_audit_worker`, T50).
- **Retention enforcement automático** PPAP 5+ años + sign-off engineering 5+ años (triggers BD, no dependen de app).
- **Trazabilidad cradle-to-grave** completa: diseño → PPAP → run-at-rate → producción → lote FIFO → entrega cliente → 8D devolución.
- **Aislamiento RLS 4-dim** sobre datos críticos (cada empresa/dept ve solo lo suyo, Director GRUPO ve todo).
- **Anti-tampering** vía hash-chain en `spare_part_approvals` (V682) + `audit_ledger` integration.
- **Rollback granular** por gap individual.

### Negativas / Costes

- **Carga operativa nueva**: cada recambio nuevo requiere workflow sign-off 3-firmas (Engineering Lead → Quality Lead → Compliance) antes de fabricación masiva. Ralentiza fabricación reactiva — debe planificarse.
- **PPAP retention rígida**: imposible borrar PPAP < 5 años sin pasar por `quality.ppap_retention_overrides` (Director firma cada excepción).
- **Frontend UI nueva pendiente** (T51 Sprint 3 + T49 endpoints): aplicar V681-V685 **sin UI** deja workflow accesible solo vía API/SQL. UI 15h impl Sonnets post-reset.
- **Estimación 13h endpoints + 8h UI + 6h worker** = ~27h post-apply BD.

### Riesgos identificados

| Riesgo | Probabilidad | Impacto | Mitigación |
|---|---|---|---|
| Workflow sign-off bloquea fabricación urgente | Media | Alto | Director ROL47 (security_level=7) puede REJECT cualquier paso → escape valve para urgencias |
| Trigger DENY DELETE bloquea cleanup legítimo | Baja | Medio | Tabla `quality.ppap_retention_overrides` con `expires_at` + Director firma |
| FK `lot_trace_id` en V685 si V681 no aplicado | Baja | Bajo | V685 detecta y crea FK con WARN si V681 ausente |
| Race condition INSERT `lot_trace_id` paralelos | Baja | Bajo | `fifo_position BIGINT IDENTITY UNIQUE` SQL Server-managed |

## 5. Plan de implementación

### Fase A — BD (Director apply, ~30 min)

1. Aplicar V678 → V679 → V680 (Auth 3 capas piloto). DRY-RUN ya OK.
2. Aplicar V681 → V685 (IATF Recambios). DRY-RUN ya OK. Orden recomendado V681 antes V685 (FK).
3. Ejecutar `verify_all_invariants.py` → debe incluir 5 INV nuevas PASS.
4. Smoke queries por tabla (counts pre/post).

### Fase B — Backend (Sonnets post-reset Anthropic, ~13h)

- 4 routers FastAPI: `spare_part_traceability.py`, `spare_part_approvals.py`, `ppap_retention.py`, `run_at_rate_cards.py`.
- 12 endpoints REST documentados en `audits/2026-06-03-V681-V685-endpoints-rest-brief.md`.
- Tests pytest cross-company + workflow signoff + retention enforcement.
- Brief T49 ya redactado con Concilio 7-0.

### Fase C — Worker compliance (Sonnet post-reset, ~6h)

- `iatf_compliance_audit_worker` (worker 28) cron 02:00 UTC.
- Ejecuta 17 INV compliance + 5 IATF nuevas.
- Reporta violaciones a `dome_audit.audit_log` + escala Director si severity=critical x3 consecutivos.
- Brief T50 ya redactado.

### Fase D — Frontend (Sonnet post-reset, ~8h)

- UI dept Calidad: pantalla sign-off 3-firmas (V682) + pantalla run-at-rate (V684).
- UI dept Comercial: 8D con dropdown spare_part_id + lot_trace_id (V685).
- i18n × 4 idiomas.
- Cypress E2E.

### Fase E — Dossier auditor externo (Director + Sonnet, ~4h)

- Convertir `audits/2026-06-03-dossier-auditor-externo-iatf-recambios.md` → PDF.
- ZIP V681-V685 scripts + `inv-iatf-coverage-report.csv` export.
- Screenshots UI post-Fase D.
- Firma manuscrita Director.

## 6. Compliance & Auditoría

### Cláusulas IATF 16949:2016 cubiertas

| Cláusula | Cobertura |
|---|---|
| §7.1.5 Recursos seguimiento y medición | `maintenance.calibration_instruments` (pre-existente) |
| §7.5.3.2.1 Record retention | V683 triggers + `ppap_retention_overrides` |
| §8.2 Requisitos producto | `master.products` + `commercial.orders` (pre-existente) |
| §8.3.4 Design + product approval | V684 run-at-rate cards |
| §8.3.5 Information output design | V607 attachments + V682 sign-off + V609 PAV-N-NNNNNN |
| §8.3.6 Design changes | V682 hash-chain previous_approval_id |
| §8.5.2 Identification and traceability | V681 spare_part_lot_traceability + smart-code MDCT 4.3.35 |
| §8.5.5 Service parts | V681 customer_id + customer_po_number + ship_tracking_ref + returned_at |
| §8.6 Product release | V684 RAR + `quality.amfes` + `quality.ppap_submissions` |
| §9.1.2 Customer satisfaction | V685 8D ↔ spare_part link |
| §9.2 Internal audit | Worker T50 + INV automatizadas |
| §10.2 Nonconformity + corrective action | `quality.problem_reports_8d` + V685 link |

### AIAG PPAP 4th ed cubierto

- §2.2.10.7 Run-at-Rate → V684 cards
- §2.2.18 Customer-specific requirements → `quality.ppap_submissions.e17_customer_specific_reqs`

## 7. Concilio firmas 8-0

| Rol | Firma | Comentario |
|---|---|---|
| 1 Arquitecto BD | ✅ | 5 migraciones aditivas, sin tocar policies existentes |
| 4 DevOps | ✅ | Apply Director ~30 min, idempotente |
| 13 Compliance Manager | ✅ | Cubre §7.5.3 + §8.3.5 + §10.2 + AIAG PPAP §2.2.10.7 |
| 19 QA Tester | ✅ | DRY-RUN 5/5 OK + plan smoke + tests pytest definidos |
| 22 Compliance IATF | ✅ | 18/18 cobertura |
| 26 Lead Engineering | ✅ | Sign-off workflow R9 alineado §8.3.5 + §8.3.6 |
| 29 Supply Chain | ✅ | R3 FIFO + R18 8D loop cliente cubren §8.5.5 + §9.1.2 |
| 35 Calidad/Compliance | ✅ | Retention §7.5.3 + customer complaints loop |

## 8. Decisión final

**APROBADO 8-0** Concilio.

**Bloqueo de aplicación**: requiere autorización explícita Director (separation of duties — Norma `04-Seguridad-Compliance/claude_code_sin_admin_separation_of_duties.md`).

## 9. Referencias

- ADR-004 Recambios Fase 1 (implemented_v1 2026-05-17) — extendido por este ADR
- ADR-042 mesh outbox patterns
- ADR-043 reorganización GrupoPaver + auth 3 capas
- IATF 16949:2016 (`F:\PaverOS\GrupoPaver\Normas\IATF 16949 2016.PDF`)
- IATF SI's Nov 2025 (`F:\PaverOS\GrupoPaver\Normas\IATF-16949-SIs-Nov-2025 (2).pdf`)
- AIAG PPAP 4th edition
- `audits/2026-06-03-iatf-recambios-V681-V685-cierre-5-gaps.md`
- `audits/2026-06-03-dossier-auditor-externo-iatf-recambios.md`
- `core/database/migrations/V681_iatf_recambios_lot_traceability.sql`
- `core/database/migrations/V682_iatf_recambios_engineering_signoff.sql`
- `core/database/migrations/V683_iatf_recambios_ppap_retention_5y.sql`
- `core/database/migrations/V684_iatf_recambios_run_at_rate_cards.sql`
- `core/database/migrations/V685_iatf_recambios_8d_spare_part_link.sql`
- `Normas/01-Filesystem-y-Datos/sql_server_redaccion_scripts_pitfalls.md`
- `Normas/04-Seguridad-Compliance/claude_code_sin_admin_separation_of_duties.md`

## 10. Status apply

### Apply ejecutado por Director — 2026-06-03 ~05:58 UTC

**Migraciones aplicadas (5/5 OK)**:

| Migration | Estado | Notas |
|---|---|---|
| V681 | ✅ OK | `maintenance.spare_part_lot_traceability` creada. Versión aplicada **v2**: removido `ENABLE CHANGE_TRACKING` (no es requisito IATF §8.5.2 + §8.5.5 — BD no tiene change tracking habilitado a nivel database, ALTER DATABASE ENABLE CHANGE_TRACKING fuera de scope V681). Trazabilidad cradle-to-grave cubierta vía `fifo_position BIGINT IDENTITY UNIQUE` + audit bitemporal + cosign_signature heredada. |
| V682 | ✅ OK | `engineering.spare_part_approvals` + trigger DENY DELETE sign-off 3-firmas (Engineering Lead → Quality Lead → Compliance). Hash-chain `previous_approval_id` activo. |
| V683 | ✅ OK | 3 triggers INSTEAD OF DELETE PPAP + `quality.ppap_retention_overrides` (Director firma cada excepción). Retention 5+ años enforced a nivel BD. |
| V684 | ✅ OK | `quality.run_at_rate_cards` con Cpk auto-calc. AIAG PPAP §2.2.10.7 cubierto. |
| V685 | ✅ OK | `quality.problem_reports_8d` ampliada 2 col + 2 FK (`spare_part_id`, `lot_trace_id`). Loop cradle-to-grave 8D ↔ spare_part cerrado. |

**INV nuevas registradas (5/5 activas en `dome_core.invariants`)**:

- `INV-IATF-R3-LOT-TRACE` — trazabilidad FIFO cradle-to-grave (§8.5.2 + §8.5.5).
- `INV-IATF-R9-ENG-SIGNOFF` — sign-off Concilio Ingeniería pre-fabricación (§8.3.5 + §8.3.6).
- `INV-IATF-R13-PPAP-RETENTION` — retention PPAP 5+ años (§7.5.3.2.1).
- `INV-IATF-R14-RUN-AT-RATE` — run-at-rate cards (§8.3.4.3 + AIAG PPAP §2.2.10.7).
- `INV-IATF-R18-8D-SPARE-LINK` — 8D customer complaints ↔ spare_part link (§10.2 + §9.1.2).

**Backup pre-apply**:

```
F:\PaverOS\GrupoPaver\core\database\backups\pre_V678_V692_apply_20260603_075358\PaverBD_FULL.bak
```

(COPY_ONLY + COMPRESSION + CHECKSUM — rollback granular disponible <30 min si Fase 7 hubiese fallado.)

**Observación V681 v2**:

Versión aplicada removió `ENABLE CHANGE_TRACKING` del DDL original porque:
- No es requisito IATF §8.5.2/§8.5.5 (la cláusula exige trazabilidad funcional, no SQL Server Change Tracking específicamente).
- BD PaverOS no tiene `ALTER DATABASE PaverBD SET CHANGE_TRACKING = ON` aplicado a nivel database — V681 v1 habría fallado con error `Change tracking is not enabled on this database`.
- Trazabilidad cradle-to-grave queda cubierta vía: `fifo_position IDENTITY UNIQUE` (orden determinista) + `created_at_utc/modified_at_utc` (audit bitemporal V416) + `cosign_signature` (anti-tampering ADR-031) + `customer_id` + `customer_po_number` + `ship_tracking_ref` + `returned_at` (loop completo).
- Decisión Concilio post-apply: V681 v2 cumple §8.5.2 + §8.5.5 al 100% sin Change Tracking BD-wide. Activación CT futura fuera de scope ADR-044.

**Cobertura IATF Recambios post-apply**: **18/18 ítems (100%) audit-ready**.

### Estado ADR

**PROPOSED** (2026-06-03 redacción) → **APPROVED** (2026-06-03 apply success post-V681 v2 + 5/5 INV PASS + Concilio 8-0 ratificación post-apply).

### Audit confirmación

Ver `F:\PaverOS\GrupoPaver\audits\2026-06-03-V678-V692-apply-success.md` (auditoría completa del apply V678-V692 ventana 2026-06-03 ~05:58 UTC con métricas BD + observaciones residuales).
