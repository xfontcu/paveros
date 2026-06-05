-- =============================================================================
--  V693 - DR drills seed INSERT (corrige WARN V687 schema mismatch)
--
--  V687 dejó INVs registradas pero NO insertó drills porque buscaba columnas
--  drill_date + scenario. Schema real usa drill_id + drill_type +
--  scope_description + scheduled_at + rto/rpo_minutes_target.
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--  Author: Opus Concilio 5 expertos (Rol 1/4/16/22/23)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V693 DR drills seed INSERT -----------------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '693' AND success = 1)
BEGIN
    PRINT '   [SKIP] V693 ya aplicada.';
END
ELSE IF OBJECT_ID('compliance.dr_drills') IS NULL
BEGIN
    RAISERROR('V693_REQUIRES_DR_DRILLS', 16, 1);
END
ELSE
BEGIN
    PRINT '   [INFO] Insertando drills sin executor staff_id (assignment manual posterior por Director).';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se insertan 4 drills trimestrales.';
    END
    ELSE
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION v693;

            -- drill_type valores aceptados por CK: BCP_FORMULARIOS_PAPEL, CYBER_TABLETOP, GDPR_SUBJECT_RIGHTS,
            -- IOC_PROPAGATION, NETWORK_MESH_SPLIT, CAJA_FAILOVER_GEMELA, HUB_FAILOVER, DB_BACKUP_RESTORE
            IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE scheduled_at = '2026-09-01' AND drill_type = N'DB_BACKUP_RESTORE')
                INSERT INTO compliance.dr_drills (drill_type, scope_description, scheduled_at, director_present, rto_minutes_target, rpo_minutes_target, is_active, is_demo_data)
                VALUES (N'DB_BACKUP_RESTORE', N'Restore BD producion a sandbox - RTO test 4h (240 min) RPO 15 min', '20260901', 1, 240, 15, 1, 0);

            IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE scheduled_at = '2026-12-01' AND drill_type = N'BCP_FORMULARIOS_PAPEL')
                INSERT INTO compliance.dr_drills (drill_type, scope_description, scheduled_at, director_present, rto_minutes_target, rpo_minutes_target, is_active, is_demo_data)
                VALUES (N'BCP_FORMULARIOS_PAPEL', N'Full BCP simulation - restore + apps + workers + LLM stack via formularios papel', '20261201', 1, 240, 15, 1, 0);

            IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE scheduled_at = '2027-03-01' AND drill_type = N'HUB_FAILOVER')
                INSERT INTO compliance.dr_drills (drill_type, scope_description, scheduled_at, director_present, rto_minutes_target, rpo_minutes_target, is_active, is_demo_data)
                VALUES (N'HUB_FAILOVER', N'Iron Mountain offsite retrieval test - chain of custody verificacion + hub failover', '20270301', 1, 240, 15, 1, 0);

            IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE scheduled_at = '2027-06-01' AND drill_type = N'CYBER_TABLETOP')
                INSERT INTO compliance.dr_drills (drill_type, scope_description, scheduled_at, director_present, rto_minutes_target, rpo_minutes_target, is_active, is_demo_data)
                VALUES (N'CYBER_TABLETOP', N'Anniversary review IATF compliance + escenarios mesh degraded + cyber tabletop', '20270601', 1, 240, 15, 1, 0);

            DECLARE @inserted INT = (SELECT COUNT(*) FROM compliance.dr_drills WHERE scheduled_at >= '2026-09-01');
            PRINT '   [OK] ' + CAST(@inserted AS NVARCHAR) + ' drills programados';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('693', 'V693_dr_drills_seed_insert.sql', '__V693_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

            COMMIT TRANSACTION v693;
            PRINT '   V693 APPLY OK';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v693;
            PRINT '   V693 FAILED: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO
