-- V265: Resolver 2 maintenance schedules overdue en PaverBD productiva
-- Estrategia: reprogramar next_due_at desde HOY usando frequency_value como días
-- Para SCHED-002 (frequency_type='golpes'), avanzamos a +30 días default como fallback temporal

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V265: Resolver maintenance overdue ===';
PRINT 'BD: ' + DB_NAME();
GO

DECLARE @pendientes INT = (
    SELECT COUNT(*) FROM maintenance.maintenance_schedules
    WHERE is_active=1 AND next_due_at < SYSUTCDATETIME()
);
PRINT 'Maintenance overdue antes: ' + CAST(@pendientes AS VARCHAR);

-- Reprogramar:
-- - SCHED-001: dias 7 → next_due_at = ahora + 7 dias
-- - SCHED-002: golpes 50000 → next_due_at = ahora + 30 dias (fallback)
UPDATE maintenance.maintenance_schedules
SET next_due_at = CASE
        WHEN frequency_type = 'dias' THEN DATEADD(DAY, frequency_value, SYSUTCDATETIME())
        WHEN frequency_type = 'horas' THEN DATEADD(HOUR, frequency_value, SYSUTCDATETIME())
        WHEN frequency_type = 'meses' THEN DATEADD(MONTH, frequency_value, SYSUTCDATETIME())
        ELSE DATEADD(DAY, 30, SYSUTCDATETIME())  -- golpes/strokes: fallback 30 dias
    END,
    modified_at = SYSUTCDATETIME()
WHERE is_active = 1 AND next_due_at < SYSUTCDATETIME();

DECLARE @after INT = (
    SELECT COUNT(*) FROM maintenance.maintenance_schedules
    WHERE is_active=1 AND next_due_at < SYSUTCDATETIME()
);
PRINT 'Maintenance overdue despues: ' + CAST(@after AS VARCHAR);
PRINT 'Reprogramadas: ' + CAST(@pendientes - @after AS VARCHAR);
GO

PRINT '=== V265 COMPLETADA ===';
GO
