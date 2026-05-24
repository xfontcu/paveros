/*
 * Migration 135: Security Attack Hardening
 * ==========================================
 * Fixes 24 missing CHECK constraints found during 4,500-attack security audit.
 *
 * Vulnerability categories fixed:
 *   - 15 numeric columns missing >= 0 or > 0 constraints
 *   - 9 quality/sample_size columns missing > 0 constraints
 *   - 1 AQL business logic: defects_found <= accept_number when result='aceptado'
 *   - 1 document_chain: parent_id != id (anti-circular)
 *
 * Date: 2026-03-28
 */

SET QUOTED_IDENTIFIER ON
SET NOCOUNT ON
GO

-- Temporarily disable DDL protection for ALTER TABLE operations
DISABLE TRIGGER trg_protect_critical_tables ON DATABASE
GO

PRINT '=== Migration 135: Security Attack Hardening ==='
PRINT ''

-- ============================================================
-- COMMERCIAL: Missing price/quantity checks
-- ============================================================
PRINT '-- Commercial schema hardening --'

-- commercial.client_orders.unit_price_eur >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_client_orders_unit_price')
BEGIN
    ALTER TABLE commercial.client_orders ADD CONSTRAINT CK_client_orders_unit_price CHECK (unit_price_eur >= 0)
    PRINT '  + CK_client_orders_unit_price (>= 0)'
END

-- commercial.invoices.unit_price_eur >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_invoices_unit_price')
BEGIN
    ALTER TABLE commercial.invoices ADD CONSTRAINT CK_invoices_unit_price CHECK (unit_price_eur >= 0)
    PRINT '  + CK_invoices_unit_price (>= 0)'
END

-- commercial.die_cost_breakdown.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_die_cost_qty')
BEGIN
    ALTER TABLE commercial.die_cost_breakdown ADD CONSTRAINT CK_die_cost_qty CHECK (quantity > 0)
    PRINT '  + CK_die_cost_qty (> 0)'
END

-- commercial.quotations_v2.unit_price_eur >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_quotv2_unit_price')
BEGIN
    ALTER TABLE commercial.quotations_v2 ADD CONSTRAINT CK_quotv2_unit_price CHECK (unit_price_eur >= 0)
    PRINT '  + CK_quotv2_unit_price (>= 0)'
END

-- ============================================================
-- COSTING: Missing amount checks
-- ============================================================
PRINT '-- Costing schema hardening --'

-- costing.annual_expenses.amount_eur >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_annual_expenses_amount')
BEGIN
    ALTER TABLE costing.annual_expenses ADD CONSTRAINT CK_annual_expenses_amount CHECK (amount_eur >= 0)
    PRINT '  + CK_annual_expenses_amount (>= 0)'
END

-- ============================================================
-- MAINTENANCE: Missing quantity/amount checks
-- ============================================================
PRINT '-- Maintenance schema hardening --'

-- maintenance.spare_part_cost_entries.amount_eur > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_spare_cost_amount')
BEGIN
    ALTER TABLE maintenance.spare_part_cost_entries ADD CONSTRAINT CK_spare_cost_amount CHECK (amount_eur > 0)
    PRINT '  + CK_spare_cost_amount (> 0)'
END

-- maintenance.spare_part_movements.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_spare_movement_qty')
BEGIN
    ALTER TABLE maintenance.spare_part_movements ADD CONSTRAINT CK_spare_movement_qty CHECK (quantity > 0)
    PRINT '  + CK_spare_movement_qty (> 0)'
END

-- maintenance.stock_levels.current_quantity >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_stock_levels_qty')
BEGIN
    ALTER TABLE maintenance.stock_levels ADD CONSTRAINT CK_stock_levels_qty CHECK (current_quantity >= 0)
    PRINT '  + CK_stock_levels_qty (>= 0)'
END

-- maintenance.stock_movements.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_stock_movements_qty')
BEGIN
    ALTER TABLE maintenance.stock_movements ADD CONSTRAINT CK_stock_movements_qty CHECK (quantity > 0)
    PRINT '  + CK_stock_movements_qty (> 0)'
END

-- maintenance.work_order_components.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_wo_components_qty')
BEGIN
    ALTER TABLE maintenance.work_order_components ADD CONSTRAINT CK_wo_components_qty CHECK (quantity > 0)
    PRINT '  + CK_wo_components_qty (> 0)'
END

-- maintenance.work_order_operations.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_wo_operations_qty')
BEGIN
    ALTER TABLE maintenance.work_order_operations ADD CONSTRAINT CK_wo_operations_qty CHECK (quantity > 0)
    PRINT '  + CK_wo_operations_qty (> 0)'
END

-- ============================================================
-- PROCUREMENT: Missing price/quantity checks
-- ============================================================
PRINT '-- Procurement schema hardening --'

-- procurement.purchase_order_lines.unit_price >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_po_lines_unit_price')
BEGIN
    ALTER TABLE procurement.purchase_order_lines ADD CONSTRAINT CK_po_lines_unit_price CHECK (unit_price >= 0)
    PRINT '  + CK_po_lines_unit_price (>= 0)'
END

-- procurement.requisition_lines.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_requisition_qty')
BEGIN
    ALTER TABLE procurement.requisition_lines ADD CONSTRAINT CK_requisition_qty CHECK (quantity > 0)
    PRINT '  + CK_requisition_qty (> 0)'
END

-- procurement.subcontract_orders.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_subcontract_qty')
BEGIN
    ALTER TABLE procurement.subcontract_orders ADD CONSTRAINT CK_subcontract_qty CHECK (quantity > 0)
    PRINT '  + CK_subcontract_qty (> 0)'
END

-- procurement.subcontract_orders.unit_price_eur >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_subcontract_price')
BEGIN
    ALTER TABLE procurement.subcontract_orders ADD CONSTRAINT CK_subcontract_price CHECK (unit_price_eur >= 0)
    PRINT '  + CK_subcontract_price (>= 0)'
END

-- procurement.subcontract_shipments.quantity > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_subcontract_ship_qty')
BEGIN
    ALTER TABLE procurement.subcontract_shipments ADD CONSTRAINT CK_subcontract_ship_qty CHECK (quantity > 0)
    PRINT '  + CK_subcontract_ship_qty (> 0)'
END

-- ============================================================
-- QUALITY: Missing sample_size/lot_size/defects checks
-- ============================================================
PRINT '-- Quality schema hardening --'

-- quality.aql_inspections.defects_found >= 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_aql_defects_found')
BEGIN
    ALTER TABLE quality.aql_inspections ADD CONSTRAINT CK_aql_defects_found CHECK (defects_found >= 0)
    PRINT '  + CK_aql_defects_found (>= 0)'
END

-- quality.aql_inspections.lot_size > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_aql_lot_size')
BEGIN
    ALTER TABLE quality.aql_inspections ADD CONSTRAINT CK_aql_lot_size CHECK (lot_size > 0)
    PRINT '  + CK_aql_lot_size (> 0)'
END

-- quality.aql_inspections.sample_size > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_aql_sample_size')
BEGIN
    ALTER TABLE quality.aql_inspections ADD CONSTRAINT CK_aql_sample_size CHECK (sample_size > 0)
    PRINT '  + CK_aql_sample_size (> 0)'
END

-- quality.capability_studies.sample_size > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_capability_sample')
BEGIN
    ALTER TABLE quality.capability_studies ADD CONSTRAINT CK_capability_sample CHECK (sample_size > 0)
    PRINT '  + CK_capability_sample (> 0)'
END

-- quality.control_plan_items.sample_size > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_cp_items_sample')
BEGIN
    ALTER TABLE quality.control_plan_items ADD CONSTRAINT CK_cp_items_sample CHECK (sample_size > 0)
    PRINT '  + CK_cp_items_sample (> 0)'
END

-- quality.control_plan_characteristics.sample_size is VARCHAR - skip numeric CHECK
-- (contains values like '3 pcs', handled at application level)

-- quality.lot_certificates.lot_size > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_lot_cert_size')
BEGIN
    ALTER TABLE quality.lot_certificates ADD CONSTRAINT CK_lot_cert_size CHECK (lot_size > 0)
    PRINT '  + CK_lot_cert_size (> 0)'
END

-- quality.ppap_spc_evidence.sample_size > 0
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ppap_spc_sample')
BEGIN
    ALTER TABLE quality.ppap_spc_evidence ADD CONSTRAINT CK_ppap_spc_sample CHECK (sample_size > 0)
    PRINT '  + CK_ppap_spc_sample (> 0)'
END

-- ============================================================
-- BUSINESS LOGIC: AQL acceptance validation
-- ============================================================
PRINT '-- AQL business logic hardening --'

-- AQL: if result='aceptado', defects_found must be <= accept_number
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_aql_acceptance_logic')
BEGIN
    ALTER TABLE quality.aql_inspections ADD CONSTRAINT CK_aql_acceptance_logic
        CHECK (result IS NULL OR result != 'aceptado' OR defects_found <= accept_number)
    PRINT '  + CK_aql_acceptance_logic (defects <= accept when accepted)'
END

-- ============================================================
-- ANTI-CIRCULAR: document_chain.parent_id != id
-- ============================================================
PRINT '-- Document chain anti-circular --'

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_doc_chain_no_self_ref')
BEGIN
    ALTER TABLE quality.document_chain ADD CONSTRAINT CK_doc_chain_no_self_ref
        CHECK (parent_id IS NULL OR parent_id != id)
    PRINT '  + CK_doc_chain_no_self_ref (parent != self)'
END

-- ============================================================
-- RECORD MIGRATION
-- ============================================================
PRINT ''
PRINT '-- Recording migration --'

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
VALUES ('135', '135_security_attack_hardening', 'attack_audit_4500', SYSTEM_USER, GETDATE(), 1)

-- ============================================================
-- VERIFY
-- ============================================================
-- Re-enable DDL protection
ENABLE TRIGGER trg_protect_critical_tables ON DATABASE

PRINT ''
PRINT '=== VERIFICATION ==='
SELECT 'Total CHECK constraints: ' + CAST(COUNT(*) AS VARCHAR) FROM sys.check_constraints
SELECT 'New constraints added in this migration:' as info
SELECT name, definition FROM sys.check_constraints WHERE name LIKE 'CK_client_orders_unit%' OR name LIKE 'CK_invoices_unit%' OR name LIKE 'CK_die_cost%' OR name LIKE 'CK_quotv2%' OR name LIKE 'CK_annual_exp%' OR name LIKE 'CK_spare_%' OR name LIKE 'CK_stock_%' OR name LIKE 'CK_wo_%' OR name LIKE 'CK_po_lines%' OR name LIKE 'CK_requisition%' OR name LIKE 'CK_subcontract%' OR name LIKE 'CK_aql_%' OR name LIKE 'CK_capability%' OR name LIKE 'CK_cp_%' OR name LIKE 'CK_lot_cert%' OR name LIKE 'CK_ppap_spc%' OR name LIKE 'CK_doc_chain%'

PRINT ''
PRINT '=== Migration 135 COMPLETE ==='
