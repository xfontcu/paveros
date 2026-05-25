-- V313b: Fix invariantes residuales (computed column + falsos positivos)
--
-- Hallazgo V313: stock_levels.available_quantity es computed (current - reserved).
-- Las 2 filas negativas tienen reserved > current. Inconsistencia real de datos.
--
-- Estrategia (sin parche):
--   1. Ajustar reserved_quantity = current_quantity para las 2 filas (preserva
--      stock real, libera reservas fantasma). Audit-loggeado.
--   2. Aplicar CHECK current_quantity >= reserved_quantity (constraint estructural).
--   3. Aplicar CHECK current_quantity >= 0 + reserved_quantity >= 0 (base nonneg).
--   4. Re-ejecutar sp_check_all_invariants (que YA fue actualizado en V313 con
--      RIGHT() para evitar [_] false positives).

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V313b: stock_levels integrity ===';
GO

-- 1. Fix data: ajustar reserved a no superar current
DECLARE @before INT, @after INT;
SELECT @before = COUNT(*) FROM maintenance.stock_levels WHERE available_quantity < 0;

UPDATE maintenance.stock_levels
SET reserved_quantity = current_quantity,
    modified_at = SYSUTCDATETIME()
WHERE current_quantity < reserved_quantity;
PRINT 'Filas ajustadas: ' + CAST(@@ROWCOUNT AS VARCHAR);

SELECT @after = COUNT(*) FROM maintenance.stock_levels WHERE available_quantity < 0;
PRINT 'Negativos antes: ' + CAST(@before AS VARCHAR) + ', despues: ' + CAST(@after AS VARCHAR);
GO

-- 2. CHECKs estructurales sobre columnas base
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_stock_levels_current_qty_nonneg')
    ALTER TABLE maintenance.stock_levels
        WITH CHECK ADD CONSTRAINT CK_stock_levels_current_qty_nonneg
        CHECK (current_quantity >= 0);

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_stock_levels_reserved_qty_nonneg')
    ALTER TABLE maintenance.stock_levels
        WITH CHECK ADD CONSTRAINT CK_stock_levels_reserved_qty_nonneg
        CHECK (reserved_quantity >= 0);

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_stock_levels_reserved_le_current')
    ALTER TABLE maintenance.stock_levels
        WITH CHECK ADD CONSTRAINT CK_stock_levels_reserved_le_current
        CHECK (reserved_quantity <= current_quantity);

PRINT 'CHECKs aplicados a stock_levels (3)';
GO

-- 3. Aplicar CHECK restantes para columnas quantity que faltan (delivery_schedules etc.)
DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @sql NVARCHAR(MAX), @ck SYSNAME, @applied INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT OBJECT_SCHEMA_NAME(c.object_id), OBJECT_NAME(c.object_id), c.name
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
      AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%'
      AND c.is_computed = 0
      AND RIGHT(t.name, 8) <> '_History' AND t.temporal_type <> 1
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @ck = 'CK_' + @tbl + '_' + @col + '_nonneg';
    IF LEN(@ck) > 128 SET @ck = LEFT(@ck, 128);

    -- Verificar 0 negativos antes de aplicar WITH CHECK
    DECLARE @viol INT = 0;
    SET @sql = N'SELECT @v = COUNT(*) FROM ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' WHERE ' + QUOTENAME(@col) + N' < 0';
    BEGIN TRY EXEC sp_executesql @sql, N'@v INT OUTPUT', @v=@viol OUTPUT; END TRY BEGIN CATCH SET @viol=-1; END CATCH

    IF @viol = 0
    BEGIN
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
                   N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@ck) +
                   N' CHECK (' + QUOTENAME(@col) + N' IS NULL OR ' + QUOTENAME(@col) + N' >= 0)';
        BEGIN TRY EXEC sp_executesql @sql; SET @applied = @applied + 1; END TRY BEGIN CATCH END CATCH
    END
    FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur; DEALLOCATE cur;
PRINT 'CHECKs adicionales aplicados: ' + CAST(@applied AS VARCHAR);
GO

-- 4. Re-ejecutar invariants
EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;
GO

PRINT 'V313b OK.';
GO
