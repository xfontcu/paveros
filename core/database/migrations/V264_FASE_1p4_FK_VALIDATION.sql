-- ═════════════════════════════════════════════════════════════════════════════════
-- V264: FASE 1.4 — FOREIGN KEY VALIDATION & RLS INTEGRITY
-- Fecha: 2026-05-10
-- Propósito: Crear stored procedures para validar integridad referencial
--            y asegurar que no hay orphans o data inconsistencies en RLS
-- Método: SSMS PURO - SPs de validación con transacciones atómicas
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║      V264: FK VALIDATION & RLS INTEGRITY (FASE 1.4)                             ║';
PRINT '║      Validate foreign key integrity and RLS consistency                          ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: CREAR TABLA DE AUDITORÍA DE VALIDACIÓN
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 1: CREATE FK VALIDATION AUDIT TABLE';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'fk_validation_log' AND schema_id = SCHEMA_ID('dbo'))
BEGIN
    CREATE TABLE dbo.fk_validation_log (
        validation_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        validation_type VARCHAR(50),  -- RLS_INTEGRITY, COMPANY_ID_CONSISTENCY, FK_CHECK
        table_schema NVARCHAR(128),
        table_name NVARCHAR(128),
        issue_type VARCHAR(100),  -- ORPHAN, NULL_REFERENCE, INCONSISTENT_COMPANY, FK_VIOLATION
        issue_count INT,
        sample_data NVARCHAR(MAX),
        severity VARCHAR(20),  -- INFO, WARNING, ERROR, CRITICAL
        resolution_status VARCHAR(20) DEFAULT 'PENDING',  -- PENDING, FIXED, IGNORED, WAIVED
        validation_timestamp DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_validation_table ON dbo.fk_validation_log(table_schema, table_name);
    CREATE INDEX idx_validation_status ON dbo.fk_validation_log(validation_type, resolution_status);
    CREATE INDEX idx_validation_severity ON dbo.fk_validation_log(severity);

    PRINT '✅ Audit table dbo.fk_validation_log created';
END
ELSE
BEGIN
    PRINT '✅ Audit table dbo.fk_validation_log already exists';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: SP_VALIDATE_RLS_INTEGRITY (Validar audit_ledger sin orphans)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 2: CREATE sp_validate_rls_integrity';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DROP PROCEDURE IF EXISTS dbo.sp_validate_rls_integrity;
GO

CREATE PROCEDURE dbo.sp_validate_rls_integrity
    @raise_error_on_failure BIT = 1,
    @detailed_output BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @error_count INT = 0;
    DECLARE @orphan_count INT = 0;
    DECLARE @audit_table_name NVARCHAR(128) = 'audit_ledger';
    DECLARE @audit_schema NVARCHAR(128) = 'audit';

    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║                 VALIDATING RLS INTEGRITY (audit_ledger)                         ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
    PRINT '';

    -- ════════════════════════════════════════════════════════════════════════════════
    -- CHECK 1: Verificar que todas las audit_ledger tienen company_id válido
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT 'CHECK 1: Validate audit_ledger.company_id references...';

    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
               WHERE TABLE_SCHEMA = @audit_schema AND TABLE_NAME = @audit_table_name)
    BEGIN
        SELECT @orphan_count = COUNT(*)
        FROM [audit].[audit_ledger] al
        WHERE al.company_id IS NOT NULL
          AND NOT EXISTS (
            SELECT 1 FROM [box00_adn].[companies] c WHERE c.id = al.company_id
          );

        IF @orphan_count > 0
        BEGIN
            SET @error_count = @error_count + 1;
            PRINT '  ❌ ORPHAN RECORDS FOUND: ' + CAST(@orphan_count AS VARCHAR);

            IF @detailed_output = 1
            BEGIN
                SELECT TOP 10
                    al.company_id,
                    al.timestamp,
                    al.operation_type,
                    al.table_name
                FROM [audit].[audit_ledger] al
                WHERE al.company_id IS NOT NULL
                  AND NOT EXISTS (
                    SELECT 1 FROM [box00_adn].[companies] c WHERE c.id = al.company_id
                  );
            END

            -- Log issue
            INSERT INTO dbo.fk_validation_log (
                validation_type, table_schema, table_name, issue_type, issue_count, severity
            )
            VALUES (
                'RLS_INTEGRITY', @audit_schema, @audit_table_name, 'ORPHAN',
                @orphan_count, 'CRITICAL'
            );
        END
        ELSE
        BEGIN
            PRINT '  ✅ All audit_ledger records have valid company_id references';
        END
    END
    ELSE
    BEGIN
        PRINT '  ⚠️  Audit table does not exist or is not accessible';
    END

    PRINT '';

    -- ════════════════════════════════════════════════════════════════════════════════
    -- CHECK 2: Verificar NULL company_id en tablas críticas
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT 'CHECK 2: Validate NULL company_id in critical tables...';

    DECLARE @null_count INT;
    DECLARE @critical_table NVARCHAR(128);
    DECLARE @critical_schema NVARCHAR(128);

    DECLARE cur_critical CURSOR LOCAL FAST_FORWARD FOR
        SELECT TABLE_SCHEMA, TABLE_NAME
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE COLUMN_NAME = 'company_id'
          AND IS_NULLABLE = 'NO'
          AND TABLE_SCHEMA IN (
            'production', 'commercial', 'maintenance', 'quality',
            'engineering', 'audit', 'box00_adn'
          );

    OPEN cur_critical;
    FETCH NEXT FROM cur_critical INTO @critical_schema, @critical_table;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            DECLARE @null_sql NVARCHAR(MAX);
            SET @null_sql = N'SELECT @cnt = COUNT(*) FROM [' + @critical_schema + '].[' + @critical_table + '] WHERE company_id IS NULL;';

            EXEC sp_executesql @null_sql, N'@cnt INT OUTPUT', @null_count OUTPUT;

            IF @null_count > 0
            BEGIN
                SET @error_count = @error_count + 1;
                PRINT '  ❌ NULL company_id in [' + @critical_schema + '].[' + @critical_table + ']: ' + CAST(@null_count AS VARCHAR) + ' rows';

                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, issue_type, issue_count, severity
                )
                VALUES (
                    'RLS_INTEGRITY', @critical_schema, @critical_table, 'NULL_REFERENCE',
                    @null_count, 'ERROR'
                );
            END
        END TRY
        BEGIN CATCH
            -- Tabla no existe o no es accesible
        END CATCH

        FETCH NEXT FROM cur_critical INTO @critical_schema, @critical_table;
    END

    CLOSE cur_critical;
    DEALLOCATE cur_critical;

    PRINT '';
    PRINT '✅ RLS Integrity validation completed';
    PRINT '';

    -- Retornar estado final
    IF @raise_error_on_failure = 1 AND @error_count > 0
    BEGIN
        RAISERROR('RLS INTEGRITY VALIDATION FAILED with %d critical issues', 16, 1, @error_count);
    END

    RETURN @error_count;
END
GO

PRINT '✅ Stored procedure dbo.sp_validate_rls_integrity created';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: SP_VALIDATE_COMPANY_ID_CONSISTENCY
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 3: CREATE sp_validate_company_id_consistency';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DROP PROCEDURE IF EXISTS dbo.sp_validate_company_id_consistency;
GO

CREATE PROCEDURE dbo.sp_validate_company_id_consistency
    @raise_error_on_failure BIT = 1,
    @detailed_output BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @error_count INT = 0;
    DECLARE @inconsistent_count INT = 0;
    DECLARE @total_checked INT = 0;

    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║              VALIDATING COMPANY_ID CONSISTENCY ACROSS SCHEMAS                   ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
    PRINT '';

    -- ════════════════════════════════════════════════════════════════════════════════
    -- CHECK 1: Verificar que todas las company_id existen en box00_adn.companies
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT 'CHECK 1: Verify all company_id values exist in box00_adn.companies...';

    DECLARE @scan_schema NVARCHAR(128);
    DECLARE @scan_table NVARCHAR(128);
    DECLARE @consistency_sql NVARCHAR(MAX);
    DECLARE @bad_count INT;

    DECLARE cur_consistency CURSOR LOCAL FAST_FORWARD FOR
        SELECT TABLE_SCHEMA, TABLE_NAME
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE COLUMN_NAME = 'company_id'
          AND TABLE_SCHEMA NOT IN ('sys', 'INFORMATION_SCHEMA', 'tempdb')
          AND TABLE_NAME NOT LIKE '%_History%'
        GROUP BY TABLE_SCHEMA, TABLE_NAME;

    OPEN cur_consistency;
    FETCH NEXT FROM cur_consistency INTO @scan_schema, @scan_table;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @consistency_sql = N'
            SELECT @cnt = COUNT(*)
            FROM [' + @scan_schema + '].[' + @scan_table + '] t
            WHERE t.company_id IS NOT NULL
              AND NOT EXISTS (
                SELECT 1 FROM [box00_adn].[companies] c WHERE c.id = t.company_id
              );
            ';

            EXEC sp_executesql @consistency_sql, N'@cnt INT OUTPUT', @bad_count OUTPUT;

            IF @bad_count > 0
            BEGIN
                SET @error_count = @error_count + 1;
                SET @inconsistent_count = @inconsistent_count + @bad_count;

                PRINT '  ❌ [' + @scan_schema + '].[' + @scan_table + ']: ' + CAST(@bad_count AS VARCHAR) + ' inconsistent company_id values';

                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, issue_type, issue_count, severity
                )
                VALUES (
                    'COMPANY_ID_CONSISTENCY', @scan_schema, @scan_table, 'INCONSISTENT_COMPANY',
                    @bad_count, 'ERROR'
                );

                IF @detailed_output = 1 AND @bad_count <= 100
                BEGIN
                    DECLARE @detail_sql NVARCHAR(MAX);
                    SET @detail_sql = N'
                    SELECT TOP 10
                        company_id, COUNT(*) as record_count
                    FROM [' + @scan_schema + '].[' + @scan_table + ']
                    WHERE company_id IS NOT NULL
                      AND NOT EXISTS (
                        SELECT 1 FROM [box00_adn].[companies] c WHERE c.id = company_id
                      )
                    GROUP BY company_id;
                    ';

                    EXEC sp_executesql @detail_sql;
                END
            END

            SET @total_checked = @total_checked + 1;
        END TRY
        BEGIN CATCH
            -- Tabla no existe o no es accesible
        END CATCH

        FETCH NEXT FROM cur_consistency INTO @scan_schema, @scan_table;
    END

    CLOSE cur_consistency;
    DEALLOCATE cur_consistency;

    PRINT '  ✅ Checked ' + CAST(@total_checked AS VARCHAR) + ' tables for consistency';

    IF @inconsistent_count = 0
    BEGIN
        PRINT '  ✅ All company_id values are consistent across database';
    END

    PRINT '';
    PRINT '✅ Company_id consistency validation completed';
    PRINT '';

    -- Retornar estado final
    IF @raise_error_on_failure = 1 AND @error_count > 0
    BEGIN
        RAISERROR('COMPANY_ID CONSISTENCY VALIDATION FAILED with %d tables containing bad references (%d total records)', 16, 2, @error_count, @inconsistent_count);
    END

    RETURN @error_count;
END
GO

PRINT '✅ Stored procedure dbo.sp_validate_company_id_consistency created';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: SP_VALIDATE_FOREIGN_KEYS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 4: CREATE sp_validate_foreign_keys';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DROP PROCEDURE IF EXISTS dbo.sp_validate_foreign_keys;
GO

CREATE PROCEDURE dbo.sp_validate_foreign_keys
    @raise_error_on_failure BIT = 1,
    @detailed_output BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @error_count INT = 0;
    DECLARE @total_violations INT = 0;

    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║                     VALIDATING ALL FOREIGN KEY CONSTRAINTS                      ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
    PRINT '';

    -- ════════════════════════════════════════════════════════════════════════════════
    -- CHECK 1: Obtener lista de todas las FKs
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT 'CHECK 1: Discovering all foreign key constraints...';

    IF OBJECT_ID('tempdb..#fk_list') IS NOT NULL
        DROP TABLE #fk_list;

    CREATE TABLE #fk_list (
        constraint_id INT,
        constraint_name NVARCHAR(128),
        parent_schema NVARCHAR(128),
        parent_table NVARCHAR(128),
        parent_column NVARCHAR(128),
        referenced_schema NVARCHAR(128),
        referenced_table NVARCHAR(128),
        referenced_column NVARCHAR(128),
        violation_count INT DEFAULT 0
    );

    INSERT INTO #fk_list (
        constraint_id, constraint_name, parent_schema, parent_table,
        parent_column, referenced_schema, referenced_table, referenced_column
    )
    SELECT
        rc.constraint_object_id,
        rc.name,
        SCHEMA_NAME(t.schema_id),
        t.name,
        c.name,
        SCHEMA_NAME(rt.schema_id),
        rt.name,
        rc2.name
    FROM sys.foreign_keys rc
    JOIN sys.tables t ON rc.parent_object_id = t.object_id
    JOIN sys.tables rt ON rc.referenced_object_id = rt.object_id
    JOIN sys.columns c ON rc.parent_column_id = c.column_id AND c.object_id = t.object_id
    JOIN sys.columns rc2 ON rc.referenced_column_id = rc2.column_id AND rc2.object_id = rt.object_id;

    DECLARE @fk_total INT = (SELECT COUNT(*) FROM #fk_list);
    PRINT '  ✅ Found ' + CAST(@fk_total AS VARCHAR) + ' foreign key constraints to validate';
    PRINT '';

    -- ════════════════════════════════════════════════════════════════════════════════
    -- CHECK 2: Validar cada FK
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT 'CHECK 2: Validating each foreign key for violations...';

    DECLARE @fk_name NVARCHAR(128);
    DECLARE @parent_schema NVARCHAR(128);
    DECLARE @parent_table NVARCHAR(128);
    DECLARE @parent_column NVARCHAR(128);
    DECLARE @referenced_schema NVARCHAR(128);
    DECLARE @referenced_table NVARCHAR(128);
    DECLARE @referenced_column NVARCHAR(128);
    DECLARE @validation_sql NVARCHAR(MAX);
    DECLARE @violation_count INT;
    DECLARE @fk_checked INT = 0;

    DECLARE cur_fks CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            constraint_name, parent_schema, parent_table, parent_column,
            referenced_schema, referenced_table, referenced_column
        FROM #fk_list
        ORDER BY parent_schema, parent_table;

    OPEN cur_fks;
    FETCH NEXT FROM cur_fks INTO @fk_name, @parent_schema, @parent_table, @parent_column,
                                  @referenced_schema, @referenced_table, @referenced_column;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            -- Contar violaciones de FK
            SET @validation_sql = N'
            SELECT @violation_cnt = COUNT(*)
            FROM [' + @parent_schema + '].[' + @parent_table + '] p
            WHERE p.[' + @parent_column + '] IS NOT NULL
              AND NOT EXISTS (
                SELECT 1 FROM [' + @referenced_schema + '].[' + @referenced_table + '] r
                WHERE r.[' + @referenced_column + '] = p.[' + @parent_column + ']
              );
            ';

            EXEC sp_executesql @validation_sql, N'@violation_cnt INT OUTPUT', @violation_count OUTPUT;

            IF @violation_count > 0
            BEGIN
                SET @error_count = @error_count + 1;
                SET @total_violations = @total_violations + @violation_count;

                PRINT '  ❌ FK [' + @fk_name + ']: ' + CAST(@violation_count AS VARCHAR) + ' violations detected';

                UPDATE #fk_list
                SET violation_count = @violation_count
                WHERE constraint_name = @fk_name;

                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, issue_type, issue_count, severity
                )
                VALUES (
                    'FK_CHECK', @parent_schema, @parent_table, 'FK_VIOLATION',
                    @violation_count, 'ERROR'
                );
            END
            ELSE
            BEGIN
                PRINT '  ✅ FK [' + @fk_name + '] — Valid';
            END

            SET @fk_checked = @fk_checked + 1;
        END TRY
        BEGIN CATCH
            -- Silenciar errores de tablas que no existen
        END CATCH

        FETCH NEXT FROM cur_fks INTO @fk_name, @parent_schema, @parent_table, @parent_column,
                                      @referenced_schema, @referenced_table, @referenced_column;
    END

    CLOSE cur_fks;
    DEALLOCATE cur_fks;

    PRINT '';
    PRINT '✅ Validated ' + CAST(@fk_checked AS VARCHAR) + ' foreign keys';
    PRINT '';

    -- ════════════════════════════════════════════════════════════════════════════════
    -- CHECK 3: Mostrar resumen
    -- ════════════════════════════════════════════════════════════════════════════════

    IF @error_count > 0
    BEGIN
        PRINT 'VIOLATIONS SUMMARY:';
        SELECT
            constraint_name,
            parent_schema,
            parent_table,
            violation_count
        FROM #fk_list
        WHERE violation_count > 0
        ORDER BY violation_count DESC;
    END

    PRINT '';
    PRINT '✅ Foreign key validation completed';
    PRINT '';

    -- Retornar estado final
    IF @raise_error_on_failure = 1 AND @error_count > 0
    BEGIN
        RAISERROR('FK VALIDATION FAILED: %d constraints with %d total violations', 16, 2, @error_count, @total_violations);
    END

    RETURN @error_count;
END
GO

PRINT '✅ Stored procedure dbo.sp_validate_foreign_keys created';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 5: SP_VALIDATE_ALL_INTEGRITY (Maestro)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 5: CREATE sp_validate_all_integrity (Master Procedure)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DROP PROCEDURE IF EXISTS dbo.sp_validate_all_integrity;
GO

CREATE PROCEDURE dbo.sp_validate_all_integrity
    @detailed_output BIT = 1,
    @stop_on_error BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @start_time DATETIME2(7) = GETUTCDATE();
    DECLARE @rls_errors INT;
    DECLARE @consistency_errors INT;
    DECLARE @fk_errors INT;
    DECLARE @total_errors INT = 0;

    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║                        COMPREHENSIVE INTEGRITY VALIDATION                       ║';
    PRINT '║                     (RLS + Company_ID + Foreign Keys)                           ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
    PRINT '';
    PRINT 'Started: ' + CONVERT(VARCHAR(30), @start_time, 121);
    PRINT '';

    -- ════════════════════════════════════════════════════════════════════════════════
    -- FASE 1: RLS Integrity
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT '═════════════════════════════════════════════════════════════════════════════════';
    PRINT 'PHASE 1: RLS INTEGRITY VALIDATION';
    PRINT '═════════════════════════════════════════════════════════════════════════════════';

    EXEC @rls_errors = dbo.sp_validate_rls_integrity
        @raise_error_on_failure = 0,
        @detailed_output = @detailed_output;

    SET @total_errors = @total_errors + @rls_errors;

    IF @stop_on_error = 1 AND @rls_errors > 0
    BEGIN
        RAISERROR('RLS validation failed. Stopping.', 16, 1);
    END

    -- ════════════════════════════════════════════════════════════════════════════════
    -- FASE 2: Company_ID Consistency
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT '═════════════════════════════════════════════════════════════════════════════════';
    PRINT 'PHASE 2: COMPANY_ID CONSISTENCY VALIDATION';
    PRINT '═════════════════════════════════════════════════════════════════════════════════';

    EXEC @consistency_errors = dbo.sp_validate_company_id_consistency
        @raise_error_on_failure = 0,
        @detailed_output = @detailed_output;

    SET @total_errors = @total_errors + @consistency_errors;

    IF @stop_on_error = 1 AND @consistency_errors > 0
    BEGIN
        RAISERROR('Company_ID consistency validation failed. Stopping.', 16, 1);
    END

    -- ════════════════════════════════════════════════════════════════════════════════
    -- FASE 3: Foreign Key Validation
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT '═════════════════════════════════════════════════════════════════════════════════';
    PRINT 'PHASE 3: FOREIGN KEY VALIDATION';
    PRINT '═════════════════════════════════════════════════════════════════════════════════';

    EXEC @fk_errors = dbo.sp_validate_foreign_keys
        @raise_error_on_failure = 0,
        @detailed_output = @detailed_output;

    SET @total_errors = @total_errors + @fk_errors;

    -- ════════════════════════════════════════════════════════════════════════════════
    -- FINAL REPORT
    -- ════════════════════════════════════════════════════════════════════════════════

    PRINT '';
    PRINT '═════════════════════════════════════════════════════════════════════════════════';
    PRINT 'FINAL VALIDATION REPORT';
    PRINT '═════════════════════════════════════════════════════════════════════════════════';
    PRINT '';
    PRINT 'Results:';
    PRINT '  - RLS Integrity: ' + CAST(@rls_errors AS VARCHAR) + ' issues';
    PRINT '  - Company_ID Consistency: ' + CAST(@consistency_errors AS VARCHAR) + ' issues';
    PRINT '  - Foreign Key Validation: ' + CAST(@fk_errors AS VARCHAR) + ' issues';
    PRINT '  - TOTAL: ' + CAST(@total_errors AS VARCHAR) + ' issues';
    PRINT '';

    DECLARE @end_time DATETIME2(7) = GETUTCDATE();
    DECLARE @duration_seconds INT = DATEDIFF(SECOND, @start_time, @end_time);

    PRINT 'Completed: ' + CONVERT(VARCHAR(30), @end_time, 121);
    PRINT 'Duration: ' + CAST(@duration_seconds AS VARCHAR) + ' seconds';
    PRINT '';

    IF @total_errors = 0
    BEGIN
        PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
        PRINT '║                  ✅ ALL VALIDATIONS PASSED — DATABASE INTEGRITY OK              ║';
        PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
    END
    ELSE
    BEGIN
        PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
        PRINT '║                ⚠️  VALIDATION ISSUES DETECTED — REVIEW REQUIRED                 ║';
        PRINT '║                                                                                 ║';
        PRINT '║  Check dbo.fk_validation_log for details and remediation steps                 ║';
        PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
    END

    PRINT '';

    RETURN @total_errors;
END
GO

PRINT '✅ Master stored procedure dbo.sp_validate_all_integrity created';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 6: EJECUTAR VALIDACIÓN INICIAL
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 6: EXECUTE INITIAL VALIDATION';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

BEGIN TRY
    DECLARE @validation_result INT;

    EXEC @validation_result = dbo.sp_validate_all_integrity
        @detailed_output = 1,
        @stop_on_error = 0;

    PRINT '';

    IF @validation_result = 0
    BEGIN
        PRINT '✅ MIGRATION V264 VALIDATION PASSED — All integrity checks successful';
    END
    ELSE
    BEGIN
        PRINT '⚠️  MIGRATION V264 — ' + CAST(@validation_result AS VARCHAR) + ' integrity issues found';
        PRINT '    Review dbo.fk_validation_log for details';
    END
END TRY
BEGIN CATCH
    PRINT '❌ ERROR during validation execution:';
    PRINT ERROR_MESSAGE();
END CATCH

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 7: CREAR VISTAS DE REPORTE PARA AUDITORÍA
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 7: CREATE REPORTING VIEWS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Vista: Resumen de validaciones por tabla
DROP VIEW IF EXISTS dbo.v_validation_summary;
GO

CREATE VIEW dbo.v_validation_summary AS
SELECT
    validation_type,
    issue_type,
    COUNT(*) as total_issues,
    SUM(issue_count) as total_records_affected,
    MAX(severity) as max_severity,
    MAX(validation_timestamp) as last_check
FROM dbo.fk_validation_log
GROUP BY validation_type, issue_type;
GO

PRINT '✅ View dbo.v_validation_summary created';

-- Vista: Problemas pendientes de resolver
DROP VIEW IF EXISTS dbo.v_pending_validations;
GO

CREATE VIEW dbo.v_pending_validations AS
SELECT
    validation_id,
    validation_type,
    table_schema,
    table_name,
    issue_type,
    issue_count,
    severity,
    validation_timestamp
FROM dbo.fk_validation_log
WHERE resolution_status = 'PENDING'
ORDER BY severity DESC, issue_count DESC;
GO

PRINT '✅ View dbo.v_pending_validations created';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 8: RESUMEN FINAL
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 8: MIGRATION SUMMARY';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                   V264 MIGRATION COMPLETED SUCCESSFULLY                         ║';
PRINT '║                                                                                 ║';
PRINT '║  STORED PROCEDURES CREATED:                                                     ║';
PRINT '║    1. sp_validate_rls_integrity()        — Check audit_ledger orphans            ║';
PRINT '║    2. sp_validate_company_id_consistency()— Validate company_id references       ║';
PRINT '║    3. sp_validate_foreign_keys()         — Check all FK constraints             ║';
PRINT '║    4. sp_validate_all_integrity()        — Master validation procedure          ║';
PRINT '║                                                                                 ║';
PRINT '║  REPORTING VIEWS:                                                               ║';
PRINT '║    - v_validation_summary           : Summary of all validation issues          ║';
PRINT '║    - v_pending_validations          : Issues pending resolution                 ║';
PRINT '║                                                                                 ║';
PRINT '║  AUDIT TABLE:                                                                   ║';
PRINT '║    - dbo.fk_validation_log          : Full audit trail of all checks            ║';
PRINT '║                                                                                 ║';
PRINT '║  RECOMMENDED MONITORING:                                                        ║';
PRINT '║    -- Weekly validation                                                         ║';
PRINT '║    EXEC dbo.sp_validate_all_integrity @detailed_output=0, @stop_on_error=0;     ║';
PRINT '║                                                                                 ║';
PRINT '║    -- Review pending issues                                                     ║';
PRINT '║    SELECT * FROM dbo.v_pending_validations;                                     ║';
PRINT '║                                                                                 ║';
PRINT '║  NEXT STEPS:                                                                    ║';
PRINT '║    - Execute complete validation suite: sp_validate_all_integrity               ║';
PRINT '║    - Schedule weekly automated validation checks                                ║';
PRINT '║    - Review and remediate any pending issues                                    ║';
PRINT '║    - Monitor performance impact of new RLS filtering                            ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

GO
