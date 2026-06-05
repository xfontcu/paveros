-- V286: Mapa final massivo FKs residuales
--
-- Tras V279-V281, V285: quedan 432 cols *_id no triviales sin FK. Mapeo final
-- con todos los nombres detectados en la BD real.
--
-- Filosofia (NO PARCHE):
--   - Solo aplicar FK donde tipo coincide Y 0 huerfanos.
--   - Las columnas polimorficas (entity_id, etc.) NO se procesan aqui.
--   - Self-references (parent_id, child_id) tampoco aqui.
--   - Targets multi-schema: priorizar schema con datos reales (verificado SSMS).

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V286: FKs masivas final ===';
GO

IF OBJECT_ID('tempdb..#fkmap6') IS NOT NULL DROP TABLE #fkmap6;
CREATE TABLE #fkmap6 (col_name NVARCHAR(128) PRIMARY KEY, ts NVARCHAR(128), tt NVARCHAR(128), tp NVARCHAR(50));
INSERT INTO #fkmap6 VALUES
 -- IDs muy frecuentes detectados en residual
 ('document_chain_id', 'quality',    'document_chain',                'uniqueidentifier'),
 ('scope_id',          'dome_core',  'cupula_scopes',                'uniqueidentifier'),
 ('cupula_scope_id',   'dome_core',  'cupula_scopes',                'uniqueidentifier'),
 ('source_scope_id',   'dome_core',  'cupula_scopes',                'uniqueidentifier'),
 ('target_scope_id',   'dome_core',  'cupula_scopes',                'uniqueidentifier'),
 ('eight_d_id',        'quality',    'eight_d_workflow',             'uniqueidentifier'),
 ('of_id',             'maintenance','manufacturing_orders',         'uniqueidentifier'),
 ('source_wo_id',      'maintenance','work_orders',                  'uniqueidentifier'),
 ('related_wo_id',     'maintenance','work_orders',                  'uniqueidentifier'),
 ('current_wo_id',     'maintenance','work_orders',                  'uniqueidentifier'),
 ('equipment_id',      'maintenance','asset_register',               'uniqueidentifier'),
 ('rate_factor_id',    'costing',    'machining_rate_factors',       'uniqueidentifier'),
 ('related_quote_id',  'commercial', 'quotations',                   'uniqueidentifier'),
 ('process_type_id',   'engineering','process_types',                'uniqueidentifier'),
 ('production_run_id', 'production', 'production_runs',              'uniqueidentifier'),
 ('quality_certificate_id', 'quality','certificates',                'uniqueidentifier'),
 ('related_session_id','production', 'operator_machine_sessions',    'uniqueidentifier'),
 ('workflow_instance_id','nexus',    'workflow_instances',           'uniqueidentifier'),
 ('modification_id',   'engineering','die_modifications',            'uniqueidentifier'),
 ('spare_id',          'maintenance','spare_part_inventory',         'uniqueidentifier'),
 ('die_component_id',  'engineering','die_components',               'uniqueidentifier'),
 ('die_item_id',       'engineering','die_components',               'uniqueidentifier'),
 ('die_in_id',         'engineering','dies',                         'uniqueidentifier'),
 ('die_out_id',        'engineering','dies',                         'uniqueidentifier'),
 ('designer_id',       'box00_adn',  'staff',                        'uniqueidentifier'),
 ('default_supplier_id','master',    'suppliers',                    'uniqueidentifier'),
 ('component_a_id',    'engineering','die_components',               'uniqueidentifier'),
 ('component_b_id',    'engineering','die_components',               'uniqueidentifier'),
 ('component_type_id', 'engineering','die_components',               'uniqueidentifier'),
 ('default_role_id',   'dome_iam',   'roles',                        'uniqueidentifier'),
 ('credential_id',     'dome_iam',   'biometric_credentials',        'uniqueidentifier'),
 ('current_product_id','engineering','products',                     'uniqueidentifier'),
 ('current_subcontract_id', 'procurement','subcontract_orders',     'uniqueidentifier'),
 ('customer_contact_id', 'commercial','customer_contacts',           'uniqueidentifier'),
 ('digital_twin_id',   'engineering','component_instances',          'uniqueidentifier'),
 ('assessor_id',       'box00_adn',  'staff',                        'uniqueidentifier'),
 ('author_id',         'box00_adn',  'staff',                        'uniqueidentifier'),
 ('from_company_id',   'box00_adn',  'companies',                    'uniqueidentifier'),
 ('to_company_id',     'box00_adn',  'companies',                    'uniqueidentifier'),
 -- mas IDs canonicas
 ('challenge_id',      'auth',       'webauthn_challenges',          'uniqueidentifier'),
 ('biometric_id',      'box00_adn',  'staff_biometrics',             'uniqueidentifier'),
 ('badge_id',          'rrhh',       'reputation_badges',            'uniqueidentifier'),
 ('coil_id',           'supply',     'coil_fractions',               'uniqueidentifier'),
 ('email_id',          'integration','email_index',                  'uniqueidentifier'),
 ('press_id',          'engineering','press_lines',                  'uniqueidentifier'),
 ('strip_id',          'engineering','strip_designs',                'uniqueidentifier'),
 ('quote_id',          'commercial', 'quotations',                   'uniqueidentifier'),
 ('phase_id',          'master',     'manufacturing_phase_types',    'uniqueidentifier'),
 ('container_lot_id',  'engineering','raw_material_lots',            'uniqueidentifier'),
 ('material_lot_id',   'engineering','raw_material_lots',            'uniqueidentifier'),
 ('manufacturing_template_id', 'engineering','manufacturing_templates','uniqueidentifier'),
 ('machining_template_id','engineering','machining_templates',       'uniqueidentifier');

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @ts2 SYSNAME, @tt2 SYSNAME;
DECLARE @fk SYSNAME, @sql NVARCHAR(MAX), @orph INT;
DECLARE @applied INT=0, @skip INT=0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
 SELECT s.name, t.name, c.name, m.ts, m.tt
 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
 JOIN sys.types tp ON tp.user_type_id=c.user_type_id
 JOIN #fkmap6 m ON m.col_name=c.name AND tp.name=m.tp
 WHERE t.is_ms_shipped=0 AND t.temporal_type<>1 AND t.name NOT LIKE '%[_]History'
   AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col, @ts2, @tt2;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @fk='FK_'+@tbl+'_'+@col;
    IF LEN(@fk)>128 SET @fk=LEFT(@fk,128);
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk) BEGIN SET @skip=@skip+1; GOTO nxt; END
    IF NOT EXISTS (SELECT 1 FROM sys.tables tt JOIN sys.schemas ss ON tt.schema_id=ss.schema_id WHERE ss.name=@ts2 AND tt.name=@tt2) GOTO nxt;

    SET @sql=N'SELECT @c=COUNT(*) FROM '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+N' p WHERE p.'+QUOTENAME(@col)+
             N' IS NOT NULL AND NOT EXISTS (SELECT 1 FROM '+QUOTENAME(@ts2)+'.'+QUOTENAME(@tt2)+N' t WHERE t.id=p.'+QUOTENAME(@col)+N')';
    SET @orph=NULL;
    BEGIN TRY EXEC sp_executesql @sql,N'@c INT OUTPUT',@c=@orph OUTPUT; END TRY BEGIN CATCH SET @orph=-1; END CATCH
    IF @orph IS NULL OR @orph<>0 GOTO nxt;

    SET @sql=N'ALTER TABLE '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+N' WITH CHECK ADD CONSTRAINT '+QUOTENAME(@fk)+
             N' FOREIGN KEY ('+QUOTENAME(@col)+N') REFERENCES '+QUOTENAME(@ts2)+'.'+QUOTENAME(@tt2)+N'(id)';
    BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1; END TRY BEGIN CATCH END CATCH
    nxt: FETCH NEXT FROM cur INTO @sch, @tbl, @col, @ts2, @tt2;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V286 FKs aplicadas: ' + CAST(@applied AS VARCHAR);
PRINT 'V286 skip exists: ' + CAST(@skip AS VARCHAR);

DECLARE @r INT, @nf INT, @nfnt INT;
SELECT @r=COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id' AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);
SELECT @nf=COUNT(*) FROM sys.foreign_keys;
SELECT @nfnt=COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
PRINT 'Residuales: ' + CAST(@r AS VARCHAR) + ', FKs total: ' + CAST(@nf AS VARCHAR) + ', no_trust: ' + CAST(@nfnt AS VARCHAR);
GO
