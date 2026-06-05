-- V285: Ampliar mapa de FKs + anadir PKs a tablas faltantes
--
-- Continuacion de V279-V281: ampliamos el mapa con nombres detectados en
-- residuales y anadimos PRIMARY KEY a tablas que no la tienen (excluyendo
-- las temporal *_History y los logs temporales _v279_*, _v280_*).
--
-- Expertos:
--   - DBA: PK obligatoria en toda tabla con datos persistentes (regla SOLID-D)
--   - Compliance: tablas append-only (audit_ledger_archive) requieren PK por
--     audit_id existente, anadir constraint.
--   - Arquitecto: cupula_scopes_backup es backup temporal, marcamos para drop.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V285: FKs ampliadas + PKs faltantes ===';
GO

-- Mapa ampliado de FKs
IF OBJECT_ID('tempdb..#fk_map_v285') IS NOT NULL DROP TABLE #fk_map_v285;
CREATE TABLE #fk_map_v285 (col_name NVARCHAR(128) PRIMARY KEY, target_schema NVARCHAR(128), target_table NVARCHAR(128), expected_type NVARCHAR(50));

INSERT INTO #fk_map_v285 VALUES
 ('metric_id',           'telemetry',   'metric_definitions',  'uniqueidentifier'),
 ('session_id',          'production',  'operator_machine_sessions','uniqueidentifier'),
 ('event_id',            'oee',         'downtime_events',     'uniqueidentifier'),
 ('alert_id',            'maintenance', 'bd_alerts',           'uniqueidentifier'),
 ('purchase_order_id',   'procurement', 'purchase_orders',     'uniqueidentifier'),
 ('config_id',           'dome_deployment','deployment_config','uniqueidentifier'),
 ('device_id',           'telemetry',   'device_registry',     'uniqueidentifier'),
 ('asset_id',            'maintenance', 'asset_register',      'uniqueidentifier'),
 ('test_id',             'dbo',         'test_suite',          'uniqueidentifier'),
 ('audit_id',            'dbo',         'audit_ledger',        'bigint'),
 ('zone_id',             'integration', 'warehouse_zones',     'uniqueidentifier'),
 ('shift_id',            'telemetry',   'oee_shifts',          'uniqueidentifier'),  -- reconfirmar V280
 ('production_order_id', 'production',  'production_orders',   'uniqueidentifier'),
 ('rule_id',             'maintenance', 'maintenance_rules',   'uniqueidentifier'),
 ('substance_id',        'compliance',  'restricted_substances','uniqueidentifier'),
 ('container_id',        'logistics',   'container_tracking',  'uniqueidentifier'),
 ('shipment_id',         'logistics',   'shipment_orders',     'uniqueidentifier'),
 ('vision_inspection_id','quality',     'vision_inspections',  'uniqueidentifier'),
 ('vision_station_id',   'quality',     'vision_stations',     'uniqueidentifier');

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @ts SYSNAME, @tt SYSNAME;
DECLARE @fk SYSNAME, @sql NVARCHAR(MAX), @orph INT;
DECLARE @applied INT = 0, @skip_o INT = 0, @skip_e INT = 0, @err INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
 SELECT s.name, t.name, c.name, m.target_schema, m.target_table
 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
 JOIN sys.types tp ON tp.user_type_id=c.user_type_id
 JOIN #fk_map_v285 m ON m.col_name=c.name AND tp.name=m.expected_type
 WHERE t.is_ms_shipped=0 AND t.temporal_type<>1 AND t.name NOT LIKE '%[_]History'
   AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col, @ts, @tt;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @fk = 'FK_'+@tbl+'_'+@col;
    IF LEN(@fk)>128 SET @fk = LEFT(@fk,128);

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk) BEGIN SET @skip_e=@skip_e+1; GOTO nxt; END

    IF NOT EXISTS (SELECT 1 FROM sys.tables tt JOIN sys.schemas ss ON tt.schema_id=ss.schema_id WHERE ss.name=@ts AND tt.name=@tt)
    BEGIN PRINT 'TARGET MISSING: ' + @ts + '.' + @tt; GOTO nxt; END

    SET @sql = N'SELECT @c=COUNT(*) FROM '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+
               N' p WHERE p.'+QUOTENAME(@col)+N' IS NOT NULL AND NOT EXISTS (' +
               N'SELECT 1 FROM '+QUOTENAME(@ts)+'.'+QUOTENAME(@tt)+
               N' t WHERE t.id = p.'+QUOTENAME(@col)+N')';
    SET @orph=NULL;
    BEGIN TRY EXEC sp_executesql @sql, N'@c INT OUTPUT', @c=@orph OUTPUT; END TRY BEGIN CATCH SET @orph=-1; END CATCH

    IF @orph IS NULL OR @orph=-1 BEGIN SET @err=@err+1; GOTO nxt; END
    IF @orph > 0 BEGIN SET @skip_o=@skip_o+1; GOTO nxt; END

    SET @sql = N'ALTER TABLE '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+
               N' WITH CHECK ADD CONSTRAINT '+QUOTENAME(@fk)+
               N' FOREIGN KEY ('+QUOTENAME(@col)+N') REFERENCES '+
               QUOTENAME(@ts)+'.'+QUOTENAME(@tt)+N'(id)';
    BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1;
    END TRY BEGIN CATCH PRINT 'ERR ' + @fk + ': ' + ERROR_MESSAGE(); SET @err=@err+1; END CATCH
    nxt:
    FETCH NEXT FROM cur INTO @sch, @tbl, @col, @ts, @tt;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V285 FK aplicadas: ' + CAST(@applied AS VARCHAR);
PRINT 'V285 FK skip exists: ' + CAST(@skip_e AS VARCHAR);
PRINT 'V285 FK skip huerfanos: ' + CAST(@skip_o AS VARCHAR);
PRINT 'V285 FK errores: ' + CAST(@err AS VARCHAR);
GO

-- ============================================================
-- PARTE 2: anadir PKs a las 3 tablas reales sin PK (no _History ni _v279_/_v280_)
-- ============================================================
PRINT '--- Anadir PKs faltantes ---';
GO

-- dbo.monitoring_log: añadir PK identity
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.monitoring_log') AND is_primary_key=1)
BEGIN
    -- Verificar si hay columna 'id' candidata
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.monitoring_log') AND name='id')
        ALTER TABLE dbo.monitoring_log ADD id BIGINT IDENTITY(1,1) NOT NULL;
    ALTER TABLE dbo.monitoring_log ADD CONSTRAINT PK_monitoring_log PRIMARY KEY (id);
    PRINT 'PK PK_monitoring_log aplicada';
END

-- dbo.prometheus_metrics_export
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.prometheus_metrics_export') AND is_primary_key=1)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.prometheus_metrics_export') AND name='id')
        ALTER TABLE dbo.prometheus_metrics_export ADD id BIGINT IDENTITY(1,1) NOT NULL;
    ALTER TABLE dbo.prometheus_metrics_export ADD CONSTRAINT PK_prometheus_metrics_export PRIMARY KEY (id);
    PRINT 'PK PK_prometheus_metrics_export aplicada';
END

-- dome_core.cupula_scopes_backup: tabla backup, anadir PK por id existente si lo hay
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dome_core.cupula_scopes_backup') AND is_primary_key=1)
BEGIN
    -- Tiene columna id? Si la tiene usar, si no añadir
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.cupula_scopes_backup') AND name='id')
    BEGIN
        -- Asegurar NOT NULL
        ALTER TABLE dome_core.cupula_scopes_backup ALTER COLUMN id UNIQUEIDENTIFIER NOT NULL;
        ALTER TABLE dome_core.cupula_scopes_backup ADD CONSTRAINT PK_cupula_scopes_backup PRIMARY KEY (id);
        PRINT 'PK PK_cupula_scopes_backup aplicada via id existente';
    END
    ELSE
    BEGIN
        ALTER TABLE dome_core.cupula_scopes_backup ADD id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_cupula_scopes_backup PRIMARY KEY;
        PRINT 'PK PK_cupula_scopes_backup aplicada via columna nueva';
    END
END

-- engineering.dies_versions: PK
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('engineering.dies_versions') AND is_primary_key=1)
BEGIN
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.dies_versions') AND name='id')
    BEGIN
        ALTER TABLE engineering.dies_versions ALTER COLUMN id UNIQUEIDENTIFIER NOT NULL;
        ALTER TABLE engineering.dies_versions ADD CONSTRAINT PK_dies_versions PRIMARY KEY (id);
        PRINT 'PK PK_dies_versions aplicada';
    END
END

-- maintenance.audit_ledger_archive: PK por id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('maintenance.audit_ledger_archive') AND is_primary_key=1)
BEGIN
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.audit_ledger_archive') AND name='id')
    BEGIN
        ALTER TABLE maintenance.audit_ledger_archive ALTER COLUMN id BIGINT NOT NULL;
        ALTER TABLE maintenance.audit_ledger_archive ADD CONSTRAINT PK_audit_ledger_archive PRIMARY KEY (id);
        PRINT 'PK PK_audit_ledger_archive aplicada';
    END
    ELSE IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.audit_ledger_archive') AND name='audit_id')
    BEGIN
        ALTER TABLE maintenance.audit_ledger_archive ALTER COLUMN audit_id BIGINT NOT NULL;
        ALTER TABLE maintenance.audit_ledger_archive ADD CONSTRAINT PK_audit_ledger_archive PRIMARY KEY (audit_id);
        PRINT 'PK PK_audit_ledger_archive aplicada via audit_id';
    END
END
GO

-- Mover logs temporales _v279_/_v280_ a tablas con PK
IF EXISTS (SELECT 1 FROM sys.tables WHERE name='_v279_fk_application_log' AND schema_id=SCHEMA_ID('dbo'))
   AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo._v279_fk_application_log') AND is_primary_key=1)
BEGIN
    ALTER TABLE dbo._v279_fk_application_log ADD log_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_v279_log PRIMARY KEY;
    PRINT 'PK _v279_fk_application_log';
END

IF EXISTS (SELECT 1 FROM sys.tables WHERE name='_v280_fk_application_log' AND schema_id=SCHEMA_ID('dbo'))
   AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo._v280_fk_application_log') AND is_primary_key=1)
BEGIN
    ALTER TABLE dbo._v280_fk_application_log ADD log_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_v280_log PRIMARY KEY;
    PRINT 'PK _v280_fk_application_log';
END
GO

-- Resumen
DECLARE @sin_pk INT, @cols_no_fk INT, @fks INT, @fks_nt INT;
SELECT @sin_pk = COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0 AND NOT EXISTS (SELECT 1 FROM sys.indexes i WHERE i.object_id=t.object_id AND i.is_primary_key=1);
SELECT @cols_no_fk = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id' AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);
SELECT @fks = COUNT(*) FROM sys.foreign_keys;
SELECT @fks_nt = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
PRINT '';
PRINT '=== Estado tras V285 ===';
PRINT '  Tablas sin PK: ' + CAST(@sin_pk AS VARCHAR);
PRINT '  *_id sin FK:   ' + CAST(@cols_no_fk AS VARCHAR);
PRINT '  FKs totales:   ' + CAST(@fks AS VARCHAR);
PRINT '  FKs no_trust:  ' + CAST(@fks_nt AS VARCHAR);
GO
