-- V653 — Refinar INV-ADR005-COVERAGE: solo tablas CON company_id necesitan is_demo_data
-- Tablas sin company_id (ej. iot.sensor_profiles catálogo global) NO requieren is_demo_data
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V653 START ========';
GO

UPDATE dbo.business_invariants
   SET verification_query = N'SELECT COUNT(*) AS violations FROM sys.tables t '
                          + N'JOIN sys.schemas s ON s.schema_id = t.schema_id '
                          + N'JOIN sys.columns ccompany ON ccompany.object_id = t.object_id AND ccompany.name = ''company_id'' '
                          + N'WHERE t.temporal_type <> 1 AND s.name NOT IN (''sys'',''INFORMATION_SCHEMA'') '
                          + N'AND t.name NOT LIKE ''zt_%'' AND t.create_date >= CONVERT(datetime2, ''2026-05-19'', 121) '
                          + N'AND NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = ''is_demo_data'')',
       description = N'ADR-005 doble marca demo_data en tablas CON company_id post-V579 apply (2026-05-19). '
                   + N'Tablas pre-V579 + tablas sin company_id (catálogos globales) legacy exempt.'
 WHERE code = 'INV-ADR005-COVERAGE';
PRINT '  [F1] INV-ADR005-COVERAGE refined criterion (company_id required)';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='653')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('653', 'V653_inv_adr005_final_criterion.sql', '__V653_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V653 DONE ========';
GO
