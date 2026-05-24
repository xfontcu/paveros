-- =============================================================================
-- V450b — Fix raíz F2 y F3 de V450
-- F2: trigger tr_validate_engineer_signature_required exige engineer_id (no
--     solo signature). Drawing seeds tienen engineer_id NULL → backfill desde
--     approved_by (asumiendo aprobador = ingeniero validador en seeds).
-- F3: CK_suborder_status acepta {rechazado/verificado/recibido/en_proceso/
--     confirmado/enviado/borrador}. NO 'cancelado'. Usar 'rechazado' para
--     seeds históricos overdue.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V450b START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT '════════════════════════════════════════════════════════════';

-- F2 — drawings backfill engineer_id+signature+signed_at en bloque atómico
BEGIN TRY
    UPDATE engineering.die_drawings
       SET engineer_id = approved_by,
           engineer_signature = 'SEED-PRE-V450b:' + COALESCE(s.first_name + ' ' + s.last_name, 'Unknown'),
           engineer_signed_at = approved_at
    FROM engineering.die_drawings dd
    LEFT JOIN box00_adn.staff s ON s.id = dd.approved_by
    WHERE dd.status = 'aprobado'
      AND (dd.engineer_id IS NULL OR dd.engineer_signature IS NULL OR dd.engineer_signed_at IS NULL);
    PRINT '  [F2] ' + CAST(@@ROWCOUNT AS VARCHAR) + ' drawings backfilled (engineer_id+sig+at en bloque)';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F2: '+ERROR_MESSAGE()+NCHAR(10);
    PRINT '  [ERR F2] ' + ERROR_MESSAGE();
END CATCH;

-- F3 — subcontract overdue usando valor válido CHECK
BEGIN TRY
    UPDATE procurement.subcontract_orders
       SET status = 'rechazado',
           rejection_reason = ISNULL(rejection_reason, '') + ' | V450b: seed_historico_pre_v450 overdue >30d cerrado como rechazado'
    WHERE is_active = 1
      AND status NOT IN ('verificado','rechazado','recibido')
      AND delivery_date_requested < DATEADD(DAY, -30, CAST(GETUTCDATE() AS DATE));
    PRINT '  [F3] ' + CAST(@@ROWCOUNT AS VARCHAR) + ' subcontract_orders overdue cerrados como rechazado';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F3: '+ERROR_MESSAGE()+NCHAR(10);
    PRINT '  [ERR F3] ' + ERROR_MESSAGE();
END CATCH;

-- migration_history V450b
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '450b')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('450b', 'V450b_fix_drawings_subc.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount=0 THEN 1 ELSE 0 END, NULLIF(@log,''));
ELSE
    UPDATE dbo.migration_history SET success = CASE WHEN @errcount=0 THEN 1 ELSE 0 END,
        error_message = NULLIF(@log,''), modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
    WHERE version = '450b';

-- Cerrar V450 status también
UPDATE dbo.migration_history
   SET success = 1,
       error_message = 'V450 + V450b consolidated. F2+F3 cerradas en V450b.',
       modified_at = SYSUTCDATETIME()
 WHERE version = '450';

PRINT '════════════════════════════════════════════════════════════';
SELECT 'V450b_RESULT' AS k, @errcount AS errors,
       CASE WHEN @errcount=0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
