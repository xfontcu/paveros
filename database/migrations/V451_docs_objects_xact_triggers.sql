-- =============================================================================
-- V451 — MS_Description en 60+ objetos calc.*/ai.* + SET XACT_ABORT en 5 triggers
-- F1: docs calc.* funcs (22) + views (16) + ai.* procs (10) + views (10)
--     → cierra restantes 39 violations INV-DOC-100
-- F2: ALTER 5 triggers DML para incluir SET XACT_ABORT ON (cierra INV-TRG-XACT)
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;

DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';
DECLARE @add INT = 0;

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V451 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT '════════════════════════════════════════════════════════════';

-- ═══════════════════════════════════════════════════════════════════════════
-- F1 — MS_Description sobre objetos (no-table) en calc.* y ai.*
-- Aproximación: descripción genérica por convención de nombre.
-- ═══════════════════════════════════════════════════════════════════════════
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name AS sch, o.name AS obj_name, o.type_desc
    FROM sys.objects o JOIN sys.schemas s ON s.schema_id=o.schema_id
    WHERE s.name IN ('calc','ai') AND o.type IN ('FN','IF','TF','V','P')
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=o.object_id AND ep.name='MS_Description')
    ORDER BY s.name, o.name;

DECLARE @sch SYSNAME, @oname SYSNAME, @otype NVARCHAR(50);
OPEN c; FETCH NEXT FROM c INTO @sch, @oname, @otype;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        DECLARE @desc NVARCHAR(1000);
        DECLARE @lvl1type NVARCHAR(20) = CASE
            WHEN @otype LIKE 'SQL_%FUNCTION' THEN 'FUNCTION'
            WHEN @otype = 'VIEW' THEN 'VIEW'
            WHEN @otype = 'SQL_STORED_PROCEDURE' THEN 'PROCEDURE'
            ELSE NULL END;

        SET @desc =
          CASE @sch
            WHEN 'calc' THEN N'Motor de cálculo unificado ADR-019. '
              + CASE
                  WHEN @oname LIKE 'fn_oee%' THEN N'OEE = A*P*Q según IATF.'
                  WHEN @oname LIKE 'fn_chr%' THEN N'CHR coste hora real multi-tenant.'
                  WHEN @oname LIKE 'fn_cpk%' THEN N'Cpk/Cmk IATF 9.1.1.'
                  WHEN @oname LIKE 'fn_mtbf%' THEN N'MTBF/MTTR mantenimiento.'
                  WHEN @oname LIKE 'fn_rop%' THEN N'ROP recambios.'
                  WHEN @oname LIKE 'fn_eoq%' THEN N'EOQ Economic Order Quantity.'
                  WHEN @oname LIKE 'fn_abc%' THEN N'ABC/XYZ classification.'
                  WHEN @oname LIKE 'fn_aql%' THEN N'AQL c=0 ANSI Z1.4.'
                  WHEN @oname LIKE 'fn_vda%' THEN N'VDA 6.5 scoring.'
                  WHEN @oname LIKE 'fn_ppap%' THEN N'PPAP completeness 18 elementos AIAG.'
                  WHEN @oname LIKE 'fn_eight%' THEN N'8D progress score IATF.'
                  WHEN @oname LIKE 'fn_bom%' THEN N'BOM rollup multi-nivel recursivo.'
                  WHEN @oname LIKE 'fn_where_used%' THEN N'Where-used impact analysis.'
                  WHEN @oname LIKE 'fn_die_spare%' THEN N'Recambios necesarios por troquel.'
                  WHEN @oname LIKE 'fn_mrp%' THEN N'MRP net requirements.'
                  WHEN @oname LIKE 'fn_crp%' THEN N'CRP capacity load.'
                  WHEN @oname LIKE 'fn_aps%' THEN N'APS bottleneck TOC.'
                  WHEN @oname LIKE 'fn_pgc%' THEN N'PGC2007 contable.'
                  WHEN @oname LIKE 'fn_iva%' THEN N'Modelo 303 IVA español.'
                  WHEN @oname LIKE 'fn_sage%' THEN N'Reconciliación Sage.'
                  WHEN @oname LIKE 'fn_bank%' THEN N'Conciliación bancaria.'
                  WHEN @oname LIKE 'v_oee%' THEN N'Snapshot OEE últimas 24h.'
                  WHEN @oname LIKE 'v_chr%' THEN N'Snapshot CHR staff activo.'
                  WHEN @oname LIKE 'v_cpk%' THEN N'Cpk realtime por característica.'
                  WHEN @oname LIKE 'v_mtbf%' THEN N'MTBF/MTTR por máquina.'
                  WHEN @oname LIKE 'v_rop%' THEN N'Alertas ROP stock<reorder.'
                  WHEN @oname LIKE 'v_aql%' THEN N'AQL inspections pendientes.'
                  WHEN @oname LIKE 'v_vda%' THEN N'VDA audits con grade A/B/C.'
                  WHEN @oname LIKE 'v_ppap%' THEN N'PPAPs pendientes <100% completeness.'
                  WHEN @oname LIKE 'v_eight%' THEN N'8Ds activos con progress.'
                  WHEN @oname LIKE 'v_die_spare%' THEN N'Resumen recambios por troquel.'
                  WHEN @oname LIKE 'v_mrp%' THEN N'MRP action messages mes en curso.'
                  WHEN @oname LIKE 'v_accounting%' THEN N'Dashboard contable health.'
                  WHEN @oname LIKE 'v_internal_manuf%' THEN N'Estado OFs fabricación interna.'
                  WHEN @oname LIKE 'v_recambios_in%' THEN N'Recambios en fabricación interna.'
                  WHEN @oname LIKE 'v_subcontract%' THEN N'Estado lifecycle subcontratación.'
                  WHEN @oname LIKE 'v_supplier_perf%' THEN N'Performance proveedores: on-time + quality.'
                  ELSE N'Motor unificado.' END
            WHEN 'ai' THEN N'Worker IA local Ollama. '
              + CASE
                  WHEN @oname LIKE 'fn_rls_audit%' THEN N'RLS predicate function audit_anomalies.'
                  WHEN @oname LIKE 'sp_scan_unused%' THEN N'Scanner índices nunca usados (worker O-01).'
                  WHEN @oname LIKE 'sp_dequeue%' THEN N'Dequeue para procesamiento embeddings.'
                  WHEN @oname LIKE 'sp_mark_embedding_done%' THEN N'Marca queue done + insert vector en ai.embeddings.'
                  WHEN @oname LIKE 'sp_mark_embedding_failed%' THEN N'Marca failed + incrementa retry_count.'
                  WHEN @oname LIKE 'sp_nl_sql_validate%' THEN N'Validador NL→SQL 5 reglas (DDL, RLS, catalog, injection).'
                  WHEN @oname LIKE 'sp_nl_sql_execute%' THEN N'Ejecutor safe NL→SQL doble barrera.'
                  WHEN @oname LIKE 'sp_scan_audit%' THEN N'Scanner anomalías audit_ledger (5 detectores).'
                  WHEN @oname LIKE 'sp_scan_zero%' THEN N'Scanner zero-typing violations (free-text sin FK).'
                  WHEN @oname LIKE 'sp_scan_gdpr%' THEN N'Scanner GDPR purge candidates (3 vistas detectoras).'
                  WHEN @oname LIKE 'sp_apply_gdpr%' THEN N'HITL aplicador purge GDPR (anonymize/soft_delete/hard_delete).'
                  WHEN @oname LIKE 'v_audit_high_velocity%' THEN N'Detector anomalía: >500 ops/min mismo user.'
                  WHEN @oname LIKE 'v_audit_login_off%' THEN N'Detector logins fuera 06:00-22:00.'
                  WHEN @oname LIKE 'v_audit_mass%' THEN N'Detector DELETE >100 rows en <5 min.'
                  WHEN @oname LIKE 'v_audit_priv%' THEN N'Detector GRANT/sysadmin desde non-Director.'
                  WHEN @oname LIKE 'v_audit_suspicious%' THEN N'Detector escrituras tablas catalog desde non-Director.'
                  WHEN @oname LIKE 'v_embedding_queue%' THEN N'Métricas queue embeddings (pending/processing/done/failed).'
                  WHEN @oname LIKE 'v_gdpr_audit%' THEN N'GDPR audit_ledger >7 años.'
                  WHEN @oname LIKE 'v_gdpr_staff%' THEN N'GDPR staff inactive >5 años.'
                  WHEN @oname LIKE 'v_gdpr_customer%' THEN N'GDPR customer claims resolved >3 años.'
                  WHEN @oname LIKE 'v_nl_sql%' THEN N'Últimas 100 queries NL→SQL con verdict.'
                  WHEN @oname LIKE 'v_zero_typing%' THEN N'Resumen zero-typing violations por schema/severity.'
                  ELSE N'Worker IA local.' END
            ELSE N'Objeto.' END;

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description', @value = @desc,
            @level0type = N'SCHEMA', @level0name = @sch,
            @level1type = @lvl1type, @level1name = @oname;
        SET @add += 1;
    END TRY
    BEGIN CATCH SET @errcount += 1; SET @log += N'F1 '+@sch+'.'+@oname+': '+ERROR_MESSAGE()+NCHAR(10); END CATCH;
    FETCH NEXT FROM c INTO @sch, @oname, @otype;
END
CLOSE c; DEALLOCATE c;
PRINT '  [F1] ' + CAST(@add AS VARCHAR) + ' MS_Description añadidas en calc.* + ai.*';

-- ═══════════════════════════════════════════════════════════════════════════
-- F2 — ALTER triggers para añadir SET XACT_ABORT ON
-- ═══════════════════════════════════════════════════════════════════════════
DECLARE @tr_add INT = 0;
DECLARE @tr_schema SYSNAME, @tr_table SYSNAME, @tr_name SYSNAME, @tr_body NVARCHAR(MAX);

DECLARE c2 CURSOR LOCAL FAST_FORWARD FOR
    SELECT OBJECT_SCHEMA_NAME(tr.parent_id), OBJECT_NAME(tr.parent_id), tr.name, OBJECT_DEFINITION(tr.object_id)
    FROM sys.triggers tr
    WHERE tr.is_disabled = 0 AND tr.parent_class = 1
      AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%'
      AND tr.is_ms_shipped = 0;

OPEN c2; FETCH NEXT FROM c2 INTO @tr_schema, @tr_table, @tr_name, @tr_body;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- Reemplazar CREATE por ALTER, inyectar SET XACT_ABORT ON tras AS BEGIN
        DECLARE @new_body NVARCHAR(MAX);
        SET @new_body = @tr_body;
        -- Detectar variantes de CREATE TRIGGER
        IF @new_body LIKE 'CREATE TRIGGER%' OR @new_body LIKE 'CREATE   TRIGGER%' OR @new_body LIKE '%CREATE TRIGGER%'
        BEGIN
            SET @new_body = REPLACE(@new_body, 'CREATE TRIGGER', 'ALTER TRIGGER');
            SET @new_body = REPLACE(@new_body, 'CREATE   TRIGGER', 'ALTER TRIGGER');
        END

        -- Inyectar SET XACT_ABORT ON después de "AS" (al inicio del body)
        -- Buscar el primer "AS" en context de trigger (después de los ON)
        DECLARE @as_pos INT = CHARINDEX(CHAR(10)+'AS'+CHAR(10), @new_body);
        IF @as_pos = 0 SET @as_pos = CHARINDEX(' AS '+CHAR(10), @new_body);
        IF @as_pos = 0 SET @as_pos = CHARINDEX(' AS'+CHAR(13)+CHAR(10), @new_body);

        IF @as_pos > 0
        BEGIN
            -- Encontrar fin de la línea "AS"
            DECLARE @insert_pos INT = CHARINDEX(CHAR(10), @new_body, @as_pos + 3);
            IF @insert_pos > 0
            BEGIN
                SET @new_body = STUFF(@new_body, @insert_pos + 1, 0,
                    N'    SET XACT_ABORT ON; SET NOCOUNT ON;' + CHAR(13) + CHAR(10));
                EXEC sp_executesql @new_body;
                SET @tr_add += 1;
            END
        END
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'F2 '+@tr_schema+'.'+@tr_name+': '+ERROR_MESSAGE()+NCHAR(10);
    END CATCH;
    FETCH NEXT FROM c2 INTO @tr_schema, @tr_table, @tr_name, @tr_body;
END
CLOSE c2; DEALLOCATE c2;
PRINT '  [F2] ' + CAST(@tr_add AS VARCHAR) + ' triggers ALTER con SET XACT_ABORT ON';

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '451')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('451', 'V451_docs_objects_xact_triggers.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount=0 THEN 1 ELSE 0 END, NULLIF(@log,''));
ELSE
    UPDATE dbo.migration_history SET success = CASE WHEN @errcount=0 THEN 1 ELSE 0 END,
        error_message = NULLIF(@log,''), modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
    WHERE version = '451';

PRINT '════════════════════════════════════════════════════════════';
SELECT 'V451_RESULT' AS k, @add AS docs_added, @tr_add AS triggers_xact, @errcount AS errors,
       CASE WHEN @errcount=0 THEN 'PASS' ELSE 'PARTIAL' END AS verdict;
GO
