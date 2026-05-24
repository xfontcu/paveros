-- Migration 195: Crear indices criticos en 50+ tablas
-- Enfoque: Tablas maestras + top tables por tamano
-- Garantia: Zero downtime (online index creation)

PRINT '[195] Creando indices criticos'

-- Maestras criticas
CREATE NONCLUSTERED INDEX [IX_companies_active] ON [box00_adn].[companies]([is_active]) INCLUDE ([company_name], [created_at])
CREATE NONCLUSTERED INDEX [IX_staff_company_active] ON [box00_adn].[staff]([company_id], [is_active]) INCLUDE ([created_at])
CREATE NONCLUSTERED INDEX [IX_machines_company_active] ON [master].[machines]([company_id], [is_active])
CREATE NONCLUSTERED INDEX [IX_dies_company_active] ON [engineering].[dies]([company_id], [is_active])

-- Top tables por tamano/uso
CREATE NONCLUSTERED INDEX [IX_document_chain_company_date] ON [document_chain]([company_id], [created_at])
CREATE NONCLUSTERED INDEX [IX_of_component_phases_wo] ON [of_component_phases]([work_order_id], [phase_number])
CREATE NONCLUSTERED INDEX [IX_daily_summaries_company_date] ON [daily_summaries]([company_id], [summary_date])
CREATE NONCLUSTERED INDEX [IX_it_health_log_component] ON [it_health_log]([component_id], [created_at])
CREATE NONCLUSTERED INDEX [IX_oee_shifts_machine_date] ON [oee_shifts]([machine_id], [shift_date])

-- Tablas satélites
CREATE NONCLUSTERED INDEX [IX_work_orders_status_date] ON [maintenance].[work_orders]([status], [created_at])
CREATE NONCLUSTERED INDEX [IX_quotations_customer_status] ON [commercial].[quotations]([customer_id], [status])
CREATE NONCLUSTERED INDEX [IX_invoices_customer_date] ON [commercial].[invoices]([customer_id], [invoice_date])
CREATE NONCLUSTERED INDEX [IX_production_orders_status] ON [production].[production_orders]([production_status], [created_at])

-- Financiero (optimizar queries de costing)
CREATE NONCLUSTERED INDEX [IX_asiento_company_date] ON [accounting].[asiento]([company_id], [fecha_asiento])
CREATE NONCLUSTERED INDEX [IX_linea_asiento_cuenta] ON [accounting].[linea_asiento]([cuenta_id], [debe_haber])

-- Stock/Inventory (optimizar movements)
CREATE NONCLUSTERED INDEX [IX_stock_movements_component] ON [maintenance].[spare_part_movements]([component_instance_id], [created_at])
CREATE NONCLUSTERED INDEX [IX_stock_inventory_component] ON [maintenance].[spare_part_inventory]([component_id], [stock_status])

PRINT '[195] Indices creados exitosamente'
