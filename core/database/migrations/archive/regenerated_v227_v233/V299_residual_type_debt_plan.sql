-- V299: Plan formal para las 5 type debts residuales
--
-- Estas 5 columnas requieren intervención manual coordinada:
--   - dome_iam.biometric_threshold_config.user_id: SP dome_iam.sp_detect_session_anomaly depende
--   - quality.corrective_actions.source_id: target NULL (es polimorfica, reclasificar)
--   - quality.spc_readings.phase_time_log_id: idem polimorfica
--   - supply.supplier_performance.supplier_id: vistas v_risk_dashboard + v_supplier_scorecard
--   - sustainability.supplier_esg_scores.supplier_id: idem
--
-- Estrategia:
--   1. Reclasificar las 2 LOW source_id/phase_time_log_id como POLYMORPHIC.
--   2. Para las 3 con dependencias: marcar el plan de migration con drop+recreate.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== V299: Plan residual type debts ===';
GO

-- 1. Reclasificar las 2 polimorficas
UPDATE dbo.fk_exclusions_catalog
SET exclusion_type='POLYMORPHIC',
    justification=N'Columna polimorfica con target_canonical=NULL. Self-classified V299.',
    target_canonical=NULL,
    debt_priority=NULL,
    registered_at=SYSUTCDATETIME()
WHERE (schema_name='quality' AND table_name='corrective_actions' AND column_name='source_id')
   OR (schema_name='quality' AND table_name='spc_readings' AND column_name='phase_time_log_id');

PRINT '2 columnas reclassified como POLYMORPHIC.';

-- 2. Actualizar las 3 con plan migration
-- No hay columna 'notes' en fk_exclusions_catalog (la justification es el storage de notes)
UPDATE dbo.fk_exclusions_catalog
SET justification=justification + N' | V299 PLAN: drop dependencies (SP/views), DROP COLUMN, ADD UNIQUEIDENTIFIER, recreate dependencies.',
    registered_at=SYSUTCDATETIME()
WHERE exclusion_type='TYPE_MISMATCH_DEBT'
  AND ((schema_name='dome_iam' AND table_name='biometric_threshold_config')
   OR (schema_name='supply' AND table_name='supplier_performance')
   OR (schema_name='sustainability' AND table_name='supplier_esg_scores'));

PRINT '3 columnas con plan migration documentado.';
GO

-- 3. Resumen final
DECLARE @debt INT, @poly INT, @id_pk INT, @hist INT, @ext INT, @other INT, @total INT;
SELECT @debt=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT';
SELECT @poly=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='POLYMORPHIC';
SELECT @id_pk=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='IDENTITY_PK';
SELECT @hist=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='HISTORY_TEMPORAL';
SELECT @ext=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='EXTERNAL_SYSTEM_ID';
SELECT @other=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='LEGITIMATE_OTHER';
SELECT @total=COUNT(*) FROM dbo.fk_exclusions_catalog;
PRINT '';
PRINT '=== V299 exclusion catalog ===';
PRINT '  IDENTITY_PK:           ' + CAST(@id_pk AS VARCHAR);
PRINT '  HISTORY_TEMPORAL:      ' + CAST(@hist AS VARCHAR);
PRINT '  POLYMORPHIC:           ' + CAST(@poly AS VARCHAR);
PRINT '  EXTERNAL_SYSTEM_ID:    ' + CAST(@ext AS VARCHAR);
PRINT '  LEGITIMATE_OTHER:      ' + CAST(@other AS VARCHAR);
PRINT '  TYPE_MISMATCH_DEBT:    ' + CAST(@debt AS VARCHAR) + ' (PLAN documentado)';
PRINT '  TOTAL exclusiones:     ' + CAST(@total AS VARCHAR);
GO
