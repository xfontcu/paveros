-- ============================================================================
-- V733b: FIX V733 - ALTER TRIGGER preservando signature EXEC original 6 params
-- ============================================================================
-- V733 fallo porque Sonnet invento signature de nexus.sp_object_index_upsert
-- (uso @object_type/@object_id - 2 params named). El SP real espera 6 params
-- posicionales: @uuid, 'staff', 'box00_adn', 'staff', @cid, @friendly.
--
-- V733b corrige preservando logica original del trigger + XACT_ABORT OFF +
-- TRY/CATCH alrededor del EXEC. Tabla dome_audit.trigger_errors ya creada
-- por V733 PASO A (idempotente check abajo).
--
-- @apply BIT = 0 DRY-RUN default
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

DECLARE @apply BIT = 0;

PRINT '============================================================';
PRINT 'V733b fix ALTER TRIGGER TR_staff_object_index (signature 6 params)';
PRINT 'DRY-RUN = ' + CASE @apply WHEN 0 THEN 'SI (cambiar a 1 para aplicar)' ELSE 'NO - APLICANDO' END;
PRINT '============================================================';

-- PRE-CHECK
IF OBJECT_ID('box00_adn.TR_staff_object_index', 'TR') IS NULL
BEGIN
    RAISERROR('ERROR P0: trigger no existe.', 16, 1);
    RETURN;
END
PRINT 'PRE-CHECK 1 OK: trigger existe.';

IF OBJECT_ID('dome_audit.trigger_errors', 'U') IS NULL
BEGIN
    RAISERROR('ERROR P0: dome_audit.trigger_errors no existe. Ejecutar V733 PASO A primero.', 16, 1);
    RETURN;
END
PRINT 'PRE-CHECK 2 OK: dome_audit.trigger_errors existe.';

IF @apply = 0
BEGIN
    PRINT '';
    PRINT '=== DRY-RUN: el ALTER TRIGGER se ejecutaria con @apply=1 ===';
    PRINT 'Cambios:';
    PRINT '  1. SET XACT_ABORT ON -> SET XACT_ABORT OFF';
    PRINT '  2. EXEC nexus.sp_object_index_upsert envuelto en TRY/CATCH';
    PRINT '  3. CATCH: INSERT silencioso dome_audit.trigger_errors';
    PRINT '  4. Senal preservada: cursor LOCAL FAST_FORWARD 6 columnas';
    PRINT '  5. EXEC con 6 params posicionales (signature real)';
    RETURN;
END

-- APPLY
PRINT 'Aplicando V733b...';

BEGIN TRY
    EXEC sp_executesql N'ALTER TRIGGER box00_adn.TR_staff_object_index ON box00_adn.staff AFTER INSERT, UPDATE AS BEGIN SET XACT_ABORT OFF; SET NOCOUNT ON; IF @@ROWCOUNT = 0 RETURN; DECLARE @uuid UNIQUEIDENTIFIER, @cid UNIQUEIDENTIFIER; DECLARE @emp_code NVARCHAR(50), @first NVARCHAR(100), @last NVARCHAR(100), @is_active BIT; DECLARE @friendly NVARCHAR(300); DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT id, employee_code, first_name, last_name, company_id, is_active FROM inserted; OPEN cur; FETCH NEXT FROM cur INTO @uuid, @emp_code, @first, @last, @cid, @is_active; WHILE @@FETCH_STATUS = 0 BEGIN SET @friendly = ISNULL(@emp_code, N'''') + N'' - '' + ISNULL(@first, N'''') + N'' '' + ISNULL(@last, N''''); IF @is_active = 1 BEGIN BEGIN TRY EXEC nexus.sp_object_index_upsert @uuid, N''staff'', N''box00_adn'', N''staff'', @cid, @friendly; END TRY BEGIN CATCH BEGIN TRY INSERT INTO dome_audit.trigger_errors (trigger_name, table_name, error_number, error_message, error_severity, error_state, extra_info) VALUES (N''box00_adn.TR_staff_object_index'', N''box00_adn.staff'', ERROR_NUMBER(), ERROR_MESSAGE(), ERROR_SEVERITY(), ERROR_STATE(), N''staff_id='' + CAST(@uuid AS NVARCHAR(50))); END TRY BEGIN CATCH PRINT N''WARN log fail: '' + ERROR_MESSAGE(); END CATCH END CATCH END FETCH NEXT FROM cur INTO @uuid, @emp_code, @first, @last, @cid, @is_active; END CLOSE cur; DEALLOCATE cur; END';
    PRINT 'OK: ALTER TRIGGER aplicado preservando signature 6 params.';

    -- Registrar V733b en migration_history (idempotente)
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '733b' AND success = 1)
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('733b', 'V733b_fix_trigger_staff_object_index.sql', '__V733B_TRIGGER_FIX_6PARAMS__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
        PRINT 'OK: V733b registrada en migration_history.';
    END
END TRY
BEGIN CATCH
    PRINT 'ERROR: ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- POST-CHECK
DECLARE @new_def NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('box00_adn.TR_staff_object_index'));
IF @new_def LIKE '%XACT_ABORT OFF%' AND @new_def LIKE '%dome_audit.trigger_errors%'
    PRINT 'POST-CHECK OK: trigger nueva definicion tiene XACT_ABORT OFF + TRY/CATCH a dome_audit.';
ELSE
    PRINT 'POST-CHECK WARN: ajustes esperados no detectados.';
