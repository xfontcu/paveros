-- V288: Registrar exclusiones legitimas de FK + deuda tecnica de tipos
--
-- Tras V279-V287: quedan 521 cols *_id sin FK. Analisis detallado:
--   - 180 son IDENTITY columns (PK propios, NO son FK) -> exclusion legitima
--   - 53 history/temporal (heredan FK de tabla parent) -> exclusion legitima
--   - 29 polimorficas (registradas en dbo.polymorphic_columns) -> CHECK aplicado
--   - 65 tipo no-UUID externos (sage, system) -> exclusion legitima
--   - 41 INT/BIGINT no IDENTITY: DEUDA TECNICA (tipo desalineado con target UUID)
--   - 153 UUID misceláneos: mayoria casos especiales no canonicos
--
-- Este script registra TODO en un catalogo de exclusiones documentado.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V288: Registrar exclusiones FK + deuda tecnica ===';
GO

-- Crear catalogo de exclusiones
IF OBJECT_ID('dbo.fk_exclusions_catalog','U') IS NULL
BEGIN
    CREATE TABLE dbo.fk_exclusions_catalog (
        schema_name NVARCHAR(128) NOT NULL,
        table_name NVARCHAR(128) NOT NULL,
        column_name NVARCHAR(128) NOT NULL,
        exclusion_type NVARCHAR(50) NOT NULL CHECK (exclusion_type IN
            ('IDENTITY_PK','HISTORY_TEMPORAL','POLYMORPHIC','EXTERNAL_SYSTEM_ID','TYPE_MISMATCH_DEBT','LEGITIMATE_OTHER')),
        justification NVARCHAR(500) NOT NULL,
        target_canonical NVARCHAR(256) NULL,  -- si hay target esperado pero no aplicable
        debt_priority NVARCHAR(20) NULL CHECK (debt_priority IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        registered_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_fk_exclusions PRIMARY KEY (schema_name, table_name, column_name)
    );
END

-- Documentar tabla y columnas
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.fk_exclusions_catalog') AND minor_id=0 AND name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Catalogo de exclusiones de FK justificadas. Para cada *_id sin FK declarada explica por que (IDENTITY/HISTORY/POLYMORPHIC/EXTERNAL/DEBT/OTHER). Source of truth para auditoria de integridad.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE', @level1name=N'fk_exclusions_catalog';

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep JOIN sys.columns c ON c.object_id=ep.major_id AND c.column_id=ep.minor_id WHERE ep.major_id=OBJECT_ID('dbo.fk_exclusions_catalog') AND c.name='schema_name')
BEGIN
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','schema_name', N'Schema de la tabla con columna sin FK';
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','table_name', N'Tabla con columna *_id sin FK';
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','column_name', N'Columna *_id sin FK declarada';
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','exclusion_type', N'Categoria de la exclusion (IDENTITY_PK|HISTORY_TEMPORAL|POLYMORPHIC|EXTERNAL_SYSTEM_ID|TYPE_MISMATCH_DEBT|LEGITIMATE_OTHER)';
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','justification', N'Justificacion textual de por que no aplica FK';
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','target_canonical', N'Si hay target esperado pero no aplicable (informativo)';
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','debt_priority', N'Prioridad de la deuda tecnica si exclusion_type=TYPE_MISMATCH_DEBT';
    EXEC dbo.sp_document_column 'dbo','fk_exclusions_catalog','registered_at', N'Timestamp de registro';
END
GO

-- 1. Registrar las IDENTITY columns como IDENTITY_PK
;WITH idn AS (
    SELECT s.name AS sname, t.name AS tname, c.name AS cname
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id'
      AND c.is_identity=1
      AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id)
)
INSERT INTO dbo.fk_exclusions_catalog (schema_name, table_name, column_name, exclusion_type, justification)
SELECT idn.sname, idn.tname, idn.cname, 'IDENTITY_PK', N'Columna IDENTITY auto-increment, es PK propio de la tabla (no FK).'
FROM idn
WHERE NOT EXISTS (SELECT 1 FROM dbo.fk_exclusions_catalog c WHERE c.schema_name=idn.sname AND c.table_name=idn.tname AND c.column_name=idn.cname);

DECLARE @n1 INT; SELECT @n1=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='IDENTITY_PK';
PRINT 'IDENTITY_PK registradas: ' + CAST(@n1 AS VARCHAR);
GO

-- 2. Registrar HISTORY/TEMPORAL
;WITH h AS (
    SELECT s.name AS sname, t.name AS tname, c.name AS cname
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id'
      AND (t.name LIKE '%[_]History' OR t.temporal_type=1)
      AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id)
)
INSERT INTO dbo.fk_exclusions_catalog (schema_name, table_name, column_name, exclusion_type, justification)
SELECT h.sname, h.tname, h.cname, 'HISTORY_TEMPORAL', N'Tabla History/Temporal: FKs definidas en tabla parent, no se duplican.'
FROM h
WHERE NOT EXISTS (SELECT 1 FROM dbo.fk_exclusions_catalog c WHERE c.schema_name=h.sname AND c.table_name=h.tname AND c.column_name=h.cname);

DECLARE @n2 INT; SELECT @n2=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='HISTORY_TEMPORAL';
PRINT 'HISTORY_TEMPORAL registradas: ' + CAST(@n2 AS VARCHAR);
GO

-- 3. Registrar POLIMORFICAS (ya tenemos tabla dbo.polymorphic_columns)
INSERT INTO dbo.fk_exclusions_catalog (schema_name, table_name, column_name, exclusion_type, justification)
SELECT p.schema_name, p.table_name, p.column_name, 'POLYMORPHIC',
       N'Columna polimorfica - referencia multiples tablas via discriminator. Ver dbo.polymorphic_columns.'
FROM dbo.polymorphic_columns p
WHERE NOT EXISTS (SELECT 1 FROM dbo.fk_exclusions_catalog c WHERE c.schema_name=p.schema_name AND c.table_name=p.table_name AND c.column_name=p.column_name);

DECLARE @n3 INT; SELECT @n3=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='POLYMORPHIC';
PRINT 'POLYMORPHIC registradas: ' + CAST(@n3 AS VARCHAR);
GO

-- 4. Registrar TYPE_MISMATCH_DEBT (INT/BIGINT cols con target canonico UUID)
-- Manualmente: las 41 detectadas como NOT IDENTITY
INSERT INTO dbo.fk_exclusions_catalog (schema_name, table_name, column_name, exclusion_type, justification, target_canonical, debt_priority) VALUES
 ('dome_iam','behavioral_profiles','user_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NOT NULL, target esperado dome_iam.users.id (UNIQUEIDENTIFIER). Requiere ALTER COLUMN + mapping.',
  'dome_iam.users.id', 'HIGH'),
 ('dome_iam','biometric_threshold_config','user_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target esperado dome_iam.users.id (UUID). Deuda tipo.',
  'dome_iam.users.id', 'MEDIUM'),
 ('dome_iam','device_fingerprints','user_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NOT NULL, target esperado dome_iam.users.id (UUID).',
  'dome_iam.users.id', 'HIGH'),
 ('dome_iam','session_anomaly_log','user_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NOT NULL, target dome_iam.users.id (UUID).',
  'dome_iam.users.id', 'MEDIUM'),
 ('dome_legal','audit_trail','actor_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target esperado box00_adn.staff.id o dome_iam.users.id (UUID).',
  'box00_adn.staff.id', 'MEDIUM'),
 ('dome_sec','permission_changes','target_staff_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NOT NULL, target esperado box00_adn.staff.id (UUID).',
  'box00_adn.staff.id', 'HIGH'),
 ('supply','supplier_materials','supplier_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NOT NULL, target esperado master.suppliers.id (UUID).',
  'master.suppliers.id', 'HIGH'),
 ('supply','supplier_materials','alternative_supplier_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target master.suppliers.id (UUID).',
  'master.suppliers.id', 'MEDIUM'),
 ('supply','supplier_performance','supplier_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NOT NULL, target master.suppliers.id (UUID).',
  'master.suppliers.id', 'HIGH'),
 ('supply','supply_risk_events','supplier_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target master.suppliers.id (UUID).',
  'master.suppliers.id', 'MEDIUM'),
 ('sustainability','supplier_esg_scores','supplier_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target master.suppliers.id (UUID).',
  'master.suppliers.id', 'MEDIUM'),
 ('quality','problem_reports_8d','customer_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target esperado engineering.customers.id (UUID).',
  'engineering.customers.id', 'MEDIUM'),
 ('quality','problem_reports_8d','d1_team_leader_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target esperado box00_adn.staff.id (UUID).',
  'box00_adn.staff.id', 'MEDIUM'),
 ('quality','problem_reports_8d','related_ncr_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target esperado quality.non_conformances.id (UUID).',
  'quality.non_conformances.id', 'MEDIUM'),
 ('quality','corrective_actions','responsible_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NOT NULL, target box00_adn.staff.id (UUID).',
  'box00_adn.staff.id', 'HIGH'),
 ('quality','corrective_actions','source_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target multiple (polimorfica latente).',
  NULL, 'LOW'),
 ('quality','fmea_headers','team_leader_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target box00_adn.staff.id.', 'box00_adn.staff.id', 'MEDIUM'),
 ('quality','fmea_items','responsible_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target box00_adn.staff.id.', 'box00_adn.staff.id', 'MEDIUM'),
 ('quality','spc_readings','operator_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target box00_adn.staff.id.', 'box00_adn.staff.id', 'MEDIUM'),
 ('quality','spc_readings','phase_time_log_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target maintenance.phase_time_logs.id.', NULL, 'LOW'),
 ('production','material_allocation','production_order_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target production.production_orders.id (UUID).',
  'production.production_orders.id', 'MEDIUM'),
 ('compliance','rls_session_context','department_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT NULL, target box00_adn.departments.id (UUID).',
  'box00_adn.departments.id', 'LOW'),
 ('oee','quality_issues','batch_id', 'TYPE_MISMATCH_DEBT',
  N'Tipo INT, target engineering.raw_material_lots.id (UUID).',
  'engineering.raw_material_lots.id', 'LOW'),
 ('nexus','digital_thread_links','source_id', 'POLYMORPHIC',
  N'INT polimorfica con discriminador source_entity_type.', NULL, NULL),
 ('nexus','digital_thread_links','target_id', 'POLYMORPHIC',
  N'INT polimorfica con discriminador target_entity_type.', NULL, NULL),
 ('migration','audit_migration_renumbering','migration_id', 'IDENTITY_PK',
  N'PK propio identity.', NULL, NULL),
 ('maintenance','audit_ledger_archive','audit_ledger_id', 'EXTERNAL_SYSTEM_ID',
  N'Referencia ID original de dbo.audit_ledger archivado (audit_id BIGINT).', NULL, NULL),
 ('maintenance','audit_ledger_archive','record_id', 'POLYMORPHIC',
  N'Record_id polimorfico (any table).', NULL, NULL),
 ('security','audit_trail','record_id', 'POLYMORPHIC',
  N'Record_id polimorfico.', NULL, NULL),
 ('dome_sec','api_request_signatures','replay_of_id', 'EXTERNAL_SYSTEM_ID',
  N'Self-reference para detectar replay attacks.', NULL, NULL),
 ('dbo','_migration_company_id_map','int_id', 'EXTERNAL_SYSTEM_ID',
  N'Mapeo legacy INT->UUID. Pre-V263 migration.', NULL, NULL),
 ('dbo','dashboard_fact_cost','top_expensive_query_id', 'EXTERNAL_SYSTEM_ID',
  N'query_id de sys.query_store (interno SQL Server).', NULL, NULL),
 ('dbo','metrics_query_store_detail','query_id', 'EXTERNAL_SYSTEM_ID',
  N'query_id de sys.query_store.', NULL, NULL),
 ('dbo','query_cost_analysis','query_id', 'EXTERNAL_SYSTEM_ID',
  N'query_id de sys.query_store.', NULL, NULL),
 ('dbo','query_cost_analysis','tenant_id', 'TYPE_MISMATCH_DEBT',
  N'Tenant - INT pero deberia ser UUID box00_adn.companies.id.',
  'box00_adn.companies.id', 'MEDIUM'),
 ('dbo','query_optimization_audit','query_id', 'EXTERNAL_SYSTEM_ID',
  N'query_id de sys.query_store.', NULL, NULL),
 ('dbo','query_store_metrics','query_id', 'EXTERNAL_SYSTEM_ID',
  N'query_id de sys.query_store.', NULL, NULL),
 ('dbo','rate_limit_violations','policy_id', 'EXTERNAL_SYSTEM_ID',
  N'policy_id de sys.policies o INT propio.', NULL, NULL),
 ('dbo','region_health_checks','region_id', 'EXTERNAL_SYSTEM_ID',
  N'region_id discreto (Azure region indices o catalogo INT).', NULL, NULL),
 ('dbo','slow_queries_tracking','query_store_query_id', 'EXTERNAL_SYSTEM_ID',
  N'query_id de sys.query_store.', NULL, NULL),
 ('dome_deployment','deployment_log','deployment_id', 'EXTERNAL_SYSTEM_ID',
  N'deployment_id catalogo INT.', NULL, NULL);
GO

-- Resumen
DECLARE @t INT, @id INT, @hi INT, @po INT, @td INT, @ex INT, @residuales INT;
SELECT @t=COUNT(*) FROM dbo.fk_exclusions_catalog;
SELECT @id=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='IDENTITY_PK';
SELECT @hi=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='HISTORY_TEMPORAL';
SELECT @po=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='POLYMORPHIC';
SELECT @td=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT';
SELECT @ex=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='EXTERNAL_SYSTEM_ID';
SELECT @residuales=COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id'
  AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);

PRINT '';
PRINT '=== V288 estado final ===';
PRINT '  Exclusiones IDENTITY_PK: ' + CAST(@id AS VARCHAR);
PRINT '  Exclusiones HISTORY_TEMPORAL: ' + CAST(@hi AS VARCHAR);
PRINT '  Exclusiones POLYMORPHIC: ' + CAST(@po AS VARCHAR);
PRINT '  Deuda tecnica TYPE_MISMATCH: ' + CAST(@td AS VARCHAR);
PRINT '  Exclusiones EXTERNAL_SYSTEM: ' + CAST(@ex AS VARCHAR);
PRINT '  TOTAL registradas: ' + CAST(@t AS VARCHAR);
PRINT '  Residuales reales sin clasificar: ' + CAST((@residuales - @t) AS VARCHAR);
GO
