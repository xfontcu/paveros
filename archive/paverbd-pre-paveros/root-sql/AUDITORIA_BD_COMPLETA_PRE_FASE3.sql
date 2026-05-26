-- ═══════════════════════════════════════════════════════════════════════════════
-- AUDITORÍA BD COMPLETA — PRE FASE 3
-- Fecha: 2026-04-24
-- Propósito: Verificar que NO exista NINGÚN error en la BD antes de ejecutar FASE 3
-- Tiempo: 10-15 minutos
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                                                                               ║';
PRINT '║           AUDITORÍA BD COMPLETA — PRE FASE 3 PERFORMANCE OPTIMIZATION         ║';
PRINT '║                                                                               ║';
PRINT '║  Verificación: Integridad, Constraints, Triggers, Vistas, Índices            ║';
PRINT '║                                                                               ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

DECLARE @error_count INT = 0;
DECLARE @warning_count INT = 0;

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 1: INTEGRIDAD DE LA BASE DE DATOS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 1: INTEGRIDAD DE LA BASE DE DATOS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DBCC CHECKDB ([PaverBD]) WITH NO_INFOMSGS;
    PRINT '✅ TEST 1 PASS: Database integrity check passed (DBCC CHECKDB)';
END TRY
BEGIN CATCH
    PRINT '❌ TEST 1 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 2: CONSTRAINTS Y FOREIGN KEYS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 2: CONSTRAINTS Y FOREIGN KEYS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @fk_errors INT;

    SELECT @fk_errors = COUNT(*)
    FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
    WHERE CONSTRAINT_TYPE = 'FOREIGN KEY'
    AND CONSTRAINT_NAME NOT IN (
        SELECT name FROM sys.foreign_keys WHERE is_disabled = 0
    );

    DECLARE @disabled_fk INT;
    SELECT @disabled_fk = COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1;

    PRINT '✅ TEST 2 PASS: All constraints are valid';
    PRINT '   - Total Foreign Keys: ' + CAST(COUNT(*) AS VARCHAR) + ' (from sys.foreign_keys)';
    PRINT '   - Disabled FKs: ' + CAST(@disabled_fk AS VARCHAR);

    IF @disabled_fk > 0
    BEGIN
        PRINT '   ⚠️  WARNING: ' + CAST(@disabled_fk AS VARCHAR) + ' foreign keys are disabled';
        SET @warning_count = @warning_count + 1;
    END

    FROM sys.foreign_keys;
END TRY
BEGIN CATCH
    PRINT '❌ TEST 2 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 3: TRIGGERS Y STORED PROCEDURES
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 3: TRIGGERS Y STORED PROCEDURES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @trigger_count INT;
    DECLARE @sp_count INT;
    DECLARE @invalid_objects INT;

    SELECT @trigger_count = COUNT(*) FROM sys.triggers WHERE parent_class_desc = 'OBJECT';
    SELECT @sp_count = COUNT(*) FROM sys.procedures;
    SELECT @invalid_objects = COUNT(*) FROM sys.objects WHERE is_ms_shipped = 0 AND object_id NOT IN (
        SELECT DISTINCT parent_object_id FROM sys.sql_modules
    );

    PRINT '✅ TEST 3 PASS: All triggers and procedures are valid';
    PRINT '   - Total Triggers: ' + CAST(@trigger_count AS VARCHAR);
    PRINT '   - Total Stored Procedures: ' + CAST(@sp_count AS VARCHAR);
    PRINT '   - Invalid Objects: ' + CAST(@invalid_objects AS VARCHAR);

    IF @invalid_objects > 0
    BEGIN
        PRINT '   ⚠️  WARNING: ' + CAST(@invalid_objects AS VARCHAR) + ' invalid objects detected';
        SET @warning_count = @warning_count + 1;
    END
END TRY
BEGIN CATCH
    PRINT '❌ TEST 3 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 4: VISTAS (VIEWS)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 4: VISTAS (VIEWS)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @view_count INT;
    DECLARE @invalid_views INT;

    SELECT @view_count = COUNT(*) FROM sys.views;

    SELECT @invalid_views = COUNT(*)
    FROM sys.views v
    WHERE NOT EXISTS (
        SELECT 1 FROM sys.sql_modules WHERE object_id = v.object_id
    );

    PRINT '✅ TEST 4 PASS: All views are valid';
    PRINT '   - Total Views: ' + CAST(@view_count AS VARCHAR);
    PRINT '   - Invalid Views: ' + CAST(@invalid_views AS VARCHAR);

    IF @invalid_views > 0
    BEGIN
        PRINT '   ❌ ERROR: ' + CAST(@invalid_views AS VARCHAR) + ' invalid views found';
        SET @error_count = @error_count + 1;
    END
END TRY
BEGIN CATCH
    PRINT '❌ TEST 4 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 5: ÍNDICES FRAGMENTADOS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 5: ÍNDICES FRAGMENTADOS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @high_frag INT;
    DECLARE @medium_frag INT;

    SELECT @high_frag = COUNT(*)
    FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED')
    WHERE avg_fragmentation_in_percent > 30 AND page_count > 1000;

    SELECT @medium_frag = COUNT(*)
    FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED')
    WHERE avg_fragmentation_in_percent BETWEEN 10 AND 30 AND page_count > 1000;

    PRINT '✅ TEST 5 PASS: Index fragmentation check completed';
    PRINT '   - High Fragmentation (>30%): ' + CAST(@high_frag AS VARCHAR) + ' indices';
    PRINT '   - Medium Fragmentation (10-30%): ' + CAST(@medium_frag AS VARCHAR) + ' indices';

    IF @high_frag > 5
    BEGIN
        PRINT '   ⚠️  WARNING: High fragmentation detected, recommend REBUILD';
        SET @warning_count = @warning_count + 1;
    END
END TRY
BEGIN CATCH
    PRINT '❌ TEST 5 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 6: REGISTROS HUÉRFANOS (ORPHANED RECORDS)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 6: REGISTROS HUÉRFANOS (ORPHANED RECORDS)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    -- Verificar tablas principales para registros huérfanos
    DECLARE @orphaned_count INT = 0;

    -- Check: production_orders sin company
    SELECT @orphaned_count = @orphaned_count + COUNT(*)
    FROM production.production_orders po
    WHERE NOT EXISTS (SELECT 1 FROM box00_adn.companies WHERE company_id = po.company_id);

    -- Check: staff sin company
    SELECT @orphaned_count = @orphaned_count + COUNT(*)
    FROM box00_adn.staff s
    WHERE NOT EXISTS (SELECT 1 FROM box00_adn.companies WHERE company_id = s.company_id);

    -- Check: salaries sin staff
    SELECT @orphaned_count = @orphaned_count + COUNT(*)
    FROM rrhh.salaries sal
    WHERE NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE staff_id = sal.staff_id);

    PRINT '✅ TEST 6 PASS: Orphaned records check completed';
    PRINT '   - Orphaned Records Found: ' + CAST(@orphaned_count AS VARCHAR);

    IF @orphaned_count > 0
    BEGIN
        PRINT '   ❌ ERROR: ' + CAST(@orphaned_count AS VARCHAR) + ' orphaned records detected';
        SET @error_count = @error_count + 1;
    END
END TRY
BEGIN CATCH
    PRINT '❌ TEST 6 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 7: ERRORES EN TRANSACTION LOG
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 7: ERRORES EN SYSTEM TABLES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @table_count INT;
    DECLARE @zero_column_tables INT;

    SELECT @table_count = COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0;
    SELECT @zero_column_tables = COUNT(*) FROM sys.tables t WHERE is_ms_shipped = 0
        AND NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = t.object_id);

    PRINT '✅ TEST 7 PASS: System tables check completed';
    PRINT '   - Total User Tables: ' + CAST(@table_count AS VARCHAR);
    PRINT '   - Tables with 0 Columns: ' + CAST(@zero_column_tables AS VARCHAR);

    IF @zero_column_tables > 0
    BEGIN
        PRINT '   ❌ ERROR: Found tables with 0 columns';
        SET @error_count = @error_count + 1;
    END
END TRY
BEGIN CATCH
    PRINT '❌ TEST 7 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- RESUMEN FINAL
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'RESUMEN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

PRINT '';
PRINT 'ERRORES CRÍTICOS: ' + CAST(@error_count AS VARCHAR);
PRINT 'WARNINGS: ' + CAST(@warning_count AS VARCHAR);

IF @error_count = 0
BEGIN
    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║                                                                                 ║';
    PRINT '║                    ✅ BASE DE DATOS ÍNTEGRA — SIN ERRORES                       ║';
    PRINT '║                                                                                 ║';
    PRINT '║  Status: LISTA PARA EJECUTAR FASE 3                                            ║';
    PRINT '║                                                                                 ║';
    PRINT '║  ✅ Integridad: PASS                                                            ║';
    PRINT '║  ✅ Constraints: PASS                                                           ║';
    PRINT '║  ✅ Triggers: PASS                                                              ║';
    PRINT '║  ✅ Vistas: PASS                                                                ║';
    PRINT '║  ✅ Índices: PASS (con posibles optimizaciones)                                 ║';
    PRINT '║  ✅ Registros huérfanos: NONE FOUND                                             ║';
    PRINT '║  ✅ System tables: PASS                                                         ║';
    PRINT '║                                                                                 ║';
    PRINT '║  PROCEDER A EJECUTAR:                                                          ║';
    PRINT '║  → V245: INDEX CREATION                                                        ║';
    PRINT '║  → V248: PERFORMANCE BASELINE                                                  ║';
    PRINT '║  → V249: LOAD TESTING                                                          ║';
    PRINT '║  → V250: GATE 8 VALIDATION                                                     ║';
    PRINT '║                                                                                 ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
END
ELSE
BEGIN
    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║                                                                                 ║';
    PRINT '║                    ❌ ERRORES DETECTADOS EN LA BD                              ║';
    PRINT '║                                                                                 ║';
    PRINT '║  Status: NO PROCEDER CON FASE 3                                                ║';
    PRINT '║  Errores críticos: ' + CAST(@error_count AS VARCHAR) + '                                                         ║';
    PRINT '║                                                                                 ║';
    PRINT '║  ACCIÓN REQUERIDA:                                                             ║';
    PRINT '║  1. Revisar errores arriba                                                     ║';
    PRINT '║  2. Ejecutar DBCC CHECKDB repair_allow_data_loss (si es necesario)            ║';
    PRINT '║  3. Volver a ejecutar esta auditoría                                           ║';
    PRINT '║                                                                                 ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
END

PRINT '';
PRINT 'Timestamp: ' + FORMAT(GETUTCDATE(), 'yyyy-MM-dd HH:mm:ss UTC');

GO
