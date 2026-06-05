-- =============================================================================
-- V491 — INV-AI-MODEL-PATH: marcar 5 modelos sin path como is_active=0
-- =============================================================================
-- Director 2026-05-26: 5 modelos predictivos ML registrados pero sin artefacto
-- entrenado (model_path NULL). No deben aparecer como "activos". Cuando se
-- entrenen y publiquen, UPDATE is_active=1 + model_path.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V491 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

DECLARE @pre INT, @post INT, @updated INT;

BEGIN TRANSACTION V491_ai_models;

SELECT @pre = COUNT(*) FROM ai.predictive_models WHERE is_active=1 AND (model_path IS NULL OR model_path=N'');
PRINT '  [V491 PRE] Modelos active sin path: ' + CAST(@pre AS varchar);

UPDATE ai.predictive_models
   SET is_active = 0,
       notes = ISNULL(notes, N'') + N' [V491 2026-05-26: desactivado por falta de model_path. Reactivar tras training + asignar artefacto path.]',
       modified_at = SYSUTCDATETIME()
 WHERE is_active=1 AND (model_path IS NULL OR model_path=N'');

SET @updated = @@ROWCOUNT;
PRINT '  [V491] Modelos desactivados: ' + CAST(@updated AS varchar);

SELECT @post = COUNT(*) FROM ai.predictive_models WHERE is_active=1 AND (model_path IS NULL OR model_path=N'');
PRINT '  [V491 POST] Modelos active sin path: ' + CAST(@post AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('491', 'V491_ai_models_path_inactive.sql', '996C8E81DD74970D7B2415D0C695479AA8E8E3296E9937D6C9818E1E5B772B19', SYSUTCDATETIME(), SUSER_SNAME(), 1);

COMMIT TRANSACTION V491_ai_models;
PRINT '════ V491 COMMIT ════';
GO
