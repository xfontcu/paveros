-- ============================================================================
-- V528 DRY-RUN — Valida sintaxis y efectos sin persistir
-- BEGIN TRAN externa + ROLLBACK final. El COMMIT interno del script
-- queda anidado (TRANCOUNT decrementa pero no persiste hasta el outer ROLLBACK).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '🔬 INICIO DRY-RUN V528 — wrapper outer BEGIN TRAN';
PRINT '';

BEGIN TRAN dry_run_outer;

DECLARE @doc100_before INT, @rls_before INT, @trg_before INT;
SELECT @doc100_before = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description') AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
                       + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0 AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
SELECT @rls_before = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id WHERE c.name='company_id' AND t.is_ms_shipped=0 AND t.temporal_type<>1 AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1);
SELECT @trg_before = COUNT(*) FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id WHERE tr.is_disabled=0 AND tr.parent_class=1 AND sm.uses_quoted_identifier=1 AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';

PRINT '   BEFORE: DOC-100=' + CAST(@doc100_before AS varchar) + ' | RLS-BLOCK-COV=' + CAST(@rls_before AS varchar) + ' | TRG-XACT=' + CAST(@trg_before AS varchar);
PRINT '';

-- Ejecutar V528 (cuya BEGIN TRAN será anidada y COMMIT no persistirá hasta outer)
:r F:\PaverOS\database\migrations\V528_close_3_regressions_doc100_rlsblock_trgxact.sql

PRINT '';
PRINT '🔬 POST-EJECUCIÓN V528 (aún dentro de outer TRAN)';
PRINT '   TRANCOUNT actual: ' + CAST(@@TRANCOUNT AS varchar);

DECLARE @doc100_after INT, @rls_after INT, @trg_after INT;
SELECT @doc100_after = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description') AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
                      + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0 AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
SELECT @rls_after = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id WHERE c.name='company_id' AND t.is_ms_shipped=0 AND t.temporal_type<>1 AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1);
SELECT @trg_after = COUNT(*) FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id WHERE tr.is_disabled=0 AND tr.parent_class=1 AND sm.uses_quoted_identifier=1 AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';

PRINT '   AFTER:  DOC-100=' + CAST(@doc100_after AS varchar) + ' | RLS-BLOCK-COV=' + CAST(@rls_after AS varchar) + ' | TRG-XACT=' + CAST(@trg_after AS varchar);
PRINT '   DELTA:  DOC-100=' + CAST(@doc100_after - @doc100_before AS varchar) + ' | RLS=' + CAST(@rls_after - @rls_before AS varchar) + ' | TRG=' + CAST(@trg_after - @trg_before AS varchar);
PRINT '';

-- Rollback de TODO (incluyendo el COMMIT interno del script V528)
ROLLBACK TRAN dry_run_outer;
PRINT '🔬 ROLLBACK ejecutado — cero cambios persistidos.';
PRINT '   TRANCOUNT final: ' + CAST(@@TRANCOUNT AS varchar);

-- Validación post-rollback: contadores deben volver a BEFORE
DECLARE @doc100_check INT, @rls_check INT, @trg_check INT;
SELECT @doc100_check = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description') AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
                      + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0 AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
SELECT @rls_check = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id WHERE c.name='company_id' AND t.is_ms_shipped=0 AND t.temporal_type<>1 AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1);
SELECT @trg_check = COUNT(*) FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id WHERE tr.is_disabled=0 AND tr.parent_class=1 AND sm.uses_quoted_identifier=1 AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';
PRINT '   POST-ROLLBACK: DOC-100=' + CAST(@doc100_check AS varchar) + ' | RLS=' + CAST(@rls_check AS varchar) + ' | TRG=' + CAST(@trg_check AS varchar);
PRINT '';

IF @doc100_check = @doc100_before AND @rls_check = @rls_before AND @trg_check = @trg_before
    PRINT '✅ DRY-RUN OK — contadores restaurados al estado inicial, V528 listo para aplicación real';
ELSE
    PRINT '⚠️ DRY-RUN ATENCIÓN — contadores difieren tras rollback. Investigar antes de aplicar real.';
