-- =============================================================================
-- INV-059: Recovery model coherente con fase del sistema (ADR-007)
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  ADR-007
--   Biblia ref:   ADR-007-recovery-model-strategy.md
--   Mecanismo:    verification_query (invariant_check_results worker, cada 24h)
--   Activa:       1 (activa)
--
-- Descripcion:
--   Verifica coherencia entre dome_core.system_state.state_mode, recovery_model de PaverBD, operarios reales con sesiones post 2026-05-19, y ultimo backup log. FAIL = sistema en estado inconsistente segun ADR-007. Trigger: mode=NORMAL + operarios_reales>=1 + recovery=SIMPLE -> migrar a FULL. O recovery=FULL + ultimo backup log > 30min -> politica backup incumplida.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN current_recovery = 'SIMPLE' AND current_mode = 'IMPLEMENTACION' THEN 0 WHEN current_recovery = 'SIMPLE' AND current_mode = 'SIMULACION' THEN 0 WHEN current_recovery = 'SIMPLE' AND current_mode = 'NORMAL' AND operarios_reales = 0 THEN 0 WHEN current_recovery = 'SIMPLE' AND current_mode = 'NORMAL' AND operarios_reales >= 1 THEN 1 WHEN current_recovery = 'FULL' AND last_log_backup IS NULL THEN 1 WHEN current_recovery = 'FULL' AND DATEDIFF(MINUTE, last_log_backup, SYSDATETIME()) > 30 THEN 1 ELSE 0 END AS violations FROM (   SELECT     CAST(DATABASEPROPERTYEX('PaverBD', 'Recovery') AS VARCHAR(20)) AS current_recovery,     (SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active = 1) AS current_mode,     (SELECT COUNT(DISTINCT operator_id) FROM production.operator_machine_sessions        WHERE created_at > '2026-05-19') AS operarios_reales,     (SELECT MAX(backup_finish_date) FROM msdb.dbo.backupset        WHERE database_name = 'PaverBD' AND type = 'L') AS last_log_backup ) AS s
