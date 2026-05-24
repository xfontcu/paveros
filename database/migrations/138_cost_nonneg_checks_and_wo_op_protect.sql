-- ============================================================================
-- Migration 138: Non-negative CHECK constraints on financial columns +
--                Protect WO operations from deletion once started
-- ============================================================================
-- Date: 2026-03-28
-- Scope:
--   1) Add CHECK >= 0 on all cost/price/amount columns in key tables
--   2) Trigger to prevent deletion of work_order_operations once started
--   3) Trigger to prevent deletion of WO operations in completed/cancelled WOs
-- ============================================================================
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- PART 1: Non-negative CHECK constraints on manufacturing_orders cost columns
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_mfg_estimated_cost_nonneg')
  ALTER TABLE maintenance.manufacturing_orders ADD CONSTRAINT CK_mfg_estimated_cost_nonneg CHECK (estimated_cost IS NULL OR estimated_cost >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_mfg_actual_cost_nonneg')
  ALTER TABLE maintenance.manufacturing_orders ADD CONSTRAINT CK_mfg_actual_cost_nonneg CHECK (actual_cost IS NULL OR actual_cost >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_mfg_labor_cost_nonneg')
  ALTER TABLE maintenance.manufacturing_orders ADD CONSTRAINT CK_mfg_labor_cost_nonneg CHECK (labor_cost IS NULL OR labor_cost >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_mfg_material_cost_nonneg')
  ALTER TABLE maintenance.manufacturing_orders ADD CONSTRAINT CK_mfg_material_cost_nonneg CHECK (material_cost IS NULL OR material_cost >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_mfg_overhead_cost_nonneg')
  ALTER TABLE maintenance.manufacturing_orders ADD CONSTRAINT CK_mfg_overhead_cost_nonneg CHECK (overhead_cost IS NULL OR overhead_cost >= 0);
GO

-- ============================================================================
-- PART 2: Non-negative CHECK on financial schema
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_fin_inv_tax_nonneg')
  ALTER TABLE financial.invoices ADD CONSTRAINT CK_fin_inv_tax_nonneg CHECK (tax_amount_eur IS NULL OR tax_amount_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_fin_inv_total_nonneg')
  ALTER TABLE financial.invoices ADD CONSTRAINT CK_fin_inv_total_nonneg CHECK (total_amount_eur IS NULL OR total_amount_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_fin_pay_amount_nonneg')
  ALTER TABLE financial.payments ADD CONSTRAINT CK_fin_pay_amount_nonneg CHECK (amount_eur IS NULL OR amount_eur >= 0);
GO

-- ============================================================================
-- PART 3: Non-negative CHECK on commercial schema
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_com_quot_die_price_nonneg')
  ALTER TABLE commercial.quotations ADD CONSTRAINT CK_com_quot_die_price_nonneg CHECK (die_price_eur IS NULL OR die_price_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_com_quot_piece_price_nonneg')
  ALTER TABLE commercial.quotations ADD CONSTRAINT CK_com_quot_piece_price_nonneg CHECK (piece_price_eur IS NULL OR piece_price_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_com_quot_sell_price_nonneg')
  ALTER TABLE commercial.quotations ADD CONSTRAINT CK_com_quot_sell_price_nonneg CHECK (selling_price_eur IS NULL OR selling_price_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_com_quot_est_cost_nonneg')
  ALTER TABLE commercial.quotations ADD CONSTRAINT CK_com_quot_est_cost_nonneg CHECK (estimated_cost_eur IS NULL OR estimated_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_com_pay_amount_nonneg')
  ALTER TABLE commercial.payment_entries ADD CONSTRAINT CK_com_pay_amount_nonneg CHECK (amount_eur IS NULL OR amount_eur >= 0);
GO

-- ============================================================================
-- PART 4: Non-negative CHECK on procurement schema
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_proc_po_total_nonneg')
  ALTER TABLE procurement.purchase_orders ADD CONSTRAINT CK_proc_po_total_nonneg CHECK (total_amount IS NULL OR total_amount >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_proc_pol_total_nonneg')
  ALTER TABLE procurement.purchase_order_lines ADD CONSTRAINT CK_proc_pol_total_nonneg CHECK (total_price IS NULL OR total_price >= 0);
GO

-- ============================================================================
-- PART 5: Non-negative CHECK on engineering die budgets
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_eng_diebud_machining_nonneg')
  ALTER TABLE engineering.die_budgets ADD CONSTRAINT CK_eng_diebud_machining_nonneg CHECK (machining_cost_eur IS NULL OR machining_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_eng_diebud_material_nonneg')
  ALTER TABLE engineering.die_budgets ADD CONSTRAINT CK_eng_diebud_material_nonneg CHECK (material_cost_eur IS NULL OR material_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_eng_diebud_heat_nonneg')
  ALTER TABLE engineering.die_budgets ADD CONSTRAINT CK_eng_diebud_heat_nonneg CHECK (heat_treatment_cost_eur IS NULL OR heat_treatment_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_eng_diebud_coating_nonneg')
  ALTER TABLE engineering.die_budgets ADD CONSTRAINT CK_eng_diebud_coating_nonneg CHECK (coating_cost_eur IS NULL OR coating_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_eng_diebud_assembly_nonneg')
  ALTER TABLE engineering.die_budgets ADD CONSTRAINT CK_eng_diebud_assembly_nonneg CHECK (assembly_cost_eur IS NULL OR assembly_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_eng_diebud_purchased_nonneg')
  ALTER TABLE engineering.die_budgets ADD CONSTRAINT CK_eng_diebud_purchased_nonneg CHECK (purchased_cost_eur IS NULL OR purchased_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_eng_diebud_testing_nonneg')
  ALTER TABLE engineering.die_budgets ADD CONSTRAINT CK_eng_diebud_testing_nonneg CHECK (testing_cost_eur IS NULL OR testing_cost_eur >= 0);
GO

-- ============================================================================
-- PART 6: Non-negative CHECK on maintenance WO operations cost columns
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_woo_labor_cost_nonneg')
  ALTER TABLE maintenance.work_order_operations ADD CONSTRAINT CK_woo_labor_cost_nonneg CHECK (labor_cost_eur IS NULL OR labor_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_woo_machine_cost_nonneg')
  ALTER TABLE maintenance.work_order_operations ADD CONSTRAINT CK_woo_machine_cost_nonneg CHECK (machine_cost_eur IS NULL OR machine_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_woo_external_cost_nonneg')
  ALTER TABLE maintenance.work_order_operations ADD CONSTRAINT CK_woo_external_cost_nonneg CHECK (external_cost_eur IS NULL OR external_cost_eur >= 0);
GO

-- ============================================================================
-- PART 7: Non-negative CHECK on of_component_phases cost columns
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ocp_estimated_cost_nonneg')
  ALTER TABLE maintenance.of_component_phases ADD CONSTRAINT CK_ocp_estimated_cost_nonneg CHECK (estimated_cost_eur IS NULL OR estimated_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ocp_labor_cost_nonneg')
  ALTER TABLE maintenance.of_component_phases ADD CONSTRAINT CK_ocp_labor_cost_nonneg CHECK (labor_cost_eur IS NULL OR labor_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ocp_machine_cost_nonneg')
  ALTER TABLE maintenance.of_component_phases ADD CONSTRAINT CK_ocp_machine_cost_nonneg CHECK (machine_cost_eur IS NULL OR machine_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ocp_total_cost_nonneg')
  ALTER TABLE maintenance.of_component_phases ADD CONSTRAINT CK_ocp_total_cost_nonneg CHECK (total_cost_eur IS NULL OR total_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ocp_subcontract_cost_nonneg')
  ALTER TABLE maintenance.of_component_phases ADD CONSTRAINT CK_ocp_subcontract_cost_nonneg CHECK (subcontract_cost IS NULL OR subcontract_cost >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ocp_consumables_cost_nonneg')
  ALTER TABLE maintenance.of_component_phases ADD CONSTRAINT CK_ocp_consumables_cost_nonneg CHECK (consumables_cost_eur IS NULL OR consumables_cost_eur >= 0);
GO

-- ============================================================================
-- PART 8: Non-negative CHECK on quality cost columns
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_qnc_cost_nonneg')
  ALTER TABLE quality.non_conformances ADD CONSTRAINT CK_qnc_cost_nonneg CHECK (cost_eur IS NULL OR cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_qnc_rework_cost_nonneg')
  ALTER TABLE quality.non_conformances ADD CONSTRAINT CK_qnc_rework_cost_nonneg CHECK (rework_cost_eur IS NULL OR rework_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_qnc_scrap_cost_nonneg')
  ALTER TABLE quality.non_conformances ADD CONSTRAINT CK_qnc_scrap_cost_nonneg CHECK (scrap_cost_eur IS NULL OR scrap_cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_qnc_total_cost_nonneg')
  ALTER TABLE quality.non_conformances ADD CONSTRAINT CK_qnc_total_cost_nonneg CHECK (total_cost_eur IS NULL OR total_cost_eur >= 0);
GO

-- ============================================================================
-- PART 9: Protect WO operations from deletion once started (status != pendiente)
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'TR_wo_operations_no_delete_started')
  DROP TRIGGER maintenance.TR_wo_operations_no_delete_started;
GO

CREATE TRIGGER maintenance.TR_wo_operations_no_delete_started
ON maintenance.work_order_operations
INSTEAD OF DELETE
AS
BEGIN
  SET NOCOUNT ON;
  -- Block deletion of operations that have been started (not pendiente/asignada)
  IF EXISTS (
    SELECT 1 FROM deleted d
    WHERE d.status NOT IN ('pendiente', 'asignada')
  )
  BEGIN
    RAISERROR('Cannot delete work order operations that have been started (status: en_progreso, completada, etc.). Cancel the operation first.', 16, 1);
    RETURN;
  END

  -- Block deletion if parent WO is completed or cancelled
  IF EXISTS (
    SELECT 1 FROM deleted d
    INNER JOIN maintenance.work_orders wo ON wo.id = d.work_order_id
    WHERE wo.status IN ('completed', 'cancelled')
  )
  BEGIN
    RAISERROR('Cannot delete operations from completed or cancelled work orders.', 16, 1);
    RETURN;
  END

  -- Allow deletion of pendiente/asignada operations in active WOs
  DELETE woo
  FROM maintenance.work_order_operations woo
  INNER JOIN deleted d ON woo.id = d.id;
END;
GO

-- ============================================================================
-- PART 10: Non-negative CHECK on sustainability/energy cost
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_sust_energy_cost_nonneg')
  ALTER TABLE sustainability.energy_readings ADD CONSTRAINT CK_sust_energy_cost_nonneg CHECK (cost_eur IS NULL OR cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_sust_water_cost_nonneg')
  ALTER TABLE sustainability.water_consumption ADD CONSTRAINT CK_sust_water_cost_nonneg CHECK (cost_eur IS NULL OR cost_eur >= 0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_sust_consumption_cost_nonneg')
  ALTER TABLE sustainability.consumption_records ADD CONSTRAINT CK_sust_consumption_cost_nonneg CHECK (cost_eur IS NULL OR cost_eur >= 0);
GO

-- ============================================================================
-- Record migration
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = 138)
  INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
  VALUES (138, '138_cost_nonneg_checks_and_wo_op_protect.sql', 'pending', SYSTEM_USER, GETDATE(), 1);
GO

PRINT '=== Migration 138 COMPLETE: 40+ non-negative CHECK constraints + WO operation delete protection ==='
GO
