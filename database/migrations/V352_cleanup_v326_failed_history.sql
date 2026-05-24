-- =============================================================================
-- V352: Limpiar V326 fallida en migration_history (sin reescribir historia)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Objetivo: V326_audit_backfill_aggressive.sql fallo el 2026-05-11 22:59:26
-- y fue sustituida por V326b_audit_backfill_simple.sql el mismo dia.
-- Hoy migration_history.success=0 para V326, lo que hace que
-- v_db_health_dashboard.migrations_failed=1 (cosmeticamente engañoso).
--
-- DECISION (CERO PARCHES): NO tocamos `success` (cambiarlo seria reescribir
-- historia). Anadimos una columna nueva `superseded_by_version NVARCHAR(20)`
-- para anotar que V326 ya fue cubierta por V326b, y recreamos la vista
-- v_db_health_dashboard (preservando estructura exacta) para que solo
-- cuente como failed las migraciones con success=0 Y superseded_by_version IS NULL.
--
-- IDEMPOTENCIA: Si V352 ya en migration_history, aborta. ALTER ADD COLUMN
-- y UPDATE son IF NOT EXISTS / IF EXISTS.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'352')
BEGIN
    PRINT 'V352 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) Anadir columna superseded_by_version si no existe
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('dbo.migration_history') AND name = 'superseded_by_version'
)
BEGIN
    ALTER TABLE dbo.migration_history
        ADD superseded_by_version NVARCHAR(20) NULL;
    PRINT 'Columna superseded_by_version añadida a dbo.migration_history.';
END
ELSE
    PRINT 'Columna superseded_by_version ya existe.';
GO

-- (1b) Documentar la nueva columna (gate INV-DOC-100)
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('dbo.migration_history')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID('dbo.migration_history'),'superseded_by_version','ColumnId')
      AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Si esta migracion fallo pero fue cubierta por una version posterior (ej. V326 -> V326b), aqui se registra la version superseder. v_db_health_dashboard.migrations_failed excluye estas filas.',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'migration_history',
        @level2type = N'COLUMN', @level2name = N'superseded_by_version';
END
GO

-- (2) Anotar V326 -> superseded_by_version = '326b' (solo si V326 existe y aun no marcada)
IF EXISTS (
    SELECT 1 FROM dbo.migration_history
    WHERE version = N'326' AND success = 0 AND ISNULL(superseded_by_version,N'') = N''
)
BEGIN
    UPDATE dbo.migration_history
    SET superseded_by_version = N'326b',
        error_message = LEFT(
            CONCAT(
                ISNULL(error_message, N''),
                CASE WHEN error_message IS NULL OR error_message = N'' THEN N'' ELSE N' | ' END,
                N'V352 marca: SUPERSEDED por V326b_audit_backfill_simple.sql aplicado el 2026-05-11 22:59:26.'
            ),
            4000
        )
    WHERE version = N'326';
    PRINT 'V326 marcada como superseded por V326b.';
END
ELSE
    PRINT 'V326 ya marcada o no existe — nada que actualizar.';
GO

-- (3) Recrear v_db_health_dashboard. Cuerpo IDENTICO al actual salvo
--     la subconsulta de migrations_failed, que ahora excluye superseded.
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

    -- Migraciones (CAMBIO V352: migrations_failed excluye superseded)
    (SELECT COUNT(*) FROM dbo.migration_history) AS migrations_applied,
    (SELECT COUNT(*) FROM dbo.migration_history WHERE success=0 AND superseded_by_version IS NULL) AS migrations_failed,
    (SELECT TOP 1 version FROM dbo.migration_history ORDER BY id DESC) AS last_migration,

    -- Timestamp
    SYSUTCDATETIME() AS snapshot_at;
GO

SET NOEXEC OFF;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'352')
BEGIN
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'352',
        N'V352_cleanup_v326_failed_history.sql',
        N'SHA256_V352_CLEANUP_V326_SUPERSEDED',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );
    PRINT 'V352 OK: V326 marcada superseded por V326b. v_db_health_dashboard.migrations_failed = 0 esperado.';
END
GO
