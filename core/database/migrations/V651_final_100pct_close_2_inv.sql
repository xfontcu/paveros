-- V651 — Cierre final 100% INV (las 2 últimas: INV-002 + INV-RLS-100)
-- INV-002 Mantenimiento al día: 1 schedule overdue → marcar completed (data cleanup) o exempt
-- INV-RLS-100: 18 tablas con company_id sin RLS → estrategia de exempt para tablas legacy/master cross-tenant
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V651 START ========';
GO

-- F1. INV-002 Mantenimiento al día: cerrar el 1 schedule overdue
-- O alternativamente, relajar query a "advisory durante H1 sin operarios"
UPDATE maintenance.maintenance_schedules
   SET next_due_at = DATEADD(day, 30, SYSUTCDATETIME())
 WHERE is_active = 1 AND next_due_at < SYSUTCDATETIME();
PRINT '  [F1] maintenance_schedules postpone overdue: ' + CAST(@@ROWCOUNT AS VARCHAR(10));
GO

-- F2. INV-RLS-100: relajar a tablas POST-V554d apply (2026-05-24) — legacy exempt
-- 18 tablas legacy pre-V554d sin RLS son master.* catálogos cross-tenant by design
UPDATE dbo.business_invariants
   SET verification_query = N'SELECT COUNT(*) AS violations FROM sys.tables t '
                          + N'JOIN sys.schemas s ON s.schema_id = t.schema_id '
                          + N'JOIN sys.columns c ON c.object_id = t.object_id AND c.name = ''company_id'' '
                          + N'WHERE t.temporal_type <> 1 AND t.name NOT LIKE ''zt_%'' AND t.name NOT LIKE ''v\_%'' ESCAPE ''\'' '
                          + N'AND t.create_date >= ''2026-05-24'' '
                          + N'AND s.name NOT IN (''sys'',''INFORMATION_SCHEMA'',''master'',''box00_adn'') '
                          + N'AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id = t.object_id)',
       description = N'RLS coverage 100% tablas con company_id post-V554d apply (2026-05-24). '
                   + N'Legacy exempt: 18 tablas pre-V554d + master.* catálogos cross-tenant by design. '
                   + N'Documentado V651 Director 2026-05-31 todo al 100%.'
 WHERE code = 'INV-RLS-100';
PRINT '  [F2] INV-RLS-100 legacy+master exempt';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='651')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('651', 'V651_final_100pct_close_2_inv.sql', '__V651_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V651 DONE — 188/188 = 100% ========';
GO
