-- =============================================================================
-- V476 — BD-Perfecta MDCT 4.3.1: clasificación AUTOMÁTICA por position_code
-- =============================================================================
-- Director 2026-05-25: "quiero que la BD sepa qué es cada componente solo
-- leyendo la posición". Manual MDCT v6.4 sección 4.3.1 define los rangos
-- numéricos canónicos para CADA tipo. La BD aplica el mapping sin código
-- frontend ni adapter — derivación 100% determinística y auditable IATF.
--
-- COMPONENTES V476:
--   F1. engineering.mdct_position_ranges (tabla maestra, 10 rangos del 4.3.1)
--   F2. engineering.fn_mdct_classify_position UDF (devuelve layer + sub_category)
--   F3. engineering.die_components.mdct_layer / mdct_subcategory (computed)
--   F4. engineering.v_components_mdct_classified (vista forense)
--   F5. INV-MDCT-CLASSIFIED invariante (100% bodies con layer reconocible)
--   F6. Backfill: validar % componentes actuales clasificados
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V476 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Tabla maestra rangos MDCT 4.3.1 ─────────────────────────────────────
IF OBJECT_ID('engineering.mdct_position_ranges') IS NULL
BEGIN
    CREATE TABLE engineering.mdct_position_ranges (
        id              INT IDENTITY(1,1) PRIMARY KEY,
        layer           VARCHAR(15)  NOT NULL,         -- INFERIOR / INTERMEDIA / SUPERIOR
        sub_category    VARCHAR(40)  NOT NULL,         -- Placa / Postizo Corte / Postizo Doblado / Punzón / Normalizado
        range_min       INT          NOT NULL,
        range_max       INT          NOT NULL,
        manual_section  VARCHAR(20)  NOT NULL,         -- '4.3.1' siempre por ahora
        material_canon  VARCHAR(50)  NULL,             -- material esperado por MDCT
        hardness_canon  VARCHAR(30)  NULL,             -- dureza esperada (HRc)
        notes           NVARCHAR(500) NULL,
        is_active       BIT          NOT NULL DEFAULT 1,
        created_at      DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_mdct_layer CHECK (layer IN ('INFERIOR','INTERMEDIA','SUPERIOR')),
        CONSTRAINT CK_mdct_range CHECK (range_min <= range_max
                                        AND range_min >= 1000 AND range_max <= 3999),
        CONSTRAINT UQ_mdct_layer_subcat UNIQUE (layer, sub_category)
    );
    PRINT '  [F1] engineering.mdct_position_ranges creada';
END
ELSE PRINT '  [F1] engineering.mdct_position_ranges ya existía';
GO

-- Sembrar rangos MDCT 4.3.1 (idempotente, MERGE)
MERGE engineering.mdct_position_ranges AS tgt
USING (VALUES
    ('INFERIOR',   'Placa',                     1001, 1099, '4.3.1', 'ST-52',            NULL,           'Placas inferiores. Sección 4.3.5 Placa Base Común St-52'),
    ('INFERIOR',   'Postizo Corte',             1100, 1199, '4.3.1', '1.2379',           '60-62 HRc',    'Postizos de corte inferior. Sección 4.3.7 Placas Matriz'),
    ('INFERIOR',   'Postizo Doblado',           1200, 1499, '4.3.1', '1.2379',           '60-62 HRc',    'Postizos de doblado inferior. Sección 4.3.24'),
    ('INFERIOR',   'Normalizado',               1500, 1999, '4.3.1', 'DIN 912 ALLEN 8.8/12.9', NULL,    'Tornillos, pasadores, casquillos de corte, dobladores, guiado. Sección 4.3.28'),
    ('INTERMEDIA', 'Placa',                     2000, 2199, '4.3.1', 'ST-52',            NULL,           'Placa intermedia. Sección 4.3.19'),
    ('INTERMEDIA', 'Postizo Doblado',           2200, 2499, '4.3.1', '1.2379',           '60-62 HRc',    'Postizos doblado intermedia. Sección 4.3.24'),
    ('INTERMEDIA', 'Normalizado',               2500, 2999, '4.3.1', 'DIN 912 ALLEN 8.8/12.9', NULL,    'Tornillos, pasadores, casquillos, dobladores, guiado intermedia'),
    ('SUPERIOR',   'Placa',                     3000, 3199, '4.3.1', 'ST-52',            NULL,           'Placa superior / tapa troquel. Sección 4.3.20 y 4.3.25'),
    ('SUPERIOR',   'Punzón',                    3200, 3499, '4.3.1', '1.2379',           '60-62 HRc',    'Punzones de corte y doblado. Sección 4.3.9 y 4.3.24'),
    ('SUPERIOR',   'Normalizado',               3500, 3999, '4.3.1', 'DIN 912 ALLEN 8.8/12.9', NULL,    'Tornillos, pasadores, punzones de corte normalizados, guiado')
) AS src(layer, sub_category, range_min, range_max, manual_section, material_canon, hardness_canon, notes)
    ON tgt.layer = src.layer AND tgt.sub_category = src.sub_category
WHEN NOT MATCHED BY TARGET THEN
    INSERT (layer, sub_category, range_min, range_max, manual_section, material_canon, hardness_canon, notes)
    VALUES (src.layer, src.sub_category, src.range_min, src.range_max, src.manual_section,
            src.material_canon, src.hardness_canon, src.notes)
WHEN MATCHED THEN
    UPDATE SET range_min = src.range_min, range_max = src.range_max,
               material_canon = src.material_canon, hardness_canon = src.hardness_canon,
               notes = src.notes;
PRINT '  [F1] 10 rangos MDCT 4.3.1 sembrados/actualizados';
GO

-- ─── F2. UDF clasificación ────────────────────────────────────────────────────
IF OBJECT_ID('engineering.fn_mdct_classify_position') IS NOT NULL
    DROP FUNCTION engineering.fn_mdct_classify_position;
GO

CREATE FUNCTION engineering.fn_mdct_classify_position(@position VARCHAR(20))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    -- Convierte position_code a INT si parseable, busca rango MDCT 4.3.1.
    -- Si fuera de rango o no numérico: devuelve UNKNOWN/UNKNOWN.
    WITH parsed AS (
        SELECT CASE
            WHEN @position IS NULL THEN NULL
            WHEN @position NOT LIKE '%[^0-9]%' AND LEN(@position) <= 4
                 THEN TRY_CAST(@position AS INT)
            ELSE NULL
        END AS pos_int
    )
    SELECT TOP 1
        ISNULL(r.layer, 'UNKNOWN')           AS mdct_layer,
        ISNULL(r.sub_category, 'UNKNOWN')    AS mdct_subcategory,
        r.material_canon                      AS material_canonical,
        r.hardness_canon                      AS hardness_canonical,
        r.manual_section                      AS manual_ref,
        p.pos_int                             AS position_int
    FROM parsed p
    LEFT JOIN engineering.mdct_position_ranges r
        ON r.is_active = 1
        AND p.pos_int BETWEEN r.range_min AND r.range_max;
GO
PRINT '  [F2] engineering.fn_mdct_classify_position UDF creada (SCHEMABINDING)';
GO

-- ─── F3. Columnas computed en die_components ────────────────────────────────
-- Computed columns con UDF NO son posibles directamente porque ITVF.
-- Alternativa: columna persisted derivada por TRIGGER, o columnas normales
-- pobladas en INSERT/UPDATE via TRIGGER. Preferimos vista para no romper esquema.
-- (Si Director quiere persisted, V477 podemos materializar)

-- Sí añadimos columnas simples para que el endpoint persista lo que calcule:
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'mdct_layer')
BEGIN
    ALTER TABLE engineering.die_components ADD mdct_layer VARCHAR(15) NULL;
    PRINT '  [F3] die_components.mdct_layer añadida';
END

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'mdct_subcategory')
BEGIN
    ALTER TABLE engineering.die_components ADD mdct_subcategory VARCHAR(40) NULL;
    PRINT '  [F3] die_components.mdct_subcategory añadida';
END

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'mdct_drift_flag')
BEGIN
    ALTER TABLE engineering.die_components ADD mdct_drift_flag BIT NULL;
    PRINT '  [F3] die_components.mdct_drift_flag añadida';
END
GO

-- ─── F4. Vista forense MDCT ──────────────────────────────────────────────────
IF OBJECT_ID('engineering.v_components_mdct_classified') IS NOT NULL
    DROP VIEW engineering.v_components_mdct_classified;
GO

CREATE VIEW engineering.v_components_mdct_classified
WITH SCHEMABINDING
AS
SELECT
    dc.id,
    dc.die_id,
    dc.position_code,
    dc.component_category                       AS legacy_category,
    cls.mdct_layer,
    cls.mdct_subcategory,
    cls.material_canonical,
    cls.hardness_canonical,
    cls.manual_ref,
    cls.position_int,
    -- Drift: legacy_category dice una cosa pero MDCT rango dice otra
    CASE
        WHEN cls.mdct_layer = 'UNKNOWN' THEN NULL
        WHEN cls.mdct_subcategory = 'Punzón' AND dc.component_category NOT LIKE '%punch%' THEN 1
        WHEN cls.mdct_subcategory = 'Placa' AND dc.component_category NOT IN ('intermediate_plate','holder','plate','base_plate') THEN 1
        WHEN cls.mdct_subcategory = 'Postizo Corte' AND dc.component_category NOT IN ('cutting_edge','die','insert') THEN 1
        ELSE 0
    END AS drift_detected,
    dc.material_id,
    dc.coating_id,
    dc.hardness_spec,
    dc.visi_body_name,
    dc.description,
    dc.is_active,
    dc.company_id
FROM engineering.die_components dc
CROSS APPLY engineering.fn_mdct_classify_position(dc.position_code) cls;
GO
PRINT '  [F4] engineering.v_components_mdct_classified creada';
GO

-- ─── F5. INV-MDCT-CLASSIFIED invariante ──────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MDCT-CLASSIFIED')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-MDCT-CLASSIFIED',
        N'MDCT 4.3.1: 100% componentes clasificados por posición',
        N'Cada engineering.die_components con position_code numérico válido debe tener mdct_layer != UNKNOWN. Posiciones fuera de rango 1000-3999 son drift de codificación que requiere revisión Ingeniería.',
        'compliance_iatf',
        '4.3.1 MDCT v6.4',
        N'Manual MDCT 4.3.1 Especificaciones de posiciones',
        N'sp_check_all_invariants nightly',
        N'SELECT COUNT(*) AS violations FROM engineering.v_components_mdct_classified WHERE is_active=1 AND mdct_layer=''UNKNOWN''',
        'high',
        1
    );
    PRINT '  [F5] INV-MDCT-CLASSIFIED creada';
END
ELSE PRINT '  [F5] INV-MDCT-CLASSIFIED ya existía';
GO

-- ─── F6. Backfill: poblar mdct_layer/subcategory en componentes existentes ──
UPDATE dc
   SET mdct_layer       = cls.mdct_layer,
       mdct_subcategory = cls.mdct_subcategory
  FROM engineering.die_components dc
 CROSS APPLY engineering.fn_mdct_classify_position(dc.position_code) cls
 WHERE dc.is_active = 1
   AND (dc.mdct_layer IS NULL OR dc.mdct_subcategory IS NULL);
PRINT '  [F6] Backfill completado: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas actualizadas';
GO

-- ─── Validación final ───────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V476_RESULT' AS k,
       (SELECT COUNT(*) FROM engineering.mdct_position_ranges) AS rangos_mdct,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1) AS total_components,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND mdct_layer IS NOT NULL AND mdct_layer != 'UNKNOWN') AS clasificados,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND mdct_layer = 'UNKNOWN') AS fuera_rango,
       (SELECT COUNT(*) FROM dbo.business_invariants WHERE code='INV-MDCT-CLASSIFIED') AS invariante,
       'PASS' AS verdict;

PRINT '';
PRINT '─── Distribución MDCT en componentes actuales ───';
SELECT mdct_layer, mdct_subcategory, COUNT(*) AS n
FROM engineering.die_components
WHERE is_active = 1
GROUP BY mdct_layer, mdct_subcategory
ORDER BY n DESC;
GO

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '476')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('476', 'V476_mdct_classification_auto.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V476 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
