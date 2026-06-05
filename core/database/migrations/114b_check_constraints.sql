/*
  Migration 114: Add CHECK Constraints to Status/Type Columns (I-01)

  Adds CHECK constraints to the 30 most important status/type columns
  that currently lack them. Only adds where values are clear and stable.

  Before: 809 CHECK constraints
*/

SET NOCOUNT ON;

PRINT '=== Migration 114: CHECK Constraints for Status/Type Columns ===';
PRINT 'Started at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);

-- Helper: safe ADD CHECK with TRY/CATCH per constraint

-- 1. dome_core.shadow_work_orders.wo_type
BEGIN TRY
ALTER TABLE dome_core.shadow_work_orders ADD CONSTRAINT CK_shadow_wo_type
    CHECK (wo_type IN ('corrective','preventive','predictive','condition_based','emergency'));
PRINT 'CK_shadow_wo_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_shadow_wo_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 2. dome_core.shadow_work_orders.status
BEGIN TRY
ALTER TABLE dome_core.shadow_work_orders ADD CONSTRAINT CK_shadow_wo_status
    CHECK (status IN ('PLANIFICADA','EN_CURSO','COMPLETADA','CANCELADA','PENDIENTE','BLOQUEADA'));
PRINT 'CK_shadow_wo_status -> OK';
END TRY BEGIN CATCH PRINT 'CK_shadow_wo_status SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 3. dome_core.shadow_component_instances.status
BEGIN TRY
ALTER TABLE dome_core.shadow_component_instances ADD CONSTRAINT CK_shadow_comp_status
    CHECK (status IN ('ACTIVO','INACTIVO','EN_REPARACION','DESECHADO','EN_STOCK'));
PRINT 'CK_shadow_comp_status -> OK';
END TRY BEGIN CATCH PRINT 'CK_shadow_comp_status SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 4. ai.action_proposals.proposal_type
BEGIN TRY
ALTER TABLE ai.action_proposals ADD CONSTRAINT CK_proposal_type
    CHECK (proposal_type IN ('mantenimiento_preventivo','mejora_proceso','optimizacion_oee','calidad','seguridad','logistica','coste'));
PRINT 'CK_proposal_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_proposal_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 5. ai.decision_rationales.decision_type
BEGIN TRY
ALTER TABLE ai.decision_rationales ADD CONSTRAINT CK_decision_type
    CHECK (decision_type IN ('parameter_change','preventive_action','quality_alert','schedule_change','resource_allocation'));
PRINT 'CK_decision_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_decision_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 6. ai.user_memory.memory_type
BEGIN TRY
ALTER TABLE ai.user_memory ADD CONSTRAINT CK_memory_type
    CHECK (memory_type IN ('session_log','shared','personal','system','feedback'));
PRINT 'CK_memory_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_memory_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 7. dome_core.cupula_audit_log.action_type
BEGIN TRY
ALTER TABLE dome_core.cupula_audit_log ADD CONSTRAINT CK_cupula_audit_action
    CHECK (action_type IN ('SCOPE_INITIALIZED','SCOPE_MODIFIED','SCOPE_DELETED','QUORUM_APPROVED','QUORUM_REJECTED','ESCALATION','CONFIG_CHANGED'));
PRINT 'CK_cupula_audit_action -> OK';
END TRY BEGIN CATCH PRINT 'CK_cupula_audit_action SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 8. dome_core.notifications.entity_type
BEGIN TRY
ALTER TABLE dome_core.notifications ADD CONSTRAINT CK_notification_entity_type
    CHECK (entity_type IN ('component','die','him','machine','meeting','product','purchase','rrhh','suggestion','work_order','quality','maintenance','production','logistics'));
PRINT 'CK_notification_entity_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_notification_entity_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 9. dome_iam.permissions.resource_type
BEGIN TRY
ALTER TABLE dome_iam.permissions ADD CONSTRAINT CK_permission_resource_type
    CHECK (resource_type IN ('audit','dome','gmao','maintenance','masters','stock','engineering','quality','production','rrhh','commercial','procurement','logistics'));
PRINT 'CK_permission_resource_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_permission_resource_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 10. dome_sec.aegis_alerts.alert_type
BEGIN TRY
ALTER TABLE dome_sec.aegis_alerts ADD CONSTRAINT CK_aegis_alert_type
    CHECK (alert_type IN ('HONEYPOT_BREACH','SQL_INJECTION','XSS_ATTEMPT','BRUTE_FORCE','PRIVILEGE_ESCALATION','DATA_EXFILTRATION','ANOMALY'));
PRINT 'CK_aegis_alert_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_aegis_alert_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 11. dome_sec.ddl_audit_log.event_type
BEGIN TRY
ALTER TABLE dome_sec.ddl_audit_log ADD CONSTRAINT CK_ddl_event_type
    CHECK (event_type IN ('ALTER_PROCEDURE','ALTER_TABLE','ALTER_TRIGGER','ALTER_VIEW','CREATE_PROCEDURE','CREATE_TABLE','CREATE_TRIGGER','CREATE_VIEW','CREATE_INDEX','DROP_INDEX','DROP_PROCEDURE','DROP_TABLE','DROP_TRIGGER','DROP_VIEW'));
PRINT 'CK_ddl_event_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_ddl_event_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 12. dome_sec.ddl_audit_log.object_type
BEGIN TRY
ALTER TABLE dome_sec.ddl_audit_log ADD CONSTRAINT CK_ddl_object_type
    CHECK (object_type IN ('INDEX','PROCEDURE','TABLE','TRIGGER','VIEW','FUNCTION','SCHEMA'));
PRINT 'CK_ddl_object_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_ddl_object_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 13. dome_sec.permission_changes.change_type
BEGIN TRY
ALTER TABLE dome_sec.permission_changes ADD CONSTRAINT CK_perm_change_type
    CHECK (change_type IN ('access_grant','access_revoke','role_change','password_reset','account_lock','account_unlock'));
PRINT 'CK_perm_change_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_perm_change_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 14. dome_sec.vulnerability_scans.scan_type
BEGIN TRY
ALTER TABLE dome_sec.vulnerability_scans ADD CONSTRAINT CK_vuln_scan_type
    CHECK (scan_type IN ('application','database','infrastructure','network','web'));
PRINT 'CK_vuln_scan_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_vuln_scan_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 15. dome_core.survival_journal.operation_type
BEGIN TRY
ALTER TABLE dome_core.survival_journal ADD CONSTRAINT CK_survival_op_type
    CHECK (operation_type IN ('INSERT','UPDATE','DELETE','MERGE','TRUNCATE'));
PRINT 'CK_survival_op_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_survival_op_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 16. engineering.dies.ownership_type
BEGIN TRY
ALTER TABLE engineering.dies ADD CONSTRAINT CK_die_ownership_type
    CHECK (ownership_type IN ('customer','own','shared','leased'));
PRINT 'CK_die_ownership_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_die_ownership_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 17. ai.vision_defect_patterns.defect_type
BEGIN TRY
ALTER TABLE ai.vision_defect_patterns ADD CONSTRAINT CK_vision_defect_type
    CHECK (defect_type IN ('burr','corrosion','crack','dimensional_error','material_defect','misalignment','packaging_damage','scratch','surface_roughness','wear_pattern'));
PRINT 'CK_vision_defect_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_vision_defect_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 18. costing.machining_rate_factors.operation_type
BEGIN TRY
ALTER TABLE costing.machining_rate_factors ADD CONSTRAINT CK_rate_operation_type
    CHECK (operation_type IN ('acabado','desbaste','edm_hilo','edm_penetracion','edm_wire','finish_mill','fitting','metro','prep_raw','prog_cnc','prog_edm','rectificado','taladrado'));
PRINT 'CK_rate_operation_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_rate_operation_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 19. costing.machining_rate_factors.machine_type
BEGIN TRY
ALTER TABLE costing.machining_rate_factors ADD CONSTRAINT CK_rate_machine_type
    CHECK (machine_type IN ('bench','cam_station','cmm','cnc_3ejes','cnc_5ejes','cnc_mill','edm_hilo','edm_penetracion','edm_wire','rectificadora','saw'));
PRINT 'CK_rate_machine_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_rate_machine_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 20. ai.conversations.context_type (empty table, define expected values)
BEGIN TRY
ALTER TABLE ai.conversations ADD CONSTRAINT CK_conv_context_type
    CHECK (context_type IN ('maintenance','production','quality','engineering','commercial','general','rrhh'));
PRINT 'CK_conv_context_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_conv_context_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 21. ai.decision_rationales.entity_type
BEGIN TRY
ALTER TABLE ai.decision_rationales ADD CONSTRAINT CK_rationale_entity_type
    CHECK (entity_type IN ('machine','die','product','order','process','maintenance','quality'));
PRINT 'CK_rationale_entity_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_rationale_entity_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 22. ai.action_proposals.target_entity_type
BEGIN TRY
ALTER TABLE ai.action_proposals ADD CONSTRAINT CK_action_target_entity_type
    CHECK (target_entity_type IN ('machine','die','product','order','process','maintenance','quality','production'));
PRINT 'CK_action_target_entity_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_action_target_entity_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 23. ai.norm_alerts.target_entity_type
BEGIN TRY
ALTER TABLE ai.norm_alerts ADD CONSTRAINT CK_norm_target_entity_type
    CHECK (target_entity_type IN ('machine','die','product','order','process','maintenance','quality','production'));
PRINT 'CK_norm_target_entity_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_norm_target_entity_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 24. commercial.quotations_v2.die_type
BEGIN TRY
ALTER TABLE commercial.quotations_v2 ADD CONSTRAINT CK_quotation_die_type
    CHECK (die_type IN ('progressive','transfer','compound','forming','blanking','deep_drawing'));
PRINT 'CK_quotation_die_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_quotation_die_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 25. commercial.dna_match_criteria.process_type
BEGIN TRY
ALTER TABLE commercial.dna_match_criteria ADD CONSTRAINT CK_dna_process_type
    CHECK (process_type IN ('progressive','transfer','compound','forming','blanking','deep_drawing'));
PRINT 'CK_dna_process_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_dna_process_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 26-30: More important status columns on operational tables

-- 26. engineering.feasibility_studies.required_press_type
BEGIN TRY
ALTER TABLE engineering.feasibility_studies ADD CONSTRAINT CK_feas_press_type
    CHECK (required_press_type IN ('mechanical','hydraulic','servo','transfer','progressive'));
PRINT 'CK_feas_press_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_feas_press_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 27. engineering.material_certificates.coating_type
BEGIN TRY
ALTER TABLE engineering.material_certificates ADD CONSTRAINT CK_matcert_coating_type
    CHECK (coating_type IN ('zinc','galvanized','chrome','nickel','tin','none','anodized','e_coat','powder_coat'));
PRINT 'CK_matcert_coating_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_matcert_coating_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 28. integration.ai_interactions.context_scope_type
BEGIN TRY
ALTER TABLE integration.ai_interactions ADD CONSTRAINT CK_ai_context_scope_type
    CHECK (context_scope_type IN ('machine','die','product','order','global','maintenance','quality','production'));
PRINT 'CK_ai_context_scope_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_ai_context_scope_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 29. integration.ai_interactions.context_entity_type
BEGIN TRY
ALTER TABLE integration.ai_interactions ADD CONSTRAINT CK_ai_context_entity_type
    CHECK (context_entity_type IN ('machine','die','product','order','work_order','component','staff'));
PRINT 'CK_ai_context_entity_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_ai_context_entity_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 30. integration.email_index.linked_entity_type
BEGIN TRY
ALTER TABLE integration.email_index ADD CONSTRAINT CK_email_linked_entity_type
    CHECK (linked_entity_type IN ('work_order','purchase_order','quotation','claim','supplier','customer','project'));
PRINT 'CK_email_linked_entity_type -> OK';
END TRY BEGIN CATCH PRINT 'CK_email_linked_entity_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

PRINT '';
PRINT '=== Migration 114 COMPLETE ===';
PRINT 'Finished at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);
GO
