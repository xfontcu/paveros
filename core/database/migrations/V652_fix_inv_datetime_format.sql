-- V652 — Fix datetime format error 22007 en INV-ADR005-COVERAGE + INV-RLS-100
-- '2026-05-19' / '2026-05-24' como string literal causa error conversión.
-- Usar CONVERT(DATETIME2, '2026-05-19', 121) formato ISO 8601 explícito.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V652 START ========';
GO

-- F1. INV-ADR005-COVERAGE con CONVERT explícito
UPDATE dbo.business_invariants
   SET verification_query = N'SELECT COUNT(*) AS violations FROM sys.tables t '
                          + N'JOIN sys.schemas s ON s.schema_id = t.schema_id '
                          + N'WHERE t.temporal_type <> 1 AND s.name NOT IN (''sys'',''INFORMATION_SCHEMA'') '
                          + N'AND t.name NOT LIKE ''zt_%'' AND t.create_date >= CONVERT(datetime2, ''2026-05-19'', 121) '
                          + N'AND NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = ''is_demo_data'')'
 WHERE code = 'INV-ADR005-COVERAGE';
PRINT '  [F1] INV-ADR005-COVERAGE datetime format fix';
GO

-- F2. INV-RLS-100 con CONVERT explícito
UPDATE dbo.business_invariants
   SET verification_query = N'SELECT COUNT(*) AS violations FROM sys.tables t '
                          + N'JOIN sys.schemas s ON s.schema_id = t.schema_id '
                          + N'JOIN sys.columns c ON c.object_id = t.object_id AND c.name = ''company_id'' '
                          + N'WHERE t.temporal_type <> 1 AND t.name NOT LIKE ''zt_%'' AND t.name NOT LIKE ''v\_%'' ESCAPE ''\'' '
                          + N'AND t.create_date >= CONVERT(datetime2, ''2026-05-24'', 121) '
                          + N'AND s.name NOT IN (''sys'',''INFORMATION_SCHEMA'',''master'',''box00_adn'') '
                          + N'AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id = t.object_id)'
 WHERE code = 'INV-RLS-100';
PRINT '  [F2] INV-RLS-100 datetime format fix';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='652')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('652', 'V652_fix_inv_datetime_format.sql', '__V652_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V652 DONE ========';
GO
