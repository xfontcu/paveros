/*
 * ============================================================================
 * MIGRATION 105 — Reactive Quality: SPC Dashboard, Auto NC, 8D Workflow, AQL
 * ============================================================================
 * PaverBD — 2026-03-26
 *
 * New tables:
 *   quality.non_conformities     — Enhanced NC with auto-detection, costs, workflow
 *   quality.eight_d_workflow     — Full 8D report linked to NC
 *   quality.aql_inspections      — AQL final lot inspection per ISO 2859
 *
 * New sequences:
 *   quality.seq_nc_reactive_code
 *   quality.seq_8d_workflow_code
 *   quality.seq_aql_code
 *
 * New views:
 *   quality.v_nc_reactive_dashboard
 *   quality.v_spc_control_chart
 *   quality.v_quality_cost_summary
 *
 * New SP:
 *   quality.sp_create_nc_from_measurement
 */

USE PaverBD;
GO

PRINT '=== Migration 105: Reactive Quality — SPC, NC Auto, 8D Workflow, AQL ==='
GO

-- ─────────────────────────────────────────────────────────────
-- 1. Sequences
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name='seq_nc_reactive_code' AND schema_id=SCHEMA_ID('quality'))
  CREATE SEQUENCE quality.seq_nc_reactive_code START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name='seq_8d_workflow_code' AND schema_id=SCHEMA_ID('quality'))
  CREATE SEQUENCE quality.seq_8d_workflow_code START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name='seq_aql_code' AND schema_id=SCHEMA_ID('quality'))
  CREATE SEQUENCE quality.seq_aql_code START WITH 1 INCREMENT BY 1;
GO

-- ─────────────────────────────────────────────────────────────
-- 2. quality.non_conformities
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='non_conformities')
BEGIN
  CREATE TABLE quality.non_conformities (
    id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id            TINYINT          NOT NULL DEFAULT 1,
    nc_code               VARCHAR(20)      NOT NULL,

    -- Source: what triggered this NC
    source_type           VARCHAR(30)      NOT NULL,
    source_measurement_id UNIQUEIDENTIFIER NULL,
    source_of_id          UNIQUEIDENTIFIER NULL,
    source_wo_id          UNIQUEIDENTIFIER NULL,

    -- What
    title                 NVARCHAR(300)    NOT NULL,
    description           NVARCHAR(MAX)    NULL,
    defect_type           VARCHAR(30)      NULL,
    severity              VARCHAR(10)      NOT NULL DEFAULT 'menor',

    -- Product/process info (auto-filled)
    die_id                UNIQUEIDENTIFIER NULL,
    product_id            UNIQUEIDENTIFIER NULL,
    machine_id            UNIQUEIDENTIFIER NULL,
    operator_id           UNIQUEIDENTIFIER NULL,
    customer_id           UNIQUEIDENTIFIER NULL,
    stroke_number         INT              NULL,

    -- Quantities
    quantity_affected     INT              NULL,
    quantity_quarantined  INT              NULL,
    quantity_scrapped     INT              NULL,
    quantity_reworked     INT              NULL,

    -- Cost of non-quality
    cost_scrap_eur        DECIMAL(12,2)    NULL,
    cost_rework_eur       DECIMAL(12,2)    NULL,
    cost_sorting_eur      DECIMAL(12,2)    NULL,
    cost_total_eur        AS (ISNULL(cost_scrap_eur,0) + ISNULL(cost_rework_eur,0) + ISNULL(cost_sorting_eur,0)),

    -- Workflow
    status                VARCHAR(20)      NOT NULL DEFAULT 'abierta',

    -- Containment action (immediate)
    containment_action    NVARCHAR(1000)   NULL,
    containment_by        UNIQUEIDENTIFIER NULL,
    containment_at        DATETIME2        NULL,

    -- Links
    eight_d_id            UNIQUEIDENTIFIER NULL,
    document_chain_id     UNIQUEIDENTIFIER NULL,

    created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by            UNIQUEIDENTIFIER NULL,
    closed_at             DATETIME2        NULL,
    closed_by             UNIQUEIDENTIFIER NULL,
    is_active             BIT              NOT NULL DEFAULT 1,

    CONSTRAINT UQ_non_conformities_nc_code UNIQUE (nc_code),
    CONSTRAINT CK_non_conformities_source_type CHECK (source_type IN (
      'medicion_nok','control_visual','control_funcional','auditoria','cliente','proveedor','interno'
    )),
    CONSTRAINT CK_non_conformities_defect_type CHECK (defect_type IS NULL OR defect_type IN (
      'dimensional','visual','funcional','material','proceso'
    )),
    CONSTRAINT CK_non_conformities_severity CHECK (severity IN ('menor','mayor','critica')),
    CONSTRAINT CK_non_conformities_status CHECK (status IN (
      'abierta','contencion','analisis','accion_correctiva','verificacion','cerrada'
    ))
  );
  PRINT '  [OK] quality.non_conformities created'
END
ELSE PRINT '  [SKIP] quality.non_conformities already exists'
GO

-- Indexes
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_non_conformities_status' AND object_id=OBJECT_ID('quality.non_conformities'))
  CREATE INDEX IX_non_conformities_status ON quality.non_conformities(status) WHERE is_active=1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_non_conformities_severity' AND object_id=OBJECT_ID('quality.non_conformities'))
  CREATE INDEX IX_non_conformities_severity ON quality.non_conformities(severity) WHERE is_active=1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_non_conformities_die' AND object_id=OBJECT_ID('quality.non_conformities'))
  CREATE INDEX IX_non_conformities_die ON quality.non_conformities(die_id) WHERE die_id IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_non_conformities_product' AND object_id=OBJECT_ID('quality.non_conformities'))
  CREATE INDEX IX_non_conformities_product ON quality.non_conformities(product_id) WHERE product_id IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_non_conformities_created' AND object_id=OBJECT_ID('quality.non_conformities'))
  CREATE INDEX IX_non_conformities_created ON quality.non_conformities(created_at DESC);
GO

-- ─────────────────────────────────────────────────────────────
-- 3. quality.eight_d_workflow
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='eight_d_workflow')
BEGIN
  CREATE TABLE quality.eight_d_workflow (
    id                     UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id             TINYINT          NOT NULL DEFAULT 1,
    report_code            VARCHAR(20)      NOT NULL,
    nc_id                  UNIQUEIDENTIFIER NOT NULL,

    -- Header (auto from NC)
    title                  NVARCHAR(300)    NOT NULL,
    customer_id            UNIQUEIDENTIFIER NULL,
    product_id             UNIQUEIDENTIFIER NULL,
    die_id                 UNIQUEIDENTIFIER NULL,

    -- 8 Disciplines (JSON)
    d1_team                NVARCHAR(MAX)    NULL,
    d2_problem_description NVARCHAR(MAX)    NULL,
    d3_containment_actions NVARCHAR(MAX)    NULL,
    d4_root_cause          NVARCHAR(MAX)    NULL,
    d5_corrective_actions  NVARCHAR(MAX)    NULL,
    d6_verification        NVARCHAR(MAX)    NULL,
    d7_preventive_actions  NVARCHAR(MAX)    NULL,
    d8_closure             NVARCHAR(MAX)    NULL,

    -- Status tracking
    current_discipline     INT              NOT NULL DEFAULT 1,
    status                 VARCHAR(20)      NOT NULL DEFAULT 'abierto',

    -- Deadlines
    deadline_containment   DATETIME2        NULL,
    deadline_8d            DATETIME2        NULL,

    -- Approval
    approved_by            UNIQUEIDENTIFIER NULL,
    approved_at            DATETIME2        NULL,

    created_at             DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by             UNIQUEIDENTIFIER NULL,
    is_active              BIT              NOT NULL DEFAULT 1,

    CONSTRAINT UQ_eight_d_workflow_code UNIQUE (report_code),
    CONSTRAINT FK_eight_d_workflow_nc FOREIGN KEY (nc_id) REFERENCES quality.non_conformities(id),
    CONSTRAINT CK_eight_d_workflow_discipline CHECK (current_discipline BETWEEN 1 AND 8),
    CONSTRAINT CK_eight_d_workflow_status CHECK (status IN ('abierto','en_curso','verificacion','cerrado'))
  );
  PRINT '  [OK] quality.eight_d_workflow created'
END
ELSE PRINT '  [SKIP] quality.eight_d_workflow already exists'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_eight_d_workflow_nc' AND object_id=OBJECT_ID('quality.eight_d_workflow'))
  CREATE INDEX IX_eight_d_workflow_nc ON quality.eight_d_workflow(nc_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_eight_d_workflow_status' AND object_id=OBJECT_ID('quality.eight_d_workflow'))
  CREATE INDEX IX_eight_d_workflow_status ON quality.eight_d_workflow(status) WHERE is_active=1;
GO

-- ─────────────────────────────────────────────────────────────
-- 4. quality.aql_inspections
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='aql_inspections')
BEGIN
  CREATE TABLE quality.aql_inspections (
    id                UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id        TINYINT          NOT NULL DEFAULT 1,
    inspection_code   VARCHAR(20)      NOT NULL,
    of_id             UNIQUEIDENTIFIER NOT NULL,

    -- Lot info
    lot_size          INT              NOT NULL,
    inspection_level  VARCHAR(10)      NOT NULL DEFAULT 'II',
    aql_value         DECIMAL(4,2)     NOT NULL DEFAULT 1.00,

    -- Sample (auto-calculated from ISO 2859 tables)
    sample_size       INT              NOT NULL,
    accept_number     INT              NOT NULL,
    reject_number     INT              NOT NULL,

    -- Results
    defects_found     INT              NOT NULL DEFAULT 0,
    result            VARCHAR(15)      NULL,

    -- Detail
    inspection_data   NVARCHAR(MAX)    NULL,

    -- People
    inspected_by      UNIQUEIDENTIFIER NULL,
    inspected_at      DATETIME2        NULL,
    approved_by       UNIQUEIDENTIFIER NULL,
    approved_at       DATETIME2        NULL,

    status            VARCHAR(20)      NOT NULL DEFAULT 'pendiente',

    created_at        DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    is_active         BIT              NOT NULL DEFAULT 1,

    CONSTRAINT UQ_aql_inspections_code UNIQUE (inspection_code),
    CONSTRAINT CK_aql_inspections_level CHECK (inspection_level IN ('I','II','III','S1','S2','S3','S4')),
    CONSTRAINT CK_aql_inspections_result CHECK (result IS NULL OR result IN ('aceptado','rechazado')),
    CONSTRAINT CK_aql_inspections_status CHECK (status IN ('pendiente','en_curso','aceptado','rechazado','seleccion_100'))
  );
  PRINT '  [OK] quality.aql_inspections created'
END
ELSE PRINT '  [SKIP] quality.aql_inspections already exists'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_aql_inspections_of' AND object_id=OBJECT_ID('quality.aql_inspections'))
  CREATE INDEX IX_aql_inspections_of ON quality.aql_inspections(of_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_aql_inspections_status' AND object_id=OBJECT_ID('quality.aql_inspections'))
  CREATE INDEX IX_aql_inspections_status ON quality.aql_inspections(status) WHERE is_active=1;
GO

-- ─────────────────────────────────────────────────────────────
-- 5. Stored Procedure: sp_create_nc_from_measurement
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('quality.sp_create_nc_from_measurement','P') IS NOT NULL
  DROP PROCEDURE quality.sp_create_nc_from_measurement;
GO

CREATE PROCEDURE quality.sp_create_nc_from_measurement
  @measurement_id UNIQUEIDENTIFIER,
  @created_by     UNIQUEIDENTIFIER = NULL
AS
BEGIN
  SET NOCOUNT ON;

  DECLARE @nc_id UNIQUEIDENTIFIER = NEWID();
  DECLARE @nc_code VARCHAR(20);
  DECLARE @next_val INT;

  -- Get next sequence value
  SET @next_val = NEXT VALUE FOR quality.seq_nc_reactive_code;
  SET @nc_code = 'NC-R-' + RIGHT('00000' + CAST(@next_val AS VARCHAR), 5);

  -- Get measurement context
  DECLARE @plan_item_id UNIQUEIDENTIFIER, @of_id UNIQUEIDENTIFIER,
          @operator_id UNIQUEIDENTIFIER, @stroke INT,
          @measured_value DECIMAL(18,6), @result VARCHAR(20);

  SELECT @plan_item_id = cm.plan_item_id,
         @of_id = cm.of_id,
         @operator_id = cm.operator_id,
         @stroke = cm.stroke_number,
         @measured_value = cm.measured_value,
         @result = cm.result
  FROM quality.control_measurements cm
  WHERE cm.id = @measurement_id;

  IF @plan_item_id IS NULL
  BEGIN
    RAISERROR('Measurement not found: %s', 16, 1, @measurement_id);
    RETURN;
  END

  -- Get plan item details for title
  DECLARE @char_name NVARCHAR(200), @spec NVARCHAR(200), @die_id UNIQUEIDENTIFIER,
          @product_id UNIQUEIDENTIFIER, @machine_id UNIQUEIDENTIFIER;

  SELECT @char_name = cpi.characteristic,
         @spec = cpi.specification
  FROM quality.control_plan_items cpi
  WHERE cpi.cpi_id = @plan_item_id;

  -- Get OF context (die, product, machine)
  IF @of_id IS NOT NULL
  BEGIN
    SELECT TOP 1
           @die_id = mo.die_id,
           @product_id = mo.product_id,
           @machine_id = mo.machine_id
    FROM dbo.manufacturing_orders mo
    WHERE mo.id = @of_id;
  END

  -- Create NC
  INSERT INTO quality.non_conformities (
    id, company_id, nc_code, source_type, source_measurement_id,
    source_of_id, title, description, defect_type, severity,
    die_id, product_id, machine_id, operator_id, stroke_number,
    quantity_affected, status, created_by
  )
  VALUES (
    @nc_id, 1, @nc_code, 'medicion_nok', @measurement_id,
    @of_id,
    N'NC Auto: ' + ISNULL(@char_name, N'Medicion') + N' fuera de tolerancia',
    N'Valor medido: ' + CAST(@measured_value AS NVARCHAR(30))
      + N' | Especificacion: ' + ISNULL(@spec, N'N/A')
      + N' | Golpe: ' + ISNULL(CAST(@stroke AS NVARCHAR(10)), N'N/A'),
    'dimensional', 'mayor',
    @die_id, @product_id, @machine_id, @operator_id, @stroke,
    1, 'abierta', @created_by
  );

  -- Return the created NC
  SELECT @nc_id AS nc_id, @nc_code AS nc_code;
END
GO

PRINT '  [OK] quality.sp_create_nc_from_measurement created'
GO

-- ─────────────────────────────────────────────────────────────
-- 6. View: v_nc_reactive_dashboard
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('quality.v_nc_reactive_dashboard','V') IS NOT NULL
  DROP VIEW quality.v_nc_reactive_dashboard;
GO

CREATE VIEW quality.v_nc_reactive_dashboard AS
SELECT
  nc.id,
  nc.nc_code,
  nc.title,
  nc.source_type,
  nc.defect_type,
  nc.severity,
  nc.status,
  nc.quantity_affected,
  nc.quantity_quarantined,
  nc.quantity_scrapped,
  nc.quantity_reworked,
  nc.cost_total_eur,
  nc.containment_action,
  nc.containment_at,
  nc.eight_d_id,
  nc.die_id,
  nc.product_id,
  nc.machine_id,
  nc.operator_id,
  nc.customer_id,
  nc.created_at,
  nc.closed_at,
  nc.company_id,
  -- Counts for dashboard
  CASE WHEN nc.status <> 'cerrada' THEN 1 ELSE 0 END AS is_open,
  CASE WHEN nc.severity = 'critica' AND nc.status <> 'cerrada' THEN 1 ELSE 0 END AS is_critical_open,
  DATEDIFF(DAY, nc.created_at, ISNULL(nc.closed_at, SYSUTCDATETIME())) AS days_open
FROM quality.non_conformities nc
WHERE nc.is_active = 1;
GO

PRINT '  [OK] quality.v_nc_reactive_dashboard created'
GO

-- ─────────────────────────────────────────────────────────────
-- 7. View: v_spc_control_chart
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('quality.v_spc_control_chart','V') IS NOT NULL
  DROP VIEW quality.v_spc_control_chart;
GO

CREATE VIEW quality.v_spc_control_chart AS
WITH ranked AS (
  SELECT
    sr.chart_id,
    sc.chart_code,
    sc.characteristic_name,
    sc.usl,
    sc.lsl,
    sc.target_value,
    sc.ucl,
    sc.lcl,
    sc.center_line,
    sc.subgroup_size,
    sr.subgroup_number,
    sr.subgroup_mean,
    sr.subgroup_range,
    sr.is_out_of_control,
    sr.violation_rules,
    sr.measured_at,
    sr.operator_id,
    ROW_NUMBER() OVER (PARTITION BY sr.chart_id ORDER BY sr.measured_at DESC) AS rn
  FROM quality.spc_readings sr
  INNER JOIN quality.spc_charts sc ON sc.chart_id = sr.chart_id AND sc.is_active = 1
)
SELECT
  chart_id,
  chart_code,
  characteristic_name,
  usl, lsl, target_value,
  ucl, lcl, center_line,
  subgroup_size,
  subgroup_number,
  subgroup_mean,
  subgroup_range,
  is_out_of_control,
  violation_rules,
  measured_at,
  operator_id
FROM ranked
WHERE rn <= 25;
GO

PRINT '  [OK] quality.v_spc_control_chart created'
GO

-- ─────────────────────────────────────────────────────────────
-- 8. View: v_quality_cost_summary
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('quality.v_quality_cost_summary','V') IS NOT NULL
  DROP VIEW quality.v_quality_cost_summary;
GO

CREATE VIEW quality.v_quality_cost_summary AS
SELECT
  nc.company_id,
  YEAR(nc.created_at)  AS year_num,
  MONTH(nc.created_at) AS month_num,
  nc.product_id,
  nc.customer_id,
  nc.die_id,
  COUNT(*)                       AS nc_count,
  SUM(ISNULL(nc.cost_scrap_eur, 0))   AS total_scrap_eur,
  SUM(ISNULL(nc.cost_rework_eur, 0))  AS total_rework_eur,
  SUM(ISNULL(nc.cost_sorting_eur, 0)) AS total_sorting_eur,
  SUM(nc.cost_total_eur)              AS total_cost_eur,
  SUM(ISNULL(nc.quantity_scrapped, 0)) AS total_scrapped,
  SUM(ISNULL(nc.quantity_reworked, 0)) AS total_reworked,
  SUM(ISNULL(nc.quantity_affected, 0)) AS total_affected
FROM quality.non_conformities nc
WHERE nc.is_active = 1
GROUP BY nc.company_id, YEAR(nc.created_at), MONTH(nc.created_at),
         nc.product_id, nc.customer_id, nc.die_id;
GO

PRINT '  [OK] quality.v_quality_cost_summary created'
GO

-- ─────────────────────────────────────────────────────────────
-- 9. Register migration
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE migration_number = 105)
  INSERT INTO dbo.migration_history (migration_number, name, description, executed_at)
  VALUES (105, '105_reactive_quality_spc_nc_8d_aql',
          'Reactive Quality: non_conformities, eight_d_workflow, aql_inspections, SPC views, auto NC SP',
          SYSUTCDATETIME());
GO

PRINT '=== Migration 105 COMPLETE ==='
GO
