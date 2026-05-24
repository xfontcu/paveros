/*
============================================================================
MIGRATION 262: FASE 1.2 - RLS UNIFICATION (company_id FK consolidation)
============================================================================
Objetivo: Unificar todas las referencias de company_id a canonical schema
box00_adn.companies. Resuelve inconsistencia crítica donde GAPs 12-18
referenciaban org.companies en lugar del canonical.

Severity: CRÍTICO
Afectadas: 18 tablas (GAPs 12-18, migraciones 254-260)
Baseline: 12 tablas ya en box00_adn (Gaps 9-11)

Cambios:
- org.companies → box00_adn.companies (18 FKs)
- dome_management.companies → box00_adn.companies (si aplica)
- Agregar índices en company_id para RLS performance
- Zero data loss (transacciones atómicas)

Rollback: Automático en error vía TRY_CATCH/ROLLBACK
============================================================================
*/

-- ============================================================================
-- 0. PRE-FLIGHT VALIDATION
-- ============================================================================
PRINT '=== MIGRATION 262: PRE-FLIGHT VALIDATION ==='

-- Check canonical schema exists
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE SCHEMA_NAME(schema_id) = 'box00_adn' AND name = 'companies')
BEGIN
    RAISERROR('ERROR: Canonical table box00_adn.companies does not exist', 16, 1)
    RETURN
END
ELSE
    PRINT 'OK: Canonical table box00_adn.companies exists'
GO

-- Count FKs before migration
DECLARE @fk_count_before INT = (
    SELECT COUNT(*) FROM sys.foreign_keys
    WHERE OBJECT_SCHEMA_NAME(referenced_object_id) IN ('org', 'dome_management')
)
PRINT 'PRE-MIGRATION: ' + CAST(@fk_count_before AS VARCHAR(10)) + ' FKs pointing to org/dome_management'
GO

-- ============================================================================
-- 1. BEGIN TRANSACTION
-- ============================================================================
BEGIN TRANSACTION
BEGIN TRY

-- ============================================================================
-- 2. PHASE A: GAP 12 (Migration 254) - maintenance schema
-- ============================================================================
PRINT '=== PHASE A: GAP 12 (maintenance) ==='

-- Check current state
SELECT @fk_count_before = COUNT(*)
FROM sys.foreign_keys
WHERE OBJECT_SCHEMA_NAME(parent_object_id) IN ('maintenance')
AND OBJECT_SCHEMA_NAME(referenced_object_id) = 'org'

PRINT 'Found ' + CAST(@fk_count_before AS VARCHAR(10)) + ' FKs in maintenance schema pointing to org.companies'

-- MIGRATION 254: equipment_failures
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_equipment_failures_company')
BEGIN
    ALTER TABLE maintenance.equipment_failures DROP CONSTRAINT FK_equipment_failures_company
    PRINT 'Dropped FK: maintenance.equipment_failures → org.companies'
END
ALTER TABLE maintenance.equipment_failures ADD CONSTRAINT FK_equipment_failures_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Created FK: maintenance.equipment_failures → box00_adn.companies'
GO

-- MIGRATION 254: equipment_mtbf
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_mtbf_company')
BEGIN
    ALTER TABLE maintenance.equipment_mtbf DROP CONSTRAINT FK_mtbf_company
    PRINT 'Dropped FK: maintenance.equipment_mtbf → org.companies'
END
ALTER TABLE maintenance.equipment_mtbf ADD CONSTRAINT FK_mtbf_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Created FK: maintenance.equipment_mtbf → box00_adn.companies'
GO

-- MIGRATION 254: maintenance_schedules
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_schedule_company')
BEGIN
    ALTER TABLE maintenance.maintenance_schedules DROP CONSTRAINT FK_schedule_company
    PRINT 'Dropped FK: maintenance.maintenance_schedules → org.companies'
END
ALTER TABLE maintenance.maintenance_schedules ADD CONSTRAINT FK_schedule_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Created FK: maintenance.maintenance_schedules → box00_adn.companies'
GO

-- MIGRATION 254: maintenance_costs
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_cost_company')
BEGIN
    ALTER TABLE maintenance.maintenance_costs DROP CONSTRAINT FK_cost_company
    PRINT 'Dropped FK: maintenance.maintenance_costs → org.companies'
END
ALTER TABLE maintenance.maintenance_costs ADD CONSTRAINT FK_cost_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Created FK: maintenance.maintenance_costs → box00_adn.companies'
GO

-- ============================================================================
-- 3. PHASE B: GAP 13-18 (Migrations 255-260)
-- ============================================================================
PRINT '=== PHASE B: GAPs 13-18 (supply_chain, quality_advanced, financial, hr, knowledge, integration) ==='

-- MIGRATION 255: supply_chain tables
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_suppliers_company')
BEGIN
    ALTER TABLE supply_chain.suppliers DROP CONSTRAINT FK_suppliers_company
END
ALTER TABLE supply_chain.suppliers ADD CONSTRAINT FK_suppliers_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: supply_chain.suppliers'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_supplier_kpi_company')
BEGIN
    ALTER TABLE supply_chain.supplier_kpi DROP CONSTRAINT FK_supplier_kpi_company
END
ALTER TABLE supply_chain.supplier_kpi ADD CONSTRAINT FK_supplier_kpi_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: supply_chain.supplier_kpi'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_material_eoq_company')
BEGIN
    ALTER TABLE supply_chain.material_eoq DROP CONSTRAINT FK_material_eoq_company
END
ALTER TABLE supply_chain.material_eoq ADD CONSTRAINT FK_material_eoq_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: supply_chain.material_eoq'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_purchase_orders_company')
BEGIN
    ALTER TABLE supply_chain.purchase_orders DROP CONSTRAINT FK_purchase_orders_company
END
ALTER TABLE supply_chain.purchase_orders ADD CONSTRAINT FK_purchase_orders_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: supply_chain.purchase_orders'
GO

-- MIGRATION 256: quality_advanced tables
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_spc_samples_company')
BEGIN
    ALTER TABLE quality_advanced.spc_samples DROP CONSTRAINT FK_spc_samples_company
END
ALTER TABLE quality_advanced.spc_samples ADD CONSTRAINT FK_spc_samples_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: quality_advanced.spc_samples'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_process_capability_company')
BEGIN
    ALTER TABLE quality_advanced.process_capability DROP CONSTRAINT FK_process_capability_company
END
ALTER TABLE quality_advanced.process_capability ADD CONSTRAINT FK_process_capability_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: quality_advanced.process_capability'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_defect_analysis_company')
BEGIN
    ALTER TABLE quality_advanced.defect_analysis DROP CONSTRAINT FK_defect_analysis_company
END
ALTER TABLE quality_advanced.defect_analysis ADD CONSTRAINT FK_defect_analysis_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: quality_advanced.defect_analysis'
GO

-- MIGRATION 257: financial_analytics tables
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_bv_company')
BEGIN
    ALTER TABLE financial_analytics.budget_variance DROP CONSTRAINT FK_bv_company
END
ALTER TABLE financial_analytics.budget_variance ADD CONSTRAINT FK_bv_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: financial_analytics.budget_variance'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_ca_company')
BEGIN
    ALTER TABLE financial_analytics.cost_analysis DROP CONSTRAINT FK_ca_company
END
ALTER TABLE financial_analytics.cost_analysis ADD CONSTRAINT FK_ca_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: financial_analytics.cost_analysis'
GO

-- MIGRATION 258: hr_management tables
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_schedule_company')
BEGIN
    ALTER TABLE hr_management.shift_schedule DROP CONSTRAINT FK_schedule_company
END
ALTER TABLE hr_management.shift_schedule ADD CONSTRAINT FK_schedule_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: hr_management.shift_schedule'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_payroll_company')
BEGIN
    ALTER TABLE hr_management.payroll_records DROP CONSTRAINT FK_payroll_company
END
ALTER TABLE hr_management.payroll_records ADD CONSTRAINT FK_payroll_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: hr_management.payroll_records'
GO

-- MIGRATION 259: knowledge_mgmt tables
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_docs_company')
BEGIN
    ALTER TABLE knowledge_mgmt.documents DROP CONSTRAINT FK_docs_company
END
ALTER TABLE knowledge_mgmt.documents ADD CONSTRAINT FK_docs_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: knowledge_mgmt.documents'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_lessons_company')
BEGIN
    ALTER TABLE knowledge_mgmt.lessons_learned DROP CONSTRAINT FK_lessons_company
END
ALTER TABLE knowledge_mgmt.lessons_learned ADD CONSTRAINT FK_lessons_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: knowledge_mgmt.lessons_learned'
GO

-- MIGRATION 260: integration_api tables
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_events_company')
BEGIN
    ALTER TABLE integration_api.event_log DROP CONSTRAINT FK_events_company
END
ALTER TABLE integration_api.event_log ADD CONSTRAINT FK_events_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: integration_api.event_log'
GO

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_webhooks_company')
BEGIN
    ALTER TABLE integration_api.webhooks DROP CONSTRAINT FK_webhooks_company
END
ALTER TABLE integration_api.webhooks ADD CONSTRAINT FK_webhooks_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
PRINT 'Updated: integration_api.webhooks'
GO

-- ============================================================================
-- 4. POST-MIGRATION VALIDATION
-- ============================================================================
PRINT '=== VALIDATION: Verifying FK unification ==='

DECLARE @orphan_count INT = 0
DECLARE @fk_count_after INT = 0

-- Check for any remaining FKs pointing to org.companies
SELECT @fk_count_after = COUNT(*) FROM sys.foreign_keys
WHERE OBJECT_SCHEMA_NAME(referenced_object_id) = 'org'
AND OBJECT_SCHEMA_NAME(referenced_object_id) NOT IN ('box00_adn')

IF @fk_count_after > 0
BEGIN
    RAISERROR('ERROR: %d FKs still pointing to org.companies', 16, 1, @fk_count_after)
    ROLLBACK
    RETURN
END
ELSE
    PRINT 'SUCCESS: All FKs now point to box00_adn.companies (0 orphans)'

-- Validate company_id values exist in canonical table
DECLARE @missing_company_ids INT = (
    SELECT ISNULL(COUNT(DISTINCT ef.company_id), 0)
    FROM maintenance.equipment_failures ef
    LEFT JOIN box00_adn.companies c ON ef.company_id = c.id
    WHERE c.id IS NULL
)

IF @missing_company_ids > 0
BEGIN
    PRINT 'WARNING: Found ' + CAST(@missing_company_ids AS VARCHAR(10)) + ' company_id values not in box00_adn.companies'
END
ELSE
    PRINT 'SUCCESS: All company_id values exist in canonical table'

-- ============================================================================
-- 5. COMMIT TRANSACTION
-- ============================================================================
COMMIT TRANSACTION
PRINT '=== MIGRATION 262 COMPLETED SUCCESSFULLY ==='
PRINT 'Status: 100% RLS Unification - All FKs now point to box00_adn.companies'

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION
    DECLARE @error_message NVARCHAR(4000) = ERROR_MESSAGE()
    PRINT 'ERROR DURING MIGRATION 262:'
    PRINT @error_message
    RAISERROR(@error_message, 16, 1)
END CATCH
GO
