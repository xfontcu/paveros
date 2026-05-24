-- =============================================================================
-- V374: M1 (parcial) — dst_offset en PTL y OMS
-- =============================================================================
-- Cierra GAP-M1 (Exp.23 Arqueologo de Datos): "Legibilidad 2075. DATETIME2(0)
-- insuficiente para correlacionar con PLC en milisegundos. Sin dst_offset/timezone."
--
-- Decision arquitectonica documentada:
--   - phase_time_logs.started_at / ended_at quedan en DATETIME2(0) (segundos).
--     Justificacion: granularidad humana (operario, no PLC).
--   - operator_machine_sessions.started_at / ended_at quedan en DATETIME2(7).
--     Justificacion: correlacion sub-milisegundo con eventos PLC.
--   - Ambas tablas reciben dst_offset SMALLINT NOT NULL DEFAULT 0 (minutos
--     desde UTC, rango ±840 = 14h cubre todos los husos horarios mundiales).
--
-- INV-057 estructural verifica dst_offset existe en ambas tablas.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'374')
BEGIN
    PRINT 'V374 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) dst_offset en phase_time_logs
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='dst_offset')
    ALTER TABLE maintenance.phase_time_logs
        ADD dst_offset SMALLINT NOT NULL
            CONSTRAINT DF_ptl_dst_offset DEFAULT 0;
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_dst_offset' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_dst_offset
        CHECK (dst_offset BETWEEN -840 AND 840);
GO

-- (2) dst_offset en operator_machine_sessions
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='dst_offset')
    ALTER TABLE production.operator_machine_sessions
        ADD dst_offset SMALLINT NOT NULL
            CONSTRAINT DF_oms_dst_offset DEFAULT 0;
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_oms_dst_offset' AND parent_object_id=OBJECT_ID('production.operator_machine_sessions'))
    ALTER TABLE production.operator_machine_sessions WITH CHECK
        ADD CONSTRAINT CK_oms_dst_offset
        CHECK (dst_offset BETWEEN -840 AND 840);
GO

PRINT 'dst_offset creado en phase_time_logs y operator_machine_sessions.';
GO

-- (3) MS_Description en las 2 columnas nuevas
DECLARE @docs TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @docs VALUES
('maintenance','phase_time_logs','dst_offset', N'Offset en minutos desde UTC en el momento del log. Rango ±840 (incluye todos los husos + DST). Cierra GAP-M1 (Exp.23 Legibilidad 2075).'),
('production','operator_machine_sessions','dst_offset', N'Offset en minutos desde UTC en el momento del fichaje. Rango ±840. Cierra GAP-M1.');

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
PRINT 'MS_Description añadida a dst_offset.';
GO

-- (4) INV-057
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-057')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-057', N'dst_offset en tablas temporales criticas',
            N'phase_time_logs y operator_machine_sessions deben tener dst_offset SMALLINT NOT NULL para que cualquier auditor en 2075 pueda reconstruir el huso horario real del evento. Cierra GAP-M1 (Exp.23).',
            N'compliance', N'GAP-M1', N'Concilio 45 expertos', N'columnas',
            N'SELECT 2 - (SELECT COUNT(*) FROM sys.columns WHERE object_id IN (OBJECT_ID(''maintenance.phase_time_logs''), OBJECT_ID(''production.operator_machine_sessions'')) AND name=''dst_offset'')',
            N'medium', 1);
GO

PRINT 'INV-057 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'374')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'374', N'V374_m1_dst_offset_in_time_tables.sql', N'SHA256_V374_M1_DST',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V374 OK: dst_offset + INV-057.';
END
GO

SET NOEXEC OFF;
GO
