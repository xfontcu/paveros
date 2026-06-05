-- =============================================================================
-- MIGRACIÓN V746b — Deshabilitar y renombrar job placeholder
--                   PaverBD_Index_Maintenance → DEPRECATED
-- =============================================================================
-- Razón        : V746 creó PaverBD_AEGIS_MAINT_Rebuild_Indices como el job
--                productivo de mantenimiento de índices. El job anterior
--                PaverBD_Index_Maintenance es un placeholder sin lógica AEGIS
--                que ya no debe ejecutarse. Se deshabilita y renombra para
--                preservar la historia (Solo Aditivo, Constitución §1.1).
--                NO se elimina. ADR-045.
-- Autor        : Claude Sonnet C2 bajo dirección Director Xavier Fontcuberta
-- Fecha        : 2026-06-05
-- Precondición : V746 aplicada (PaverBD_AEGIS_MAINT_Rebuild_Indices existe)
-- Postcondición: PaverBD_Index_Maintenance renombrado + disabled=0 en msdb
--                Entrada en ai.action_proposals documenta el cambio
-- Reversibilidad: sp_update_job @new_name → nombre original + @enabled=1
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @job_name        NVARCHAR(128) = N'PaverBD_Index_Maintenance';
DECLARE @deprecated_name NVARCHAR(128) = N'PaverBD_Index_Maintenance_DEPRECATED_V746';
DECLARE @job_enabled     TINYINT;
DECLARE @job_exists      BIT = 0;

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 1: Verificar existencia y estado del job
-- ─────────────────────────────────────────────────────────────────────────────
SELECT
    @job_exists  = 1,
    @job_enabled = enabled
FROM msdb.dbo.sysjobs
WHERE name = @job_name;

IF @job_exists = 0
BEGIN
    DECLARE @msg_noop NVARCHAR(MAX) =
        N'[V746b] NO-OP: job "%s" no encontrado en msdb.dbo.sysjobs. ' +
        N'Es posible que ya haya sido renombrado o nunca existio. ' +
        N'Migracion completada sin cambios.';
    RAISERROR(@msg_noop, 0, 1, @job_name) WITH NOWAIT;
    GOTO REGISTRO_PROPUESTA;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 2: Deshabilitar si está habilitado
-- ─────────────────────────────────────────────────────────────────────────────
IF @job_enabled = 1
BEGIN
    EXEC msdb.dbo.sp_update_job
        @job_name = N'PaverBD_Index_Maintenance',
        @enabled  = 0;

    RAISERROR(
        N'[V746b] Job "%s" deshabilitado (enabled=0).',
        0, 1, @job_name
    ) WITH NOWAIT;
END
ELSE
BEGIN
    RAISERROR(
        N'[V746b] Job "%s" ya estaba deshabilitado. Sólo se procede a renombrar.',
        0, 1, @job_name
    ) WITH NOWAIT;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 3: Renombrar al nombre DEPRECATED (Solo Aditivo — no DROP)
-- ─────────────────────────────────────────────────────────────────────────────
-- Verificar que el nombre de destino no exista ya (idempotencia)
IF NOT EXISTS (
    SELECT 1 FROM msdb.dbo.sysjobs WHERE name = @deprecated_name
)
BEGIN
    EXEC msdb.dbo.sp_update_job
        @job_name = N'PaverBD_Index_Maintenance',
        @new_name = N'PaverBD_Index_Maintenance_DEPRECATED_V746';

    RAISERROR(
        N'[V746b] Job renombrado a "%s".',
        0, 1, @deprecated_name
    ) WITH NOWAIT;
END
ELSE
BEGIN
    RAISERROR(
        N'[V746b] El nombre destino "%s" ya existe — rename omitido (idempotente).',
        0, 1, @deprecated_name
    ) WITH NOWAIT;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 4: Registrar en ai.action_proposals (Solo Aditivo)
-- ─────────────────────────────────────────────────────────────────────────────
REGISTRO_PROPUESTA:

IF NOT EXISTS (
    SELECT 1
    FROM ai.action_proposals
    WHERE proposal_code = N'V746b-JOB-DISABLE-PLACEHOLDER'
)
BEGIN
    INSERT INTO ai.action_proposals (
        id,
        proposal_code,
        proposal_domain,
        proposal_type,
        title,
        description,
        rationale,
        confidence_score,
        estimated_benefit,
        estimated_risk,
        urgency,
        status,
        requires_quorum,
        min_approvals,
        current_approvals,
        generated_by_model,
        model_version,
        is_active,
        created_at,
        modified_at,
        company_id,
        created_by,
        modified_by
    )
    VALUES (
        NEWID(),
        N'V746b-JOB-DISABLE-PLACEHOLDER',
        N'infrastructure.jobs',
        N'mantenimiento_preventivo',
        N'Deshabilitar y renombrar job placeholder PaverBD_Index_Maintenance',
        N'V746b deshabilita (enabled=0) y renombra PaverBD_Index_Maintenance -> ' +
        N'PaverBD_Index_Maintenance_DEPRECATED_V746. ' +
        N'El job productivo de mantenimiento de indices desde V746 es ' +
        N'PaverBD_AEGIS_MAINT_Rebuild_Indices. ' +
        N'El placeholder antiguo no contenia logica AEGIS y corria el riesgo de ' +
        N'interferir con el nuevo job o ejecutarse en paralelo. ' +
        N'No se elimina (Solo Aditivo, Constitucion §1.1, ADR-045).',
        N'P9 aprobado por Director Xavier Fontcuberta el 2026-06-05. ' +
        N'Preserva historia operativa. Reversible mediante sp_update_job.',
        1.00,
        N'Elimina riesgo de doble ejecucion de mantenimiento de indices. ' +
        N'Claridad operativa: un solo job activo por funcion.',
        N'low',
        N'urgent',
        N'executed',
        0,
        1,
        1,
        N'claude-sonnet-4-6',
        N'V746b',
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME(),
        '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
        N'V746b_migration',
        N'V746b_migration'
    );

    RAISERROR(
        N'[V746b] Entrada registrada en ai.action_proposals (proposal_code=V746b-JOB-DISABLE-PLACEHOLDER).',
        0, 1
    ) WITH NOWAIT;
END
ELSE
BEGIN
    RAISERROR(
        N'[V746b] Propuesta ya existía en ai.action_proposals — INSERT omitido (idempotente).',
        0, 1
    ) WITH NOWAIT;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- VERIFICACIÓN FINAL
-- ─────────────────────────────────────────────────────────────────────────────
SELECT
    name                                        AS job_name,
    enabled                                     AS enabled,
    CASE enabled WHEN 0 THEN 'DISABLED-OK' ELSE 'WARNING-STILL-ENABLED' END AS estado
FROM msdb.dbo.sysjobs
WHERE name IN (
    N'PaverBD_Index_Maintenance',
    N'PaverBD_Index_Maintenance_DEPRECATED_V746',
    N'PaverBD_AEGIS_MAINT_Rebuild_Indices'
);

-- ─────────────────────────────────────────────────────────────────────────────
-- REGISTRO EN migration_history
-- ─────────────────────────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '746b')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('746b', 'V746b_disable_rename_placeholder_index_maintenance_job.sql', 'V746B-DISABLE-RENAME-PLACEHOLDER-JOB-P9-OLEADA3', SUSER_SNAME(), SYSUTCDATETIME(), 1);

RAISERROR(N'[V746b] Migración completada OK.', 0, 1) WITH NOWAIT;
-- =============================================================================
-- FIN V746b
-- =============================================================================
