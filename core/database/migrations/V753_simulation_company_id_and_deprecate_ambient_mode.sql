-- =============================================================================
-- V753 — SIMULACIÓN como sub-modo de REAL: fix company_id + deprecar modo ambiental
-- Fecha: 2026-06-07
-- =============================================================================
-- CONTEXTO: SIMULACIÓN en PaverOS es la herramienta de escenarios what-if
-- (dome_core.simulation_scenarios + tablas shadow_* que copian filas reales; las
-- tablas reales nunca se escriben). Es un SUB-MODO dentro de REAL, no un state_mode.
--
-- BUG: dome_core.simulation_scenarios NO tenia columna company_id, pero simulations.py
-- la referencia (rls_company_filter sobre ss. + INSERT con current_user company_id) ->
-- listar/crear escenarios fallaba ("Invalid column name 'company_id'").
--
-- CODIGO MUERTO: el "modo simulacion ambiental" (state_mode='SIMULACION' +
-- cupula_scopes.simulation_active + fn_is_simulation_active) nunca se cableo
-- (fn_is_simulation_active no la llama nadie). Se DEPRECA (marca), no se borra.
--
-- Cambio de codigo asociado (mismo commit): app/api/routes/dome.py quita 'SIMULACION'
-- de valid_modes del endpoint update_system_state (queda IMPLEMENTACION | REAL).
-- =============================================================================
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRAN;

    -- 1) Añadir company_id si no existe + backfill (idempotente)
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.simulation_scenarios') AND name='company_id')
    BEGIN
        ALTER TABLE dome_core.simulation_scenarios ADD company_id UNIQUEIDENTIFIER NULL;
    END

    -- Backfill desde la empresa del creador (y fallback desde filas shadow)
    UPDATE ss SET ss.company_id = s.company_id
    FROM dome_core.simulation_scenarios ss
    JOIN box00_adn.staff s ON s.id = ss.created_by_staff
    WHERE ss.company_id IS NULL AND s.company_id IS NOT NULL;

    UPDATE ss SET ss.company_id = x.company_id
    FROM dome_core.simulation_scenarios ss
    CROSS APPLY (SELECT TOP 1 company_id FROM dome_core.shadow_stock_levels sl
                 WHERE sl.scenario_id = ss.id AND sl.company_id IS NOT NULL) x
    WHERE ss.company_id IS NULL;

    -- 2) Deprecar (MARCAR, no borrar) el scaffolding muerto del modo ambiental
    DECLARE @dep NVARCHAR(600) = N'DEPRECATED 2026-06-07: codigo muerto del modo simulacion ambiental (nunca cableado). SIMULACION = herramienta de escenarios what-if (simulation_scenarios + shadow_*), no un modo de sistema. No usar.';

    IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dome_core.fn_is_simulation_active') AND minor_id=0 AND name='MS_Description')
        EXEC sys.sp_updateextendedproperty @name=N'MS_Description', @value=@dep, @level0type=N'SCHEMA',@level0name=N'dome_core',@level1type=N'FUNCTION',@level1name=N'fn_is_simulation_active';
    ELSE
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=@dep, @level0type=N'SCHEMA',@level0name=N'dome_core',@level1type=N'FUNCTION',@level1name=N'fn_is_simulation_active';

    IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dome_core.cupula_scopes') AND name='MS_Description'
               AND minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.cupula_scopes') AND name='simulation_active'))
        EXEC sys.sp_updateextendedproperty @name=N'MS_Description', @value=@dep, @level0type=N'SCHEMA',@level0name=N'dome_core',@level1type=N'TABLE',@level1name=N'cupula_scopes',@level2type=N'COLUMN',@level2name=N'simulation_active';
    ELSE
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=@dep, @level0type=N'SCHEMA',@level0name=N'dome_core',@level1type=N'TABLE',@level1name=N'cupula_scopes',@level2type=N'COLUMN',@level2name=N'simulation_active';

    COMMIT TRAN;
    PRINT 'V753 OK: company_id en simulation_scenarios + scaffolding ambiental deprecado.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    DECLARE @msg NVARCHAR(2048) = ERROR_MESSAGE();
    RAISERROR(@msg, 16, 1);
END CATCH;
