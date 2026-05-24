-- ============================================================================
-- Migration 122: Payment Tracking (Control de Cobros)
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- 1) Anadir columnas de pago a invoices (si no existen)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('commercial.invoices') AND name = 'payment_status')
BEGIN
    ALTER TABLE commercial.invoices ADD
        payment_status VARCHAR(20) DEFAULT 'pendiente',
        payment_due_days INT DEFAULT 30,
        paid_amount_eur DECIMAL(12,2) DEFAULT 0,
        last_payment_at DATETIME2 NULL,
        reminder_sent_at DATETIME2 NULL,
        reminder_count INT DEFAULT 0;
END
GO

-- CHECK payment_status
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_inv_payment_status')
    ALTER TABLE commercial.invoices ADD CONSTRAINT CK_inv_payment_status
        CHECK (payment_status IN ('pendiente','parcial','cobrada','impagada','reclamada'));
GO

-- 2) Tabla de pagos registrados
CREATE TABLE commercial.payment_entries (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    invoice_id UNIQUEIDENTIFIER NOT NULL,
    amount_eur DECIMAL(12,2) NOT NULL,
    CONSTRAINT CK_pe_amount CHECK (amount_eur > 0),
    payment_date DATE NOT NULL,
    payment_method VARCHAR(20) DEFAULT 'transferencia',
    CONSTRAINT CK_pe_method CHECK (payment_method IN ('transferencia','cheque','pagare','efectivo','compensacion')),
    reference VARCHAR(50) NULL,
    notes NVARCHAR(500) NULL,
    registered_by UNIQUEIDENTIFIER NULL,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME()
);
GO

-- 3) Vista aging report
CREATE VIEW commercial.v_payment_aging AS
SELECT
    i.id, i.invoice_code, c.name AS customer_name,
    i.total_eur, ISNULL(i.paid_amount_eur, 0) AS paid_amount_eur,
    (ISNULL(i.total_eur,0) - ISNULL(i.paid_amount_eur,0)) AS remaining_eur,
    i.created_at AS invoice_date,
    DATEDIFF(DAY, i.created_at, GETDATE()) AS days_since_invoice,
    i.payment_status,
    i.reminder_count,
    CASE
        WHEN (ISNULL(i.total_eur,0) - ISNULL(i.paid_amount_eur,0)) <= 0 THEN 'cobrada'
        WHEN DATEDIFF(DAY, i.created_at, GETDATE()) <= 30 THEN 'al_dia'
        WHEN DATEDIFF(DAY, i.created_at, GETDATE()) <= 60 THEN '30_60_dias'
        WHEN DATEDIFF(DAY, i.created_at, GETDATE()) <= 90 THEN '60_90_dias'
        ELSE 'mas_90_dias'
    END AS aging_bucket,
    c.id AS customer_id
FROM commercial.invoices i
LEFT JOIN engineering.customers c ON c.id = i.customer_id
WHERE i.is_active = 1;
GO

-- Indices
CREATE INDEX IX_pe_invoice ON commercial.payment_entries(invoice_id);
CREATE INDEX IX_pe_date ON commercial.payment_entries(payment_date);
CREATE INDEX IX_inv_payment_status ON commercial.invoices(payment_status) WHERE is_active = 1;
GO

PRINT '=== Migration 122: Payment Tracking OK ===';
GO
