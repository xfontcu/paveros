-- =============================================================================
-- V356: GAP-C5 - work_instruction_version_id en phase_time_logs
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Auditoria 45 expertos GAP-C5 (Exp.8 IATF 16949 + Exp.43 VDA 6.3 P6.1):
--   Falta `work_instruction_version` en time log para demostrar que se trabajo
--   bajo la instruccion correcta en el momento del fallo.
--
-- ALCANCE V356 (solo BD - sin enforcement bloqueante todavia):
--   1. ALTER TABLE maintenance.phase_time_logs ADD work_instruction_version_id UNIQUEIDENTIFIER NULL.
--   2. FK a engineering.work_instruction_versions(id) WITH CHECK (trusted=1).
--   3. INV-040 con is_active=0 (espera V357 backend + V358 frontend + V359 enforcement).
--
-- IDEMPOTENCIA: IF NOT EXISTS en cada paso. Cada bloque DDL en su propio batch.
-- DDL en SQL Server hace auto-commit cuando NO esta dentro de una transaccion
-- explicita. Esta version NO abre transacciones manuales.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'356')
BEGIN
    PRINT 'V356 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) ADD COLUMN
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('maintenance.phase_time_logs')
      AND name = 'work_instruction_version_id'
)
BEGIN
    ALTER TABLE maintenance.phase_time_logs
        ADD work_instruction_version_id UNIQUEIDENTIFIER NULL;
    PRINT 'Columna maintenance.phase_time_logs.work_instruction_version_id añadida.';
END
ELSE
    PRINT 'Columna work_instruction_version_id ya existe.';
GO

-- (1b) Documentar la columna
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('maintenance.phase_time_logs')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID('maintenance.phase_time_logs'),'work_instruction_version_id','ColumnId')
      AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Version de instruccion de trabajo vigente cuando la sesion estaba abierta. FK a engineering.work_instruction_versions(id). VDA 6.3 P6.1 / IATF 16949: demuestra que se trabajo bajo la instruccion correcta en el momento de la fase. Sera obligatorio en V359 para sesiones no-training.',
        @level0type = N'SCHEMA', @level0name = N'maintenance',
        @level1type = N'TABLE',  @level1name = N'phase_time_logs',
        @level2type = N'COLUMN', @level2name = N'work_instruction_version_id';
    PRINT 'Documentacion MS_Description añadida.';
END
GO

-- (2) FK
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = N'FK_ptl_work_instruction_version'
      AND parent_object_id = OBJECT_ID('maintenance.phase_time_logs')
)
BEGIN
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT FK_ptl_work_instruction_version
        FOREIGN KEY (work_instruction_version_id)
        REFERENCES engineering.work_instruction_versions(id);
    PRINT 'FK_ptl_work_instruction_version creada (WITH CHECK = trusted).';
END
ELSE
    PRINT 'FK_ptl_work_instruction_version ya existe.';
GO

-- (3) INV-040 inactivo
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-040')
BEGIN
    INSERT INTO dbo.business_invariants (
        code, name, description, category, ers_section, biblia_reference,
        enforcement_mechanism, verification_query, violation_severity, is_active
    )
    VALUES (
        N'INV-040',
        N'Work instruction version vigente en phase_time_logs',
        N'maintenance.phase_time_logs.work_instruction_version_id sera obligatorio para sesiones no-training cerradas. Cierra GAP-C5 del Concilio 45 expertos (Exp.8 IATF 16949 + Exp.43 VDA 6.3 P6.1). V356 anade columna y FK; V357 anade soporte backend; V358 frontend; V359 activa enforcement.',
        N'compliance',
        N'GAP-C5',
        N'Concilio 45 expertos - Tribunal II',
        N'fk + trigger (V359)',
        N'SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.phase_time_logs'') AND name=''work_instruction_version_id'') AND EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=''FK_ptl_work_instruction_version'' AND is_not_trusted=0) THEN 0 ELSE 1 END',
        N'high',
        0
    );
    PRINT 'INV-040 creado con is_active=0.';
END
ELSE
    PRINT 'INV-040 ya existe.';
GO

-- (4) Registrar migracion
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'356')
BEGIN
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'356',
        N'V356_work_instruction_version_id_column.sql',
        N'SHA256_V356_GAP_C5_WI_VERSION',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );
    PRINT 'V356 OK: columna work_instruction_version_id + FK trusted + INV-040 (inactivo, espera V359).';
END
GO

SET NOEXEC OFF;
GO
