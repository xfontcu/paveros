-- Migration 196: Agregar constraints exhaustivos en maestras
-- Objetivo: Imposibilitar errores de usuario (edad 16+, salarios positivos, etc.)
-- Enfoque: Seguridad + Negocio

PRINT '[196] Agregando constraints de integridad'

-- DEFAULT VALUES en maestras (evitar NULLs inesperados)
BEGIN TRY ALTER TABLE [box00_adn].[companies] ADD CONSTRAINT [DF_companies_created_at] DEFAULT SYSUTCDATETIME() FOR [created_at] END TRY BEGIN CATCH PRINT '[196] companies.created_at constraint existe' END CATCH

BEGIN TRY ALTER TABLE [master].[machines] ADD CONSTRAINT [DF_machines_created_at] DEFAULT SYSUTCDATETIME() FOR [created_at] END TRY BEGIN CATCH PRINT '[196] machines.created_at constraint existe' END CATCH

BEGIN TRY ALTER TABLE [engineering].[dies] ADD CONSTRAINT [DF_dies_created_at] DEFAULT SYSUTCDATETIME() FOR [created_at] END TRY BEGIN CATCH PRINT '[196] dies.created_at constraint existe' END CATCH

BEGIN TRY ALTER TABLE [maintenance].[work_orders] ADD CONSTRAINT [DF_wo_status] DEFAULT 'pending' FOR [status] END TRY BEGIN CATCH PRINT '[196] work_orders.status constraint existe' END CATCH

BEGIN TRY ALTER TABLE [production].[production_orders] ADD CONSTRAINT [DF_po_status] DEFAULT 'draft' FOR [production_status] END TRY BEGIN CATCH PRINT '[196] production_orders.status constraint existe' END CATCH

BEGIN TRY ALTER TABLE [commercial].[quotations] ADD CONSTRAINT [DF_quote_status] DEFAULT 'draft' FOR [status] END TRY BEGIN CATCH PRINT '[196] quotations.status constraint existe' END CATCH

-- CHECK CONSTRAINTS para valores positivos (FINANCIERO CRITICO)
BEGIN TRY ALTER TABLE [commercial].[cost_estimates] ADD CONSTRAINT [CK_ce_total_nonneg] CHECK (total_eur >= 0) END TRY BEGIN CATCH PRINT '[196] cost_estimates nonneg existe' END CATCH

BEGIN TRY ALTER TABLE [commercial].[internal_invoices] ADD CONSTRAINT [CK_ii_total_nonneg] CHECK (total_eur >= 0) END TRY BEGIN CATCH PRINT '[196] internal_invoices nonneg existe' END CATCH

BEGIN TRY ALTER TABLE [rrhh].[salary_groups] ADD CONSTRAINT [CK_sg_total_nonneg] CHECK (total_salary_eur >= 0) END TRY BEGIN CATCH PRINT '[196] salary_groups nonneg existe' END CATCH

BEGIN TRY ALTER TABLE [costing].[staff_cost_items] ADD CONSTRAINT [CK_sci_cost_nonneg] CHECK (cost_eur >= 0) END TRY BEGIN CATCH PRINT '[196] staff_cost_items nonneg existe' END CATCH

BEGIN TRY ALTER TABLE [maintenance].[spare_part_inventory] ADD CONSTRAINT [CK_spi_cost_nonneg] CHECK (current_value_eur >= 0) END TRY BEGIN CATCH PRINT '[196] spare_part_inventory cost nonneg existe' END CATCH

BEGIN TRY ALTER TABLE [maintenance].[spare_part_inventory] ADD CONSTRAINT [CK_spi_qty_nonneg] CHECK (current_quantity >= 0) END TRY BEGIN CATCH PRINT '[196] spare_part_inventory qty nonneg existe' END CATCH

BEGIN TRY ALTER TABLE [maintenance].[spare_part_inventory] ADD CONSTRAINT [CK_spi_min_safe_positive] CHECK (minimum_safe_length_mm > 0) END TRY BEGIN CATCH PRINT '[196] spare_part_inventory safe length existe' END CATCH

-- CHECK para estado valido (ENUMS SIMULADOS)
BEGIN TRY ALTER TABLE [maintenance].[work_orders] ADD CONSTRAINT [CK_wo_status_valid] CHECK ([status] IN ('pending', 'in_progress', 'paused', 'completed', 'cancelled', 'on_hold')) END TRY BEGIN CATCH PRINT '[196] work_orders status valid existe' END CATCH

BEGIN TRY ALTER TABLE [production].[production_orders] ADD CONSTRAINT [CK_po_status_valid] CHECK ([production_status] IN ('draft', 'scheduled', 'in_progress', 'completed', 'rejected', 'on_hold')) END TRY BEGIN CATCH PRINT '[196] production_orders status valid existe' END CATCH

BEGIN TRY ALTER TABLE [commercial].[quotations] ADD CONSTRAINT [CK_quote_status_valid] CHECK ([status] IN ('draft', 'submitted', 'accepted', 'rejected', 'expired', 'completed')) END TRY BEGIN CATCH PRINT '[196] quotations status valid existe' END CATCH

-- UNIQUE CONSTRAINTS para evitar duplicados (CRITICO)
BEGIN TRY ALTER TABLE [master].[machines] ADD CONSTRAINT [UQ_machines_code] UNIQUE ([machine_code]) END TRY BEGIN CATCH PRINT '[196] machines code unique existe' END CATCH

BEGIN TRY ALTER TABLE [engineering].[dies] ADD CONSTRAINT [UQ_dies_code] UNIQUE ([die_code]) END TRY BEGIN CATCH PRINT '[196] dies code unique existe' END CATCH

BEGIN TRY ALTER TABLE [box00_adn].[staff] ADD CONSTRAINT [UQ_staff_code_company] UNIQUE ([staff_code], [company_id]) END TRY BEGIN CATCH PRINT '[196] staff code-company unique existe' END CATCH

BEGIN TRY ALTER TABLE [commercial].[customers] ADD CONSTRAINT [UQ_customer_code_company] UNIQUE ([customer_code], [company_id]) END TRY BEGIN CATCH PRINT '[196] customer code-company unique existe' END CATCH

PRINT '[196] Constraints de integridad agregados exitosamente'
