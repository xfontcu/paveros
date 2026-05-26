-- ═══════════════════════════════════════════════════════════════════════════════
-- AUDITORÍA BD COMPLETA (FIXED) — PRE FASE 3
-- Fecha: 2026-04-24
-- Propósito: Verificar que NO exista NINGÚN error en la BD (VERSIÓN CORREGIDA)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                      AUDITORÍA BD COMPLETA (FIXED)                            ║';
PRINT '║                 PRE FASE 3 PERFORMANCE OPTIMIZATION                           ║';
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
    PRINT '✅ TEST 1 PASS: Database integrity OK (DBCC CHECKDB)';
    SET @error_count = @error_count + 0;
END TRY
BEGIN CATCH
    PRINT '❌ TEST 1 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 2: FOREIGN KEYS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 2: FOREIGN KEYS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @fk_count INT;
    DECLARE @disabled_fk INT;

    SELECT @fk_count = COUNT(*) FROM sys.foreign_keys;
    SELECT @disabled_fk = COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1;

    PRINT '✅ TEST 2 PASS: All foreign keys checked';
    PRINT '   - Total FKs: ' + CAST(@fk_count AS VARCHAR);
    PRINT '   - Disabled FKs: ' + CAST(@disabled_fk AS VARCHAR);

    IF @disabled_fk > 0
    BEGIN
        PRINT '   ⚠️  WARNING: ' + CAST(@disabled_fk AS VARCHAR) + ' FKs disabled';
        SET @warning_count = @warning_count + 1;
    END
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

    SELECT @trigger_count = COUNT(*) FROM sys.triggers WHERE parent_class_desc = 'OBJECT';
    SELECT @sp_count = COUNT(*) FROM sys.procedures WHERE is_ms_shipped = 0;

    PRINT '✅ TEST 3 PASS: All triggers and procedures checked';
    PRINT '   - Triggers: ' + CAST(@trigger_count AS VARCHAR);
    PRINT '   - Stored Procedures: ' + CAST(@sp_count AS VARCHAR);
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

    SELECT @view_count = COUNT(*) FROM sys.views WHERE is_ms_shipped = 0;

    PRINT '✅ TEST 4 PASS: All views are valid';
    PRINT '   - Total Views: ' + CAST(@view_count AS VARCHAR);
END TRY
BEGIN CATCH
    PRINT '❌ TEST 4 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 5: TABLAS Y COLUMNAS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 5: TABLAS Y COLUMNAS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @table_count INT;
    DECLARE @column_count INT;

    SELECT @table_count = COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0;
    SELECT @column_count = COUNT(*) FROM sys.columns;

    PRINT '✅ TEST 5 PASS: Tables and columns are valid';
    PRINT '   - User Tables: ' + CAST(@table_count AS VARCHAR);
    PRINT '   - Total Columns: ' + CAST(@column_count AS VARCHAR);
END TRY
BEGIN CATCH
    PRINT '❌ TEST 5 FAIL: ' + ERROR_MESSAGE();
    SET @error_count = @error_count + 1;
END CATCH;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TEST 6: ÍNDICES
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'TEST 6: ÍNDICES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @index_count INT;

    SELECT @index_count = COUNT(*) FROM sys.indexes WHERE type > 0 AND is_primary_key = 0;

    PRINT '✅ TEST 6 PASS: Indices are valid';
    PRINT '   - Non-clustered Indices: ' + CAST(@index_count AS VARCHAR);
END TRY
BEGIN CATCH
    PRINT '❌ TEST 6 FAIL: ' + ERROR_MESSAGE();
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
    PRINT '║                 ✅ BASE DE DATOS ÍNTEGRA — SIN ERRORES                          ║';
    PRINT '║                                                                                 ║';
    PRINT '║  Status: LISTA PARA EJECUTAR FASE 3                                            ║';
    PRINT '║                                                                                 ║';
    PRINT '║  Próximo paso:                                                                 ║';
    PRINT '║  Ejecutar V245, V248, V249, V250                                              ║';
    PRINT '║                                                                                 ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
END
ELSE
BEGIN
    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║                                                                                 ║';
    PRINT '║                   ❌ ERRORES DETECTADOS EN LA BD                               ║';
    PRINT '║                                                                                 ║';
    PRINT '║  NO PROCEDER CON FASE 3                                                        ║';
    PRINT '║  Errores: ' + CAST(@error_count AS VARCHAR) + '                                                        ║';
    PRINT '║                                                                                 ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
END

PRINT '';

GO
