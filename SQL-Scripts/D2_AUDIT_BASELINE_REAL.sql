-- ============================================================================
-- D2: AUDIT THRESHOLD BASELINE-FIRST (ADR Decision 2) — REAL STRUCTURE
-- Database: PaverBD_STAGING
-- Uses: audit.audit_ledger (existing) + dome_core for baseline tracking
-- Phase: OBSERVE-ONLY (Días 1-2) → LOCK (Día 3+)
-- Deployment: 2026-06-30 (Post-ADR implementación)
-- ============================================================================

USE PaverBD_STAGING;
GO

-- ============================================================================
-- 1. TABLE: dome_core.d2_audit_baseline (Captura de métrica)
-- ============================================================================

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'd2_audit_baseline' AND schema_id = SCHEMA_ID('dome_core'))
BEGIN
    CREATE TABLE dome_core.d2_audit_baseline (
        baseline_id BIGINT PRIMARY KEY IDENTITY(1,1),
        captured_date DATETIME2 DEFAULT GETUTCDATE(),
        phase VARCHAR(20) NOT NULL CHECK (phase IN ('OBSERVE', 'LOCKED')),
        audit_rows_total BIGINT NOT NULL,
        audit_rows_last_4h BIGINT NOT NULL,
        metric_value FLOAT NOT NULL,
        description NVARCHAR(500),
        INDEX IX_d2_captured_date ON dome_core.d2_audit_baseline(captured_date DESC)
    );
    PRINT '✅ TABLE dome_core.d2_audit_baseline created';
END
ELSE
BEGIN
    PRINT '✅ TABLE dome_core.d2_audit_baseline already exists';
END
GO

-- ============================================================================
-- 2. PROCEDURE: sp_capture_d2_audit_baseline (4h snapshots)
-- ============================================================================

IF OBJECT_ID('dome_core.sp_capture_d2_audit_baseline', 'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_capture_d2_audit_baseline;
GO

CREATE PROCEDURE dome_core.sp_capture_d2_audit_baseline
    @Phase VARCHAR(20) = 'OBSERVE'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @RowCountTotal BIGINT, @RowCount4h BIGINT, @NowUTC DATETIME2 = GETUTCDATE();

    -- Count audit rows total
    SELECT @RowCountTotal = COUNT(*)
    FROM audit.audit_ledger;

    -- Count audit rows in last 4h
    SELECT @RowCount4h = COUNT(*)
    FROM audit.audit_ledger
    WHERE event_timestamp > DATEADD(HOUR, -4, @NowUTC);

    -- Insert baseline snapshot
    INSERT INTO dome_core.d2_audit_baseline (phase, audit_rows_total, audit_rows_last_4h, metric_value, description)
    VALUES (
        @Phase,
        @RowCountTotal,
        @RowCount4h,
        CAST(@RowCount4h AS FLOAT),
        CONCAT('Snapshot at ', CONVERT(VARCHAR(19), @NowUTC, 120), ' — ', @RowCount4h, ' rows/4h, ', @RowCountTotal, ' total')
    );

    PRINT CONCAT('✅ Baseline snapshot: ', @RowCount4h, ' audit rows in last 4h, ', @RowCountTotal, ' total');
END
GO

GRANT EXECUTE ON dome_core.sp_capture_d2_audit_baseline TO PUBLIC;
GO

-- ============================================================================
-- 3. VIEW: v_d2_audit_baseline_stats (For threshold decision)
-- ============================================================================

IF OBJECT_ID('dome_core.v_d2_audit_baseline_stats', 'V') IS NOT NULL
    DROP VIEW dome_core.v_d2_audit_baseline_stats;
GO

CREATE VIEW dome_core.v_d2_audit_baseline_stats AS
SELECT
    phase,
    COUNT(*) as snapshot_count,
    MIN(captured_date) as observe_start_date,
    MAX(captured_date) as latest_snapshot,
    CAST(AVG(audit_rows_last_4h) AS BIGINT) as avg_audit_rows_4h,
    CAST(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY audit_rows_last_4h) OVER (PARTITION BY phase) AS BIGINT) as p95_audit_rows_4h,
    CAST(PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY audit_rows_last_4h) OVER (PARTITION BY phase) AS BIGINT) as p99_audit_rows_4h,
    CAST(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY audit_rows_last_4h) OVER (PARTITION BY phase) * 1.5 AS BIGINT) as lock_threshold_4h
FROM dome_core.d2_audit_baseline
GROUP BY phase;
GO

-- ============================================================================
-- 4. VERIFICATION: Triple Validation Protocol
-- ============================================================================

-- 1️⃣ EJECUCIÓN: Crear baseline snapshots
PRINT '';
PRINT '🔍 1️⃣ EJECUCIÓN: Capturing audit baseline snapshots...';
EXEC dome_core.sp_capture_d2_audit_baseline @Phase = 'OBSERVE';
GO

-- 2️⃣ RESULTADO: Verify baseline data captured
PRINT '';
PRINT '🔍 2️⃣ RESULTADO: Baseline table populated';
SELECT TOP 10
    baseline_id,
    CONVERT(VARCHAR(19), captured_date, 120) as captured_date,
    phase,
    audit_rows_total,
    audit_rows_last_4h,
    description
FROM dome_core.d2_audit_baseline
ORDER BY captured_date DESC;
GO

-- 3️⃣ IMPACTO: View stats for threshold decision
PRINT '';
PRINT '🔍 3️⃣ IMPACTO: Baseline stats for lock threshold (Día 3+)';
SELECT
    phase,
    snapshot_count,
    CONVERT(VARCHAR(19), observe_start_date, 120) as observe_start,
    CONVERT(VARCHAR(19), latest_snapshot, 120) as latest,
    avg_audit_rows_4h,
    p95_audit_rows_4h,
    p99_audit_rows_4h,
    lock_threshold_4h
FROM dome_core.v_d2_audit_baseline_stats;
GO

PRINT '';
PRINT '✅ D2 AUDIT BASELINE-FIRST IMPLEMENTED (OBSERVE Phase)';
PRINT '   Phase: OBSERVE (Días 1-2) — Capture baseline without blocking';
PRINT '   Method: Run sp_capture_d2_audit_baseline every 4 hours (daily 2AM/6AM/10AM/2PM/6PM/10PM)';
PRINT '   Lock: Día 3+ with p95 + 50% margin = lock_threshold_4h (documented in ADR amendment)';
PRINT '   Obsesión: 3x verify, baseline→ADR→lock, Email≠BD (BD es verdad)';
PRINT '';
