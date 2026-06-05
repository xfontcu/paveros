-- V302: Vista master de salud BD (KPIs en vivo)
--
-- Resume el estado de TODA la BD en una sola vista accesible para:
--   - dbo.sp_assert_documentation_100 (verificacion en vivo)
--   - dashboard compliance UI
--   - alertas Prometheus/Grafana
--   - reportes ESG/GDPR

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== V302: v_db_health_dashboard ===';
GO

CREATE OR ALTER VIEW dbo.v_db_health_dashboard AS
SELECT
    -- Documentacion 100% (gate Paver)
    (SELECT SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary) AS doc_cols_docs,
    (SELECT COUNT(*) FROM dbo.v_data_dictionary) AS doc_cols_total,
    CAST(100.0*(SELECT SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary)/NULLIF((SELECT COUNT(*) FROM dbo.v_data_dictionary),0) AS DECIMAL(7,4)) AS doc_cols_pct,
    (SELECT COUNT(*) FROM sys.tables t JOIN sys.extended_properties ep ON ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description' WHERE t.is_ms_shipped=0) AS doc_tables_docs,
    (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) AS doc_tables_total,

    -- Integridad referencial
    (SELECT COUNT(*) FROM sys.foreign_keys) AS fks_total,
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1) AS fks_not_trusted,
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1) AS fks_disabled,
    (SELECT COUNT(*) FROM sys.check_constraints) AS checks_total,
    (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1) AS checks_not_trusted,

    -- Seguridad RLS
    (SELECT COUNT(*) FROM sys.security_policies WHERE is_enabled=1) AS rls_policies_active,
    (SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1) AS rls_tables_protected,
    (SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT') AS rls_tables_pending,

    -- Encryption PII
    (SELECT COUNT(*) FROM sys.masked_columns) AS pii_columns_masked,
    (SELECT COUNT(*) FROM sys.symmetric_keys WHERE name NOT LIKE '##%') AS sym_keys_active,
    (SELECT COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND risk_level='CRITICAL') AS pii_critical_plain_debt,
    (SELECT COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='ENCRYPTED_DMK') AS pii_encrypted_dmk,

    -- Estructura
    (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) AS tables_user,
    (SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped=0) AS views_user,
    (SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped=0) AS sps_user,
    (SELECT COUNT(*) FROM sys.objects WHERE type IN ('FN','IF','TF') AND is_ms_shipped=0) AS funcs_user,
    (SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped=0 AND parent_class=1) AS triggers_user,
    (SELECT COUNT(*) FROM sys.indexes WHERE index_id>0) AS indexes_total,
    (SELECT COUNT(*) FROM sys.tables WHERE temporal_type=2) AS temporal_tables,

    -- Exclusiones FK clasificadas
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='IDENTITY_PK') AS exc_identity_pk,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='HISTORY_TEMPORAL') AS exc_history_temporal,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='POLYMORPHIC') AS exc_polymorphic,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='EXTERNAL_SYSTEM_ID') AS exc_external,
    (SELECT COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT') AS exc_type_debt,

    -- Migraciones
    (SELECT COUNT(*) FROM dbo.migration_history) AS migrations_applied,
    (SELECT COUNT(*) FROM dbo.migration_history WHERE success=0) AS migrations_failed,
    (SELECT TOP 1 version FROM dbo.migration_history ORDER BY id DESC) AS last_migration,

    -- Timestamp
    SYSUTCDATETIME() AS snapshot_at;
GO

-- Documentar la vista
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Dashboard master de salud BD: KPIs en vivo de doc/FKs/RLS/PII/migrations. Usar para auditoria, dashboards, alertas.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'VIEW', @level1name=N'v_db_health_dashboard';
GO

-- Test view
PRINT '=== Snapshot actual ===';
SELECT * FROM dbo.v_db_health_dashboard;
GO
