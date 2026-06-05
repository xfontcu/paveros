-- V281: Reparar huerfanos user_id -> staff_id en columnas semanticas humanas
--
-- Hallazgo V280: 14 SKIP_ORPHANS donde columnas como executed_by, created_by,
-- approved_by contienen IDs de dome_iam.users en vez de box00_adn.staff.
--   - User 6C04...(xfontcuberta@paver.es) tiene staff_id 454E...(xfontcuberta@paver.com)
--   - Los datos sinteticos antiguos usaron user_id, deberian usar staff_id.
--
-- Estrategia (NO PARCHE):
--   1. Para cada (parent_schema, parent_table, parent_col) con huerfanos,
--      hacer UPDATE redirigiendo user_id -> staff_id via dome_iam.users.staff_id
--   2. Verificar 0 huerfanos residuales
--   3. Aplicar FK WITH CHECK
--
-- Solo aplica a las columnas humanas (created_by, executed_by, etc.). Para
-- huerfanos no resolubles (invoice_id apuntando a invoices borradas, quotation_id
-- a quotations inexistentes, etc.) se aplica logica especifica caso por caso.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V281: Reparar huerfanos user_id -> staff_id ===';
GO

-- Mapa de tablas humanas con huerfanos resueltos por redireccion user->staff
IF OBJECT_ID('tempdb..#repairs') IS NOT NULL DROP TABLE #repairs;
CREATE TABLE #repairs (
    sch SYSNAME, tbl SYSNAME, col SYSNAME, target_schema SYSNAME, target_table SYSNAME
);
INSERT INTO #repairs VALUES
 ('maintenance', 'checklist_executions',     'executed_by', 'box00_adn', 'staff'),
 ('maintenance', 'checklist_templates',      'created_by',  'box00_adn', 'staff'),
 ('dome_iam',    'roles',                    'created_by',  'box00_adn', 'staff'),
 ('engineering', 'dies',                     'created_by',  'box00_adn', 'staff');

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @sql NVARCHAR(MAX), @rows INT;
DECLARE @total_repaired INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col FROM #repairs;
OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @col;
WHILE @@FETCH_STATUS=0
BEGIN
    -- UPDATE: parent.col = users.staff_id WHERE parent.col = users.id AND no esta en staff
    SET @sql = N'UPDATE p SET '+QUOTENAME(@col)+N' = u.staff_id ' +
               N'FROM '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+N' p ' +
               N'JOIN dome_iam.users u ON u.id = p.'+QUOTENAME(@col)+N' ' +
               N'WHERE u.staff_id IS NOT NULL ' +
               N'  AND NOT EXISTS (SELECT 1 FROM box00_adn.staff s WHERE s.id = p.'+QUOTENAME(@col)+N')';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @rows = @@ROWCOUNT;
        PRINT 'OK ' + @sch+'.'+@tbl+'.'+@col + ' -> ' + CAST(@rows AS VARCHAR) + ' filas redirigidas';
        SET @total_repaired = @total_repaired + @rows;
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @sch+'.'+@tbl+'.'+@col + ': ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'Total filas redirigidas user->staff: ' + CAST(@total_repaired AS VARCHAR);
GO

-- Ahora aplicar las FKs sobre las columnas reparadas
PRINT '--- Aplicar FKs post-reparacion ---';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @fk SYSNAME, @sql NVARCHAR(MAX), @orphans INT;
DECLARE @applied INT = 0, @skipped INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
 SELECT * FROM (VALUES
   ('maintenance', 'checklist_executions',     'executed_by', 'box00_adn', 'staff'),
   ('maintenance', 'checklist_templates',      'created_by',  'box00_adn', 'staff'),
   ('dome_iam',    'roles',                    'created_by',  'box00_adn', 'staff'),
   ('engineering', 'dies',                     'created_by',  'box00_adn', 'staff')
 ) AS v(sch, tbl, col, tsch, ttbl);

DECLARE @tsch SYSNAME, @ttbl SYSNAME;
OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @col, @tsch, @ttbl;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @fk = 'FK_'+@tbl+'_'+@col;
    IF LEN(@fk) > 128 SET @fk = LEFT(@fk, 128);

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk)
    BEGIN
        SET @skipped = @skipped + 1;
        FETCH NEXT FROM cur INTO @sch, @tbl, @col, @tsch, @ttbl;
        CONTINUE;
    END

    -- Verificar 0 huerfanos
    SET @sql = N'SELECT @c=COUNT(*) FROM '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+
               N' p WHERE p.'+QUOTENAME(@col)+N' IS NOT NULL AND NOT EXISTS (' +
               N'SELECT 1 FROM '+QUOTENAME(@tsch)+'.'+QUOTENAME(@ttbl)+
               N' t WHERE t.id = p.'+QUOTENAME(@col)+N')';
    SET @orphans = NULL;
    BEGIN TRY EXEC sp_executesql @sql, N'@c INT OUTPUT', @c=@orphans OUTPUT; END TRY BEGIN CATCH END CATCH

    IF @orphans = 0
    BEGIN
        SET @sql = N'ALTER TABLE '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+
                   N' WITH CHECK ADD CONSTRAINT '+QUOTENAME(@fk)+
                   N' FOREIGN KEY ('+QUOTENAME(@col)+N') REFERENCES '+
                   QUOTENAME(@tsch)+'.'+QUOTENAME(@ttbl)+N'(id)';
        BEGIN TRY EXEC sp_executesql @sql; SET @applied = @applied + 1; PRINT 'FK ' + @fk + ' APLICADA';
        END TRY BEGIN CATCH PRINT 'FK ' + @fk + ' ERROR: ' + ERROR_MESSAGE(); END CATCH
    END
    ELSE PRINT 'FK ' + @fk + ' SKIP (orphans=' + CAST(@orphans AS VARCHAR) + ')';

    FETCH NEXT FROM cur INTO @sch, @tbl, @col, @tsch, @ttbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V281 FKs aplicadas: ' + CAST(@applied AS VARCHAR);
PRINT 'V281 FKs ya existian: ' + CAST(@skipped AS VARCHAR);
GO

-- Limpiar huerfanos en commercial.client_orders.quotation_id (6 huerfanos: NULL)
-- Las quotations referenciadas no existen, marcamos como NULL (datos sinteticos)
PRINT '--- Limpiar huerfanos no resolubles (NULL en datos sinteticos) ---';
GO

DECLARE @r INT;

UPDATE commercial.client_orders SET quotation_id = NULL
WHERE quotation_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM commercial.quotations q WHERE q.id=quotation_id);
SET @r = @@ROWCOUNT; PRINT 'client_orders.quotation_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE financial.invoice_lines SET invoice_id = NULL
WHERE invoice_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM commercial.invoices i WHERE i.id=invoice_id);
SET @r = @@ROWCOUNT; PRINT 'financial.invoice_lines.invoice_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE financial.payments SET invoice_id = NULL
WHERE invoice_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM commercial.invoices i WHERE i.id=invoice_id);
SET @r = @@ROWCOUNT; PRINT 'financial.payments.invoice_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE engineering.die_modifications SET project_id = NULL
WHERE project_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.design_projects p WHERE p.id=project_id);
SET @r = @@ROWCOUNT; PRINT 'die_modifications.project_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE quality.vda65_product_audits SET auditor_id = NULL
WHERE auditor_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM compliance.auditors a WHERE a.id=auditor_id);
SET @r = @@ROWCOUNT; PRINT 'vda65_product_audits.auditor_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE procurement.price_revision_formulas SET supplier_id = NULL
WHERE supplier_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM master.suppliers s WHERE s.id=supplier_id);
SET @r = @@ROWCOUNT; PRINT 'price_revision_formulas.supplier_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE commercial.quotations SET project_id = NULL
WHERE project_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.design_projects p WHERE p.id=project_id);
SET @r = @@ROWCOUNT; PRINT 'commercial.quotations.project_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE maintenance.inventory_cycle_counts SET location_id = NULL
WHERE location_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM master.locations l WHERE l.id=location_id);
SET @r = @@ROWCOUNT; PRINT 'inventory_cycle_counts.location_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE nexus.cost_imputations SET work_order_id = NULL
WHERE work_order_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM maintenance.work_orders w WHERE w.id=work_order_id);
SET @r = @@ROWCOUNT; PRINT 'nexus.cost_imputations.work_order_id NULL: ' + CAST(@r AS VARCHAR);

UPDATE logistics.returns SET delivery_note_id = NULL
WHERE delivery_note_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM commercial.delivery_notes dn WHERE dn.id=delivery_note_id);
SET @r = @@ROWCOUNT; PRINT 'logistics.returns.delivery_note_id NULL: ' + CAST(@r AS VARCHAR);
GO

-- Ahora aplicar las FKs sobre estas columnas limpiadas
PRINT '--- Aplicar FKs post-limpieza ---';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @fk SYSNAME, @sql NVARCHAR(MAX);
DECLARE @tsch SYSNAME, @ttbl SYSNAME;
DECLARE @applied INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
 SELECT * FROM (VALUES
   ('commercial', 'client_orders',                'quotation_id',     'commercial',  'quotations'),
   ('financial',  'invoice_lines',                'invoice_id',       'commercial',  'invoices'),
   ('financial',  'payments',                     'invoice_id',       'commercial',  'invoices'),
   ('engineering','die_modifications',            'project_id',       'engineering', 'design_projects'),
   ('quality',    'vda65_product_audits',         'auditor_id',       'compliance',  'auditors'),
   ('procurement','price_revision_formulas',      'supplier_id',      'master',      'suppliers'),
   ('commercial', 'quotations',                   'project_id',       'engineering', 'design_projects'),
   ('maintenance','inventory_cycle_counts',       'location_id',      'master',      'locations'),
   ('nexus',      'cost_imputations',             'work_order_id',    'maintenance', 'work_orders'),
   ('logistics',  'returns',                      'delivery_note_id', 'commercial',  'delivery_notes')
 ) AS v(sch, tbl, col, tsch, ttbl);

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @col, @tsch, @ttbl;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @fk = 'FK_'+@tbl+'_'+@col;
    IF LEN(@fk) > 128 SET @fk = LEFT(@fk, 128);
    IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk)
    BEGIN
        SET @sql = N'ALTER TABLE '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+
                   N' WITH CHECK ADD CONSTRAINT '+QUOTENAME(@fk)+
                   N' FOREIGN KEY ('+QUOTENAME(@col)+N') REFERENCES '+
                   QUOTENAME(@tsch)+'.'+QUOTENAME(@ttbl)+N'(id)';
        BEGIN TRY EXEC sp_executesql @sql; SET @applied = @applied + 1;
        END TRY BEGIN CATCH PRINT 'ERR ' + @fk + ': ' + ERROR_MESSAGE(); END CATCH
    END
    FETCH NEXT FROM cur INTO @sch, @tbl, @col, @tsch, @ttbl;
END
CLOSE cur; DEALLOCATE cur;
PRINT 'V281 FKs post-limpieza aplicadas: ' + CAST(@applied AS VARCHAR);
GO

-- Resumen final
DECLARE @residual INT, @nfk INT, @nfk_nt INT;
SELECT @residual = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id'
  AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);
SELECT @nfk = COUNT(*) FROM sys.foreign_keys;
SELECT @nfk_nt = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
PRINT '';
PRINT '=== V281 estado final ===';
PRINT '  *_id sin FK: ' + CAST(@residual AS VARCHAR);
PRINT '  FKs totales: ' + CAST(@nfk AS VARCHAR);
PRINT '  FKs no_trust: ' + CAST(@nfk_nt AS VARCHAR);
GO
