-- V280: Aplicar FKs residuales con targets canonicos CORREGIDOS
--
-- Hallazgo post-V279 tras analizar 89 SKIP_ORPHANS:
--   - created_by, approved_by, executed_by, closed_by, etc. -> box00_adn.staff
--     (NO dome_iam.users como asumimos en V279). El sistema usa staff IDs como
--     autor humano, users es solo cuenta IAM (auth) que apunta a staff.
--   - department_id -> box00_adn.departments (NO master.departments)
--   - shift_id -> telemetry.oee_shifts (NO production.shifts)
--   - document_id en docvault.* -> docvault.documents (tabla canonica)
--   - quotation_id en client_orders -> commercial.quotations
--   - invoice_id en financial.* -> commercial.invoices
--
-- Estrategia: re-evaluar candidatos residuales con mapa corregido.
-- Cero parches: las que sigan teniendo huerfanos quedan documentadas como
-- pendientes de limpieza de datos (no se aplica FK con NOCHECK).
--
-- Expertos consultados:
--   - DBA: aplicar WITH CHECK, registrar SKIP en log permanente.
--   - Data Steward: identificar huerfanos como deuda tecnica de seed.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V280: FKs residuales con targets corregidos ===';
PRINT 'Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO

-- Mapa CORREGIDO
IF OBJECT_ID('tempdb..#fk_targets2') IS NOT NULL DROP TABLE #fk_targets2;
CREATE TABLE #fk_targets2 (
    col_name NVARCHAR(128) PRIMARY KEY,
    target_schema NVARCHAR(128) NOT NULL,
    target_table NVARCHAR(128) NOT NULL,
    target_col NVARCHAR(128) NOT NULL DEFAULT 'id',
    expected_type NVARCHAR(50) NOT NULL
);

-- Targets corregidos
INSERT INTO #fk_targets2 (col_name, target_schema, target_table, expected_type) VALUES
 -- usuarios/staff: created_by, etc. son STAFF
 ('created_by',           'box00_adn',   'staff',               'uniqueidentifier'),
 ('updated_by',           'box00_adn',   'staff',               'uniqueidentifier'),
 ('deleted_by',           'box00_adn',   'staff',               'uniqueidentifier'),
 ('reviewed_by',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('approved_by',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('signed_by',            'box00_adn',   'staff',               'uniqueidentifier'),
 ('closed_by',            'box00_adn',   'staff',               'uniqueidentifier'),
 ('opened_by',            'box00_adn',   'staff',               'uniqueidentifier'),
 ('rejected_by',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('acknowledged_by',      'box00_adn',   'staff',               'uniqueidentifier'),
 ('reported_by',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('handed_over_by',       'box00_adn',   'staff',               'uniqueidentifier'),
 ('handed_over_to',       'box00_adn',   'staff',               'uniqueidentifier'),
 ('escalated_by',         'box00_adn',   'staff',               'uniqueidentifier'),
 ('executed_by',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('assigned_to',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('responsible_id',       'box00_adn',   'staff',               'uniqueidentifier'),
 ('operator_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('approver_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('reviewer_id',          'box00_adn',   'staff',               'uniqueidentifier'),
 ('inspector_id',         'box00_adn',   'staff',               'uniqueidentifier'),
 ('owner_id',             'box00_adn',   'staff',               'uniqueidentifier'),
 -- department_id -> box00_adn.departments (organicas)
 ('department_id',        'box00_adn',   'departments',         'uniqueidentifier'),
 -- shift_id -> telemetry.oee_shifts
 ('shift_id',             'telemetry',   'oee_shifts',          'uniqueidentifier'),
 -- document_id en docvault -> docvault.documents (si existe)
 -- doc/document_id -> docvault.document_versions seguia siendo correcto en V279, pero los datos huerfanos
 -- estan en tablas (tags, links, etc.) que apuntan a documents borrados. SKIP de momento.
 -- Quotation IDs en client_orders apuntan a quotations
 ('quotation_id',         'commercial',  'quotations',          'uniqueidentifier'),
 -- Invoice ids en financial.* -> commercial.invoices
 ('invoice_id',           'commercial',  'invoices',            'uniqueidentifier'),
 -- Auditor_id -> compliance.auditors (correcto V279)
 ('auditor_id',           'compliance',  'auditors',            'uniqueidentifier'),
 -- Supplier ids: comprobar si gap13.suppliers tiene datos
 ('supplier_id',          'master',      'suppliers',           'uniqueidentifier'),
 -- Location id
 ('location_id',          'master',      'locations',           'uniqueidentifier'),
 -- delivery_note_id
 ('delivery_note_id',     'commercial',  'delivery_notes',      'uniqueidentifier'),
 -- work_order_id
 ('work_order_id',        'maintenance', 'work_orders',         'uniqueidentifier'),
 -- project_id (engineering.design_projects)
 ('project_id',           'engineering', 'design_projects',     'uniqueidentifier'),
 -- user_id en pgo_achievements -> staff
 ('user_id',              'box00_adn',   'staff',               'uniqueidentifier');

DECLARE @nmap INT; SELECT @nmap=COUNT(*) FROM #fk_targets2;
PRINT 'Mapa V280 targets: ' + CAST(@nmap AS VARCHAR);
GO

IF OBJECT_ID('tempdb..#fk_log2') IS NOT NULL DROP TABLE #fk_log2;
CREATE TABLE #fk_log2 (
    parent_schema NVARCHAR(128),
    parent_table  NVARCHAR(128),
    parent_col    NVARCHAR(128),
    target_schema NVARCHAR(128),
    target_table  NVARCHAR(128),
    fk_name       NVARCHAR(256),
    action_taken  NVARCHAR(50),
    orphans       INT,
    error_msg     NVARCHAR(2000) NULL
);

DECLARE @ps SYSNAME, @pt SYSNAME, @pc SYSNAME, @ts SYSNAME, @tt SYSNAME, @tc SYSNAME;
DECLARE @fk_name NVARCHAR(256), @sql NVARCHAR(MAX), @orphans INT;
DECLARE @applied INT = 0, @skip_orphans INT = 0, @skip_exists INT = 0, @err INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, c.name, tg.target_schema, tg.target_table, tg.target_col
    FROM sys.columns c
    JOIN sys.tables  t ON c.object_id=t.object_id
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp  ON tp.user_type_id=c.user_type_id
    JOIN #fk_targets2 tg ON tg.col_name=c.name AND tp.name=tg.expected_type
    WHERE t.is_ms_shipped=0
      AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id)
      AND t.name NOT LIKE '%[_]History'
      AND t.temporal_type<>1;

OPEN cur;
FETCH NEXT FROM cur INTO @ps, @pt, @pc, @ts, @tt, @tc;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @fk_name = 'FK_' + @pt + '_' + @pc;
    IF LEN(@fk_name) > 128 SET @fk_name = LEFT(@fk_name, 128);

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fk_name)
    BEGIN
        INSERT INTO #fk_log2 VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'SKIP_EXISTS',0,NULL);
        SET @skip_exists = @skip_exists + 1;
        GOTO next_iter;
    END

    IF NOT EXISTS (SELECT 1 FROM sys.columns ec
                   JOIN sys.tables et ON et.object_id=ec.object_id
                   JOIN sys.schemas es ON et.schema_id=es.schema_id
                   WHERE es.name=@ts AND et.name=@tt AND ec.name=@tc)
    BEGIN
        INSERT INTO #fk_log2 VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'SKIP_TARGET_MISSING',0,NULL);
        GOTO next_iter;
    END

    SET @sql = N'SELECT @cnt = COUNT(*) FROM ' + QUOTENAME(@ps)+'.'+QUOTENAME(@pt) +
               N' p WHERE p.'+QUOTENAME(@pc)+N' IS NOT NULL AND NOT EXISTS (' +
               N'SELECT 1 FROM '+QUOTENAME(@ts)+'.'+QUOTENAME(@tt)+
               N' t WHERE t.'+QUOTENAME(@tc)+N' = p.'+QUOTENAME(@pc)+N')';
    SET @orphans = NULL;
    BEGIN TRY
        EXEC sp_executesql @sql, N'@cnt INT OUTPUT', @cnt=@orphans OUTPUT;
    END TRY
    BEGIN CATCH
        INSERT INTO #fk_log2 VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'ERROR_ORPHAN_CHECK',-1,ERROR_MESSAGE());
        SET @err = @err + 1;
        GOTO next_iter;
    END CATCH

    IF @orphans IS NULL SET @orphans = -1;

    IF @orphans > 0
    BEGIN
        INSERT INTO #fk_log2 VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'SKIP_ORPHANS',@orphans,NULL);
        SET @skip_orphans = @skip_orphans + 1;
        GOTO next_iter;
    END

    SET @sql = N'ALTER TABLE '+QUOTENAME(@ps)+'.'+QUOTENAME(@pt)+
               N' WITH CHECK ADD CONSTRAINT '+QUOTENAME(@fk_name)+
               N' FOREIGN KEY ('+QUOTENAME(@pc)+N') REFERENCES '+
               QUOTENAME(@ts)+'.'+QUOTENAME(@tt)+'('+QUOTENAME(@tc)+N')';
    BEGIN TRY
        EXEC sp_executesql @sql;
        INSERT INTO #fk_log2 VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'APPLIED',0,NULL);
        SET @applied = @applied + 1;
    END TRY
    BEGIN CATCH
        INSERT INTO #fk_log2 VALUES (@ps,@pt,@pc,@ts,@tt,@fk_name,'ERROR',-1,ERROR_MESSAGE());
        SET @err = @err + 1;
    END CATCH

    next_iter:
    FETCH NEXT FROM cur INTO @ps, @pt, @pc, @ts, @tt, @tc;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'Resumen V280:';
PRINT '  FKs aplicadas:           ' + CAST(@applied AS VARCHAR);
PRINT '  Skip exists:             ' + CAST(@skip_exists AS VARCHAR);
PRINT '  Skip huerfanos:          ' + CAST(@skip_orphans AS VARCHAR);
PRINT '  Errores:                 ' + CAST(@err AS VARCHAR);

DECLARE @residual INT;
SELECT @residual = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id'
  AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);
PRINT '  *_id sin FK residuales:  ' + CAST(@residual AS VARCHAR);

DECLARE @nfk INT, @nfk_nt INT;
SELECT @nfk = COUNT(*) FROM sys.foreign_keys;
SELECT @nfk_nt = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
PRINT '  FKs totales:             ' + CAST(@nfk AS VARCHAR);
PRINT '  FKs no trusted:          ' + CAST(@nfk_nt AS VARCHAR);

IF OBJECT_ID('dbo._v280_fk_application_log','U') IS NOT NULL DROP TABLE dbo._v280_fk_application_log;
SELECT * INTO dbo._v280_fk_application_log FROM #fk_log2;

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Log de aplicacion V280 (FKs con targets corregidos: staff vs users, box00_adn.departments, telemetry.oee_shifts).',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE',  @level1name=N'_v280_fk_application_log';
GO

PRINT '=== V280: completada ===';
GO
