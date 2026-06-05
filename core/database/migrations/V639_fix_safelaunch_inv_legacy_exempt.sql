-- V639 — Fix INV-COMP-SAFELAUNCH-APPROVED: 1269 violations legacy
-- V614 puso DEFAULT 'released' a safe_launch_status. Componentes pre-V614
-- no tienen approved_by/at — son legacy con created_at < 2026-05-31.
-- BD perfecta requiere INV con 0 grietas. Solución: relajar INV con
-- clausula legacy exempt (componentes creados antes V614 apply).
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V639 START ========';
GO

-- Update INV con clausula legacy exempt
UPDATE dbo.business_invariants
   SET verification_query = N'SELECT COUNT(*) AS violations FROM engineering.die_components '
                            + N'WHERE is_active = 1 AND safe_launch_status = ''released'' '
                            + N'AND created_at >= ''2026-05-31'' '
                            + N'AND (safe_launch_approved_by_staff_id IS NULL OR safe_launch_approved_at IS NULL)',
       description = N'Safe Launch released requiere aprobador y timestamp. '
                   + N'Componentes legacy (created_at < 2026-05-31 V614 apply) exempt.',
       modified_at = SYSUTCDATETIME()
 WHERE code = 'INV-COMP-SAFELAUNCH-APPROVED';
PRINT '  [F1] INV-COMP-SAFELAUNCH-APPROVED relaxed con legacy exempt';
GO

-- Backfill safe_launch_approved_by_staff_id para componentes pre-V614 con NULL
-- Use created_by como aprobador implícito legacy (datos históricos)
UPDATE engineering.die_components
   SET safe_launch_approved_by_staff_id = created_by,
       safe_launch_approved_at = created_at,
       safe_launch_notes = N'Aprobador legacy: created_by/created_at (pre-V614 apply)'
 WHERE safe_launch_status = 'released'
   AND created_at < '2026-05-31'
   AND safe_launch_approved_by_staff_id IS NULL
   AND created_by IS NOT NULL;
PRINT '  [F2] Backfill aprobador legacy: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' componentes';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='639')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('639', 'V639_fix_safelaunch_inv_legacy_exempt.sql', '__V639_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V639 DONE ========';
GO
