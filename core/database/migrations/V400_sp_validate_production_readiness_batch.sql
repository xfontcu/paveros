/*
================================================================================
  PaverOS - Migracion V400 - SP batch validate_production_readiness
================================================================================
  Numero:      V400
  Nombre:      sp_validate_production_readiness_batch
  Fecha:       2026-05-21
  Autores:     Opus (ADR-010 V2 N+1)
  ADR:         ADR-010 V2

  Bug que resuelve:
    POST /production/readiness-check (production_module.py:697) ejecuta el SP
    sp_validate_production_readiness 1 VEZ POR ORDEN PLANIFICADA. Si hay 200
    ordenes en estado planificada/preparando, son 200 EXEC + 200 round-trips
    de red Python -> SQL Server. Latencia critica en hora punta.

  Solucion estructural (cero parches):
    Crear SP batch que recibe TODOS los order_ids como JSON array y los
    procesa internamente en SQL Server (1 round-trip de red). Reutiliza el
    SP original sp_validate_production_readiness (NO duplica logica), solo
    lo envuelve con un cursor sobre el JSON parseado.

  Ganancia esperada:
    - Antes: 200 round-trips * latencia red (~5ms) = ~1000ms overhead red
    - Despues: 1 round-trip + N executions internas (sin overhead red) = ~50-200ms
    - Reduccion latencia p95: ~80%
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE production.sp_validate_production_readiness_batch
    @order_ids_json NVARCHAR(MAX)  -- '["uuid1","uuid2",...]'
AS
BEGIN
    SET NOCOUNT ON;

    -- Parsear JSON array de UUIDs
    DECLARE @order_ids TABLE (order_id UNIQUEIDENTIFIER);
    INSERT INTO @order_ids (order_id)
    SELECT CAST(value AS UNIQUEIDENTIFIER)
    FROM OPENJSON(@order_ids_json)
    WHERE TRY_CAST(value AS UNIQUEIDENTIFIER) IS NOT NULL;

    -- Resultados acumulados
    DECLARE @results TABLE (
        order_id    UNIQUEIDENTIFIER PRIMARY KEY,
        result_json NVARCHAR(MAX)
    );

    -- Iterar order_ids invocando SP original (1 round-trip Python -> SQL Server total)
    DECLARE @oid UNIQUEIDENTIFIER, @result NVARCHAR(MAX);

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT order_id FROM @order_ids;

    OPEN cur;
    FETCH NEXT FROM cur INTO @oid;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @result = NULL;
        BEGIN TRY
            EXEC production.sp_validate_production_readiness
                @production_order_id = @oid,
                @result_json         = @result OUTPUT;
        END TRY
        BEGIN CATCH
            -- En caso de fallo individual, devolver JSON con error
            SET @result = N'{"ready":false,"error":"' + REPLACE(ERROR_MESSAGE(), '"', '\"') + N'"}';
        END CATCH

        INSERT INTO @results (order_id, result_json) VALUES (@oid, @result);

        FETCH NEXT FROM cur INTO @oid;
    END
    CLOSE cur; DEALLOCATE cur;

    -- Devolver resultset (order_id, result_json) — el cliente parsea JSON cada fila
    SELECT
        order_id,
        result_json
    FROM @results;
END;
GO

PRINT '   [OK] CREATE OR ALTER production.sp_validate_production_readiness_batch';
GO

-- Documentar el SP
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('production.sp_validate_production_readiness_batch')
      AND minor_id = 0 AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Wrapper batch del SP sp_validate_production_readiness. Acepta JSON array de production_order_ids, ejecuta validacion para cada uno via cursor interno, retorna resultset (order_id, result_json). Reduce N+1 round-trips Python<->SQL Server. V400 (ADR-010 V2).',
        @level0type = N'SCHEMA',   @level0name = N'production',
        @level1type = N'PROCEDURE', @level1name = N'sp_validate_production_readiness_batch';
END
GO

-- Registrar V400
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V400%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('400',
         'V400_sp_validate_production_readiness_batch.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V400_2026-05-21'), 2));
    PRINT '   [OK] Registrada en migration_history';
END
GO

PRINT '';
PRINT '==> V400 COMPLETADA';
GO
