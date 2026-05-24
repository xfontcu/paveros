-- =============================================================================
-- V357: Cerrar GAP-H1 + H3 + H4 + H5 + H6 (5 HIGH del Concilio 45 expertos)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
--
-- GAPs cubiertos:
--   GAP-H1 (Exp.13): separacion setup/first_piece/production en time logs.
--   GAP-H3 (Exp.26,45): estimated_source en of_component_phases.
--   GAP-H4 (Exp.34): parts_produced_count en phase_time_logs.
--   GAP-H5 (Exp.27): interruption_type estructurado (no texto libre).
--   GAP-H6 (Exp.32): is_disputed + dispute_reason en phase_time_logs.
--
-- ALCANCE V357 (BD solo, sin enforcement bloqueante):
--   1. ADD COLUMN phase_segment_type NVARCHAR(20) NULL + CHECK lista cerrada.
--   2. ADD COLUMN parts_produced_count INT NULL + CHECK >= 0.
--   3. ADD COLUMN parts_scrap_count INT NULL + CHECK >= 0 (consistente con OMS).
--   4. ADD COLUMN interruption_type NVARCHAR(40) NULL + CHECK lista cerrada.
--   5. ADD COLUMN is_disputed BIT NOT NULL DEFAULT 0.
--   6. ADD COLUMN dispute_reason NVARCHAR(500) NULL.
--   7. ADD COLUMN disputed_at DATETIME2 NULL.
--   8. ADD COLUMN disputed_by UNIQUEIDENTIFIER NULL.
--   9. ADD COLUMN estimated_source NVARCHAR(20) NULL en of_component_phases + CHECK lista.
--   10. CHECK constraint dispute coherencia: si is_disputed=1, reason+by+at NOT NULL.
--   11. INV-041 (segment_type), INV-042 (estimated_source), INV-043 (parts_count),
--       INV-044 (interruption_type), INV-045 (dispute coherencia). Todos is_active=0
--       hasta que el flujo (backend/frontend) los pueble. Se activan en V362.
--
-- IDEMPOTENCIA: IF NOT EXISTS en cada columna y CHECK. DDL auto-commit.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'357')
BEGIN
    PRINT 'V357 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- ============================================================================
-- maintenance.phase_time_logs
-- ============================================================================

-- (1) phase_segment_type (H1)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='phase_segment_type')
BEGIN
    ALTER TABLE maintenance.phase_time_logs
        ADD phase_segment_type NVARCHAR(20) NULL;
    PRINT 'phase_segment_type añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_phase_segment_type' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
BEGIN
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_phase_segment_type
        CHECK (phase_segment_type IS NULL OR phase_segment_type IN
            (N'setup', N'first_piece', N'production', N'idle', N'changeover', N'inspection', N'cleanup'));
    PRINT 'CK_ptl_phase_segment_type creada.';
END
GO

-- (2) parts_produced_count (H4)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='parts_produced_count')
BEGIN
    ALTER TABLE maintenance.phase_time_logs ADD parts_produced_count INT NULL;
    PRINT 'parts_produced_count añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_parts_produced_nonneg' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
BEGIN
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_parts_produced_nonneg
        CHECK (parts_produced_count IS NULL OR parts_produced_count >= 0);
END
GO

-- (3) parts_scrap_count
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='parts_scrap_count')
BEGIN
    ALTER TABLE maintenance.phase_time_logs ADD parts_scrap_count INT NULL;
    PRINT 'parts_scrap_count añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_parts_scrap_nonneg' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
BEGIN
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_parts_scrap_nonneg
        CHECK (parts_scrap_count IS NULL OR parts_scrap_count >= 0);
END
GO

-- (4) interruption_type (H5)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='interruption_type')
BEGIN
    ALTER TABLE maintenance.phase_time_logs ADD interruption_type NVARCHAR(40) NULL;
    PRINT 'interruption_type añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_interruption_type' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
BEGIN
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_interruption_type
        CHECK (interruption_type IS NULL OR interruption_type IN
            (N'maintenance_unplanned', N'maintenance_planned', N'tooling_change',
             N'material_shortage', N'quality_issue', N'machine_breakdown',
             N'operator_break', N'shift_change', N'meeting', N'training',
             N'safety_incident', N'changeover', N'other'));
    PRINT 'CK_ptl_interruption_type creada.';
END
GO

-- (5) is_disputed + dispute_reason + disputed_at + disputed_by (H6)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='is_disputed')
BEGIN
    ALTER TABLE maintenance.phase_time_logs
        ADD is_disputed BIT NOT NULL CONSTRAINT DF_ptl_is_disputed DEFAULT (0);
    PRINT 'is_disputed añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='dispute_reason')
BEGIN
    ALTER TABLE maintenance.phase_time_logs ADD dispute_reason NVARCHAR(500) NULL;
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='disputed_at')
BEGIN
    ALTER TABLE maintenance.phase_time_logs ADD disputed_at DATETIME2 NULL;
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='disputed_by')
BEGIN
    ALTER TABLE maintenance.phase_time_logs ADD disputed_by UNIQUEIDENTIFIER NULL;
END
GO

-- (5b) coherencia dispute: si is_disputed=1, reason+by+at NOT NULL
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_dispute_coherence' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
BEGIN
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_dispute_coherence
        CHECK (
            is_disputed = 0
            OR (dispute_reason IS NOT NULL AND disputed_at IS NOT NULL AND disputed_by IS NOT NULL)
        );
    PRINT 'CK_ptl_dispute_coherence creada.';
END
GO

-- ============================================================================
-- maintenance.of_component_phases
-- ============================================================================

-- (6) estimated_source (H3)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.of_component_phases') AND name='estimated_source')
BEGIN
    ALTER TABLE maintenance.of_component_phases ADD estimated_source NVARCHAR(20) NULL;
    PRINT 'estimated_source añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ofcp_estimated_source' AND parent_object_id=OBJECT_ID('maintenance.of_component_phases'))
BEGIN
    ALTER TABLE maintenance.of_component_phases WITH CHECK
        ADD CONSTRAINT CK_ofcp_estimated_source
        CHECK (estimated_source IS NULL OR estimated_source IN
            (N'visi_cam', N'manual', N'mtm', N'historical_avg', N'ai_prediction', N'subcontracted'));
    PRINT 'CK_ofcp_estimated_source creada.';
END
GO

-- ============================================================================
-- Documentacion MS_Description (gate INV-DOC-100)
-- ============================================================================

DECLARE @cols TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @cols(sch, tbl, col, descr) VALUES
(N'maintenance', N'phase_time_logs', N'phase_segment_type', N'Tipo de segmento temporal del log: setup, first_piece, production, idle, changeover, inspection, cleanup. Cierra GAP-H1 (Exp.13 - causa raiz por separacion de tiempos).'),
(N'maintenance', N'phase_time_logs', N'parts_produced_count', N'Piezas producidas durante el log (validacion vs PLC counter). Cierra GAP-H4 (Exp.34 - estabilidad del proceso).'),
(N'maintenance', N'phase_time_logs', N'parts_scrap_count', N'Piezas scrap (rechazo) durante el log.'),
(N'maintenance', N'phase_time_logs', N'interruption_type', N'Tipo estructurado de interrupcion (mantenimiento, tooling, calidad, etc.). Cierra GAP-H5 (Exp.27 - texto libre a categorias).'),
(N'maintenance', N'phase_time_logs', N'is_disputed', N'Sesion disputada por operario por desacuerdo con datos. Cierra GAP-H6 (Exp.32 - empoderamiento operario).'),
(N'maintenance', N'phase_time_logs', N'dispute_reason', N'Motivo de disputa en texto libre.'),
(N'maintenance', N'phase_time_logs', N'disputed_at', N'Timestamp de la disputa.'),
(N'maintenance', N'phase_time_logs', N'disputed_by', N'Operario que registro la disputa.'),
(N'maintenance', N'of_component_phases', N'estimated_source', N'Origen del estimated_minutes: visi_cam (autom), manual (subjetivo), mtm (estandar), historical_avg, ai_prediction, subcontracted. Cierra GAP-H3 (Exp.26,45 - calidad del denominador de eficiencia).');

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @descr NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col, descr FROM @cols;
OPEN c;
FETCH NEXT FROM c INTO @sch, @tbl, @col, @descr;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.extended_properties
        WHERE major_id = OBJECT_ID(@sch + N'.' + @tbl)
          AND minor_id = COLUMNPROPERTY(OBJECT_ID(@sch + N'.' + @tbl), @col, 'ColumnId')
          AND name = 'MS_Description'
    )
    BEGIN
        DECLARE @descr_sv SQL_VARIANT = CAST(@descr AS NVARCHAR(3750));
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description', @value = @descr_sv,
            @level0type = N'SCHEMA', @level0name = @sch,
            @level1type = N'TABLE',  @level1name = @tbl,
            @level2type = N'COLUMN', @level2name = @col;
    END
    FETCH NEXT FROM c INTO @sch, @tbl, @col, @descr;
END
CLOSE c; DEALLOCATE c;
PRINT 'MS_Description añadida a las 9 columnas nuevas.';
GO

-- ============================================================================
-- INV-041 a INV-045 (inactivos hasta poblacion desde flujo)
-- ============================================================================

DECLARE @new_invs TABLE (code NVARCHAR(20), nombre NVARCHAR(200), descr NVARCHAR(MAX), gap NVARCHAR(20), vq NVARCHAR(MAX), sev NVARCHAR(20));
INSERT INTO @new_invs VALUES
(N'INV-041', N'Segmentos temporales tipificados',
 N'Toda fila de phase_time_logs cerrada (ended_at NOT NULL) debe tener phase_segment_type NOT NULL. Cierra GAP-H1.',
 N'GAP-H1',
 N'SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL AND phase_segment_type IS NULL AND ISNULL(is_training_session,0)=0',
 N'high'),
(N'INV-042', N'Estimated_source en of_component_phases',
 N'of_component_phases.estimated_minutes IS NOT NULL debe tener estimated_source NOT NULL para separar VISI_CAM de manual. Cierra GAP-H3.',
 N'GAP-H3',
 N'SELECT COUNT(*) FROM maintenance.of_component_phases WHERE estimated_minutes IS NOT NULL AND estimated_source IS NULL',
 N'high'),
(N'INV-043', N'parts_produced_count en phase_time_logs',
 N'phase_time_logs cerrados (ended_at NOT NULL, no-training) deberian tener parts_produced_count NOT NULL para validar coherencia con PLC. Cierra GAP-H4.',
 N'GAP-H4',
 N'SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL AND ISNULL(is_training_session,0)=0 AND parts_produced_count IS NULL AND phase_segment_type = ''production''',
 N'high'),
(N'INV-044', N'interruption_type estructurado',
 N'Si checkout_reason indica interrupcion no normal, interruption_type debe estar poblado. Cierra GAP-H5.',
 N'GAP-H5',
 N'SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL AND checkout_reason IN (''machine_issue'', ''maintenance_pause'') AND interruption_type IS NULL',
 N'high'),
(N'INV-045', N'Dispute coherence',
 N'is_disputed=1 implica reason+by+at NOT NULL (enforce por CHECK constraint). Cierra GAP-H6.',
 N'GAP-H6',
 N'SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE is_disputed = 1 AND (dispute_reason IS NULL OR disputed_by IS NULL OR disputed_at IS NULL)',
 N'high');

INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
SELECT n.code, n.nombre, n.descr, N'compliance', n.gap, N'Concilio 45 expertos', N'check + vq', n.vq, n.sev, 0
FROM @new_invs n
WHERE NOT EXISTS (SELECT 1 FROM dbo.business_invariants bi WHERE bi.code = n.code);

PRINT 'INV-041 a INV-045 creados (is_active=0 hasta que flujo los pueble).';
GO

-- ============================================================================
-- Registrar migracion
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'357')
BEGIN
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'357',
        N'V357_close_high_gaps_h1_h3_h4_h5_h6.sql',
        N'SHA256_V357_HIGH_5GAPS',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );
    PRINT 'V357 OK: 9 columnas + 5 CHECKs + INV-041..045 (inactivos). GAPs H1, H3, H4, H5, H6 cerrados en BD.';
END
GO

SET NOEXEC OFF;
GO
