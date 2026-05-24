SET QUOTED_IDENTIFIER ON;
GO
SET ANSI_NULLS ON;
GO

/*
 * Migration 117 — V6.4 EXACT Smart-Coding + Live Cost per Physical Unit
 * ======================================================================
 * Manual V6.4 Format: [POSICION]-[REVISION]-[TROQUEL]-[LOTE]
 *   - POSICION (4 chars): Component position in die BOM (e.g., 3120)
 *   - REVISION (2 chars): '--' = original, '00' = first mod, '01' = second, etc.
 *   - TROQUEL (4 digits): Die asset number (e.g., 2251)
 *   - LOTE (2 digits): Fabrication counter. '00' = first piece, '01' = replacement
 *
 * Examples:
 *   3120--2251-00  = Position 3120, original design, die 2251, first fabrication
 *   3120-00-2251-01 = Position 3120, revision 00, die 2251, second fabrication
 *
 * Also: Live cost ledger per spare part unit (material, machining, subcontract,
 *        sharpening, coating) with source traceability to WO/subcontract/phase.
 */

-- =============================================================================
-- 1. ALTER spare_part_inventory: V6.4 coding breakdown columns
-- =============================================================================

-- 1a. position_code (from BOM position)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='position_code')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD position_code VARCHAR(4) NULL;
    PRINT '  [OK] Column position_code added';
END
GO

-- 1b. revision_code ('--' or '00','01'...)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='revision_code')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD revision_code VARCHAR(2) NULL;
    PRINT '  [OK] Column revision_code added';
END
GO

-- 1c. die_number (4-digit die asset number, e.g. '2251')
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='die_number_v64')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD die_number_v64 VARCHAR(4) NULL;
    PRINT '  [OK] Column die_number_v64 added';
END
GO

-- 1d. lot_number (fabrication counter: 00, 01, 02...)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='lot_number')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD lot_number VARCHAR(2) NOT NULL DEFAULT '00';
    PRINT '  [OK] Column lot_number added';
END
GO

-- 1e. hardness_hrc (mandatory per manual)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='hardness_hrc')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD hardness_hrc VARCHAR(20) NULL;
    PRINT '  [OK] Column hardness_hrc added';
END
GO

-- 1f. coating (e.g. TiN, AlCrN, DLC)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='coating')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD coating VARCHAR(50) NULL;
    PRINT '  [OK] Column coating added';
END
GO

-- 1g. units_per_die (how many of this component per die)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='units_per_die')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD units_per_die INT NOT NULL DEFAULT 1;
    PRINT '  [OK] Column units_per_die added';
END
GO

-- 1h. Live cost breakdown columns
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='cost_material_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD cost_material_eur DECIMAL(10,2) NOT NULL DEFAULT 0;
    PRINT '  [OK] Column cost_material_eur added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='cost_machining_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD cost_machining_eur DECIMAL(10,2) NOT NULL DEFAULT 0;
    PRINT '  [OK] Column cost_machining_eur added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='cost_subcontract_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD cost_subcontract_eur DECIMAL(10,2) NOT NULL DEFAULT 0;
    PRINT '  [OK] Column cost_subcontract_eur added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='cost_sharpenings_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD cost_sharpenings_eur DECIMAL(10,2) NOT NULL DEFAULT 0;
    PRINT '  [OK] Column cost_sharpenings_eur added';
END
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='cost_coatings_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD cost_coatings_eur DECIMAL(10,2) NOT NULL DEFAULT 0;
    PRINT '  [OK] Column cost_coatings_eur added';
END
GO

-- 1i. Computed column: cost_total_live_eur
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='cost_total_live_eur')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD cost_total_live_eur AS (
        ISNULL(cost_material_eur,0) + ISNULL(cost_machining_eur,0) +
        ISNULL(cost_subcontract_eur,0) + ISNULL(cost_sharpenings_eur,0) +
        ISNULL(cost_coatings_eur,0)
    );
    PRINT '  [OK] Computed column cost_total_live_eur added';
END
GO

-- 1j. Computed column: v64_code (the full V6.4 code)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_inventory' AND COLUMN_NAME='v64_code')
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ADD v64_code AS (
        ISNULL(position_code,'0000') + '-' +
        ISNULL(revision_code,'--') + '-' +
        ISNULL(die_number_v64,'0000') + '-' +
        lot_number
    );
    PRINT '  [OK] Computed column v64_code added';
END
GO

-- =============================================================================
-- 2. TABLE: maintenance.spare_part_cost_entries — Live cost ledger
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_cost_entries')
BEGIN
    CREATE TABLE maintenance.spare_part_cost_entries (
        id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        spare_id              UNIQUEIDENTIFIER NOT NULL,

        cost_type             VARCHAR(30)      NOT NULL,
        description           NVARCHAR(500)    NOT NULL,
        amount_eur            DECIMAL(10,2)    NOT NULL,

        -- Source traceability
        source_wo_id          UNIQUEIDENTIFIER NULL,
        source_subcontract_id UNIQUEIDENTIFIER NULL,
        source_phase_id       UNIQUEIDENTIFIER NULL,
        source_movement_id    UNIQUEIDENTIFIER NULL,

        registered_at         DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        registered_by         UNIQUEIDENTIFIER NULL,
        is_active             BIT              NOT NULL DEFAULT 1,

        CONSTRAINT PK_spare_part_cost_entries PRIMARY KEY (id),
        CONSTRAINT FK_spce_spare FOREIGN KEY (spare_id)
            REFERENCES maintenance.spare_part_inventory(id),
        CONSTRAINT CK_spce_type CHECK (cost_type IN (
            'material','mecanizado','subcontratacion','afilado',
            'recubrimiento','ajuste','otro'
        ))
    );

    CREATE INDEX IX_spce_spare ON maintenance.spare_part_cost_entries(spare_id)
        WHERE is_active = 1;
    CREATE INDEX IX_spce_type ON maintenance.spare_part_cost_entries(cost_type);
    CREATE INDEX IX_spce_date ON maintenance.spare_part_cost_entries(registered_at DESC);

    PRINT '  [OK] maintenance.spare_part_cost_entries created';
END
GO

-- =============================================================================
-- 3. SP: maintenance.sp_generate_v64_code
--    Given a die_id and position_code, generates next lot_number
-- =============================================================================
IF OBJECT_ID('maintenance.sp_generate_v64_code', 'P') IS NOT NULL
    DROP PROCEDURE maintenance.sp_generate_v64_code;
GO

CREATE PROCEDURE maintenance.sp_generate_v64_code
    @die_id         UNIQUEIDENTIFIER,
    @position_code  VARCHAR(4),
    @revision_code  VARCHAR(2) = '--',
    @v64_code       VARCHAR(20) OUTPUT,
    @lot_number     VARCHAR(2) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @die_num VARCHAR(4);

    -- Extract numeric part from die_number (e.g., 'M-2003' -> '2003')
    SELECT @die_num = RIGHT(REPLACE(die_number, '-', ''), 4)
    FROM engineering.dies WHERE id = @die_id;

    IF @die_num IS NULL
    BEGIN
        RAISERROR('Die not found for id %s', 16, 1, @die_id);
        RETURN;
    END

    -- Find max lot_number for this position+revision+die combination
    DECLARE @max_lot INT;
    SELECT @max_lot = ISNULL(MAX(CAST(spi.lot_number AS INT)), -1)
    FROM maintenance.spare_part_inventory spi
    WHERE spi.position_code = @position_code
      AND spi.revision_code = @revision_code
      AND spi.die_number_v64 = @die_num
      AND spi.is_active = 1;

    SET @lot_number = RIGHT('00' + CAST(@max_lot + 1 AS VARCHAR(2)), 2);

    -- Build V6.4 code: POSITION-REVISION-DIE-LOT
    SET @v64_code = @position_code + '-' + @revision_code + '-' + @die_num + '-' + @lot_number;
END
GO

PRINT '  [OK] maintenance.sp_generate_v64_code created';
GO

-- =============================================================================
-- 4. SP: maintenance.sp_add_cost_entry
--    Adds cost entry + updates live totals on spare_part_inventory
-- =============================================================================
IF OBJECT_ID('maintenance.sp_add_cost_entry', 'P') IS NOT NULL
    DROP PROCEDURE maintenance.sp_add_cost_entry;
GO

CREATE PROCEDURE maintenance.sp_add_cost_entry
    @spare_id              UNIQUEIDENTIFIER,
    @cost_type             VARCHAR(30),
    @description           NVARCHAR(500),
    @amount_eur            DECIMAL(10,2),
    @source_wo_id          UNIQUEIDENTIFIER = NULL,
    @source_subcontract_id UNIQUEIDENTIFIER = NULL,
    @source_phase_id       UNIQUEIDENTIFIER = NULL,
    @source_movement_id    UNIQUEIDENTIFIER = NULL,
    @registered_by         UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Validate spare exists
    IF NOT EXISTS (SELECT 1 FROM maintenance.spare_part_inventory WHERE id = @spare_id AND is_active = 1)
    BEGIN
        RAISERROR('Spare part not found or inactive', 16, 1);
        RETURN;
    END

    -- 1. INSERT cost entry
    INSERT INTO maintenance.spare_part_cost_entries
        (spare_id, cost_type, description, amount_eur,
         source_wo_id, source_subcontract_id, source_phase_id, source_movement_id,
         registered_by)
    VALUES
        (@spare_id, @cost_type, @description, @amount_eur,
         @source_wo_id, @source_subcontract_id, @source_phase_id, @source_movement_id,
         @registered_by);

    -- 2. UPDATE live totals on spare_part_inventory
    UPDATE maintenance.spare_part_inventory SET
        cost_material_eur     = cost_material_eur     + CASE WHEN @cost_type = 'material'         THEN @amount_eur ELSE 0 END,
        cost_machining_eur    = cost_machining_eur    + CASE WHEN @cost_type = 'mecanizado'       THEN @amount_eur ELSE 0 END,
        cost_subcontract_eur  = cost_subcontract_eur  + CASE WHEN @cost_type = 'subcontratacion'  THEN @amount_eur ELSE 0 END,
        cost_sharpenings_eur  = cost_sharpenings_eur  + CASE WHEN @cost_type = 'afilado'          THEN @amount_eur ELSE 0 END,
        cost_coatings_eur     = cost_coatings_eur     + CASE WHEN @cost_type = 'recubrimiento'    THEN @amount_eur ELSE 0 END,
        modified_at = SYSUTCDATETIME()
    WHERE id = @spare_id;

    -- For 'ajuste' and 'otro' types, add to material as generic bucket
    IF @cost_type IN ('ajuste', 'otro')
    BEGIN
        UPDATE maintenance.spare_part_inventory SET
            cost_material_eur = cost_material_eur + @amount_eur,
            modified_at = SYSUTCDATETIME()
        WHERE id = @spare_id;
    END

    SELECT @spare_id AS spare_id, @cost_type AS cost_type, @amount_eur AS amount_eur, 'OK' AS status;
END
GO

PRINT '  [OK] maintenance.sp_add_cost_entry created';
GO

-- =============================================================================
-- 5. VIEW: maintenance.v_spare_cost_breakdown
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
    d.die_number,
    dc.position_code AS bom_position,
    dc.component_category,
    (SELECT COUNT(*) FROM maintenance.spare_part_cost_entries ce
     WHERE ce.spare_id = spi.id AND ce.is_active = 1) AS cost_entry_count,
    (SELECT MAX(ce.registered_at) FROM maintenance.spare_part_cost_entries ce
     WHERE ce.spare_id = spi.id AND ce.is_active = 1) AS last_cost_entry_at
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = spi.die_id
WHERE spi.is_active = 1;
GO

PRINT '  [OK] maintenance.v_spare_cost_breakdown created';
GO

-- =============================================================================
-- 6. UPDATE existing spare_part_inventory with V6.4 coding
-- =============================================================================
-- Fill position_code from die_components.position_code
UPDATE spi SET
    spi.position_code = dc.position_code,
    spi.revision_code = ISNULL(dc.revision_code, '--'),
    spi.die_number_v64 = RIGHT(REPLACE(d.die_number, '-', ''), 4),
    spi.hardness_hrc = spi.hardness_spec,
    spi.units_per_die = 1
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN engineering.dies d ON d.id = spi.die_id
WHERE spi.position_code IS NULL;
GO

-- Fill coating from master.coatings via die_components.coating_id
UPDATE spi SET
    spi.coating = c.code
FROM maintenance.spare_part_inventory spi
JOIN engineering.die_components dc ON dc.id = spi.component_def_id
JOIN master.coatings c ON c.id = dc.coating_id
WHERE spi.coating IS NULL AND dc.coating_id IS NOT NULL;
GO

-- Assign lot_numbers: for spares sharing same position+revision+die, number sequentially
;WITH numbered AS (
    SELECT id,
        ROW_NUMBER() OVER (
            PARTITION BY position_code, revision_code, die_number_v64
            ORDER BY created_at
        ) - 1 AS seq
    FROM maintenance.spare_part_inventory
    WHERE position_code IS NOT NULL
)
UPDATE spi SET
    spi.lot_number = RIGHT('00' + CAST(n.seq AS VARCHAR(2)), 2)
FROM maintenance.spare_part_inventory spi
JOIN numbered n ON n.id = spi.id;
GO

PRINT '  [OK] Existing spare parts updated with V6.4 coding';
GO

-- =============================================================================
-- 7. SEED sample cost entries for a few spare parts
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM maintenance.spare_part_cost_entries)
BEGIN
    DECLARE @sp1 UNIQUEIDENTIFIER, @sp2 UNIQUEIDENTIFIER, @sp3 UNIQUEIDENTIFIER;

    SELECT TOP 1 @sp1 = id FROM maintenance.spare_part_inventory
        WHERE component_category = 'cutting_edge' AND is_active = 1 ORDER BY created_at;
    SELECT TOP 1 @sp2 = id FROM maintenance.spare_part_inventory
        WHERE component_category = 'punch' AND is_active = 1 ORDER BY created_at;
    SELECT TOP 1 @sp3 = id FROM maintenance.spare_part_inventory
        WHERE component_category = 'die' AND is_active = 1 ORDER BY created_at;

    IF @sp1 IS NOT NULL
    BEGIN
        -- Cutting edge: material + machining + coating
        EXEC maintenance.sp_add_cost_entry @sp1, 'material', 'Acero 1.3343 (M2) barra 25x25x150mm', 18.50;
        EXEC maintenance.sp_add_cost_entry @sp1, 'mecanizado', 'Fresado CNC + rectificado plano', 85.00;
        EXEC maintenance.sp_add_cost_entry @sp1, 'recubrimiento', 'TiN PVD Oerlikon Balzers', 32.00;
        EXEC maintenance.sp_add_cost_entry @sp1, 'afilado', 'Primer afilado preventivo 50K golpes', 15.00;
    END

    IF @sp2 IS NOT NULL
    BEGIN
        -- Punch: material + machining + subcontract coating
        EXEC maintenance.sp_add_cost_entry @sp2, 'material', 'Acero 1.2379 (D2) barra redonda D30x120mm', 22.00;
        EXEC maintenance.sp_add_cost_entry @sp2, 'mecanizado', 'Torneado + EDM hilo perfil', 120.00;
        EXEC maintenance.sp_add_cost_entry @sp2, 'subcontratacion', 'Rectificado exterior cilindrico (subcontrata)', 45.00;
        EXEC maintenance.sp_add_cost_entry @sp2, 'recubrimiento', 'AlCrN nano Oerlikon', 38.00;
    END

    IF @sp3 IS NOT NULL
    BEGIN
        -- Die matrix: higher costs
        EXEC maintenance.sp_add_cost_entry @sp3, 'material', 'Acero 1.2379 (D2) bloque 80x60x45mm', 65.00;
        EXEC maintenance.sp_add_cost_entry @sp3, 'mecanizado', 'Fresado CNC + EDM penetracion + rectificado', 280.00;
        EXEC maintenance.sp_add_cost_entry @sp3, 'recubrimiento', 'TiCN PVD', 42.00;
    END

    PRINT '  [OK] Sample cost entries seeded';
END
GO

PRINT '=== Migration 117 — V6.4 Exact Coding + Live Cost COMPLETED ===';
GO
