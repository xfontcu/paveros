-- =============================================================================
--  V690 - Data quality: DENY SELECT directo a 12 History tables
--         (cierra privilege escalation potencial RLS bypass)
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 5 expertos firmas (Rol 1/3/19/35/38)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP cubierto
--  ============================================================================
--  SQL Server RLS sobre base table NO aplica automaticamente cuando se
--  consulta DIRECTAMENTE la History temporal table. Posible bypass.
--
--  Solucion: DENY SELECT public sobre las 12 History tables.
--  Director y rol auditor con GRANT explicito (security_level >= 7).
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V690 DENY SELECT History tables ------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '690' AND success = 1)
BEGIN
    PRINT '   [SKIP] V690 ya aplicada (idempotente).';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1 se ejecutan 12 DENY SELECT TO public.';
    PRINT '';
    PRINT '   Tablas objetivo:';
    PRINT '      box00_adn.staff_History';
    PRINT '      engineering.die_bom_History';
    PRINT '      engineering.die_components_History';
    PRINT '      engineering.dies_History';
    PRINT '      engineering.product_versions_History';
    PRINT '      engineering.products_History';
    PRINT '      maintenance.quality_flags_History';
    PRINT '      maintenance.stock_levels_History';
    PRINT '      master.machines_History';
    PRINT '      procurement.purchase_orders_History';
    PRINT '      procurement.subcontract_orders_History';
    PRINT '      telemetry.press_configurations_History';
END
ELSE
BEGIN
    PRINT '';
    PRINT '   [APPLY] Ejecutando 12 DENY SELECT TO public...';

    BEGIN TRY
        BEGIN TRANSACTION v690;

        -- Cada DENY en su propia line (estructura canonica)
        EXEC sp_executesql N'DENY SELECT ON box00_adn.staff_History TO public;';
        PRINT '   [OK] DENY box00_adn.staff_History';

        EXEC sp_executesql N'DENY SELECT ON engineering.die_bom_History TO public;';
        PRINT '   [OK] DENY engineering.die_bom_History';

        EXEC sp_executesql N'DENY SELECT ON engineering.die_components_History TO public;';
        PRINT '   [OK] DENY engineering.die_components_History';

        EXEC sp_executesql N'DENY SELECT ON engineering.dies_History TO public;';
        PRINT '   [OK] DENY engineering.dies_History';

        EXEC sp_executesql N'DENY SELECT ON engineering.product_versions_History TO public;';
        PRINT '   [OK] DENY engineering.product_versions_History';

        EXEC sp_executesql N'DENY SELECT ON engineering.products_History TO public;';
        PRINT '   [OK] DENY engineering.products_History';

        EXEC sp_executesql N'DENY SELECT ON maintenance.quality_flags_History TO public;';
        PRINT '   [OK] DENY maintenance.quality_flags_History';

        EXEC sp_executesql N'DENY SELECT ON maintenance.stock_levels_History TO public;';
        PRINT '   [OK] DENY maintenance.stock_levels_History';

        EXEC sp_executesql N'DENY SELECT ON master.machines_History TO public;';
        PRINT '   [OK] DENY master.machines_History';

        EXEC sp_executesql N'DENY SELECT ON procurement.purchase_orders_History TO public;';
        PRINT '   [OK] DENY procurement.purchase_orders_History';

        EXEC sp_executesql N'DENY SELECT ON procurement.subcontract_orders_History TO public;';
        PRINT '   [OK] DENY procurement.subcontract_orders_History';

        EXEC sp_executesql N'DENY SELECT ON telemetry.press_configurations_History TO public;';
        PRINT '   [OK] DENY telemetry.press_configurations_History';

        -- INV
        IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RLS-HISTORY-DENY-DIRECT')
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-RLS-HISTORY-DENY-DIRECT',
                @name = N'12 History tables con DENY SELECT public (privilege escalation prevention)',
                @description = N'SQL Server RLS NO se aplica a consultas directas History temporal. DENY SELECT public previene bypass.',
                @category = 'security',
                @ers_section = N'SOC2 CC6.1 + IATF §7.5.3 RLS coverage',
                @biblia_reference = N'BIBLIA_SECURITY auth 3 capas',
                @enforcement_mechanism = N'check_query',
                @verification_query = N'SELECT 12 - COUNT_BIG(*) AS violations FROM sys.database_permissions p JOIN sys.objects o ON o.object_id = p.major_id WHERE p.state_desc = N''DENY'' AND p.permission_name = N''SELECT'' AND p.grantee_principal_id = USER_ID(N''public'') AND o.name IN (N''staff_History'', N''die_bom_History'', N''die_components_History'', N''dies_History'', N''product_versions_History'', N''products_History'', N''quality_flags_History'', N''stock_levels_History'', N''machines_History'', N''purchase_orders_History'', N''subcontract_orders_History'', N''press_configurations_History'')',
                @violation_severity = 'high';
        PRINT '   [OK] INV-RLS-HISTORY-DENY-DIRECT registrada';

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('690', 'V690_history_tables_deny_select.sql', '__V690_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
        PRINT '   [OK] migration_history V690 insertada';

        COMMIT TRANSACTION v690;

        PRINT '';
        PRINT '   ============================================================';
        PRINT '   V690 APPLY OK - 12 History tables protegidas DENY SELECT';
        PRINT '   ============================================================';
        PRINT '   Nota: queries legitimas usan base_table FOR SYSTEM_TIME ... ';
        PRINT '   En vez de SELECT directo a History table.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v690;
        PRINT '   V690 APPLY FAILED - rollback ejecutado';
        PRINT '   Error: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  REVOKE SELECT ON box00_adn.staff_History TO public;
--  ... (x12)
--  DELETE FROM dbo.migration_history WHERE version = '690';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-RLS-HISTORY-DENY-DIRECT';
-- =============================================================================
