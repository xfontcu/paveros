-- =============================================================================
-- V633 — Vincular Control Plan a componentes de troquel (die_components ↔ control_plan_characteristics)
-- =============================================================================
-- Sprint H3 Concilio: trazabilidad IATF 16949 §8.5.1 / AIAG APQP a nivel de
-- característica de plan de control individual vinculada al componente MDCT.
--
-- CAMBIOS ADITIVOS (idempotentes, solo ADD):
--   quality.control_plan_characteristics → +die_component_id, +mdct_component_type_id
--   engineering.die_components           → +control_plan_characteristic_id
--   IX filtrados en ambas tablas
--   INV-COMP-KPC-NEEDS-CP-CHAR (calidad)
--
-- FK destinos verificados en BD (sqlcmd 2026-05-31):
--   engineering.die_components(id)               UNIQUEIDENTIFIER PK
--   master.mdct_component_types(id)              INT PK (V606 aplicada)
--   quality.control_plan_characteristics(id)     UNIQUEIDENTIFIER PK
--
-- CHECK characteristic_class existente: 'STD'|'KCC'|'KPC'
--   KPC = Key Product Characteristic (característica producto clave, IATF §8.6.2)
--   KCC = Key Control Characteristic (característica control clave)
--   STD = estándar
-- La INV obliga: si characteristic_class='KPC' → control_plan_characteristic_id NOT NULL
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V633 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. quality.control_plan_characteristics → die_component_id ─────────────
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'quality'
      AND TABLE_NAME   = 'control_plan_characteristics'
      AND COLUMN_NAME  = 'die_component_id'
)
BEGIN
    ALTER TABLE quality.control_plan_characteristics
        ADD die_component_id UNIQUEIDENTIFIER NULL;
    PRINT '  [F1a] quality.control_plan_characteristics.die_component_id añadida';
END
ELSE PRINT '  [F1a] die_component_id ya existía en control_plan_characteristics';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_cpc_die_component_id'
      AND parent_object_id = OBJECT_ID('quality.control_plan_characteristics')
)
BEGIN
    ALTER TABLE quality.control_plan_characteristics
        ADD CONSTRAINT FK_cpc_die_component_id
            FOREIGN KEY (die_component_id)
            REFERENCES engineering.die_components(id);
    PRINT '  [F1b] FK_cpc_die_component_id creada';
END
ELSE PRINT '  [F1b] FK_cpc_die_component_id ya existía';
GO

-- ─── F2. quality.control_plan_characteristics → mdct_component_type_id ───────
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'quality'
      AND TABLE_NAME   = 'control_plan_characteristics'
      AND COLUMN_NAME  = 'mdct_component_type_id'
)
BEGIN
    ALTER TABLE quality.control_plan_characteristics
        ADD mdct_component_type_id INT NULL;
    PRINT '  [F2a] quality.control_plan_characteristics.mdct_component_type_id añadida';
END
ELSE PRINT '  [F2a] mdct_component_type_id ya existía en control_plan_characteristics';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_cpc_mdct_component_type_id'
      AND parent_object_id = OBJECT_ID('quality.control_plan_characteristics')
)
BEGIN
    ALTER TABLE quality.control_plan_characteristics
        ADD CONSTRAINT FK_cpc_mdct_component_type_id
            FOREIGN KEY (mdct_component_type_id)
            REFERENCES master.mdct_component_types(id);
    PRINT '  [F2b] FK_cpc_mdct_component_type_id creada';
END
ELSE PRINT '  [F2b] FK_cpc_mdct_component_type_id ya existía';
GO

-- ─── F3. engineering.die_components → control_plan_characteristic_id ──────────
-- Apunta a la característica de plan de control PRINCIPAL del componente.
-- Los KPC deben tener esta referencia poblada (INV-COMP-KPC-NEEDS-CP-CHAR).
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'engineering'
      AND TABLE_NAME   = 'die_components'
      AND COLUMN_NAME  = 'control_plan_characteristic_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD control_plan_characteristic_id UNIQUEIDENTIFIER NULL;
    PRINT '  [F3a] engineering.die_components.control_plan_characteristic_id añadida';
END
ELSE PRINT '  [F3a] control_plan_characteristic_id ya existía en die_components';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_die_components_cp_characteristic_id'
      AND parent_object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD CONSTRAINT FK_die_components_cp_characteristic_id
            FOREIGN KEY (control_plan_characteristic_id)
            REFERENCES quality.control_plan_characteristics(id);
    PRINT '  [F3b] FK_die_components_cp_characteristic_id creada';
END
ELSE PRINT '  [F3b] FK_die_components_cp_characteristic_id ya existía';
GO

-- ─── F4. Índices filtrados ────────────────────────────────────────────────────
-- IX en control_plan_characteristics (die_component_id NOT NULL)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_cpc_die_component_id'
      AND object_id = OBJECT_ID('quality.control_plan_characteristics')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_cpc_die_component_id
        ON quality.control_plan_characteristics(die_component_id)
        INCLUDE (characteristic_name, characteristic_type, is_special_characteristic, sc_designation)
        WHERE die_component_id IS NOT NULL;
    PRINT '  [F4a] IX_cpc_die_component_id creado (filtrado + INCLUDE)';
END
ELSE PRINT '  [F4a] IX_cpc_die_component_id ya existía';
GO

-- IX en die_components (control_plan_characteristic_id NOT NULL)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_cp_characteristic_id'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_cp_characteristic_id
        ON engineering.die_components(control_plan_characteristic_id)
        WHERE control_plan_characteristic_id IS NOT NULL;
    PRINT '  [F4b] IX_die_components_cp_characteristic_id creado (filtrado)';
END
ELSE PRINT '  [F4b] IX_die_components_cp_characteristic_id ya existía';
GO

-- IX combinado KPC lookup: characteristic_class + control_plan_characteristic_id
-- Acelera la query de la INV y el dashboard KPC del Director
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_kpc_cp_link'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_kpc_cp_link
        ON engineering.die_components(characteristic_class, control_plan_characteristic_id)
        WHERE characteristic_class = 'KPC';
    PRINT '  [F4c] IX_die_components_kpc_cp_link creado (filtrado KPC)';
END
ELSE PRINT '  [F4c] IX_die_components_kpc_cp_link ya existía';
GO

-- ─── F5. INV-COMP-KPC-NEEDS-CP-CHAR ──────────────────────────────────────────
-- Todo componente clasificado como KPC (Key Product Characteristic, IATF §8.6.2)
-- debe tener asignada su característica de Plan de Control correspondiente.
-- Sin este vínculo el Plan de Control APQP queda incompleto y el PPAP nivel 3
-- no puede cerrarse correctamente.
IF NOT EXISTS (
    SELECT 1 FROM dbo.business_invariants
    WHERE code = 'INV-COMP-KPC-NEEDS-CP-CHAR'
)
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-KPC-NEEDS-CP-CHAR',
        N'Componente KPC requiere característica de Plan de Control vinculada',
        N'Todo componente de troquel con characteristic_class=''KPC'' debe tener '
        + N'control_plan_characteristic_id NOT NULL. Las características clave de '
        + N'producto (KPC) exigen control documentado en el Plan de Control APQP '
        + N'(IATF 16949 §8.5.1.1 + §8.6.2). Sin este vínculo el PPAP nivel 3 '
        + N'queda incompleto y Ingeniería no puede cerrar el Release del componente.',
        'calidad',
        'IATF §8.5.1.1 / §8.6.2 / AIAG APQP 2ª Ed.',
        N'V633 Director 2026-05-31 Sprint H3 Concilio ControlPlan↔die_components',
        N'Validación backend al asignar characteristic_class=KPC + invariante nightly',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components '
        + N'WHERE characteristic_class = ''KPC'' '
        + N'  AND control_plan_characteristic_id IS NULL '
        + N'  AND is_active = 1',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [F5] INV-COMP-KPC-NEEDS-CP-CHAR registrado (calidad HIGH)';
END
ELSE PRINT '  [F5] INV-COMP-KPC-NEEDS-CP-CHAR ya existía';
GO

-- ─── migration_history ───────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '633')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '633',
        'V633_control_plan_die_component_link.sql',
        '__V633_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V633 DONE — ControlPlan↔die_components vinculados + INV-COMP-KPC-NEEDS-CP-CHAR ════';
GO
