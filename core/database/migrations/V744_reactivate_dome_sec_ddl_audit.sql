-- =============================================================================
-- V744_reactivate_dome_sec_ddl_audit.sql
-- DIAGNOSTICO:
--   dome_sec.ddl_audit_log tiene 2754 entradas pero la ultima es 2026-04-19.
--   8 migraciones aplicadas desde entonces y 0 entradas nuevas.
--
-- CAUSA RAIZ VERIFICADA:
--   - Ningun trigger DDL database-level (sys.triggers WHERE parent_class=0)
--     escribe en dome_sec.ddl_audit_log.
--   - trg_protect_critical_tables: FOR DROP_TABLE, ALTER_TABLE -> solo ROLLBACK
--     no INSERT en ddl_audit_log.
--   - tr_dome_sentry_auto_register: FOR CREATE_TABLE/PROCEDURE/VIEW/FUNCTION/
--     TRIGGER -> INSERT en dome_sentry.object_registry (no ddl_audit_log).
--   - No hay trigger servidor (sys.server_triggers = 0 filas).
--   - El trigger que escribia en dome_sec.ddl_audit_log fue eliminado en algun
--     momento (probablemente entre V489 y V523) sin crear reemplazo.
--
-- FIX: Crear trigger DDL database-level tr_dome_sec_ddl_capture que:
--   - Captura: CREATE_TABLE, ALTER_TABLE, DROP_TABLE,
--              CREATE_PROCEDURE, ALTER_PROCEDURE, DROP_PROCEDURE,
--              CREATE_VIEW, ALTER_VIEW, DROP_VIEW,
--              CREATE_FUNCTION, ALTER_FUNCTION, DROP_FUNCTION,
--              CREATE_TRIGGER, ALTER_TRIGGER, DROP_TRIGGER,
--              CREATE_INDEX, DROP_INDEX
--   - Escribe en dome_sec.ddl_audit_log (columnas verificadas: event_type,
--     object_schema, object_name, object_type, sql_command, executed_by,
--     executed_at, host_name, app_name, was_blocked)
--   - NO tiene whitelist de logins (a diferencia de trg_protect_critical_tables).
--     Captura TODOS los eventos incluidos los del Director (auditabilidad §9.2).
--   - NO hace ROLLBACK. Es audit, no protection.
--   - Usa TRY/CATCH para que un fallo de INSERT no rompa la DDL del usuario.
--
-- IATF 16949: §9.2 (auditoria interna), §7.5.3 (trazabilidad documental)
-- SOC2: CC6.1 (logical access), CC7.2 (monitoring of system components)
-- Norma: Solo Aditivo. No modifica triggers existentes.
-- Sesion: 2026-06-05 Oleada 2
-- =============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
SET NOCOUNT ON;
GO

-- Verificacion previa: mostrar estado actual
PRINT 'V744: Estado pre-aplicacion:';
PRINT '  Triggers DDL database-level activos: ';
SELECT name, is_disabled FROM sys.triggers WHERE parent_class = 0;
PRINT '  Ultimas entradas dome_sec.ddl_audit_log: ';
SELECT TOP 1 event_type, object_schema, object_name, executed_at FROM dome_sec.ddl_audit_log ORDER BY executed_at DESC;
GO

-- Crear trigger DDL
CREATE OR ALTER TRIGGER tr_dome_sec_ddl_capture
ON DATABASE
FOR  CREATE_TABLE, ALTER_TABLE, DROP_TABLE,
     CREATE_PROCEDURE, ALTER_PROCEDURE, DROP_PROCEDURE,
     CREATE_VIEW, ALTER_VIEW, DROP_VIEW,
     CREATE_FUNCTION, ALTER_FUNCTION, DROP_FUNCTION,
     CREATE_TRIGGER, ALTER_TRIGGER, DROP_TRIGGER,
     CREATE_INDEX, DROP_INDEX
AS
BEGIN
    SET NOCOUNT ON;
    -- XACT_ABORT OFF en trigger DDL: no queremos anular la DDL del usuario
    -- por un fallo de auditoria. El trigger es best-effort.
    BEGIN TRY
        DECLARE @data        XML             = EVENTDATA();
        DECLARE @event_type  VARCHAR(100)    = @data.value('(/EVENT_INSTANCE/EventType)[1]', 'VARCHAR(100)');
        DECLARE @schema_nm   VARCHAR(128)    = @data.value('(/EVENT_INSTANCE/SchemaName)[1]', 'VARCHAR(128)');
        DECLARE @obj_name    VARCHAR(128)    = @data.value('(/EVENT_INSTANCE/ObjectName)[1]', 'VARCHAR(128)');
        DECLARE @obj_type    VARCHAR(50)     = CASE
            WHEN @event_type LIKE '%TABLE%'     THEN 'TABLE'
            WHEN @event_type LIKE '%PROCEDURE%' THEN 'PROCEDURE'
            WHEN @event_type LIKE '%VIEW%'      THEN 'VIEW'
            WHEN @event_type LIKE '%FUNCTION%'  THEN 'FUNCTION'
            WHEN @event_type LIKE '%TRIGGER%'   THEN 'TRIGGER'
            WHEN @event_type LIKE '%INDEX%'     THEN 'INDEX'
            ELSE 'UNKNOWN' END;
        DECLARE @sql_cmd     NVARCHAR(MAX)   = @data.value('(/EVENT_INSTANCE/TSQLCommand/CommandText)[1]', 'NVARCHAR(MAX)');
        DECLARE @login       NVARCHAR(128)   = SUSER_SNAME();
        DECLARE @host        NVARCHAR(128)   = HOST_NAME();
        DECLARE @app         NVARCHAR(128)   = APP_NAME();

        INSERT INTO dome_sec.ddl_audit_log
            (event_type, object_schema, object_name, object_type,
             sql_command, executed_by, executed_at, host_name, app_name, was_blocked,
             created_at, created_by)
        VALUES
            (@event_type, @schema_nm, @obj_name, @obj_type,
             LEFT(ISNULL(@sql_cmd, N''), 4000), @login, SYSUTCDATETIME(), @host, @app, 0,
             SYSUTCDATETIME(), @login);
    END TRY
    BEGIN CATCH
        -- Silencioso: no propagar error para no bloquear DDL del usuario.
        -- El fallo de auditoria se puede detectar por gaps en dome_sec.ddl_audit_log.
        DECLARE @err_msg NVARCHAR(500) = LEFT(ERROR_MESSAGE(), 500);
        -- Intento de log de error sin fallar (segunda oportunidad)
        BEGIN TRY
            INSERT INTO dome_sec.ddl_audit_log
                (event_type, object_schema, object_name, object_type,
                 sql_command, executed_by, executed_at, host_name, app_name, was_blocked,
                 created_at, created_by)
            VALUES
                ('AUDIT_ERROR', 'dome_sec', 'tr_dome_sec_ddl_capture', 'TRIGGER',
                 N'ERROR capturando DDL: ' + @err_msg, SUSER_SNAME(), SYSUTCDATETIME(),
                 HOST_NAME(), APP_NAME(), 0, SYSUTCDATETIME(), SUSER_SNAME());
        END TRY
        BEGIN CATCH
            -- No se puede hacer nada mas - trigger sale silencioso
        END CATCH
    END CATCH
END;
GO

-- Verificacion post-creacion
PRINT 'V744: Trigger tr_dome_sec_ddl_capture creado. Estado post:';
SELECT name, type_desc, is_disabled, parent_class_desc FROM sys.triggers WHERE parent_class = 0 ORDER BY name;
GO

-- Registro en migration_history (dispara TR_migration_history_concilio_enqueue y
-- a su vez el propio tr_dome_sec_ddl_capture NO captura INSERT en migration_history
-- porque solo captura DDL, no DML. Verificacion de que el trigger esta activo:
-- la proxima DDL deberia generar una entrada en dome_sec.ddl_audit_log.)
BEGIN TRANSACTION;
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '744')
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
        VALUES (
            '744',
            'V744_reactivate_dome_sec_ddl_audit.sql',
            'V744-REACTIVATE-DOME-SEC-DDL-CAPTURE-OLEADA2',
            SYSUTCDATETIME(),
            SUSER_SNAME(),
            1
        );
    COMMIT TRANSACTION;
    PRINT 'V744 aplicada OK: trigger tr_dome_sec_ddl_capture creado. dome_sec.ddl_audit_log reactivado.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @err744 NVARCHAR(2000) = ERROR_MESSAGE();
    RAISERROR(N'V744 FAIL migration_history: %s', 16, 1, @err744);
END CATCH;
GO

-- Test de humo: forzar una DDL menor para verificar que el trigger captura
-- (crear y dropear una tabla de test en un schema no-critico)
-- NOTA: Este bloque es OPCIONAL. El Director puede comentarlo si prefiere
-- verificacion manual. La tabla de test no afecta a datos de produccion.
PRINT 'V744: Test de humo - creando tabla temporal de verificacion...';
GO

IF OBJECT_ID('dome_sec.ddl_audit_test_v744', 'U') IS NOT NULL
    DROP TABLE dome_sec.ddl_audit_test_v744;
GO
CREATE TABLE dome_sec.ddl_audit_test_v744 (id INT PRIMARY KEY, notes NVARCHAR(200));
GO
DROP TABLE dome_sec.ddl_audit_test_v744;
GO

DECLARE @n_new INT;
SELECT @n_new = COUNT(*) FROM dome_sec.ddl_audit_log WHERE executed_at > DATEADD(MINUTE, -1, SYSUTCDATETIME());
PRINT 'V744: Entradas ddl_audit_log ultimo minuto: ' + CAST(@n_new AS VARCHAR) + ' (esperado >= 2: CREATE + DROP test table)';
IF @n_new >= 2
    PRINT 'V744: TEST HUMO OK - trigger capturando correctamente.';
ELSE
    PRINT 'V744: ATENCION - solo ' + CAST(@n_new AS VARCHAR) + ' entradas. Verificar manualmente.';
GO
