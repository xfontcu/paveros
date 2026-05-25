-- V279: Aplicar FKs masivamente a columnas *_id sin FK declarada
--
-- Contexto: V277 dejo la BD con 1173 FKs y 934 columnas *_id sin FK declarada.
-- Auditoria mostro que la mayoria son FKs canonicas no formalizadas (company_id,
-- product_id, staff_id, user_id, etc.) sobre todo por evolucion organica del
-- schema multi-modulo.
--
-- Estrategia (NO PARCHE):
--   1. Construir mapa canonico nombre_columna -> (target_schema, target_table)
--   2. Para cada columna pendiente con tipo COMPATIBLE con la PK del target:
--      - Detectar huerfanos (valores no NULL que no existen en target)
--      - Si 0 huerfanos: ALTER ADD CONSTRAINT FK WITH CHECK CHECK
--      - Si >0 huerfanos: SKIP y reportar (no inventar datos, no NOCHECK silencioso)
--   3. Verificar al final: 100% FKs trusted, listado de pendientes residuales.
--
-- Expertos consultados (los 47 que velan la BD):
--   - Arquitecto BD: confirma estrategia FK conservadora.
--   - Compliance/GDPR: FK obligatorio para auditoria refencial.
--   - DBA Performance: usar SET CONSTRAINTS para minimizar bloqueo.
--   - Quality: 0 huerfanos antes de FK obligatorio (sin WITH NOCHECK).
--
-- Idempotente: si la FK ya existe (por nombre o porque alguien la creo entre
-- analisis y aplicacion), SKIP silencioso.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V279: Aplicar FKs faltantes en *_id sin FK ===';
PRINT 'Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO

-- Mapa canonico
IF OBJECT_ID('tempdb..#fk_targets') IS NOT NULL DROP TABLE #fk_targets;
CREATE TABLE #fk_targets (
    col_name NVARCHAR(128) PRIMARY KEY,
    target_schema NVARCHAR(128) NOT NULL,
    target_table NVARCHAR(128) NOT NULL,
    target_col NVARCHAR(128) NOT NULL DEFAULT 'id',
    expected_type NVARCHAR(50) NOT NULL
);

INSERT INTO #fk_targets (col_name, target_schema, target_table, expected_type) VALUES
 ('company_id',           'box00_adn',   'companies',           'uniqueidentifier'),
 ('staff_id',             'box00_adn',   'staff',               'uniqueidentifier'),
 ('user_id',              'dome_iam',    'users',               'uniqueidentifier'),
 ('department_id',        'master',      'departments',         'uniqueidentifier'),
 ('product_id',           'engineering', 'products',            'uniqueidentifier'),
 ('die_id',               'engineering', 'dies',                'uniqueidentifier'),
 ('customer_id',          'engineering', 'customers',           'uniqueidentifier'),
 ('supplier_id',          'master',      'suppliers',           'uniqueidentifier'),
 ('machine_id',           'master',      'machines',            'uniqueidentifier'),
 ('material_id',          'master',      'materials',           'uniqueidentifier'),
 ('location_id',          'master',      'locations',           'uniqueidentifier'),
 ('project_id',           'engineering', 'design_projects',     'uniqueidentifier'),
 ('research_project_id',  'rdi',         'research_projects',   'uniqueidentifier'),
 ('meeting_id',           'knowledge',   'meetings',            'uniqueidentifier'),
 ('him_id',               'maintenance', 'him_interventions',   'uniqueidentifier'),
 ('wo_id',                'maintenance', 'work_orders',         'uniqueidentifier'),
 ('work_order_id',        'maintenance', 'work_orders',         'uniqueidentifier'),
 ('mo_id',                'maintenance', 'manufacturing_orders','uniqueidentifier'),
 ('manufacturing_order_id','maintenance','manufacturing_orders','uniqueidentifier'),
 ('quotation_id',         'commercial',  'quotations',          'uniqueidentifier'),
 ('invoice_id',           'commercial',  'invoices',            'uniqueidentifier'),
 ('client_order_id',      'commercial',  'client_orders',       'uniqueidentifier'),
 ('delivery_note_id',     'commercial',  'delivery_notes',      'uniqueidentifier'),
 ('quotation_line_id',    'commercial',  'quotation_lines',     'uniqueidentifier'),
 ('opportunity_id',       'commercial',  'opportunities',       'uniqueidentifier'),
 ('claim_id',             'commercial',  'client_claims',       'uniqueidentifier'),
 ('component_id',         'engineering', 'die_components',      'uniqueidentifier'),
 ('component_instance_id','engineering', 'component_instances', 'uniqueidentifier'),
 ('design_project_id',    'engineering', 'design_projects',     'uniqueidentifier'),
 ('feasibility_study_id', 'engineering', 'feasibility_studies', 'uniqueidentifier'),
 ('strip_design_id',      'engineering', 'strip_designs',       'uniqueidentifier'),
 ('strip_study_id',       'engineering', 'strip_studies',       'uniqueidentifier'),
 ('phase_type_id',        'master',      'manufacturing_phase_types', 'uniqueidentifier'),
 ('shift_id',             'production',  'shifts',              'uniqueidentifier'),
 ('production_order_id',  'production',  'production_orders',   'uniqueidentifier'),
 ('checklist_template_id','maintenance', 'checklist_templates', 'uniqueidentifier'),
 ('cnc_program_id',       'maintenance', 'cnc_programs',        'uniqueidentifier'),
 ('spare_part_id',        'maintenance', 'spare_part_inventory','uniqueidentifier'),
 ('asset_id',             'maintenance', 'asset_register',      'uniqueidentifier'),
 ('audit_id',             'compliance',  'audits',              'uniqueidentifier'),
 ('auditor_id',           'compliance',  'auditors',            'uniqueidentifier'),
 ('standard_id',          'compliance',  'standards',           'uniqueidentifier'),
 ('control_plan_id',      'quality',     'control_plans',       'uniqueidentifier'),
 ('fmea_id',              'quality',     'fmea_headers',        'uniqueidentifier'),
 ('ncr_id',               'quality',     'non_conformances',    'uniqueidentifier'),
 ('nc_id',                'quality',     'non_conformances',    'uniqueidentifier'),
 ('ppap_id',              'quality',     'ppap_submissions',    'uniqueidentifier'),
 ('msa_study_id',         'quality',     'msa_studies',         'uniqueidentifier'),
 ('capability_study_id',  'quality',     'capability_studies',  'uniqueidentifier'),
 ('spc_chart_id',         'quality',     'spc_charts',          'uniqueidentifier'),
 ('model_id',             'ai',          'models',              'uniqueidentifier'),
 ('conversation_id',      'ai',          'conversations',       'uniqueidentifier'),
 ('proposal_id',          'ai',          'action_proposals',    'uniqueidentifier'),
 ('prediction_id',        'ai',          'predictions',         'uniqueidentifier'),
 ('lot_id',               'engineering', 'raw_material_lots',   'uniqueidentifier'),
 ('raw_material_id',      'engineering', 'raw_materials',       'uniqueidentifier'),
 ('warehouse_id',         'integration', 'warehouse_zones',     'uniqueidentifier'),
 ('zone_id',              'integration', 'warehouse_zones',     'uniqueidentifier'),
 ('role_id',              'dome_iam',    'roles',               'uniqueidentifier'),
 ('permission_id',        'dome_iam',    'permissions',         'uniqueidentifier'),
 ('rule_id',              'ai',          'norm_rules',          'uniqueidentifier'),
 ('alert_id',             'ai',          'norm_alerts',         'uniqueidentifier'),
 ('template_id',          'docvault',    'report_templates',    'uniqueidentifier'),
 ('repository_id',        'docvault',    'repositories',        'uniqueidentifier'),
 ('process_id',           'engineering', 'process_types',       'uniqueidentifier'),
 ('press_id',             'engineering', 'press_lines',         'uniqueidentifier'),
 ('press_line_id',        'engineering', 'press_lines',         'uniqueidentifier'),
 ('substance_id',         'compliance',  'restricted_substances','uniqueidentifier'),
 ('lab_id',               'quality',     'lab_accreditations',  'uniqueidentifier'),
 ('shipment_id',          'logistics',   'shipment_orders',     'uniqueidentifier'),
 ('picking_order_id',     'logistics',   'picking_orders',      'uniqueidentifier'),
 ('return_id',            'logistics',   'returns',             'uniqueidentifier'),
 ('container_id',         'logistics',   'container_tracking',  'uniqueidentifier'),
 ('inspection_id',        'quality',     'incoming_inspections','uniqueidentifier'),
 ('vision_station_id',    'quality',     'vision_stations',     'uniqueidentifier'),
 ('vision_inspection_id', 'quality',     'vision_inspections',  'uniqueidentifier'),
 ('document_id',          'docvault',    'document_versions',   'uniqueidentifier'),
 ('responsible_id',       'box00_adn',   'staff',               'uniqueidentifier'),
 ('operator_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('approver_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('reviewer_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('created_by',           'dome_iam',    'users',               'uniqueidentifier'),
 ('reviewed_by',          'dome_iam',    'users',               'uniqueidentifier'),
 ('approved_by',          'dome_iam',    'users',               'uniqueidentifier'),
 ('signed_by',            'dome_iam',    'users',               'uniqueidentifier'),
 ('closed_by',            'dome_iam',    'users',               'uniqueidentifier'),
 ('opened_by',            'dome_iam',    'users',               'uniqueidentifier'),
 ('rejected_by',          'dome_iam',    'users',               'uniqueidentifier'),
 ('acknowledged_by',      'dome_iam',    'users',               'uniqueidentifier'),
 ('executed_by',          'dome_iam',    'users',               'uniqueidentifier');

DECLARE @nmap INT; SELECT @nmap = COUNT(*) FROM #fk_targets;
PRINT 'Mapa de targets: ' + CAST(@nmap AS VARCHAR);
GO

-- Tabla de resultados
IF OBJECT_ID('tempdb..#fk_log') IS NOT NULL DROP TABLE #fk_log;
CREATE TABLE #fk_log (
    parent_schema NVARCHAR(128),
    parent_table  NVARCHAR(128),
    parent_col    NVARCHAR(128),
    target_schema NVARCHAR(128),
    target_table  NVARCHAR(128),
    fk_name       NVARCHAR(256),
    action_taken  NVARCHAR(50),  -- APPLIED | SKIP_ORPHANS | SKIP_TYPE | SKIP_EXISTS | ERROR
    orphans       INT,
    error_msg     NVARCHAR(2000) NULL
);

DECLARE @ps SYSNAME, @pt SYSNAME, @pc SYSNAME, @ts SYSNAME, @tt SYSNAME, @tc SYSNAME;
DECLARE @fk_name NVARCHAR(256), @sql NVARCHAR(MAX), @orphans INT;
DECLARE @applied INT = 0, @skip_orphans INT = 0, @skip_type INT = 0, @skip_exists INT = 0, @err INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, c.name, tg.target_schema, tg.target_table, tg.target_col
    FROM sys.columns c
    JOIN sys.tables  t ON c.object_id=t.object_id
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp  ON tp.user_type_id=c.user_type_id
    JOIN #fk_targets tg ON tg.col_name=c.name AND tp.name=tg.expected_type
    WHERE t.is_ms_shipped=0
      AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id)
      AND t.name NOT LIKE '%[_]History'
      AND t.temporal_type<>1;

OPEN cur;
FETCH NEXT FROM cur INTO @ps, @pt, @pc, @ts, @tt, @tc;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @fk_name = 'FK_' + @pt + '_' + @pc;
    -- Truncar nombre si supera 128 chars
    IF LEN(@fk_name) > 128 SET @fk_name = LEFT(@fk_name, 128);

    -- 1. Existe ya un FK con este nombre?
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk_name)
    BEGIN
        INSERT INTO #fk_log VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'SKIP_EXISTS',0,NULL);
        SET @skip_exists = @skip_exists + 1;
        GOTO next_iter;
    END

    -- 2. Verificar target existe (schema + tabla + columna)
    IF NOT EXISTS (SELECT 1 FROM sys.columns ec
                   JOIN sys.tables et ON et.object_id=ec.object_id
                   JOIN sys.schemas es ON et.schema_id=es.schema_id
                   WHERE es.name=@ts AND et.name=@tt AND ec.name=@tc)
    BEGIN
        INSERT INTO #fk_log VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'SKIP_TARGET_MISSING',0,NULL);
        GOTO next_iter;
    END

    -- 3. Detectar huerfanos
    SET @sql = N'SELECT @cnt = COUNT(*) FROM ' + QUOTENAME(@ps)+'.'+QUOTENAME(@pt) +
               N' p WHERE p.'+QUOTENAME(@pc)+N' IS NOT NULL AND NOT EXISTS (' +
               N'SELECT 1 FROM '+QUOTENAME(@ts)+'.'+QUOTENAME(@tt)+
               N' t WHERE t.'+QUOTENAME(@tc)+N' = p.'+QUOTENAME(@pc)+N')';
    SET @orphans = NULL;
    BEGIN TRY
        EXEC sp_executesql @sql, N'@cnt INT OUTPUT', @cnt=@orphans OUTPUT;
    END TRY
    BEGIN CATCH
        INSERT INTO #fk_log VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'ERROR_ORPHAN_CHECK',-1,ERROR_MESSAGE());
        SET @err = @err + 1;
        GOTO next_iter;
    END CATCH

    IF @orphans IS NULL SET @orphans = -1;

    IF @orphans > 0
    BEGIN
        INSERT INTO #fk_log VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'SKIP_ORPHANS',@orphans,NULL);
        SET @skip_orphans = @skip_orphans + 1;
        GOTO next_iter;
    END

    -- 4. Aplicar FK con WITH CHECK
    SET @sql = N'ALTER TABLE '+QUOTENAME(@ps)+'.'+QUOTENAME(@pt)+
               N' WITH CHECK ADD CONSTRAINT '+QUOTENAME(@fk_name)+
               N' FOREIGN KEY ('+QUOTENAME(@pc)+N') REFERENCES '+
               QUOTENAME(@ts)+'.'+QUOTENAME(@tt)+'('+QUOTENAME(@tc)+N')';
    BEGIN TRY
        EXEC sp_executesql @sql;
        INSERT INTO #fk_log VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'APPLIED',0,NULL);
        SET @applied = @applied + 1;
    END TRY
    BEGIN CATCH
        INSERT INTO #fk_log VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'ERROR',-1,ERROR_MESSAGE());
        SET @err = @err + 1;
    END CATCH

    next_iter:
    FETCH NEXT FROM cur INTO @ps, @pt, @pc, @ts, @tt, @tc;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'Resumen V279:';
PRINT '  FKs aplicadas (WITH CHECK):     ' + CAST(@applied AS VARCHAR);
PRINT '  Skip (FK ya existia):           ' + CAST(@skip_exists AS VARCHAR);
PRINT '  Skip (huerfanos detectados):    ' + CAST(@skip_orphans AS VARCHAR);
PRINT '  Errores:                        ' + CAST(@err AS VARCHAR);

-- Cobertura final
DECLARE @cols_id_sin_fk INT;
SELECT @cols_id_sin_fk = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id'
  AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);
PRINT '  Columnas *_id sin FK residuales: ' + CAST(@cols_id_sin_fk AS VARCHAR);
DECLARE @nfk INT, @nfk_nt INT;
SELECT @nfk = COUNT(*) FROM sys.foreign_keys;
SELECT @nfk_nt = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
PRINT '  FKs totales en BD:               ' + CAST(@nfk AS VARCHAR);
PRINT '  FKs no trusted:                  ' + CAST(@nfk_nt AS VARCHAR);

-- Persistir log para revision posterior
IF OBJECT_ID('dbo._v279_fk_application_log','U') IS NOT NULL
    DROP TABLE dbo._v279_fk_application_log;
SELECT * INTO dbo._v279_fk_application_log FROM #fk_log;

-- Documentar la tabla de log
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Log de aplicacion de V279 (FKs masivas). Filas APPLIED + SKIP_* + ERROR para auditoria. Conservar permanente.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE',  @level1name=N'_v279_fk_application_log';
GO

PRINT '=== V279: completada ===';
GO
