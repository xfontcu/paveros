-- =============================================================================
-- V450d — Cleanup final fails resolubles rápido
-- F1: docs MS_Description en 3 tablas + cols de V443/V444/V445
-- F2: fix INV-AUDIT-ANOM query (devolvía 2 columnas, debe devolver 1)
-- F3: añadir RLS BLOCK a 3 tablas ai.* sin cobertura completa
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;

DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V450d START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT '════════════════════════════════════════════════════════════';

-- F1 — MS_Description en 3 tablas IA nuevas
DECLARE @docs TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME NULL, descripcion NVARCHAR(2000));
INSERT @docs VALUES
('ai','audit_anomalies',NULL,N'Detector anomalías audit_ledger (V443). 5 tipos: login_off_hours, mass_delete, privilege_escalation, high_velocity, suspicious_table. HITL para Director review.'),
('ai','zero_typing_violations',NULL,N'Violaciones zero-typing constitucional (V444). Free-text en columnas que deberían FK a master. 70 violations en primer scan (50 critical).'),
('ai','gdpr_purge_proposals',NULL,N'Cola HITL GDPR purge (V445). 3 acciones: anonymize/soft_delete/hard_delete. Sample preview para Director.');

DECLARE @schema SYSNAME, @table SYSNAME, @desc NVARCHAR(2000);
DECLARE @add INT = 0;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, descripcion FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @schema, @table, @desc;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        DECLARE @oid INT = OBJECT_ID(QUOTENAME(@schema)+'.'+QUOTENAME(@table));
        IF @oid IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=@oid AND minor_id=0 AND name='MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=@desc,
                @level0type=N'SCHEMA', @level0name=@schema,
                @level1type=N'TABLE', @level1name=@table;
            SET @add += 1;
        END
    END TRY
    BEGIN CATCH SET @errcount += 1; SET @log += N'F1 '+@schema+'.'+@table+': '+ERROR_MESSAGE()+NCHAR(10); END CATCH;
    FETCH NEXT FROM c INTO @schema, @table, @desc;
END
CLOSE c; DEALLOCATE c;
PRINT '  [F1] ' + CAST(@add AS VARCHAR) + ' MS_Description tablas añadidas';

-- F2 — Fix INV-AUDIT-ANOM query (devolvía 2 columnas)
BEGIN TRY
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT COUNT(*) AS violations FROM ai.audit_anomalies WHERE severity = ''critical'' AND verdict = ''pending'' AND detected_at < DATEADD(HOUR, -24, SYSUTCDATETIME())',
           description = description + N' | V450d: fix query devolvía 2 columnas (status+violations). Ahora solo INT.'
     WHERE code = 'INV-AUDIT-ANOM';
    PRINT '  [F2] INV-AUDIT-ANOM query arreglada (devuelve solo violations INT)';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F2: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- F3 — RLS BLOCK predicates en ai.audit_anomalies y ai.zero_typing_violations
-- (verifica primero si tienen FILTER; si sí, añadir BLOCK; si no, crear policy completa)
DECLARE @ai_rls TABLE (schema_name SYSNAME, table_name SYSNAME);
INSERT @ai_rls VALUES ('ai','audit_anomalies'), ('ai','zero_typing_violations'), ('ai','gdpr_purge_proposals');

DECLARE @s SYSNAME, @t SYSNAME, @sql NVARCHAR(MAX);
DECLARE c3 CURSOR LOCAL FAST_FORWARD FOR SELECT schema_name, table_name FROM @ai_rls;
OPEN c3; FETCH NEXT FROM c3 INTO @s, @t;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        DECLARE @tid INT = OBJECT_ID(QUOTENAME(@s)+'.'+QUOTENAME(@t));
        IF @tid IS NOT NULL AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=@tid AND name='company_id')
        BEGIN
            DECLARE @policy_name SYSNAME = 'sp_rls_'+@s+'_'+@t;
            -- Si no existe policy con FILTER, crear completa
            IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = @policy_name)
            BEGIN
                SET @sql = N'CREATE SECURITY POLICY dbo.['+@policy_name+'] '
                         + 'ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'], '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] AFTER INSERT, '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] AFTER UPDATE, '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] BEFORE UPDATE, '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] BEFORE DELETE '
                         + 'WITH (STATE = ON, SCHEMABINDING = ON);';
                EXEC sp_executesql @sql;
                PRINT '  [F3] '+@s+'.'+@t+' policy creada (FILTER + 4 BLOCK)';
            END
            -- Si existe FILTER pero falta BLOCK, ADD
            ELSE IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=@tid AND sp.predicate_type=1)
            BEGIN
                SET @sql = N'ALTER SECURITY POLICY dbo.['+@policy_name+'] '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] AFTER INSERT, '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] AFTER UPDATE, '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] BEFORE UPDATE, '
                         + 'ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ['+@s+'].['+@t+'] BEFORE DELETE;';
                EXEC sp_executesql @sql;
                PRINT '  [F3] '+@s+'.'+@t+' 4 BLOCK predicates añadidos';
            END
            ELSE PRINT '  [F3] '+@s+'.'+@t+' ya cubierta';
        END
    END TRY
    BEGIN CATCH SET @errcount += 1; SET @log += N'F3 '+@s+'.'+@t+': '+ERROR_MESSAGE()+NCHAR(10); END CATCH;
    FETCH NEXT FROM c3 INTO @s, @t;
END
CLOSE c3; DEALLOCATE c3;

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '450d')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('450d', 'V450d_final_cleanup.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount=0 THEN 1 ELSE 0 END, NULLIF(@log,''));
ELSE
    UPDATE dbo.migration_history SET success = CASE WHEN @errcount=0 THEN 1 ELSE 0 END,
        error_message = NULLIF(@log,''), modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
    WHERE version = '450d';

PRINT '════════════════════════════════════════════════════════════';
SELECT 'V450d_RESULT' AS k, @errcount AS errors,
       CASE WHEN @errcount=0 THEN 'PASS' ELSE 'PARTIAL' END AS verdict;
GO
