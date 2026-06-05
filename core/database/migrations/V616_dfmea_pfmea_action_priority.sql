-- =============================================================================
-- V616 — DFMEA/PFMEA FK + Action Priority AIAG-VDA (TOP #7 Concilio)
-- =============================================================================
-- Concilio TOP #7: AIAG-VDA PFMEA 2019 (1ª edición) introduce Action Priority
-- (AP) como sustituto del RPN clásico. El AP (H/M/L) se determina por la
-- combinación de Severity × Occurrence × Detection según la tabla AP AIAG-VDA.
-- RPN se mantiene como COLUMNA CALCULADA PERSISTIDA para compatibilidad legacy.
--
-- AIAG-VDA PFMEA 2019 §5: AP es el criterio principal de priorización.
-- IEC 60812:2018 §9: FMECA (Failure Mode, Effects & Criticality Analysis).
--
-- COLUMNAS AÑADIDAS a engineering.die_components:
--   dfmea_row_id      — FK futura a engineering.dfmea_rows (si se crea)
--   pfmea_row_id      — FK futura a engineering.pfmea_rows (si se crea)
--   fmeca_severity    — gravedad del efecto (1-10, AIAG-VDA §5.4)
--   fmeca_occurrence  — frecuencia de ocurrencia (1-10, AIAG-VDA §5.5)
--   fmeca_detection   — capacidad de detección (1-10, AIAG-VDA §5.6)
--   action_priority   — H/M/L según tabla AP AIAG-VDA 2019
--   rpn_calculated    — PERSISTED = severity × occurrence × detection (legacy)
--
-- INVARIANTE: INV-COMP-FMECA-AP-CONSISTENT
--   Si severity >= 7 entonces action_priority debe ser 'H' (safety/regulatory).
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V616 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. dfmea_row_id ────────────────────────────────────────────────────────
-- FK suave (sin REFERENCES): la tabla engineering.dfmea_rows puede no existir
-- aún. Se añade sólo la columna; el FK se formalizará cuando se cree la tabla
-- en un sprint posterior (Sprint H1B o H2).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'dfmea_row_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD dfmea_row_id UNIQUEIDENTIFIER NULL;
    PRINT '  [F1] dfmea_row_id añadida (FK futura a engineering.dfmea_rows)';
END
ELSE PRINT '  [F1] dfmea_row_id ya existía';
GO

-- ─── F2. pfmea_row_id ────────────────────────────────────────────────────────
-- Ídem para PFMEA (Process FMEA). Una fila PFMEA puede vincularse a varios
-- componentes (relación N:1 componente→fila PFMEA).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'pfmea_row_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD pfmea_row_id UNIQUEIDENTIFIER NULL;
    PRINT '  [F2] pfmea_row_id añadida (FK futura a engineering.pfmea_rows)';
END
ELSE PRINT '  [F2] pfmea_row_id ya existía';
GO

-- ─── F3. fmeca_severity ──────────────────────────────────────────────────────
-- Severity (S): 10 = peligro sin aviso, 1 = sin efecto.
-- AIAG-VDA PFMEA 2019 Tabla 5-6. S=9/10 implica AP=H siempre.
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'fmeca_severity'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD fmeca_severity INT NULL
            CONSTRAINT CK_die_components_fmeca_severity
                CHECK (fmeca_severity BETWEEN 1 AND 10);
    PRINT '  [F3] fmeca_severity añadida (CK 1-10)';
END
ELSE PRINT '  [F3] fmeca_severity ya existía';
GO

-- ─── F4. fmeca_occurrence ────────────────────────────────────────────────────
-- Occurrence (O): 10 = fallo inevitable, 1 = casi imposible.
-- AIAG-VDA PFMEA 2019 Tabla 5-7.
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'fmeca_occurrence'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD fmeca_occurrence INT NULL
            CONSTRAINT CK_die_components_fmeca_occurrence
                CHECK (fmeca_occurrence BETWEEN 1 AND 10);
    PRINT '  [F4] fmeca_occurrence añadida (CK 1-10)';
END
ELSE PRINT '  [F4] fmeca_occurrence ya existía';
GO

-- ─── F5. fmeca_detection ─────────────────────────────────────────────────────
-- Detection (D): 10 = no detectable, 1 = detección casi segura.
-- Nota: escala INVERTIDA respecto a S y O (10 = peor, 1 = mejor).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'fmeca_detection'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD fmeca_detection INT NULL
            CONSTRAINT CK_die_components_fmeca_detection
                CHECK (fmeca_detection BETWEEN 1 AND 10);
    PRINT '  [F5] fmeca_detection añadida (CK 1-10)';
END
ELSE PRINT '  [F5] fmeca_detection ya existía';
GO

-- ─── F6. action_priority ─────────────────────────────────────────────────────
-- Action Priority AIAG-VDA 2019: H (High) / M (Medium) / L (Low).
-- Sustituye el umbral RPN como criterio de acción. Se determina por la
-- tabla AP del estándar, NO por fórmula simple. La IA local recomienda AP
-- basándose en las tablas AIAG-VDA (no se calcula como columna computed).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'action_priority'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD action_priority VARCHAR(1) NULL
            CONSTRAINT CK_die_components_action_priority
                CHECK (action_priority IN ('H','M','L'));
    PRINT '  [F6] action_priority añadida (CK H/M/L)';
END
ELSE PRINT '  [F6] action_priority ya existía';
GO

-- ─── F7. rpn_calculated (COMPUTED PERSISTED) ─────────────────────────────────
-- RPN = S × O × D. Rango 1-1000. Se mantiene para compatibilidad con auditorías
-- legacy AIAG-1994. AIAG-VDA 2019 lo desaconseja como único criterio.
-- PERSISTED: se calcula una sola vez en INSERT/UPDATE y se indexa.
-- Nota: si alguno de los tres factores es NULL el RPN resulta NULL (correcto).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'rpn_calculated'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD rpn_calculated AS (
            CAST(fmeca_severity   AS INT)
          * CAST(fmeca_occurrence AS INT)
          * CAST(fmeca_detection  AS INT)
        ) PERSISTED;
    PRINT '  [F7] rpn_calculated (COMPUTED PERSISTED S×O×D) añadida';
END
ELSE PRINT '  [F7] rpn_calculated ya existía';
GO

-- ─── F8. Índices ─────────────────────────────────────────────────────────────
-- F8a. Índice por action_priority para dashboards de priorización
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_action_priority'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_action_priority
        ON engineering.die_components(action_priority, fmeca_severity)
        INCLUDE (rpn_calculated, pfmea_row_id, dfmea_row_id)
        WHERE action_priority IS NOT NULL;
    PRINT '  [F8a] IX_die_components_action_priority creado';
END
ELSE PRINT '  [F8a] IX_die_components_action_priority ya existía';
GO

-- F8b. Índice para buscar filas DFMEA/PFMEA vinculadas (lookup inverso)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_pfmea_row'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_pfmea_row
        ON engineering.die_components(pfmea_row_id)
        WHERE pfmea_row_id IS NOT NULL;
    PRINT '  [F8b] IX_die_components_pfmea_row creado';
END
ELSE PRINT '  [F8b] IX_die_components_pfmea_row ya existía';
GO

-- ─── F9. Invariante de negocio ───────────────────────────────────────────────
-- AIAG-VDA PFMEA 2019 §5.4: severity >= 7 implica siempre AP=H porque
-- el efecto puede afectar a la seguridad del operario o al cliente final.
-- Esto es independiente de O y D (safety override rule).
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-FMECA-AP-CONSISTENT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-FMECA-AP-CONSISTENT',
        'FMECA severity>=7 obliga Action Priority=H (safety override)',
        N'Todo componente de troquel con fmeca_severity >= 7 debe tener '
        + N'action_priority = ''H''. AIAG-VDA PFMEA 2019 §5.4: severity alta '
        + N'(impacto seguridad/regulatorio) es override absoluto del AP '
        + N'independientemente de Occurrence y Detection.',
        'calidad',
        'BD',
        N'V616 Director 2026-05-31 · Concilio TOP #7 · AIAG-VDA PFMEA 2019 §5.4',
        N'Invariante nightly + validación frontend al guardar FMECA.',
        N'SELECT COUNT(*) AS violations FROM engineering.die_components '
        + N'WHERE fmeca_severity >= 7 '
        + N'AND action_priority IS NOT NULL '
        + N'AND action_priority <> ''H''',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F9] INV-COMP-FMECA-AP-CONSISTENT registrado (calidad)';
END
ELSE PRINT '  [F9] INV-COMP-FMECA-AP-CONSISTENT ya existía';
GO

-- ─── Registro migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '616')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '616', 'V616_dfmea_pfmea_action_priority.sql', '__V616_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V616 DONE — DFMEA/PFMEA FK + S/O/D + AP + RPN PERSISTED + INV ════';
GO
