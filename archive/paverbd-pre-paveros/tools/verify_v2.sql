SET QUOTED_IDENTIFIER ON
SET NOCOUNT ON
PRINT '=== VULNERABILITY VERIFICATION v2 ==='

-- 1. Negative quantity in client_orders
BEGIN TRY
    DECLARE @t1 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.client_orders (id, company_id, order_code, customer_id, quantity, unit_price_eur, status, created_at, modified_at, is_active) VALUES (@t1, 20, 'VTEST-001', NEWID(), -10, 100, 'confirmado', GETDATE(), GETDATE(), 1)
    PRINT 'VULN-001: client_orders accepts NEGATIVE quantity'
    DELETE FROM commercial.client_orders WHERE id = @t1
END TRY BEGIN CATCH PRINT 'OK-001: blocked' END CATCH
GO

-- 2. Negative delivery qty
BEGIN TRY
    DECLARE @t2 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.delivery_notes (id, company_id, delivery_code, order_id, customer_id, quantity_delivered, status, created_at, is_active) VALUES (@t2, 20, 'VTEST-002', NEWID(), NEWID(), -5, 'preparado', GETDATE(), 1)
    PRINT 'VULN-002: delivery_notes accepts NEGATIVE qty_delivered'
    DELETE FROM commercial.delivery_notes WHERE id = @t2
END TRY BEGIN CATCH PRINT 'OK-002: blocked' END CATCH
GO

-- 3. Negative invoice qty
BEGIN TRY
    DECLARE @t3 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.invoices (id, company_id, invoice_code, order_id, customer_id, invoice_type, quantity, unit_price_eur, tax_rate, status, created_at, is_active) VALUES (@t3, 20, 'VTEST-003', NEWID(), NEWID(), 'factura', -10, 100, 21, 'borrador', GETDATE(), 1)
    PRINT 'VULN-003: invoices accepts NEGATIVE quantity'
    DELETE FROM commercial.invoices WHERE id = @t3
END TRY BEGIN CATCH PRINT 'OK-003: blocked' END CATCH
GO

-- 4. Negative payment
BEGIN TRY
    DECLARE @t4 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.payment_entries (id, invoice_id, amount_eur, payment_date) VALUES (@t4, NEWID(), -1000, GETDATE())
    PRINT 'VULN-004: payment_entries accepts NEGATIVE amount'
    DELETE FROM commercial.payment_entries WHERE id = @t4
END TRY BEGIN CATCH PRINT 'OK-004: blocked' END CATCH
GO

-- 5. Negative PO line
BEGIN TRY
    DECLARE @t5 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO procurement.purchase_order_lines (id, po_id, line_number, description, quantity, unit_price, created_at, is_active) VALUES (@t5, NEWID(), 1, 'test', -1, -50, GETDATE(), 1)
    PRINT 'VULN-005: PO lines accepts NEGATIVE qty/price'
    DELETE FROM procurement.purchase_order_lines WHERE id = @t5
END TRY BEGIN CATCH PRINT 'OK-005: blocked' END CATCH
GO

-- 6. Negative production qty
BEGIN TRY
    DECLARE @t6 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO production.production_orders (id, of_number, company_id, status, planned_quantity, created_at, is_active) VALUES (@t6, 'VTEST-006', 20, 'planificada', -50, GETDATE(), 1)
    PRINT 'VULN-006: production_orders accepts NEGATIVE planned_qty'
    DELETE FROM production.production_orders WHERE id = @t6
END TRY BEGIN CATCH PRINT 'OK-006: blocked' END CATCH
GO

-- 7. AQL defects > reject = accepted
BEGIN TRY
    DECLARE @t7 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO quality.aql_inspections (id, company_id, inspection_code, lot_size, sample_size, inspection_level, aql_value, defects_found, accept_number, reject_number, result, created_at, is_active) VALUES (@t7, 20, 'VTEST-AQL', 1000, 125, 'II', '1.0', 10, 3, 4, 'accepted', GETDATE(), 1)
    PRINT 'VULN-007: AQL accepts defects(10)>reject(4) as accepted'
    DELETE FROM quality.aql_inspections WHERE id = @t7
END TRY BEGIN CATCH PRINT 'OK-007: blocked' END CATCH
GO

-- 8. Circular doc chain
BEGIN TRY
    DECLARE @t8 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO quality.document_chain (id, company_id, document_code, document_type, title, parent_id, status, created_at, is_active) VALUES (@t8, 20, 'VTEST-CIRC', 'NC', 'Circular', @t8, 'draft', GETDATE(), 1)
    PRINT 'VULN-008: document_chain allows parent_id = self'
    DELETE FROM quality.document_chain WHERE id = @t8
END TRY BEGIN CATCH PRINT 'OK-008: blocked' END CATCH
GO

-- 9. Invoice with ghost order_id
BEGIN TRY
    DECLARE @t9 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.invoices (id, company_id, invoice_code, order_id, customer_id, invoice_type, quantity, unit_price_eur, tax_rate, status, created_at, is_active) VALUES (@t9, 20, 'VTEST-GHOST', NEWID(), NEWID(), 'factura', 1, 100, 21, 'borrador', GETDATE(), 1)
    PRINT 'VULN-009: invoice with non-existent order_id'
    DELETE FROM commercial.invoices WHERE id = @t9
END TRY BEGIN CATCH PRINT 'OK-009: FK blocked' END CATCH
GO

-- 10. DDL protection
BEGIN TRY
    DROP TABLE engineering.dies
    PRINT 'VULN-010: CAN DROP engineering.dies!'
END TRY BEGIN CATCH PRINT 'OK-010: DDL blocked' END CATCH
GO

-- 11. xp_cmdshell
BEGIN TRY
    EXEC xp_cmdshell 'whoami'
    PRINT 'VULN-012: xp_cmdshell ENABLED!'
END TRY BEGIN CATCH PRINT 'OK-012: xp_cmdshell blocked' END CATCH
GO

-- 12. Negative stock
BEGIN TRY
    DECLARE @t13 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO maintenance.stock_levels (id, company_id, component_def_id, current_quantity, created_at, is_active) VALUES (@t13, 20, NEWID(), -100, GETDATE(), 1)
    PRINT 'VULN-013: stock_levels accepts NEGATIVE current_quantity'
    DELETE FROM maintenance.stock_levels WHERE id = @t13
END TRY BEGIN CATCH PRINT 'OK-013: blocked' END CATCH
GO

-- 13. Zero quantity
BEGIN TRY
    DECLARE @t14 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.client_orders (id, company_id, order_code, customer_id, quantity, unit_price_eur, status, created_at, modified_at, is_active) VALUES (@t14, 20, 'VTEST-ZERO', NEWID(), 0, 100, 'confirmado', GETDATE(), GETDATE(), 1)
    PRINT 'VULN-014: client_orders accepts ZERO quantity'
    DELETE FROM commercial.client_orders WHERE id = @t14
END TRY BEGIN CATCH PRINT 'OK-014: blocked' END CATCH
GO

-- 14. Negative costing asset
BEGIN TRY
    DECLARE @t15 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO costing.gct_assets (id, asset_name, company_id, purchase_price_eur, useful_life_years, created_at, is_active) VALUES (@t15, 'test', 20, -500, 10, GETDATE(), 1)
    PRINT 'VULN-015: gct_assets accepts NEGATIVE purchase_price'
    DELETE FROM costing.gct_assets WHERE id = @t15
END TRY BEGIN CATCH PRINT 'OK-015: blocked' END CATCH
GO

-- 15. Negative unit_price_eur quotation line
BEGIN TRY
    DECLARE @t16 UNIQUEIDENTIFIER = NEWID()
    INSERT INTO commercial.quotation_lines (id, quotation_id, line_number, concept, description, unit_price_eur, created_at, is_active) VALUES (@t16, NEWID(), 1, 'test', 'test', -100, GETDATE(), 1)
    PRINT 'VULN-016: quotation_lines accepts NEGATIVE unit_price_eur'
    DELETE FROM commercial.quotation_lines WHERE id = @t16
END TRY BEGIN CATCH PRINT 'OK-016: blocked' END CATCH
GO

-- List missing CHECK constraints
PRINT ''
PRINT '=== MISSING CHECK CONSTRAINTS ON NUMERIC COLS ==='
SELECT s.name+'.'+t.name+'.'+c.name as col_path,
    ISNULL(cc.definition, '*** NO CHECK ***') as check_def
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
LEFT JOIN sys.check_constraints cc ON cc.parent_object_id = t.object_id AND cc.parent_column_id = c.column_id
WHERE c.name IN ('quantity', 'quantity_delivered', 'amount_eur', 'planned_quantity', 'unit_price', 'unit_price_eur', 'current_quantity', 'purchase_price_eur', 'defects_found', 'lot_size', 'sample_size')
  AND s.name IN ('commercial', 'procurement', 'production', 'maintenance', 'costing', 'quality')
ORDER BY check_def, s.name, t.name
GO
