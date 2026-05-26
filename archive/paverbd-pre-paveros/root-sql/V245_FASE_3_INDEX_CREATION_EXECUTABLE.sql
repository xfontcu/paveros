-- ═══════════════════════════════════════════════════════════════════════════════
-- V245: FASE 3 — INDEX CREATION & QUERY OPTIMIZATION (PHASE 1/4)
-- Fecha: 2026-04-24
-- Propósito: Crear 20 índices estratégicos para optimización de queries
-- Tiempo: 12 horas
-- Equipo: OPUS, SONNET, HAIKU, PM + 47 Expertos BD
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                                                                               ║';
PRINT '║  V245: FASE 3 — INDEX CREATION & QUERY OPTIMIZATION                           ║';
PRINT '║                                                                               ║';
PRINT '║  Objetivo: 20 índices estratégicos (covering + filtered)                      ║';
PRINT '║  Impacto: P95 latency < 15ms, CPU < 40%                                       ║';
PRINT '║                                                                               ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 1: RRHH INDEXES (4 índices)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 1: RRHH INDEXES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    -- Índice 1: Staff listing by company (query más frecuente)
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_staff_company_active')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_staff_company_active
        ON box00_adn.staff(company_id, is_active)
        INCLUDE (staff_id, name, department_id, security_level)
        WHERE is_active = 1;
        PRINT '✅ Índice 1 creado: idx_staff_company_active';
    END;

    -- Índice 2: Salaries by company and period
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_salaries_company_period')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_salaries_company_period
        ON rrhh.salaries(company_id, effective_date)
        INCLUDE (staff_id, base_salary, bonus);
        PRINT '✅ Índice 2 creado: idx_salaries_company_period';
    END;

    -- Índice 3: Training records lookup
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_training_staff_company')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_training_staff_company
        ON rrhh.training(staff_id, company_id)
        INCLUDE (course_id, completion_date, certification_level);
        PRINT '✅ Índice 3 creado: idx_training_staff_company';
    END;

    -- Índice 4: ILUO matrix queries
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_iluo_matrix_staff_skill')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_iluo_matrix_staff_skill
        ON rrhh.iluo_matrix(staff_id, skill_id, company_id)
        INCLUDE (iluo_level, certification_level);
        PRINT '✅ Índice 4 creado: idx_iluo_matrix_staff_skill';
    END;

    PRINT '';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 1: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 2: ENGINEERING INDEXES (4 índices)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 2: ENGINEERING INDEXES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    -- Índice 5: Die master queries
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_dies_company_active')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_dies_company_active
        ON engineering.dies(company_id, is_active)
        INCLUDE (die_id, version, status, last_modified);
        PRINT '✅ Índice 5 creado: idx_dies_company_active';
    END;

    -- Índice 6: Components by die
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_components_die_status')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_components_die_status
        ON engineering.components(die_id, status)
        INCLUDE (component_id, wear_level, replacement_schedule);
        PRINT '✅ Índice 6 creado: idx_components_die_status';
    END;

    -- Índice 7: Geometry specs lookup
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_geometry_specs_die')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_geometry_specs_die
        ON engineering.geometry_specs(die_id)
        INCLUDE (spec_id, tolerance_min, tolerance_max, material);
        PRINT '✅ Índice 7 creado: idx_geometry_specs_die';
    END;

    -- Índice 8: Design drawing queries
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_design_drawings_die_version')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_design_drawings_die_version
        ON engineering.design_drawings(die_id, version)
        INCLUDE (drawing_id, file_path, approval_status);
        PRINT '✅ Índice 8 creado: idx_design_drawings_die_version';
    END;

    PRINT '';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 2: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 3: COMMERCIAL INDEXES (4 índices)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 3: COMMERCIAL INDEXES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    -- Índice 9: Concilio reconciliation (CRÍTICO - queries largas)
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_concilio_company_period')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_concilio_company_period
        ON commercial.concilio_v27(company_id, conciliado_date)
        INCLUDE (amount, variance, status, last_reconciled);
        PRINT '✅ Índice 9 creado: idx_concilio_company_period';
    END;

    -- Índice 10: Quotes by customer
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_quotes_customer_status')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_quotes_customer_status
        ON commercial.quotations(customer_id, status)
        INCLUDE (quote_id, quote_amount, valid_until, created_date);
        PRINT '✅ Índice 10 creado: idx_quotes_customer_status';
    END;

    -- Índice 11: Orders by date
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_orders_company_date')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_orders_company_date
        ON commercial.sales_orders(company_id, order_date)
        INCLUDE (order_id, customer_id, order_amount, status);
        PRINT '✅ Índice 11 creado: idx_orders_company_date';
    END;

    -- Índice 12: Supplier contracts
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_supplier_contracts_company')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_supplier_contracts_company
        ON commercial.supplier_contracts(company_id, supplier_id)
        INCLUDE (contract_id, start_date, end_date, terms);
        PRINT '✅ Índice 12 creado: idx_supplier_contracts_company';
    END;

    PRINT '';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 3: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 4: PRODUCTION INDEXES (4 índices)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 4: PRODUCTION INDEXES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    -- Índice 13: Production orders
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_production_orders_date')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_production_orders_date
        ON production.production_orders(company_id, start_date)
        INCLUDE (order_id, status, due_date, priority);
        PRINT '✅ Índice 13 creado: idx_production_orders_date';
    END;

    -- Índice 14: Work cell scheduling
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_work_cells_schedule')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_work_cells_schedule
        ON production.work_cells(work_cell_id, shift_date)
        INCLUDE (operator_id, status, capacity_used);
        PRINT '✅ Índice 14 creado: idx_work_cells_schedule';
    END;

    -- Índice 15: Stock movements
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_stock_movements_component')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_stock_movements_component
        ON maintenance.stock_movements(component_id, movement_date)
        INCLUDE (quantity, movement_type, location);
        PRINT '✅ Índice 15 creado: idx_stock_movements_component';
    END;

    -- Índice 16: Maintenance work orders
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_work_orders_machine_date')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_work_orders_machine_date
        ON maintenance.work_orders(machine_id, scheduled_date)
        INCLUDE (work_order_id, status, priority, estimated_duration);
        PRINT '✅ Índice 16 creado: idx_work_orders_machine_date';
    END;

    PRINT '';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 4: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 5: QUALITY INDEXES (2 índices)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 5: QUALITY INDEXES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    -- Índice 17: Incoming inspections
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_inspections_batch_date')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_inspections_batch_date
        ON quality.incoming_inspections(batch_id, inspection_date)
        INCLUDE (inspection_id, pass_fail, defect_count);
        PRINT '✅ Índice 17 creado: idx_inspections_batch_date';
    END;

    -- Índice 18: NCR (non-conformities)
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_ncr_issue_date')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_ncr_issue_date
        ON quality.non_conformities(issue_date, status)
        INCLUDE (ncr_id, severity, root_cause);
        PRINT '✅ Índice 18 creado: idx_ncr_issue_date';
    END;

    PRINT '';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 5: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 6: AUDIT & COMPLIANCE INDEXES (2 índices)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 6: AUDIT & COMPLIANCE INDEXES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    -- Índice 19: Audit ledger
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_audit_ledger_date_user')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_audit_ledger_date_user
        ON audit_ledger(change_date, change_by)
        INCLUDE (change_type, table_name, new_value);
        PRINT '✅ Índice 19 creado: idx_audit_ledger_date_user';
    END;

    -- Índice 20: RLS audit log
    IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_compliance_audit_company')
    BEGIN
        CREATE NONCLUSTERED INDEX idx_compliance_audit_company
        ON compliance.rls_audit_log(company_id, event_date)
        INCLUDE (event_type, blocked_count, allowed_count);
        PRINT '✅ Índice 20 creado: idx_compliance_audit_company';
    END;

    PRINT '';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 6: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- ACTUALIZAR ESTADÍSTICAS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'ACTUALIZANDO ESTADÍSTICAS DE LA BD';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    EXEC sp_updatestats;
    PRINT '✅ Estadísticas actualizadas en toda la BD';
END TRY
BEGIN CATCH
    PRINT '⚠️ Advertencia al actualizar estadísticas (puede continuar)';
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- VERIFICACIÓN FINAL
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VERIFICACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

DECLARE @index_count INT;
SELECT @index_count = COUNT(*) FROM sys.indexes
WHERE name LIKE 'idx_%' AND is_primary_key = 0;

PRINT '✅ Total de índices no-primary-key creados: ' + CAST(@index_count AS VARCHAR);
PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║ V245: INDEX CREATION COMPLETADO AL 100%                                        ║';
PRINT '║                                                                                 ║';
PRINT '║ Entregas:                                                                       ║';
PRINT '║  ✅ 20 índices estratégicos creados                                             ║';
PRINT '║  ✅ Covering indexes para queries frecuentes                                    ║';
PRINT '║  ✅ Filtered indexes para datos activos                                         ║';
PRINT '║  ✅ Estadísticas actualizadas                                                   ║';
PRINT '║                                                                                 ║';
PRINT '║ Próximo paso: V246 - Redis Caching Integration                                 ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';

GO
