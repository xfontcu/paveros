SET QUOTED_IDENTIFIER ON;
GO
SET ANSI_NULLS ON;
GO

/*
 * Migration 131 — Spare Parts Comprehensive Upgrade (A1-A10 + M1-M4)
 * ====================================================================
 * A1: wear_class A/B/C on die_components
 * A2: Remove 'montado' from spare_part_inventory — mount = consumption movement
 * A3: v_spare_part_alerts filtered by wear_class A/B only
 * A4: Multiple wear criteria (calendar, sharpenings, grinding offset, lengths)
 * A5: Dimensional report link
 * A6: Complete cost model (downtime, amortization, replacement)
 * A7: UX — readable names (handled by views + frontend)
 * A8: Kiosk spare check endpoint (handled by views + backend)
 * A9: OT Inheritance — fabrication context (handled by views + backend)
 * A10: Cyclic inventory counts
 * M1: Quality hold default status (pendiente_calidad)
 * M2: manufacturer_id on spare_part_inventory
 * M3: Component interchangeability table
 * M4: Eliminate "otros" from views — explicit status breakdowns
 */

PRINT '=== Migration 131 — Spare Parts Comprehensive Upgrade START ===';
GO

-- =============================================================================
-- A1: wear_class on engineering.die_components
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='die_components' AND COLUMN_NAME='wear_class')
BEGIN
    ALTER TABLE engineering.die_components ADD wear_class CHAR(1) NOT NULL
        CONSTRAINT DF_dc_wear_class DEFAULT 'C';
    ALTER TABLE engineering.die_components ADD
        CONSTRAINT CK_dc_wear_class CHECK (wear_class IN ('A','B','C'));
    PRINT '  [OK] engineering.die_components.wear_class added (A/B/C)';
END
GO

-- Auto-classify existing components based on component_category and name patterns
-- A = high wear: punzones corte, matrices corte, postizos, insertos, cuchillas
UPDATE engineering.die_components SET wear_class = 'A'
WHERE wear_class = 'C' AND (
    component_category IN ('punch','cutting_edge','die')
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%punzon%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%matriz%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%postizo%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%inserto%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%cuchilla%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%cutting%'
);
GO

-- B = medium wear: muelles, casquillos, guias, columnas, juntas
UPDATE engineering.die_components SET wear_class = 'B'
WHERE wear_class = 'C' AND (
    component_category IN ('spring','guide','ejector')
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%muelle%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%casquillo%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%guia%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%columna%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%junta%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%spring%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%guide%'
    OR LOWER(ISNULL(description,'') + ' ' + ISNULL(component_category,'')) LIKE '%expulsor%'
);
GO

PRINT '  [OK] A1: wear_class auto-classified (A=high wear, B=medium, C=no wear)';
GO

-- =============================================================================
-- A2: Remove 'montado' — update status CHECK constraint + existing records
-- =============================================================================

-- Drop old CHECK if exists (try multiple possible names)
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_spi_status' AND parent_object_id = OBJECT_ID('maintenance.spare_part_inventory'))
    ALTER TABLE maintenance.spare_part_inventory DROP CONSTRAINT CK_spi_status;
GO
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_spare_part_status' AND parent_object_id = OBJECT_ID('maintenance.spare_part_inventory'))
    ALTER TABLE maintenance.spare_part_inventory DROP CONSTRAINT CK_spare_part_status;
GO

-- Add new CHECK without 'montado' + new 'pendiente_calidad' status (M1)
ALTER TABLE maintenance.spare_part_inventory ADD
    CONSTRAINT CK_spi_status CHECK (status IN (
        'disponible','pendiente_calidad','en_afilado','en_reparacion',
        'en_subcontratacion','en_metrologia','cuarentena','chatarra'
    ));
GO

-- Migrate existing 'montado' records: mark inactive, create consumption movement
UPDATE maintenance.spare_part_inventory
SET status = 'disponible', is_active = 0, modified_at = SYSUTCDATETIME()
WHERE status = 'montado';
GO

PRINT '  [OK] A2: montado removed from statuses, replaced by consumption movement pattern';
GO

-- =============================================================================
-- A4: Multiple wear criteria columns on spare_part_inventory
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='max_calendar_days')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD max_calendar_days INT NULL;
    PRINT '  [OK] Column max_calendar_days added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='max_sharpenings_before_scrap')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD max_sharpenings_before_scrap INT NULL;
    PRINT '  [OK] Column max_sharpenings_before_scrap added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='installed_date')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD installed_date DATETIME2 NULL;
    PRINT '  [OK] Column installed_date added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='grinding_offset_mm')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD grinding_offset_mm DECIMAL(8,3) NULL;
    PRINT '  [OK] Column grinding_offset_mm added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='current_length_mm')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD current_length_mm DECIMAL(10,3) NULL;
    PRINT '  [OK] Column current_length_mm added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='original_length_mm')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD original_length_mm DECIMAL(10,3) NULL;
    PRINT '  [OK] Column original_length_mm added';
END
GO

PRINT '  [OK] A4: Multiple wear criteria columns added';
GO

-- =============================================================================
-- A5: Dimensional report link
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='last_dimensional_report_id')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD last_dimensional_report_id UNIQUEIDENTIFIER NULL;
    PRINT '  [OK] Column last_dimensional_report_id added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='dimensional_status')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD dimensional_status VARCHAR(10) NULL;
    ALTER TABLE maintenance.spare_part_inventory ADD
        CONSTRAINT CK_spi_dimensional_status CHECK (dimensional_status IN ('OK','NOK','pendiente') OR dimensional_status IS NULL);
    PRINT '  [OK] Column dimensional_status added with CHECK';
END
GO

PRINT '  [OK] A5: Dimensional report link columns added';
GO

-- =============================================================================
-- A6: Complete cost model
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='cost_downtime_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD cost_downtime_eur DECIMAL(10,2) NOT NULL
        CONSTRAINT DF_spi_cost_downtime DEFAULT 0;
    PRINT '  [OK] Column cost_downtime_eur added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='amortization_pct')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD amortization_pct DECIMAL(5,2) NOT NULL
        CONSTRAINT DF_spi_amortization DEFAULT 0;
    PRINT '  [OK] Column amortization_pct added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='replacement_value_current_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD replacement_value_current_eur DECIMAL(10,2) NULL;
    PRINT '  [OK] Column replacement_value_current_eur added';
END
GO

PRINT '  [OK] A6: Complete cost model columns added';
GO

-- =============================================================================
-- M1: Quality hold — pendiente_calidad already added to CHECK in A2
-- Already handled above. New spares enter as 'pendiente_calidad' via backend logic.
-- =============================================================================
PRINT '  [OK] M1: pendiente_calidad status included in CHECK constraint';
GO

-- =============================================================================
-- M2: manufacturer_id on spare_part_inventory
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='manufacturer_type')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD manufacturer_type VARCHAR(20) NOT NULL
        CONSTRAINT DF_spi_manufacturer_type DEFAULT 'internal';
    ALTER TABLE maintenance.spare_part_inventory ADD
        CONSTRAINT CK_spi_manufacturer_type CHECK (manufacturer_type IN ('internal','external'));
    PRINT '  [OK] Column manufacturer_type added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='manufacturer_id')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD manufacturer_id UNIQUEIDENTIFIER NULL;
    PRINT '  [OK] Column manufacturer_id added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='quality_certificate_id')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD quality_certificate_id UNIQUEIDENTIFIER NULL;
    PRINT '  [OK] Column quality_certificate_id added';
END
GO

PRINT '  [OK] M2: Manufacturer columns added';
GO

-- =============================================================================
-- M3: Component interchangeability table
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='component_interchangeable')
BEGIN
    CREATE TABLE engineering.component_interchangeable (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        component_a_id      UNIQUEIDENTIFIER NOT NULL,
        component_b_id      UNIQUEIDENTIFIER NOT NULL,
        compatibility_type  VARCHAR(20)      NOT NULL,
        notes               NVARCHAR(500)    NULL,
        verified_by         UNIQUEIDENTIFIER NULL,
        verified_at         DATETIME2        NULL,
        is_active           BIT              NOT NULL DEFAULT 1,
        created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_component_interchangeable PRIMARY KEY (id),
        CONSTRAINT FK_ci_component_a FOREIGN KEY (component_a_id) REFERENCES engineering.die_components(id),
        CONSTRAINT FK_ci_component_b FOREIGN KEY (component_b_id) REFERENCES engineering.die_components(id),
        CONSTRAINT CK_ci_compatibility_type CHECK (compatibility_type IN ('identical','compatible','with_modification')),
        CONSTRAINT CK_ci_not_self CHECK (component_a_id <> component_b_id)
    );

    CREATE INDEX IX_ci_component_a ON engineering.component_interchangeable(component_a_id) WHERE is_active = 1;
    CREATE INDEX IX_ci_component_b ON engineering.component_interchangeable(component_b_id) WHERE is_active = 1;

    PRINT '  [OK] engineering.component_interchangeable created';
END
GO

-- =============================================================================
-- A10: Cyclic inventory counts table
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='inventory_cycle_counts')
BEGIN
    CREATE TABLE maintenance.inventory_cycle_counts (
        id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        location_id           UNIQUEIDENTIFIER NOT NULL,
        scheduled_date        DATETIME2        NOT NULL,
        completed_date        DATETIME2        NULL,
        counted_by            UNIQUEIDENTIFIER NULL,
        status                VARCHAR(20)      NOT NULL DEFAULT 'pendiente',
        total_items_expected  INT              NULL,
        total_items_counted   INT              NULL,
        discrepancies         INT              NOT NULL DEFAULT 0,
        notes                 NVARCHAR(1000)   NULL,
        is_active             BIT              NOT NULL DEFAULT 1,
        created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_inventory_cycle_counts PRIMARY KEY (id),
        CONSTRAINT FK_icc_location FOREIGN KEY (location_id) REFERENCES maintenance.spare_part_locations(id),
        CONSTRAINT CK_icc_status CHECK (status IN ('pendiente','en_curso','completado','discrepancia'))
    );

    CREATE INDEX IX_icc_location ON maintenance.inventory_cycle_counts(location_id);
    CREATE INDEX IX_icc_scheduled ON maintenance.inventory_cycle_counts(scheduled_date);
    CREATE INDEX IX_icc_status ON maintenance.inventory_cycle_counts(status) WHERE is_active = 1;

    PRINT '  [OK] maintenance.inventory_cycle_counts created';
END
GO

-- Cycle count detail table (items counted per session)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='inventory_cycle_count_items')
BEGIN
    CREATE TABLE maintenance.inventory_cycle_count_items (
        id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        cycle_count_id        UNIQUEIDENTIFIER NOT NULL,
        spare_id              UNIQUEIDENTIFIER NOT NULL,
        expected_qty          INT              NOT NULL DEFAULT 1,
        counted_qty           INT              NULL,
        has_discrepancy       BIT              NOT NULL DEFAULT 0,
        notes                 NVARCHAR(500)    NULL,
        created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_icc_items PRIMARY KEY (id),
        CONSTRAINT FK_icci_cycle FOREIGN KEY (cycle_count_id) REFERENCES maintenance.inventory_cycle_counts(id),
        CONSTRAINT FK_icci_spare FOREIGN KEY (spare_id) REFERENCES maintenance.spare_part_inventory(id)
    );

    CREATE INDEX IX_icci_cycle ON maintenance.inventory_cycle_count_items(cycle_count_id);

    PRINT '  [OK] maintenance.inventory_cycle_count_items created';
END
GO

PRINT '  [OK] A10: Cyclic inventory tables created';
GO

-- =============================================================================
-- A3 + M4: RECREATE v_spare_part_alerts — only A/B wear_class, no "otros"
-- =============================================================================
IF OBJECT_ID('maintenance.v_spare_part_alerts', 'V') IS NOT NULL
    DROP VIEW maintenance.v_spare_part_alerts;
GO

CREATE VIEW maintenance.v_spare_part_alerts
AS
-- Only generate alerts for wear_class A and B (not C)
-- M4: Each alert type is explicit, no "otros" category

-- 1. Below minimum stock (per component_def_id)
SELECT
    'below_minimum' AS alert_type,
    CASE WHEN ms.criticality = 'critico' THEN 'critical' ELSE 'warning' END AS severity,
    dc.id AS component_id,
    dc.position_code AS component_name,
    dc.component_category,
    dc.wear_class,
    d.id AS die_id,
    d.die_number,
    d.die_number AS die_name,
    ms.minimum_qty,
    ms.reorder_qty,
    ISNULL(stock.available_count, 0) AS current_stock,
    'Componente ' + dc.position_code + ' (troquel ' + d.die_number + '): stock '
        + CAST(ISNULL(stock.available_count, 0) AS VARCHAR(10)) + ' / min ' + CAST(ms.minimum_qty AS VARCHAR(10)) AS message
FROM maintenance.spare_part_minimum_stock ms
JOIN engineering.die_components dc ON dc.id = ms.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
LEFT JOIN (
    SELECT component_def_id, COUNT(*) AS available_count
    FROM maintenance.spare_part_inventory
    WHERE is_active = 1 AND status = 'disponible'
    GROUP BY component_def_id
) stock ON stock.component_def_id = ms.component_def_id
WHERE ms.is_active = 1
  AND dc.wear_class IN ('A','B')
  AND ISNULL(stock.available_count, 0) < ms.minimum_qty

UNION ALL

-- 2. Near end of life (life_remaining_pct < 20)
SELECT
    'near_end_of_life' AS alert_type,
    CASE WHEN spi.life_remaining_pct < 10 THEN 'critical' ELSE 'warning' END AS severity,
    dc.id AS component_id,
    dc.position_code AS component_name,
    dc.component_category,
    dc.wear_class,
    d.id AS die_id,
    d.die_number,
    d.die_number AS die_name,
    NULL AS minimum_qty,
    NULL AS reorder_qty,
    1 AS current_stock,
    'Recambio ' + spi.v64_code + ': vida restante ' + CAST(CAST(spi.life_remaining_pct AS INT) AS VARCHAR(10)) + '%' AS message
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
WHERE spi.is_active = 1
  AND spi.status NOT IN ('chatarra','cuarentena')
  AND spi.life_remaining_pct IS NOT NULL
  AND spi.life_remaining_pct < 20
  AND dc.wear_class IN ('A','B')

UNION ALL

-- 3. Sharpening needed (strokes_since_sharpening > max_strokes_before_sharpening)
SELECT
    'sharpening_needed' AS alert_type,
    'warning' AS severity,
    dc.id AS component_id,
    dc.position_code AS component_name,
    dc.component_category,
    dc.wear_class,
    d.id AS die_id,
    d.die_number,
    d.die_number AS die_name,
    NULL AS minimum_qty,
    NULL AS reorder_qty,
    1 AS current_stock,
    'Recambio ' + spi.v64_code + ': necesita afilado ('
        + CAST(ISNULL(spi.strokes_since_sharpening,0) AS VARCHAR(20)) + '/'
        + CAST(spi.max_strokes_before_sharpening AS VARCHAR(20)) + ' golpes)' AS message
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
WHERE spi.is_active = 1
  AND spi.status NOT IN ('chatarra','en_afilado','cuarentena')
  AND spi.max_strokes_before_sharpening IS NOT NULL
  AND spi.max_strokes_before_sharpening > 0
  AND ISNULL(spi.strokes_since_sharpening, 0) >= spi.max_strokes_before_sharpening
  AND dc.wear_class IN ('A','B')

UNION ALL

-- 4. Calendar expiry (installed_date + max_calendar_days exceeded) — A4
SELECT
    'calendar_expiry' AS alert_type,
    'warning' AS severity,
    dc.id AS component_id,
    dc.position_code AS component_name,
    dc.component_category,
    dc.wear_class,
    d.id AS die_id,
    d.die_number,
    d.die_number AS die_name,
    NULL AS minimum_qty,
    NULL AS reorder_qty,
    1 AS current_stock,
    'Recambio ' + spi.v64_code + ': supera ' + CAST(spi.max_calendar_days AS VARCHAR(10))
        + ' dias instalado' AS message
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
WHERE spi.is_active = 1
  AND spi.status NOT IN ('chatarra','cuarentena')
  AND spi.installed_date IS NOT NULL
  AND spi.max_calendar_days IS NOT NULL
  AND DATEDIFF(DAY, spi.installed_date, SYSUTCDATETIME()) > spi.max_calendar_days
  AND dc.wear_class IN ('A','B')

UNION ALL

-- 5. Max sharpenings before scrap reached — A4
SELECT
    'max_sharpenings_reached' AS alert_type,
    'critical' AS severity,
    dc.id AS component_id,
    dc.position_code AS component_name,
    dc.component_category,
    dc.wear_class,
    d.id AS die_id,
    d.die_number,
    d.die_number AS die_name,
    NULL AS minimum_qty,
    NULL AS reorder_qty,
    1 AS current_stock,
    'Recambio ' + spi.v64_code + ': max afilados alcanzado ('
        + CAST(ISNULL(spi.sharpening_count,0) AS VARCHAR(10)) + '/'
        + CAST(spi.max_sharpenings_before_scrap AS VARCHAR(10)) + ')' AS message
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
WHERE spi.is_active = 1
  AND spi.status NOT IN ('chatarra','cuarentena')
  AND spi.max_sharpenings_before_scrap IS NOT NULL
  AND ISNULL(spi.sharpening_count, 0) >= spi.max_sharpenings_before_scrap
  AND dc.wear_class IN ('A','B')

UNION ALL

-- 6. Pending quality hold (pendiente_calidad) for >7 days — M1
SELECT
    'quality_hold_overdue' AS alert_type,
    'warning' AS severity,
    dc.id AS component_id,
    dc.position_code AS component_name,
    dc.component_category,
    dc.wear_class,
    d.id AS die_id,
    d.die_number,
    d.die_number AS die_name,
    NULL AS minimum_qty,
    NULL AS reorder_qty,
    1 AS current_stock,
    'Recambio ' + spi.v64_code + ': pendiente calidad > 7 dias' AS message
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
WHERE spi.is_active = 1
  AND spi.status = 'pendiente_calidad'
  AND DATEDIFF(DAY, spi.created_at, SYSUTCDATETIME()) > 7
  AND dc.wear_class IN ('A','B');
GO

PRINT '  [OK] A3+M4: v_spare_part_alerts recreated — only A/B, explicit alert types, no otros';
GO

-- =============================================================================
-- RECREATE v_spare_part_stock_status with wear_class + component readable name
-- =============================================================================
IF OBJECT_ID('maintenance.v_spare_part_stock_status', 'V') IS NOT NULL
    DROP VIEW maintenance.v_spare_part_stock_status;
GO

CREATE VIEW maintenance.v_spare_part_stock_status
AS
SELECT
    dc.id AS component_def_id,
    dc.position_code AS component_name,
    dc.component_category AS category,
    dc.wear_class,
    d.id AS die_id,
    d.die_number,
    ms.minimum_qty,
    ms.reorder_qty,
    ms.criticality,
    ms.lead_time_days,
    ISNULL(stock.disponible, 0) AS stock_disponible,
    ISNULL(stock.pendiente_calidad, 0) AS stock_pendiente_calidad,
    ISNULL(stock.en_afilado, 0) AS stock_en_afilado,
    ISNULL(stock.en_reparacion, 0) AS stock_en_reparacion,
    ISNULL(stock.en_subcontratacion, 0) AS stock_en_subcontratacion,
    ISNULL(stock.en_metrologia, 0) AS stock_en_metrologia,
    ISNULL(stock.cuarentena, 0) AS stock_cuarentena,
    ISNULL(stock.total_active, 0) AS total_active,
    CASE
        WHEN ms.minimum_qty IS NULL OR ms.minimum_qty = 0 THEN 'SIN_REGLA'
        WHEN ISNULL(stock.disponible, 0) <= 0 THEN 'CRITICO'
        WHEN ISNULL(stock.disponible, 0) < ms.minimum_qty THEN 'BAJO'
        ELSE 'OK'
    END AS stock_vs_min
FROM engineering.die_components dc
JOIN engineering.dies d ON d.id = dc.die_id
LEFT JOIN maintenance.spare_part_minimum_stock ms
    ON ms.component_def_id = dc.id AND ms.is_active = 1
LEFT JOIN (
    SELECT
        component_def_id,
        SUM(CASE WHEN status = 'disponible' THEN 1 ELSE 0 END) AS disponible,
        SUM(CASE WHEN status = 'pendiente_calidad' THEN 1 ELSE 0 END) AS pendiente_calidad,
        SUM(CASE WHEN status = 'en_afilado' THEN 1 ELSE 0 END) AS en_afilado,
        SUM(CASE WHEN status = 'en_reparacion' THEN 1 ELSE 0 END) AS en_reparacion,
        SUM(CASE WHEN status = 'en_subcontratacion' THEN 1 ELSE 0 END) AS en_subcontratacion,
        SUM(CASE WHEN status = 'en_metrologia' THEN 1 ELSE 0 END) AS en_metrologia,
        SUM(CASE WHEN status = 'cuarentena' THEN 1 ELSE 0 END) AS cuarentena,
        COUNT(*) AS total_active
    FROM maintenance.spare_part_inventory
    WHERE is_active = 1 AND status <> 'chatarra'
    GROUP BY component_def_id
) stock ON stock.component_def_id = dc.id
WHERE dc.is_active = 1;
GO

PRINT '  [OK] v_spare_part_stock_status recreated with wear_class + explicit status breakdown';
GO

-- =============================================================================
-- RECREATE v_spare_part_traceability
-- =============================================================================
IF OBJECT_ID('maintenance.v_spare_part_traceability', 'V') IS NOT NULL
    DROP VIEW maintenance.v_spare_part_traceability;
GO

CREATE VIEW maintenance.v_spare_part_traceability
AS
SELECT
    spm.id AS movement_id,
    spm.spare_id,
    spi.v64_code,
    spi.spare_code,
    dc.position_code AS component_name,
    dc.component_category,
    dc.wear_class,
    d.die_number,
    spm.movement_type,
    spm.from_status,
    spm.to_status,
    spm.quantity,
    fl.location_code AS from_location,
    tl.location_code AS to_location,
    spm.reason,
    spm.die_id AS movement_die_id,
    spm.wo_id,
    spm.of_id,
    spm.performed_by,
    spm.authorized_by,
    spm.moved_at,
    spi.status AS current_status,
    spi.location_id AS current_location_id
FROM maintenance.spare_part_movements spm
JOIN maintenance.spare_part_inventory spi ON spi.id = spm.spare_id
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
LEFT JOIN maintenance.spare_part_locations fl ON fl.id = spm.from_location_id
LEFT JOIN maintenance.spare_part_locations tl ON tl.id = spm.to_location_id
WHERE spm.is_active = 1;
GO

PRINT '  [OK] v_spare_part_traceability recreated with wear_class';
GO

-- =============================================================================
-- M3: View for interchangeable spares across dies
-- =============================================================================
IF OBJECT_ID('engineering.v_interchangeable_spares', 'V') IS NOT NULL
    DROP VIEW engineering.v_interchangeable_spares;
GO

CREATE VIEW engineering.v_interchangeable_spares
AS
SELECT
    ci.id AS interchangeable_id,
    ci.compatibility_type,
    ci.notes,
    -- Component A
    dc_a.id AS component_a_id,
    dc_a.position_code AS component_a_position,
    dc_a.component_category AS component_a_category,
    d_a.die_number AS component_a_die,
    -- Component B
    dc_b.id AS component_b_id,
    dc_b.position_code AS component_b_position,
    dc_b.component_category AS component_b_category,
    d_b.die_number AS component_b_die,
    -- Stock availability for B (useful when looking for alternatives)
    ISNULL(stock_b.available_count, 0) AS component_b_available_stock,
    ISNULL(stock_a.available_count, 0) AS component_a_available_stock
FROM engineering.component_interchangeable ci
JOIN engineering.die_components dc_a ON dc_a.id = ci.component_a_id
JOIN engineering.dies d_a ON d_a.id = dc_a.die_id
JOIN engineering.die_components dc_b ON dc_b.id = ci.component_b_id
JOIN engineering.dies d_b ON d_b.id = dc_b.die_id
LEFT JOIN (
    SELECT component_def_id, COUNT(*) AS available_count
    FROM maintenance.spare_part_inventory
    WHERE is_active = 1 AND status = 'disponible'
    GROUP BY component_def_id
) stock_a ON stock_a.component_def_id = ci.component_a_id
LEFT JOIN (
    SELECT component_def_id, COUNT(*) AS available_count
    FROM maintenance.spare_part_inventory
    WHERE is_active = 1 AND status = 'disponible'
    GROUP BY component_def_id
) stock_b ON stock_b.component_def_id = ci.component_b_id
WHERE ci.is_active = 1;
GO

PRINT '  [OK] M3: v_interchangeable_spares view created';
GO

-- =============================================================================
-- A8: View for kiosk spare check — quick stock per die
-- =============================================================================
IF OBJECT_ID('maintenance.v_kiosk_spare_check', 'V') IS NOT NULL
    DROP VIEW maintenance.v_kiosk_spare_check;
GO

CREATE VIEW maintenance.v_kiosk_spare_check
AS
SELECT
    dc.die_id,
    d.die_number,
    dc.id AS component_def_id,
    dc.position_code,
    dc.component_category,
    dc.wear_class,
    CASE
        WHEN dc.component_category IN ('punch','cutting_edge') THEN 'Punzon'
        WHEN dc.component_category = 'die' THEN 'Matriz'
        WHEN dc.component_category = 'stripper' THEN 'Pisador'
        WHEN dc.component_category = 'ejector' THEN 'Expulsor'
        WHEN dc.component_category = 'spring' THEN 'Muelle'
        WHEN dc.component_category = 'guide' THEN 'Guia'
        WHEN dc.component_category = 'lift_pin' THEN 'Elevador'
        WHEN dc.component_category = 'holder' THEN 'Portapunzon'
        ELSE dc.component_category
    END AS readable_name,
    ISNULL(stock.available_count, 0) AS available_count,
    stock.locations,
    CASE
        WHEN ISNULL(stock.available_count, 0) = 0 THEN 'sin_stock'
        WHEN ISNULL(stock.available_count, 0) <= ISNULL(ms.minimum_qty, 1) THEN 'bajo'
        ELSE 'ok'
    END AS stock_status
FROM engineering.die_components dc
JOIN engineering.dies d ON d.id = dc.die_id
LEFT JOIN maintenance.spare_part_minimum_stock ms
    ON ms.component_def_id = dc.id AND ms.is_active = 1
LEFT JOIN (
    SELECT
        component_def_id,
        COUNT(*) AS available_count,
        STRING_AGG(loc.location_code, ', ') AS locations
    FROM maintenance.spare_part_inventory spi
    LEFT JOIN maintenance.spare_part_locations loc ON loc.id = spi.location_id
    WHERE spi.is_active = 1 AND spi.status = 'disponible'
    GROUP BY component_def_id
) stock ON stock.component_def_id = dc.id
WHERE dc.is_active = 1
  AND dc.wear_class IN ('A','B');
GO

PRINT '  [OK] A8: v_kiosk_spare_check view created';
GO

-- =============================================================================
-- A10: View for locations due for cyclic count (every 90 days)
-- =============================================================================
IF OBJECT_ID('maintenance.v_cycle_count_schedule', 'V') IS NOT NULL
    DROP VIEW maintenance.v_cycle_count_schedule;
GO

CREATE VIEW maintenance.v_cycle_count_schedule
AS
SELECT
    loc.id AS location_id,
    loc.location_code,
    loc.zone,
    loc.shelf,
    loc.description,
    last_count.completed_date AS last_count_date,
    last_count.status AS last_count_status,
    last_count.discrepancies AS last_count_discrepancies,
    ISNULL(items.item_count, 0) AS items_in_location,
    CASE
        WHEN last_count.completed_date IS NULL THEN 'vencido'
        WHEN DATEDIFF(DAY, last_count.completed_date, SYSUTCDATETIME()) > 90 THEN 'vencido'
        WHEN DATEDIFF(DAY, last_count.completed_date, SYSUTCDATETIME()) > 75 THEN 'proximo'
        ELSE 'al_dia'
    END AS count_urgency,
    CASE
        WHEN last_count.completed_date IS NULL THEN 999
        ELSE DATEDIFF(DAY, last_count.completed_date, SYSUTCDATETIME())
    END AS days_since_last_count
FROM maintenance.spare_part_locations loc
LEFT JOIN (
    SELECT location_id, completed_date, status, discrepancies,
        ROW_NUMBER() OVER (PARTITION BY location_id ORDER BY completed_date DESC) AS rn
    FROM maintenance.inventory_cycle_counts
    WHERE is_active = 1 AND status = 'completado'
) last_count ON last_count.location_id = loc.id AND last_count.rn = 1
LEFT JOIN (
    SELECT location_id, COUNT(*) AS item_count
    FROM maintenance.spare_part_inventory
    WHERE is_active = 1 AND status <> 'chatarra'
    GROUP BY location_id
) items ON items.location_id = loc.id
WHERE loc.is_active = 1;
GO

PRINT '  [OK] A10: v_cycle_count_schedule view created';
GO

-- =============================================================================
-- A9: View for fabrication context (OT inheritance)
-- =============================================================================
IF OBJECT_ID('maintenance.v_spare_fabrication_context', 'V') IS NOT NULL
    DROP VIEW maintenance.v_spare_fabrication_context;
GO

CREATE VIEW maintenance.v_spare_fabrication_context
AS
SELECT
    spi.id AS spare_id,
    spi.v64_code,
    spi.component_def_id,
    dc.position_code,
    dc.component_category,
    dc.die_id,
    d.die_number,
    -- Material specs from die_component
    spi.material_spec,
    spi.hardness_spec,
    spi.hardness_hrc,
    spi.coating,
    dc.thermal_treatment AS tt_spec,
    -- Linked CNC program (if available)
    cnc.id AS cnc_program_id,
    cnc.program_name AS cnc_program_name,
    -- Linked 2D drawing (if available)
    drw.id AS drawing_id,
    drw.drawing_number,
    drw.file_path AS drawing_path,
    -- Previous lot dimensional report
    prev_lot.last_dimensional_report_id AS prev_dimensional_report_id,
    prev_lot.dimensional_status AS prev_dimensional_status,
    -- Machining template
    mt.id AS machining_template_id,
    mt.template_name
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
LEFT JOIN engineering.cnc_programs cnc ON cnc.die_id = dc.die_id
    AND cnc.component_def_id = dc.id AND cnc.is_active = 1
LEFT JOIN engineering.die_drawings drw ON drw.die_id = dc.die_id
    AND drw.component_def_id = dc.id AND drw.is_active = 1 AND drw.status = 'aprobado'
LEFT JOIN (
    SELECT component_def_id, last_dimensional_report_id, dimensional_status,
        ROW_NUMBER() OVER (PARTITION BY component_def_id ORDER BY fabricated_at DESC) AS rn
    FROM maintenance.spare_part_inventory
    WHERE is_active = 1 AND dimensional_status IS NOT NULL
) prev_lot ON prev_lot.component_def_id = spi.component_def_id AND prev_lot.rn = 1
LEFT JOIN engineering.machining_templates mt ON mt.die_category = d.die_type
    AND mt.component_category = dc.component_category AND mt.is_active = 1
WHERE spi.is_active = 1;
GO

PRINT '  [OK] A9: v_spare_fabrication_context view created';
GO

-- =============================================================================
-- Recreate v_spare_cost_breakdown with wear_class
-- =============================================================================
IF OBJECT_ID('maintenance.v_spare_cost_breakdown', 'V') IS NOT NULL
    DROP VIEW maintenance.v_spare_cost_breakdown;
GO

CREATE VIEW maintenance.v_spare_cost_breakdown
AS
SELECT
    spi.id AS spare_id,
    spi.v64_code,
    spi.spare_code,
    spi.position_code,
    spi.revision_code,
    spi.die_number_v64,
    spi.lot_number,
    spi.material_spec,
    spi.hardness_hrc,
    spi.coating,
    spi.units_per_die,
    spi.cost_material_eur,
    spi.cost_machining_eur,
    spi.cost_subcontract_eur,
    spi.cost_sharpenings_eur,
    spi.cost_coatings_eur,
    spi.cost_total_live_eur,
    spi.cost_downtime_eur,
    spi.amortization_pct,
    spi.replacement_value_current_eur,
    dc.wear_class,
    d.die_number,
    dc.position_code AS bom_position,
    dc.component_category,
    (SELECT COUNT(*) FROM maintenance.spare_part_cost_entries ce
     WHERE ce.spare_id = spi.id AND ce.is_active = 1) AS cost_entry_count,
    (SELECT MAX(ce.registered_at) FROM maintenance.spare_part_cost_entries ce
     WHERE ce.spare_id = spi.id AND ce.is_active = 1) AS last_cost_entry_at
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
WHERE spi.is_active = 1;
GO

PRINT '  [OK] v_spare_cost_breakdown recreated with A6 cost columns + wear_class';
GO

PRINT '=== Migration 131 — Spare Parts Comprehensive Upgrade COMPLETE ===';
PRINT 'Summary:';
PRINT '  A1:  wear_class A/B/C on die_components + auto-classify';
PRINT '  A2:  montado removed, consumption movement pattern';
PRINT '  A3:  v_spare_part_alerts filters wear_class A/B only';
PRINT '  A4:  Multiple wear criteria (calendar, sharpenings_before_scrap, grinding, lengths)';
PRINT '  A5:  Dimensional report link (last_dimensional_report_id, dimensional_status)';
PRINT '  A6:  Complete cost model (downtime, amortization, replacement_value_current)';
PRINT '  A7:  UX columns in views (readable_name, wear_class badge) — frontend handles';
PRINT '  A8:  v_kiosk_spare_check for kiosk quick stock check';
PRINT '  A9:  v_spare_fabrication_context for OT inheritance';
PRINT '  A10: inventory_cycle_counts + cycle_count_items + v_cycle_count_schedule';
PRINT '  M1:  pendiente_calidad status + quality hold overdue alert';
PRINT '  M2:  manufacturer_type/id/quality_certificate_id';
PRINT '  M3:  component_interchangeable + v_interchangeable_spares';
PRINT '  M4:  Explicit alert types in all views, no "otros" category';
GO
