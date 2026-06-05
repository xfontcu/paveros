-- V315: CHECK constraints en precios/costes/amounts
--
-- 117 columnas de tipo decimal/money/int relacionadas con dinero sin CHECK >=0.
-- Skip si hay datos negativos (deuda data), aplicar al resto.
--
-- Excepciones legítimas (pueden ser negativos):
--   - variance, delta, deviation (pueden ser +/-)
--   - profit, margin (pueden ser negativos = pérdida)
--   - balance (puede ser negativo = deudor)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V315: CHECK price/cost/amount nonneg ===';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @sql NVARCHAR(MAX), @ck SYSNAME;
DECLARE @applied INT = 0, @skip_data INT = 0, @skip_legit INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT OBJECT_SCHEMA_NAME(c.object_id), OBJECT_NAME(c.object_id), c.name
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0
      AND tp.name IN ('decimal','numeric','money','int','bigint')
      AND (c.name LIKE '%price%' OR c.name LIKE '%cost%' OR c.name LIKE '%amount%'
           OR c.name LIKE '%_eur' OR c.name LIKE '%_usd')
      AND c.name NOT LIKE '%description%'
      AND c.is_computed = 0
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History'
      AND t.temporal_type <> 1
      -- Excluir columnas que SI pueden ser negativas
      AND c.name NOT LIKE '%variance%'
      AND c.name NOT LIKE '%delta%'
      AND c.name NOT LIKE '%deviation%'
      AND c.name NOT LIKE '%profit%'
      AND c.name NOT LIKE '%margin%'
      AND c.name NOT LIKE '%balance%'
      AND c.name NOT LIKE '%adjust%'
      AND c.name NOT LIKE '%impact%'  -- cost_impact puede ser positivo o negativo
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @ck = 'CK_' + @tbl + '_' + @col + '_nonneg';
    IF LEN(@ck) > 128 SET @ck = LEFT(@ck, 128);

    -- Verificar 0 negativos antes de WITH CHECK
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
    ELSE IF @viol > 0
        SET @skip_data = @skip_data + 1;
    ELSE
        SET @skip_legit = @skip_legit + 1;

    FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'CHECK aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'Skip por datos negativos: ' + CAST(@skip_data AS VARCHAR);
PRINT 'Skip por error: ' + CAST(@skip_legit AS VARCHAR);

DECLARE @total_check INT;
SELECT @total_check = COUNT(*) FROM sys.check_constraints;
PRINT 'Total CHECK en BD: ' + CAST(@total_check AS VARCHAR);
GO
