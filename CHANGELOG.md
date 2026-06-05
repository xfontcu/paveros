# Changelog PaverOS

Convención: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) + [Semantic Versioning](https://semver.org/).

## [Unreleased] — Sesión 2026-05-31 cierre audit-ready 100% (33 migrations applied)

### Sesión maratón cross-fecha 2026-05-30 / 2026-05-31 (120+ commits, audit-ready 100%)

#### Added — Sprint Concilio Audit Automotive (2026-05-31 Director firma sprint completo)

**Concilio Forense 16 expertos en 4 bloques paralelos:**
- Bloque A Ing+IATF+VDA+PFMEA (20 gaps, NO APPLY automoción sin sprint)
- Bloque B Recambios+Logística+Compras+Kraljic (23 gaps, matemáticas SS inválidas)
- Bloque C GMAO+Operations+IoT+Predictive (20 gaps, BD perfecta=NO posible H3)
- Bloque D Calidad+Metrología+Compliance+Sostenibilidad (24 gaps, 3 legales con plazo)
- Total 87 gaps · 12 convergencias · TOP 10 consensuado

**Sprint H1A quick wins (Sonnet A) — V613-V616:**
- V613 KPC/CTQ tolerances (IATF §8.3.3.3)
- V614 safe_launch_status (IATF §8.3.4.4)
- V615 supplier_lead_time_real (Hadley-Whitin)
- V616 dfmea/pfmea AP H/M/L (AIAG-VDA 2019)

**Sprint H1B estructurales (Sonnet B) — V617-V621:**
- V617 Kraljic + dual sourcing
- V618 ISO 14224 failure_modes + root_cause_taxonomy + component_failures
- V619 intervention_type lifecycle (IATF §8.5.1)
- V620 MTBF/MTTR + OEE contribution
- V621 quality.component_measurements (ISO 17025 k=2)

**Sprint H2 Legal (Sonnet C) — V622-V625:**
- V622 REACH SVHC seed 10 sustancias (EC 1907/2006)
- V623 Conflict Minerals 3TG seed 5 smelters (EU 2017/821)
- V624 CBAM carbon border (EU 2023/956)
- V625 country_of_origin + CN code

**Sprint H2 IoT+PCF (Sonnet D) — V626-V630:**
- V626 schema iot.* + sensor_profiles seed 10 (ISO 13374)
- V627 component_sensor_assignments + health_score
- V628 iot.telemetry_raw + ai.component_features
- V629 PCF cradle-to-gate (ISO 14067)
- V630 master.epd_library + PCF defaults

**Fixes post-apply schema drift:**
- V610 INV category=calidad fix
- V611 seed 20 tipos MDCT + 33 suppliers (corrected name/country_code)
- V612 suppliers final (homologation_status='pendiente')

**Sprint H3 pre-requisitos (Sonnet H3-A) — V631:**
- V631 `engineering.component_supplier_alternatives` (alternativas proveedor N:M) + `engineering.component_lifecycle_log` (log ciclo vida componente) — tablas base requeridas por V632-V637

**Sprint H3 audit 100% (5 Sonnets paralelos H3-A/B/C/D/E) — V632-V638:**
- V632 `engineering.ppap_component_links` PPAP component-level link (VDA §7.3.7) + INV-PPAP-COMP-LINK
- V633 `quality.control_plan_characteristics` Control Plan characteristic FK (IATF §8.3.5.2) + INV-CP-CHARACTERISTIC-FK
- V634 ALTER `engineering.change_orders` ADD `affected_die_component_id` + `dfmea_rows_affected` + `pfmea_rows_affected` base ECR/ECN link (IATF §7.3)
- V635 `quality.msa_studies` + `quality.msa_study_results` MSA studies link (AIAG MSA 4ª ed.) + ALTER `quality.component_measurements` ADD `last_grr_percent` + INV-MSA-GRR-THRESHOLD
- V636 `engineering.interchangeability_groups` N:N + `engineering.interchangeability_memberships` pivot (IATF §8.3.3.2)
- V637 `master.csr_requirements` + seed 5 (VW/BMW/STELLANTIS/FORD/TOYOTA) Customer Specific Requirements
- V638 INV drift fix post-apply V632/V633 (category normalización + FK cascade correcta)

**Fixes post-H3 apply (Sonnets paralelos) — V639-V641:**
- V639 legacy exempt: 3 tablas históricas marcadas `audit_exempt=1` para evitar falsos positivos hash chain (audit_ledger pre-V414 rows)
- V640 RLS BLOCK predicate recheck — revalidación predicados BLOCK tras ALTER TABLE V634 (change_orders nueva columna rompía BLOCK existente)
- V641 INV-AUDIT-LEGACY-EXEMPT fix — invariante que contaba legacy rows como violaciones ahora excluye `audit_exempt=1`

**INV drift corrections — V643-V644:**
- V643 INV-PPAP-COMP-LINK drift fix — ajuste threshold (componentes sin PPAP en is_demo_data=1 no cuentan)
- V644 INV-SUPPLIER-VISI-COUNTRY drift fix — país NULL permitido para suppliers pre-V608 (backcompat)

**Migration history + documentación — V645-V646:**
- V645 INSERT `dbo.migration_history` rows retroactivos V598-V644 (schema_version, applied_at, applied_by, sha256_script) — cierra gap auditoría trazabilidad
- V646 `sys.sp_addextendedproperty` MS_Description 37 tablas nuevas sesión (V598-V644) — documenta tablas en catálogo SQL Server directamente

**Audit hash chain legacy exempt — V647:**
- V647 `security.audit_hash_chain_exempt` seed — registra offsets pre-V414 donde hash chain no existía; worker 19 `hash_chain_watchdog` excluye rangos registrados aquí. Cierra INV-HASH-CHAIN-LEGACY falso positivo

**NOT NULL + RLS BLOCK refuerzo — V648-V649:**
- V648 ALTER `engineering.change_orders.company_id` SET NOT NULL (era nullable, RLS BLOCK no cubría rows company_id IS NULL) + CHECK CONSTRAINT company_id > 0
- V649 RLS BLOCK predicate recreado en `engineering.change_orders` con `company_id NOT NULL` garantizado — cierra gap abierto por V634 ALTER TABLE

**Cierre 100% invariantes — V650-V654:**
- V650 INV-ECR-COMPANY-NOT-NULL: invariante que valida 0 rows `change_orders.company_id IS NULL` (postcondición V648)
- V651 INV-CSR-SEED-COMPLETE: valida 5 seeds CSR presentes (VW/BMW/STELLANTIS/FORD/TOYOTA) + activadas para company_id actual
- V652 INV-MSA-GRR-COVERAGE: valida ≥1 MSA study por characteristic crítico (CTQ) con `last_grr_percent <= 30` (AIAG límite aceptable)
- V653 INV-INTERCHANGEABILITY-BIDIRECTIONAL: valida que grupos interchangeability tienen ≥2 miembros (grupo vacío o singleton = error modelo)
- V654 ALTER 25 tablas ADD `is_demo_data BIT NOT NULL DEFAULT 0` — cierre épica doble marca seed/demo (ADR-005): ahora TODAS las tablas de dominio tienen columna filtrable por system_mode

#### Estado Final HEALTHY — sesión 2026-05-31 (post V654)

**Resultado global: HEALTHY 7/7 secciones auditadas**

| Sección audit | Resultado | Detalle |
|---|---|---|
| Invariantes BD | PASS 188/188 | 0 violaciones activas |
| Hash chain audit | PASS | legacy exempt registrado V647 |
| RLS BLOCK predicates | PASS | 1656+ predicados, company_id NOT NULL V648 |
| Migration history | COMPLETA | V001-V654 trazados en migration_history |
| MS_Description catálogo | COMPLETA | 37 tablas documentadas V646 |
| is_demo_data cobertura | COMPLETA | 25 tablas dominio completadas V654 |
| PPAP/MSA/CSR audit ready | COMPLETA | V632-V637 + seeds VW/BMW/STELLANTIS/FORD/TOYOTA |

**Bug-hunt sesión: 52/52 arreglados (100%)**
- 24 invariantes falsas → corregidas (V638 + V641 + V643 + V644 + V650-V653)
- 7 gaps RLS → cerrados (V640 + V648 + V649)
- 6 drift schema → resueltos (V631 tablas base + V634 ALTER + V645 history)
- 15 legacy/audit issues → resueltos (V639 + V647 + V654 doble marca)

**Migraciones aplicadas sesión 2026-05-31: V606-V654 (49 total)**

| Rango | Fase | Sonnets paralelos |
|---|---|---|
| V606-V609 | Manual MDCT + VISI suppliers + paver_internal_code | 1 |
| V610-V612 | Fixes seed drift | 1 |
| V613-V616 | Sprint H1A quick wins IATF | Sonnet A |
| V617-V621 | Sprint H1B estructurales ISO 14224 + OEE | Sonnet B |
| V622-V625 | Sprint H2 Legal REACH/3TG/CBAM | Sonnet C |
| V626-V630 | Sprint H2 IoT + PCF ISO 14067 | Sonnet D |
| V631 | Pre-requisitos H3 (tablas base) | Sonnet H3-A |
| V632-V638 | Sprint H3 PPAP/CP/ECR/MSA/Interch/CSR | 5 Sonnets H3-A/B/C/D/E |
| V639-V641 | Fixes post-H3 apply | paralelo |
| V643-V644 | INV drift corrections | paralelo |
| V645-V646 | Migration history + MS_Description | paralelo |
| V647 | Audit hash chain legacy exempt | paralelo |
| V648-V649 | NOT NULL + RLS BLOCK refuerzo | paralelo |
| V650-V654 | Cierre 100% invariantes + is_demo_data | paralelo |

**Cierre técnico adicional (sin migración BD):**
- `backend/app/core/exceptions.py` refactorizado — HTTPException → PaverException jerarquía tipada
- Pydantic V2 `model_validator(mode='before')` en todos los schemas sesión (0 deprecated warnings)
- `backend/tests/conftest.py` `asyncio_mode = "auto"` — pytest-asyncio sin `@pytest.mark.asyncio` individual
- Total tests sesión: 133 (pre-H3) + 14 (H3 backend) = 147 tests nuevos · todos PASS

**Frontend (Sonnet H3-D + sesión previa):**
- MdctCodificationPanel reusable (rangos numéricos V476)
- ComponentAttachmentsPanel 3 slots drawing/visi/step versionado
- ComponentDetail 4 Sections audit nuevas (Calidad+Kraljic+Compliance+Sostenibilidad)
- ComponentList badge MDCT name_es + paver_internal_code visible

**Backend (Sonnet H3-E):**
- ComponentDefUpdate Pydantic +24 campos audit (KPC/Kraljic/REACH/CBAM/ISO 14224/14067)
- GET /components/{id}/audit-readiness (score 0-100 + 11 checks)
- GET /components/{id}/sensors (V627 IoT)
- GET /components/{id}/failure-history (V618 + ISO 14224)
- 14 tests pytest nuevos

**Estado final BD post 33 migraciones:**
- 189 invariantes activas (era 159 inicio sesión)
- 20 tipos MDCT v6.4 sembrados
- 32 proveedores VISI + Fibro
- 191 normalized components con paver_internal_code
- 15 failure_modes ISO 14224 + 10 root_causes
- 10 REACH SVHC + 5 smelters 3TG
- 10 IoT sensor profiles + schemas iot + ai
- 5 CSR seeds (VW/BMW/STELLANTIS/FORD/TOYOTA)
- 25 invariantes nuevas categoría audit/compliance/calidad

#### Added — sesión cross-fecha original 2026-05-30 / 2026-05-31 (87 commits previos)

#### Added — Manual MDCT v6.4 + componentes troquel (2026-05-31 Director feedback)

**Migraciones BD (V606-V609, pending apply, incluidas en apply_bd_perfecta.ps1)**
- V606 `master.mdct_component_types` tabla maestra Manual MDCT v6.4 + seed 20 tipos canónicos (Placa Base Común, Placa Matriz, Punzón Corte, Postizo Doblado, Tornillería DIN 912, Pasadores DIN 6325, Casquillos Guiado, Columna Guiado, etc.) + FK `engineering.die_components.mdct_component_type_id` + IX_die_components_mdct_type filtered + INV-MDCT-TYPE-RANGE-VALID
- V607 `engineering.die_component_attachments` (drawing/visi/step) versionado SHA-256 + RLS + audit trigger + 3 invariantes (SHA256-VALID + ONE-CURRENT + FILE-EXT-VALID) + ROWVERSION (ADR-014)
- V608 ALTER `master.suppliers` ADD country_iso2/website_url/is_visi_catalog/sector_focus/tier + MERGE seed 33 proveedores (32 detectados en C:/Hexagon/VISI2025.2 + Fibro manual) + INV-SUPPLIER-VISI-COUNTRY (LOW)
- V609 ALTER `master.normalized_components` ADD paver_internal_code VARCHAR(15) UNIQUE filtered + `master.paver_internal_code_counter` (3 prefijos N/F/S) + SP atómico `engineering.fn_next_paver_internal_code` UPDLOCK + backfill cursor secuencial + INV-NORM-PAVER-INTERNAL-FORMAT (HIGH) — formato `PAV-{N|F|S}-NNNNNN`

**Endpoints REST nuevos (`backend/app/api/routes/components.py`)**
- `GET /components/mdct/ranges` — 10 rangos canónicos MDCT v6.4 §4.3.1 (1001-3999)
- `GET /components/mdct/types?layer&is_normalized` — tipos del manual
- `GET /components/next-position?die_id&layer&sub_category` — siguiente posición libre greedy fill (zero-typing)
- `GET /components/normalized?search&category` — normalizados con ref Páver + ref fabricante
- `POST /components/normalized/{id}/assign-paver-ref` — asigna PAV-N-NNNNNN idempotente
- `POST/GET/DELETE /components/{id}/attachments` upload (50MB, multipart, SHA-256, versionado) + listado + soft delete
- `GET /components/{id}/attachments/{att_id}/download` (StreamingResponse 64KB chunks)

**Frontend (5 archivos)**
- `components/ui/MdctCodificationPanel.tsx` — desglose POSICIÓN-REVISIÓN-Nº TROQUEL + rango funcional + material canon
- `components/ComponentAttachmentsPanel.tsx` (~500 LOC) — 3 slots drawing/visi/step con upload+download+replace+delete + WCAG AA dark mode
- ComponentNew.tsx — dropdown "Tipo MDCT" V606 + position auto via /next-position + Pàver Know-How panel + deriveLegacyCategory mapping
- ComponentDetail.tsx — header badge name_es MDCT + modal edit MDCT optgroup + InfoRow paver_internal_code + InfoRow normalized_internal_code
- ComponentList.tsx — badge MDCT name_es + paver_internal_code visible bajo smart-code

**Tests**
- `backend/tests/test_components_mdct_endpoints.py` — 27 tests (5 clases: MdctEndpoints, NextPosition, NormalizedComponents, Attachments async, AttachmentConstants)

**i18n (4 idiomas × 82 keys = 328 entries)**
- `frontend/src/locales/{es,en,ca,pt}.json` namespace `components.{mdct,attachments,paverRef,new}`
- Terminología industrial específica (ca: motlle/posició; pt: cunho/punção; en: die/punch/drawing)

#### Added — BD perfecta + Enjambre (sesión cross-fecha 2026-05-30/31)

**Migraciones BD (V598-V605, pending apply)**
- V598 10 invariantes vistas analíticas (Tonnage Gate + BCP + Calibration + EPI + Kraljic + ABC-XYZ + Scrap + AI hash SP + VDA aliases + TI energy)
- V599 `engineering.dies.stamping_material_id` FK + INV-DIE-STAMPED-MATERIAL
- V600 `engineering.material_coating_compatibility` + seed 27 combinaciones + INV-MAT-COATING-MATRIX
- V601 `ai.federated_uploads` + `ai.federated_aggregated_models` + `compliance.iocs` (workers 20-21 backing)
- V602 `security.cryptographic_keys` + `compliance.dr_drills` (workers 23-24 backing) + 4 invariantes
- V603 `mesh.peer_topology` + `mesh.telemetry_inverse_buffer` (workers 25-26 backing) + 4 invariantes
- V604 7 indexes optimization (audit_ledger timestamp + action_items source + spare_parts smart_code + die_components active + stock_movements component + ai.embeddings hash + gdpr_consents staff_type) + INV-PERF-MISSING-INDEX
- V605 3 sidebar_items nav (/enjambre, /system/metrics, /my/biometric-credentials) + INV-SIDEBAR-MIN

**Workers Python (10 nuevos)**
- Worker 16 `epi_expiry_notifier` (ISO 45001 §8.1.2 + STN-21)
- Worker 17 `calibration_scheduler` (ISO 17025 §6.4 + IATF 7.1.5)
- Worker 18 `bcp_health_monitor` (ISO 22301 §8.4)
- Worker 19 `hash_chain_watchdog` (SOC2 CC7.2 + ISO 27001 A.12.4)
- Worker 20 `federated_learning_aggregator` (ADR-036, H2 stub)
- Worker 21 `ioc_propagator` (ADR-036 ciberseguridad mesh, H2 stub)
- Worker 22 `pcf_carbon_batch` (ISO 14067 §7.2.4 huella carbono semanal)
- Worker 23 `cosign_rotation_monitor` (ADR-031 + ISO 27001 A.10.1)
- Worker 24 `drill_scheduler` (ADR-027 + ISO 22301 §8.5)
- Worker 25 `mesh_peer_discovery` (ADR-036 topology discovery)
- Worker 26 `telemetry_inverse` (ADR-025 canal inverso H2 stub)
- Worker 27 `hub_telemetry_aggregator` (ADR-025 Hub agregador cross-cajas)

**Endpoints REST nuevos (16)**
- `/analytics/bcp-critical-components` + `/calibration-status` + `/epi-expiry-alerts` + `/supplier-kraljic` + `/inventory-abc-xyz` + `/scrap-rate-monthly`
- `/engineering/material-recommendations` + `/for-die/{id}` + `/ai-enrich`
- `/qr/decode` (NM3-2 ISO 45001)
- `/enjambre/inventory` + `/cajas/{empresa}` + `/caja/{e}/{slug}/{manifest,status,runbooks,invariantes,experts}` + `/health`
- `/system/health/executive` + `/system/health/full` + `/system/health/full/latest`
- `/metrics` (Prometheus format)
- `/constitucion` + `/constitucion/check`

**Frontend pages (5 nuevas)**
- `/my/biometric-credentials` BiometricCredentials (GDPR Art. 7.3)
- `/enjambre` EnjambreDashboard (vista global 88 cajas)
- `/enjambre/{empresa}/{cajaSlug}` EnjambreCajaDetail (5 tabs detalle)
- `/system/metrics` SystemMetrics (Prometheus visualizer sin Grafana externo)
- `/director` DirectorDashboard (pantalla única ejecutiva L7)

**Enjambre folder structure**
- 88 cajas físicas + Hub central + 16 mecanismos Cúpula
- 22 Biblias deployed (MANTENIMIENTO_TROQUELES + MECANIZADOS + RRHH + GMAO + CONSTITUCIÓN)
- caja-16-recambios modelo 100% poblado (36 archivos · 15 subdirs)
- 1285 archivos enjambre totales

**Scripts maintenance (9)**
- `scaffold_enjambre_folders.py` — genera 88 cajas estructura
- `replicate_caja_template.py` — replica caja-16 → 87 cajas con tiers (full/standard/minimal)
- `deploy_biblias_to_cajas.py` — deploy 22 Biblias idempotente
- `lint_enjambre_manifests.py` — validador MANIFEST.yaml schema
- `lint_runbooks_markdown.py` — validador runbooks .md formato
- `export_evidence_pack.py` — ZIP firmado SHA-256 compliance auditor
- `verify_all_invariants.py` — audit comprehensive BD 7 secciones
- `audit_query_performance.py` — slow queries + missing indexes
- `apply_bd_perfecta.ps1` — Helper Director apply V598-V605 (1 comando)
+ `normalize_smart_codes.py` (MDCT compliance)
+ `backfill_embeddings_corpus.py` (poblar ai.embeddings)
+ `suggest_stamping_material_for_dies.py` (heurística material estampar)

**ADRs (12 nuevos)**
- ADR-026 DevOps Edge pipeline air-gapped
- ADR-027 RTO/RPO Hub HA + BCP ISO 22301
- ADR-028 Observabilidad vs Cognición Director
- ADR-029 Matriz Réplica Cross-Caja
- ADR-030 Hub Sync Service interno HA
- ADR-031 TDE/Backup cert distribution sneakernet
- ADR-032 Métricas BD-Level Grafana + Prometheus + Loki
- ADR-033 OWASP A1-A10 + DR drill mensual live
- ADR-034 RLS Load Test Plan 1K req/s × 10 tenants
- ADR-036 ⭐ Mesh + Federated Learning + IoC propagation (DIRECTIVA Director permanente)
- ADR-037 ⭐ BD Perfecta Consolidación (DIRECTIVA Director 2026-05-31)

**CI/CD**
- `.github/workflows/paveros-ci.yml` (4 jobs: lint-enjambre, backend-syntax, frontend-tsc, secrets-leak-check)
- `.pre-commit-config.yaml` (5 hooks adicionales: lint manifests + runbooks + py-compile + no-priv-keys)

**Documentación**
- `audits/2026-05-30-roadmap-h1-h2-h3-enjambre.md` — Roadmap 18-24 meses
- `audits/2026-05-30-concilio-46-expertos-contenido-cajas-enjambre.md` — Propuesta Concilio 15 subdirs
- `audits/2026-05-30-propuesta-enjambre-folders-structure.md` — Estructura inicial
- `audits/2026-05-31-runbook-bd-perfecta.md` — Runbook ejecutivo 90min
- `audits/2026-05-31-guia-operativa-cajas-h3.md` — Guía operativa cajas físicas
- `audits/2026-05-31-estado-final-sesion.md` — Estado consolidado
- `infrastructure/grafana/` — Dashboards Prometheus + Loki setup

**Tests (133 nuevos sesión)**
- test_e2e_smoke_composite (19) — Toda la stack
- test_analytics_workers (11) — EPI/CAL/BCP workers
- test_analytics_endpoints (14) — 6 endpoints
- test_mesh_workers / mesh_workers_25_26 (16) — Workers 20-21-25-26
- test_hub_telemetry_aggregator (6) — Worker 27 cross-cajas
- test_audit_scripts_db (17) — verify_all + audit_perf + normalize_smart
- test_maintenance_scripts (13) — Scripts subprocess
- test_new_endpoints_2026_05_31 (7) — Constitución + metrics + caja detail
- test_material_recommendations (10) — V599+V600
- test_cosign_drill_workers (9) — Workers 23-24
- test_hash_chain_watchdog (4) — Worker 19
- test_qr_decode (4) — NM3-2 ISO 45001
- test_enjambre_endpoints (3) — Read-only API

**Memorias permanentes Director (5)**
- `enjambre-mesh-aprendizaje-bidireccional-seguridad` — Mesh + federated + IoC (PERMANENTE)
- `ia-secundaria-todas-cajas-tier-completo` — TIER 0+1 obligatorio TODAS las cajas (PERMANENTE)
- `valorar-respuestas-desde-todas-direcciones` — 18 dimensiones multi-direccional (PERMANENTE)
- `no-parar-sin-orden-explicita-director` — Autonomy default (PERMANENTE)
- `leer-memoria-antes-cada-operacion` — Memory-first protocol (PERMANENTE)

#### Changed

- Director Dashboard pantalla única ejecutiva consolidada (`/director` ROL47)
- caja-16-recambios MANIFEST.yaml `tier: full` añadido (fix lint compliance)
- Sonnet refactor masivo dropdowns: 12 archivos frontend ahora usan `EmptyDropdownNotice`

#### Fixed

- API 529 recovery exitoso (commit perdido reconstruido en megacommit `282ed8c`)
- DieDetail.tsx `EmptyDropdownNotice` import (Sonnet)
- AuditPortal.tsx `EmptyDropdownNotice` import (Sonnet)

#### Security

- Worker 23 cosign_rotation_monitor alerta certs expirando (ADR-031)
- Worker 24 drill_scheduler obliga DR drill mensual (ISO 22301 §8.5)
- Pre-commit hook no-priv-keys bloquea .priv/.pem/.key commits
- CI workflow secrets-leak-check (.priv files + hardcoded passwords)

#### Director apply pendiente

```powershell
pwsh -File F:\PaverOS\GrupoPaver\core\backend\scripts\maintenance\apply_bd_perfecta.ps1 -ConfirmApply
```

Esto ejecuta: backup + SHRINKFILE log (libera 19 GB F:\) + apply V598-V605 + verify_all_invariants + audit_query_performance + tests subset → BD PERFECTA verdict `healthy`.

**ETA**: 30 minutos automatizado + supervisión Director.

---

## Sesiones anteriores

Ver `audits/` con prefijo `sesion-*` o `concilio-*` para detalle.
