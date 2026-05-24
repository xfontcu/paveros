SET QUOTED_IDENTIFIER ON;
GO
SET ANSI_NULLS ON;
GO

/*
 * Migration 132 — Flow Gaps, Component Cannibalism & Normalized Components Enhancement
 * PaverBD — 2026-03-28
 *
 * FEATURE 1: Component Cannibalism (maintenance.component_cannibalism)
 *   - Track emergency component transfers between dies
 *   - L3+ authorization required
 *   - Impact tracking & resolution workflow
 *
 * FEATURE 2: Normalized/Standard Components Enhancement
 *   - Enhance existing master.normalized_components with catalog/commercial fields
 *   - Seed ~56 standard components (Fibro, DIN, etc.)
 *
 * FEATURE 3: Post-mortem / Scrap Learning
 *   - scrap_cause_category, scrap_linked_8d_id, actual_life_strokes on spare_part_inventory
 *   - v_component_life_statistics view
 *
 * DO NOT EXECUTE FROM CODE — run manually in SSMS
 */

PRINT '=== Migration 132: Flow Gaps, Cannibalism & Normalized Components ===';
PRINT 'Start: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);

-- ============================================================================
-- FEATURE 1: Component Cannibalism
-- ============================================================================
PRINT '--- 1. Component Cannibalism ---';

IF OBJECT_ID('maintenance.component_cannibalism', 'U') IS NULL
BEGIN
    CREATE TABLE maintenance.component_cannibalism (
        id                          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        -- Source: where the component comes FROM
        source_die_id               UNIQUEIDENTIFIER NOT NULL,
        source_position             VARCHAR(10)      NOT NULL,
        source_spare_id             UNIQUEIDENTIFIER NULL,
        -- Target: where the component goes TO
        target_die_id               UNIQUEIDENTIFIER NOT NULL,
        target_position             VARCHAR(10)      NOT NULL,
        -- Context
        reason                      NVARCHAR(500)    NOT NULL,
        urgency                     VARCHAR(10)      NOT NULL DEFAULT 'alta',
        authorized_by               UNIQUEIDENTIFIER NULL,
        -- Impact tracking
        source_die_status_before    VARCHAR(20)      NULL,
        source_die_impact           NVARCHAR(500)    NULL,
        estimated_replacement_date  DATETIME2        NULL,
        -- Resolution
        replacement_wo_id           UNIQUEIDENTIFIER NULL,
        resolved                    BIT              NOT NULL DEFAULT 0,
        resolved_at                 DATETIME2        NULL,
        resolved_by                 UNIQUEIDENTIFIER NULL,
        resolution_notes            NVARCHAR(500)    NULL,
        -- Audit
        performed_by                UNIQUEIDENTIFIER NULL,
        performed_at                DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        created_at                  DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active                   BIT              NOT NULL DEFAULT 1,

        CONSTRAINT pk_component_cannibalism PRIMARY KEY (id),
        CONSTRAINT fk_cc_source_die FOREIGN KEY (source_die_id)
            REFERENCES engineering.dies (id),
        CONSTRAINT fk_cc_target_die FOREIGN KEY (target_die_id)
            REFERENCES engineering.dies (id),
        CONSTRAINT fk_cc_source_spare FOREIGN KEY (source_spare_id)
            REFERENCES maintenance.spare_part_inventory (id),
        CONSTRAINT fk_cc_authorized_by FOREIGN KEY (authorized_by)
            REFERENCES dome_iam.users (id),
        CONSTRAINT fk_cc_performed_by FOREIGN KEY (performed_by)
            REFERENCES dome_iam.users (id),
        CONSTRAINT fk_cc_resolved_by FOREIGN KEY (resolved_by)
            REFERENCES dome_iam.users (id),
        CONSTRAINT ck_cc_urgency CHECK (urgency IN ('alta', 'critica')),
        CONSTRAINT ck_cc_source_target CHECK (source_die_id <> target_die_id),
    );
    PRINT '  + Created maintenance.component_cannibalism';
END
ELSE
    PRINT '  ~ maintenance.component_cannibalism already exists';
GO

-- Index for active (unresolved) cannibalisms
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cc_active_unresolved')
    CREATE NONCLUSTERED INDEX IX_cc_active_unresolved
        ON maintenance.component_cannibalism (resolved, is_active)
        INCLUDE (source_die_id, target_die_id, performed_at)
        WHERE resolved = 0 AND is_active = 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cc_source_die')
    CREATE NONCLUSTERED INDEX IX_cc_source_die
        ON maintenance.component_cannibalism (source_die_id)
        INCLUDE (target_die_id, source_position, resolved);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cc_target_die')
    CREATE NONCLUSTERED INDEX IX_cc_target_die
        ON maintenance.component_cannibalism (target_die_id)
        INCLUDE (source_die_id, target_position, resolved);
GO

-- View: Active cannibalisms with die names
IF OBJECT_ID('maintenance.v_cannibalism_active', 'V') IS NOT NULL
    DROP VIEW maintenance.v_cannibalism_active;
GO
CREATE VIEW maintenance.v_cannibalism_active AS
SELECT
    cc.id,
    cc.source_die_id,
    sd.die_number AS source_die_number,
    sd.notes AS source_die_description,
    cc.source_position,
    cc.source_spare_id,
    cc.target_die_id,
    td.die_number AS target_die_number,
    td.notes AS target_die_description,
    cc.target_position,
    cc.reason,
    cc.urgency,
    cc.authorized_by,
    ISNULL(as1.first_name + N' ' + as1.last_name, au.email) AS authorized_by_name,
    cc.source_die_status_before,
    cc.source_die_impact,
    cc.estimated_replacement_date,
    cc.replacement_wo_id,
    cc.resolved,
    cc.resolved_at,
    cc.resolved_by,
    cc.resolution_notes,
    cc.performed_by,
    ISNULL(ps1.first_name + N' ' + ps1.last_name, pu.email) AS performed_by_name,
    cc.performed_at,
    cc.created_at
FROM maintenance.component_cannibalism cc
JOIN engineering.dies sd ON sd.id = cc.source_die_id
JOIN engineering.dies td ON td.id = cc.target_die_id
LEFT JOIN dome_iam.users au ON au.id = cc.authorized_by
LEFT JOIN box00_adn.staff as1 ON as1.id = au.staff_id
LEFT JOIN dome_iam.users pu ON pu.id = cc.performed_by
LEFT JOIN box00_adn.staff ps1 ON ps1.id = pu.staff_id
WHERE cc.is_active = 1;
GO
PRINT '  + Created maintenance.v_cannibalism_active';
GO


-- ============================================================================
-- FEATURE 2: Normalized/Standard Components Enhancement
-- ============================================================================
PRINT '--- 2. Normalized Components Enhancement ---';

-- Add catalog/commercial columns to existing table
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='manufacturer')
    ALTER TABLE master.normalized_components ADD manufacturer VARCHAR(100) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='catalog_reference')
    ALTER TABLE master.normalized_components ADD catalog_reference VARCHAR(50) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='dimensions')
    ALTER TABLE master.normalized_components ADD dimensions NVARCHAR(200) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='material')
    ALTER TABLE master.normalized_components ADD material VARCHAR(50) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='load_capacity')
    ALTER TABLE master.normalized_components ADD load_capacity VARCHAR(50) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='color_code')
    ALTER TABLE master.normalized_components ADD color_code VARCHAR(20) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='unit_price_eur')
    ALTER TABLE master.normalized_components ADD unit_price_eur DECIMAL(10,2) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='supplier_id')
    ALTER TABLE master.normalized_components ADD supplier_id UNIQUEIDENTIFIER NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='lead_time_days')
    ALTER TABLE master.normalized_components ADD lead_time_days INT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='min_order_qty')
    ALTER TABLE master.normalized_components ADD min_order_qty INT NOT NULL DEFAULT 1;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='current_stock')
    ALTER TABLE master.normalized_components ADD current_stock INT NOT NULL DEFAULT 0;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='normalized_components' AND COLUMN_NAME='reorder_point')
    ALTER TABLE master.normalized_components ADD reorder_point INT NOT NULL DEFAULT 5;
GO

PRINT '  + Added catalog/commercial columns to master.normalized_components';
GO

-- Update CHECK constraint for component_category to include new types
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'ck_nc_category')
    ALTER TABLE master.normalized_components DROP CONSTRAINT ck_nc_category;
GO

ALTER TABLE master.normalized_components ADD CONSTRAINT ck_nc_category CHECK (component_category IN (
    'troquel','punzon','inserto','guia','muelle','cilindro_gas','extractor',
    'casquillo','placa','tornillo','pasador','sensor','otro',
    'spring','screw','dowel','bushing','guide_pillar','guide_bush','ball_bearing'
));
GO

-- Index for low-stock query
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_nc_low_stock')
    CREATE NONCLUSTERED INDEX IX_nc_low_stock
        ON master.normalized_components (current_stock, reorder_point)
        INCLUDE (internal_code, name, component_category, manufacturer)
        WHERE is_active = 1;
GO

-- ============================================================================
-- SEED: ~56 Standard Components
-- ============================================================================
PRINT '--- 2b. Seed standard normalized components ---';

-- Only insert if table is mostly empty of these catalog items
IF NOT EXISTS (SELECT 1 FROM master.normalized_components WHERE manufacturer = 'Fibro')
BEGIN
    -- === SPRINGS: Fibro 2067 series ===
    INSERT INTO master.normalized_components
        (internal_code, name, description, component_category, is_consumable, is_standard_market, manufacturer, catalog_reference, dimensions, material, load_capacity, color_code, unit_price_eur, lead_time_days, min_order_qty, current_stock, min_stock_global, reorder_point)
    VALUES
    -- D16 springs (4 loads)
    ('FIBRO-2067.13.016', N'Muelle Fibro D16 Ligera', N'Muelle helicoidal D16x38mm carga ligera', 'spring', 1, 1, 'Fibro', '2067.13.016', 'D16 x L38mm', 'Chrome-Silicon', 'Light', 'green', 3.50, 5, 10, 20, 5, 10),
    ('FIBRO-2067.23.016', N'Muelle Fibro D16 Media', N'Muelle helicoidal D16x38mm carga media', 'spring', 1, 1, 'Fibro', '2067.23.016', 'D16 x L38mm', 'Chrome-Silicon', 'Medium', 'blue', 3.80, 5, 10, 15, 5, 10),
    ('FIBRO-2067.33.016', N'Muelle Fibro D16 Fuerte', N'Muelle helicoidal D16x38mm carga fuerte', 'spring', 1, 1, 'Fibro', '2067.33.016', 'D16 x L38mm', 'Chrome-Silicon', 'Heavy', 'red', 4.20, 5, 10, 15, 5, 10),
    ('FIBRO-2067.43.016', N'Muelle Fibro D16 Extra', N'Muelle helicoidal D16x38mm carga extra fuerte', 'spring', 1, 1, 'Fibro', '2067.43.016', 'D16 x L38mm', 'Chrome-Silicon', 'Extra Heavy', 'yellow', 4.80, 5, 10, 10, 5, 10),
    -- D20 springs
    ('FIBRO-2067.13.020', N'Muelle Fibro D20 Ligera', N'Muelle helicoidal D20x51mm carga ligera', 'spring', 1, 1, 'Fibro', '2067.13.020', 'D20 x L51mm', 'Chrome-Silicon', 'Light', 'green', 4.50, 5, 10, 18, 5, 10),
    ('FIBRO-2067.23.020', N'Muelle Fibro D20 Media', N'Muelle helicoidal D20x51mm carga media', 'spring', 1, 1, 'Fibro', '2067.23.020', 'D20 x L51mm', 'Chrome-Silicon', 'Medium', 'blue', 5.00, 5, 10, 15, 5, 10),
    ('FIBRO-2067.33.020', N'Muelle Fibro D20 Fuerte', N'Muelle helicoidal D20x51mm carga fuerte', 'spring', 1, 1, 'Fibro', '2067.33.020', 'D20 x L51mm', 'Chrome-Silicon', 'Heavy', 'red', 5.50, 5, 10, 12, 5, 10),
    ('FIBRO-2067.43.020', N'Muelle Fibro D20 Extra', N'Muelle helicoidal D20x51mm carga extra fuerte', 'spring', 1, 1, 'Fibro', '2067.43.020', 'D20 x L51mm', 'Chrome-Silicon', 'Extra Heavy', 'yellow', 6.20, 5, 10, 8, 5, 10),
    -- D25 springs
    ('FIBRO-2067.13.025', N'Muelle Fibro D25 Ligera', N'Muelle helicoidal D25x64mm carga ligera', 'spring', 1, 1, 'Fibro', '2067.13.025', 'D25 x L64mm', 'Chrome-Silicon', 'Light', 'green', 6.00, 5, 10, 15, 5, 10),
    ('FIBRO-2067.23.025', N'Muelle Fibro D25 Media', N'Muelle helicoidal D25x64mm carga media', 'spring', 1, 1, 'Fibro', '2067.23.025', 'D25 x L64mm', 'Chrome-Silicon', 'Medium', 'blue', 6.80, 5, 10, 12, 5, 10),
    ('FIBRO-2067.33.025', N'Muelle Fibro D25 Fuerte', N'Muelle helicoidal D25x64mm carga fuerte', 'spring', 1, 1, 'Fibro', '2067.33.025', 'D25 x L64mm', 'Chrome-Silicon', 'Heavy', 'red', 7.50, 5, 10, 10, 5, 10),
    ('FIBRO-2067.43.025', N'Muelle Fibro D25 Extra', N'Muelle helicoidal D25x64mm carga extra fuerte', 'spring', 1, 1, 'Fibro', '2067.43.025', 'D25 x L64mm', 'Chrome-Silicon', 'Extra Heavy', 'yellow', 8.50, 5, 10, 8, 5, 10),
    -- D32 springs
    ('FIBRO-2067.13.032', N'Muelle Fibro D32 Ligera', N'Muelle helicoidal D32x76mm carga ligera', 'spring', 1, 1, 'Fibro', '2067.13.032', 'D32 x L76mm', 'Chrome-Silicon', 'Light', 'green', 8.00, 5, 5, 12, 4, 8),
    ('FIBRO-2067.23.032', N'Muelle Fibro D32 Media', N'Muelle helicoidal D32x76mm carga media', 'spring', 1, 1, 'Fibro', '2067.23.032', 'D32 x L76mm', 'Chrome-Silicon', 'Medium', 'blue', 9.00, 5, 5, 10, 4, 8),
    ('FIBRO-2067.33.032', N'Muelle Fibro D32 Fuerte', N'Muelle helicoidal D32x76mm carga fuerte', 'spring', 1, 1, 'Fibro', '2067.33.032', 'D32 x L76mm', 'Chrome-Silicon', 'Heavy', 'red', 10.50, 5, 5, 8, 4, 8),
    ('FIBRO-2067.43.032', N'Muelle Fibro D32 Extra', N'Muelle helicoidal D32x76mm carga extra fuerte', 'spring', 1, 1, 'Fibro', '2067.43.032', 'D32 x L76mm', 'Chrome-Silicon', 'Extra Heavy', 'yellow', 12.00, 5, 5, 6, 4, 8),
    -- D40 springs
    ('FIBRO-2067.13.040', N'Muelle Fibro D40 Ligera', N'Muelle helicoidal D40x89mm carga ligera', 'spring', 1, 1, 'Fibro', '2067.13.040', 'D40 x L89mm', 'Chrome-Silicon', 'Light', 'green', 12.00, 7, 5, 8, 3, 6),
    ('FIBRO-2067.23.040', N'Muelle Fibro D40 Media', N'Muelle helicoidal D40x89mm carga media', 'spring', 1, 1, 'Fibro', '2067.23.040', 'D40 x L89mm', 'Chrome-Silicon', 'Medium', 'blue', 14.00, 7, 5, 8, 3, 6),
    ('FIBRO-2067.33.040', N'Muelle Fibro D40 Fuerte', N'Muelle helicoidal D40x89mm carga fuerte', 'spring', 1, 1, 'Fibro', '2067.33.040', 'D40 x L89mm', 'Chrome-Silicon', 'Heavy', 'red', 16.00, 7, 5, 6, 3, 6),
    ('FIBRO-2067.43.040', N'Muelle Fibro D40 Extra', N'Muelle helicoidal D40x89mm carga extra fuerte', 'spring', 1, 1, 'Fibro', '2067.43.040', 'D40 x L89mm', 'Chrome-Silicon', 'Extra Heavy', 'yellow', 18.50, 7, 5, 4, 3, 6),

    -- === GUIDE PILLARS: Fibro 2021 series ===
    ('FIBRO-2021.50.020', N'Columna guia Fibro D20x150', N'Columna guia rectificada D20x150mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.020', 'D20 x L150mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 22.00, 10, 2, 6, 2, 4),
    ('FIBRO-2021.50.025', N'Columna guia Fibro D25x160', N'Columna guia rectificada D25x160mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.025', 'D25 x L160mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 28.00, 10, 2, 6, 2, 4),
    ('FIBRO-2021.50.032', N'Columna guia Fibro D32x200', N'Columna guia rectificada D32x200mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.032', 'D32 x L200mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 35.00, 10, 2, 5, 2, 4),
    ('FIBRO-2021.50.038', N'Columna guia Fibro D38x220', N'Columna guia rectificada D38x220mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.038', 'D38 x L220mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 42.00, 10, 2, 4, 2, 4),
    ('FIBRO-2021.50.040', N'Columna guia Fibro D40x250', N'Columna guia rectificada D40x250mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.040', 'D40 x L250mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 48.00, 10, 2, 4, 2, 4),
    ('FIBRO-2021.50.045', N'Columna guia Fibro D45x280', N'Columna guia rectificada D45x280mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.045', 'D45 x L280mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 55.00, 10, 2, 3, 2, 3),
    ('FIBRO-2021.50.048', N'Columna guia Fibro D48x300', N'Columna guia rectificada D48x300mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.048', 'D48 x L300mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 62.00, 10, 2, 3, 2, 3),
    ('FIBRO-2021.50.050', N'Columna guia Fibro D50x320', N'Columna guia rectificada D50x320mm', 'guide_pillar', 0, 1, 'Fibro', '2021.50.050', 'D50 x L320mm', 'Acero 1.7131 (16MnCr5)', NULL, NULL, 68.00, 10, 2, 3, 2, 3),

    -- === GUIDE BUSHINGS: Fibro 2022 series ===
    ('FIBRO-2022.70.020', N'Casquillo guia Fibro D20', N'Casquillo guia con bolas D20mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.020', 'D20 x L48mm', 'Acero cementado + bolas', NULL, NULL, 32.00, 10, 2, 6, 2, 4),
    ('FIBRO-2022.70.025', N'Casquillo guia Fibro D25', N'Casquillo guia con bolas D25mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.025', 'D25 x L55mm', 'Acero cementado + bolas', NULL, NULL, 38.00, 10, 2, 6, 2, 4),
    ('FIBRO-2022.70.032', N'Casquillo guia Fibro D32', N'Casquillo guia con bolas D32mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.032', 'D32 x L68mm', 'Acero cementado + bolas', NULL, NULL, 45.00, 10, 2, 5, 2, 4),
    ('FIBRO-2022.70.038', N'Casquillo guia Fibro D38', N'Casquillo guia con bolas D38mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.038', 'D38 x L75mm', 'Acero cementado + bolas', NULL, NULL, 52.00, 10, 2, 4, 2, 4),
    ('FIBRO-2022.70.040', N'Casquillo guia Fibro D40', N'Casquillo guia con bolas D40mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.040', 'D40 x L80mm', 'Acero cementado + bolas', NULL, NULL, 56.00, 10, 2, 4, 2, 4),
    ('FIBRO-2022.70.045', N'Casquillo guia Fibro D45', N'Casquillo guia con bolas D45mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.045', 'D45 x L88mm', 'Acero cementado + bolas', NULL, NULL, 62.00, 10, 2, 3, 2, 3),
    ('FIBRO-2022.70.048', N'Casquillo guia Fibro D48', N'Casquillo guia con bolas D48mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.048', 'D48 x L92mm', 'Acero cementado + bolas', NULL, NULL, 68.00, 10, 2, 3, 2, 3),
    ('FIBRO-2022.70.050', N'Casquillo guia Fibro D50', N'Casquillo guia con bolas D50mm', 'guide_bush', 0, 1, 'Fibro', '2022.70.050', 'D50 x L96mm', 'Acero cementado + bolas', NULL, NULL, 75.00, 10, 2, 3, 2, 3),

    -- === DOWEL PINS: DIN 6325 ===
    ('DIN6325-H6-006', N'Pasador cilindr. DIN6325 D6x30', N'Pasador cilindrico templado DIN 6325 D6x30mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D6 x L30mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 0.45, 3, 50, 200, 30, 50),
    ('DIN6325-H6-008', N'Pasador cilindr. DIN6325 D8x40', N'Pasador cilindrico templado DIN 6325 D8x40mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D8 x L40mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 0.55, 3, 50, 180, 30, 50),
    ('DIN6325-H6-010', N'Pasador cilindr. DIN6325 D10x50', N'Pasador cilindrico templado DIN 6325 D10x50mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D10 x L50mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 0.75, 3, 25, 150, 20, 40),
    ('DIN6325-H6-012', N'Pasador cilindr. DIN6325 D12x60', N'Pasador cilindrico templado DIN 6325 D12x60mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D12 x L60mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 1.10, 3, 25, 120, 20, 40),
    ('DIN6325-H6-014', N'Pasador cilindr. DIN6325 D14x70', N'Pasador cilindrico templado DIN 6325 D14x70mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D14 x L70mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 1.50, 3, 25, 80, 15, 30),
    ('DIN6325-H6-016', N'Pasador cilindr. DIN6325 D16x80', N'Pasador cilindrico templado DIN 6325 D16x80mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D16 x L80mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 2.00, 3, 25, 60, 10, 20),
    ('DIN6325-H6-018', N'Pasador cilindr. DIN6325 D18x90', N'Pasador cilindrico templado DIN 6325 D18x90mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D18 x L90mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 2.80, 3, 10, 40, 8, 15),
    ('DIN6325-H6-020', N'Pasador cilindr. DIN6325 D20x100', N'Pasador cilindrico templado DIN 6325 D20x100mm', 'dowel', 0, 1, 'DIN Standard', 'DIN 6325', 'D20 x L100mm', 'Acero 100Cr6 templado 60HRC', NULL, NULL, 3.50, 3, 10, 30, 5, 10),

    -- === SOCKET HEAD SCREWS: DIN 912 ===
    ('DIN912-12.9-M06', N'Tornillo Allen DIN912 M6x25 12.9', N'Tornillo cabeza cilindrica hexagonal interior M6x25mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M6 x L25mm', 'Acero 12.9 pavonado', NULL, NULL, 0.18, 3, 100, 500, 50, 100),
    ('DIN912-12.9-M08', N'Tornillo Allen DIN912 M8x30 12.9', N'Tornillo cabeza cilindrica hexagonal interior M8x30mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M8 x L30mm', 'Acero 12.9 pavonado', NULL, NULL, 0.25, 3, 100, 400, 50, 100),
    ('DIN912-12.9-M10', N'Tornillo Allen DIN912 M10x35 12.9', N'Tornillo cabeza cilindrica hexagonal interior M10x35mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M10 x L35mm', 'Acero 12.9 pavonado', NULL, NULL, 0.40, 3, 50, 300, 40, 80),
    ('DIN912-12.9-M12', N'Tornillo Allen DIN912 M12x40 12.9', N'Tornillo cabeza cilindrica hexagonal interior M12x40mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M12 x L40mm', 'Acero 12.9 pavonado', NULL, NULL, 0.55, 3, 50, 250, 30, 60),
    ('DIN912-12.9-M14', N'Tornillo Allen DIN912 M14x50 12.9', N'Tornillo cabeza cilindrica hexagonal interior M14x50mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M14 x L50mm', 'Acero 12.9 pavonado', NULL, NULL, 0.80, 3, 50, 150, 20, 40),
    ('DIN912-12.9-M16', N'Tornillo Allen DIN912 M16x60 12.9', N'Tornillo cabeza cilindrica hexagonal interior M16x60mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M16 x L60mm', 'Acero 12.9 pavonado', NULL, NULL, 1.10, 3, 25, 100, 15, 30),
    ('DIN912-12.9-M18', N'Tornillo Allen DIN912 M18x70 12.9', N'Tornillo cabeza cilindrica hexagonal interior M18x70mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M18 x L70mm', 'Acero 12.9 pavonado', NULL, NULL, 1.60, 3, 25, 60, 10, 20),
    ('DIN912-12.9-M20', N'Tornillo Allen DIN912 M20x80 12.9', N'Tornillo cabeza cilindrica hexagonal interior M20x80mm clase 12.9', 'screw', 0, 1, 'DIN Standard', 'DIN 912', 'M20 x L80mm', 'Acero 12.9 pavonado', NULL, NULL, 2.20, 3, 25, 40, 8, 15),

    -- === BALL BEARINGS for Guide Systems ===
    ('FIBRO-2082.41.020', N'Jaula bolas guia D20', N'Jaula de bolas para columna guia D20mm', 'ball_bearing', 0, 1, 'Fibro', '2082.41.020', 'D20 int.', 'Acero cromado + lat\u00F3n', NULL, NULL, 18.00, 10, 2, 8, 2, 4),
    ('FIBRO-2082.41.025', N'Jaula bolas guia D25', N'Jaula de bolas para columna guia D25mm', 'ball_bearing', 0, 1, 'Fibro', '2082.41.025', 'D25 int.', 'Acero cromado + laton', NULL, NULL, 22.00, 10, 2, 6, 2, 4),
    ('FIBRO-2082.41.032', N'Jaula bolas guia D32', N'Jaula de bolas para columna guia D32mm', 'ball_bearing', 0, 1, 'Fibro', '2082.41.032', 'D32 int.', 'Acero cromado + laton', NULL, NULL, 28.00, 10, 2, 5, 2, 4),
    ('FIBRO-2082.41.040', N'Jaula bolas guia D40', N'Jaula de bolas para columna guia D40mm', 'ball_bearing', 0, 1, 'Fibro', '2082.41.040', 'D40 int.', 'Acero cromado + laton', NULL, NULL, 35.00, 10, 2, 4, 2, 3);

    PRINT '  + Seeded 56 standard normalized components (Fibro springs/pillars/bushings, DIN dowels/screws, ball bearings)';
END
ELSE
    PRINT '  ~ Fibro components already seeded — skipping';
GO


-- ============================================================================
-- FEATURE 3: Post-mortem / Scrap Learning
-- ============================================================================
PRINT '--- 3. Scrap Post-mortem & Life Statistics ---';

-- 3.1 Add scrap analysis columns to spare_part_inventory
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='scrap_cause_category')
    ALTER TABLE maintenance.spare_part_inventory ADD scrap_cause_category VARCHAR(30) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='scrap_linked_8d_id')
    ALTER TABLE maintenance.spare_part_inventory ADD scrap_linked_8d_id UNIQUEIDENTIFIER NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='actual_life_strokes')
    ALTER TABLE maintenance.spare_part_inventory ADD actual_life_strokes INT NULL;
GO

-- CHECK constraint for scrap cause category
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_spi_scrap_cause')
    ALTER TABLE maintenance.spare_part_inventory ADD CONSTRAINT CK_spi_scrap_cause
        CHECK (scrap_cause_category IS NULL OR scrap_cause_category IN (
            'rotura', 'desgaste', 'defecto_fabricacion', 'defecto_material', 'error_montaje', 'obsolescencia'
        ));
GO

PRINT '  + Added scrap analysis columns to spare_part_inventory';

-- 3.2 View: Component Life Statistics
IF OBJECT_ID('maintenance.v_component_life_statistics', 'V') IS NOT NULL
    DROP VIEW maintenance.v_component_life_statistics;
GO
CREATE VIEW maintenance.v_component_life_statistics AS
SELECT
    spi.component_category,
    COUNT(*) AS total_scrapped,
    AVG(CAST(spi.actual_life_strokes AS FLOAT)) AS avg_life_strokes,
    STDEV(CAST(spi.actual_life_strokes AS FLOAT)) AS stdev_life_strokes,
    MIN(spi.actual_life_strokes) AS min_life_strokes,
    MAX(spi.actual_life_strokes) AS max_life_strokes,
    -- Scrap cause breakdown
    SUM(CASE WHEN spi.scrap_cause_category = 'rotura' THEN 1 ELSE 0 END) AS cnt_rotura,
    SUM(CASE WHEN spi.scrap_cause_category = 'desgaste' THEN 1 ELSE 0 END) AS cnt_desgaste,
    SUM(CASE WHEN spi.scrap_cause_category = 'defecto_fabricacion' THEN 1 ELSE 0 END) AS cnt_defecto_fab,
    SUM(CASE WHEN spi.scrap_cause_category = 'defecto_material' THEN 1 ELSE 0 END) AS cnt_defecto_mat,
    SUM(CASE WHEN spi.scrap_cause_category = 'error_montaje' THEN 1 ELSE 0 END) AS cnt_error_montaje,
    SUM(CASE WHEN spi.scrap_cause_category = 'obsolescencia' THEN 1 ELSE 0 END) AS cnt_obsolescencia
FROM maintenance.spare_part_inventory spi
WHERE spi.status = 'chatarra'
  AND spi.actual_life_strokes IS NOT NULL
GROUP BY spi.component_category;
GO
PRINT '  + Created maintenance.v_component_life_statistics';
GO


-- ============================================================================
-- SUMMARY
-- ============================================================================
PRINT '';
PRINT '=== Migration 132 Complete ===';
PRINT '  1 new table:  maintenance.component_cannibalism';
PRINT '  2 new views:  maintenance.v_cannibalism_active, maintenance.v_component_life_statistics';
PRINT '  12+ new columns on master.normalized_components';
PRINT '  3 new columns on maintenance.spare_part_inventory (scrap analysis)';
PRINT '  56 seed records: standard Fibro/DIN normalized components';
PRINT '  4 new indexes';
PRINT 'End: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO
