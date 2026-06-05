/*
 * Migration 106 — Engineering Workflows
 * Feasibility study enrichment, strip studies, die drawings, die budgets,
 * BOM-to-WO automation, automatic budget calculation.
 *
 * PaverBD — 2026-03-26
 */

USE PaverBD;
GO

PRINT '=== Migration 106: Engineering Workflows ==='
GO

-- =====================================================================
-- 1. ALTER existing feasibility_studies (add missing columns)
-- =====================================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.feasibility_studies') AND name = 'customer_name')
BEGIN
    ALTER TABLE engineering.feasibility_studies ADD
        customer_name         NVARCHAR(200)  NULL,
        part_reference        NVARCHAR(100)  NULL,
        part_description      NVARCHAR(500)  NULL,
        material_thickness    DECIMAL(8,3)   NULL,
        material_width        DECIMAL(8,2)   NULL,
        annual_volume         INT            NULL,
        die_type              VARCHAR(30)    NULL,
        die_stations          INT            NULL,
        estimated_force_tons  INT            NULL,
        required_press_type   VARCHAR(50)    NULL,
        estimated_die_cost_eur  DECIMAL(12,2)  NULL,
        estimated_piece_cost_eur DECIMAL(10,4) NULL,
        estimated_lead_weeks  INT            NULL,
        risks                 NVARCHAR(MAX)  NULL,
        document_chain_id     UNIQUEIDENTIFIER NULL;
    PRINT 'Added workflow columns to engineering.feasibility_studies'
END
ELSE
    PRINT 'feasibility_studies already has workflow columns — skipping ALTER'
GO

-- Add CHECK constraints for new columns
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_feasibility_die_type')
BEGIN
    ALTER TABLE engineering.feasibility_studies
    ADD CONSTRAINT CK_feasibility_die_type
    CHECK (die_type IS NULL OR die_type IN ('progresivo','transfer','manual','compuesto'));
    PRINT 'CHECK CK_feasibility_die_type created'
END
GO

-- Add FK to document_chain if column exists
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.feasibility_studies') AND name = 'document_chain_id')
   AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_feasibility_document_chain')
BEGIN
    ALTER TABLE engineering.feasibility_studies
    ADD CONSTRAINT FK_feasibility_document_chain
    FOREIGN KEY (document_chain_id) REFERENCES quality.document_chain(id);
    PRINT 'FK_feasibility_document_chain created'
END
GO

-- =====================================================================
-- 2. engineering.strip_studies
-- =====================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'strip_studies')
BEGIN
    CREATE TABLE engineering.strip_studies (
        id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
        company_id            TINYINT          NOT NULL DEFAULT 1,
        study_code            VARCHAR(30)      NOT NULL,
        product_id            UNIQUEIDENTIFIER NULL,
        die_id                UNIQUEIDENTIFIER NULL,
        feasibility_id        UNIQUEIDENTIFIER NULL,
        material_spec         NVARCHAR(100)    NULL,
        material_thickness    DECIMAL(8,3)     NULL,
        strip_width_mm        DECIMAL(10,2)    NULL,
        strip_pitch_mm        DECIMAL(10,2)    NULL,
        pieces_per_stroke     INT              NOT NULL DEFAULT 1,
        material_yield_pct    DECIMAL(6,2)     NULL,
        development_area_mm2  DECIMAL(12,2)    NULL,
        weight_per_piece_kg   DECIMAL(10,4)    NULL,
        scrap_pct             DECIMAL(6,2)     NULL,
        strip_layout_image_path NVARCHAR(500)  NULL,
        visi_source_file      NVARCHAR(500)    NULL,
        notes                 NVARCHAR(MAX)    NULL,
        created_by            UNIQUEIDENTIFIER NULL,
        created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active             BIT              NOT NULL DEFAULT 1,

        CONSTRAINT UQ_strip_studies_code UNIQUE (study_code),
        CONSTRAINT FK_strip_studies_product FOREIGN KEY (product_id) REFERENCES engineering.products(id),
        CONSTRAINT FK_strip_studies_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
        CONSTRAINT FK_strip_studies_feasibility FOREIGN KEY (feasibility_id) REFERENCES engineering.feasibility_studies(id),
        CONSTRAINT CK_strip_studies_yield CHECK (material_yield_pct IS NULL OR (material_yield_pct >= 0 AND material_yield_pct <= 100)),
        CONSTRAINT CK_strip_studies_scrap CHECK (scrap_pct IS NULL OR (scrap_pct >= 0 AND scrap_pct <= 100))
    );
    PRINT 'Table engineering.strip_studies created'
END
ELSE
    PRINT 'engineering.strip_studies already exists — skipping'
GO

-- Index
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_strip_studies_die')
BEGIN
    CREATE NONCLUSTERED INDEX IX_strip_studies_die ON engineering.strip_studies(die_id) WHERE is_active = 1;
    PRINT 'IX_strip_studies_die created'
END
GO

-- =====================================================================
-- 3. engineering.die_drawings
-- =====================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'die_drawings')
BEGIN
    CREATE TABLE engineering.die_drawings (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
        company_id          TINYINT          NOT NULL DEFAULT 1,
        die_id              UNIQUEIDENTIFIER NOT NULL,
        component_def_id    UNIQUEIDENTIFIER NULL,
        drawing_code        VARCHAR(50)      NOT NULL,
        revision            INT              NOT NULL DEFAULT 1,
        title               NVARCHAR(200)    NOT NULL,
        file_path           NVARCHAR(500)    NULL,
        file_type           VARCHAR(10)      NOT NULL DEFAULT 'pdf',
        status              VARCHAR(20)      NOT NULL DEFAULT 'borrador',
        has_gdt             BIT              NOT NULL DEFAULT 0,
        key_dimensions      NVARCHAR(MAX)    NULL,
        approved_by         UNIQUEIDENTIFIER NULL,
        approved_at         DATETIME2        NULL,
        superseded_by       UNIQUEIDENTIFIER NULL,
        created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at         DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active           BIT              NOT NULL DEFAULT 1,

        CONSTRAINT UQ_die_drawings_code UNIQUE (drawing_code),
        CONSTRAINT FK_die_drawings_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
        CONSTRAINT FK_die_drawings_component FOREIGN KEY (component_def_id) REFERENCES engineering.die_components(id),
        CONSTRAINT FK_die_drawings_superseded FOREIGN KEY (superseded_by) REFERENCES engineering.die_drawings(id),
        CONSTRAINT CK_die_drawings_file_type CHECK (file_type IN ('pdf','dxf','step','iges','visi')),
        CONSTRAINT CK_die_drawings_status CHECK (status IN ('borrador','revision','aprobado','obsoleto'))
    );
    PRINT 'Table engineering.die_drawings created'
END
ELSE
    PRINT 'engineering.die_drawings already exists — skipping'
GO

-- Indexes
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_die_drawings_die')
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_drawings_die ON engineering.die_drawings(die_id) WHERE is_active = 1;
    PRINT 'IX_die_drawings_die created'
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_die_drawings_status')
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_drawings_status ON engineering.die_drawings(status) WHERE is_active = 1;
    PRINT 'IX_die_drawings_status created'
END
GO

-- =====================================================================
-- 4. engineering.die_budgets
-- =====================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'die_budgets')
BEGIN
    CREATE TABLE engineering.die_budgets (
        id                       UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
        company_id               TINYINT          NOT NULL DEFAULT 1,
        budget_code              VARCHAR(30)      NOT NULL,
        die_id                   UNIQUEIDENTIFIER NOT NULL,
        feasibility_id           UNIQUEIDENTIFIER NULL,
        revision                 INT              NOT NULL DEFAULT 1,
        -- Section 1: Material costs
        material_cost_eur        DECIMAL(12,2)    NOT NULL DEFAULT 0,
        -- Section 2: Machining costs
        machining_hours          DECIMAL(10,2)    NOT NULL DEFAULT 0,
        machining_rate_eur_hour  DECIMAL(8,2)     NOT NULL DEFAULT 45.00,
        machining_cost_eur       DECIMAL(12,2)    NOT NULL DEFAULT 0,
        -- Section 3: Subcontracting
        heat_treatment_cost_eur  DECIMAL(10,2)    NULL DEFAULT 0,
        coating_cost_eur         DECIMAL(10,2)    NULL DEFAULT 0,
        other_subcontract_eur    DECIMAL(10,2)    NULL DEFAULT 0,
        subcontract_total_eur    AS (ISNULL(heat_treatment_cost_eur,0) + ISNULL(coating_cost_eur,0) + ISNULL(other_subcontract_eur,0)),
        -- Section 4: Purchased components
        purchased_cost_eur       DECIMAL(12,2)    NOT NULL DEFAULT 0,
        -- Section 5: Assembly & testing
        assembly_hours           DECIMAL(8,2)     NOT NULL DEFAULT 0,
        assembly_cost_eur        DECIMAL(10,2)    NOT NULL DEFAULT 0,
        testing_hours            DECIMAL(8,2)     NOT NULL DEFAULT 0,
        testing_cost_eur         DECIMAL(10,2)    NOT NULL DEFAULT 0,
        -- Totals (computed)
        subtotal_eur             AS (ISNULL(material_cost_eur,0) + ISNULL(machining_cost_eur,0) + ISNULL(heat_treatment_cost_eur,0) + ISNULL(coating_cost_eur,0) + ISNULL(other_subcontract_eur,0) + ISNULL(purchased_cost_eur,0) + ISNULL(assembly_cost_eur,0) + ISNULL(testing_cost_eur,0)),
        margin_pct               DECIMAL(6,2)     NOT NULL DEFAULT 25.00,
        margin_eur               AS ((ISNULL(material_cost_eur,0) + ISNULL(machining_cost_eur,0) + ISNULL(heat_treatment_cost_eur,0) + ISNULL(coating_cost_eur,0) + ISNULL(other_subcontract_eur,0) + ISNULL(purchased_cost_eur,0) + ISNULL(assembly_cost_eur,0) + ISNULL(testing_cost_eur,0)) * ISNULL(margin_pct,25) / 100.0),
        total_eur                AS ((ISNULL(material_cost_eur,0) + ISNULL(machining_cost_eur,0) + ISNULL(heat_treatment_cost_eur,0) + ISNULL(coating_cost_eur,0) + ISNULL(other_subcontract_eur,0) + ISNULL(purchased_cost_eur,0) + ISNULL(assembly_cost_eur,0) + ISNULL(testing_cost_eur,0)) * (1.0 + ISNULL(margin_pct,25) / 100.0)),
        -- Metadata
        status                   VARCHAR(20)      NOT NULL DEFAULT 'borrador',
        approved_by              UNIQUEIDENTIFIER NULL,
        approved_at              DATETIME2        NULL,
        created_at               DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active                BIT              NOT NULL DEFAULT 1,

        CONSTRAINT UQ_die_budgets_code UNIQUE (budget_code),
        CONSTRAINT FK_die_budgets_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
        CONSTRAINT FK_die_budgets_feasibility FOREIGN KEY (feasibility_id) REFERENCES engineering.feasibility_studies(id),
        CONSTRAINT CK_die_budgets_status CHECK (status IN ('borrador','aprobado','enviado')),
        CONSTRAINT CK_die_budgets_margin CHECK (margin_pct >= 0 AND margin_pct <= 100)
    );
    PRINT 'Table engineering.die_budgets created'
END
ELSE
    PRINT 'engineering.die_budgets already exists — skipping'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_die_budgets_die')
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_budgets_die ON engineering.die_budgets(die_id) WHERE is_active = 1;
    PRINT 'IX_die_budgets_die created'
END
GO

-- =====================================================================
-- 5. SP: engineering.sp_generate_wos_from_bom
-- =====================================================================
IF OBJECT_ID('engineering.sp_generate_wos_from_bom', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_generate_wos_from_bom;
GO

CREATE PROCEDURE engineering.sp_generate_wos_from_bom
    @die_id          UNIQUEIDENTIFIER,
    @created_by      UNIQUEIDENTIFIER,
    @priority        INT = 3,
    @scheduled_date  DATETIME2 = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @wo_count INT = 0;
    DECLARE @total_hours DECIMAL(10,2) = 0;
    DECLARE @company_id TINYINT;
    DECLARE @die_number VARCHAR(20);

    -- Get die info
    SELECT @company_id = company_id, @die_number = die_number
    FROM engineering.dies
    WHERE id = @die_id AND is_active = 1;

    IF @company_id IS NULL
    BEGIN
        RAISERROR('Die not found or inactive: %s', 16, 1, @die_id);
        RETURN;
    END

    -- Default scheduled date = tomorrow
    IF @scheduled_date IS NULL
        SET @scheduled_date = DATEADD(DAY, 1, CAST(GETDATE() AS DATE));

    -- Cursor: for each BOM entry with a die_component that has a machining template
    DECLARE @comp_id UNIQUEIDENTIFIER, @comp_category VARCHAR(50), @comp_position CHAR(3);
    DECLARE @tmpl_id UNIQUEIDENTIFIER, @tmpl_name NVARCHAR(200);
    DECLARE @wo_id UNIQUEIDENTIFIER, @wo_number VARCHAR(50);
    DECLARE @seq INT;

    DECLARE bom_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT dc.id, dc.component_category, dc.position_code
        FROM engineering.die_bom bom
        INNER JOIN engineering.die_components dc ON dc.id = bom.component_def_id
        WHERE bom.die_id = @die_id
          AND dc.is_active = 1
          AND dc.component_category NOT IN ('purchased','standard','spring','screw','column','bushing')
        ORDER BY bom.stage_number, bom.position_in_stage;

    OPEN bom_cursor;
    FETCH NEXT FROM bom_cursor INTO @comp_id, @comp_category, @comp_position;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- Find matching template by component_category
        SELECT TOP 1 @tmpl_id = id, @tmpl_name = template_name
        FROM engineering.machining_templates
        WHERE component_category = @comp_category
          AND is_active = 1;

        IF @tmpl_id IS NOT NULL
        BEGIN
            SET @wo_count = @wo_count + 1;
            SET @wo_id = NEWID();

            -- Generate WO number: OT-B-YYMM-NNN (B = BOM auto)
            SET @wo_number = 'OT-B-' + FORMAT(GETDATE(), 'yyMM') + '-' + RIGHT('000' + CAST(@wo_count AS VARCHAR), 3);

            -- Create work order
            INSERT INTO maintenance.work_orders (
                id, company_id, wo_number, die_id, maintenance_type, status, priority,
                scheduled_date, description, created_at, created_by, is_active, component_def_id
            )
            VALUES (
                @wo_id, @company_id, @wo_number, @die_id, 'fabricacion', 'pendiente', @priority,
                @scheduled_date,
                N'Auto-BOM: ' + @tmpl_name + N' — ' + ISNULL(@comp_position, '') + N' [' + @comp_category + N']',
                SYSUTCDATETIME(), @created_by, 1, @comp_id
            );

            -- Create operations from template phases
            SET @seq = 0;
            INSERT INTO maintenance.work_order_operations (
                id, work_order_id, sequence_order, operation_name, operation_description,
                estimated_minutes, machine_category, is_external, status,
                created_at, created_by, is_active, component_def_id, proposed_by_system
            )
            SELECT
                NEWID(), @wo_id, tp.phase_order, tp.phase_name, tp.notes,
                tp.estimated_minutes, tp.machine_category, tp.is_subcontracted, 'pendiente',
                SYSUTCDATETIME(), @created_by, 1, @comp_id, 1
            FROM engineering.machining_template_phases tp
            WHERE tp.template_id = @tmpl_id
              AND tp.is_active = 1
            ORDER BY tp.phase_order;

            -- Accumulate hours
            SELECT @total_hours = @total_hours + ISNULL(SUM(tp.estimated_minutes), 0) / 60.0
            FROM engineering.machining_template_phases tp
            WHERE tp.template_id = @tmpl_id AND tp.is_active = 1;
        END

        SET @tmpl_id = NULL;
        FETCH NEXT FROM bom_cursor INTO @comp_id, @comp_category, @comp_position;
    END

    CLOSE bom_cursor;
    DEALLOCATE bom_cursor;

    -- Return summary
    SELECT @wo_count AS wos_created, @total_hours AS total_estimated_hours, @die_number AS die_number;
END
GO
PRINT 'SP engineering.sp_generate_wos_from_bom created'
GO

-- =====================================================================
-- 6. SP: engineering.sp_calculate_die_budget
-- =====================================================================
IF OBJECT_ID('engineering.sp_calculate_die_budget', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_calculate_die_budget;
GO

CREATE PROCEDURE engineering.sp_calculate_die_budget
    @die_id      UNIQUEIDENTIFIER,
    @created_by  UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id TINYINT, @die_number VARCHAR(20);
    DECLARE @material_cost DECIMAL(12,2) = 0;
    DECLARE @machining_hours DECIMAL(10,2) = 0;
    DECLARE @machining_rate DECIMAL(8,2) = 45.00;
    DECLARE @machining_cost DECIMAL(12,2) = 0;
    DECLARE @heat_treatment DECIMAL(10,2) = 0;
    DECLARE @coating DECIMAL(10,2) = 0;
    DECLARE @purchased DECIMAL(12,2) = 0;
    DECLARE @assembly_hours DECIMAL(8,2) = 0;
    DECLARE @assembly_cost DECIMAL(10,2) = 0;
    DECLARE @testing_hours DECIMAL(8,2) = 0;
    DECLARE @testing_cost DECIMAL(10,2) = 0;
    DECLARE @budget_id UNIQUEIDENTIFIER;
    DECLARE @budget_code VARCHAR(30);

    -- Get die info
    SELECT @company_id = company_id, @die_number = die_number
    FROM engineering.dies
    WHERE id = @die_id AND is_active = 1;

    IF @company_id IS NULL
    BEGIN
        RAISERROR('Die not found or inactive', 16, 1);
        RETURN;
    END

    -- 1. Material costs: sum(unit_cost_eur × quantity) for all BOM components
    SELECT @material_cost = ISNULL(SUM(ISNULL(dc.unit_cost_eur, 0) * ISNULL(bom.quantity_required, 1)), 0)
    FROM engineering.die_bom bom
    INNER JOIN engineering.die_components dc ON dc.id = bom.component_def_id
    WHERE bom.die_id = @die_id AND dc.is_active = 1
      AND dc.component_category NOT IN ('purchased','standard','spring','screw','column','bushing');

    -- 2. Machining costs: sum template hours per component
    SELECT @machining_hours = ISNULL(SUM(tp.estimated_minutes), 0) / 60.0
    FROM engineering.die_bom bom
    INNER JOIN engineering.die_components dc ON dc.id = bom.component_def_id
    INNER JOIN engineering.machining_templates mt ON mt.component_category = dc.component_category AND mt.is_active = 1
    INNER JOIN engineering.machining_template_phases tp ON tp.template_id = mt.id AND tp.is_active = 1 AND tp.is_subcontracted = 0
    WHERE bom.die_id = @die_id AND dc.is_active = 1;

    SET @machining_cost = @machining_hours * @machining_rate;

    -- 3. Subcontracting: phases flagged is_subcontracted
    -- Heat treatment = subcontracted phases with phase_type containing 'tratamiento' or 'temple'
    SELECT @heat_treatment = ISNULL(SUM(tp.estimated_minutes * @machining_rate / 60.0), 0)
    FROM engineering.die_bom bom
    INNER JOIN engineering.die_components dc ON dc.id = bom.component_def_id
    INNER JOIN engineering.machining_templates mt ON mt.component_category = dc.component_category AND mt.is_active = 1
    INNER JOIN engineering.machining_template_phases tp ON tp.template_id = mt.id AND tp.is_active = 1
    WHERE bom.die_id = @die_id AND dc.is_active = 1
      AND tp.is_subcontracted = 1
      AND (tp.phase_name LIKE '%tratamiento%' OR tp.phase_name LIKE '%temple%' OR tp.phase_name LIKE '%heat%');

    -- Coating
    SELECT @coating = ISNULL(SUM(tp.estimated_minutes * @machining_rate / 60.0), 0)
    FROM engineering.die_bom bom
    INNER JOIN engineering.die_components dc ON dc.id = bom.component_def_id
    INNER JOIN engineering.machining_templates mt ON mt.component_category = dc.component_category AND mt.is_active = 1
    INNER JOIN engineering.machining_template_phases tp ON tp.template_id = mt.id AND tp.is_active = 1
    WHERE bom.die_id = @die_id AND dc.is_active = 1
      AND tp.is_subcontracted = 1
      AND (tp.phase_name LIKE '%recubrimiento%' OR tp.phase_name LIKE '%coating%' OR tp.phase_name LIKE '%PVD%' OR tp.phase_name LIKE '%nitru%');

    -- 4. Purchased components
    SELECT @purchased = ISNULL(SUM(ISNULL(dc.unit_cost_eur, 0) * ISNULL(bom.quantity_required, 1)), 0)
    FROM engineering.die_bom bom
    INNER JOIN engineering.die_components dc ON dc.id = bom.component_def_id
    WHERE bom.die_id = @die_id AND dc.is_active = 1
      AND dc.component_category IN ('purchased','standard','spring','screw','column','bushing');

    -- 5. Assembly & testing (estimates: 10% of machining hours for assembly, 5% for testing)
    SET @assembly_hours = @machining_hours * 0.10;
    SET @assembly_cost = @assembly_hours * @machining_rate;
    SET @testing_hours = @machining_hours * 0.05;
    SET @testing_cost = @testing_hours * @machining_rate;

    -- Check if budget already exists for this die
    SELECT @budget_id = id FROM engineering.die_budgets
    WHERE die_id = @die_id AND is_active = 1
    ORDER BY revision DESC;

    IF @budget_id IS NOT NULL
    BEGIN
        -- Update existing budget
        UPDATE engineering.die_budgets SET
            material_cost_eur = @material_cost,
            machining_hours = @machining_hours,
            machining_rate_eur_hour = @machining_rate,
            machining_cost_eur = @machining_cost,
            heat_treatment_cost_eur = @heat_treatment,
            coating_cost_eur = @coating,
            purchased_cost_eur = @purchased,
            assembly_hours = @assembly_hours,
            assembly_cost_eur = @assembly_cost,
            testing_hours = @testing_hours,
            testing_cost_eur = @testing_cost
        WHERE id = @budget_id;
    END
    ELSE
    BEGIN
        -- Create new budget
        SET @budget_id = NEWID();
        SET @budget_code = 'PRS-' + @die_number + '-R1';

        INSERT INTO engineering.die_budgets (
            id, company_id, budget_code, die_id, revision,
            material_cost_eur, machining_hours, machining_rate_eur_hour, machining_cost_eur,
            heat_treatment_cost_eur, coating_cost_eur, purchased_cost_eur,
            assembly_hours, assembly_cost_eur, testing_hours, testing_cost_eur,
            status, created_at, is_active
        )
        VALUES (
            @budget_id, @company_id, @budget_code, @die_id, 1,
            @material_cost, @machining_hours, @machining_rate, @machining_cost,
            @heat_treatment, @coating, @purchased,
            @assembly_hours, @assembly_cost, @testing_hours, @testing_cost,
            'borrador', SYSUTCDATETIME(), 1
        );
    END

    -- Return budget summary
    SELECT
        b.id, b.budget_code, b.die_id, b.revision,
        b.material_cost_eur, b.machining_hours, b.machining_cost_eur,
        b.subcontract_total_eur, b.purchased_cost_eur,
        b.assembly_cost_eur, b.testing_cost_eur,
        b.subtotal_eur, b.margin_pct, b.margin_eur, b.total_eur,
        b.status
    FROM engineering.die_budgets b
    WHERE b.id = @budget_id;
END
GO
PRINT 'SP engineering.sp_calculate_die_budget created'
GO

-- =====================================================================
-- 7. Views
-- =====================================================================

-- 7.1 v_die_bom_with_templates
IF OBJECT_ID('engineering.v_die_bom_with_templates', 'V') IS NOT NULL
    DROP VIEW engineering.v_die_bom_with_templates;
GO

CREATE VIEW engineering.v_die_bom_with_templates AS
SELECT
    bom.die_id,
    d.die_number,
    bom.component_def_id,
    dc.position_code,
    dc.component_category,
    dc.unit_cost_eur AS component_cost_eur,
    bom.quantity_required,
    bom.stage_number,
    bom.position_in_stage,
    bom.is_critical,
    mt.id AS template_id,
    mt.template_code,
    mt.template_name,
    (SELECT COUNT(*) FROM engineering.machining_template_phases tp WHERE tp.template_id = mt.id AND tp.is_active = 1) AS phases_count,
    (SELECT ISNULL(SUM(tp.estimated_minutes), 0) / 60.0 FROM engineering.machining_template_phases tp WHERE tp.template_id = mt.id AND tp.is_active = 1) AS total_hours,
    CASE WHEN mt.id IS NOT NULL THEN 1 ELSE 0 END AS has_template_match
FROM engineering.die_bom bom
INNER JOIN engineering.die_components dc ON dc.id = bom.component_def_id
INNER JOIN engineering.dies d ON d.id = bom.die_id
LEFT JOIN engineering.machining_templates mt
    ON mt.component_category = dc.component_category AND mt.is_active = 1
WHERE dc.is_active = 1;
GO
PRINT 'View engineering.v_die_bom_with_templates created'
GO

-- 7.2 v_drawing_status
IF OBJECT_ID('engineering.v_drawing_status', 'V') IS NOT NULL
    DROP VIEW engineering.v_drawing_status;
GO

CREATE VIEW engineering.v_drawing_status AS
SELECT
    dd.die_id,
    d.die_number,
    dd.id AS drawing_id,
    dd.drawing_code,
    dd.title,
    dd.revision,
    dd.file_type,
    dd.status,
    dd.has_gdt,
    dd.component_def_id,
    dc.position_code AS component_position,
    dc.component_category,
    dd.approved_by,
    dd.approved_at,
    dd.superseded_by,
    CASE WHEN dd.superseded_by IS NOT NULL THEN 1 ELSE 0 END AS is_superseded,
    dd.created_at,
    dd.modified_at
FROM engineering.die_drawings dd
INNER JOIN engineering.dies d ON d.id = dd.die_id
LEFT JOIN engineering.die_components dc ON dc.id = dd.component_def_id
WHERE dd.is_active = 1;
GO
PRINT 'View engineering.v_drawing_status created'
GO

-- 7.3 v_budget_comparison (budget vs actual from completed WOs)
IF OBJECT_ID('engineering.v_budget_comparison', 'V') IS NOT NULL
    DROP VIEW engineering.v_budget_comparison;
GO

CREATE VIEW engineering.v_budget_comparison AS
SELECT
    b.id AS budget_id,
    b.budget_code,
    b.die_id,
    d.die_number,
    b.subtotal_eur AS budget_subtotal,
    b.total_eur AS budget_total,
    b.margin_pct,
    ISNULL(wo_costs.actual_labor_cost, 0) AS actual_labor_cost,
    ISNULL(wo_costs.actual_parts_cost, 0) AS actual_parts_cost,
    ISNULL(wo_costs.actual_external_cost, 0) AS actual_external_cost,
    ISNULL(wo_costs.actual_labor_cost, 0) + ISNULL(wo_costs.actual_parts_cost, 0) + ISNULL(wo_costs.actual_external_cost, 0) AS actual_total_cost,
    CASE
        WHEN b.subtotal_eur > 0
        THEN ((ISNULL(wo_costs.actual_labor_cost,0) + ISNULL(wo_costs.actual_parts_cost,0) + ISNULL(wo_costs.actual_external_cost,0)) - b.subtotal_eur) / b.subtotal_eur * 100
        ELSE 0
    END AS cost_deviation_pct,
    wo_costs.wos_completed,
    wo_costs.wos_total,
    b.status AS budget_status
FROM engineering.die_budgets b
INNER JOIN engineering.dies d ON d.id = b.die_id
LEFT JOIN (
    SELECT
        wo.die_id,
        SUM(ISNULL(wo.total_labor_hours, 0) * 45.0) AS actual_labor_cost,
        SUM(ISNULL(wo.total_parts_cost, 0)) AS actual_parts_cost,
        SUM(ISNULL(ops_ext.ext_cost, 0)) AS actual_external_cost,
        SUM(CASE WHEN wo.status = 'completada' THEN 1 ELSE 0 END) AS wos_completed,
        COUNT(*) AS wos_total
    FROM maintenance.work_orders wo
    LEFT JOIN (
        SELECT work_order_id, SUM(ISNULL(external_cost_eur, 0)) AS ext_cost
        FROM maintenance.work_order_operations
        WHERE is_external = 1 AND is_active = 1
        GROUP BY work_order_id
    ) ops_ext ON ops_ext.work_order_id = wo.id
    WHERE wo.is_active = 1
    GROUP BY wo.die_id
) wo_costs ON wo_costs.die_id = b.die_id
WHERE b.is_active = 1;
GO
PRINT 'View engineering.v_budget_comparison created'
GO

PRINT '=== Migration 106 complete ==='
GO
