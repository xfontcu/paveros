-- =============================================================================
-- V373: R3 — Procedure rrhh.sp_offboard_employee (workflow completo)
-- =============================================================================
-- Regresion V26 (Exp.31 RRHH / Capital Humano):
--   En V26 el offboarding de un experto disparaba automáticamente:
--     1. Plan de transferencia de conocimiento
--     2. Cierre de sesiones OMS abiertas
--     3. Revocación de badges
--     4. Registro en chr_events
--     5. Desactivación final del staff
--   V27 conserva las piezas (plan_generator + offboarding_check trigger) pero
--   falta el SP orquestador. V373 lo provee.
--
-- Uso:
--   EXEC rrhh.sp_offboard_employee
--        @staff_id = '<uuid>', @company_id = '<uuid>',
--        @transfer_seniority_threshold = 3, @dry_run = 0;
--
-- Si @dry_run = 1, solo informa qué haría sin tocar nada.
-- El trigger preexistente TR_staff_offboarding_check sigue bloqueando si hay
-- transferencias pendientes — este SP las completa o documenta para no chocar.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'373')
BEGIN
    PRINT 'V373 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

CREATE OR ALTER PROCEDURE rrhh.sp_offboard_employee
    @staff_id   UNIQUEIDENTIFIER,
    @company_id UNIQUEIDENTIFIER,
    @transfer_seniority_threshold INT = 3,
    @dry_run    BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        -- (0) Validacion
        IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @staff_id AND company_id = @company_id)
        BEGIN
            RAISERROR(N'staff_id no existe en la empresa indicada.', 16, 1);
            RETURN;
        END

        IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @staff_id AND is_active = 1)
        BEGIN
            RAISERROR(N'staff ya esta inactivo. Nada que hacer.', 16, 1);
            RETURN;
        END

        DECLARE @oms_open INT, @badges_active INT, @sessions_closed INT = 0, @badges_revoked INT = 0;
        SELECT @oms_open = COUNT(*) FROM production.operator_machine_sessions
            WHERE operator_id = @staff_id AND ended_at IS NULL AND is_active = 1;
        SELECT @badges_active = COUNT(*) FROM rrhh.staff_badges
            WHERE staff_id = @staff_id AND is_active = 1;

        PRINT N'== sp_offboard_employee ==';
        PRINT CONCAT(N'  staff_id=', CAST(@staff_id AS NVARCHAR(36)));
        PRINT CONCAT(N'  OMS sesiones abiertas: ', @oms_open);
        PRINT CONCAT(N'  badges activos: ', @badges_active);
        PRINT CONCAT(N'  dry_run: ', @dry_run);

        IF @dry_run = 1
        BEGIN
            PRINT N'(dry_run) NO se aplican cambios. Use @dry_run=0 para ejecutar.';
            RETURN;
        END

        BEGIN TRANSACTION;

        -- (1) Generar plan de transferencia si no existe (delega al SP existente)
        EXEC rrhh.sp_generate_knowledge_transfer_plan
            @company_id = @company_id,
            @seniority_years = @transfer_seniority_threshold,
            @dry_run = 0;

        -- (2) Cerrar sesiones OMS abiertas marcandolas zombie cerradas por sistema
        UPDATE production.operator_machine_sessions
        SET ended_at = SYSUTCDATETIME(),
            operator_checkout_at = SYSUTCDATETIME(),
            is_zombie = 1,
            zombie_detected_at = SYSUTCDATETIME(),
            zombie_closed_by_system = 1,
            modified_at = SYSUTCDATETIME()
        WHERE operator_id = @staff_id
          AND ended_at IS NULL
          AND is_active = 1;
        SET @sessions_closed = @@ROWCOUNT;

        -- (3) Revocar badges activos
        UPDATE rrhh.staff_badges
        SET is_active = 0,
            modified_at = SYSUTCDATETIME()
        WHERE staff_id = @staff_id AND is_active = 1;
        SET @badges_revoked = @@ROWCOUNT;

        -- (4) Registro en chr_events
        -- event_type valido: 'tool_returned' es el mas cercano a "offboarding";
        -- alternativa: usar 'other' con descripcion clara
        INSERT INTO rrhh.chr_events
            (id, staff_id, event_type, event_date, description, company_id, created_at)
        SELECT
            NEWID(),
            @staff_id,
            'other',
            CAST(SYSUTCDATETIME() AS DATE),
            N'Offboarding ejecutado por sp_offboard_employee V373 — sesiones cerradas: '
                + CAST(@sessions_closed AS NVARCHAR(10))
                + N', badges revocados: ' + CAST(@badges_revoked AS NVARCHAR(10)),
            @company_id,
            SYSUTCDATETIME()
        WHERE EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('rrhh.chr_events'))
          AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('rrhh.chr_events') AND name = 'event_date');

        -- (5) Marcar staff inactivo (el trigger TR_staff_offboarding_check valida)
        UPDATE box00_adn.staff
        SET is_active = 0,
            modified_at = SYSUTCDATETIME()
        WHERE id = @staff_id;

        COMMIT TRANSACTION;

        PRINT N'== Offboarding completado ==';
        PRINT CONCAT(N'  sesiones cerradas: ', @sessions_closed);
        PRINT CONCAT(N'  badges revocados: ', @badges_revoked);

        SELECT @staff_id AS staff_id, @sessions_closed AS sessions_closed,
               @badges_revoked AS badges_revoked, N'COMPLETED' AS result;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF OBJECT_ID('dbo.sp_error_log','U') IS NOT NULL
            INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
            VALUES ('rrhh', 'sp_offboard_employee', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        ;THROW;
    END CATCH;
END;
GO

PRINT 'SP rrhh.sp_offboard_employee creado.';
GO

-- INV-056
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-056')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-056', N'Offboarding workflow automatizado',
            N'rrhh.sp_offboard_employee orquesta: plan transferencia + cierre sesiones OMS + revocar badges + chr_events + desactivar staff. Cierra Regresion V26 R3 (Exp.31 RRHH).',
            N'compliance', N'R3', N'Biblia V26 / Concilio 45 expertos', N'stored_procedure',
            N'SELECT CASE WHEN OBJECT_ID(''rrhh.sp_offboard_employee'',''P'') IS NULL THEN 1 ELSE 0 END',
            N'medium', 1);
GO

PRINT 'INV-056 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'373')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'373', N'V373_r3_sp_offboard_employee.sql', N'SHA256_V373_R3',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V373 OK: sp_offboard_employee + INV-056.';
END
GO

SET NOEXEC OFF;
GO
