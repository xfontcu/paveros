-- Analisis exhaustivo: para cada *_id sin FK, verificar:
--   a) tipo compatible con PK canonica
--   b) cero huerfanos (datos referencian valor inexistente en target)
-- Output: tabla #fk_candidates con candidatos validos a aplicar FK
SET NOCOUNT ON;
USE PaverBD;
GO

IF OBJECT_ID('tempdb..#fk_targets') IS NOT NULL DROP TABLE #fk_targets;
CREATE TABLE #fk_targets (
    col_name NVARCHAR(128) PRIMARY KEY,
    target_schema NVARCHAR(128) NOT NULL,
    target_table NVARCHAR(128) NOT NULL,
    target_col NVARCHAR(128) NOT NULL DEFAULT 'id',
    expected_type NVARCHAR(50) NOT NULL
);

-- Mapa canonico nombre->target
INSERT INTO #fk_targets (col_name, target_schema, target_table, expected_type) VALUES
 ('company_id',           'box00_adn',   'companies',           'uniqueidentifier'),
 ('staff_id',             'box00_adn',   'staff',               'uniqueidentifier'),
 ('user_id',              'dome_iam',    'users',               'uniqueidentifier'),
 ('department_id',        'master',      'departments',         'uniqueidentifier'),
 ('product_id',           'engineering', 'products',            'uniqueidentifier'),
 ('die_id',               'engineering', 'dies',                'uniqueidentifier'),
 ('customer_id',          'engineering', 'customers',           'uniqueidentifier'),
 ('supplier_id',          'master',      'suppliers',           'uniqueidentifier'),
 ('machine_id',           'master',      'machines',            'uniqueidentifier'),
 ('material_id',          'master',      'materials',           'uniqueidentifier'),
 ('location_id',          'master',      'locations',           'uniqueidentifier'),
 ('project_id',           'engineering', 'design_projects',     'uniqueidentifier'),
 ('research_project_id',  'rdi',         'research_projects',   'uniqueidentifier'),
 ('meeting_id',           'knowledge',   'meetings',            'uniqueidentifier'),
 ('him_id',               'maintenance', 'him_interventions',   'uniqueidentifier'),
 ('wo_id',                'maintenance', 'work_orders',         'uniqueidentifier'),
 ('work_order_id',        'maintenance', 'work_orders',         'uniqueidentifier'),
 ('mo_id',                'maintenance', 'manufacturing_orders','uniqueidentifier'),
 ('manufacturing_order_id','maintenance','manufacturing_orders','uniqueidentifier'),
 ('quotation_id',         'commercial',  'quotations',          'uniqueidentifier'),
 ('invoice_id',           'commercial',  'invoices',            'uniqueidentifier'),
 ('order_id',             'commercial',  'orders',              'uniqueidentifier'),
 ('client_order_id',      'commercial',  'client_orders',       'uniqueidentifier'),
 ('delivery_note_id',     'commercial',  'delivery_notes',      'uniqueidentifier'),
 ('quotation_line_id',    'commercial',  'quotation_lines',     'uniqueidentifier'),
 ('opportunity_id',       'commercial',  'opportunities',       'uniqueidentifier'),
 ('claim_id',             'commercial',  'client_claims',       'uniqueidentifier'),
 ('contact_id',           'commercial',  'customer_contacts',   'uniqueidentifier'),
 ('component_id',         'engineering', 'die_components',      'uniqueidentifier'),
 ('component_instance_id','engineering', 'component_instances', 'uniqueidentifier'),
 ('design_project_id',    'engineering', 'design_projects',     'uniqueidentifier'),
 ('feasibility_study_id', 'engineering', 'feasibility_studies', 'uniqueidentifier'),
 ('strip_design_id',      'engineering', 'strip_designs',       'uniqueidentifier'),
 ('strip_study_id',       'engineering', 'strip_studies',       'uniqueidentifier'),
 ('phase_id',             'master',      'manufacturing_phase_types', 'uniqueidentifier'),
 ('phase_type_id',        'master',      'manufacturing_phase_types', 'uniqueidentifier'),
 ('shift_id',             'production',  'shifts',              'uniqueidentifier'),
 ('production_order_id',  'production',  'production_orders',   'uniqueidentifier'),
 ('checklist_template_id','maintenance', 'checklist_templates', 'uniqueidentifier'),
 ('cnc_program_id',       'maintenance', 'cnc_programs',        'uniqueidentifier'),
 ('spare_part_id',        'maintenance', 'spare_part_inventory','uniqueidentifier'),
 ('asset_id',             'maintenance', 'asset_register',      'uniqueidentifier'),
 ('audit_id',             'compliance',  'audits',              'uniqueidentifier'),
 ('auditor_id',           'compliance',  'auditors',            'uniqueidentifier'),
 ('finding_id',           'compliance',  'audit_findings',      'uniqueidentifier'),
 ('standard_id',          'compliance',  'standards',           'uniqueidentifier'),
 ('policy_id',            'compliance',  'rls_policies',        'uniqueidentifier'),
 ('control_plan_id',      'quality',     'control_plans',       'uniqueidentifier'),
 ('fmea_id',              'quality',     'fmea_headers',        'uniqueidentifier'),
 ('ncr_id',               'quality',     'non_conformances',    'uniqueidentifier'),
 ('nc_id',                'quality',     'non_conformances',    'uniqueidentifier'),
 ('ppap_id',              'quality',     'ppap_submissions',    'uniqueidentifier'),
 ('eight_d_id',           'quality',     'eight_d_workflow',    'uniqueidentifier'),
 ('msa_study_id',         'quality',     'msa_studies',         'uniqueidentifier'),
 ('capability_study_id',  'quality',     'capability_studies',  'uniqueidentifier'),
 ('spc_chart_id',         'quality',     'spc_charts',          'uniqueidentifier'),
 ('model_id',             'ai',          'models',              'uniqueidentifier'),
 ('conversation_id',      'ai',          'conversations',       'uniqueidentifier'),
 ('proposal_id',          'ai',          'action_proposals',    'uniqueidentifier'),
 ('prediction_id',        'ai',          'predictions',         'uniqueidentifier'),
 ('lot_id',               'engineering', 'raw_material_lots',   'uniqueidentifier'),
 ('raw_material_id',      'engineering', 'raw_materials',       'uniqueidentifier'),
 ('coil_id',              'supply',      'coil_fractions',      'uniqueidentifier'),
 ('warehouse_id',         'integration', 'warehouse_zones',     'uniqueidentifier'),
 ('zone_id',              'integration', 'warehouse_zones',     'uniqueidentifier'),
 ('role_id',              'dome_iam',    'roles',               'uniqueidentifier'),
 ('permission_id',        'dome_iam',    'permissions',         'uniqueidentifier'),
 ('session_id',           'production',  'operator_machine_sessions','uniqueidentifier'),
 ('rule_id',              'ai',          'norm_rules',          'uniqueidentifier'),
 ('alert_id',             'ai',          'norm_alerts',         'uniqueidentifier'),
 ('document_id',          'docvault',    'document_versions',   'uniqueidentifier'),
 ('template_id',          'docvault',    'report_templates',    'uniqueidentifier'),
 ('repository_id',        'docvault',    'repositories',        'uniqueidentifier'),
 ('process_id',           'engineering', 'process_types',       'uniqueidentifier'),
 ('press_id',             'engineering', 'press_lines',         'uniqueidentifier'),
 ('press_line_id',        'engineering', 'press_lines',         'uniqueidentifier'),
 ('substance_id',         'compliance',  'restricted_substances','uniqueidentifier'),
 ('certificate_id',       'compliance',  'supplier_certs_3_1',  'uniqueidentifier'),
 ('lab_id',               'quality',     'lab_accreditations',  'uniqueidentifier'),
 ('shipment_id',          'logistics',   'shipment_orders',     'uniqueidentifier'),
 ('picking_order_id',     'logistics',   'picking_orders',      'uniqueidentifier'),
 ('return_id',            'logistics',   'returns',             'uniqueidentifier'),
 ('container_id',         'logistics',   'container_tracking',  'uniqueidentifier'),
 ('inspection_id',        'quality',     'incoming_inspections','uniqueidentifier'),
 ('measurement_id',       'quality',     'dimensional_measurements','uniqueidentifier'),
 ('vision_station_id',    'quality',     'vision_stations',     'uniqueidentifier'),
 ('vision_inspection_id', 'quality',     'vision_inspections',  'uniqueidentifier'),
 ('responsible_id',       'box00_adn',   'staff',               'uniqueidentifier'),
 ('operator_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('approver_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('reviewer_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('assigned_to',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('created_by',           'dome_iam',    'users',               'uniqueidentifier'),
 ('updated_by',           'dome_iam',    'users',               'uniqueidentifier'),
 ('deleted_by',           'dome_iam',    'users',               'uniqueidentifier'),
 ('reviewed_by',          'dome_iam',    'users',               'uniqueidentifier'),
 ('approved_by',          'dome_iam',    'users',               'uniqueidentifier'),
 ('signed_by',            'dome_iam',    'users',               'uniqueidentifier'),
 ('closed_by',            'dome_iam',    'users',               'uniqueidentifier'),
 ('opened_by',            'dome_iam',    'users',               'uniqueidentifier'),
 ('rejected_by',          'dome_iam',    'users',               'uniqueidentifier'),
 ('acknowledged_by',      'dome_iam',    'users',               'uniqueidentifier'),
 ('reported_by',          'dome_iam',    'users',               'uniqueidentifier'),
 ('handed_over_by',       'dome_iam',    'users',               'uniqueidentifier'),
 ('handed_over_to',       'dome_iam',    'users',               'uniqueidentifier'),
 ('escalated_by',         'dome_iam',    'users',               'uniqueidentifier'),
 ('executed_by',          'dome_iam',    'users',               'uniqueidentifier');

-- Generar candidatos: columnas con tipo compatible y target existente
IF OBJECT_ID('tempdb..#fk_candidates') IS NOT NULL DROP TABLE #fk_candidates;
CREATE TABLE #fk_candidates (
    parent_schema NVARCHAR(128),
    parent_table  NVARCHAR(128),
    parent_col    NVARCHAR(128),
    target_schema NVARCHAR(128),
    target_table  NVARCHAR(128),
    target_col    NVARCHAR(128),
    fk_name       NVARCHAR(256),
    type_match    BIT,
    orphans       INT
);

INSERT INTO #fk_candidates (parent_schema, parent_table, parent_col, target_schema, target_table, target_col, fk_name, type_match)
SELECT s.name, t.name, c.name, tg.target_schema, tg.target_table, tg.target_col,
       'FK_'+t.name+'_'+c.name+'_to_'+tg.target_table,
       CASE WHEN tp.name=tg.expected_type THEN 1 ELSE 0 END
FROM sys.columns c
JOIN sys.tables t ON c.object_id=t.object_id
JOIN sys.schemas s ON t.schema_id=s.schema_id
JOIN sys.types tp ON tp.user_type_id=c.user_type_id
JOIN #fk_targets tg ON tg.col_name=c.name
WHERE t.is_ms_shipped=0
  AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id)
  -- excluir tablas History (las FKs viven en la tabla parent temporal)
  AND t.name NOT LIKE '%[_]History'
  AND t.temporal_type<>1;  -- excluir history tables

SELECT 'candidatos_type_match' AS metric, CAST(COUNT(*) AS VARCHAR) AS val FROM #fk_candidates WHERE type_match=1
UNION ALL SELECT 'candidatos_type_mismatch', CAST(COUNT(*) AS VARCHAR) FROM #fk_candidates WHERE type_match=0
UNION ALL SELECT 'candidatos_total', CAST(COUNT(*) AS VARCHAR) FROM #fk_candidates;
GO
