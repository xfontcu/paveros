-- V316: CHECK >= 0 masivo para counters, durations, masses, percents
--
-- Patrones detectados sin CHECK que deben ser >=0:
--   count (101), attempts, number (44)
--   hours (42), days (39), minutes (65), seconds (31)
--   strokes (12), mass (32), length (117)
--   percent (136) - especial: tambien <= 100
--
-- Reglas:
--   - Si datos tienen negativos: skip + registrar
--   - Patron percent: <= 100 ademas

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V316: CHECK masivo nonneg ===';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @sql NVARCHAR(MAX), @ck SYSNAME;
DECLARE @applied_nonneg INT = 0, @applied_pct INT = 0, @skip_data INT = 0;
DECLARE @is_pct BIT;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        OBJECT_SCHEMA_NAME(c.object_id),
        OBJECT_NAME(c.object_id),
        c.name,
        CASE WHEN c.name LIKE '%[_]pct' OR c.name LIKE '%[_]percent%' OR c.name LIKE '%[_]percentage%' THEN 1 ELSE 0 END
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0
      AND tp.name IN ('decimal','numeric','int','bigint','smallint','float','real')
      AND c.is_computed = 0
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History'
      AND t.temporal_type <> 1
      AND (
        c.name LIKE '%[_]count' OR c.name LIKE '%[_]attempts'
        OR c.name LIKE '%[_]num' OR c.name LIKE '%[_]number'
        OR c.name LIKE '%[_]hours' OR c.name LIKE '%[_]days'
        OR c.name LIKE '%[_]minutes' OR c.name LIKE '%[_]seconds'
        OR c.name LIKE '%[_]kg' OR c.name LIKE '%[_]g' OR c.name LIKE '%[_]mg'
        OR c.name LIKE '%[_]mm' OR c.name LIKE '%[_]cm'
        OR c.name LIKE '%[_]pct' OR c.name LIKE '%[_]percent%' OR c.name LIKE '%[_]percentage%'
        OR c.name LIKE '%[_]strokes'
      )
      -- Excluir columnas que pueden ser negativas
      AND c.name NOT LIKE '%delta%'
      AND c.name NOT LIKE '%diff%'
      AND c.name NOT LIKE '%variance%'
      AND c.name NOT LIKE '%deviation%'
      AND c.name NOT LIKE '%offset%'
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col, @is_pct;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Verificar 0 negativos
    DECLARE @viol INT = 0;
    SET @sql = N'SELECT @v = COUNT(*) FROM ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' WHERE ' + QUOTENAME(@col) + N' < 0';
    BEGIN TRY EXEC sp_executesql @sql, N'@v INT OUTPUT', @v=@viol OUTPUT; END TRY BEGIN CATCH SET @viol=-1; END CATCH

    IF @viol = 0
    BEGIN
        IF @is_pct = 1
        BEGIN
            -- Verificar tambien que datos no superen 100 (excepto NULL)
            DECLARE @over100 INT = 0;
            SET @sql = N'SELECT @v = COUNT(*) FROM ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' WHERE ' + QUOTENAME(@col) + N' > 100';
            BEGIN TRY EXEC sp_executesql @sql, N'@v INT OUTPUT', @v=@over100 OUTPUT; END TRY BEGIN CATCH SET @over100=-1; END CATCH

            IF @over100 = 0
            BEGIN
                SET @ck = 'CK_' + @tbl + '_' + @col + '_pct';
                IF LEN(@ck) > 128 SET @ck = LEFT(@ck, 128);
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
                           N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@ck) +
                           N' CHECK (' + QUOTENAME(@col) + N' IS NULL OR (' + QUOTENAME(@col) + N' >= 0 AND ' + QUOTENAME(@col) + N' <= 100))';
                BEGIN TRY EXEC sp_executesql @sql; SET @applied_pct = @applied_pct + 1; END TRY BEGIN CATCH END CATCH
            END
            ELSE IF @over100 > 0
            BEGIN
                -- Solo nonneg, no rango
                SET @ck = 'CK_' + @tbl + '_' + @col + '_nonneg';
                IF LEN(@ck) > 128 SET @ck = LEFT(@ck, 128);
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
                           N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@ck) +
                           N' CHECK (' + QUOTENAME(@col) + N' IS NULL OR ' + QUOTENAME(@col) + N' >= 0)';
                BEGIN TRY EXEC sp_executesql @sql; SET @applied_nonneg = @applied_nonneg + 1; END TRY BEGIN CATCH END CATCH
            END
        END
        ELSE
        BEGIN
            SET @ck = 'CK_' + @tbl + '_' + @col + '_nonneg';
            IF LEN(@ck) > 128 SET @ck = LEFT(@ck, 128);
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
                       N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@ck) +
                       N' CHECK (' + QUOTENAME(@col) + N' IS NULL OR ' + QUOTENAME(@col) + N' >= 0)';
            BEGIN TRY EXEC sp_executesql @sql; SET @applied_nonneg = @applied_nonneg + 1; END TRY BEGIN CATCH END CATCH
        END
    END
    ELSE IF @viol > 0
        SET @skip_data = @skip_data + 1;

    FETCH NEXT FROM cur INTO @sch, @tbl, @col, @is_pct;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'CHECK nonneg aplicados: ' + CAST(@applied_nonneg AS VARCHAR);
PRINT 'CHECK pct (0-100) aplicados: ' + CAST(@applied_pct AS VARCHAR);
PRINT 'Skip por datos negativos: ' + CAST(@skip_data AS VARCHAR);

DECLARE @t INT;
SELECT @t = COUNT(*) FROM sys.check_constraints;
PRINT 'Total CHECK en BD: ' + CAST(@t AS VARCHAR);
GO
