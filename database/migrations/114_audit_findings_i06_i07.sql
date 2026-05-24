/*
 * Migration 114 — Audit Findings I-06 (Duplicate Tables View) + I-07 (FK Isolated Tables)
 * PaverBD — 2026-03-27
 *
 * I-06: Create v_audit_duplicate_tables documenting potential duplicates
 * I-07: Add FK constraints to top 20 isolated tables (with data integrity check)
 */

-- ============================================================================
-- I-06: Document Duplicate / Overlapping Tables
-- ============================================================================
IF OBJECT_ID('dbo.v_audit_duplicate_tables', 'V') IS NOT NULL
    DROP VIEW dbo.v_audit_duplicate_tables;
GO

CREATE VIEW dbo.v_audit_duplicate_tables AS
SELECT concept, table1, table2, notes
FROM (VALUES
    ('suppliers',
     'master.suppliers',
     'supply.suppliers',
     'master.suppliers = datos maestros basicos; supply.suppliers = datos Kraljic/SCM extendidos. Relacionados por supplier_code.'),

    ('quality_inspections',
     'maintenance.quality_flags',
     'quality.spc_control_charts',
     'quality_flags = flags inline produccion; spc_control_charts = SPC estadistico avanzado. Complementarios, no duplicados.'),

    ('documents',
     'docvault.documents',
     'compliance.document_chain',
     'docvault = almacen archivos fisicos; document_chain = cascada documental OT/OF. Relacionados por chain_root_id.'),

    ('cost_tracking',
     'costing.hermes_cost_snapshots',
     'financial.profitability_analyses',
     'hermes = snapshots coste tiempo real OF; profitability = analisis rentabilidad por pedido cliente. Niveles diferentes.'),

    ('machines_status',
     'master.machines',
     'production.press_configs',
     'machines = parque completo; press_configs = configuracion OEE telemetria prensas. 1:N relacion.'),

    ('staff_assignments',
     'rrhh.staff_assignments',
     'production.operator_machine_assignments',
     'rrhh = asignaciones organizativas ILUO; operator_machine = asignacion operativa multi-maquina turno. Ambas necesarias.'),

    ('nonconformities',
     'quality.nonconformities',
     'quality.eight_d_reports',
     'NC = no conformidad base; 8D = escalacion con 8 disciplinas. 8D referencia NC via nc_id FK.'),

    ('customer_data',
     'products.customers',
     'commercial.opportunities',
     'customers = maestro clientes; opportunities = pipeline comercial. Opportunities referencia customer_id FK.')
) AS t(concept, table1, table2, notes);
GO

PRINT 'I-06: v_audit_duplicate_tables created — 8 conceptos documentados.';
GO


-- ============================================================================
-- I-07: Add FK Constraints to Isolated Tables (Top 20, with integrity checks)
-- ============================================================================

-- Helper: Only add FK if all child values exist in parent
-- We use a pattern: check orphans first, only add FK if 0 orphans

DECLARE @orphan_count INT;

-- 1. quality.spc_control_charts.die_id -> engineering.dies.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_spc_charts_die')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM quality.spc_control_charts c
    WHERE c.die_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.dies d WHERE d.id = c.die_id);
    IF @orphan_count = 0
        ALTER TABLE quality.spc_control_charts ADD CONSTRAINT FK_spc_charts_die
            FOREIGN KEY (die_id) REFERENCES engineering.dies(id);
    ELSE
        PRINT 'SKIP FK_spc_charts_die: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 2. quality.nonconformities.die_id -> engineering.dies.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_nc_die')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM quality.nonconformities c
    WHERE c.die_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.dies d WHERE d.id = c.die_id);
    IF @orphan_count = 0
        ALTER TABLE quality.nonconformities ADD CONSTRAINT FK_nc_die
            FOREIGN KEY (die_id) REFERENCES engineering.dies(id);
    ELSE
        PRINT 'SKIP FK_nc_die: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 3. quality.eight_d_reports.nc_id -> quality.nonconformities.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_8d_nc')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM quality.eight_d_reports c
    WHERE c.nc_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM quality.nonconformities p WHERE p.id = c.nc_id);
    IF @orphan_count = 0
        ALTER TABLE quality.eight_d_reports ADD CONSTRAINT FK_8d_nc
            FOREIGN KEY (nc_id) REFERENCES quality.nonconformities(id);
    ELSE
        PRINT 'SKIP FK_8d_nc: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 4. quality.aql_inspections.of_id -> production.manufacturing_orders.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_aql_of')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM quality.aql_inspections c
    WHERE c.of_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM production.manufacturing_orders p WHERE p.id = c.of_id);
    IF @orphan_count = 0
        ALTER TABLE quality.aql_inspections ADD CONSTRAINT FK_aql_of
            FOREIGN KEY (of_id) REFERENCES production.manufacturing_orders(id);
    ELSE
        PRINT 'SKIP FK_aql_of: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 5. safety.accident_reports.staff_id -> box00_adn.staff.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_accident_staff')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM safety.accident_reports c
    WHERE c.staff_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.staff p WHERE p.id = c.staff_id);
    IF @orphan_count = 0
        ALTER TABLE safety.accident_reports ADD CONSTRAINT FK_accident_staff
            FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id);
    ELSE
        PRINT 'SKIP FK_accident_staff: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 6. rdi.research_projects.lead_staff_id -> box00_adn.staff.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_rdi_lead_staff')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM rdi.research_projects c
    WHERE c.lead_staff_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.staff p WHERE p.id = c.lead_staff_id);
    IF @orphan_count = 0
        ALTER TABLE rdi.research_projects ADD CONSTRAINT FK_rdi_lead_staff
            FOREIGN KEY (lead_staff_id) REFERENCES box00_adn.staff(id);
    ELSE
        PRINT 'SKIP FK_rdi_lead_staff: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 7. him.him_interventions.die_id -> engineering.dies.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_him_die')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM him.him_interventions c
    WHERE c.die_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.dies d WHERE d.id = c.die_id);
    IF @orphan_count = 0
        ALTER TABLE him.him_interventions ADD CONSTRAINT FK_him_die
            FOREIGN KEY (die_id) REFERENCES engineering.dies(id);
    ELSE
        PRINT 'SKIP FK_him_die: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 8. him.him_interventions.staff_id -> box00_adn.staff.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_him_staff')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM him.him_interventions c
    WHERE c.staff_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.staff p WHERE p.id = c.staff_id);
    IF @orphan_count = 0
        ALTER TABLE him.him_interventions ADD CONSTRAINT FK_him_staff
            FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id);
    ELSE
        PRINT 'SKIP FK_him_staff: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 9. production.production_runs.of_id -> production.manufacturing_orders.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_prod_runs_of')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM production.production_runs c
    WHERE c.of_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM production.manufacturing_orders p WHERE p.id = c.of_id);
    IF @orphan_count = 0
        ALTER TABLE production.production_runs ADD CONSTRAINT FK_prod_runs_of
            FOREIGN KEY (of_id) REFERENCES production.manufacturing_orders(id);
    ELSE
        PRINT 'SKIP FK_prod_runs_of: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 10. production.production_runs.machine_id -> master.machines.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_prod_runs_machine')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM production.production_runs c
    WHERE c.machine_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM master.machines p WHERE p.id = c.machine_id);
    IF @orphan_count = 0
        ALTER TABLE production.production_runs ADD CONSTRAINT FK_prod_runs_machine
            FOREIGN KEY (machine_id) REFERENCES master.machines(id);
    ELSE
        PRINT 'SKIP FK_prod_runs_machine: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 11. production.production_runs.operator_id -> box00_adn.staff.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_prod_runs_operator')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM production.production_runs c
    WHERE c.operator_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.staff p WHERE p.id = c.operator_id);
    IF @orphan_count = 0
        ALTER TABLE production.production_runs ADD CONSTRAINT FK_prod_runs_operator
            FOREIGN KEY (operator_id) REFERENCES box00_adn.staff(id);
    ELSE
        PRINT 'SKIP FK_prod_runs_operator: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 12. sustainability.carbon_records.machine_id -> master.machines.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_carbon_machine')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM sustainability.carbon_records c
    WHERE c.machine_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM master.machines p WHERE p.id = c.machine_id);
    IF @orphan_count = 0
        ALTER TABLE sustainability.carbon_records ADD CONSTRAINT FK_carbon_machine
            FOREIGN KEY (machine_id) REFERENCES master.machines(id);
    ELSE
        PRINT 'SKIP FK_carbon_machine: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 13. supply.purchase_orders.supplier_id -> supply.suppliers.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_po_supplier')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM supply.purchase_orders c
    WHERE c.supplier_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supply.suppliers p WHERE p.id = c.supplier_id);
    IF @orphan_count = 0
        ALTER TABLE supply.purchase_orders ADD CONSTRAINT FK_po_supplier
            FOREIGN KEY (supplier_id) REFERENCES supply.suppliers(id);
    ELSE
        PRINT 'SKIP FK_po_supplier: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 14. commercial.opportunities.customer_id -> products.customers.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_opp_customer')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM commercial.opportunities c
    WHERE c.customer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM products.customers p WHERE p.id = c.customer_id);
    IF @orphan_count = 0
        ALTER TABLE commercial.opportunities ADD CONSTRAINT FK_opp_customer
            FOREIGN KEY (customer_id) REFERENCES products.customers(id);
    ELSE
        PRINT 'SKIP FK_opp_customer: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 15. commercial.quotations_v2.customer_id -> products.customers.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_quotv2_customer')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM commercial.quotations_v2 c
    WHERE c.customer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM products.customers p WHERE p.id = c.customer_id);
    IF @orphan_count = 0
        ALTER TABLE commercial.quotations_v2 ADD CONSTRAINT FK_quotv2_customer
            FOREIGN KEY (customer_id) REFERENCES products.customers(id);
    ELSE
        PRINT 'SKIP FK_quotv2_customer: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 16. commercial.client_orders.customer_id -> products.customers.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_clientord_customer')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM commercial.client_orders c
    WHERE c.customer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM products.customers p WHERE p.id = c.customer_id);
    IF @orphan_count = 0
        ALTER TABLE commercial.client_orders ADD CONSTRAINT FK_clientord_customer
            FOREIGN KEY (customer_id) REFERENCES products.customers(id);
    ELSE
        PRINT 'SKIP FK_clientord_customer: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 17. pgo.kaizen_initiatives.proposed_by -> box00_adn.staff.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_kaizen_proposer')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM pgo.kaizen_initiatives c
    WHERE c.proposed_by IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.staff p WHERE p.id = c.proposed_by);
    IF @orphan_count = 0
        ALTER TABLE pgo.kaizen_initiatives ADD CONSTRAINT FK_kaizen_proposer
            FOREIGN KEY (proposed_by) REFERENCES box00_adn.staff(id);
    ELSE
        PRINT 'SKIP FK_kaizen_proposer: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 18. engineering.die_wear_counters.die_id -> engineering.dies.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_diewear_die')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM engineering.die_wear_counters c
    WHERE c.die_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.dies d WHERE d.id = c.die_id);
    IF @orphan_count = 0
        ALTER TABLE engineering.die_wear_counters ADD CONSTRAINT FK_diewear_die
            FOREIGN KEY (die_id) REFERENCES engineering.dies(id);
    ELSE
        PRINT 'SKIP FK_diewear_die: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 19. engineering.press_adjustments.machine_id -> master.machines.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_pressadj_machine')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM engineering.press_adjustments c
    WHERE c.machine_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM master.machines p WHERE p.id = c.machine_id);
    IF @orphan_count = 0
        ALTER TABLE engineering.press_adjustments ADD CONSTRAINT FK_pressadj_machine
            FOREIGN KEY (machine_id) REFERENCES master.machines(id);
    ELSE
        PRINT 'SKIP FK_pressadj_machine: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

-- 20. engineering.press_adjustments.die_id -> engineering.dies.id
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_pressadj_die')
BEGIN
    SELECT @orphan_count = COUNT(*) FROM engineering.press_adjustments c
    WHERE c.die_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.dies d WHERE d.id = c.die_id);
    IF @orphan_count = 0
        ALTER TABLE engineering.press_adjustments ADD CONSTRAINT FK_pressadj_die
            FOREIGN KEY (die_id) REFERENCES engineering.dies(id);
    ELSE
        PRINT 'SKIP FK_pressadj_die: ' + CAST(@orphan_count AS VARCHAR) + ' orphans';
END

PRINT 'I-07: FK constraint checks complete for 20 isolated tables.';
GO

PRINT '=== Migration 114 complete: Audit findings I-06 + I-07 ===';
GO
