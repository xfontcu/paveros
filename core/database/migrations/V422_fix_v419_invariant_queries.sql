-- =============================================================================
-- V422 — Fix verification_query de 4 invariantes INV-AI-* creados por V419
-- =============================================================================
-- Causa raíz: V419 Sonnet creó invariantes con verification_query que devuelven
-- STRING ('PASS'/'FAIL...') en lugar de INT violations count.
-- sp_check_all_invariants intenta CAST a INT y falla → 'PASS' no es int.
-- Cero parches: corregimos las queries para que devuelvan INT violations.
--
-- Convención business_invariants: query devuelve scalar INT >= 0
--   0  → invariante cumple
--   >0 → número de violaciones
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start datetime2 = SYSUTCDATETIME();
DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V422 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT '════════════════════════════════════════════════════════════';

-- ─── 1. INV-AI-EMB-EXIST ────────────────────────────────────────────────────
BEGIN TRY
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT CASE WHEN OBJECT_ID(''ai.embeddings'') IS NOT NULL THEN 0 ELSE 1 END AS violations'
     WHERE code = 'INV-AI-EMB-EXIST';
    PRINT '  [~] INV-AI-EMB-EXIST verification_query corregida';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AI-EMB-EXIST: ' + ERROR_MESSAGE() + NCHAR(10);
END CATCH;

-- ─── 2. INV-AI-IDXDROP ──────────────────────────────────────────────────────
BEGIN TRY
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT CASE WHEN OBJECT_ID(''ai.index_drop_proposals'') IS NOT NULL THEN 0 ELSE 1 END AS violations'
     WHERE code = 'INV-AI-IDXDROP';
    PRINT '  [~] INV-AI-IDXDROP verification_query corregida';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AI-IDXDROP: ' + ERROR_MESSAGE() + NCHAR(10);
END CATCH;

-- ─── 3. INV-AI-MODELS-8 ─────────────────────────────────────────────────────
BEGIN TRY
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT CASE WHEN COUNT(*) >= 8 THEN 0 ELSE (8 - COUNT(*)) END AS violations FROM ai.models WHERE is_active = 1 AND model_family = ''ollama'''
     WHERE code = 'INV-AI-MODELS-8';
    PRINT '  [~] INV-AI-MODELS-8 verification_query corregida';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AI-MODELS-8: ' + ERROR_MESSAGE() + NCHAR(10);
END CATCH;

-- ─── 4. INV-AI-WARMUP-8 ─────────────────────────────────────────────────────
BEGIN TRY
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT ABS(COUNT(*) - 8) AS violations FROM ai.ai_warmup_models WHERE is_active = 1'
     WHERE code = 'INV-AI-WARMUP-8';
    PRINT '  [~] INV-AI-WARMUP-8 verification_query corregida';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AI-WARMUP-8: ' + ERROR_MESSAGE() + NCHAR(10);
END CATCH;

-- ─── 5. REGISTRO migration_history idempotente ──────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '422')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('422', 'V422_fix_v419_invariant_queries.sql', 'sha256:pending',
         SUSER_SNAME(), SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, ''));
    PRINT '  [+] migration_history V422 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
     WHERE version = '422';
    PRINT '  [~] migration_history V422 actualizado';
END

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V422 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR(20)) + ' ms, errors=' + CAST(@errcount AS VARCHAR(10)) + ')';
PRINT '════════════════════════════════════════════════════════════';

SELECT 'V422_RESULT' AS k, @errcount AS errors,
       CASE WHEN @errcount = 0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
