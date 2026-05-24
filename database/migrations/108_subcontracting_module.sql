/*
 * ============================================================================
 * MIGRATION 108 — Subcontracting Module: Orders, Shipments, Certificates
 * ============================================================================
 * PaverBD — 2026-03-26
 *
 * Schema: procurement (already exists)
 * Existing: maintenance.subcontract_tracking (legacy, kept for compat)
 *
 * New tables:
 *   procurement.subcontract_orders       — full subcontracting order lifecycle
 *   procurement.subcontract_shipments    — albaranes salida/entrada
 *   procurement.subcontract_certificates — certificados TT/recubrimiento/etc
 *
 * New views:
 *   procurement.v_subcontract_tracking   — full order lifecycle view
 *   procurement.v_pending_receipts       — orders sent but not yet received
 *
 * New sequences:
 *   procurement.seq_subcontract_order_code
 *   procurement.seq_subcontract_shipment_code
 *   procurement.seq_subcontract_cert_code
 */

USE PaverBD;
GO

PRINT '=== Migration 108: Subcontracting Module — Orders, Shipments, Certificates ==='
GO

-- ─────────────────────────────────────────────────────────────
-- 1. Sequences
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name='seq_subcontract_order_code' AND schema_id=SCHEMA_ID('procurement'))
  CREATE SEQUENCE procurement.seq_subcontract_order_code START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name='seq_subcontract_shipment_code' AND schema_id=SCHEMA_ID('procurement'))
  CREATE SEQUENCE procurement.seq_subcontract_shipment_code START WITH 1 INCREMENT BY 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name='seq_subcontract_cert_code' AND schema_id=SCHEMA_ID('procurement'))
  CREATE SEQUENCE procurement.seq_subcontract_cert_code START WITH 1 INCREMENT BY 1;
GO

-- ─────────────────────────────────────────────────────────────
-- 2. procurement.subcontract_orders
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders')
BEGIN
  CREATE TABLE procurement.subcontract_orders (
    id                       UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id               TINYINT          NOT NULL DEFAULT 1,
    order_code               VARCHAR(30)      NOT NULL,
    wo_id                    UNIQUEIDENTIFIER NULL,
    component_def_id         UNIQUEIDENTIFIER NULL,
    supplier_id              UNIQUEIDENTIFIER NULL,
    supplier_name            NVARCHAR(200)    NOT NULL,
    service_type             VARCHAR(30)      NOT NULL DEFAULT 'otro'
      CONSTRAINT CK_suborder_svc CHECK (service_type IN (
        'tratamiento_termico','recubrimiento','rectificado','mecanizado','otro'
      )),
    specification            NVARCHAR(500)    NULL,
    quantity                 INT              NOT NULL DEFAULT 1,
    unit_price_eur           DECIMAL(12,2)    NULL,
    total_eur                DECIMAL(12,2)    NULL,
    status                   VARCHAR(20)      NOT NULL DEFAULT 'borrador'
      CONSTRAINT CK_suborder_status CHECK (status IN (
        'borrador','enviado','confirmado','en_proceso','recibido','verificado','rechazado'
      )),
    delivery_date_requested  DATE             NULL,
    delivery_date_confirmed  DATE             NULL,
    created_at               DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by               UNIQUEIDENTIFIER NULL,
    modified_at              DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    is_active                BIT              NOT NULL DEFAULT 1,

    CONSTRAINT UQ_suborder_code UNIQUE (order_code)
  );

  PRINT '  [OK] procurement.subcontract_orders created'
END
ELSE
  PRINT '  [SKIP] procurement.subcontract_orders already exists'
GO

-- Index for status queries
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_subcontract_orders_status' AND object_id=OBJECT_ID('procurement.subcontract_orders'))
  CREATE NONCLUSTERED INDEX IX_subcontract_orders_status ON procurement.subcontract_orders(status) INCLUDE (supplier_name, delivery_date_requested) WHERE is_active=1;
GO

-- ─────────────────────────────────────────────────────────────
-- 3. procurement.subcontract_shipments
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_shipments')
BEGIN
  CREATE TABLE procurement.subcontract_shipments (
    id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    order_id            UNIQUEIDENTIFIER NOT NULL,
    shipment_type       VARCHAR(10)      NOT NULL DEFAULT 'salida'
      CONSTRAINT CK_shipment_type CHECK (shipment_type IN ('salida','entrada')),
    shipment_code       VARCHAR(30)      NOT NULL,
    quantity            INT              NOT NULL DEFAULT 1,
    weight_kg           DECIMAL(10,2)    NULL,
    carrier             NVARCHAR(100)    NULL,
    shipped_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
    received_at         DATETIME2        NULL,
    received_by         UNIQUEIDENTIFIER NULL,
    condition_notes     NVARCHAR(500)    NULL,
    document_chain_id   UNIQUEIDENTIFIER NULL,
    created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

    CONSTRAINT FK_shipment_order FOREIGN KEY (order_id) REFERENCES procurement.subcontract_orders(id),
    CONSTRAINT UQ_shipment_code UNIQUE (shipment_code)
  );

  PRINT '  [OK] procurement.subcontract_shipments created'
END
ELSE
  PRINT '  [SKIP] procurement.subcontract_shipments already exists'
GO

-- ─────────────────────────────────────────────────────────────
-- 4. procurement.subcontract_certificates
-- ─────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_certificates')
BEGIN
  CREATE TABLE procurement.subcontract_certificates (
    id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    order_id            UNIQUEIDENTIFIER NOT NULL,
    shipment_id         UNIQUEIDENTIFIER NULL,
    certificate_type    VARCHAR(20)      NOT NULL DEFAULT 'dureza'
      CONSTRAINT CK_cert_type CHECK (certificate_type IN ('dureza','recubrimiento','dimensional','material')),
    certificate_code    VARCHAR(30)      NOT NULL,
    result_value        NVARCHAR(100)    NULL,
    result_ok           BIT              NULL,
    specification_met   BIT              NULL,
    file_path           NVARCHAR(500)    NULL,
    verified_by         UNIQUEIDENTIFIER NULL,
    verified_at         DATETIME2        NULL,
    document_chain_id   UNIQUEIDENTIFIER NULL,
    created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

    CONSTRAINT FK_cert_order FOREIGN KEY (order_id) REFERENCES procurement.subcontract_orders(id),
    CONSTRAINT FK_cert_shipment FOREIGN KEY (shipment_id) REFERENCES procurement.subcontract_shipments(id),
    CONSTRAINT UQ_cert_code UNIQUE (certificate_code)
  );

  PRINT '  [OK] procurement.subcontract_certificates created'
END
ELSE
  PRINT '  [SKIP] procurement.subcontract_certificates already exists'
GO

-- ─────────────────────────────────────────────────────────────
-- 5. View: procurement.v_subcontract_tracking
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('procurement.v_subcontract_tracking', 'V') IS NOT NULL
  DROP VIEW procurement.v_subcontract_tracking;
GO

CREATE VIEW procurement.v_subcontract_tracking AS
SELECT
  o.id              AS order_id,
  o.order_code,
  o.company_id,
  o.supplier_name,
  o.service_type,
  o.specification,
  o.quantity,
  o.total_eur,
  o.status,
  o.delivery_date_requested,
  o.delivery_date_confirmed,
  o.created_at,
  -- Shipments summary
  (SELECT COUNT(*) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = 'salida') AS shipments_out,
  (SELECT COUNT(*) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = 'entrada') AS shipments_in,
  (SELECT MAX(s.shipped_at) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = 'salida') AS last_shipped_at,
  (SELECT MAX(s.received_at) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = 'entrada') AS last_received_at,
  -- Certificates summary
  (SELECT COUNT(*) FROM procurement.subcontract_certificates c WHERE c.order_id = o.id) AS total_certificates,
  (SELECT COUNT(*) FROM procurement.subcontract_certificates c WHERE c.order_id = o.id AND c.result_ok = 1) AS certificates_ok,
  -- Days overdue
  CASE
    WHEN o.status IN ('enviado','confirmado','en_proceso') AND o.delivery_date_requested < CAST(GETUTCDATE() AS DATE)
    THEN DATEDIFF(DAY, o.delivery_date_requested, CAST(GETUTCDATE() AS DATE))
    ELSE 0
  END AS days_overdue
FROM procurement.subcontract_orders o
WHERE o.is_active = 1;
GO

PRINT '  [OK] procurement.v_subcontract_tracking created'
GO

-- ─────────────────────────────────────────────────────────────
-- 6. View: procurement.v_pending_receipts
-- ─────────────────────────────────────────────────────────────

IF OBJECT_ID('procurement.v_pending_receipts', 'V') IS NOT NULL
  DROP VIEW procurement.v_pending_receipts;
GO

CREATE VIEW procurement.v_pending_receipts AS
SELECT
  o.id              AS order_id,
  o.order_code,
  o.supplier_name,
  o.service_type,
  o.specification,
  o.quantity,
  o.delivery_date_requested,
  o.delivery_date_confirmed,
  o.status,
  DATEDIFF(DAY, COALESCE(o.delivery_date_confirmed, o.delivery_date_requested), CAST(GETUTCDATE() AS DATE)) AS days_since_expected,
  CASE
    WHEN COALESCE(o.delivery_date_confirmed, o.delivery_date_requested) < CAST(GETUTCDATE() AS DATE) THEN 1
    ELSE 0
  END AS is_overdue
FROM procurement.subcontract_orders o
WHERE o.is_active = 1
  AND o.status IN ('enviado','confirmado','en_proceso');
GO

PRINT '  [OK] procurement.v_pending_receipts created'
GO

PRINT '=== Migration 108 complete ==='
GO
