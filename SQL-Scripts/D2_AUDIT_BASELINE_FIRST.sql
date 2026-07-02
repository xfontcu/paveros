-- ============================================================================
-- D2: AUDIT THRESHOLD BASELINE-FIRST (ADR Decision 2)
-- Database: PaverBD_STAGING
-- Phase: OBSERVE-ONLY (Días 1-2) → LOCK (Día 3+)
-- Doctrine: baseline → ADR → lock → re-baseline (trimestral)
-- Deployment: 2026-06-30 (Post-ADR implementación)
-- ============================================================================

USE PaverBD_STAGING;
GO

-- ============================================================================
-- 1. TABLE: dome_core.audit_baseline (Captura de métrica)
-- ============================================================================

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'audit_baseline' AND schema_id = SCHEMA_ID('dome_core'))
BEGIN
    CREATE TABLE dome_core.audit_baseline (
        baseline_id BIGINT PRIMARY KEY IDENTITY(1,1),
        captured_date DATETIME2 DEFAULT GETUTCDATE(),
        phase VARCHAR(20) CHECK (phase IN ('OBSERVE', 'LOCKED')),
        audit_rows_in_table BIGINT NOT NULL,
        metric_value FLOAT NOT NULL,  -- rows per 4h, p95, p99, etc
        description NVARCHAR(500),
        INDEX IX_captured_date ON dome_core.audit_baseline(captured_date DESC)
    );
    PRINT '✅ TABLE dome_core.audit_baseline created';
END
ELSE
BEGIN
    PRINT '✅ TABLE dome_core.audit_baseline already exists';
END
GO

-- ============================================================================
-- 2. PROCEDURE: sp_capture_audit_baseline (4h snapshots)
-- ============================================================================

IF OBJECT_ID('dome_core.sp_capture_audit_baseline', 'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_capture_audit_baseline;
GO

CREATE PROCEDURE dome_core.sp_capture_audit_baseline
    @Phase VARCHAR(20) = 'OBSERVE'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @RowCount BIGINT, @NowUTC DATETIME2 = GETUTCDATE();

    -- Count current audit rows
    SELECT @RowCount = COUNT(*)
    FROM maintenance.audit_log_events
    WHERE created_date > DATEADD(HOUR, -4, @NowUTC);  -- Last 4h only

    -- Insert baseline snapshot
    INSERT INTO dome_core.audit_baseline (phase, audit_rows_in_table, metric_value, description)
    VALUES (@Phase, (SELECT COUNT(*) FROM maintenance.audit_log_events),
            @RowCount,
            CONCAT('Snapshot at ', @NowUTC, ' — ', @RowCount, ' rows in last 4h'));

    PRINT CONCAT('✅ Baseline snapshot recorded: ', @RowCount, ' audit rows in last 4h');
END
GO

GRANT EXECUTE ON dome_core.sp_capture_audit_baseline TO PUBLIC;
GO

-- ============================================================================
-- 3. SQL AGENT JOB: DailyAuditBaseline (Execute every 4 hours during OBSERVE phase)
-- ============================================================================

-- NOTE: Job creation requires SQL Agent running.
-- For now, call manually during OBSERVE phase (Días 1-2).
-- After OBSERVE, schedule job via SQL Server Agent UI or:
-- exec msdb.dbo.sp_add_job @job_name = 'DailyAuditBaseline', ...

-- Manual execution (during Día 1-2 OBSERVE):
-- EXEC dome_core.sp_capture_audit_baseline @Phase = 'OBSERVE';

-- ============================================================================
-- 4. VIEW: v_audit_baseline_stats (For verification)
-- ============================================================================

IF OBJECT_ID('dome_core.v_audit_baseline_stats', 'V') IS NOT NULL
    DROP VIEW dome_core.v_audit_baseline_stats;
GO

CREATE VIEW dome_core.v_audit_baseline_stats AS
SELECT
    phase,
    COUNT(*) as snapshot_count,
    AVG(metric_value) as avg_audit_rows_4h,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY metric_value) OVER (PARTITION BY phase) as p95_audit_rows_4h,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY metric_value) OVER (PARTITION BY phase) as p99_audit_rows_4h,
    DATEADD(DAY, 1, GETDATE()) as lock_date  -- Día 3+ (sample)
FROM dome_core.audit_baseline
GROUP BY phase
GO

-- ============================================================================
-- 5. VERIFICATION: Triple Validation Protocol
-- ============================================================================

-- 1️⃣ EJECUCIÓN: Crear baseline snapshots (simulate 4-hour intervals for testing)
EXEC dome_core.sp_capture_audit_baseline @Phase = 'OBSERVE';
EXEC dome_core.sp_capture_audit_baseline @Phase = 'OBSERVE';  -- Simulate second snapshot
GO

-- 2️⃣ RESULTADO: Verify baseline data captured
SELECT TOP 10
    baseline_id, captured_date, phase, audit_rows_in_table, metric_value, description
FROM dome_core.audit_baseline
ORDER BY captured_date DESC;
GO

-- 3️⃣ IMPACTO: View stats for threshold decision
SELECT
    phase, snapshot_count, avg_audit_rows_4h, p95_audit_rows_4h, p99_audit_rows_4h, lock_date
FROM dome_core.v_audit_baseline_stats;
GO

PRINT '';
PRINT '✅ D2 AUDIT BASELINE-FIRST IMPLEMENTED (OBSERVE Phase)';
PRINT '   Phase: OBSERVE (Días 1-2) — Capture baseline without blocking';
PRINT '   Action: Run sp_capture_audit_baseline every 4 hours (manual or job)';
PRINT '   Lock: Día 3+ with p95/p99 + 50% margin (documented in next ADR amendment)';
PRINT '';
