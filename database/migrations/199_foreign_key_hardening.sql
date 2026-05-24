-- Migration 199: Hardening de Foreign Keys
-- Objetivo: Garantizar que mastras no se borren accidentalmente, satelites se cascadean
-- Estrategia: ON DELETE RESTRICT para maestras, ON DELETE CASCADE para satelites

PRINT '[199] Hardening Foreign Keys'

-- MASTRAS: ON DELETE RESTRICT (nunca borrar)
-- Cuando intenten borrar una maestra, BD rechaza si hay satelites

BEGIN TRY
    ALTER TABLE [engineering].[die_components] DROP CONSTRAINT [FK_die_components_dies]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [engineering].[die_components]
ADD CONSTRAINT [FK_die_components_dies] FOREIGN KEY ([die_id]) REFERENCES [engineering].[dies]([id]) ON DELETE RESTRICT

BEGIN TRY
    ALTER TABLE [maintenance].[work_orders] DROP CONSTRAINT [FK_work_orders_machines]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [maintenance].[work_orders]
ADD CONSTRAINT [FK_work_orders_machines] FOREIGN KEY ([machine_id]) REFERENCES [master].[machines]([id]) ON DELETE RESTRICT

BEGIN TRY
    ALTER TABLE [production].[production_orders] DROP CONSTRAINT [FK_po_dies]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [production].[production_orders]
ADD CONSTRAINT [FK_po_dies] FOREIGN KEY ([die_id]) REFERENCES [engineering].[dies]([id]) ON DELETE RESTRICT

BEGIN TRY
    ALTER TABLE [commercial].[quotations] DROP CONSTRAINT [FK_quote_dies]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [commercial].[quotations]
ADD CONSTRAINT [FK_quote_dies] FOREIGN KEY ([die_id]) REFERENCES [engineering].[dies]([id]) ON DELETE RESTRICT

-- SATELITES: ON DELETE CASCADE (borrar hijos si maestra borra)
BEGIN TRY
    ALTER TABLE [maintenance].[component_instances] DROP CONSTRAINT [FK_component_instances_die_component]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [maintenance].[component_instances]
ADD CONSTRAINT [FK_component_instances_die_component] FOREIGN KEY ([die_component_def_id]) REFERENCES [engineering].[die_components]([id]) ON DELETE CASCADE

BEGIN TRY
    ALTER TABLE [maintenance].[work_order_components] DROP CONSTRAINT [FK_woc_work_order]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [maintenance].[work_order_components]
ADD CONSTRAINT [FK_woc_work_order] FOREIGN KEY ([work_order_id]) REFERENCES [maintenance].[work_orders]([id]) ON DELETE CASCADE

BEGIN TRY
    ALTER TABLE [commercial].[quotation_lines] DROP CONSTRAINT [FK_quote_lines_quote]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [commercial].[quotation_lines]
ADD CONSTRAINT [FK_quote_lines_quote] FOREIGN KEY ([quotation_id]) REFERENCES [commercial].[quotations]([id]) ON DELETE CASCADE

BEGIN TRY
    ALTER TABLE [commercial].[invoice_lines] DROP CONSTRAINT [FK_invoice_lines_invoice]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [commercial].[invoice_lines]
ADD CONSTRAINT [FK_invoice_lines_invoice] FOREIGN KEY ([invoice_id]) REFERENCES [commercial].[invoices]([id]) ON DELETE CASCADE

-- AUDIT/HISTORY: ON DELETE NO ACTION (nunca tocar registros historicos)
BEGIN TRY
    ALTER TABLE [compliance].[audit_trail] DROP CONSTRAINT [FK_audit_user]
END TRY
BEGIN CATCH
END CATCH

ALTER TABLE [compliance].[audit_trail]
ADD CONSTRAINT [FK_audit_user] FOREIGN KEY ([user_id]) REFERENCES [box00_adn].[staff]([id]) ON DELETE NO ACTION

PRINT '[199] Foreign Keys hardened exitosamente'
