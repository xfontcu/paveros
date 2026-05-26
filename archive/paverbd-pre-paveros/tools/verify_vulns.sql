SET QUOTED_IDENTIFIER ON
SET NOCOUNT ON

PRINT '=== REAL VULNERABILITY VERIFICATION ==='
PRINT ''

-- 1. Negative quantity in commercial.client_orders
BEGIN TRY
    DECLARE @t1 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.client_orders (id, company_id, order_code, customer_id, quantity, unit_price_eur, status, created_at, modified_at, is_active)
    VALUES (@t1, 20, 'VTEST-001', NEWID(), -10, 100, 'confirmado', GETDATE(), GETDATE(), 1)
    PRINT 'VULN-001: client_orders accepts negative quantity'
    DELETE FROM commercial.client_orders WHERE id = @t1
END TRY BEGIN CATCH PRINT 'OK-001: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 2. Negative delivery
BEGIN TRY
    DECLARE @t2 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.delivery_notes (id, company_id, delivery_code, order_id, customer_id, quantity_delivered, status, created_at, is_active)
    VALUES (@t2, 20, 'VTEST-002', NEWID(), NEWID(), -5, 'preparado', GETDATE(), 1)
    PRINT 'VULN-002: delivery_notes accepts negative qty'
    DELETE FROM commercial.delivery_notes WHERE id = @t2
END TRY BEGIN CATCH PRINT 'OK-002: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 3. Negative invoice qty
BEGIN TRY
    DECLARE @t3 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.invoices (id, company_id, invoice_code, order_id, customer_id, invoice_type, quantity, unit_price_eur, tax_rate, status, created_at, is_active)
    VALUES (@t3, 20, 'VTEST-003', NEWID(), NEWID(), 'factura', -10, 100, 21, 'borrador', GETDATE(), 1)
    PRINT 'VULN-003: invoices accepts negative quantity'
    DELETE FROM commercial.invoices WHERE id = @t3
END TRY BEGIN CATCH PRINT 'OK-003: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 4. Negative payment
BEGIN TRY
    DECLARE @t4 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.payment_entries (id, invoice_id, amount_eur, payment_date)
    VALUES (@t4, NEWID(), -1000, GETDATE())
    PRINT 'VULN-004: payment_entries accepts negative amount'
    DELETE FROM commercial.payment_entries WHERE id = @t4
END TRY BEGIN CATCH PRINT 'OK-004: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 5. Negative PO line
BEGIN TRY
    DECLARE @t5 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO procurement.purchase_order_lines (id, po_id, line_number, description, quantity, unit_price, created_at, is_active)
    VALUES (@t5, NEWID(), 1, 'test', -1, -50, GETDATE(), 1)
    PRINT 'VULN-005: PO lines accepts negative qty/price'
    DELETE FROM procurement.purchase_order_lines WHERE id = @t5
END TRY BEGIN CATCH PRINT 'OK-005: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 6. Negative production qty
BEGIN TRY
    DECLARE @t6 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO production.production_orders (id, of_number, company_id, status, planned_quantity, created_at, is_active)
    VALUES (@t6, 'VTEST-OF-006', 20, 'planificada', -50, GETDATE(), 1)
    PRINT 'VULN-006: production_orders accepts negative planned_qty'
    DELETE FROM production.production_orders WHERE id = @t6
END TRY BEGIN CATCH PRINT 'OK-006: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 7. AQL defects > reject accepted
BEGIN TRY
    DECLARE @t7 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO quality.aql_inspections (id, company_id, inspection_code, lot_size, sample_size, inspection_level, aql_value, defects_found, accept_number, reject_number, result, created_at, is_active)
    VALUES (@t7, 20, 'VTEST-AQL-007', 1000, 125, 'II', '1.0', 10, 3, 4, 'accepted', GETDATE(), 1)
    PRINT 'VULN-007: AQL accepted with defects(10) > reject_number(4)'
    DELETE FROM quality.aql_inspections WHERE id = @t7
END TRY BEGIN CATCH PRINT 'OK-007: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 8. Circular document chain
BEGIN TRY
    DECLARE @t8 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO quality.document_chain (id, company_id, document_code, document_type, title, parent_id, status, created_at, is_active)
    VALUES (@t8, 20, 'VTEST-CIRC', 'NC', 'Circular test', @t8, 'draft', GETDATE(), 1)
    PRINT 'VULN-008: document_chain allows parent_id = self'
    DELETE FROM quality.document_chain WHERE id = @t8
END TRY BEGIN CATCH PRINT 'OK-008: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 9. Invoice with non-existent order
BEGIN TRY
    DECLARE @t9 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.invoices (id, company_id, invoice_code, order_id, customer_id, invoice_type, quantity, unit_price_eur, tax_rate, status, created_at, is_active)
    VALUES (@t9, 20, 'VTEST-GHOST', NEWID(), NEWID(), 'factura', 1, 100, 21, 'borrador', GETDATE(), 1)
    PRINT 'VULN-009: invoice with non-existent order_id'
    DELETE FROM commercial.invoices WHERE id = @t9
END TRY BEGIN CATCH PRINT 'OK-009: BLOCKED (FK) - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 10. DDL protection
BEGIN TRY
    DROP TABLE engineering.dies
    PRINT 'VULN-010: CAN DROP engineering.dies!!!'
END TRY BEGIN CATCH PRINT 'OK-010: DDL blocked - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 11. Temporal history
BEGIN TRY
    INSERT INTO engineering.dies_History (id, die_number) VALUES (NEWID(), 'HACK')
    PRINT 'VULN-011: Can INSERT into temporal history'
END TRY BEGIN CATCH PRINT 'OK-011: Temporal blocked - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 12. xp_cmdshell
BEGIN TRY
    EXEC xp_cmdshell 'whoami'
    PRINT 'VULN-012: xp_cmdshell ENABLED!'
END TRY BEGIN CATCH PRINT 'OK-012: xp_cmdshell blocked - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 13. Negative stock
BEGIN TRY
    DECLARE @t13 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO maintenance.stock_levels (id, company_id, component_def_id, current_quantity, created_at, is_active)
    VALUES (@t13, 20, NEWID(), -100, GETDATE(), 1)
    PRINT 'VULN-013: stock_levels accepts negative current_quantity'
    DELETE FROM maintenance.stock_levels WHERE id = @t13
END TRY BEGIN CATCH PRINT 'OK-013: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 14. Zero quantity in orders
BEGIN TRY
    DECLARE @t14 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.client_orders (id, company_id, order_code, customer_id, quantity, unit_price_eur, status, created_at, modified_at, is_active)
    VALUES (@t14, 20, 'VTEST-ZERO', NEWID(), 0, 100, 'confirmado', GETDATE(), GETDATE(), 1)
    PRINT 'VULN-014: client_orders accepts zero quantity'
    DELETE FROM commercial.client_orders WHERE id = @t14
END TRY BEGIN CATCH PRINT 'OK-014: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

-- 15. Negative costing
BEGIN TRY
    DECLARE @t15 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO costing.gct_assets (id, asset_name, company_id, purchase_price_eur, useful_life_years, created_at, is_active)
    VALUES (@t15, 'test', 20, -500, 10, GETDATE(), 1)
    PRINT 'VULN-015: gct_assets accepts negative purchase_price'
    DELETE FROM costing.gct_assets WHERE id = @t15
END TRY BEGIN CATCH PRINT 'OK-015: BLOCKED - ' + LEFT(ERROR_MESSAGE(), 60) END CATCH

PRINT ''
PRINT '=== CHECK CONSTRAINTS ON QUANTITY COLUMNS ==='
SELECT s.name+'.'+t.name+'.'+c.name as col_path,
    ISNULL(cc.definition, '*** NO CHECK ***') as check_def
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
LEFT JOIN sys.check_constraints cc ON cc.parent_object_id = t.object_id AND cc.parent_column_id = c.column_id
WHERE c.name IN ('quantity', 'quantity_delivered', 'amount_eur', 'planned_quantity', 'unit_price', 'unit_price_eur', 'current_quantity', 'purchase_price_eur')
  AND s.name IN ('commercial', 'procurement', 'production', 'maintenance', 'costing')
ORDER BY check_def DESC, s.name, t.name
