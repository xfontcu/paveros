# Migrations INDEX — PaverBD

**Generado:** 2026-05-25
**Fuente:** `dbo.migration_history` (success=1 only)
**Total aplicadas:** 216
**Rango:** 93 → 467

Este INDEX implementa **FASE 0 del dictamen experto Concilio mega-BD** (udits/2026-05-24_forense_mitocondrial/dictamen_arquitectura_por_archivo.md). Objetivo: navegación humana + scope per dominio sin tocar BD ni migrations físicas.

**Política**:
- Migraciones V### son la **única fuente de cambio aplicado**.
- Subcarpetas zombie movidas a rchive/ (6 carpetas V227-V233 históricas).
- `modules/` declarativo (FASE 1) se generará automáticamente desde la BD en próximo sprint.

---

## Por scope (clasificación heurística por nombre)

### unclassified — 86 migraciones

| Version | Script | Fecha |
|---|---|---|
| 117 | 117_v64_exact_coding_live_cost | 2026-03-27 |
| 135 | 135_security_attack_hardening | 2026-03-28 |
| 136 | 136_human_malpractice_hardening.sql | 2026-03-28 |
| 138 | 138_cost_nonneg_checks_and_wo_op_protect.sql | 2026-03-28 |
| 150 | 150_5s_automation_engine.sql | 2026-03-31 |
| 152 | 152_calculation_engines.sql | 2026-03-31 |
| 156 | 156_migration_fk_orphan_tables.sql | 2026-04-01 |
| 180 | 180_spare_lifecycle_blindaje.sql | 2026-04-09 |
| 250 | V250_GATE8_PERFORMANCE_VALIDATION_CORRECTED_REAL_SCHEMA.sql | 2026-04-23 |
| 249 | V249_LOAD_TESTING_CORRECTED_REAL_SCHEMA.sql | 2026-04-23 |
| 248 | V248_PERFORMANCE_BASELINE_CORRECTED_REAL_SCHEMA.sql | 2026-04-23 |
| 319 | V319_sp_audit_and_invariants_completion.sql | 2026-05-11 |
| 321b | V321b_auto_modified_at_dynamic_pk.sql | 2026-05-11 |
| 322 | V322_create_fk_supporting_indexes.sql | 2026-05-11 |
| 323 | V323_enforce_not_null_required_columns.sql | 2026-05-11 |
| 324 | V324_drop_orphan_objects.sql | 2026-05-11 |
| 325 | V325_complete_invariants_001_004_014_024_028_030.sql | 2026-05-11 |
| 326b | V326b_audit_backfill_simple.sql | 2026-05-11 |
| 327 | V327_sp_error_wrapper_and_documentation.sql | 2026-05-11 |
| 345 | V345_refactor_3_more_sps.sql | 2026-05-11 |
| 329 | V329_select_star_legitimo.sql | 2026-05-11 |
| 331 | V331_partitioning_test_adjusted.sql | 2026-05-11 |
| 336 | V336_add_is_active_soft_delete.sql | 2026-05-11 |
| 339 | V339_refactor_sp_create_of_from_order.sql | 2026-05-11 |
| 318 | V318_drop_duplicate_indexes.sql | 2026-05-11 |
| 346 | V346_refactor_more_sps_batch.sql | 2026-05-11 |
| 347 | V347_refactor_3_more_sps.sql | 2026-05-11 |
| 348 | V348_refactor_2_sps.sql | 2026-05-11 |
| 328 | V328_default_constraints_at.sql | 2026-05-11 |
| 315 | V315_check_price_cost_amount_columns.sql | 2026-05-11 |
| 330 | V330_pii_email_login_legitimo.sql | 2026-05-11 |
| 312 | V312_quantity_check_nonneg_and_finishing.sql | 2026-05-11 |
| 278 | V278_install_documentation_gate.sql | 2026-05-11 |
| 279 | V279_apply_missing_foreign_keys.sql | 2026-05-11 |
| 280 | V280_apply_remaining_foreign_keys_corrected_targets.sql | 2026-05-11 |
| 281 | V281_repair_orphan_user_to_staff_then_fk.sql | 2026-05-11 |
| 285 | V285_more_fks_and_missing_pks.sql | 2026-05-11 |
| 286 | V286_final_fks_massive_mapping.sql | 2026-05-11 |
| 313c | V313c_recreate_sp_check_invariants_v2.sql | 2026-05-11 |
| 296 | V296_type_debt_int_to_uuid_with_data.sql | 2026-05-11 |
| 288 | V288_register_fk_exclusions_and_type_debt.sql | 2026-05-11 |
| 299 | V299_residual_type_debt_plan.sql | 2026-05-11 |
| 300 | V300_drop_uniques_alter_types_recreate.sql | 2026-05-11 |
| 301 | V301_recreate_uniques_with_proper_columns.sql | 2026-05-11 |
| 302 | V302_db_health_dashboard_view.sql | 2026-05-11 |
| 305 | V305_purge_pci_backup_business_invariants.sql | 2026-05-11 |
| 306 | V306_duplicate_tables_audit_security_summary.sql | 2026-05-11 |
| 308 | V308_drop_empty_legacy_tables_consolidate.sql | 2026-05-11 |
| 311 | V311_business_invariants_runtime_checks.sql | 2026-05-11 |
| 298 | V298_dynamic_data_masking_pii_coverage.sql | 2026-05-11 |
| 375 | V375_h8_partitioning_deuda_documentada.sql | 2026-05-12 |
| 374 | V374_m1_dst_offset_in_time_tables.sql | 2026-05-12 |
| 373 | V373_r3_sp_offboard_employee.sql | 2026-05-12 |
| 372 | V372_doc_dms_document_references_table.sql | 2026-05-12 |
| 371 | V371_r2_dms_document_references.sql | 2026-05-12 |
| 370 | V370_doc_nesting_reclaim_columns.sql | 2026-05-12 |
| 363 | V363_m3_m5_m6_efficiency_isa95_energy.sql | 2026-05-12 |
| 365 | V365_r1_m8_ifc_12_vars_oms_crosslink.sql | 2026-05-12 |
| 361 | V361_activate_inv041_inv045_sql_only.sql | 2026-05-12 |
| 360 | V360_backfill_estimated_source_activate_inv042.sql | 2026-05-12 |
| 356 | V356_work_instruction_version_id_column.sql | 2026-05-12 |
| 354 | V354_close_gap_c2_c3_cost_in_db_rowcount.sql | 2026-05-12 |
| 353 | V353_populate_vq_six_debt_invariants.sql | 2026-05-12 |
| 351 | V351_sp_check_all_invariants_dynamic.sql | 2026-05-12 |
| 362 | V362_activate_inv040_inv043_inv044_post_backend.sql | 2026-05-12 |
| 378 | V378_compat_views_alias_for_legacy_backend.sql | 2026-05-13 |
| 381 | V381_stock_reservations_recovery.sql | 2026-05-19 |
| 382 | V382_invariant_recovery_model_phase.sql | 2026-05-19 |
| 384 | V384_drop_obsolete_qi_residuals.sql | 2026-05-19 |
| 394 | V394_inv_pool_no_zombie.sql | 2026-05-20 |
| 392 | V392_inv_iam_unique_director.sql | 2026-05-20 |
| 391 | V391_inv_doc_100_cols_dominio.sql | 2026-05-20 |
| 390 | V390_inv_doc_100_cols_auto.sql | 2026-05-20 |
| 387 | V387_rol47_director_unico.sql | 2026-05-20 |
| 389 | V389_inv_doc_100_tablas.sql | 2026-05-20 |
| 396 | V396_cupulas_oficiales_y_inv_cupula_fk.sql | 2026-05-21 |
| 399 | V399_migrate_4_tablas_gap_legacy.sql | 2026-05-21 |
| 400 | V400_sp_validate_production_readiness_batch.sql | 2026-05-21 |
| 398.3 | V398c_v2_row_version_drop_create_policy.sql | 2026-05-21 |
| 398.4 | V398c_v3_row_version_temporal_handling.sql | 2026-05-21 |
| 459c | V459c_docs_cols_residual.sql | 2026-05-24 |
| 419 | V419_ia_layer_wakeup.sql | 2026-05-24 |
| 427 | V427_v64_unify_types.sql | 2026-05-24 |
| 417 | V417_security_batch_p0.sql | 2026-05-24 |
| 424 | V424_ms_description_inv_doc_100.sql | 2026-05-24 |
| 460 | V460_alter_sp_check_invariants.sql | 2026-05-24 |

### {commercial, fix_cleanup} — 25 migraciones

| Version | Script | Fecha |
|---|---|---|
| 277 | V277_fix_payment_entries_fk_target.sql | 2026-05-11 |
| 282 | V282_fix_55_broken_audit_triggers.sql | 2026-05-11 |
| 284 | V284_fix_cast_system_user_triggers.sql | 2026-05-11 |
| 310b | V310b_audit_hash_chain_function_trigger_backfill.sql | 2026-05-11 |
| 340 | V340_refactor_sp_create_ai_quote_draft.sql | 2026-05-11 |
| 366 | V366_m10_trigger_lessons_anomaly_auto.sql | 2026-05-12 |
| 376 | V376_fix_trigger_lessons_anomaly_self_computing.sql | 2026-05-12 |
| 377 | V377_cleanup_test_companies_softdelete.sql | 2026-05-13 |
| 383 | V383_recompile_quoted_identifier.sql | 2026-05-19 |
| 383b | V383b_recompile_quoted_identifier_fix.sql | 2026-05-19 |
| 386 | V386_fix_inv021_quantity_check_constraints.sql | 2026-05-20 |
| 407 | V407_fix_encoding_sidebar_mass.sql | 2026-05-21 |
| 401 | V401_concurrency_token_staff_dies_trigger.sql | 2026-05-21 |
| 410 | V410_fix_audit_triggers_zero_rowcount.sql | 2026-05-23 |
| 412 | V412_fix_audit_triggers_global_zero_rowcount.sql | 2026-05-23 |
| 450b | V450b_fix_drawings_subc.sql | 2026-05-24 |
| 421 | V421_calc_chr_engine.sql | 2026-05-24 |
| 420 | V420_calc_oee_engine.sql | 2026-05-24 |
| 436 | V436_calc_vda_engine.sql | 2026-05-24 |
| 435 | V435_calc_aql_engine.sql | 2026-05-24 |
| 438 | V438_calc_bom_rollup.sql | 2026-05-24 |
| 447 | V447_recambios_subcontratacion.sql | 2026-05-24 |
| 440 | V440_calc_accounting_pgc2007.sql | 2026-05-24 |
| 433 | V433_calc_mtbf_mttr_engine.sql | 2026-05-24 |
| 461 | V461_master_tables_zero_typing_top5.sql | 2026-05-24 |

### fix_cleanup — 23 migraciones

| Version | Script | Fecha |
|---|---|---|
| 153 | 153_audit_fix_integrity.sql | 2026-03-31 |
| 155 | 155_migration_fix_index_trycatch_sps.sql | 2026-04-01 |
| 287 | V287_consolidate_fks_polymorphic_checks_cleanup.sql | 2026-05-11 |
| 309 | V309_full_stats_refresh_and_sp_recompile.sql | 2026-05-11 |
| 313 | V313_fix_invariants_and_cleanup_negative_quantities.sql | 2026-05-11 |
| 313b | V313b_fix_stock_levels_invariants_proper.sql | 2026-05-11 |
| 314 | V314_fix_invariants_case_sensitive_and_pii_iban.sql | 2026-05-11 |
| 320 | V320_cleanup_legacy_data_for_invariants.sql | 2026-05-11 |
| 341 | V341_refactor_simple_cleanup_sps.sql | 2026-05-11 |
| 342 | V342_refactor_batch_cleanup_sps.sql | 2026-05-11 |
| 343 | V343_refactor_more_cleanup_sps.sql | 2026-05-11 |
| 359 | V359_fix_qi_view_db_health_dashboard.sql | 2026-05-12 |
| 352 | V352_cleanup_v326_failed_history.sql | 2026-05-12 |
| 358 | V358_fix_qi_ansi_nulls_objects.sql | 2026-05-12 |
| 385 | V385_fix_invariants_and_drop_obsolete_view.sql | 2026-05-19 |
| 395 | V395_fix_kanban_alerts_overflow_and_cost_estimates.sql | 2026-05-20 |
| 397 | V397b_fix_cupulas_y_doc_cost_estimates.sql | 2026-05-21 |
| 397.3 | V397c_fix_cupulas_deptos_inactive_y_box_group.sql | 2026-05-21 |
| 406 | V406_fix_encoding_accents.sql | 2026-05-21 |
| 459 | V459_fix_all_residual_fails.sql | 2026-05-24 |
| 422 | V422_fix_v419_invariant_queries.sql | 2026-05-24 |
| 450 | V450_close_residual_fails.sql | 2026-05-24 |
| 466 | V466_fix_predictions_dequeue.sql | 2026-05-24 |

### ai_nexus — 14 migraciones

| Version | Script | Fecha |
|---|---|---|
| 134 | 134_concilio_v27_compliance.sql | 2026-03-28 |
| 160 | 160_migration_ai_knowledge_fewshots.sql | 2026-04-02 |
| 442 | V442_ai_nl_sql_safe_executor.sql | 2026-05-24 |
| 441 | V441_ai_embedding_worker.sql | 2026-05-24 |
| 444 | V444_ai_zero_typing_detector.sql | 2026-05-24 |
| 443 | V443_ai_audit_anomaly_detector.sql | 2026-05-24 |
| 445 | V445_ai_gdpr_purge_worker.sql | 2026-05-24 |
| 452 | V452_ai_concilio_pre_migration.sql | 2026-05-24 |
| 454 | V454_ai_auto_tuner_indexes.sql | 2026-05-24 |
| 453 | V453_ai_predictions_worker.sql | 2026-05-24 |
| 451b | V451b_docs_ai_cols.sql | 2026-05-24 |
| 456 | V456_embedding_fallback_model.sql | 2026-05-24 |
| 470 | V470_bootstrap_experts_maduration.sql | 2026-05-25 |
| 467 | V467_sp_search_embeddings.sql | 2026-05-25 |

### integrity_constraints — 11 migraciones

| Version | Script | Fecha |
|---|---|---|
| 297 | V297_auto_discover_check_constraints.sql | 2026-05-11 |
| 303 | V303_reenable_critical_triggers_and_set_nocount.sql | 2026-05-11 |
| 316 | V316_check_constraints_massive_nonneg.sql | 2026-05-11 |
| 317 | V317_invariant_triggers_append_only_and_immutable.sql | 2026-05-11 |
| 321 | V321_auto_modified_at_triggers.sql | 2026-05-11 |
| 393 | V393_trigger_unique_director.sql | 2026-05-20 |
| 426 | V426_triggers_xact_abort_nocount.sql | 2026-05-24 |
| 426b | V426b_triggers_xact_abort_fix4.sql | 2026-05-24 |
| 425 | V425_defaults_to_sysutcdatetime.sql | 2026-05-24 |
| 425b | V425b_restore_int_defaults.sql | 2026-05-24 |
| 451 | V451_docs_objects_xact_triggers.sql | 2026-05-24 |

### security_rls — 7 migraciones

| Version | Script | Fecha |
|---|---|---|
| 292 | V292_rls_coverage_catalog_and_critical_tables.sql | 2026-05-11 |
| 293 | V293_rls_high_priority_and_type_debt_uuid.sql | 2026-05-11 |
| 294 | V294_rls_medium_low_and_proper_int_to_uuid.sql | 2026-05-11 |
| 295 | V295_complete_rls_coverage_handle_indexed_view.sql | 2026-05-11 |
| 304 | V304_rls_function_bypass_db_owner_and_null.sql | 2026-05-11 |
| 418 | V418_security_fail_closed.sql | 2026-05-24 |
| 423 | V423_rls_block_predicates.sql | 2026-05-24 |

### paveros_core — 7 migraciones

| Version | Script | Fecha |
|---|---|---|
| 245 | V245_FASE3_INDEX_CREATION_CORRECTED_REAL_SCHEMA.sql | 2026-04-23 |
| 251 | V251_FASE4_OPENTELEMETRY_SPANS_CORRECTED.sql | 2026-04-23 |
| 252 | V252_FASE4_PROMETHEUS_METRICS_CORRECTED.sql | 2026-04-23 |
| 253 | V253_FASE4_TRACE_ANALYSIS_CORRECTED.sql | 2026-04-23 |
| 254 | V254_FASE4_ELK_LOGS_CORRECTED.sql | 2026-04-23 |
| 255 | V255_FASE4_LOG_ANALYSIS_ALERT_RULES_CORRECTED.sql | 2026-04-23 |
| 257 | V257_V258_V259_FASE4_GRAFANA_GATE9_CORRECTED.sql | 2026-04-23 |

### engineering — 6 migraciones

| Version | Script | Fecha |
|---|---|---|
| 344 | V344_refactor_assign_cluster_archive_inbox.sql | 2026-05-11 |
| 349 | V349_refactor_2_sps_purge_cluster.sql | 2026-05-11 |
| 369 | V369_m9_engineering_nesting_reclaim.sql | 2026-05-12 |
| 408 | V408_die_components_visi_columns.sql | 2026-05-21 |
| 409 | V409_die_components_material_id_nullable.sql | 2026-05-21 |
| 411 | V411_create_visi_full_import_log.sql | 2026-05-23 |

### iam_auth — 4 migraciones

| Version | Script | Fecha |
|---|---|---|
| 93 | 093_migration_m365_tokens.sql | 2026-03-25 |
| 094 | 094_migration_copilot_audit | 2026-03-25 |
| 350 | V350_close_inv017_webauthn_signcount.sql | 2026-05-12 |
| 429 | V429_sysadmin_whitelist.sql | 2026-05-24 |

### calc_motores — 4 migraciones

| Version | Script | Fecha |
|---|---|---|
| 432 | V432_calc_cpk_engine.sql | 2026-05-24 |
| 437 | V437_calc_eight_d_engine.sql | 2026-05-24 |
| 439 | V439_calc_mrp_engine.sql | 2026-05-24 |
| 434 | V434_calc_rop_eoq_engine.sql | 2026-05-24 |

### security_pii — 4 migraciones

| Version | Script | Fecha |
|---|---|---|
| 289 | V289_pii_encryption_infrastructure.sql | 2026-05-11 |
| 290 | V290_pci_dss_remove_cvv_and_encrypt_card_data.sql | 2026-05-11 |
| 291 | V291_pci_dss_drop_cvv_encrypted_backfill_last4.sql | 2026-05-11 |
| 431 | V431_backup_encryption_cert_alert.sql | 2026-05-24 |

### frontend_ux — 4 migraciones

| Version | Script | Fecha |
|---|---|---|
| 151 | 151_tutorial_automatizacion_bd | 2026-03-31 |
| 403 | V403_ui_matrix_and_staff_passport.sql | 2026-05-21 |
| 404 | V404_alter_view_sidebar_resolved.sql | 2026-05-21 |
| 405 | V405_populate_ui_data_real.sql | 2026-05-21 |

### quality — 3 migraciones

| Version | Script | Fecha |
|---|---|---|
| 105 | 105_reactive_quality_spc_nc_8d_aql | 2026-03-26 |
| 364 | V364_m7_data_quality_flag_inline.sql | 2026-05-12 |
| 367 | V367_m2_spc_phase_durations_view.sql | 2026-05-12 |

### audit — 3 migraciones

| Version | Script | Fecha |
|---|---|---|
| 283 | V283_add_record_id_to_audit_ledger.sql | 2026-05-11 |
| 310 | V310_audit_ledger_hash_chain_tamper_evident.sql | 2026-05-11 |
| 430 | V430_audit_ledger_consolidate.sql | 2026-05-24 |

### recambios — 3 migraciones

| Version | Script | Fecha |
|---|---|---|
| 446 | V446_recambios_fabricacion_interna.sql | 2026-05-24 |
| 448 | V448_recambios_gestion_documental.sql | 2026-05-24 |
| 449 | V449_recambios_schema_consolidation.sql | 2026-05-24 |

### master_md — 2 migraciones

| Version | Script | Fecha |
|---|---|---|
| 139 | 139_relem_fontime_staff_seed.sql | 2026-03-28 |
| 388 | V388_backup_verify_sp_and_seed.sql | 2026-05-20 |

### docs — 2 migraciones

| Version | Script | Fecha |
|---|---|---|
| 103 | 103_migration_document_cascade_chain | 2026-03-26 |
| 111 | 111_document_cascade_automation | 2026-03-26 |

### rrhh — 2 migraciones

| Version | Script | Fecha |
|---|---|---|
| 355 | V355_chr_snapshot_strict_positive.sql | 2026-05-12 |
| 458e | V458e_chr_final.sql | 2026-05-24 |

### performance_indexes — 1 migraciones

| Version | Script | Fecha |
|---|---|---|
| 307 | V307_index_maintenance_stats_health.sql | 2026-05-11 |

### cross_gaps — 1 migraciones

| Version | Script | Fecha |
|---|---|---|
| 357 | V357_close_high_gaps_h1_h3_h4_h5_h6.sql | 2026-05-12 |

### subcontratacion — 1 migraciones

| Version | Script | Fecha |
|---|---|---|
| 368 | V368_m4_subcontract_lead_time_view.sql | 2026-05-12 |

### maintenance — 1 migraciones

| Version | Script | Fecha |
|---|---|---|
| 380 | V380_compat_view_cam_programs_pew.sql | 2026-05-13 |

### infra — 1 migraciones

| Version | Script | Fecha |
|---|---|---|
| 416 | V416_broker_rcsi_snapshot_iso.sql | 2026-05-24 |

### multi_tenant — 1 migraciones

| Version | Script | Fecha |
|---|---|---|
| 428 | V428_company_id_not_null_critical.sql | 2026-05-24 |

---

## Subcarpetas archivadas (zombies históricos pre-Sprint 2026-05-24)

Movidas a `F:/PaverOS/database/migrations/archive/`:

- `paveros/` — staging migrations Fase 1
- `proposed_v227_v233/` — deltas propuestos no aplicados
- `reconstructed/` — reconstrucción manual tras fallos
- `regenerated_v227_v233/` — regeneración después de fallos
- `staging_v227_v233_fixed/` — staging fixes V227-V233
- `verified_v227_v233/` — verified copy (con anidación `staging_apply/`)

Mantenidas para auditoría histórica. NO ejecutables.

---

## TODO FASE 1 (próximo sprint)

1. Mejorar clasificador (`unclassified` debe bajar de 86 a <5)
2. Generar `modules/<schema>/<subdept>.sql` declarativos desde BD
3. CI valida consistencia modules ↔ BD tras cada V###
4. Eliminar archivos legacy `094_*`, `095_*`, etc. sin prefijo V###
