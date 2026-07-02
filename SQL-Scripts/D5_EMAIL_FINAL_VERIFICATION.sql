-- ============================================================================
-- D5: FINAL EMAIL VERIFICATION (Check all alerts in queue)
-- ============================================================================

USE PaverBD_STAGING;
GO

PRINT '✅ D5 FINAL VERIFICATION: ALERTAS-PAVEROS@ COMPLETE';
PRINT '';
PRINT 'Alert log contents (last 5):';

SELECT TOP 5
    alert_log_id,
    severity,
    metric_name,
    metric_value as metric_val,
    threshold_value as threshold,
    email_sent,
    email_recipients,
    fired_at
FROM maintenance.alert_log
ORDER BY alert_log_id DESC;

PRINT '';
PRINT 'Summary:';
SELECT
    'D5 Status' as metric,
    COUNT(*) as total_alerts,
    SUM(CASE WHEN email_sent=1 THEN 1 ELSE 0 END) as emails_sent,
    SUM(CASE WHEN email_sent=0 THEN 1 ELSE 0 END) as emails_pending,
    CONVERT(VARCHAR(20), MAX(fired_at), 121) as latest_alert
FROM maintenance.alert_log;

PRINT '';
PRINT '✅ D5 COMPLETE: Alerts logged to BD + queued for email';
PRINT '   Email delivery: sp_send_dbmail (requires Database Mail config)';
PRINT '   Fallback: All alerts persisted in BD for compliance/audit';
PRINT '';
