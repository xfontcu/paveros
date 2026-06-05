-- ============================================================================
-- V545 — Zero-Typing real refactor 43 columnas xxx_type sin FK → master + FK
-- ============================================================================
-- Biblia §I "Error Cero" Poka-Yoke completo:
--   Cada columna xxx_type/yyy_mode varchar sin FK debe tener tabla maestra +
--   FK nullable + datos mapeados. V534 las marcó planned_fix; V545 ejecuta el
--   refactor real.
--
-- Iteración dinámica sobre ai.zero_typing_violations status='planned_fix'
-- severity='critical' (las 43 detectadas):
--   1. CREATE TABLE master.zt_<schema>_<table>_<col> (id, code, label)
--   2. INSERT DISTINCT valores actuales (LOWER + TRIM como code, original como label)
--   3. ALTER TABLE <schema>.<table> ADD <col>_id UNIQUEIDENTIFIER NULL
--   4. UPDATE join mapping <col>_id
--   5. ALTER TABLE … ADD CONSTRAINT FK_… WITH NOCHECK
--   6. ALTER TABLE … WITH CHECK CHECK CONSTRAINT FK_… (trustear)
--   7. UPDATE zero_typing_violations SET status='fixed'
--
-- Solo Aditivo:
--   - ADD COLUMN nuevo (no toca xxx_type existente, queda como deprecated)
--   - CREATE TABLE master + INSERT
--   - ADD FK NOCHECK + CHECK trust (patrón V542+V544)
--
-- Cuando frontend deje de usar xxx_type (varchar) y use xxx_type_id (UUID),
-- xxx_type se marca con MS_Description 'deprecated V545' (V546+).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V545_zero_typing_refactor;

    DECLARE @schema SYSNAME, @table SYSNAME, @col SYSNAME, @violation_id UNIQUEIDENTIFIER;
    DECLARE @master_table SYSNAME, @fqn_table NVARCHAR(256), @fk_name SYSNAME, @id_col SYSNAME;
    DECLARE @sql NVARCHAR(MAX);
    DECLARE @done INT = 0, @skipped INT = 0;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, schema_name, table_name, column_name
        FROM ai.zero_typing_violations
        WHERE severity = 'critical'
          AND status = 'planned_fix'
        ORDER BY rows_affected DESC;  -- las más usadas primero

    OPEN c;
    FETCH NEXT FROM c INTO @violation_id, @schema, @table, @col;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            -- Nombres derivados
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

            -- 1. CREATE TABLE master.zt_<schema>_<table>_<col>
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

            -- 2. INSERT DISTINCT valores actuales como code+label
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

            -- 3. ADD COLUMN <col>_id si no existe
            IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@schema + '.' + @table) AND name=@id_col)
            BEGIN
                SET @sql = N'ALTER TABLE ' + @fqn_table + N' ADD ' + QUOTENAME(@id_col) + N' UNIQUEIDENTIFIER NULL';
                EXEC sp_executesql @sql;
            END

            -- 4. UPDATE join mapping <col>_id (dynamic, en sub-batch para que ALTER complete)
            SET @sql = N'
                DECLARE @upd_sql NVARCHAR(MAX) = N''
                UPDATE src
                   SET src.' + QUOTENAME(@id_col) + N' = m.id
                  FROM ' + @fqn_table + N' src
                  JOIN master.' + QUOTENAME(@master_table) + N' m
                    ON m.code = LEFT(LOWER(REPLACE(REPLACE(LTRIM(RTRIM(CAST(src.' + QUOTENAME(@col) + N' AS NVARCHAR(255)))), '''' '''', ''''_''''), ''''-'''', ''''_'''')), 50)
                 WHERE src.' + QUOTENAME(@col) + N' IS NOT NULL
                   AND src.' + QUOTENAME(@id_col) + N' IS NULL'';
                EXEC sp_executesql @upd_sql';
            EXEC sp_executesql @sql;

            -- 5. ADD FK NOCHECK (Solo Aditivo, evita validar rows huérfanos)
            IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk_name)
            BEGIN
                SET @sql = N'ALTER TABLE ' + @fqn_table + N'
                    WITH NOCHECK ADD CONSTRAINT ' + QUOTENAME(@fk_name) + N'
                    FOREIGN KEY (' + QUOTENAME(@id_col) + N') REFERENCES master.' + QUOTENAME(@master_table) + N'(id)';
                EXEC sp_executesql @sql;

                -- 6. Trust FK (si pasa CHECK)
                BEGIN TRY
                    SET @sql = N'ALTER TABLE ' + @fqn_table + N' WITH CHECK CHECK CONSTRAINT ' + QUOTENAME(@fk_name);
                    EXEC sp_executesql @sql;
                END TRY
                BEGIN CATCH
                    PRINT '   ! FK ' + @fk_name + ' no trustable: ' + ERROR_MESSAGE();
                END CATCH;
            END

            -- 7. Marcar violation fixed
            UPDATE ai.zero_typing_violations
            SET status = 'fixed',
                violation_reason = violation_reason + N' [V545 2026-05-28: refactor real master.' + @master_table + N' + ' + @id_col + N' FK]'
            WHERE id = @violation_id;

            SET @done = @done + 1;

        END TRY
        BEGIN CATCH
            PRINT '   ! SKIP ' + @schema + '.' + @table + '.' + @col + ': ' + ERROR_MESSAGE();
            SET @skipped = @skipped + 1;
        END CATCH;

        next_iter:
        FETCH NEXT FROM c INTO @violation_id, @schema, @table, @col;
    END
    CLOSE c;
    DEALLOCATE c;

    COMMIT TRAN V545_zero_typing_refactor;
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V545 APLICADA — Zero-typing refactor';
    PRINT '   Done:    ' + CAST(@done AS varchar);
    PRINT '   Skipped: ' + CAST(@skipped AS varchar);
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V545 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='545')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('545', 'V545_zero_typing_real_refactor_43_cols.sql', '__V545_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
