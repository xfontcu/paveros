/*
 * ============================================================================
 * MIGRATION 107 — PPAP Generator: Elements Tracking, Auto-Compile, Completeness
 * ============================================================================
 * PaverBD — 2026-03-26
 *
 * Existing: quality.ppap_submissions (flat e01-e18 columns)
 * New:
 *   quality.ppap_elements          — 18 elements per PPAP with status tracking
 *   quality.v_ppap_completeness    — completion % per PPAP
 *   quality.sp_compile_ppap        — auto-link elements from DB sources
 */

USE PaverBD;
GO

PRINT '=== Migration 107: PPAP Generator — Elements, View, SP ==='
GO

-- ─────────────────────────────────────────────────────────────
-- 1. quality.ppap_elements — individual element tracking
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='ppap_elements')
BEGIN
  CREATE TABLE quality.ppap_elements (
    id                        UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    ppap_id                   UNIQUEIDENTIFIER NOT NULL,
    element_number            INT              NOT NULL,
    element_name              NVARCHAR(200)    NOT NULL,
    source_type               VARCHAR(20)      NOT NULL DEFAULT 'manual'
      CONSTRAINT CK_ppap_elem_source CHECK (source_type IN ('auto','manual','externo')),
    source_document_chain_id  UNIQUEIDENTIFIER NULL,
    source_file_path          NVARCHAR(500)    NULL,
    status                    VARCHAR(20)      NOT NULL DEFAULT 'pendiente'
      CONSTRAINT CK_ppap_elem_status CHECK (status IN ('pendiente','disponible','no_aplica','aprobado')),
    notes                     NVARCHAR(1000)   NULL,
    reviewed_by               UNIQUEIDENTIFIER NULL,
    reviewed_at               DATETIME2        NULL,
    is_required               BIT              NOT NULL DEFAULT 1,
    created_at                DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    modified_at               DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

    CONSTRAINT FK_ppap_elem_ppap FOREIGN KEY (ppap_id) REFERENCES quality.ppap_submissions(id),
    CONSTRAINT UQ_ppap_elem_number UNIQUE (ppap_id, element_number),
    CONSTRAINT CK_ppap_elem_num_range CHECK (element_number BETWEEN 1 AND 18)
  );

  PRINT '  [OK] quality.ppap_elements created'
END
ELSE
  PRINT '  [SKIP] quality.ppap_elements already exists'
GO

-- Index for fast lookup by ppap_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ppap_elements_ppap_id' AND object_id=OBJECT_ID('quality.ppap_elements'))
  CREATE NONCLUSTERED INDEX IX_ppap_elements_ppap_id ON quality.ppap_elements(ppap_id) INCLUDE (element_number, status, is_required);
GO

-- ─────────────────────────────────────────────────────────────
-- 2. Add missing columns to ppap_submissions if needed
-- ─────────────────────────────────────────────────────────────

-- Add die_id if missing
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.ppap_submissions') AND name='die_id')
  ALTER TABLE quality.ppap_submissions ADD die_id UNIQUEIDENTIFIER NULL;
GO

-- Add ppap_level if missing (distinct from submission_level)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.ppap_submissions') AND name='ppap_level')
  ALTER TABLE quality.ppap_submissions ADD ppap_level INT NOT NULL DEFAULT 3;
GO

-- Add customer_response columns if missing
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.ppap_submissions') AND name='customer_response')
  ALTER TABLE quality.ppap_submissions ADD customer_response VARCHAR(30) NULL
    CONSTRAINT CK_ppap_cust_resp CHECK (customer_response IN ('pendiente','aprobado','aprobado_condicional','rechazado'));
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.ppap_submissions') AND name='customer_response_date')
  ALTER TABLE quality.ppap_submissions ADD customer_response_date DATETIME2 NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('quality.ppap_submissions') AND name='customer_response_notes')
  ALTER TABLE quality.ppap_submissions ADD customer_response_notes NVARCHAR(2000) NULL;
GO

-- ─────────────────────────────────────────────────────────────
-- 3. View: quality.v_ppap_completeness
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('quality.v_ppap_completeness', 'V') IS NOT NULL
  DROP VIEW quality.v_ppap_completeness;
GO

CREATE VIEW quality.v_ppap_completeness AS
SELECT
  p.id               AS ppap_id,
  p.ppap_code,
  p.product_name,
  p.customer_name,
  p.status,
  p.ppap_level,
  p.customer_response,
  COUNT(e.id)        AS total_elements,
  SUM(CASE WHEN e.is_required = 1 THEN 1 ELSE 0 END) AS required_elements,
  SUM(CASE WHEN e.status IN ('disponible','aprobado') THEN 1 ELSE 0 END) AS complete_elements,
  SUM(CASE WHEN e.status IN ('disponible','aprobado') AND e.is_required = 1 THEN 1 ELSE 0 END) AS required_complete,
  SUM(CASE WHEN e.status = 'no_aplica' THEN 1 ELSE 0 END) AS na_elements,
  SUM(CASE WHEN e.source_type = 'auto' AND e.status IN ('disponible','aprobado') THEN 1 ELSE 0 END) AS auto_found,
  SUM(CASE WHEN e.status = 'pendiente' AND e.is_required = 1 THEN 1 ELSE 0 END) AS manual_needed,
  CAST(
    CASE
      WHEN SUM(CASE WHEN e.is_required = 1 THEN 1 ELSE 0 END) - SUM(CASE WHEN e.status = 'no_aplica' AND e.is_required = 1 THEN 1 ELSE 0 END) = 0 THEN 100.0
      ELSE 100.0 * SUM(CASE WHEN e.status IN ('disponible','aprobado') AND e.is_required = 1 THEN 1 ELSE 0 END)
           / NULLIF(SUM(CASE WHEN e.is_required = 1 THEN 1 ELSE 0 END) - SUM(CASE WHEN e.status = 'no_aplica' AND e.is_required = 1 THEN 1 ELSE 0 END), 0)
    END AS DECIMAL(5,1)
  ) AS complete_pct,
  p.created_at,
  p.modified_at
FROM quality.ppap_submissions p
LEFT JOIN quality.ppap_elements e ON e.ppap_id = p.id
WHERE p.is_active = 1
GROUP BY p.id, p.ppap_code, p.product_name, p.customer_name, p.status,
         p.ppap_level, p.customer_response, p.created_at, p.modified_at;
GO

PRINT '  [OK] quality.v_ppap_completeness created'
GO

-- ─────────────────────────────────────────────────────────────
-- 4. SP: quality.sp_compile_ppap
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('quality.sp_compile_ppap', 'P') IS NOT NULL
  DROP PROCEDURE quality.sp_compile_ppap;
GO

CREATE PROCEDURE quality.sp_compile_ppap
  @ppap_id UNIQUEIDENTIFIER
AS
BEGIN
  SET NOCOUNT ON;

  DECLARE @product_id UNIQUEIDENTIFIER, @company_id TINYINT;

  SELECT @product_id = product_id, @company_id = company_id
  FROM quality.ppap_submissions WHERE id = @ppap_id;

  IF @product_id IS NULL
  BEGIN
    RAISERROR('PPAP not found or no product_id', 16, 1);
    RETURN;
  END

  -- Element 1: Design Records (from engineering.products)
  IF EXISTS (SELECT 1 FROM engineering.products WHERE id = @product_id)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 1 AND status = 'pendiente';

  -- Element 2: Engineering Change Documents (from product_versions)
  IF EXISTS (SELECT 1 FROM engineering.product_versions WHERE product_id = @product_id)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 2 AND status = 'pendiente';

  -- Element 7: Control Plan (from quality.control_plans — UUID product_id)
  IF EXISTS (SELECT 1 FROM quality.control_plans WHERE product_id = @product_id AND company_id = @company_id)
  BEGIN
    DECLARE @doc_id UNIQUEIDENTIFIER;
    SELECT TOP 1 @doc_id = id FROM quality.control_plans
    WHERE product_id = @product_id AND company_id = @company_id ORDER BY created_at DESC;

    UPDATE quality.ppap_elements SET source_type='auto', status='disponible',
           source_document_chain_id = @doc_id, modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 7 AND status = 'pendiente';
  END

  -- Element 9: Dimensional Results (auto if measurements exist for this company)
  IF EXISTS (SELECT 1 FROM quality.control_measurements WHERE company_id = @company_id AND measured_value IS NOT NULL)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 9 AND status = 'pendiente';

  -- Element 11: Initial Process Study SPC/Cpk
  IF EXISTS (SELECT 1 FROM quality.control_measurements WHERE company_id = @company_id AND cpk IS NOT NULL)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 11 AND status = 'pendiente';

  -- Return compilation summary
  SELECT
    COUNT(*) AS total,
    SUM(CASE WHEN source_type='auto' AND status IN ('disponible','aprobado') THEN 1 ELSE 0 END) AS auto_found,
    SUM(CASE WHEN status='pendiente' AND is_required=1 THEN 1 ELSE 0 END) AS manual_needed,
    CAST(100.0 * SUM(CASE WHEN status IN ('disponible','aprobado') THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(5,1)) AS complete_pct
  FROM quality.ppap_elements
  WHERE ppap_id = @ppap_id;
END
GO

PRINT '  [OK] quality.sp_compile_ppap created'
GO

-- ─────────────────────────────────────────────────────────────
-- 5. Seed: create 18 elements for existing PPAP submissions
--    that don't have elements yet
-- ─────────────────────────────────────────────────────────────

-- Define the 18 PPAP element names
DECLARE @elements TABLE (num INT, ename NVARCHAR(200), src VARCHAR(20));
INSERT INTO @elements VALUES
  (1,  N'Design Records', 'auto'),
  (2,  N'Engineering Change Documents', 'auto'),
  (3,  N'Customer Engineering Approval', 'manual'),
  (4,  N'Design FMEA (DFMEA)', 'manual'),
  (5,  N'Process Flow Diagram', 'auto'),
  (6,  N'Process FMEA (PFMEA)', 'manual'),
  (7,  N'Control Plan', 'auto'),
  (8,  N'MSA - Measurement System Analysis', 'manual'),
  (9,  N'Dimensional Results', 'auto'),
  (10, N'Material / Performance Test Results', 'manual'),
  (11, N'Initial Process Study - SPC (Cpk)', 'auto'),
  (12, N'Qualified Laboratory Documentation', 'manual'),
  (13, N'Appearance Approval Report (AAR)', 'manual'),
  (14, N'Sample Production Parts', 'manual'),
  (15, N'Master Sample', 'manual'),
  (16, N'Checking Aids (Gauges, Fixtures)', 'manual'),
  (17, N'Customer-Specific Requirements', 'externo'),
  (18, N'Part Submission Warrant (PSW)', 'manual');

-- Insert elements for PPAPs that have none
INSERT INTO quality.ppap_elements (ppap_id, element_number, element_name, source_type, is_required)
SELECT p.id, e.num, e.ename, e.src, 1
FROM quality.ppap_submissions p
CROSS JOIN @elements e
WHERE p.is_active = 1
  AND NOT EXISTS (
    SELECT 1 FROM quality.ppap_elements pe WHERE pe.ppap_id = p.id AND pe.element_number = e.num
  );
GO

PRINT '  [OK] PPAP elements seeded for existing submissions'
GO

PRINT '=== Migration 107 complete ==='
GO
