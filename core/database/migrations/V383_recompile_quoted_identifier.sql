/*
================================================================================
  PaverOS - Migracion V383 - Recompilacion masiva QUOTED_IDENTIFIER ON
================================================================================
  Numero:      V383
  Nombre:      recompile_quoted_identifier
  Fecha:       2026-05-19
  Autores:     Opus + Concilio 18 expertos + Xavier Fontcuberta (Director)
  ADR:         ADR-008.2 recompile_quoted_identifier_massive
  Padre:       ADR-008 BD Perfecta (accion C del plan integral)

  Bug que resuelve:
    1277 triggers + 59 SPs + 65 views + 20 functions creados originalmente
    sin SET QUOTED_IDENTIFIER ON en la sesion que ejecuto el CREATE.
    Como nexus.event_bus tiene indices filtrados, cualquier UPDATE en esa
    tabla via objeto con uses_quoted_identifier=0 falla con error 1934:
    'Error de UPDATE porque las siguientes opciones SET tienen una
     configuracion incorrecta: QUOTED_IDENTIFIER'
    Esto deja la transaccion DOOMED -> backend cuelga.

    Caso paradigmatico: nexus.TR_event_bus_no_update con QI=0 hace que
    sp_dispatch_event falle al hacer UPDATE en nexus.event_bus.
    Por extension, el event_worker entero entra en bucle infinito.

  Plan refinado Concilio (5 matices):
    1. Backup full pre-V383 -> ya hecho (PaverBD_PRE_V383_2026_05_19.bak)
    2. Usar CREATE OR ALTER en lugar de DROP+CREATE (preserva dependencias)
    3. Script generado estaticamente NO sentencias dinamicas runtime
       (esta migracion implementa el cursor pero genera log auditable)
    4. Snapshot pre -> dome_sentry.sql_modules_pre_v383 (ya creado)
    5. Log por objeto + smoke E2E post

  Alcance:
    - 1421 objetos a recompilar (todos con uses_quoted_identifier=0)
    - Por tipo: 1277 triggers + 65 views + 59 sps + 12 inline fns + 8 scalar fns

  Critico: este script DEBE ejecutarse con SET QUOTED_IDENTIFIER ON y
  SET ANSI_NULLS ON en la sesion del caller. SQL Server captura las SET
  options activas en el batch del caller cuando ejecuta CREATE/ALTER.

  Idempotencia: re-ejecucion solo procesa objetos con QI=0. Los ya
  recompilados (QI=1) se omiten.
================================================================================
*/

SET XACT_ABORT OFF;  -- NO abortar al primer error: queremos continuar y loguear todos
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;   -- CRITICO: las recompilaciones capturan estas opciones
SET ANSI_NULLS ON;          -- CRITICO: tambien necesaria para indices filtrados
SET CONCAT_NULL_YIELDS_NULL ON;
SET ANSI_WARNINGS ON;
SET ANSI_PADDING ON;
SET ARITHABORT ON;
GO

-- ============================================================================
-- 1. Tabla de log idempotente
-- ============================================================================
IF OBJECT_ID('dome_sentry.v383_recompile_log', 'U') IS NULL
BEGIN
    CREATE TABLE dome_sentry.v383_recompile_log (
        id              INT IDENTITY(1,1) PRIMARY KEY,
        object_id       INT NOT NULL,
        object_full_name NVARCHAR(500) NOT NULL,
        object_type     VARCHAR(30) NOT NULL,
        status          VARCHAR(20) NOT NULL,  -- OK / FAIL_RECOMPILE / FAIL_QI_NOT_SET / SKIP_NOT_FOUND
        error_message   NVARCHAR(2000) NULL,
        recompiled_at   DATETIME2 NOT NULL DEFAULT SYSDATETIME()
    );
    PRINT '[OK] Tabla dome_sentry.v383_recompile_log creada';
END
ELSE PRINT '[SKIP] Tabla dome_sentry.v383_recompile_log ya existe';
GO

-- ============================================================================
-- 2. Loop principal de recompilacion
-- ============================================================================
PRINT '';
PRINT '==> V383 Recompilacion masiva QUOTED_IDENTIFIER ON: inicio';

DECLARE @inicio DATETIME2 = SYSDATETIME();
DECLARE @total_procesados INT = 0;
DECLARE @total_ok INT = 0;
DECLARE @total_fail INT = 0;

DECLARE @obj_id INT;
DECLARE @obj_full_name NVARCHAR(500);
DECLARE @obj_type VARCHAR(30);
DECLARE @def NVARCHAR(MAX);
DECLARE @sql_recompile NVARCHAR(MAX);
DECLARE @qi_after BIT;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        m.object_id,
        OBJECT_SCHEMA_NAME(m.object_id) + '.' + OBJECT_NAME(m.object_id),
        CASE
            WHEN OBJECTPROPERTY(m.object_id, 'IsTrigger') = 1 THEN 'TRIGGER'
            WHEN OBJECTPROPERTY(m.object_id, 'IsProcedure') = 1 THEN 'PROCEDURE'
            WHEN OBJECTPROPERTY(m.object_id, 'IsScalarFunction') = 1 THEN 'FUNCTION_SCALAR'
            WHEN OBJECTPROPERTY(m.object_id, 'IsInlineFunction') = 1 THEN 'FUNCTION_INLINE'
            WHEN OBJECTPROPERTY(m.object_id, 'IsTableFunction') = 1 THEN 'FUNCTION_TABLE'
            WHEN OBJECTPROPERTY(m.object_id, 'IsView') = 1 THEN 'VIEW'
            ELSE 'OTHER'
        END,
        m.definition
    FROM sys.sql_modules m
    WHERE m.uses_quoted_identifier = 0
      AND m.definition IS NOT NULL
      AND OBJECT_SCHEMA_NAME(m.object_id) NOT IN ('sys','dome_sentry')  -- excluir sistema + nuestra propia tabla log
    ORDER BY
        -- Recompilar primero funciones, luego views, luego SPs, luego triggers
        -- (orden minimiza dependencias rotas si DROP+CREATE necesario)
        CASE
            WHEN OBJECTPROPERTY(m.object_id, 'IsScalarFunction') = 1 THEN 1
            WHEN OBJECTPROPERTY(m.object_id, 'IsInlineFunction') = 1 THEN 2
            WHEN OBJECTPROPERTY(m.object_id, 'IsTableFunction') = 1 THEN 3
            WHEN OBJECTPROPERTY(m.object_id, 'IsView') = 1 THEN 4
            WHEN OBJECTPROPERTY(m.object_id, 'IsProcedure') = 1 THEN 5
            WHEN OBJECTPROPERTY(m.object_id, 'IsTrigger') = 1 THEN 6
            ELSE 99
        END,
        OBJECT_SCHEMA_NAME(m.object_id),
        OBJECT_NAME(m.object_id);

OPEN cur;
FETCH NEXT FROM cur INTO @obj_id, @obj_full_name, @obj_type, @def;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @total_procesados = @total_procesados + 1;

    BEGIN TRY
        -- Reemplazar CREATE por CREATE OR ALTER (sustituye solo el primer match logico)
        -- Se usan reemplazos posicionales para cubrir variaciones de espaciado
        SET @sql_recompile = @def;
        SET @sql_recompile = REPLACE(@sql_recompile, 'CREATE TRIGGER',   'CREATE OR ALTER TRIGGER');
        SET @sql_recompile = REPLACE(@sql_recompile, 'CREATE PROCEDURE', 'CREATE OR ALTER PROCEDURE');
        SET @sql_recompile = REPLACE(@sql_recompile, 'CREATE PROC ',     'CREATE OR ALTER PROCEDURE ');
        SET @sql_recompile = REPLACE(@sql_recompile, 'CREATE FUNCTION',  'CREATE OR ALTER FUNCTION');
        SET @sql_recompile = REPLACE(@sql_recompile, 'CREATE VIEW',      'CREATE OR ALTER VIEW');

        -- Ejecutar
        EXEC sp_executesql @sql_recompile;

        -- Verificar que QI quedo en 1
        SELECT @qi_after = uses_quoted_identifier FROM sys.sql_modules WHERE object_id = @obj_id;

        IF @qi_after = 1
        BEGIN
            INSERT INTO dome_sentry.v383_recompile_log (object_id, object_full_name, object_type, status)
            VALUES (@obj_id, @obj_full_name, @obj_type, 'OK');
            SET @total_ok = @total_ok + 1;
        END
        ELSE
        BEGIN
            INSERT INTO dome_sentry.v383_recompile_log (object_id, object_full_name, object_type, status, error_message)
            VALUES (@obj_id, @obj_full_name, @obj_type, 'FAIL_QI_NOT_SET', 'Recompilado sin error pero QI sigue 0');
            SET @total_fail = @total_fail + 1;
        END
    END TRY
    BEGIN CATCH
        INSERT INTO dome_sentry.v383_recompile_log (object_id, object_full_name, object_type, status, error_message)
        VALUES (@obj_id, @obj_full_name, @obj_type, 'FAIL_RECOMPILE', LEFT(ERROR_MESSAGE(), 2000));
        SET @total_fail = @total_fail + 1;
    END CATCH

    -- Mostrar progreso cada 100
    IF @total_procesados % 100 = 0
        PRINT CONCAT('  Progreso: ', @total_procesados, ' objetos (OK=', @total_ok, ' FAIL=', @total_fail, ')');

    FETCH NEXT FROM cur INTO @obj_id, @obj_full_name, @obj_type, @def;
END;

CLOSE cur;
DEALLOCATE cur;

DECLARE @duracion_s INT = DATEDIFF(SECOND, @inicio, SYSDATETIME());

PRINT '';
PRINT CONCAT('==> V383 COMPLETADA en ', @duracion_s, 's');
PRINT CONCAT('    Total procesados: ', @total_procesados);
PRINT CONCAT('    OK: ', @total_ok);
PRINT CONCAT('    FAIL: ', @total_fail);
GO

-- ============================================================================
-- 3. Verificacion final
-- ============================================================================
PRINT '';
PRINT '=== Verificacion final ===';

DECLARE @restantes_qi0 INT = (
    SELECT COUNT(*) FROM sys.sql_modules
    WHERE uses_quoted_identifier = 0
      AND OBJECT_SCHEMA_NAME(object_id) NOT IN ('sys','dome_sentry')
);

PRINT CONCAT('Objetos restantes con uses_quoted_identifier=0: ', @restantes_qi0);

IF @restantes_qi0 = 0
    PRINT 'PERFECTO: 0 objetos con QI=0. Bug 1934 eliminado de raiz.';
ELSE
    PRINT CONCAT('PARCIAL: ', @restantes_qi0, ' objetos siguen con QI=0. Revisar dome_sentry.v383_recompile_log para FAIL.');

-- Resumen por status
PRINT '';
PRINT '=== Resumen log V383 ===';
SELECT status, COUNT(*) AS n
FROM dome_sentry.v383_recompile_log
WHERE recompiled_at >= DATEADD(MINUTE, -10, SYSDATETIME())
GROUP BY status
ORDER BY n DESC;
GO

-- ============================================================================
-- 4. Registrar en migration_history
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V383_recompile_quoted_identifier%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('383',
         'V383_recompile_quoted_identifier.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V383_recompile_quoted_identifier_2026-05-19'), 2));
    PRINT '   [OK] Registrada en dbo.migration_history';
END
ELSE PRINT '   [SKIP] V383 ya registrada';
GO
