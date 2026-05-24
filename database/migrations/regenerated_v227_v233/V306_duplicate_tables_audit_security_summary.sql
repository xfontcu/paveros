-- V306: Auditar tablas duplicadas + vista resumen seguridad
--
-- 1. Catalogo de tablas duplicadas (deuda arquitectonica documentada)
-- 2. Vista v_security_compliance_summary para dashboard

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V306: duplicate tables audit + security summary ===';
GO

-- ============================================================
-- 1. Catalogo de duplicates
-- ============================================================

IF OBJECT_ID('dbo.duplicate_tables_catalog','U') IS NULL
BEGIN
    CREATE TABLE dbo.duplicate_tables_catalog (
        table_name NVARCHAR(128) NOT NULL,
        schemas_list NVARCHAR(500) NOT NULL,
        canonical_schema NVARCHAR(128) NULL,
        canonical_decision NVARCHAR(50) NULL CHECK (canonical_decision IN
            ('KEEP_BOTH_LEGIT','MIGRATE_TO_CANONICAL','PENDING_REVIEW','DEPRECATED_REDIRECT','HISTORICAL')),
        justification NVARCHAR(500),
        registered_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_duplicate_tables_catalog PRIMARY KEY (table_name)
    );
END

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.duplicate_tables_catalog') AND minor_id=0 AND name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Catalogo tablas duplicadas (mismo nombre en multiples schemas). Documenta deuda arquitectonica + plan canonical.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE', @level1name=N'duplicate_tables_catalog';

-- Documentar columnas
DECLARE @c TABLE (n SYSNAME, d NVARCHAR(500));
INSERT INTO @c VALUES
 ('table_name', N'Nombre tabla duplicada'),
 ('schemas_list', N'Lista schemas donde aparece (CSV)'),
 ('canonical_schema', N'Schema canonico (source of truth)'),
 ('canonical_decision', N'Decision arquitectonica'),
 ('justification', N'Justificacion textual'),
 ('registered_at', N'Timestamp registro');
DECLARE @cn SYSNAME, @cd NVARCHAR(500);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT n, d FROM @c;
OPEN c; FETCH NEXT FROM c INTO @cn, @cd;
WHILE @@FETCH_STATUS=0 BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep JOIN sys.columns cc ON cc.object_id=ep.major_id AND cc.column_id=ep.minor_id WHERE ep.major_id=OBJECT_ID('dbo.duplicate_tables_catalog') AND cc.name=@cn)
        EXEC dbo.sp_document_column 'dbo','duplicate_tables_catalog',@cn,@cd;
    FETCH NEXT FROM c INTO @cn, @cd;
END
CLOSE c; DEALLOCATE c;
GO

-- Poblar
TRUNCATE TABLE dbo.duplicate_tables_catalog;

;WITH dups AS (
    SELECT t.name AS table_name, STRING_AGG(s.name, ', ') WITHIN GROUP (ORDER BY s.name) AS schemas_list, COUNT(*) AS n
    FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE t.is_ms_shipped=0 AND t.name NOT LIKE '%[_]History' AND LEFT(t.name,1)<>'_'
    GROUP BY t.name HAVING COUNT(*) > 1
)
INSERT INTO dbo.duplicate_tables_catalog (table_name, schemas_list, canonical_schema, canonical_decision, justification)
SELECT
    table_name,
    schemas_list,
    CASE
        WHEN schemas_list LIKE '%master%' THEN 'master'
        WHEN schemas_list LIKE '%dbo%' THEN 'dbo'
        WHEN schemas_list LIKE '%commercial%' THEN 'commercial'
        WHEN schemas_list LIKE '%engineering%' THEN 'engineering'
        WHEN schemas_list LIKE '%quality%' THEN 'quality'
        WHEN schemas_list LIKE '%compliance%' THEN 'compliance'
        WHEN schemas_list LIKE '%dome_audit%' THEN 'dome_audit'
        WHEN schemas_list LIKE '%production%' THEN 'production'
        WHEN schemas_list LIKE '%dome_iam%' THEN 'dome_iam'
        WHEN schemas_list LIKE '%nexus%' THEN 'nexus'
        WHEN schemas_list LIKE '%maintenance%' THEN 'maintenance'
        ELSE NULL
    END,
    'PENDING_REVIEW',
    N'Tabla duplicada en multiples schemas. Requiere decision sobre source of truth.'
FROM dups;

DECLARE @n INT; SELECT @n=COUNT(*) FROM dbo.duplicate_tables_catalog;
PRINT 'Tablas duplicadas registradas: ' + CAST(@n AS VARCHAR);
GO

-- Decisiones particulares ya tomadas
UPDATE dbo.duplicate_tables_catalog SET canonical_decision='KEEP_BOTH_LEGIT', justification=N'audit_ledger: cada schema tiene su propio audit local. Legitimo.' WHERE table_name='audit_ledger';
UPDATE dbo.duplicate_tables_catalog SET canonical_decision='MIGRATE_TO_CANONICAL', canonical_schema='master', justification=N'master.suppliers tiene datos reales. gap13.suppliers vacio.' WHERE table_name='suppliers';
UPDATE dbo.duplicate_tables_catalog SET canonical_decision='MIGRATE_TO_CANONICAL', canonical_schema='master', justification=N'master.departments (280 filas) vs box00_adn.departments (52). Master es canonico.' WHERE table_name='departments';
UPDATE dbo.duplicate_tables_catalog SET canonical_decision='MIGRATE_TO_CANONICAL', canonical_schema='procurement', justification=N'procurement.purchase_orders es el flow real. gap13.purchase_orders historico.' WHERE table_name='purchase_orders';
UPDATE dbo.duplicate_tables_catalog SET canonical_decision='KEEP_BOTH_LEGIT', justification=N'rls_audit_log + rls_session_context: dbo y compliance tienen contexto distinto.' WHERE table_name IN ('rls_audit_log','rls_session_context');
GO

-- ============================================================
-- 2. Vista resumen seguridad
-- ============================================================

CREATE OR ALTER VIEW dbo.v_security_compliance_summary AS
SELECT
    'RLS' AS dimension,
    (SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1) AS protected,
    (SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT') AS pending,
    (SELECT COUNT(*) FROM dbo.rls_coverage_catalog) AS total,
    CAST(100.0*(SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1)/NULLIF((SELECT COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority<>'EXEMPT'),0) AS DECIMAL(5,2)) AS pct
UNION ALL SELECT 'PII_ENCRYPTION',
    (SELECT COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status IN ('ENCRYPTED_DMK','APP_ENCRYPTED','HASHED_ONLY','NO_DATA_YET')),
    (SELECT COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND ISNULL(rows_with_data,0) > 0),
    (SELECT COUNT(*) FROM dbo.pii_encryption_status),
    CAST(100.0*(SELECT COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status<>'PLAIN_DEBT' OR ISNULL(rows_with_data,0)=0)/NULLIF((SELECT COUNT(*) FROM dbo.pii_encryption_status),0) AS DECIMAL(5,2))
UNION ALL SELECT 'DDM',
    (SELECT COUNT(*) FROM sys.masked_columns),
    0, -- N/A
    (SELECT COUNT(*) FROM sys.masked_columns),
    100.0
UNION ALL SELECT 'FK_TRUSTED',
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=0),
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1),
    (SELECT COUNT(*) FROM sys.foreign_keys),
    CAST(100.0*(SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=0)/NULLIF((SELECT COUNT(*) FROM sys.foreign_keys),0) AS DECIMAL(5,2))
UNION ALL SELECT 'CHECK_TRUSTED',
    (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=0),
    (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1),
    (SELECT COUNT(*) FROM sys.check_constraints),
    CAST(100.0*(SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=0)/NULLIF((SELECT COUNT(*) FROM sys.check_constraints),0) AS DECIMAL(5,2));
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Resumen consolidado de cumplimiento seguridad: RLS, PII encryption, DDM, FK/CHECK trusted.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'VIEW', @level1name=N'v_security_compliance_summary';
GO

PRINT '=== Snapshot seguridad ===';
SELECT * FROM dbo.v_security_compliance_summary;
GO
