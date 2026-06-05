-- =============================================================================
-- V362: Activar INV-040, INV-043, INV-044 con cutoff (post backend V362)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Con backend (phases.py + schemas/production.py) actualizado en esta sesion,
-- las sesiones nuevas pobladas por /phases/checkin y /phases/checkout
-- ya incluyen work_instruction_version_id, phase_segment_type, parts_*,
-- interruption_type segun corresponda.
--
-- Para no penalizar deuda historica, las VQs solo cuentan violaciones
-- de sesiones cerradas DESPUES del cutoff (creadas tras aplicar V362).
-- La fecha de corte se almacena en el propio texto de la VQ como literal
-- ISO-8601. Asi cualquier auditor puede ver cuando arranco el enforcement.
--
-- INVARIANTES activados:
--   INV-040: phase_time_logs cerrados post-cutoff con of_component_phases.instruction_id
--            NOT NULL deben tener work_instruction_version_id NOT NULL.
--   INV-043: phase_time_logs cerrados post-cutoff no-training, segmento 'production',
--            deben tener parts_produced_count NOT NULL.
--   INV-044: phase_time_logs cerrados post-cutoff con checkout_reason in
--            ('machine_issue','maintenance_pause') deben tener interruption_type NOT NULL.
--
-- IMPORTANTE: el backend actualizado debe estar desplegado (servidor reiniciado)
-- antes de aplicar V362. Si se ejecuta con backend antiguo, las sesiones nuevas
-- violaran los invariantes.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'362')
BEGIN
    PRINT 'V362 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- Cutoff es el momento de aplicacion. Usamos un literal fijo para reproducibilidad.
DECLARE @cutoff NVARCHAR(30) = CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT CONCAT('V362 cutoff date (ISO-8601): ', @cutoff);

-- INV-040: VQ con cutoff
DECLARE @vq040 NVARCHAR(MAX) =
    N'SELECT COUNT(*) FROM maintenance.phase_time_logs ptl ' +
    N'JOIN maintenance.of_component_phases ocp ON ocp.id = ptl.of_component_phase_id ' +
    N'WHERE ptl.ended_at IS NOT NULL ' +
    N'  AND ptl.created_at > ''' + @cutoff + N''' ' +
    N'  AND ocp.instruction_id IS NOT NULL ' +
    N'  AND ptl.work_instruction_version_id IS NULL ' +
    N'  AND ISNULL(ptl.is_training_session,0) = 0';
UPDATE dbo.business_invariants SET verification_query = @vq040, is_active = 1 WHERE code = N'INV-040';
PRINT CONCAT('INV-040 actualizado + activado. ROWCOUNT=', @@ROWCOUNT);

-- INV-043: VQ con cutoff
DECLARE @vq043 NVARCHAR(MAX) =
    N'SELECT COUNT(*) FROM maintenance.phase_time_logs ' +
    N'WHERE ended_at IS NOT NULL ' +
    N'  AND created_at > ''' + @cutoff + N''' ' +
    N'  AND ISNULL(is_training_session,0) = 0 ' +
    N'  AND phase_segment_type = ''production'' ' +
    N'  AND parts_produced_count IS NULL';
UPDATE dbo.business_invariants SET verification_query = @vq043, is_active = 1 WHERE code = N'INV-043';
PRINT CONCAT('INV-043 actualizado + activado. ROWCOUNT=', @@ROWCOUNT);

-- INV-044: VQ con cutoff
DECLARE @vq044 NVARCHAR(MAX) =
    N'SELECT COUNT(*) FROM maintenance.phase_time_logs ' +
    N'WHERE ended_at IS NOT NULL ' +
    N'  AND created_at > ''' + @cutoff + N''' ' +
    N'  AND checkout_reason IN (''machine_issue'',''maintenance_pause'') ' +
    N'  AND interruption_type IS NULL';
UPDATE dbo.business_invariants SET verification_query = @vq044, is_active = 1 WHERE code = N'INV-044';
PRINT CONCAT('INV-044 actualizado + activado. ROWCOUNT=', @@ROWCOUNT);

-- Registrar
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'362')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'362', N'V362_activate_inv040_inv043_inv044_post_backend.sql', N'SHA256_V362_INV040_043_044_CUTOFF', SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V362 OK: INV-040, INV-043, INV-044 activados con cutoff. Backend (phases.py + schemas) debe estar reiniciado para que nuevas sesiones cumplan.';
END
GO

SET NOEXEC OFF;
GO
