-- =============================================================================
-- V355: GAP-C4 - chr_snapshot_eur_hour estrictamente > 0
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Auditoria 45 expertos GAP-C4 (Exp.2 - Cientifico de Datos):
--   CHR_snapshot puede ser 0 sin mecanismo de fallback. Si rrhh.v_cet_por_empleado
--   devuelve NULL, el INSERT acepta chr_snapshot = 0. Operario con coste cero en OF.
--   Corrupcion financiera silenciosa.
--
-- HALLAZGO PREVIO (verificado contra SSMS):
--   - phase_time_logs.chr_snapshot_eur_hour es DECIMAL NOT NULL pero sin
--     CHECK estricto > 0 (solo machine_rate_snapshot >= 0).
--   - work_order_operation_staff, work_order_operations, work_orders,
--     time_entries, production_runs tambien tienen la columna (NULLABLE).
--   - 0 filas historicas con chr_snapshot <= 0 en TODAS las tablas (verificado).
--
-- ACCION:
--   1. ADD CHECK constraint `chr_snapshot_eur_hour > 0` en phase_time_logs
--      (NOT NULL, asi que CHECK simple).
--   2. ADD CHECK constraint `(chr_snapshot_eur_hour IS NULL OR chr_snapshot_eur_hour > 0)`
--      en las 5 tablas NULLABLE.
--   3. INSERT INV-039 con verification_query que detecte regresion.
--   4. WITH CHECK (no NOCHECK), garantizando trusted=1 → respeta INV-032.
--
-- IDEMPOTENCIA: comprobar IF NOT EXISTS en sys.check_constraints por nombre.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'355')
BEGIN
    PRINT 'V355 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

BEGIN TRY
    BEGIN TRANSACTION;

    -- (1) maintenance.phase_time_logs (NOT NULL)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_ptl_chr_snapshot_strict_positive'
          AND parent_object_id = OBJECT_ID('maintenance.phase_time_logs')
    )
    BEGIN
        ALTER TABLE maintenance.phase_time_logs
            ADD CONSTRAINT CK_ptl_chr_snapshot_strict_positive
            CHECK (chr_snapshot_eur_hour > 0);
        PRINT 'CK_ptl_chr_snapshot_strict_positive creada.';
    END

    -- (2) maintenance.work_order_operation_staff (NULLABLE)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_woos_chr_snapshot_strict_positive'
          AND parent_object_id = OBJECT_ID('maintenance.work_order_operation_staff')
    )
    BEGIN
        ALTER TABLE maintenance.work_order_operation_staff
            ADD CONSTRAINT CK_woos_chr_snapshot_strict_positive
            CHECK (chr_snapshot_eur_hour IS NULL OR chr_snapshot_eur_hour > 0);
        PRINT 'CK_woos_chr_snapshot_strict_positive creada.';
    END

    -- (3) maintenance.work_order_operations (NULLABLE)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_woo_chr_snapshot_strict_positive'
          AND parent_object_id = OBJECT_ID('maintenance.work_order_operations')
    )
    BEGIN
        ALTER TABLE maintenance.work_order_operations
            ADD CONSTRAINT CK_woo_chr_snapshot_strict_positive
            CHECK (chr_snapshot_eur_hour IS NULL OR chr_snapshot_eur_hour > 0);
        PRINT 'CK_woo_chr_snapshot_strict_positive creada.';
    END

    -- (4) maintenance.work_orders (NULLABLE)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_wo_chr_snapshot_strict_positive'
          AND parent_object_id = OBJECT_ID('maintenance.work_orders')
    )
    BEGIN
        ALTER TABLE maintenance.work_orders
            ADD CONSTRAINT CK_wo_chr_snapshot_strict_positive
            CHECK (chr_snapshot_eur_hour IS NULL OR chr_snapshot_eur_hour > 0);
        PRINT 'CK_wo_chr_snapshot_strict_positive creada.';
    END

    -- (5) production.time_entries (NULLABLE)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_te_chr_snapshot_strict_positive'
          AND parent_object_id = OBJECT_ID('production.time_entries')
    )
    BEGIN
        ALTER TABLE production.time_entries
            ADD CONSTRAINT CK_te_chr_snapshot_strict_positive
            CHECK (chr_snapshot_eur_hour IS NULL OR chr_snapshot_eur_hour > 0);
        PRINT 'CK_te_chr_snapshot_strict_positive creada.';
    END

    -- (6) production.production_runs (NULLABLE)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_pr_chr_snapshot_strict_positive'
          AND parent_object_id = OBJECT_ID('production.production_runs')
    )
    BEGIN
        ALTER TABLE production.production_runs
            ADD CONSTRAINT CK_pr_chr_snapshot_strict_positive
            CHECK (chr_snapshot_eur_hour IS NULL OR chr_snapshot_eur_hour > 0);
        PRINT 'CK_pr_chr_snapshot_strict_positive creada.';
    END

    -- (7) Invariante INV-039
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-039')
    BEGIN
        INSERT INTO dbo.business_invariants (
            code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active
        )
        VALUES (
            N'INV-039',
            N'CHR snapshot estrictamente positivo',
            N'chr_snapshot_eur_hour debe ser > 0 (no 0, no negativo, no NULL en phase_time_logs). Si v_cet_por_empleado devuelve NULL/0 el calculo de coste queda corrupto silenciosamente. Cierra GAP-C4 del Concilio 45 expertos (Exp.2 - calidad del dato de entrada).',
            N'compliance',
            N'GAP-C4',
            N'Concilio 45 expertos - Tribunal II',
            N'check_constraint + verification_query',
            N'SELECT (SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM maintenance.work_order_operation_staff WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM maintenance.work_order_operations WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM maintenance.work_orders WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM production.time_entries WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM production.production_runs WHERE chr_snapshot_eur_hour <= 0)',
            N'critical',
            1
        );
        PRINT 'INV-039 creado.';
    END

    -- Registrar la migracion
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'355',
        N'V355_chr_snapshot_strict_positive.sql',
        N'SHA256_V355_GAP_C4_CHR_POSITIVE',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );

    COMMIT TRANSACTION;
    PRINT 'V355 OK: 6 CHECK constraints creados + INV-039. GAP-C4 (CHR > 0) cerrado.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @err NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @sev INT = ERROR_SEVERITY();
    DECLARE @st INT = ERROR_STATE();
    RAISERROR(@err, @sev, @st);
END CATCH;
GO

SET NOEXEC OFF;
GO
