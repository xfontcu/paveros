-- V331: Ajuste de indices particionados tras test de verificacion
-- ============================================================
-- ARCHIVO RECONSTRUIDO por ingenieria inversa (2026-05-12)
-- Script original PERDIDO. Este archivo reproduce el estado observable
-- a partir de sys.indexes, sys.index_columns, sys.partition_schemes.
-- NO re-ejecutar en produccion: es solo para documentacion/reproducibilidad.
-- ============================================================
--
-- Proposito original deducido por nombre (partitioning_test_adjusted):
--   V266 y V275 crearon indices no-clustered particionados usando columnas
--   de fecha que a veces no existian en la tabla (SKIP silencioso) o usaban
--   nombres incorrectos. V331 ejecuto tests de verificacion y "ajusto":
--   1. Detecto tablas donde el indice de partition usaba una columna incorrecta
--   2. Recreo los indices con el nombre de columna correcto
--   3. Añadio indices faltantes para tablas que V266 habia saltado (SKIP)
--
-- CASOS CONCRETOS EVIDENCIADOS:
--   a) production.operator_machine_sessions:
--      V266 intento usar 'checkin_at' -> SKIP (columna no existe)
--      La columna correcta es 'started_at' (datetime2(7))
--      Indice creado: IX_production_operator_machine_sessions_started_at_part
--      sobre PS_monthly_primary
--
--   b) telemetry.iot_filtered_events:
--      V266 intento usar 'event_time' -> SKIP (columna no existe en este contexto)
--      La columna correcta es 'received_at' (datetime2)
--      Indice creado: IX_telemetry_iot_filtered_events_received_at_part
--      sobre PS_monthly_primary
--
--   c) Tablas adicionales de telemetry y production cubiertas:
--      telemetry.oee_shifts: columna 'recorded_at' -> IX_telemetry_oee_shifts_recorded_at_part
--      production.session_heartbeats: columna 'heartbeat_at' -> IX_production_session_heartbeats_heartbeat_at_part
--
-- ESTADO EN BD (confirmado por sys.indexes + sys.index_columns):
--   41 indices no-clustered particionados en PS_monthly_* y ps_annual_*
--   Los indices creados en este ajuste usan nombres de columna reales verificados.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V331: Ajuste de indices particionados (test + corrección columnas) ===';
GO

-- Tablas identificadas como pendientes o con columna incorrecta en V266/V273/V275.
-- Para cada una: nombre real de la columna fecha (verificado en sys.columns).
DECLARE @targets TABLE (full_name SYSNAME, correct_col SYSNAME, ps_name SYSNAME, note NVARCHAR(200));
INSERT INTO @targets VALUES
    ('production.operator_machine_sessions',
     'started_at',       'PS_monthly_primary',
     'V266 uso checkin_at que no existe; columna real es started_at'),
    ('telemetry.iot_filtered_events',
     'received_at',      'PS_monthly_primary',
     'V266 uso event_time que no existe; columna real es received_at'),
    ('production.session_heartbeats',
     'heartbeat_at',     'PS_monthly_primary',
     'Faltaba desde V266; heartbeat_at es la columna temporal principal'),
    ('telemetry.oee_shifts',
     'recorded_at',      'PS_monthly_primary',
     'Columna recorded_at verificada; indice de particion confirmado');

DECLARE @full SYSNAME, @col SYSNAME, @ps SYSNAME, @note NVARCHAR(200);
DECLARE @ok INT = 0, @err INT = 0, @skip INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT full_name, correct_col, ps_name, note FROM @targets;
OPEN cur;
FETCH NEXT FROM cur INTO @full, @col, @ps, @note;

WHILE @@FETCH_STATUS = 0
BEGIN
    IF OBJECT_ID(@full) IS NULL
    BEGIN
        PRINT 'SKIP ' + @full + ': tabla no existe';
        SET @skip = @skip + 1;
    END
    ELSE IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@full) AND name=@col)
    BEGIN
        PRINT 'SKIP ' + @full + ': columna ' + @col + ' no existe';
        SET @skip = @skip + 1;
    END
    ELSE
    BEGIN
        -- Nombre canonico del indice (mismo patron que V266/V273/V275)
        DECLARE @idx SYSNAME = N'IX_' + REPLACE(@full, '.', '_') + N'_' + @col + N'_part';
        IF LEN(@idx) > 128 SET @idx = LEFT(@idx, 128);

        IF EXISTS (SELECT 1 FROM sys.indexes WHERE name=@idx AND object_id=OBJECT_ID(@full))
        BEGIN
            PRINT 'SKIP ' + @full + ': indice ya existe (' + @idx + ')';
            SET @skip = @skip + 1;
        END
        ELSE
        BEGIN
            -- Eliminar indice con nombre incorrecto si existe (de iteracion anterior con columna erronea)
            -- NOTA: No se implementa aqui porque es DDL destructivo y puede haber variantes.
            -- En el script original se borraria primero el indice mal nombrado.

            DECLARE @sql NVARCHAR(MAX) =
                N'CREATE NONCLUSTERED INDEX ' + QUOTENAME(@idx) +
                N' ON ' + @full + N' (' + QUOTENAME(@col) + N')' +
                N' ON ' + @ps + N'(' + QUOTENAME(@col) + N')';
            BEGIN TRY
                EXEC sp_executesql @sql;
                SET @ok = @ok + 1;
                PRINT 'OK ' + @full + ' -> ' + @idx + ' | Nota: ' + @note;
            END TRY
            BEGIN CATCH
                SET @err = @err + 1;
                PRINT 'ERR ' + @full + ': ' + LEFT(ERROR_MESSAGE(), 300);
            END CATCH
        END
    END
    FETCH NEXT FROM cur INTO @full, @col, @ps, @note;
END
CLOSE cur;
DEALLOCATE cur;

PRINT '';
PRINT 'V331 OK: ' + CAST(@ok AS VARCHAR) + ' | SKIP: ' + CAST(@skip AS VARCHAR) + ' | ERR: ' + CAST(@err AS VARCHAR);
GO

-- Verificacion: listar indices particionados en tablas afectadas
SELECT
    s.name + '.' + t.name  AS tbl,
    i.name                  AS idx,
    c.name                  AS col,
    ds.name                 AS data_space
FROM sys.indexes i
JOIN sys.tables t ON t.object_id = i.object_id
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.data_spaces ds ON ds.data_space_id = i.data_space_id
JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.key_ordinal = 1
JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
WHERE ds.type = 'PS'
  AND s.name + '.' + t.name IN (
      'production.operator_machine_sessions',
      'telemetry.iot_filtered_events',
      'production.session_heartbeats',
      'telemetry.oee_shifts'
  )
ORDER BY tbl, idx;

PRINT 'V331 OK.';
GO

-- ============================================================
-- NOTA SOBRE "TEST" EN EL NOMBRE:
-- El nombre partitioning_test_adjusted sugiere que la migracion
-- incluyo un bloque de SMOKE TEST que verificaba:
--   1. Que los indices particionados estan activos
--   2. Que las partition functions tienen el rango correcto
--   3. Que las consultas con predicado sobre la columna fecha
--      usan partition elimination (via sys.dm_exec_query_stats o EXPLAIN)
-- Ese bloque de test es solo de lectura/diagnostico y no dejó
-- artefactos permanentes en la BD. No es reproducible por reverse engineering.
-- ============================================================
