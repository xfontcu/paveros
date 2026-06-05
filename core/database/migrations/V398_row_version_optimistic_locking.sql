/*
================================================================================
  PaverOS - Migracion V398 - Optimistic locking via rowversion
================================================================================
  Numero:      V398
  Nombre:      row_version_optimistic_locking
  Fecha:       2026-05-21
  Autores:     Opus + Concilio (ADR-010 V3)
  ADR:         ADR-010 (V3 Last Write Wins) + ADR-008 cat. A

  Bug que previene (V3):
    Vulnerabilidad V3 del doc 47 expertos: 2 usuarios editan mismo recurso
    simultaneamente -> el ultimo gana, el primero pierde sin saberlo.
    Sin optimistic locking, no hay deteccion de conflicto.

  Solucion estructural:
    SQL Server `rowversion` (alias `timestamp`) es una columna binary(8)
    auto-incrementada por SQL Server en cada UPDATE de la fila. Permite a
    los endpoints REST devolver el `row_version` al cliente, y el cliente
    enviarlo de vuelta en PUT/PATCH como If-Match header.

    Backend (Python) valida: si row_version cliente != row_version BD -> 409 Conflict.
    Frontend (Vite/React) captura 409 -> ofrece refresh/merge al usuario.

  Tablas seleccionadas (top-10 editables criticas):
    1. box00_adn.staff
    2. box00_adn.staff_assignments
    3. maintenance.work_orders
    4. maintenance.maintenance_schedules
    5. maintenance.stock_reservations
    6. engineering.dies
    7. engineering.product_versions
    8. master.consumable_batches
    9. master.tool_instances
   10. commercial.cost_estimates

  Mini-dictamen Concilio:
    - Arquitecto BD: rowversion es zero-overhead, auto-managed. No requiere
      triggers, no rompe queries existentes (es columna adicional).
    - QA: backend debe propagar la columna en GET responses para que cliente
      la tenga. Smoke obligatorio post-backend update.
    - CFO: V3 resuelve "data loss silente" en operaciones concurrentes,
      tipico en operativos planta.
    - DPO: trazabilidad reforzada (cada cambio detectable).

  NOTA: esta migracion SOLO anade la columna BD. El cambio en backend
  (Python valida If-Match) y frontend (axios envia version) queda fuera.
  Despues de V398, los endpoints PUT/PATCH siguen funcionando igual (no
  romper compatibilidad); cuando el backend implemente If-Match, opt-in.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V398 inicio';

    DECLARE @tables_modified INT = 0;

    -- Helper: anadir columna row_version si no existe
    DECLARE @schema SYSNAME, @table SYSNAME, @sql NVARCHAR(MAX);

    DECLARE tables_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT * FROM (VALUES
            ('box00_adn',   'staff'),
            ('box00_adn',   'staff_assignments'),
            ('maintenance', 'work_orders'),
            ('maintenance', 'maintenance_schedules'),
            ('maintenance', 'stock_reservations'),
            ('engineering', 'dies'),
            ('engineering', 'product_versions'),
            ('master',      'consumable_batches'),
            ('master',      'tool_instances'),
            ('commercial',  'cost_estimates')
        ) t(schema_name, table_name);

    OPEN tables_cur;
    FETCH NEXT FROM tables_cur INTO @schema, @table;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF OBJECT_ID(QUOTENAME(@schema)+'.'+QUOTENAME(@table)) IS NULL
        BEGIN
            PRINT '   [SKIP] ' + @schema + '.' + @table + ' (tabla no existe)';
        END
        ELSE IF EXISTS (
            SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID(QUOTENAME(@schema)+'.'+QUOTENAME(@table))
              AND name = 'row_version'
        )
        BEGIN
            PRINT '   [SKIP] ' + @schema + '.' + @table + ' ya tiene row_version';
        END
        ELSE
        BEGIN
            BEGIN TRY
                SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) +
                           N' ADD row_version ROWVERSION NOT NULL;';
                EXEC sp_executesql @sql;

                -- Documentar la columna
                EXEC sys.sp_addextendedproperty
                    @name = N'MS_Description',
                    @value = N'Optimistic locking token (rowversion, auto-incremented by SQL Server on each UPDATE). Backend valida If-Match header; cliente envia version en PUT/PATCH. Conflict -> HTTP 409. V398 (ADR-010 V3).',
                    @level0type = N'SCHEMA', @level0name = @schema,
                    @level1type = N'TABLE',  @level1name = @table,
                    @level2type = N'COLUMN', @level2name = N'row_version';

                SET @tables_modified = @tables_modified + 1;
                PRINT '   [OK] ' + @schema + '.' + @table + ': row_version anadida';
            END TRY
            BEGIN CATCH
                PRINT '   [WARN] ' + @schema + '.' + @table + ' fallo ALTER: ' + ERROR_MESSAGE();
            END CATCH
        END

        FETCH NEXT FROM tables_cur INTO @schema, @table;
    END
    CLOSE tables_cur; DEALLOCATE tables_cur;

    PRINT '';
    PRINT '   [INFO] Tablas con row_version anadida: ' + CAST(@tables_modified AS VARCHAR(5));

    -- Registrar V398
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V398%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('398',
             'V398_row_version_optimistic_locking.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V398_row_version_2026-05-21'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V398 COMPLETADA';
    PRINT '';
    PRINT 'Proximo paso (codigo Python backend): validar If-Match header en';
    PRINT 'endpoints PUT/PATCH de las 10 tablas. Ver ADR-010 V3 para diseno.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V398 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
