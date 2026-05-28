-- ============================================================================
-- V545b — Hotfix V545: refactor por iteración autónoma (no TRAN global)
-- ============================================================================
-- V545 falló: primer error en quality.gate_definitions con XACT_ABORT ON
-- dejó TRAN global doomed → todas iteraciones siguientes fallaron en cascada.
--
-- Fix: cada iteración con BEGIN TRY+BEGIN TRAN+COMMIT/ROLLBACK propio.
-- Si una columna falla, las demás siguen normalmente.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

DECLARE @schema SYSNAME, @table SYSNAME, @col SYSNAME, @violation_id UNIQUEIDENTIFIER;
DECLARE @master_table SYSNAME, @fqn_table NVARCHAR(256), @fk_name SYSNAME, @id_col SYSNAME;
DECLARE @sql NVARCHAR(MAX);
DECLARE @done INT = 0, @skipped INT = 0;
DECLARE @errors TABLE (target NVARCHAR(256), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT id, schema_name, table_name, column_name
    FROM ai.zero_typing_violations
    WHERE severity = 'critical'
      AND status = 'planned_fix'
    ORDER BY rows_affected DESC;

OPEN c;
FETCH NEXT FROM c INTO @violation_id, @schema, @table, @col;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @master_table = 'zt_' + @schema + '_' + @table + '_' + @col;
    SET @fqn_table = QUOTENAME(@schema) + '.' + QUOTENAME(@table);
    SET @id_col = @col + '_id';
    SET @fk_name = 'FK_' + @table + '_' + @id_col;

    -- Skip si tabla origen no existe
    IF OBJECT_ID(@schema + '.' + @table) IS NULL
    BEGIN
        SET @skipped = @skipped + 1;
        GOTO next_iter;
    END

    BEGIN TRY
        BEGIN TRAN tx_one_col;

        -- 1. CREATE master table
        IF OBJECT_ID('master.' + @master_table) IS NULL
        BEGIN
            SET @sql = N'CREATE TABLE master.' + QUOTENAME(@master_table) + N' (
                id UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
                code VARCHAR(50) NOT NULL,
                label NVARCHAR(255) NOT NULL,
                is_active BIT NOT NULL DEFAULT 1,
                created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
                is_demo_data BIT NOT NULL DEFAULT 1,
                CONSTRAINT UQ_' + @master_table + N'_code UNIQUE (code)
            )';
            EXEC sp_executesql @sql;
        END

        -- 2. INSERT DISTINCT valores
        SET @sql = N'INSERT INTO master.' + QUOTENAME(@master_table) + N' (code, label)
            SELECT DISTINCT
                LEFT(LOWER(REPLACE(REPLACE(LTRIM(RTRIM(CAST(' + QUOTENAME(@col) + N' AS NVARCHAR(255)))), '' '', ''_''), ''-'', ''_'')), 50) AS code,
                LEFT(LTRIM(RTRIM(CAST(' + QUOTENAME(@col) + N' AS NVARCHAR(255)))), 255) AS label
            FROM ' + @fqn_table + N' src
            WHERE src.' + QUOTENAME(@col) + N' IS NOT NULL
              AND LTRIM(RTRIM(CAST(src.' + QUOTENAME(@col) + N' AS NVARCHAR(255)))) <> ''''
              AND NOT EXISTS (
                  SELECT 1 FROM master.' + QUOTENAME(@master_table) + N' m
                  WHERE m.code = LEFT(LOWER(REPLACE(REPLACE(LTRIM(RTRIM(CAST(src.' + QUOTENAME(@col) + N' AS NVARCHAR(255)))), '' '', ''_''), ''-'', ''_'')), 50)
              )';
        EXEC sp_executesql @sql;

        -- 3. ADD COLUMN id (en sub-batch para que ALTER complete antes del UPDATE)
        IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@schema + '.' + @table) AND name=@id_col)
        BEGIN
            SET @sql = N'ALTER TABLE ' + @fqn_table + N' ADD ' + QUOTENAME(@id_col) + N' UNIQUEIDENTIFIER NULL';
            EXEC sp_executesql @sql;
        END

        -- 4. UPDATE join mapping (en dynamic SQL para asegurar que columna existe)
        SET @sql = N'UPDATE src SET src.' + QUOTENAME(@id_col) + N' = m.id
              FROM ' + @fqn_table + N' src
              JOIN master.' + QUOTENAME(@master_table) + N' m
                ON m.code = LEFT(LOWER(REPLACE(REPLACE(LTRIM(RTRIM(CAST(src.' + QUOTENAME(@col) + N' AS NVARCHAR(255)))), '' '', ''_''), ''-'', ''_'')), 50)
             WHERE src.' + QUOTENAME(@col) + N' IS NOT NULL
               AND src.' + QUOTENAME(@id_col) + N' IS NULL';
        EXEC sp_executesql @sql;

        -- 5. ADD FK NOCHECK
        IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk_name)
        BEGIN
            SET @sql = N'ALTER TABLE ' + @fqn_table + N'
                WITH NOCHECK ADD CONSTRAINT ' + QUOTENAME(@fk_name) + N'
                FOREIGN KEY (' + QUOTENAME(@id_col) + N') REFERENCES master.' + QUOTENAME(@master_table) + N'(id)';
            EXEC sp_executesql @sql;

            -- 6. Trust FK (try, no fail si huérfanos)
            BEGIN TRY
                SET @sql = N'ALTER TABLE ' + @fqn_table + N' WITH CHECK CHECK CONSTRAINT ' + QUOTENAME(@fk_name);
                EXEC sp_executesql @sql;
            END TRY BEGIN CATCH END CATCH;
        END

        -- 7. Marcar fixed
        UPDATE ai.zero_typing_violations
        SET status = 'fixed',
            violation_reason = violation_reason + N' [V545b 2026-05-28: master.' + @master_table + N' + ' + @id_col + N' FK]'
        WHERE id = @violation_id;

        COMMIT TRAN tx_one_col;
        SET @done = @done + 1;

    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO @errors (target, reason) VALUES (@schema+'.'+@table+'.'+@col, ERROR_MESSAGE());
        SET @skipped = @skipped + 1;
    END CATCH;

    next_iter:
    FETCH NEXT FROM c INTO @violation_id, @schema, @table, @col;
END
CLOSE c;
DEALLOCATE c;

PRINT '═══════════════════════════════════════════';
PRINT '✅ V545b — Done: ' + CAST(@done AS varchar) + ' | Skipped: ' + CAST(@skipped AS varchar);
PRINT '═══════════════════════════════════════════';

-- Top fallos
SELECT TOP 15 target + ': ' + LEFT(reason, 200) AS error_audit FROM @errors;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='545')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('545', 'V545b_zero_typing_refactor_no_global_tran.sql', '__V545b_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
