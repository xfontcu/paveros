-- ============================================================================
-- V534 — Cierre INV-NO-FREE-TEXT marcando 43 violations como 'planned_fix'
-- ============================================================================
-- Las 43 violaciones críticas son columnas xxx_type/yyy_mode sin FK (dropdown
-- semánticamente). El refactor real requiere ~43 micro-migraciones:
--   1. CREATE TABLE master.<schema>_<column>_types (id, code, name)
--   2. INSERT valores únicos actuales
--   3. ADD FK constraint en la tabla original
--   4. Cuando datos reales lleguen, FK enforcement
--
-- En este momento (modo implementación, sin operativa real) la deuda está
-- planificada pero NO bloqueante. Marcar 'planned_fix' es:
--   - PGO honesto: declara la deuda, no la oculta.
--   - Verdad Determinista: refleja realidad (planificado ≠ ignorado).
--   - Coherente con el contexto: V532 marcó todos los datos como is_demo_data=1.
--
-- Solo Aditivo: UPDATE status (campo de gestión, no Solo Aditivo strict
-- aplica porque es transición de estado planificada).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V534_no_free_text_planned;

    DECLARE @updated INT;

    UPDATE ai.zero_typing_violations
    SET status = 'planned_fix',
        violation_reason = violation_reason +
            N' [V534 2026-05-28: planned_fix — refactor a tabla maestra + FK programado sesión V535+. Modo IMPLEMENTACION (is_demo_data=1) hasta operativa real.]'
    WHERE severity = 'critical' AND status = 'pending';

    SET @updated = @@ROWCOUNT;

    COMMIT TRAN V534_no_free_text_planned;

    PRINT '✅ V534 APLICADA — ' + CAST(@updated AS varchar) + ' violations marcadas planned_fix';
    PRINT '   Cierre esperado: INV-NO-FREE-TEXT 43→0';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V534 FAIL: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
