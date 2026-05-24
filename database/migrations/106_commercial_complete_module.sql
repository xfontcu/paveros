/*
 * ============================================================================
 * MIGRATION 106 — Complete Commercial Module
 * ============================================================================
 * PaverBD — 2026-03-26
 *
 * New tables:
 *   commercial.opportunities         — Sales pipeline / oportunidades
 *   commercial.quotations_v2         — Enhanced offers (die+piece+conditions)
 *   commercial.client_orders         — Confirmed client orders
 *   commercial.delivery_notes        — Albaranes de entrega
 *   commercial.invoices              — Facturas
 *   commercial.client_claims         — Reclamaciones de cliente
 *   commercial.profitability_analysis — Auto-calculated per order
 *
 * New sequences:
 *   commercial.seq_opportunity_code
 *   commercial.seq_quotation_v2_code
 *   commercial.seq_client_order_code
 *   commercial.seq_delivery_code
 *   commercial.seq_invoice_code
 *   commercial.seq_claim_code
 *
 * New views:
 *   commercial.v_sales_pipeline
 *   commercial.v_order_tracking
 *   commercial.v_profitability_by_customer
 *   commercial.v_profitability_by_product
 *   commercial.v_claim_traceability
 */

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
GO
SET ANSI_NULLS ON;
GO

PRINT '=== Migration 106: Complete Commercial Module ==='
GO

-- Schema already exists (checked)
-- IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'commercial')
--   EXEC('CREATE SCHEMA commercial');
-- GO

-- ═══════════════════════════════════════════════════════════════════════════
-- SEQUENCES
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE schema_id = SCHEMA_ID('commercial') AND name = 'seq_opportunity_code')
  CREATE SEQUENCE commercial.seq_opportunity_code AS INT START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE schema_id = SCHEMA_ID('commercial') AND name = 'seq_quotation_v2_code')
  CREATE SEQUENCE commercial.seq_quotation_v2_code AS INT START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE schema_id = SCHEMA_ID('commercial') AND name = 'seq_client_order_code')
  CREATE SEQUENCE commercial.seq_client_order_code AS INT START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE schema_id = SCHEMA_ID('commercial') AND name = 'seq_delivery_code')
  CREATE SEQUENCE commercial.seq_delivery_code AS INT START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE schema_id = SCHEMA_ID('commercial') AND name = 'seq_invoice_code')
  CREATE SEQUENCE commercial.seq_invoice_code AS INT START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE schema_id = SCHEMA_ID('commercial') AND name = 'seq_claim_code')
  CREATE SEQUENCE commercial.seq_claim_code AS INT START WITH 1 INCREMENT BY 1;
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- TABLE: commercial.opportunities
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='opportunities')
BEGIN
  CREATE TABLE commercial.opportunities (
    id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    company_id            TINYINT          NOT NULL DEFAULT 1,
    opportunity_code      VARCHAR(20)      NOT NULL DEFAULT ('OPP-' + RIGHT('000000' + CAST(NEXT VALUE FOR commercial.seq_opportunity_code AS VARCHAR), 6)),
    customer_id           UNIQUEIDENTIFIER NOT NULL,
    contact_name          NVARCHAR(200)    NULL,
    contact_email         VARCHAR(200)     NULL,
    contact_phone         VARCHAR(50)      NULL,
    title                 NVARCHAR(500)    NOT NULL,
    description           NVARCHAR(MAX)    NULL,
    source                VARCHAR(20)      NOT NULL DEFAULT 'incoming'
      CHECK (source IN ('incoming','referral','repeat','tender')),
    product_reference     NVARCHAR(200)    NULL,
    attached_drawing_path NVARCHAR(500)    NULL,
    status                VARCHAR(20)      NOT NULL DEFAULT 'nueva'
      CHECK (status IN ('nueva','en_estudio','ofertada','negociacion','adjudicada','perdida')),
    estimated_annual_volume INT            NULL,
    estimated_value_eur   DECIMAL(12,2)    NULL,
    assigned_to           UNIQUEIDENTIFIER NULL,
    lost_reason           NVARCHAR(500)    NULL,
    created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    modified_at           DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    is_active             BIT              NOT NULL DEFAULT 1,
    CONSTRAINT PK_opportunities PRIMARY KEY (id),
    CONSTRAINT FK_opportunities_customer FOREIGN KEY (customer_id) REFERENCES engineering.customers(id),
    CONSTRAINT FK_opportunities_assigned FOREIGN KEY (assigned_to) REFERENCES box00_adn.staff(id)
  );
  PRINT '  [OK] commercial.opportunities created';
END
ELSE PRINT '  [SKIP] commercial.opportunities already exists';
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_opportunities_code ON commercial.opportunities(opportunity_code) WHERE is_active = 1;
GO

CREATE NONCLUSTERED INDEX IX_opportunities_customer ON commercial.opportunities(customer_id, status);
GO

CREATE NONCLUSTERED INDEX IX_opportunities_status ON commercial.opportunities(status, company_id);
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- TABLE: commercial.quotations_v2  (enhanced offers: die + piece + conditions)
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='quotations_v2')
BEGIN
  CREATE TABLE commercial.quotations_v2 (
    id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    company_id            TINYINT          NOT NULL DEFAULT 1,
    quotation_code        VARCHAR(20)      NOT NULL DEFAULT ('QV2-' + RIGHT('000000' + CAST(NEXT VALUE FOR commercial.seq_quotation_v2_code AS VARCHAR), 6)),
    opportunity_id        UNIQUEIDENTIFIER NULL,
    customer_id           UNIQUEIDENTIFIER NOT NULL,
    revision              INT              NOT NULL DEFAULT 1,
    status                VARCHAR(20)      NOT NULL DEFAULT 'borrador'
      CHECK (status IN ('borrador','enviada','aceptada','rechazada','expirada')),
    validity_days         INT              NOT NULL DEFAULT 30,
    valid_until           DATETIME2        NULL,

    -- Section 1: Die
    die_type              NVARCHAR(100)    NULL,
    die_stations          INT              NULL,
    die_price_eur         DECIMAL(12,2)    NULL,
    die_lead_weeks        INT              NULL,
    die_ownership         VARCHAR(10)      NULL CHECK (die_ownership IN ('paver','cliente')),

    -- Section 2: Piece
    material_spec         NVARCHAR(200)    NULL,
    material_cost_per_kg  DECIMAL(10,4)    NULL,
    material_yield_pct    DECIMAL(5,2)     NULL,
    material_cost_per_piece DECIMAL(10,4)  NULL,
    stamping_cost_per_piece DECIMAL(10,4)  NULL,
    unit_price_eur        DECIMAL(10,4)    NULL,
    minimum_lot           INT              NULL,

    -- Section 3: Conditions
    payment_terms         NVARCHAR(200)    NULL,
    delivery_weeks        INT              NULL,
    warranty_text         NVARCHAR(MAX)    NULL,
    notes                 NVARCHAR(MAX)    NULL,

    -- Engineering snapshot
    engineering_data      NVARCHAR(MAX)    NULL,

    -- Computed totals
    total_die_eur         AS (die_price_eur),
    total_annual_eur      AS (CASE WHEN unit_price_eur IS NOT NULL AND minimum_lot IS NOT NULL
                                   THEN unit_price_eur * minimum_lot ELSE NULL END),

    -- Approval
    approved_by           UNIQUEIDENTIFIER NULL,
    approved_at           DATETIME2        NULL,
    sent_at               DATETIME2        NULL,
    created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by            UNIQUEIDENTIFIER NULL,
    is_active             BIT              NOT NULL DEFAULT 1,

    CONSTRAINT PK_quotations_v2 PRIMARY KEY (id),
    CONSTRAINT FK_quotations_v2_opportunity FOREIGN KEY (opportunity_id) REFERENCES commercial.opportunities(id),
    CONSTRAINT FK_quotations_v2_customer FOREIGN KEY (customer_id) REFERENCES engineering.customers(id),
    CONSTRAINT FK_quotations_v2_approved_by FOREIGN KEY (approved_by) REFERENCES box00_adn.staff(id),
    CONSTRAINT FK_quotations_v2_created_by FOREIGN KEY (created_by) REFERENCES box00_adn.staff(id)
  );
  PRINT '  [OK] commercial.quotations_v2 created';
END
ELSE PRINT '  [SKIP] commercial.quotations_v2 already exists';
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_quotations_v2_code ON commercial.quotations_v2(quotation_code) WHERE is_active = 1;
GO

CREATE NONCLUSTERED INDEX IX_quotations_v2_customer ON commercial.quotations_v2(customer_id, status);
GO

CREATE NONCLUSTERED INDEX IX_quotations_v2_opportunity ON commercial.quotations_v2(opportunity_id);
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- TABLE: commercial.client_orders
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='client_orders')
BEGIN
  CREATE TABLE commercial.client_orders (
    id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    company_id            TINYINT          NOT NULL DEFAULT 1,
    order_code            VARCHAR(20)      NOT NULL DEFAULT ('CLO-' + RIGHT('000000' + CAST(NEXT VALUE FOR commercial.seq_client_order_code AS VARCHAR), 6)),
    quotation_id          UNIQUEIDENTIFIER NULL,
    customer_id           UNIQUEIDENTIFIER NOT NULL,
    product_id            UNIQUEIDENTIFIER NULL,
    die_id                UNIQUEIDENTIFIER NULL,
    quantity              INT              NOT NULL CHECK (quantity > 0),
    unit_price_eur        DECIMAL(10,4)    NOT NULL,
    total_eur             AS (CAST(quantity AS DECIMAL(12,2)) * unit_price_eur) PERSISTED,
    delivery_date         DATETIME2        NULL,
    payment_terms         NVARCHAR(200)    NULL,
    status                VARCHAR(20)      NOT NULL DEFAULT 'confirmado'
      CHECK (status IN ('confirmado','en_produccion','parcial','entregado','facturado','cancelado')),
    of_id                 UNIQUEIDENTIFIER NULL,
    customer_po_number    VARCHAR(50)      NULL,
    notes                 NVARCHAR(MAX)    NULL,
    created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    modified_at           DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    is_active             BIT              NOT NULL DEFAULT 1,

    CONSTRAINT PK_client_orders PRIMARY KEY (id),
    CONSTRAINT FK_client_orders_quotation FOREIGN KEY (quotation_id) REFERENCES commercial.quotations_v2(id),
    CONSTRAINT FK_client_orders_customer FOREIGN KEY (customer_id) REFERENCES engineering.customers(id),
    CONSTRAINT FK_client_orders_product FOREIGN KEY (product_id) REFERENCES engineering.products(id),
    CONSTRAINT FK_client_orders_of FOREIGN KEY (of_id) REFERENCES maintenance.manufacturing_orders(id)
  );
  PRINT '  [OK] commercial.client_orders created';
END
ELSE PRINT '  [SKIP] commercial.client_orders already exists';
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_client_orders_code ON commercial.client_orders(order_code) WHERE is_active = 1;
GO

CREATE NONCLUSTERED INDEX IX_client_orders_customer ON commercial.client_orders(customer_id, status);
GO

CREATE NONCLUSTERED INDEX IX_client_orders_status ON commercial.client_orders(status, company_id);
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- TABLE: commercial.delivery_notes
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='delivery_notes')
BEGIN
  CREATE TABLE commercial.delivery_notes (
    id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    company_id              TINYINT          NOT NULL DEFAULT 1,
    delivery_code           VARCHAR(20)      NOT NULL DEFAULT ('ALB-' + RIGHT('000000' + CAST(NEXT VALUE FOR commercial.seq_delivery_code AS VARCHAR), 6)),
    order_id                UNIQUEIDENTIFIER NOT NULL,
    customer_id             UNIQUEIDENTIFIER NOT NULL,
    of_id                   UNIQUEIDENTIFIER NULL,
    lot_code                VARCHAR(30)      NULL,
    quantity_delivered      INT              NOT NULL CHECK (quantity_delivered > 0),
    total_boxes             INT              NULL,
    total_weight_kg         DECIMAL(10,2)    NULL,
    packaging_spec          NVARCHAR(500)    NULL,
    quality_certificate_id  UNIQUEIDENTIFIER NULL,
    material_certificate_id UNIQUEIDENTIFIER NULL,
    status                  VARCHAR(20)      NOT NULL DEFAULT 'preparado'
      CHECK (status IN ('preparado','enviado','entregado','firmado')),
    shipped_at              DATETIME2        NULL,
    delivered_at            DATETIME2        NULL,
    signed_by               NVARCHAR(200)    NULL,
    created_at              DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    is_active               BIT              NOT NULL DEFAULT 1,

    CONSTRAINT PK_delivery_notes PRIMARY KEY (id),
    CONSTRAINT FK_delivery_notes_order FOREIGN KEY (order_id) REFERENCES commercial.client_orders(id),
    CONSTRAINT FK_delivery_notes_customer FOREIGN KEY (customer_id) REFERENCES engineering.customers(id),
    CONSTRAINT FK_delivery_notes_of FOREIGN KEY (of_id) REFERENCES maintenance.manufacturing_orders(id)
  );
  PRINT '  [OK] commercial.delivery_notes created';
END
ELSE PRINT '  [SKIP] commercial.delivery_notes already exists';
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_delivery_notes_code ON commercial.delivery_notes(delivery_code) WHERE is_active = 1;
GO

CREATE NONCLUSTERED INDEX IX_delivery_notes_order ON commercial.delivery_notes(order_id);
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- TABLE: commercial.invoices
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='invoices')
BEGIN
  CREATE TABLE commercial.invoices (
    id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    company_id            TINYINT          NOT NULL DEFAULT 1,
    invoice_code          VARCHAR(20)      NOT NULL DEFAULT ('FAC-' + RIGHT('000000' + CAST(NEXT VALUE FOR commercial.seq_invoice_code AS VARCHAR), 6)),
    delivery_note_id      UNIQUEIDENTIFIER NULL,
    order_id              UNIQUEIDENTIFIER NOT NULL,
    customer_id           UNIQUEIDENTIFIER NOT NULL,
    invoice_type          VARCHAR(20)      NOT NULL DEFAULT 'pieza'
      CHECK (invoice_type IN ('pieza','troquel','recambio','afilado')),
    quantity              INT              NOT NULL CHECK (quantity > 0),
    unit_price_eur        DECIMAL(10,4)    NOT NULL,
    subtotal_eur          AS (CAST(quantity AS DECIMAL(12,2)) * unit_price_eur) PERSISTED,
    tax_rate              DECIMAL(5,2)     NOT NULL DEFAULT 21.00,
    tax_eur               AS (CAST(quantity AS DECIMAL(12,2)) * unit_price_eur * tax_rate / 100.0),
    total_eur             AS (CAST(quantity AS DECIMAL(12,2)) * unit_price_eur * (1 + tax_rate / 100.0)),
    payment_terms         NVARCHAR(200)    NULL,
    payment_due_date      DATETIME2        NULL,
    status                VARCHAR(20)      NOT NULL DEFAULT 'borrador'
      CHECK (status IN ('borrador','enviada','cobrada','impagada','anulada')),
    paid_at               DATETIME2        NULL,
    paid_amount_eur       DECIMAL(12,2)    NULL,
    notes                 NVARCHAR(MAX)    NULL,
    created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    is_active             BIT              NOT NULL DEFAULT 1,

    CONSTRAINT PK_invoices PRIMARY KEY (id),
    CONSTRAINT FK_invoices_delivery FOREIGN KEY (delivery_note_id) REFERENCES commercial.delivery_notes(id),
    CONSTRAINT FK_invoices_order FOREIGN KEY (order_id) REFERENCES commercial.client_orders(id),
    CONSTRAINT FK_invoices_customer FOREIGN KEY (customer_id) REFERENCES engineering.customers(id)
  );
  PRINT '  [OK] commercial.invoices created';
END
ELSE PRINT '  [SKIP] commercial.invoices already exists';
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_invoices_code ON commercial.invoices(invoice_code) WHERE is_active = 1;
GO

CREATE NONCLUSTERED INDEX IX_invoices_customer ON commercial.invoices(customer_id, status);
GO

CREATE NONCLUSTERED INDEX IX_invoices_order ON commercial.invoices(order_id);
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- TABLE: commercial.client_claims
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='client_claims')
BEGIN
  CREATE TABLE commercial.client_claims (
    id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    company_id            TINYINT          NOT NULL DEFAULT 1,
    claim_code            VARCHAR(20)      NOT NULL DEFAULT ('REC-' + RIGHT('000000' + CAST(NEXT VALUE FOR commercial.seq_claim_code AS VARCHAR), 6)),
    customer_id           UNIQUEIDENTIFIER NOT NULL,
    order_id              UNIQUEIDENTIFIER NULL,
    delivery_note_id      UNIQUEIDENTIFIER NULL,
    of_id                 UNIQUEIDENTIFIER NULL,
    title                 NVARCHAR(500)    NOT NULL,
    description           NVARCHAR(MAX)    NULL,
    defect_type           NVARCHAR(100)    NULL,
    severity              VARCHAR(10)      NOT NULL DEFAULT 'menor'
      CHECK (severity IN ('menor','mayor','critica')),
    quantity_affected     INT              NULL,
    status                VARCHAR(20)      NOT NULL DEFAULT 'recibida'
      CHECK (status IN ('recibida','investigacion','respuesta','cerrada')),
    nc_id                 UNIQUEIDENTIFIER NULL,
    eight_d_id            UNIQUEIDENTIFIER NULL,
    response_text         NVARCHAR(MAX)    NULL,
    response_date         DATETIME2        NULL,
    response_by           UNIQUEIDENTIFIER NULL,
    cost_credit_eur       DECIMAL(12,2)    NULL DEFAULT 0,
    cost_sorting_eur      DECIMAL(12,2)    NULL DEFAULT 0,
    cost_total_eur        AS (ISNULL(cost_credit_eur,0) + ISNULL(cost_sorting_eur,0)),
    root_cause            NVARCHAR(MAX)    NULL,
    corrective_action     NVARCHAR(MAX)    NULL,
    created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    is_active             BIT              NOT NULL DEFAULT 1,

    CONSTRAINT PK_client_claims PRIMARY KEY (id),
    CONSTRAINT FK_client_claims_customer FOREIGN KEY (customer_id) REFERENCES engineering.customers(id),
    CONSTRAINT FK_client_claims_order FOREIGN KEY (order_id) REFERENCES commercial.client_orders(id),
    CONSTRAINT FK_client_claims_delivery FOREIGN KEY (delivery_note_id) REFERENCES commercial.delivery_notes(id),
    CONSTRAINT FK_client_claims_of FOREIGN KEY (of_id) REFERENCES maintenance.manufacturing_orders(id),
    CONSTRAINT FK_client_claims_response_by FOREIGN KEY (response_by) REFERENCES box00_adn.staff(id)
  );
  PRINT '  [OK] commercial.client_claims created';
END
ELSE PRINT '  [SKIP] commercial.client_claims already exists';
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_client_claims_code ON commercial.client_claims(claim_code) WHERE is_active = 1;
GO

CREATE NONCLUSTERED INDEX IX_client_claims_customer ON commercial.client_claims(customer_id, status);
GO

CREATE NONCLUSTERED INDEX IX_client_claims_order ON commercial.client_claims(order_id);
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- TABLE: commercial.profitability_analysis
-- ═══════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='profitability_analysis')
BEGIN
  CREATE TABLE commercial.profitability_analysis (
    id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    order_id              UNIQUEIDENTIFIER NOT NULL,
    of_id                 UNIQUEIDENTIFIER NULL,
    revenue_eur           DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cost_material_eur     DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cost_stamping_eur     DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cost_labor_eur        DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cost_tooling_eur      DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cost_subcontract_eur  DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cost_quality_eur      DECIMAL(12,2)    NOT NULL DEFAULT 0,
    cost_total_eur        AS (cost_material_eur + cost_stamping_eur + cost_labor_eur + cost_tooling_eur + cost_subcontract_eur + cost_quality_eur) PERSISTED,
    margin_eur            AS (revenue_eur - (cost_material_eur + cost_stamping_eur + cost_labor_eur + cost_tooling_eur + cost_subcontract_eur + cost_quality_eur)) PERSISTED,
    margin_pct            AS (CASE WHEN revenue_eur > 0
                                   THEN (revenue_eur - (cost_material_eur + cost_stamping_eur + cost_labor_eur + cost_tooling_eur + cost_subcontract_eur + cost_quality_eur)) / revenue_eur * 100.0
                                   ELSE 0 END),
    calculated_at         DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

    CONSTRAINT PK_profitability_analysis PRIMARY KEY (id),
    CONSTRAINT FK_profitability_order FOREIGN KEY (order_id) REFERENCES commercial.client_orders(id),
    CONSTRAINT FK_profitability_of FOREIGN KEY (of_id) REFERENCES maintenance.manufacturing_orders(id)
  );
  PRINT '  [OK] commercial.profitability_analysis created';
END
ELSE PRINT '  [SKIP] commercial.profitability_analysis already exists';
GO

CREATE NONCLUSTERED INDEX IX_profitability_order ON commercial.profitability_analysis(order_id);
GO

-- ═══════════════════════════════════════════════════════════════════════════
-- VIEWS
-- ═══════════════════════════════════════════════════════════════════════════

-- v_sales_pipeline: opportunities with status counts, values, conversion rate
IF OBJECT_ID('commercial.v_sales_pipeline', 'V') IS NOT NULL DROP VIEW commercial.v_sales_pipeline;
GO
CREATE VIEW commercial.v_sales_pipeline AS
SELECT
  o.company_id,
  o.status,
  COUNT(*)                          AS count_opportunities,
  SUM(o.estimated_value_eur)        AS total_estimated_eur,
  AVG(o.estimated_value_eur)        AS avg_estimated_eur,
  SUM(o.estimated_annual_volume)    AS total_annual_volume,
  c.customer_name,
  c.customer_code,
  -- Conversion rate: adjudicada / total active
  CAST(
    SUM(CASE WHEN o.status = 'adjudicada' THEN 1 ELSE 0 END) * 100.0 /
    NULLIF(COUNT(*), 0)
  AS DECIMAL(5,2)) AS conversion_rate_pct
FROM commercial.opportunities o
  JOIN engineering.customers c ON c.id = o.customer_id
WHERE o.is_active = 1
GROUP BY o.company_id, o.status, c.customer_name, c.customer_code;
GO
PRINT '  [OK] commercial.v_sales_pipeline created';
GO

-- v_order_tracking: orders with production, delivery, invoice status
IF OBJECT_ID('commercial.v_order_tracking', 'V') IS NOT NULL DROP VIEW commercial.v_order_tracking;
GO
CREATE VIEW commercial.v_order_tracking AS
SELECT
  co.id                AS order_id,
  co.company_id,
  co.order_code,
  co.customer_id,
  c.customer_name,
  c.customer_code,
  co.quantity,
  co.unit_price_eur,
  co.total_eur,
  co.delivery_date,
  co.status            AS order_status,
  co.of_id,
  mo.status            AS production_status,
  mo.parts_produced,
  mo.parts_ok,
  (SELECT COUNT(*) FROM commercial.delivery_notes dn WHERE dn.order_id = co.id AND dn.is_active = 1) AS delivery_count,
  (SELECT SUM(dn.quantity_delivered) FROM commercial.delivery_notes dn WHERE dn.order_id = co.id AND dn.is_active = 1) AS total_delivered,
  (SELECT MAX(dn.status) FROM commercial.delivery_notes dn WHERE dn.order_id = co.id AND dn.is_active = 1) AS last_delivery_status,
  (SELECT COUNT(*) FROM commercial.invoices inv WHERE inv.order_id = co.id AND inv.is_active = 1) AS invoice_count,
  (SELECT SUM(inv.paid_amount_eur) FROM commercial.invoices inv WHERE inv.order_id = co.id AND inv.is_active = 1 AND inv.status = 'cobrada') AS total_paid_eur,
  (SELECT MAX(inv.status) FROM commercial.invoices inv WHERE inv.order_id = co.id AND inv.is_active = 1) AS last_invoice_status,
  co.created_at
FROM commercial.client_orders co
  JOIN engineering.customers c ON c.id = co.customer_id
  LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = co.of_id
WHERE co.is_active = 1;
GO
PRINT '  [OK] commercial.v_order_tracking created';
GO

-- v_profitability_by_customer: aggregated margins per customer
IF OBJECT_ID('commercial.v_profitability_by_customer', 'V') IS NOT NULL DROP VIEW commercial.v_profitability_by_customer;
GO
CREATE VIEW commercial.v_profitability_by_customer AS
SELECT
  co.customer_id,
  c.customer_name,
  c.customer_code,
  co.company_id,
  COUNT(DISTINCT co.id)             AS order_count,
  SUM(pa.revenue_eur)               AS total_revenue_eur,
  SUM(pa.cost_total_eur)            AS total_cost_eur,
  SUM(pa.margin_eur)                AS total_margin_eur,
  CASE WHEN SUM(pa.revenue_eur) > 0
       THEN SUM(pa.margin_eur) / SUM(pa.revenue_eur) * 100.0
       ELSE 0 END                   AS avg_margin_pct,
  (SELECT COUNT(*) FROM commercial.client_claims cc WHERE cc.customer_id = co.customer_id AND cc.is_active = 1) AS claim_count
FROM commercial.client_orders co
  JOIN engineering.customers c ON c.id = co.customer_id
  LEFT JOIN commercial.profitability_analysis pa ON pa.order_id = co.id
WHERE co.is_active = 1
GROUP BY co.customer_id, c.customer_name, c.customer_code, co.company_id;
GO
PRINT '  [OK] commercial.v_profitability_by_customer created';
GO

-- v_profitability_by_product: aggregated margins per product
IF OBJECT_ID('commercial.v_profitability_by_product', 'V') IS NOT NULL DROP VIEW commercial.v_profitability_by_product;
GO
CREATE VIEW commercial.v_profitability_by_product AS
SELECT
  co.product_id,
  p.name                            AS product_name,
  p.internal_code                   AS product_code,
  co.company_id,
  COUNT(DISTINCT co.id)             AS order_count,
  SUM(co.quantity)                  AS total_quantity,
  SUM(pa.revenue_eur)               AS total_revenue_eur,
  SUM(pa.cost_total_eur)            AS total_cost_eur,
  SUM(pa.margin_eur)                AS total_margin_eur,
  CASE WHEN SUM(pa.revenue_eur) > 0
       THEN SUM(pa.margin_eur) / SUM(pa.revenue_eur) * 100.0
       ELSE 0 END                   AS avg_margin_pct
FROM commercial.client_orders co
  LEFT JOIN engineering.products p ON p.id = co.product_id
  LEFT JOIN commercial.profitability_analysis pa ON pa.order_id = co.id
WHERE co.is_active = 1 AND co.product_id IS NOT NULL
GROUP BY co.product_id, p.name, p.internal_code, co.company_id;
GO
PRINT '  [OK] commercial.v_profitability_by_product created';
GO

-- v_claim_traceability: claim linked to OF -> controls -> operator -> die -> maintenance
IF OBJECT_ID('commercial.v_claim_traceability', 'V') IS NOT NULL DROP VIEW commercial.v_claim_traceability;
GO
CREATE VIEW commercial.v_claim_traceability AS
SELECT
  cc.id                AS claim_id,
  cc.company_id,
  cc.claim_code,
  cc.title             AS claim_title,
  cc.severity,
  cc.status            AS claim_status,
  cc.defect_type,
  cc.quantity_affected,
  cc.cost_total_eur    AS claim_cost_eur,
  -- Customer
  cust.customer_name,
  cust.customer_code,
  -- Order
  co.order_code,
  co.quantity          AS order_quantity,
  -- Delivery
  dn.delivery_code,
  dn.lot_code,
  -- Manufacturing Order
  mo.of_number,
  mo.die_id,
  mo.assigned_to       AS operator_id,
  mo.parts_produced,
  mo.parts_ok,
  mo.parts_nok,
  -- NC & 8D
  cc.nc_id,
  cc.eight_d_id,
  cc.root_cause,
  cc.corrective_action,
  cc.response_date,
  cc.created_at
FROM commercial.client_claims cc
  JOIN engineering.customers cust ON cust.id = cc.customer_id
  LEFT JOIN commercial.client_orders co ON co.id = cc.order_id
  LEFT JOIN commercial.delivery_notes dn ON dn.id = cc.delivery_note_id
  LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = cc.of_id
WHERE cc.is_active = 1;
GO
PRINT '  [OK] commercial.v_claim_traceability created';
GO

PRINT '=== Migration 106 COMPLETE ==='
GO
