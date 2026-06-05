-- =============================================================================
-- V364: M7 data_quality_flag + adoption_period_marker inline
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Cierra GAP-M7 (Exp.41 — Gobernanza IA, ISO/IEC 30186): los modelos IA
-- necesitan filtrar datos de calidad sospechosa (periodo de adopcion, sensores
-- defectuosos, etc.) sin JOIN a la tabla separada quality_flags.
--
-- INV-049 verifica que las 2 columnas inline existen en PTL y OMS.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'364')
BEGIN
    PRINT 'V364 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) maintenance.phase_time_logs
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='data_quality_flag')
    ALTER TABLE maintenance.phase_time_logs
        ADD data_quality_flag TINYINT NOT NULL
            CONSTRAINT DF_ptl_data_quality_flag DEFAULT 0;
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_dq_flag' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_dq_flag CHECK (data_quality_flag BETWEEN 0 AND 3);
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='adoption_period_marker')
    ALTER TABLE maintenance.phase_time_logs
        ADD adoption_period_marker BIT NOT NULL
            CONSTRAINT DF_ptl_adoption_marker DEFAULT 0;
GO

-- (2) production.operator_machine_sessions
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='data_quality_flag')
    ALTER TABLE production.operator_machine_sessions
        ADD data_quality_flag TINYINT NOT NULL
            CONSTRAINT DF_oms_data_quality_flag DEFAULT 0;
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_oms_dq_flag' AND parent_object_id=OBJECT_ID('production.operator_machine_sessions'))
    ALTER TABLE production.operator_machine_sessions WITH CHECK
        ADD CONSTRAINT CK_oms_dq_flag CHECK (data_quality_flag BETWEEN 0 AND 3);
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='adoption_period_marker')
    ALTER TABLE production.operator_machine_sessions
        ADD adoption_period_marker BIT NOT NULL
            CONSTRAINT DF_oms_adoption_marker DEFAULT 0;
GO

-- (3) MS_Description (4 columnas)
DECLARE @docs TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @docs VALUES
('maintenance','phase_time_logs','data_quality_flag',     N'0=OK, 1=SUSPECT (revisar), 2=INVALID (no usar en modelos), 3=ADOPTION_PERIOD (excluir de entrenamiento IA). Cierra GAP-M7 (Exp.41 ISO/IEC 30186).'),
('maintenance','phase_time_logs','adoption_period_marker',N'TRUE indica que la fila pertenece al periodo de adopcion del sistema (ruido en datos). Los modelos IA deben excluir estas filas del entrenamiento. GAP-M7.'),
('production','operator_machine_sessions','data_quality_flag',     N'0=OK, 1=SUSPECT, 2=INVALID, 3=ADOPTION_PERIOD. Espejo de phase_time_logs.data_quality_flag. GAP-M7.'),
('production','operator_machine_sessions','adoption_period_marker',N'TRUE = filas del periodo de adopcion. GAP-M7.');

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @descr NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col, descr FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @sch, @tbl, @col, @descr;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
                   WHERE major_id=OBJECT_ID(@sch+'.'+@tbl)
                     AND minor_id=COLUMNPROPERTY(OBJECT_ID(@sch+'.'+@tbl), @col, 'ColumnId')
                     AND name='MS_Description')
    BEGIN
        DECLARE @sv SQL_VARIANT = CAST(@descr AS NVARCHAR(3750));
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description', @value=@sv,
            @level0type=N'SCHEMA', @level0name=@sch,
            @level1type=N'TABLE',  @level1name=@tbl,
            @level2type=N'COLUMN', @level2name=@col;
    END
    FETCH NEXT FROM c INTO @sch, @tbl, @col, @descr;
END
CLOSE c; DEALLOCATE c;
PRINT 'MS_Description añadida a las 4 columnas nuevas.';
GO

-- (4) Invariante INV-049
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-049')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-049', N'data_quality_flag inline en PTL y OMS',
            N'phase_time_logs y operator_machine_sessions deben tener data_quality_flag (TINYINT 0-3) y adoption_period_marker (BIT) inline para filtrado rapido de datos IA. Cierra GAP-M7 (Exp.41 - ISO/IEC 30186 gobernanza IA).',
            N'compliance', N'GAP-M7', N'Concilio 45 expertos / ISO/IEC 30186', N'columnas + verification_query',
            N'SELECT 4 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.phase_time_logs'') AND name IN (''data_quality_flag'',''adoption_period_marker'')) - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(''production.operator_machine_sessions'') AND name IN (''data_quality_flag'',''adoption_period_marker''))',
            N'medium', 1);
GO

PRINT 'INV-049 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'364')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'364', N'V364_m7_data_quality_flag_inline.sql', N'SHA256_V364_M7_DQ_FLAG',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V364 OK: data_quality_flag + adoption_period_marker en PTL+OMS, INV-049 activo.';
END
GO

SET NOEXEC OFF;
GO
