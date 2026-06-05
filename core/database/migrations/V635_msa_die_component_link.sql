-- =============================================================================
-- V635 — Vinculación MSA studies ↔ die_component + GR&R en componente
-- =============================================================================
-- Sprint H3 Concilio — Director 2026-05-31
--
-- PROBLEMA RAÍZ:
--   quality.msa_studies tiene control_plan_id y fmea_item_id pero ningún
--   vínculo directo a engineering.die_components. Para troqueles de estampación
--   las características medidas (GR&R, Bias, Lineality) pertenecen siempre
--   a un componente específico. AIAG MSA 4ª ed. §4 exige GR&R <10% (excelente)
--   o máximo 30% (aceptable condicional) para características KPC/KCC.
--
-- CONTENIDO:
--   F1. ALTER quality.msa_studies: die_component_id (FK directa al componente)
--   F2. ALTER quality.msa_studies: control_plan_characteristic_id
--   F3. Índices en msa_studies para los nuevos FK
--   F4. ALTER engineering.die_components: last_msa_study_id (FK inversa)
--   F5. ALTER engineering.die_components: gauge_r_and_r_acceptable (AIAG MSA §4)
--   F6. ALTER engineering.die_components: last_grr_percent (caché GR&R%)
--   F7. INV-COMP-MSA-VALID-IF-KPC (calidad · HIGH)
--   F8. Registro migration_history
--
-- NORMA: AIAG MSA 4ª ed. 2010 §4 "Measurement System Analysis"
--        KPC = Key Product Characteristic (IATF 16949 §8.3.3.3)
--        KCC = Key Control Characteristic
-- ESTILO: idempotente · solo aditivo · SYSUTCDATETIME() · XACT_ABORT ON
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V635 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. quality.msa_studies: die_component_id ───────────────────────────────
-- FK directa al componente de troquel al que pertenece el estudio MSA.
-- Relación: un componente puede tener múltiples estudios MSA a lo largo
-- del tiempo (re-validación periódica AIAG MSA §2.3: "at least annually").
-- control_plan_id ya existía; die_component_id es más granular.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('quality.msa_studies')
      AND name = 'die_component_id'
)
BEGIN
    ALTER TABLE quality.msa_studies
        ADD die_component_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_msa_studies_die_component
                REFERENCES engineering.die_components(id);
    PRINT '  [F1] die_component_id añadida a msa_studies (FK → die_components)';
END
ELSE PRINT '  [F1] die_component_id ya existía';
GO

-- ─── F2. quality.msa_studies: control_plan_characteristic_id ─────────────────
-- Vincula el estudio MSA a una característica específica del plan de control.
-- AIAG MSA §1.2: cada sistema de medida debe estar referenciado a una
-- característica del plan de control. Permite cruzar "¿qué instrumento
-- mide qué característica del plan?" sin JOIN por nombre.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('quality.msa_studies')
      AND name = 'control_plan_characteristic_id'
)
BEGIN
    ALTER TABLE quality.msa_studies
        ADD control_plan_characteristic_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_msa_studies_cpc
                REFERENCES quality.control_plan_characteristics(id);
    PRINT '  [F2] control_plan_characteristic_id añadida a msa_studies (FK → control_plan_characteristics)';
END
ELSE PRINT '  [F2] control_plan_characteristic_id ya existía';
GO

-- ─── F3. Índices en msa_studies para los nuevos FK ───────────────────────────
-- F3a. Índice por die_component_id — lookup "todos los MSA de este componente"
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_msa_studies_die_component'
      AND object_id = OBJECT_ID('quality.msa_studies')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_msa_studies_die_component
        ON quality.msa_studies(die_component_id, study_date DESC)
        INCLUDE (grr_percent, repeatability_pct, reproducibility_pct, verdict)
        WHERE die_component_id IS NOT NULL;
    PRINT '  [F3a] IX_msa_studies_die_component creado (filtered)';
END
ELSE PRINT '  [F3a] IX_msa_studies_die_component ya existía';
GO

-- F3b. Índice por control_plan_characteristic_id
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_msa_studies_cpc'
      AND object_id = OBJECT_ID('quality.msa_studies')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_msa_studies_cpc
        ON quality.msa_studies(control_plan_characteristic_id)
        INCLUDE (study_date, grr_percent, verdict)
        WHERE control_plan_characteristic_id IS NOT NULL;
    PRINT '  [F3b] IX_msa_studies_cpc creado (filtered)';
END
ELSE PRINT '  [F3b] IX_msa_studies_cpc ya existía';
GO

-- ─── F4. engineering.die_components: last_msa_study_id ───────────────────────
-- FK inversa (desnormalización controlada) al estudio MSA más reciente del
-- componente. Se mantiene actualizada por el worker Python de MSA o por
-- TRIGGER en quality.msa_studies al insertar un estudio nuevo.
-- Justificación de desnormalización: evitar MAX(study_date) subquery en
-- cada listado de componentes KPC (JOIN hot-path en dashboard de calidad).
-- AIAG MSA §2.3: el estudio vigente es el más reciente aprobado.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'last_msa_study_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD last_msa_study_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_die_components_last_msa
                REFERENCES quality.msa_studies(id);
    PRINT '  [F4] last_msa_study_id añadida a die_components (FK → msa_studies)';
END
ELSE PRINT '  [F4] last_msa_study_id ya existía';
GO

-- ─── F5. engineering.die_components: gauge_r_and_r_acceptable ────────────────
-- Veredito binario del GR&R según AIAG MSA 4ª ed. §4:
--   < 10%      → excelente   → acceptable = 1
--   10% – 30%  → aceptable condicional (decisión Director/Calidad) → puede ser 1
--   > 30%      → inaceptable → acceptable = 0 (sistema de medida a reemplazar)
-- BIT NULL = no evaluado / sin estudio MSA todavía.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'gauge_r_and_r_acceptable'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD gauge_r_and_r_acceptable BIT NULL;   -- NULL = sin evaluación MSA aún
    PRINT '  [F5] gauge_r_and_r_acceptable añadida a die_components (AIAG MSA §4)';
END
ELSE PRINT '  [F5] gauge_r_and_r_acceptable ya existía';
GO

-- ─── F6. engineering.die_components: last_grr_percent ────────────────────────
-- Caché del GR&R% del último estudio MSA activo.
-- Rango válido: 0.00 – 100.00. Se actualiza junto con last_msa_study_id.
-- Separado del campo grr_percent de msa_studies para evitar JOIN en
-- el invariante INV-COMP-MSA-VALID-IF-KPC y en el dashboard KPC.
-- DECIMAL(5,2): permite '100.00' (peor caso) y '0.01' (precisión alta).
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'last_grr_percent'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD last_grr_percent DECIMAL(5,2) NULL
            CONSTRAINT CK_die_components_last_grr_percent
                CHECK (last_grr_percent BETWEEN 0.00 AND 100.00);
    PRINT '  [F6] last_grr_percent añadida a die_components (DECIMAL(5,2) 0-100)';
END
ELSE PRINT '  [F6] last_grr_percent ya existía';
GO

-- ─── F7. Invariante: componentes KPC deben tener GR&R ≤ 30% ─────────────────
-- AIAG MSA 4ª ed. §4: para características KPC (Key Product Characteristics)
-- el sistema de medida debe tener GR&R < 30%. Por encima de 30% el sistema
-- es inaceptable y la característica no puede considerarse "bajo control".
-- IATF 16949 §8.3.3.3: KPC requieren análisis MSA como parte del APQP.
--
-- Condición de activación: la columna characteristic_class = 'KPC' (o similar)
-- todavía no existe en die_components. La invariante usa la columna
-- is_kpc_ctq que añade V613 si existe, o la condición de acción_priority='H'
-- de V616 como proxy. Para máxima robustez se usa una condición combinada:
--   (characteristic_class IN ('KPC','KCC','SC') OR action_priority = 'H')
--   Y last_grr_percent IS NOT NULL → debe ser ≤ 30.
-- La query devuelve 0 = PASS.
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-MSA-VALID-IF-KPC')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-MSA-VALID-IF-KPC',
        N'Componentes KPC/AP-H deben tener GR&R ≤ 30% (AIAG MSA §4)',
        N'Todo componente de troquel con characteristic_class IN (''KPC'',''KCC'',''SC'') '
        + N'o action_priority = ''H'' que tenga last_grr_percent declarado, debe '
        + N'tener last_grr_percent <= 30.00. GR&R > 30% indica sistema de medida '
        + N'inaceptable (AIAG MSA 4ª ed. §4). La organización debe reemplazar el '
        + N'instrumento o redefinir el proceso de medida antes de continuar usando '
        + N'la característica como criterio de aceptación de producto. '
        + N'IATF 16949 §8.3.3.3: los KPC requieren análisis MSA en el APQP.',
        'calidad',
        'BD',
        N'V635 Director 2026-05-31 · Sprint H3 Concilio · AIAG MSA 4ª ed. §4 · IATF 16949 §8.3.3.3',
        N'Invariante nightly. El worker MSA actualiza last_grr_percent al cerrar cada estudio. '
        + N'Alerta en dashboard KPC cuando gauge_r_and_r_acceptable = 0.',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components '
        + N'WHERE is_active = 1 '
        + N'  AND last_grr_percent IS NOT NULL '
        + N'  AND last_grr_percent > 30.00 '
        + N'  AND ( '
        + N'        (characteristic_class IS NOT NULL AND characteristic_class IN (''KPC'',''KCC'',''SC'')) '
        + N'        OR action_priority = ''H'' '
        + N'      )',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [F7] INV-COMP-MSA-VALID-IF-KPC registrado (calidad · HIGH)';
END
ELSE PRINT '  [F7] INV-COMP-MSA-VALID-IF-KPC ya existía';
GO

-- ─── F8. Registro migration_history ──────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '635')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '635',
        'V635_msa_die_component_link.sql',
        '__V635_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V635 DONE — msa_studies FK die_component + control_plan_char + last_grr caché + INV-KPC ════';
GO
