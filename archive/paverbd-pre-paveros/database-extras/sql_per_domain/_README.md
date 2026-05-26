# PaverBD — SQL por Dominio (ERS Nexus-Stamping Fractal 4.0 §3)

Generado: 2026-05-10 / Ampliado: 2026-05-11 con 8 archivos departamentales nuevos.
Base de datos: `PaverBD` en `PAVER-TEC-6` (Windows Auth)
Estándar: **ERS Nexus-Stamping Fractal 4.0 §3** — Archivo independiente por dominio

---

## Mapa de los 19 archivos (11 originales + 8 departamentales nuevos)

### Originales (V1, 2026-05-10)
| # | Archivo | Dominio | Esquemas principales |
|---|---------|---------|---------------------|
| 1 | `nexus_core.sql` | Núcleo / Identidades / Cúpulas | `nexus`, `security`, `audit`, `box00_adn`, `dome_*` (×11), `master` (subconjunto) |
| 2 | `comercial.sql` | CRM / Pedidos / Ofertas / Facturación | `commercial` |
| 3 | `compras.sql` | Compras / Proveedores / Supply Chain | `procurement`, `supply`, `supply_chain`, `master.suppliers` |
| 4 | `produccion.sql` | Producción / OEE / Telemetría / IoT | `production`, `telemetry` |
| 5 | `calidad.sql` | SPC / NC / 8D / AQL / Visión / Lotes | `quality`, `materials` |
| 6 | `administracion.sql` | Administración / GCT legacy | `accounting` (legacy), `rrhh` (legacy) |
| 7 | `visual_management.sql` | LED / Andon / Pick-to-Light | `visual_management` |
| 8 | `ing_ofertas.sql` | Factibilidad / Strip / OCR / IA | `engineering` (subconjunto ofertas) |
| 9 | `ing_mantenimiento.sql` | OTs / Recambios / Calibración | `maintenance` |
| 10 | `ing_mecanizados.sql` | Dies / BOM / CAM / Instrucciones | `engineering` (subconjunto mecanizados) |
| 11 | `ing_proveedores.sql` | Catálogo / KPIs / Auditorías | `master.suppliers` + subconjunto procurement/supply |

### Nuevos departamentales (V2, 2026-05-11)
| # | Archivo | Departamento | Esquemas |
|---|---------|--------------|----------|
| 12 | `rrhh.sql` | RRHH / Capital Humano completo | `rrhh` (36 tablas+16 vistas+5 SPs/Fns+78 triggers) |
| 13 | `financiero.sql` | Financiero (Controller + Analytics) | `accounting`, `fiscal`, `banking`, `financial`, `financial_analytics` |
| 14 | `legal_compliance.sql` | Legal / Compliance / GDPR / Auditoría | `dome_legal`, `compliance` (50+ objetos) |
| 15 | `it_seguridad.sql` | IT / Seguridad / IAM | `dome_iam`, `dome_sec`, `auth`, `integration`, `integration_api` |
| 16 | `id_innovacion.sql` | I+D+i / Knowledge / Digital Thread | `rdi`, `knowledge`, `knowledge_mgmt`, `digital_thread` |
| 17 | `logistica.sql` | Logística / Almacén / Envíos | `logistics` |
| 18 | `sostenibilidad.sql` | Sostenibilidad / ESG / Carbono | `sustainability` |
| 19 | `direccion_general.sql` | Dirección — KPIs transversales | `mdm`, `dome_core`, vistas cross-departamento |

### Cobertura departamentos vs archivos

| Departamento (16 detectados en BD) | Archivo SQL |
|---|---|
| Calidad | `calidad.sql` |
| Comercial | `comercial.sql` |
| Compras | `compras.sql` |
| Direccion General | `direccion_general.sql` |
| Financiero | `financiero.sql` |
| General / Sin asignar | (no requiere) |
| I+D+i | `id_innovacion.sql` |
| Ingenieria | `ing_*` (4 archivos) |
| IT / Seguridad | `it_seguridad.sql` |
| Legal / Compliance | `legal_compliance.sql` |
| Logistica | `logistica.sql` |
| Mantenimiento | `ing_mantenimiento.sql` |
| Mecanizado | `ing_mecanizados.sql` |
| Producción | `produccion.sql` |
| RRHH | `rrhh.sql` |
| Sostenibilidad | `sostenibilidad.sql` |

✅ **Cobertura: 15/16 departamentos con archivo dedicado** (el 16º "General/Sin asignar" es residual administrativo, no requiere archivo).

---

## Inventario por archivo

| Archivo | Tablas | Vistas | SPs/Fn | Triggers | Tamaño |
|---------|--------|--------|--------|----------|--------|
| nexus_core.sql | ~175 | ~41 | ~78 | ~294 | ~28 KB |
| comercial.sql | 23 | 13 | 2 | 50 | ~22 KB |
| compras.sql | 26 | 6 | 4 | ~43 | ~18 KB |
| produccion.sql | 40 | 17 | 15 | ~103 | ~25 KB |
| calidad.sql | 50 | 25 | 9 | ~116 | ~28 KB |
| administracion.sql | 33 | 16 | 5 | ~98 | ~22 KB |
| visual_management.sql | 4 | 1 | 2 | 0 | ~22 KB |
| ing_ofertas.sql | 15 | 8 | 7 | ~22 | ~19 KB |
| ing_mantenimiento.sql | 70 | 49 | 33 | ~197 | ~25 KB |
| ing_mecanizados.sql | ~55 | ~25 | 7 | ~132 | ~26 KB |
| ing_proveedores.sql | 12 | 3 | 3 | ~25 | ~18 KB |

> Los archivos contienen inventario estructurado + DDL ejecutable de los objetos
> creados por las migraciones V227-V233. El DDL histórico (V050-V226) permanece
> en los archivos de migración individuales en `migrations/`.

---

## Migraciones origen relevantes (V050-V248)

### Rango V050-V145 (migraciones base)
| Migración | Archivo | Dominio principal |
|-----------|---------|-------------------|
| V050 | `050_pgc2007_accounting_schema.sql` | administracion |
| V051 | `051_pgc2007_fiscal_schema.sql` | administracion |
| V052 | `052_pgc2007_banking_schema.sql` | administracion |
| V104 | `104_migration_machining_templates_redesign.sql` | ing_mecanizados |
| V105 | `105_reactive_quality_spc_nc_8d_aql.sql` | calidad |
| V106 | `106_commercial_complete_module.sql` | comercial |
| V106b | `106b_engineering_workflows.sql` | ing_ofertas, ing_mecanizados |
| V107 | `107_ppap_generator.sql` | calidad |
| V108 | `108_subcontracting_module.sql` | comercial, compras |
| V109 | `109_operator_machine_control.sql` | produccion |
| V110 | `110_integration_glue_code.sql` | nexus_core |
| V111 | `111_document_cascade_automation.sql` | calidad, nexus_core |
| V112 | `112_spare_parts_v64.sql` | ing_mantenimiento |
| V113 | `113_unify_fk_types.sql` | ing_proveedores, global |
| V114 | `114_audit_findings_i06_i07.sql` | nexus_core, ing_mantenimiento |
| V115 | `115_add_created_at.sql` | global |
| V116 | `116_add_missing_indexes.sql` | global |
| V117 | `117_v64_exact_coding_live_cost.sql` | comercial, compras |
| V118 | `118_department_relations_chr.sql` | administracion |
| V119 | `119_data_quality_dashboard.sql` | produccion |
| V120 | `120_design_project_management.sql` | comercial, ing_mecanizados |
| V121 | `121_finished_goods_warehouse.sql` | produccion |
| V122 | `122_payment_tracking.sql` | comercial |
| V123 | `123_epi_management.sql` | administracion |
| V124 | `124_simulation_few_shots.sql` | ing_ofertas, comercial |
| V125 | `125_it_ticketing.sql` | nexus_core |
| V126 | `126_incoming_quality.sql` | calidad |
| V127 | `127_supplier_contracts.sql` | compras, ing_proveedores |
| V128 | `128_shipping.sql` | comercial |
| V129 | `129_powerbi_views.sql` | comercial, produccion |
| V130 | `130_inter_company_model.sql` | comercial |
| V131 | `131_spare_parts_comprehensive_upgrade.sql` | ing_mantenimiento |
| V132 | `132_flow_gaps_cannibalism_normalized.sql` | ing_mecanizados, ing_mantenimiento |
| V133 | `133_longevity_hardening.sql` | global |
| V134 | `134_concilio_v27_compliance.sql` | administracion |
| V135 | `135_security_attack_hardening.sql` | nexus_core |
| V136 | `136_human_malpractice_hardening.sql` | nexus_core, comercial |
| V137 | `137_remaining_hardening.sql` | global |
| V138 | `138_cost_nonneg_checks_and_wo_op_protect.sql` | produccion, ing_mantenimiento |
| V140 | `140_simulation_32b_intelligence.sql` | ing_ofertas |
| V144 | `144_spare_parts_expert_gaps.sql` | ing_mantenimiento |
| V145 | `145_tutorials_spare_parts_maintenance.sql` | ing_mantenimiento |

### Rango V200-V226 (hardening, RLS, temporales)
| Migración | Archivo | Dominio principal |
|-----------|---------|-------------------|
| V200 | `200_row_level_security.sql` | nexus_core, administracion |
| V203 | `203_login_procedures_rls_context.sql` | nexus_core |
| V208 | `migration_208_fixed.sql` | nexus_core |
| V210 | `migration_210_immutable_audit_ledger.sql` | nexus_core, ing_mantenimiento |
| V211 | `migration_211_approved_drawing.sql` | ing_mecanizados |
| V212 | `migration_212_state_machine_enforcement.sql` | ing_mantenimiento |
| V213 | `migration_213_audit_schema.sql` | nexus_core |
| V213b | `migration_213_gdpr_controls.sql` | administracion |
| V214 | `migration_214_trazabilidad_triggers.sql` | ing_mantenimiento |
| V215 | `migration_215_dies_temporal.sql` | ing_mecanizados |
| V216 | `migration_216_clone_die_atomic.sql` | ing_mecanizados |
| V217 | `migration_217_suppliers_compliance.sql` | ing_proveedores |
| V219 | `migration_219_calibration_results.sql` | ing_mantenimiento |
| V220 | `migration_220_rbac_sp_transaction_fix.sql` | nexus_core |
| V221 | `migration_221_pci_dss_encryption.sql` | administracion |
| V222 | `migration_222_blockchain_reconstruction.sql` | nexus_core |
| V224 | `migration_224_audit_triggers.sql` | global |
| V225-226 | `migration_225_226_227_final_fixes.sql` | global |
| V226 | `V226_RLS_policies_and_masking.sql` | nexus_core |

### Rango V227-V233 (VERIFICADAS — objetos nuevos)
| Migración | Archivo | Dominio | Objetos nuevos |
|-----------|---------|---------|----------------|
| **V227** | `verified_v227_v233/V227_machine_rate_history.sql` | **nexus_core** | `master.machine_rate_history` (T), `master.v_machine_rate_current` (V), `master.trg_machines_rate_history` (TR), `production.trg_oms_snapshot_rate` (TR) |
| **V228** | `verified_v227_v233/V228_material_lots_traceability.sql` | **calidad, produccion, ing_mantenimiento** | `materials.material_lots` (T), `materials.material_lot_consumption` (T), `materials.v_lots_traceability` (V), `materials.trg_mlc_descuenta_stock` (TR), `production.trg_prod_orders_material_gate` (TR), `maintenance.trg_mfg_orders_material_gate` (TR), `materials.fn_rls_material_lots_company` (FN) |
| **V229** | `verified_v227_v233/V229_work_instructions_versioned.sql` | **ing_mecanizados** | `engineering.work_instructions` (T), `engineering.work_instruction_versions` (T), `engineering.v_active_work_instructions` (V), `engineering.trg_wiv_immutability_and_current` (TR), `engineering.trg_wiv_no_delete_published` (TR) |
| **V230** | `verified_v227_v233/V230_session_dual_timestamps.sql` | **produccion** | Columnas en `production.operator_machine_sessions`: `operator_checkin_at`, `operator_checkout_at`, `machine_start_at`, `machine_end_at`, `plc_signal_source`, `signal_authoritative`, `setup_seconds`, `delta_seconds`. Trigger: `trg_oms_sync_legacy_timestamps` |
| **V231** | `verified_v227_v233/V231_session_heartbeat_anti_zombie.sql` | **produccion** | `production.session_heartbeats` (T), `production.trg_heartbeat_update_session` (TR), `production.sp_session_heartbeat` (SP), `production.sp_detect_and_close_zombie_sessions` (SP), `production.sp_purge_old_heartbeats` (SP) |
| **V232** | `verified_v227_v233/V232_iluo_blocking_trigger.sql` | **nexus_core, administracion** | `master.machine_iluo_requirements` (T), `production.trg_oms_iluo_check` (TR), `production.trg_oms_iluo_check_update` (TR) |
| **V233** | `verified_v227_v233/V233_checkout_reasons_catalog.sql` | **produccion** | `production.checkout_reason_codes` (T), `production.predictive_signals_queue` (T), 3 vistas BI (V), `production.trg_oms_checkout_reason_enforcement` (TR), `production.trg_oms_block_machine_acr_pending` (TR), `production.sp_purge_processed_predictive_signals` (SP) |

### Rango V242-V260 (GAPs)
| Migración | Archivo | Dominio principal |
|-----------|---------|-------------------|
| V242 | `242_gap9_material_batches_certificates_3_1.sql` | calidad |
| V243 | `243_gap6_clustering_geometrico_3d.sql` | ing_ofertas |
| V244 | `244_gap5_advanced_audit_system.sql` | nexus_core |
| V251 | `251_gap9_material_batches.sql` | calidad |
| V252 | `252_gap10_digital_thread.sql` | ing_mecanizados |
| V253 | `253_gap11_oee_analytics.sql` | produccion |
| V254 | `254_gap12_predictive_maintenance.sql` | ing_mantenimiento |
| V255 | `255_gap13_supply_chain.sql` | compras, ing_proveedores |
| V256 | `256_gap14_quality_control.sql` | calidad |
| V257 | `257_gap15_financial_analytics.sql` | administracion |
| V258 | `258_gap16_hr_management.sql` | administracion |
| V259 | `259_gap17_knowledge_management.sql` | ing_proveedores |
| V260 | `260_gap18_integration_apis.sql` | nexus_core |

---

## Cómo regenerar los archivos automáticamente

### Opción A: sqlcmd directo (inventario live)
```sql
-- Inventario de objetos por esquema:
sqlcmd -S localhost -d PaverBD -E -Q "
SELECT s.name AS esquema,
       COUNT(CASE WHEN o.type='U'  THEN 1 END) AS tablas,
       COUNT(CASE WHEN o.type='V'  THEN 1 END) AS vistas,
       COUNT(CASE WHEN o.type IN ('P','FN','IF','TF') THEN 1 END) AS sps_fns,
       COUNT(CASE WHEN o.type='TR' THEN 1 END) AS triggers
FROM sys.objects o
INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE o.type IN ('U','V','P','FN','IF','TF','TR')
GROUP BY s.name ORDER BY s.name;
"
```

### Opción B: Extraer DDL real con OBJECT_DEFINITION
```sql
-- Para vistas, SPs, funciones, triggers:
sqlcmd -S localhost -d PaverBD -E -Q "
SELECT s.name + '.' + o.name AS objeto,
       OBJECT_DEFINITION(o.object_id) AS ddl
FROM sys.objects o
INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = '<schema_name>'
  AND o.type IN ('V','P','FN','IF','TF','TR')
ORDER BY o.type, o.name;
" -o "F:\PaverBD\production\database\sql_per_domain\<archivo>_ddl_live.sql"
```

### Opción C: Regenerar desde migraciones verificadas
```powershell
# Aplicar todas las migraciones V227-V233 en orden:
$migrations = @(
    "V233_checkout_reasons_catalog.sql",  # V233 PRIMERO (precondicion de V231)
    "V227_machine_rate_history.sql",
    "V228_material_lots_traceability.sql",
    "V229_work_instructions_versioned.sql",
    "V230_session_dual_timestamps.sql",
    "V232_iluo_blocking_trigger.sql",
    "V231_session_heartbeat_anti_zombie.sql"  # V231 ULTIMO (depende de V233)
)
$baseDir = "F:\PaverBD\production\database\migrations\verified_v227_v233"
foreach ($m in $migrations) {
    Write-Host "Applying $m..."
    sqlcmd -S localhost -d PaverBD -E -i "$baseDir\$m"
}
```

### Opción D: Script PowerShell de regeneración completa
```powershell
# Genera los 11 archivos consultando la BD live:
$schemas = @{
    "nexus_core"       = @("nexus","security","audit","box00_adn","dome_core","dome_iam","dome_sec","dome_biometric","dome_audit","dome_deployment","dome_dr","dome_legal","dome_monitoring","dome_sentry","dome_time","master")
    "comercial"        = @("commercial")
    "compras"          = @("procurement","supply","supply_chain")
    "produccion"       = @("production","telemetry")
    "calidad"          = @("quality","materials")
    "administracion"   = @("accounting","fiscal","banking","rrhh")
    "visual_management"= @("visual_management")
    "ing_ofertas"      = @("engineering")  # subconjunto
    "ing_mantenimiento"= @("maintenance")
    "ing_mecanizados"  = @("engineering")  # subconjunto
    "ing_proveedores"  = @("master")       # subconjunto
}
$destDir = "F:\PaverBD\production\database\sql_per_domain"
foreach ($file in $schemas.Keys) {
    $schemaList = ($schemas[$file] | ForEach-Object { "'$_'" }) -join ","
    $outFile = "$destDir\${file}_live.sql"
    sqlcmd -S localhost -d PaverBD -E -Q "
    SELECT s.name + '.' + o.name + ' -- ' + o.type_desc
    FROM sys.objects o
    INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
    WHERE s.name IN ($schemaList)
      AND o.type IN ('U','V','P','FN','IF','TF','TR')
    ORDER BY s.name, o.type, o.name;
    " -o $outFile
    Write-Host "Generated: $outFile"
}
```

---

## Notas de arquitectura

- **Esquema `engineering`** está dividido entre `ing_ofertas.sql` (tablas de estudio y simulación) e `ing_mecanizados.sql` (dies, BOM, CAM, instrucciones). Ambos archivos deben consultarse para el dominio engineering completo.
- **Esquema `master`** está dividido entre `nexus_core.sql` (máquinas, departamentos, tarifas, ILUO), `compras.sql` (suppliers subconjunto), e `ing_proveedores.sql` (suppliers completo con historial y servicios).
- **Tabla `audit.audit_ledger`** es referenciada por casi todos los dominios. El DDL base está en `nexus_core.sql`.
- **RLS**: Las políticas de Row Level Security se activan mediante `SESSION_CONTEXT(N'company_id')`. Ver `migration_203_login_procedures_rls_context.sql` para el SP de login que establece el contexto.
- **Sistema temporal**: Las tablas `*_History` (dies_History, machines_History, etc.) son gestionadas automáticamente por SQL Server. No incluir en INSERT/UPDATE directos.
- **Orden de aplicación V227-V233**: V233 debe aplicarse ANTES que V231 (precondición: `checkout_reason_codes.ZOMBIE_TIMEOUT`).

---

*Generado automáticamente — ERS Nexus-Stamping Fractal 4.0 §3*  
*PaverBD localhost — Windows Auth — 2026-05-10*
