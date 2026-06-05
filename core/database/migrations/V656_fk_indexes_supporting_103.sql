-- V656 — FK supporting indexes (103 FKs sin indice de cobertura)
-- Director 2026-06-01: cerrar deuda detectada por nexus.sp_deep_health_check.
-- Patron: IX_{schema}_{table}_{cols}_fk — WITH (DATA_COMPRESSION=PAGE)
-- Generado automaticamente por analisis sqlcmd PaverBD 2026-06-01.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT 'V656 — Inicio creacion de 103 indices FK de soporte';
GO

-- ── schema: ai ──────────────────────────────────────────────────────────────

-- ai.action_proposals — FK_action_proposals_proposal_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_action_proposals_proposal_type_id_fk' AND object_id=OBJECT_ID('ai.action_proposals'))
    CREATE INDEX IX_ai_action_proposals_proposal_type_id_fk ON ai.action_proposals(proposal_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.audit_anomalies — FK_audit_anomalies_reviewed_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_audit_anomalies_reviewed_by_fk' AND object_id=OBJECT_ID('ai.audit_anomalies'))
    CREATE INDEX IX_ai_audit_anomalies_reviewed_by_fk ON ai.audit_anomalies(reviewed_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.concilio_expert_opinions — FK_concilio_expert_opinions_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_concilio_expert_opinions_company_id_fk' AND object_id=OBJECT_ID('ai.concilio_expert_opinions'))
    CREATE INDEX IX_ai_concilio_expert_opinions_company_id_fk ON ai.concilio_expert_opinions(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.concilio_review_requests — FK_concilio_rr_staff
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_concilio_review_requests_requested_by_fk' AND object_id=OBJECT_ID('ai.concilio_review_requests'))
    CREATE INDEX IX_ai_concilio_review_requests_requested_by_fk ON ai.concilio_review_requests(requested_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.decision_rationales — FK_decision_rationales_decision_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_decision_rationales_decision_type_id_fk' AND object_id=OBJECT_ID('ai.decision_rationales'))
    CREATE INDEX IX_ai_decision_rationales_decision_type_id_fk ON ai.decision_rationales(decision_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.embedding_queue — FK_embedding_queue_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_embedding_queue_company_id_fk' AND object_id=OBJECT_ID('ai.embedding_queue'))
    CREATE INDEX IX_ai_embedding_queue_company_id_fk ON ai.embedding_queue(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.federated_uploads — FK_fed_uploads_aggregated
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_federated_uploads_aggregated_model_id_fk' AND object_id=OBJECT_ID('ai.federated_uploads'))
    CREATE INDEX IX_ai_federated_uploads_aggregated_model_id_fk ON ai.federated_uploads(aggregated_model_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.gdpr_purge_proposals — FK_gdpr_pp_approved_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_gdpr_purge_proposals_approved_by_fk' AND object_id=OBJECT_ID('ai.gdpr_purge_proposals'))
    CREATE INDEX IX_ai_gdpr_purge_proposals_approved_by_fk ON ai.gdpr_purge_proposals(approved_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.gdpr_purge_proposals — FK_gdpr_purge_proposals_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_gdpr_purge_proposals_company_id_fk' AND object_id=OBJECT_ID('ai.gdpr_purge_proposals'))
    CREATE INDEX IX_ai_gdpr_purge_proposals_company_id_fk ON ai.gdpr_purge_proposals(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.index_create_proposals — FK_ai_idx_create_approved_staff
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_index_create_proposals_approved_by_fk' AND object_id=OBJECT_ID('ai.index_create_proposals'))
    CREATE INDEX IX_ai_index_create_proposals_approved_by_fk ON ai.index_create_proposals(approved_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.index_create_proposals — FK_index_create_proposals_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_index_create_proposals_company_id_fk' AND object_id=OBJECT_ID('ai.index_create_proposals'))
    CREATE INDEX IX_ai_index_create_proposals_company_id_fk ON ai.index_create_proposals(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.index_drop_proposals — FK_ai_idx_drop_approved_staff
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_index_drop_proposals_approved_by_fk' AND object_id=OBJECT_ID('ai.index_drop_proposals'))
    CREATE INDEX IX_ai_index_drop_proposals_approved_by_fk ON ai.index_drop_proposals(approved_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.prediction_queue — FK_pred_q_model
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_prediction_queue_model_id_fk' AND object_id=OBJECT_ID('ai.prediction_queue'))
    CREATE INDEX IX_ai_prediction_queue_model_id_fk ON ai.prediction_queue(model_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.prediction_queue — FK_prediction_queue_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_prediction_queue_company_id_fk' AND object_id=OBJECT_ID('ai.prediction_queue'))
    CREATE INDEX IX_ai_prediction_queue_company_id_fk ON ai.prediction_queue(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.predictive_models — FK_predictive_models_model_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_predictive_models_model_type_id_fk' AND object_id=OBJECT_ID('ai.predictive_models'))
    CREATE INDEX IX_ai_predictive_models_model_type_id_fk ON ai.predictive_models(model_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.predictive_models — FK_predictive_models_trained_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_predictive_models_trained_by_fk' AND object_id=OBJECT_ID('ai.predictive_models'))
    CREATE INDEX IX_ai_predictive_models_trained_by_fk ON ai.predictive_models(trained_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.session_capture_state — FK_session_capture_state_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_session_capture_state_company_id_fk' AND object_id=OBJECT_ID('ai.session_capture_state'))
    CREATE INDEX IX_ai_session_capture_state_company_id_fk ON ai.session_capture_state(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.spoken_responses — FK_spoken_responses_staff_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_spoken_responses_staff_id_fk' AND object_id=OBJECT_ID('ai.spoken_responses'))
    CREATE INDEX IX_ai_spoken_responses_staff_id_fk ON ai.spoken_responses(staff_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ai.zero_typing_violations — FK_zero_typing_violations_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ai_zero_typing_violations_company_id_fk' AND object_id=OBJECT_ID('ai.zero_typing_violations'))
    CREATE INDEX IX_ai_zero_typing_violations_company_id_fk ON ai.zero_typing_violations(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: commercial ───────────────────────────────────────────────────────

-- commercial.client_claims — FK_client_claims_defect_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_commercial_client_claims_defect_type_id_fk' AND object_id=OBJECT_ID('commercial.client_claims'))
    CREATE INDEX IX_commercial_client_claims_defect_type_id_fk ON commercial.client_claims(defect_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: compliance ───────────────────────────────────────────────────────

-- compliance.material_batches — FK_material_batches_material_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_compliance_material_batches_material_type_id_fk' AND object_id=OBJECT_ID('compliance.material_batches'))
    CREATE INDEX IX_compliance_material_batches_material_type_id_fk ON compliance.material_batches(material_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- compliance.rls_policies — FK_rls_policies_enforcement_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_compliance_rls_policies_enforcement_type_id_fk' AND object_id=OBJECT_ID('compliance.rls_policies'))
    CREATE INDEX IX_compliance_rls_policies_enforcement_type_id_fk ON compliance.rls_policies(enforcement_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- compliance.supplier_certs_3_1 — FK_supplier_certs_3_1_cert_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_compliance_supplier_certs_3_1_cert_type_id_fk' AND object_id=OBJECT_ID('compliance.supplier_certs_3_1'))
    CREATE INDEX IX_compliance_supplier_certs_3_1_cert_type_id_fk ON compliance.supplier_certs_3_1(cert_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: dms ──────────────────────────────────────────────────────────────

-- dms.format_registry — FK_format_registry_mime_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dms_format_registry_mime_type_id_fk' AND object_id=OBJECT_ID('dms.format_registry'))
    CREATE INDEX IX_dms_format_registry_mime_type_id_fk ON dms.format_registry(mime_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: dome_core ────────────────────────────────────────────────────────

-- dome_core.quorum_requests — FK_quorum_requests_operation_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_core_quorum_requests_operation_type_id_fk' AND object_id=OBJECT_ID('dome_core.quorum_requests'))
    CREATE INDEX IX_dome_core_quorum_requests_operation_type_id_fk ON dome_core.quorum_requests(operation_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- dome_core.survival_journal — FK_survival_journal_operation_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_core_survival_journal_operation_type_id_fk' AND object_id=OBJECT_ID('dome_core.survival_journal'))
    CREATE INDEX IX_dome_core_survival_journal_operation_type_id_fk ON dome_core.survival_journal(operation_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: dome_iam ─────────────────────────────────────────────────────────

-- dome_iam.cache_strategy_metadata — FK_cache_strategy_metadata_data_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_iam_cache_strategy_metadata_data_type_id_fk' AND object_id=OBJECT_ID('dome_iam.cache_strategy_metadata'))
    CREATE INDEX IX_dome_iam_cache_strategy_metadata_data_type_id_fk ON dome_iam.cache_strategy_metadata(data_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- dome_iam.device_fingerprints — FK_device_fingerprints_profile_code
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_iam_device_fingerprints_device_profile_code_fk' AND object_id=OBJECT_ID('dome_iam.device_fingerprints'))
    CREATE INDEX IX_dome_iam_device_fingerprints_device_profile_code_fk ON dome_iam.device_fingerprints(device_profile_code) WITH (DATA_COMPRESSION=PAGE);
GO

-- dome_iam.permissions — FK_permissions_resource_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_iam_permissions_resource_type_id_fk' AND object_id=OBJECT_ID('dome_iam.permissions'))
    CREATE INDEX IX_dome_iam_permissions_resource_type_id_fk ON dome_iam.permissions(resource_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: dome_monitoring ──────────────────────────────────────────────────

-- dome_monitoring.monitoring_alerts — FK_monitoring_alerts_alert_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_monitoring_monitoring_alerts_alert_type_id_fk' AND object_id=OBJECT_ID('dome_monitoring.monitoring_alerts'))
    CREATE INDEX IX_dome_monitoring_monitoring_alerts_alert_type_id_fk ON dome_monitoring.monitoring_alerts(alert_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: dome_sec ─────────────────────────────────────────────────────────

-- dome_sec.aegis_alerts — FK_aegis_alerts_alert_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_sec_aegis_alerts_alert_type_id_fk' AND object_id=OBJECT_ID('dome_sec.aegis_alerts'))
    CREATE INDEX IX_dome_sec_aegis_alerts_alert_type_id_fk ON dome_sec.aegis_alerts(alert_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- dome_sec.permission_changes — FK_permission_changes_change_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_sec_permission_changes_change_type_id_fk' AND object_id=OBJECT_ID('dome_sec.permission_changes'))
    CREATE INDEX IX_dome_sec_permission_changes_change_type_id_fk ON dome_sec.permission_changes(change_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- dome_sec.vulnerability_scans — FK_vulnerability_scans_scan_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dome_sec_vulnerability_scans_scan_type_id_fk' AND object_id=OBJECT_ID('dome_sec.vulnerability_scans'))
    CREATE INDEX IX_dome_sec_vulnerability_scans_scan_type_id_fk ON dome_sec.vulnerability_scans(scan_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: engineering ──────────────────────────────────────────────────────

-- engineering.component_failures — FK_component_failures_instance
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_component_failures_component_instance_id_fk' AND object_id=OBJECT_ID('engineering.component_failures'))
    CREATE INDEX IX_engineering_component_failures_component_instance_id_fk ON engineering.component_failures(component_instance_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.component_failures — FK_component_failures_root_cause
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_component_failures_root_cause_code_fk' AND object_id=OBJECT_ID('engineering.component_failures'))
    CREATE INDEX IX_engineering_component_failures_root_cause_code_fk ON engineering.component_failures(root_cause_code) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.component_failures — FK_component_failures_staff
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_component_failures_detected_by_staff_id_fk' AND object_id=OBJECT_ID('engineering.component_failures'))
    CREATE INDEX IX_engineering_component_failures_detected_by_staff_id_fk ON engineering.component_failures(detected_by_staff_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.component_supplier_alternatives — FK_csa_supplier
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_component_supplier_alternatives_supplier_id_fk' AND object_id=OBJECT_ID('engineering.component_supplier_alternatives'))
    CREATE INDEX IX_engineering_component_supplier_alternatives_supplier_id_fk ON engineering.component_supplier_alternatives(supplier_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_component_attachments — FK_dca_uploaded_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_component_attachments_uploaded_by_fk' AND object_id=OBJECT_ID('engineering.die_component_attachments'))
    CREATE INDEX IX_engineering_die_component_attachments_uploaded_by_fk ON engineering.die_component_attachments(uploaded_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_component_csr_links — FK_dcsl_csr
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_component_csr_links_csr_requirement_id_fk' AND object_id=OBJECT_ID('engineering.die_component_csr_links'))
    CREATE INDEX IX_engineering_die_component_csr_links_csr_requirement_id_fk ON engineering.die_component_csr_links(csr_requirement_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_component_csr_links — FK_dcsl_verified_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_component_csr_links_verified_by_fk' AND object_id=OBJECT_ID('engineering.die_component_csr_links'))
    CREATE INDEX IX_engineering_die_component_csr_links_verified_by_fk ON engineering.die_component_csr_links(verified_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_component_group_memberships — FK_dcgm_verified_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_component_group_memberships_verified_by_fk' AND object_id=OBJECT_ID('engineering.die_component_group_memberships'))
    CREATE INDEX IX_engineering_die_component_group_memberships_verified_by_fk ON engineering.die_component_group_memberships(verified_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_components — FK_dc_reach_declared_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_components_reach_declared_by_staff_id_fk' AND object_id=OBJECT_ID('engineering.die_components'))
    CREATE INDEX IX_engineering_die_components_reach_declared_by_staff_id_fk ON engineering.die_components(reach_declared_by_staff_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_components — FK_die_components_dfmea_row
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_components_dfmea_row_id_fk' AND object_id=OBJECT_ID('engineering.die_components'))
    CREATE INDEX IX_engineering_die_components_dfmea_row_id_fk ON engineering.die_components(dfmea_row_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_components — FK_die_components_epd_library
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_components_epd_document_id_fk' AND object_id=OBJECT_ID('engineering.die_components'))
    CREATE INDEX IX_engineering_die_components_epd_document_id_fk ON engineering.die_components(epd_document_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_components — FK_die_components_last_msa
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_components_last_msa_study_id_fk' AND object_id=OBJECT_ID('engineering.die_components'))
    CREATE INDEX IX_engineering_die_components_last_msa_study_id_fk ON engineering.die_components(last_msa_study_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_components — FK_die_components_secondary_supplier
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_components_secondary_supplier_id_fk' AND object_id=OBJECT_ID('engineering.die_components'))
    CREATE INDEX IX_engineering_die_components_secondary_supplier_id_fk ON engineering.die_components(secondary_supplier_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.die_components — FK_die_components_sl_approved_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_die_components_safe_launch_approved_by_staff_id_fk' AND object_id=OBJECT_ID('engineering.die_components'))
    CREATE INDEX IX_engineering_die_components_safe_launch_approved_by_staff_id_fk ON engineering.die_components(safe_launch_approved_by_staff_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.feasibility_studies — FK_feasibility_studies_required_press_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_feasibility_studies_required_press_type_id_fk' AND object_id=OBJECT_ID('engineering.feasibility_studies'))
    CREATE INDEX IX_engineering_feasibility_studies_required_press_type_id_fk ON engineering.feasibility_studies(required_press_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.feature_learning_log — FK_feature_learning_log_staff_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_feature_learning_log_staff_id_fk' AND object_id=OBJECT_ID('engineering.feature_learning_log'))
    CREATE INDEX IX_engineering_feature_learning_log_staff_id_fk ON engineering.feature_learning_log(staff_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.interchangeability_groups — FK_interch_grp_approved_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_interchangeability_groups_approved_by_fk' AND object_id=OBJECT_ID('engineering.interchangeability_groups'))
    CREATE INDEX IX_engineering_interchangeability_groups_approved_by_fk ON engineering.interchangeability_groups(approved_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.interchangeability_groups — FK_interch_grp_company
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_interchangeability_groups_company_id_fk' AND object_id=OBJECT_ID('engineering.interchangeability_groups'))
    CREATE INDEX IX_engineering_interchangeability_groups_company_id_fk ON engineering.interchangeability_groups(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.interchangeability_groups — FK_interch_grp_created_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_interchangeability_groups_created_by_fk' AND object_id=OBJECT_ID('engineering.interchangeability_groups'))
    CREATE INDEX IX_engineering_interchangeability_groups_created_by_fk ON engineering.interchangeability_groups(created_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.interchangeability_groups — FK_interch_grp_modified_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_interchangeability_groups_modified_by_fk' AND object_id=OBJECT_ID('engineering.interchangeability_groups'))
    CREATE INDEX IX_engineering_interchangeability_groups_modified_by_fk ON engineering.interchangeability_groups(modified_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.press_setup_recipes — FK_press_setup_recipes_lubrication_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_press_setup_recipes_lubrication_type_id_fk' AND object_id=OBJECT_ID('engineering.press_setup_recipes'))
    CREATE INDEX IX_engineering_press_setup_recipes_lubrication_type_id_fk ON engineering.press_setup_recipes(lubrication_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.visi_import_job_components — FK_visi_jc_company
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_visi_import_job_components_company_id_fk' AND object_id=OBJECT_ID('engineering.visi_import_job_components'))
    CREATE INDEX IX_engineering_visi_import_job_components_company_id_fk ON engineering.visi_import_job_components(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.visi_import_jobs — FK_visi_jobs_company
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_visi_import_jobs_company_id_fk' AND object_id=OBJECT_ID('engineering.visi_import_jobs'))
    CREATE INDEX IX_engineering_visi_import_jobs_company_id_fk ON engineering.visi_import_jobs(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.visi_import_jobs — FK_visi_jobs_confirmed_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_visi_import_jobs_confirmed_by_fk' AND object_id=OBJECT_ID('engineering.visi_import_jobs'))
    CREATE INDEX IX_engineering_visi_import_jobs_confirmed_by_fk ON engineering.visi_import_jobs(confirmed_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.visi_import_jobs — FK_visi_jobs_die
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_visi_import_jobs_die_id_fk' AND object_id=OBJECT_ID('engineering.visi_import_jobs'))
    CREATE INDEX IX_engineering_visi_import_jobs_die_id_fk ON engineering.visi_import_jobs(die_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.visi_import_jobs — FK_visi_jobs_started_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_visi_import_jobs_started_by_fk' AND object_id=OBJECT_ID('engineering.visi_import_jobs'))
    CREATE INDEX IX_engineering_visi_import_jobs_started_by_fk ON engineering.visi_import_jobs(started_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- engineering.wear_model_params — FK_wear_model_params_material_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_engineering_wear_model_params_material_type_id_fk' AND object_id=OBJECT_ID('engineering.wear_model_params'))
    CREATE INDEX IX_engineering_wear_model_params_material_type_id_fk ON engineering.wear_model_params(material_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: iot ──────────────────────────────────────────────────────────────

-- iot.component_sensor_assignments — FK_csa_sensor_profile
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_iot_component_sensor_assignments_sensor_profile_id_fk' AND object_id=OBJECT_ID('iot.component_sensor_assignments'))
    CREATE INDEX IX_iot_component_sensor_assignments_sensor_profile_id_fk ON iot.component_sensor_assignments(sensor_profile_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: maintenance ──────────────────────────────────────────────────────

-- maintenance.calibration_instruments — FK_calibration_instruments_instrument_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_maintenance_calibration_instruments_instrument_type_id_fk' AND object_id=OBJECT_ID('maintenance.calibration_instruments'))
    CREATE INDEX IX_maintenance_calibration_instruments_instrument_type_id_fk ON maintenance.calibration_instruments(instrument_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- maintenance.cnc_programs — fk_cnc_programs_machine_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_maintenance_cnc_programs_machine_type_id_fk' AND object_id=OBJECT_ID('maintenance.cnc_programs'))
    CREATE INDEX IX_maintenance_cnc_programs_machine_type_id_fk ON maintenance.cnc_programs(machine_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- maintenance.documents — fk_documents_entity_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_maintenance_documents_entity_type_id_fk' AND object_id=OBJECT_ID('maintenance.documents'))
    CREATE INDEX IX_maintenance_documents_entity_type_id_fk ON maintenance.documents(entity_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- maintenance.documents — fk_documents_mime_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_maintenance_documents_mime_type_id_fk' AND object_id=OBJECT_ID('maintenance.documents'))
    CREATE INDEX IX_maintenance_documents_mime_type_id_fk ON maintenance.documents(mime_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- maintenance.wo_escalation_rules — FK_wo_escalation_rules_event_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_maintenance_wo_escalation_rules_event_type_id_fk' AND object_id=OBJECT_ID('maintenance.wo_escalation_rules'))
    CREATE INDEX IX_maintenance_wo_escalation_rules_event_type_id_fk ON maintenance.wo_escalation_rules(event_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- maintenance.work_order_operations — fk_woo_operation_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_maintenance_work_order_operations_operation_type_id_fk' AND object_id=OBJECT_ID('maintenance.work_order_operations'))
    CREATE INDEX IX_maintenance_work_order_operations_operation_type_id_fk ON maintenance.work_order_operations(operation_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- maintenance.work_order_operations — FK_work_order_operations_operation_name_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_maintenance_work_order_operations_operation_name_id_fk' AND object_id=OBJECT_ID('maintenance.work_order_operations'))
    CREATE INDEX IX_maintenance_work_order_operations_operation_name_id_fk ON maintenance.work_order_operations(operation_name_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: master ───────────────────────────────────────────────────────────

-- master.coatings — FK_coatings_coating_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_master_coatings_coating_type_id_fk' AND object_id=OBJECT_ID('master.coatings'))
    CREATE INDEX IX_master_coatings_coating_type_id_fk ON master.coatings(coating_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- master.csr_requirements — FK_csr_req_company
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_master_csr_requirements_company_id_fk' AND object_id=OBJECT_ID('master.csr_requirements'))
    CREATE INDEX IX_master_csr_requirements_company_id_fk ON master.csr_requirements(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- master.csr_requirements — FK_csr_req_created_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_master_csr_requirements_created_by_fk' AND object_id=OBJECT_ID('master.csr_requirements'))
    CREATE INDEX IX_master_csr_requirements_created_by_fk ON master.csr_requirements(created_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- master.csr_requirements — FK_csr_req_modified_by
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_master_csr_requirements_modified_by_fk' AND object_id=OBJECT_ID('master.csr_requirements'))
    CREATE INDEX IX_master_csr_requirements_modified_by_fk ON master.csr_requirements(modified_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- master.departments — FK_departments_department_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_master_departments_department_type_id_fk' AND object_id=OBJECT_ID('master.departments'))
    CREATE INDEX IX_master_departments_department_type_id_fk ON master.departments(department_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- master.mdct_component_types — FK_mdct_component_types_range
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_master_mdct_component_types_mdct_range_id_fk' AND object_id=OBJECT_ID('master.mdct_component_types'))
    CREATE INDEX IX_master_mdct_component_types_mdct_range_id_fk ON master.mdct_component_types(mdct_range_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- master.root_cause_taxonomy — FK_root_cause_parent
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_master_root_cause_taxonomy_parent_code_fk' AND object_id=OBJECT_ID('master.root_cause_taxonomy'))
    CREATE INDEX IX_master_root_cause_taxonomy_parent_code_fk ON master.root_cause_taxonomy(parent_code) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: nexus ────────────────────────────────────────────────────────────

-- nexus.digital_thread_links — FK_digital_thread_links_link_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_nexus_digital_thread_links_link_type_id_fk' AND object_id=OBJECT_ID('nexus.digital_thread_links'))
    CREATE INDEX IX_nexus_digital_thread_links_link_type_id_fk ON nexus.digital_thread_links(link_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- nexus.event_bus — FK_event_bus_event_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_nexus_event_bus_event_type_id_fk' AND object_id=OBJECT_ID('nexus.event_bus'))
    CREATE INDEX IX_nexus_event_bus_event_type_id_fk ON nexus.event_bus(event_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- nexus.i18n_overrides — FK_i18n_overrides_entity_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_nexus_i18n_overrides_entity_type_id_fk' AND object_id=OBJECT_ID('nexus.i18n_overrides'))
    CREATE INDEX IX_nexus_i18n_overrides_entity_type_id_fk ON nexus.i18n_overrides(entity_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- nexus.inbox — FK_inbox_entity_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_nexus_inbox_entity_type_id_fk' AND object_id=OBJECT_ID('nexus.inbox'))
    CREATE INDEX IX_nexus_inbox_entity_type_id_fk ON nexus.inbox(entity_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- nexus.object_index — fk_object_index_object_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_nexus_object_index_object_type_id_fk' AND object_id=OBJECT_ID('nexus.object_index'))
    CREATE INDEX IX_nexus_object_index_object_type_id_fk ON nexus.object_index(object_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- nexus.workflow_templates — FK_workflow_templates_entity_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_nexus_workflow_templates_entity_type_id_fk' AND object_id=OBJECT_ID('nexus.workflow_templates'))
    CREATE INDEX IX_nexus_workflow_templates_entity_type_id_fk ON nexus.workflow_templates(entity_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: procurement ──────────────────────────────────────────────────────

-- procurement.subcontract_order_tracking — FK_subc_order_tracking_company
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_procurement_subcontract_order_tracking_company_id_fk' AND object_id=OBJECT_ID('procurement.subcontract_order_tracking'))
    CREATE INDEX IX_procurement_subcontract_order_tracking_company_id_fk ON procurement.subcontract_order_tracking(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- procurement.subcontract_order_tracking — FK_subc_order_tracking_staff
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_procurement_subcontract_order_tracking_event_by_fk' AND object_id=OBJECT_ID('procurement.subcontract_order_tracking'))
    CREATE INDEX IX_procurement_subcontract_order_tracking_event_by_fk ON procurement.subcontract_order_tracking(event_by) WITH (DATA_COMPRESSION=PAGE);
GO

-- procurement.supplier_comparison_quotes — FK_quotes_supplier
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_procurement_supplier_comparison_quotes_supplier_id_fk' AND object_id=OBJECT_ID('procurement.supplier_comparison_quotes'))
    CREATE INDEX IX_procurement_supplier_comparison_quotes_supplier_id_fk ON procurement.supplier_comparison_quotes(supplier_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: quality ──────────────────────────────────────────────────────────

-- quality.amfe_lines — FK_amfe_lines_potential_failure_mode_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_amfe_lines_potential_failure_mode_id_fk' AND object_id=OBJECT_ID('quality.amfe_lines'))
    CREATE INDEX IX_quality_amfe_lines_potential_failure_mode_id_fk ON quality.amfe_lines(potential_failure_mode_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.component_measurements — FK_component_measurements_staff
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_component_measurements_measured_by_staff_id_fk' AND object_id=OBJECT_ID('quality.component_measurements'))
    CREATE INDEX IX_quality_component_measurements_measured_by_staff_id_fk ON quality.component_measurements(measured_by_staff_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.control_plan_characteristics — FK_control_plan_characteristics_gauge_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_control_plan_characteristics_gauge_type_id_fk' AND object_id=OBJECT_ID('quality.control_plan_characteristics'))
    CREATE INDEX IX_quality_control_plan_characteristics_gauge_type_id_fk ON quality.control_plan_characteristics(gauge_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.control_plan_characteristics — FK_cpc_mdct_component_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_control_plan_characteristics_mdct_component_type_id_fk' AND object_id=OBJECT_ID('quality.control_plan_characteristics'))
    CREATE INDEX IX_quality_control_plan_characteristics_mdct_component_type_id_fk ON quality.control_plan_characteristics(mdct_component_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.fmea_items — FK_fmea_items_failure_mode_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_fmea_items_failure_mode_id_fk' AND object_id=OBJECT_ID('quality.fmea_items'))
    CREATE INDEX IX_quality_fmea_items_failure_mode_id_fk ON quality.fmea_items(failure_mode_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.homologation_checklists — FK_homologation_checklists_checklist_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_homologation_checklists_checklist_type_id_fk' AND object_id=OBJECT_ID('quality.homologation_checklists'))
    CREATE INDEX IX_quality_homologation_checklists_checklist_type_id_fk ON quality.homologation_checklists(checklist_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.incoming_inspections — FK_incoming_inspections_material_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_incoming_inspections_material_type_id_fk' AND object_id=OBJECT_ID('quality.incoming_inspections'))
    CREATE INDEX IX_quality_incoming_inspections_material_type_id_fk ON quality.incoming_inspections(material_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.ppap_submissions — FK_ppap_submissions_mdct_component_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_ppap_submissions_mdct_component_type_id_fk' AND object_id=OBJECT_ID('quality.ppap_submissions'))
    CREATE INDEX IX_quality_ppap_submissions_mdct_component_type_id_fk ON quality.ppap_submissions(mdct_component_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.production_runs — FK_quality_production_runs_control_plan
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_production_runs_control_plan_id_fk' AND object_id=OBJECT_ID('quality.production_runs'))
    CREATE INDEX IX_quality_production_runs_control_plan_id_fk ON quality.production_runs(control_plan_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.production_runs — FK_quality_production_runs_die
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_production_runs_die_id_fk' AND object_id=OBJECT_ID('quality.production_runs'))
    CREATE INDEX IX_quality_production_runs_die_id_fk ON quality.production_runs(die_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- quality.production_runs — FK_quality_production_runs_machine
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_quality_production_runs_machine_id_fk' AND object_id=OBJECT_ID('quality.production_runs'))
    CREATE INDEX IX_quality_production_runs_machine_id_fk ON quality.production_runs(machine_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: rdi ──────────────────────────────────────────────────────────────

-- rdi.stamping_trials — FK_stamping_trials_lubricant_type_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_rdi_stamping_trials_lubricant_type_id_fk' AND object_id=OBJECT_ID('rdi.stamping_trials'))
    CREATE INDEX IX_rdi_stamping_trials_lubricant_type_id_fk ON rdi.stamping_trials(lubricant_type_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: rrhh ─────────────────────────────────────────────────────────────

-- rrhh.billetera_pgo — FK_billetera_pgo_staff_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_rrhh_billetera_pgo_staff_id_fk' AND object_id=OBJECT_ID('rrhh.billetera_pgo'))
    CREATE INDEX IX_rrhh_billetera_pgo_staff_id_fk ON rrhh.billetera_pgo(staff_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- rrhh.chr_snapshots — FK_chr_snapshots_company_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_rrhh_chr_snapshots_company_id_fk' AND object_id=OBJECT_ID('rrhh.chr_snapshots'))
    CREATE INDEX IX_rrhh_chr_snapshots_company_id_fk ON rrhh.chr_snapshots(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: sustainability ───────────────────────────────────────────────────

-- sustainability.energy_readings — FK_energy_readings_energy_source_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_sustainability_energy_readings_energy_source_id_fk' AND object_id=OBJECT_ID('sustainability.energy_readings'))
    CREATE INDEX IX_sustainability_energy_readings_energy_source_id_fk ON sustainability.energy_readings(energy_source_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- sustainability.ti_infrastructure_devices — FK_ti_devices_box
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_sustainability_ti_infrastructure_devices_nexus_box_id_fk' AND object_id=OBJECT_ID('sustainability.ti_infrastructure_devices'))
    CREATE INDEX IX_sustainability_ti_infrastructure_devices_nexus_box_id_fk ON sustainability.ti_infrastructure_devices(nexus_box_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- sustainability.ti_infrastructure_devices — FK_ti_devices_location
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_sustainability_ti_infrastructure_devices_location_id_fk' AND object_id=OBJECT_ID('sustainability.ti_infrastructure_devices'))
    CREATE INDEX IX_sustainability_ti_infrastructure_devices_location_id_fk ON sustainability.ti_infrastructure_devices(location_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── schema: ui ───────────────────────────────────────────────────────────────

-- ui.ai_widget_contexts — FK_ai_widget_contexts_data_source_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ui_ai_widget_contexts_data_source_id_fk' AND object_id=OBJECT_ID('ui.ai_widget_contexts'))
    CREATE INDEX IX_ui_ai_widget_contexts_data_source_id_fk ON ui.ai_widget_contexts(data_source_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ui.user_panel_layouts — FK_user_panel_layouts_company
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ui_user_panel_layouts_company_id_fk' AND object_id=OBJECT_ID('ui.user_panel_layouts'))
    CREATE INDEX IX_ui_user_panel_layouts_company_id_fk ON ui.user_panel_layouts(company_id) WITH (DATA_COMPRESSION=PAGE);
GO

-- ── Registro en migration_history ────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='656')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('656', 'V656_fk_indexes_supporting_103.sql', '__V656_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V656 DONE — 103 indices FK de soporte creados';
GO
