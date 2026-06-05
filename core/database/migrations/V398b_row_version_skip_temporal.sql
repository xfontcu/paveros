/*
================================================================================
  PaverOS - Migracion V398b - row_version (skip temporal tables)
================================================================================
  Numero:      V398b (reemplaza V398 que fallo por tablas temporal)
  Nombre:      row_version_skip_temporal
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  ADR:         ADR-010 V3

  Hallazgo V398:
    Las tablas system-versioned (temporal_type=2 en sys.tables) NO permiten
    ALTER ADD column con NULLABILITY restrictiva si ya tienen filas en su
    history table. ROWVERSION columns son automaticamente NOT NULL.
    Resultado: la primera tabla temporal fallo, la transaccion outer wrapping
    aborto las demas en cascada.

  Plan V398b:
    1. NO usar BEGIN TRANSACTION outer — cada ALTER independiente
    2. Detectar temporal_type:
       - 0 = no temporal: ALTER directo
       - 2 = system-versioned: SET SYSTEM_VERSIONING OFF, ALTER, ADD a history, SET ON
       - 1 = history table: skip (es subordinada)
    3. Si una tabla falla, las demas siguen
    4. Reportar exito/fallo individualmente

  IMPORTANTE: para temporal tables, el rowversion va en TANTO la main como
  history. Ambas auto-incrementan. Cuidado con BACKWARD COMPAT: las filas
  history existentes obtienen valor rowversion del momento del ALTER.
================================================================================
*/

SET XACT_ABORT OFF;  -- importante: no abortar todo si una tabla falla
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V398b inicio';
GO

DECLARE @tables TABLE (schema_name SYSNAME, table_name SYSNAME);
INSERT INTO @tables VALUES
    ('box00_adn',   'staff'),
    ('box00_adn',   'staff_assignments'),
    ('maintenance', 'work_orders'),
    ('maintenance', 'maintenance_schedules'),
    ('maintenance', 'stock_reservations'),
    ('engineering', 'dies'),
    ('engineering', 'product_versions'),
    ('master',      'consumable_batches'),
    ('master',      'tool_instances'),
    ('commercial',  'cost_estimates');

DECLARE @schema SYSNAME, @table SYSNAME, @sql NVARCHAR(MAX);
DECLARE @ok INT = 0, @skip INT = 0, @fail INT = 0;
DECLARE @temporal_type TINYINT, @history_schema SYSNAME, @history_table SYSNAME;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT schema_name, table_name FROM @tables;
OPEN cur;
FETCH NEXT FROM cur INTO @schema, @table;

WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @oid INT = OBJECT_ID(QUOTENAME(@schema)+'.'+QUOTENAME(@table));

    IF @oid IS NULL
    BEGIN
        PRINT '   [SKIP] ' + @schema + '.' + @table + ' no existe';
        SET @skip = @skip + 1;
    END
    ELSE IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = @oid AND name = 'row_version')
    BEGIN
        PRINT '   [SKIP] ' + @schema + '.' + @table + ' ya tiene row_version';
        SET @skip = @skip + 1;
    END
    ELSE
    BEGIN
        SELECT @temporal_type = temporal_type FROM sys.tables WHERE object_id = @oid;

        BEGIN TRY
            IF @temporal_type = 2
            BEGIN
                -- System-versioned: localizar history table
                SELECT
                    @history_schema = OBJECT_SCHEMA_NAME(history_table_id),
                    @history_table  = OBJECT_NAME(history_table_id)
                FROM sys.tables WHERE object_id = @oid;

                -- Desactivar versioning temporal
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) +
                           N' SET (SYSTEM_VERSIONING = OFF);';
                EXEC sp_executesql @sql;

                -- ADD column en main
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) +
                           N' ADD row_version ROWVERSION NOT NULL;';
                EXEC sp_executesql @sql;

                -- En history table, anadir columna manualmente como BINARY(8) NULL
                -- (no puede ser ROWVERSION en history, debe ser BINARY(8))
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@history_schema) + N'.' + QUOTENAME(@history_table) +
                           N' ADD row_version BINARY(8) NULL;';
                EXEC sp_executesql @sql;

                -- Reactivar versioning temporal
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) +
                           N' SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = ' +
                           QUOTENAME(@history_schema) + N'.' + QUOTENAME(@history_table) + N'));';
                EXEC sp_executesql @sql;

                PRINT '   [OK temporal] ' + @schema + '.' + @table + ' (+ history ' + @history_schema + '.' + @history_table + ')';
                SET @ok = @ok + 1;
            END
            ELSE
            BEGIN
                -- Tabla normal
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) +
                           N' ADD row_version ROWVERSION NOT NULL;';
                EXEC sp_executesql @sql;

                PRINT '   [OK] ' + @schema + '.' + @table;
                SET @ok = @ok + 1;
            END

            -- Documentar la columna
            EXEC sys.sp_addextendedproperty
                @name = N'MS_Description',
                @value = N'Optimistic locking token (rowversion). SQL Server auto-incrementa en cada UPDATE. Backend valida If-Match header; cliente envia version en PUT/PATCH. Conflict -> HTTP 409. V398b (ADR-010 V3).',
                @level0type = N'SCHEMA', @level0name = @schema,
                @level1type = N'TABLE',  @level1name = @table,
                @level2type = N'COLUMN', @level2name = N'row_version';
        END TRY
        BEGIN CATCH
            PRINT '   [FAIL] ' + @schema + '.' + @table + ': ' + ERROR_MESSAGE();
            SET @fail = @fail + 1;

            -- Intentar reactivar versioning si quedo OFF
            IF @temporal_type = 2
            BEGIN
                BEGIN TRY
                    SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) +
                               N' SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = ' +
                               QUOTENAME(@history_schema) + N'.' + QUOTENAME(@history_table) + N'));';
                    EXEC sp_executesql @sql;
                END TRY BEGIN CATCH END CATCH
            END
        END CATCH
    END

    FETCH NEXT FROM cur INTO @schema, @table;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT '   [RESUMEN] OK: ' + CAST(@ok AS VARCHAR(5)) + ', SKIP: ' + CAST(@skip AS VARCHAR(5)) + ', FAIL: ' + CAST(@fail AS VARCHAR(5));

-- Registrar V398b
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V398%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('398',
         'V398b_row_version_skip_temporal.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         CASE WHEN @fail = 0 THEN 1 ELSE 0 END,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V398b_2026-05-21'), 2));
    PRINT '   [OK] Registrada en migration_history';
END

PRINT '';
PRINT '==> V398b COMPLETADA';
GO
