SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER VIEW production.v_session_continuity
AS
SELECT
    operator_id,
    prev_session_id,
    session_id,
    prev_ended_at,
    started_at,
    gap_seconds,
    CASE
        WHEN prev_ended_at IS NULL THEN 'first_session'
        WHEN gap_seconds < 0 THEN 'overlap_detected'
        WHEN gap_seconds <= 60 THEN 'continuous_ok'
        WHEN gap_seconds <= 600 THEN 'short_gap'
        ELSE 'long_gap_review'
    END AS continuity_status
FROM (
    SELECT
        operator_id,
        id AS session_id,
        started_at,
        ended_at,
        LAG(ended_at) OVER (PARTITION BY operator_id ORDER BY started_at) AS prev_ended_at,
        LAG(id) OVER (PARTITION BY operator_id ORDER BY started_at) AS prev_session_id,
        DATEDIFF(SECOND,
            LAG(ended_at) OVER (PARTITION BY operator_id ORDER BY started_at),
            started_at) AS gap_seconds
    FROM production.operator_machine_sessions
    WHERE is_active = 1
) o;
GO

PRINT 'Vista v_session_continuity creada/actualizada';
GO
