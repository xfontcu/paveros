-- =============================================================================
--  V699 - Fix INV-AUTO-IS-DEMO-DEFAULT: 8 tablas con DEFAULT ((0)) literal
--         deben usar UDF dbo.fn_resolve_is_demo_from_session()
--
--  Sonnet JJ detectó INV-AUTO-IS-DEMO-DEFAULT MEDIUM (8). Mis migraciones
--  V681-V692 (IATF + DR + CBAM) usaron DEFAULT 0 literal en vez de UDF V579.
--
--  Tablas afectadas:
--    1. sustainability.cbam_certificates
--    2. sustainability.cbam_declarations
--    3. sustainability.cbam_embedded_emissions
--    4. maintenance.spare_part_lot_traceability
--    5. engineering.spare_part_approvals
--    6. quality.ppap_retention_overrides
--    7. quality.run_at_rate_cards
--    8. dome_dr.offsite_custody
--
--  Patron: DROP existing DEFAULT + ADD DEFAULT dbo.fn_resolve_is_demo_from_session()
--
--  Author: Opus Concilio 4 expertos (Rol 1/19/35/38)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V699 fix is_demo_data DEFAULTs a UDF -------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '699' AND success = 1)
BEGIN
    PRINT '   [SKIP] V699 ya aplicada.';
END
ELSE IF OBJECT_ID('dbo.fn_resolve_is_demo_from_session', 'FN') IS NULL
BEGIN
    RAISERROR('V699_REQUIRES_FN_RESOLVE_IS_DEMO', 16, 1);
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1: 8 tablas DROP literal DEFAULT + ADD UDF DEFAULT.';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v699;

        DECLARE @schema NVARCHAR(50), @table NVARCHAR(120), @dc_name NVARCHAR(200), @sql NVARCHAR(MAX);

        DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT OBJECT_SCHEMA_NAME(c.object_id), OBJECT_NAME(c.object_id), dc.name
            FROM sys.columns c JOIN sys.default_constraints dc ON dc.parent_object_id=c.object_id AND dc.parent_column_id=c.column_id
            WHERE c.name = 'is_demo_data' AND dc.definition LIKE N'%((0))%'
              AND OBJECT_SCHEMA_NAME(c.object_id) + '.' + OBJECT_NAME(c.object_id) IN (
                  'sustainability.cbam_certificates', 'sustainability.cbam_declarations', 'sustainability.cbam_embedded_emissions',
                  'maintenance.spare_part_lot_traceability', 'engineering.spare_part_approvals',
                  'quality.ppap_retention_overrides', 'quality.run_at_rate_cards', 'dome_dr.offsite_custody'
              );

        OPEN cur;
        FETCH NEXT FROM cur INTO @schema, @table, @dc_name;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- DROP constraint legacy
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) + N' DROP CONSTRAINT ' + QUOTENAME(@dc_name) + N';';
            EXEC sp_executesql @sql;

            -- ADD constraint nuevo con UDF (nombre nuevo dado que el auto generated puede colisionar)
            DECLARE @new_dc_name NVARCHAR(200) = N'DF_' + REPLACE(@table, '.', '_') + N'_is_demo_data_udf';
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) + N' ADD CONSTRAINT ' + QUOTENAME(@new_dc_name) + N' DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR is_demo_data;';
            EXEC sp_executesql @sql;

            PRINT '   [OK] ' + @schema + '.' + @table + ' DEFAULT UDF';
            FETCH NEXT FROM cur INTO @schema, @table, @dc_name;
        END
        CLOSE cur; DEALLOCATE cur;

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('699', 'V699_fix_is_demo_defaults_udf.sql', '__V699_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v699;
        PRINT '   V699 APPLY OK';
    END TRY
    BEGIN CATCH
        IF CURSOR_STATUS('local','cur') >= 0 BEGIN CLOSE cur; DEALLOCATE cur; END
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v699;
        PRINT '   V699 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
