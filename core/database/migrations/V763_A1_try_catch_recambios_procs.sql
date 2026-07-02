-- ============================================================================
-- A1: TRY/CATCH en 3 stored procedures sin protección de errores
-- Procs: maintenance.sp_check_spare_stock
--        maintenance.sp_generate_reorder_drafts
--        paveros.sp_validate_recambios_referential_integrity
--
-- Estrategia: ALTER PROCEDURE con TRY/CATCH completo + ROLLBACK seguro
-- Backup: snapshot de definiciones antes en dome_core.debug_trigger_log
-- ============================================================================

USE PaverBD_STAGING;
GO

SET XACT_ABORT OFF;   -- TRY/CATCH gestiona el rollback nosotros
SET NOCOUNT ON;
GO

-- ===========================================================================
-- BACKUP: guardar definiciones actuales antes de modificar
-- Columnas reales: trigger_name, event_time, inserted_count, message
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM dome_core.debug_trigger_log WHERE trigger_name = 'A1_BACKUP' AND message LIKE 'sp_check_spare_stock%')
BEGIN
    INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
    VALUES (
        'A1_BACKUP',
        SYSDATETIME(),
        0,
        LEFT('sp_check_spare_stock::' + ISNULL(OBJECT_DEFINITION(OBJECT_ID('maintenance.sp_check_spare_stock')), 'NULL'), 490)
    );
    INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
    VALUES (
        'A1_BACKUP',
        SYSDATETIME(),
        0,
        LEFT('sp_generate_reorder_drafts::' + ISNULL(OBJECT_DEFINITION(OBJECT_ID('maintenance.sp_generate_reorder_drafts')), 'NULL'), 490)
    );
    INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
    VALUES (
        'A1_BACKUP',
        SYSDATETIME(),
        0,
        LEFT('sp_validate_recambios::' + ISNULL(OBJECT_DEFINITION(OBJECT_ID('paveros.sp_validate_recambios_referential_integrity')), 'NULL'), 490)
    );
    PRINT 'BACKUP guardado en dome_core.debug_trigger_log (3 filas)';
END
GO

-- ===========================================================================
-- PROC 1: maintenance.sp_check_spare_stock  (solo lectura SELECT, sin TX)
-- Añadir TRY/CATCH + error estructurado con THROW
-- ===========================================================================
ALTER PROCEDURE maintenance.sp_check_spare_stock
    @die_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    IF @die_id IS NULL
        THROW 50100, 'sp_check_spare_stock: @die_id es obligatorio.', 1;

    BEGIN TRY
        SELECT
            dc.id AS component_def_id,
            dc.position_code AS component,
            dc.component_category AS category,
            ISNULL(ms.minimum_qty, dc.min_stock_level) AS minimum,
            (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
             WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status = 'disponible') AS available,
            (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
             WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status NOT IN ('chatarra','cuarentena')) AS total_active,
            CASE
                WHEN (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
                      WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status = 'disponible') = 0
                     AND ISNULL(ms.minimum_qty, dc.min_stock_level) > 0 THEN 'CRITICO'
                WHEN (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
                      WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status = 'disponible')
                     < ISNULL(ms.minimum_qty, dc.min_stock_level) THEN 'BAJO'
                ELSE 'OK'
            END AS status
        FROM engineering.die_components dc
        LEFT JOIN maintenance.spare_part_minimum_stock ms
            ON ms.component_def_id = dc.id AND ms.is_active = 1 AND ms.die_id IS NULL
        WHERE dc.die_id = @die_id AND dc.is_active = 1
        ORDER BY dc.position_code;
    END TRY
    BEGIN CATCH
        DECLARE @err_msg  NVARCHAR(2048) = ERROR_MESSAGE();
        DECLARE @err_sev  INT            = ERROR_SEVERITY();
        DECLARE @err_state INT           = ERROR_STATE();
        DECLARE @err_line INT            = ERROR_LINE();

        -- Log del error en audit central
        INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
        VALUES (
            'A1_ERROR',
            SYSDATETIME(),
            0,
            'sp_check_spare_stock::line=' + CAST(@err_line AS NVARCHAR(10)) + '::' + LEFT(@err_msg, 3900)
        );

        -- Re-raise con info completa
        RAISERROR('sp_check_spare_stock falló (línea %d): %s', @err_sev, @err_state, @err_line, @err_msg);
    END CATCH;
END;
GO

-- ===========================================================================
-- PROC 2: maintenance.sp_generate_reorder_drafts  (escritura INSERT, usa TX)
-- Añadir TRY/CATCH con BEGIN TRANSACTION + ROLLBACK correcto
-- ===========================================================================
ALTER PROCEDURE maintenance.sp_generate_reorder_drafts
    @horizon_days INT = 90,
    @safety_factor DECIMAL(4,2) = 1.3,
    @created_by UNIQUEIDENTIFIER = NULL,
    @generated_count INT = 0 OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;    -- gestionamos rollback en CATCH

    BEGIN TRY
        BEGIN TRANSACTION;

        ;WITH consumo AS (
            SELECT sl.component_def_id,
                   sl.company_id,
                   sl.current_quantity AS current_stock,
                   ISNULL(cons.total_out * 1.0 / 180.0, 0) AS avg_daily,
                   ISNULL(cs.lead_time_days, ISNULL(msm.lead_time_days, 21)) AS lead_time_days
            FROM maintenance.stock_levels sl
            LEFT JOIN maintenance.spare_part_minimum_stock msm
                   ON msm.component_def_id = sl.component_def_id AND msm.is_active = 1
            LEFT JOIN (
                SELECT component_def_id, SUM(quantity) AS total_out
                FROM maintenance.stock_movements
                WHERE movement_type IN ('out','consumed','issue')
                  AND created_at >= DATEADD(MONTH, -6, GETDATE())
                GROUP BY component_def_id
            ) cons ON cons.component_def_id = sl.component_def_id
            LEFT JOIN (
                SELECT normalized_component_id, lead_time_days,
                       ROW_NUMBER() OVER (PARTITION BY normalized_component_id
                           ORDER BY is_preferred DESC,
                                    CASE WHEN quality_score IS NULL THEN 1 ELSE 0 END,
                                    quality_score DESC) AS rn
                FROM master.component_suppliers
                WHERE is_active = 1 AND is_homologated = 1
            ) cs ON cs.normalized_component_id = sl.component_def_id AND cs.rn = 1
            WHERE sl.is_active = 1
        ),
        necesidad AS (
            SELECT component_def_id, company_id, current_stock, avg_daily, lead_time_days,
                   CAST(avg_daily * @horizon_days * @safety_factor AS INT) - current_stock AS need_qty
            FROM consumo
            WHERE avg_daily > 0
              AND ( current_stock = 0
                    OR (current_stock / avg_daily) < (lead_time_days + 14) )
        )
        INSERT INTO maintenance.spare_part_reorder_drafts
            (spare_id, suggested_qty, status, company_id, is_active, created_by)
        SELECT n.component_def_id,
               CASE WHEN n.need_qty > 0 THEN n.need_qty ELSE 1 END,
               'draft', n.company_id, 1, @created_by
        FROM necesidad n
        WHERE NOT EXISTS (
            SELECT 1 FROM maintenance.spare_part_reorder_drafts d
            WHERE d.spare_id = n.component_def_id
              AND d.is_active = 1
              AND d.status NOT IN ('received','cancelled')
        );

        SET @generated_count = @@ROWCOUNT;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        DECLARE @err_msg  NVARCHAR(2048) = ERROR_MESSAGE();
        DECLARE @err_sev  INT            = ERROR_SEVERITY();
        DECLARE @err_state INT           = ERROR_STATE();
        DECLARE @err_line INT            = ERROR_LINE();

        SET @generated_count = -1;  -- señal de error al caller

        INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
        VALUES (
            'A1_ERROR',
            SYSDATETIME(),
            0,
            'sp_generate_reorder_drafts::line=' + CAST(@err_line AS NVARCHAR(10)) + '::' + LEFT(@err_msg, 3900)
        );

        RAISERROR('sp_generate_reorder_drafts falló (línea %d): %s', @err_sev, @err_state, @err_line, @err_msg);
    END CATCH;
END;
GO

-- ===========================================================================
-- PROC 3: paveros.sp_validate_recambios_referential_integrity  (solo lectura)
-- Añadir TRY/CATCH + output estructurado en lugar de PRINT suelto
-- ===========================================================================
ALTER PROCEDURE paveros.sp_validate_recambios_referential_integrity
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    BEGIN TRY
        DECLARE @orphan_count INT = 0;
        DECLARE @result_msg   NVARCHAR(500);

        -- Validar que no hay registros huérfanos manufacturers → companies
        IF OBJECT_ID('master.manufacturers', 'U') IS NOT NULL
            AND OBJECT_ID('nexus.companies', 'U') IS NOT NULL
        BEGIN
            SELECT @orphan_count = COUNT(*)
            FROM master.manufacturers m
            WHERE m.company_id IS NOT NULL
            AND NOT EXISTS (
                SELECT 1 FROM nexus.companies nc WHERE nc.company_id = m.company_id
            );

            IF @orphan_count > 0
            BEGIN
                SET @result_msg = 'WARN: ' + CAST(@orphan_count AS NVARCHAR(10)) + ' manufacturers huérfanos en nexus.companies';
                PRINT @result_msg;
                INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
                VALUES ('A1_WARN', SYSDATETIME(), 0, 'sp_validate_recambios::' + @result_msg);
            END
        END

        -- Validar spare_part_inventory → die_components
        DECLARE @spi_orphans INT = 0;
        IF OBJECT_ID('maintenance.spare_part_inventory', 'U') IS NOT NULL
            AND OBJECT_ID('engineering.die_components', 'U') IS NOT NULL
        BEGIN
            SELECT @spi_orphans = COUNT(*)
            FROM maintenance.spare_part_inventory spi
            WHERE spi.component_def_id IS NOT NULL
              AND NOT EXISTS (
                SELECT 1 FROM engineering.die_components dc WHERE dc.id = spi.component_def_id
              );

            IF @spi_orphans > 0
            BEGIN
                SET @result_msg = 'WARN: ' + CAST(@spi_orphans AS NVARCHAR(10)) + ' spare_part_inventory huérfanos en die_components';
                PRINT @result_msg;
                INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
                VALUES ('A1_WARN', SYSDATETIME(), 0, 'sp_validate_recambios::' + @result_msg);
            END
        END

        -- Retornar resultado estructurado
        SELECT
            @orphan_count   AS manufacturers_orphans,
            @spi_orphans    AS spare_inventory_orphans,
            CASE WHEN @orphan_count = 0 AND @spi_orphans = 0 THEN 'OK' ELSE 'WARN' END AS validation_status,
            SYSDATETIME()   AS checked_at;

        PRINT 'VALIDACIÓN COMPLETADA: ' + CAST(@orphan_count + @spi_orphans AS NVARCHAR(10)) + ' orphans totales';
    END TRY
    BEGIN CATCH
        DECLARE @err_msg  NVARCHAR(2048) = ERROR_MESSAGE();
        DECLARE @err_sev  INT            = ERROR_SEVERITY();
        DECLARE @err_state INT           = ERROR_STATE();
        DECLARE @err_line INT            = ERROR_LINE();

        INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
        VALUES (
            'A1_ERROR',
            SYSDATETIME(),
            0,
            'sp_validate_recambios::line=' + CAST(@err_line AS NVARCHAR(10)) + '::' + LEFT(@err_msg, 3900)
        );

        RAISERROR('sp_validate_recambios_referential_integrity falló (línea %d): %s', @err_sev, @err_state, @err_line, @err_msg);
    END CATCH;
END;
GO

-- ===========================================================================
-- VALIDACIÓN A1: verificar TRY/CATCH instalado en los 3 procs
-- ===========================================================================
SELECT
    name,
    CASE WHEN CHARINDEX('BEGIN TRY', OBJECT_DEFINITION(object_id)) > 0 THEN 'TRY_OK' ELSE 'MISSING_TRY' END AS try_status,
    CASE WHEN CHARINDEX('BEGIN CATCH', OBJECT_DEFINITION(object_id)) > 0 THEN 'CATCH_OK' ELSE 'MISSING_CATCH' END AS catch_status,
    CASE WHEN CHARINDEX('ROLLBACK', OBJECT_DEFINITION(object_id)) > 0 THEN 'ROLLBACK_OK' ELSE 'NO_ROLLBACK' END AS rollback_status
FROM sys.objects
WHERE type = 'P'
  AND name IN (
    'sp_check_spare_stock',
    'sp_generate_reorder_drafts',
    'sp_validate_recambios_referential_integrity'
  )
ORDER BY name;
GO
