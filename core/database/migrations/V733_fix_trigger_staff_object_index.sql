-- ============================================================================
-- V733: FIX TR_staff_object_index - XACT_ABORT OFF + TRY/CATCH silencioso
-- ============================================================================
-- Problema raiz:
--   box00_adn.TR_staff_object_index tiene SET XACT_ABORT ON.
--   Cuando el Director (is_demo_data=0, SYSTEM_MODE=NORMAL) actualiza staff,
--   el trigger llama nexus.sp_object_index_upsert que hace MERGE en
--   nexus.object_index. Las 127 filas staff-demo tienen is_demo_data=1.
--   fn_rls_company_and_demo (BLOCK predicate) evalua: is_demo_data=1 AND
--   see_demo_data=false = BLOCK. Con XACT_ABORT ON, error 3930 dooma la
--   TRAN entera del UPDATE staff.
--
-- Fix aplicado:
--   1. ALTER TRIGGER: SET XACT_ABORT OFF
--   2. Envolver EXEC nexus.sp_object_index_upsert en TRY/CATCH por fila
--   3. CATCH: INSERT silencioso en dome_audit.trigger_errors
--      (tabla creada en esta misma migration si no existe)
--   4. CATCH NO relanza el error (log + continuar)
--
-- Complemento de V732 (fix fn_rls_company_and_demo bypass).
-- V732 corta el problema en RLS. V733 es defensa en profundidad.
--
-- IDEMPOTENTE: pre-checks, dome_audit.trigger_errors CREATE IF NOT EXISTS.
-- ASCII puro: sin tildes, sin em-dash.
-- Memoria pitfalls: sp_executesql 1 linea, NO RETURN fuera SP,
--   NO GO en TRY/CATCH.
-- @apply BIT = 0  -> DRY-RUN
--              = 1  -> APPLY
--
-- Ejecutar como DOMINIO\xfontcuberta (db_owner).
-- Duracion estimada: <1 segundo.
-- MAX(version) base verificado: V732. Siguiente libre: V733.
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

DECLARE @apply BIT = 0;

PRINT '============================================================';
PRINT 'V733 fix TR_staff_object_index XACT_ABORT OFF + TRY/CATCH';
PRINT 'DRY-RUN = ' + CASE @apply WHEN 0 THEN 'SI (cambiar a 1 para aplicar)' ELSE 'NO - APLICANDO' END;
PRINT '============================================================';

-- PRE-CHECK 1: trigger existe
IF OBJECT_ID('box00_adn.TR_staff_object_index', 'TR') IS NULL
BEGIN
    RAISERROR('ERROR P0: box00_adn.TR_staff_object_index no existe.', 16, 1);
    RETURN;
END
PRINT 'PRE-CHECK 1 OK: box00_adn.TR_staff_object_index existe.';

-- PRE-CHECK 2: sp_object_index_upsert existe
IF OBJECT_ID('nexus.sp_object_index_upsert', 'P') IS NULL
    PRINT 'PRE-CHECK 2 WARN: nexus.sp_object_index_upsert no encontrado.'
ELSE
    PRINT 'PRE-CHECK 2 OK: nexus.sp_object_index_upsert existe.';

-- PRE-CHECK 3: dome_audit schema existe
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dome_audit')
    PRINT 'PRE-CHECK 3 WARN: schema dome_audit no existe.'
ELSE
    PRINT 'PRE-CHECK 3 OK: schema dome_audit existe.';

-- PRE-CHECK 4: dome_audit.trigger_errors existe ya?
IF OBJECT_ID('dome_audit.trigger_errors', 'U') IS NOT NULL
    PRINT 'PRE-CHECK 4: dome_audit.trigger_errors YA EXISTE (idempotente).'
ELSE
    PRINT 'PRE-CHECK 4: dome_audit.trigger_errors no existe (se creara en APPLY).';

-- PRE-CHECK 5: MAX(version) en migration_history
DECLARE @max_v VARCHAR(20);
SELECT @max_v = MAX(version) FROM dbo.migration_history WHERE success = 1;
PRINT 'PRE-CHECK 5: MAX(version) = ' + ISNULL(@max_v, 'NULL') + ' (esperado: 732 o menor)';

-- PRE-CHECK 6: current trigger XACT_ABORT status
DECLARE @trigger_def NVARCHAR(MAX);
SET @trigger_def = OBJECT_DEFINITION(OBJECT_ID('box00_adn.TR_staff_object_index'));
IF @trigger_def LIKE '%XACT_ABORT ON%'
    PRINT 'PRE-CHECK 6: trigger tiene XACT_ABORT ON -> sera cambiado a OFF.'
ELSE IF @trigger_def LIKE '%XACT_ABORT OFF%'
    PRINT 'PRE-CHECK 6 WARN: trigger ya tiene XACT_ABORT OFF (puede estar aplicado ya).'
ELSE
    PRINT 'PRE-CHECK 6: XACT_ABORT no encontrado en definicion actual.';

PRINT '';
PRINT '--- DEFINICION ACTUAL DEL TRIGGER ---';
SELECT @trigger_def AS def_actual;

IF @apply = 0
BEGIN
    PRINT '';
    PRINT '=== DRY-RUN: pasos que se ejecutarian con @apply=1 ===';
    PRINT 'PASO A: Crear dome_audit.trigger_errors si no existe';
    PRINT 'PASO B: ALTER TRIGGER box00_adn.TR_staff_object_index';
    PRINT '  - SET XACT_ABORT OFF (era ON)';
    PRINT '  - Envolver EXEC nexus.sp_object_index_upsert en TRY/CATCH';
    PRINT '  - CATCH: INSERT dome_audit.trigger_errors (silencioso)';
    PRINT '  - CATCH NO relanza error';
    PRINT 'PASO C: INSERT migration_history version=733';
    PRINT '=== Cambiar @apply = 0 a @apply = 1 y re-ejecutar para aplicar ===';
    RETURN;
END

-- ============================================================
-- APPLY
-- ============================================================
PRINT 'Aplicando V733...';

-- PASO A: Crear dome_audit.trigger_errors si no existe
BEGIN TRY
    IF OBJECT_ID('dome_audit.trigger_errors', 'U') IS NULL
    BEGIN
        EXEC sp_executesql N'CREATE TABLE dome_audit.trigger_errors (id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_trigger_errors PRIMARY KEY CLUSTERED, trigger_name NVARCHAR(256) NOT NULL, table_name NVARCHAR(256) NOT NULL, error_number INT NOT NULL, error_message NVARCHAR(4000) NOT NULL, error_severity INT NULL, error_state INT NULL, logged_at DATETIME2(7) NOT NULL CONSTRAINT DF_trigger_errors_logged_at DEFAULT SYSUTCDATETIME(), session_user_n NVARCHAR(256) NULL CONSTRAINT DF_trigger_errors_session_user DEFAULT SYSTEM_USER, extra_info NVARCHAR(1000) NULL)';
        PRINT 'OK PASO A: dome_audit.trigger_errors creada.';
    END
    ELSE
        PRINT 'OK PASO A: dome_audit.trigger_errors ya existia (idempotente).';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO A: ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- PASO B: ALTER TRIGGER con XACT_ABORT OFF + TRY/CATCH
-- Itera filas en inserted, llama sp_object_index_upsert por fila.
-- Cualquier error en el EXEC se captura y loguea silenciosamente.
-- La TRAN principal (UPDATE staff) NO se dooma.
-- NOTA: Si el trigger original tenia logica adicional, ajustar el
-- body del EXEC sp_executesql segun definicion mostrada en PRE-CHECK 6.
BEGIN TRY
    EXEC sp_executesql N'ALTER TRIGGER [box00_adn].[TR_staff_object_index] ON [box00_adn].[staff] AFTER INSERT, UPDATE AS BEGIN IF @@ROWCOUNT = 0 RETURN; SET NOCOUNT ON; SET XACT_ABORT OFF; DECLARE @staff_id UNIQUEIDENTIFIER; DECLARE @cur CURSOR; SET @cur = CURSOR LOCAL FAST_FORWARD FOR SELECT id FROM inserted; OPEN @cur; FETCH NEXT FROM @cur INTO @staff_id; WHILE @@FETCH_STATUS = 0 BEGIN BEGIN TRY EXEC nexus.sp_object_index_upsert @object_type = N''''staff'''', @object_id = @staff_id; END TRY BEGIN CATCH DECLARE @en INT = ERROR_NUMBER(); DECLARE @em NVARCHAR(4000) = ERROR_MESSAGE(); DECLARE @es INT = ERROR_SEVERITY(); DECLARE @est INT = ERROR_STATE(); BEGIN TRY INSERT INTO dome_audit.trigger_errors (trigger_name, table_name, error_number, error_message, error_severity, error_state, extra_info) VALUES (N''''box00_adn.TR_staff_object_index'''', N''''box00_adn.staff'''', @en, @em, @es, @est, N''''staff_id='''' + CAST(@staff_id AS NVARCHAR(50))); END TRY BEGIN CATCH PRINT ''''WARN: TR_staff_object_index no pudo registrar en trigger_errors: '''' + ERROR_MESSAGE(); END CATCH; PRINT ''''WARN: TR_staff_object_index error en sp_object_index_upsert (logueado, TRAN no doomed): '''' + @em; END CATCH; FETCH NEXT FROM @cur INTO @staff_id; END; CLOSE @cur; DEALLOCATE @cur; END';
    PRINT 'OK PASO B: ALTER TRIGGER box00_adn.TR_staff_object_index aplicado.';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO B (ALTER TRIGGER): ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- PASO C: Registrar V733 en migration_history (idempotente)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '733' AND success = 1)
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success,
             created_at, created_by, modified_at, modified_by)
        VALUES
            ('733', 'V733_fix_trigger_staff_object_index.sql',
             '__V733_TRIGGER_XACT_ABORT_OFF_TRY_CATCH__',
             SUSER_SNAME(), SYSUTCDATETIME(), 1,
             SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
        PRINT 'OK PASO C: V733 registrada en migration_history.';
    END
    ELSE
        PRINT 'OK PASO C: V733 ya estaba en migration_history (idempotente).';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO C (migration_history): ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- POST-CHECKS
PRINT '';
PRINT '--- POST-CHECKS ---';

DECLARE @new_def NVARCHAR(MAX);
SET @new_def = OBJECT_DEFINITION(OBJECT_ID('box00_adn.TR_staff_object_index'));
IF @new_def LIKE '%XACT_ABORT OFF%'
    PRINT 'POST-CHECK OK: trigger nueva definicion tiene XACT_ABORT OFF.'
ELSE
    PRINT 'POST-CHECK WARN: XACT_ABORT OFF no detectado en nueva definicion.';

IF @new_def LIKE '%TRY%' AND @new_def LIKE '%CATCH%'
    PRINT 'POST-CHECK OK: trigger nueva definicion tiene TRY/CATCH.'
ELSE
    PRINT 'POST-CHECK WARN: TRY/CATCH no detectado en nueva definicion.';

IF OBJECT_ID('dome_audit.trigger_errors', 'U') IS NOT NULL
    PRINT 'POST-CHECK OK: dome_audit.trigger_errors existe.'
ELSE
    PRINT 'POST-CHECK WARN: dome_audit.trigger_errors no existe tras el apply.';

PRINT '';
PRINT '=== V733 completado. ===';
PRINT 'Smoke test Director:';
PRINT '  UPDATE box00_adn.staff SET modified_at = SYSUTCDATETIME()';
PRINT '  WHERE id = ''006835F4-C0B3-4E04-A417-35DF295F1F5C'';';
PRINT '  SELECT * FROM dome_audit.trigger_errors ORDER BY logged_at DESC;';
PRINT '  (0 filas = sin error; >0 filas = revisar error_message)';