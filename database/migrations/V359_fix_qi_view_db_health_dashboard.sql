-- =============================================================================
-- V359: Fix QI de v_db_health_dashboard (cosmético, no funcional)
-- =============================================================================
-- V352 recreo la vista sin SET QUOTED_IDENTIFIER ON antes de CREATE OR ALTER.
-- Las views solo hacen SELECT, no es critico, pero por higiene la recreamos
-- con QI=1 + ANSI_NULLS=1. CUERPO IDENTICO al de V352.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'359')
BEGIN
    PRINT 'V359 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER VIEW dbo.v_db_health_dashboard AS
SELECT
    (SELECT SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary) AS doc_cols_docs,
    (SELECT COUNT(*) FROM dbo.v_data_dictionary) AS doc_cols_total,
    CAST(100.0*(SELECT SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary)/NULLIF((SELECT COUNT(*) FROM dbo.v_data_dictionary),0) AS DECIMAL(7,4)) AS doc_cols_pct,
    (SELECT COUNT(*) FROM sys.tables t JOIN sys.extended_properties ep ON ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description' WHERE t.is_ms_shipped=0) AS doc_tables_docs,
    (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) AS doc_tables_total,
    (SELECT COUNT(*) FROM sys.foreign_keys) AS fks_total,
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1) AS fks_not_trusted,
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1) AS fks_disabled,
    (SELECT COUNT(*) FROM sys.check_constraints) AS checks_total,
    (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1) AS checks_not_trusted,
    (SELECT COUNT(*) FROM sys.security_policies WHERE is_enabled=1) AS rls_policies_active,
    (SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1) AS rls_tables_protected,
    (SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT') AS rls_tables_pending,
    (SELECT COUNT(*) FROM sys.masked_columns) AS pii_columns_masked,
    (SELECT COUNT(*) FROM sys.symmetric_keys WHERE name NOT LIKE '##%') AS sym_keys_active,
    (SELECT COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND risk_level='CRITICAL') AS pii_critical_plain_debt,
    (SELECT COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='ENCRYPTED_DMK') AS pii_encrypted_dmk,
    (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) AS tables_user,
    (SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped=0) AS views_user,
    (SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped=0) AS sps_user,
    (SELECT COUNT(*) FROM sys.objects WHERE type IN ('FN','IF','TF') AND is_ms_shipped=0) AS funcs_user,
    (SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped=0 AND parent_class=1) AS triggers_user,
    (SELECT COUNT(*) FROM sys.indexes WHERE index_id>0) AS indexes_total,
    (SELECT COUNT(*) FROM sys.tables WHERE temporal_type=2) AS temporal_tables,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='IDENTITY_PK') AS exc_identity_pk,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='HISTORY_TEMPORAL') AS exc_history_temporal,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='POLYMORPHIC') AS exc_polymorphic,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='EXTERNAL_SYSTEM_ID') AS exc_external,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT') AS exc_type_debt,
    (SELECT COUNT(*) FROM dbo.migration_history) AS migrations_applied,
    (SELECT COUNT(*) FROM dbo.migration_history WHERE success=0 AND superseded_by_version IS NULL) AS migrations_failed,
    (SELECT TOP 1 version FROM dbo.migration_history ORDER BY id DESC) AS last_migration,
    SYSUTCDATETIME() AS snapshot_at;
GO

PRINT 'View dbo.v_db_health_dashboard recreada con QI ON.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'359')
BEGIN
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'359', N'V359_fix_qi_view_db_health_dashboard.sql',
        N'SHA256_V359_VIEW_QI_FIX', SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
    PRINT 'V359 OK: vista v_db_health_dashboard recreada con QI=1.';
END
GO

SET NOEXEC OFF;
GO
