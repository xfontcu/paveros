-- =============================================================================
-- V506 — Dismiss 2 zero_typing_violations stale post-V503 DROP biometric tables
-- =============================================================================
-- Director 2026-05-27: 2 violaciones en ai.zero_typing_violations apuntan a
-- tablas que V503 dropeó (dome_iam.biometric_credentials + dome_biometric.
-- biometric_enrollments). Marcar dismissed con motivo trazable.
--
-- NO refactoriza las 43 violaciones restantes (deuda Director, requiere
-- decisión arquitectónica: crear ~34 master.* catalogs nuevos + migración FK).

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V506 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

DECLARE @pre INT, @post INT;
SELECT @pre = COUNT(*) FROM ai.zero_typing_violations WHERE severity='critical' AND status='pending';
PRINT CONCAT('  [V506 PRE] Violaciones critical+pending: ', @pre);

UPDATE ai.zero_typing_violations
   SET status = 'dismissed',
       violation_reason = CONCAT(violation_reason, ' | DISMISSED 2026-05-27: tabla dropeada por V503 (biometric reconciliación catálogos #44).')
 WHERE severity = 'critical'
   AND status   = 'pending'
   AND (schema_name='dome_iam' AND table_name='biometric_credentials'
     OR schema_name='dome_biometric' AND table_name='biometric_enrollments');

DECLARE @affected INT = @@ROWCOUNT;
PRINT CONCAT('  [V506 F1] Filas marcadas dismissed: ', @affected);

SELECT @post = COUNT(*) FROM ai.zero_typing_violations WHERE severity='critical' AND status='pending';
PRINT CONCAT('  [V506 POST] Violaciones critical+pending restantes: ', @post);
PRINT CONCAT('  [V506 DELTA] Reducción: ', @pre - @post);

-- Migration history
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('506', 'V506_dismiss_stale_zero_typing_post_v503.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V506 COMMIT ════';
GO
