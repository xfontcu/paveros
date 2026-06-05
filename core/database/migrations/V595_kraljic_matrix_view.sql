-- V595 — Kraljic Matrix view + Multi-supplier comparison support (NM4-3)
-- Concilio Normativas NM4-3 2026-05-29: Lean Purchasing exige comparativa
-- multi-supplier + visual Kraljic 4 cuadrantes. Backend support pre-frontend.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- Vista Kraljic Matrix: clasifica proveedores por cuadrante + riesgo + impacto
IF OBJECT_ID('procurement.v_supplier_kraljic_matrix') IS NOT NULL
    DROP VIEW procurement.v_supplier_kraljic_matrix;
GO
CREATE VIEW procurement.v_supplier_kraljic_matrix AS
SELECT
    s.id                            AS supplier_id,
    s.code,
    s.name,
    s.kraljic_category,              -- LEVERAGE, STRATEGIC, NON_CRITICAL, BOTTLENECK
    s.risk_level,                     -- LOW, MEDIUM, HIGH, CRITICAL
    s.financial_risk,
    s.geographic_risk,
    s.is_homologated,
    s.lead_time_days,
    s.avg_lead_deviation_days,
    NULL                              AS company_id,  -- suppliers compartidos entre 3 empresas grupo
    -- Métricas comerciales agregadas (último año)
    COUNT(DISTINCT po.id)            AS purchase_orders_12m,
    SUM(pol.total_price)             AS total_volume_eur_12m,
    CAST(NULL AS DECIMAL(5,2))       AS avg_delivery_days_actual_12m,  -- TODO: añadir columna en próxima migración
    -- Calidad
    (SELECT COUNT(*) FROM quality.incoming_inspections ii
     WHERE ii.supplier_id = s.id AND ii.result = 'rejected'
       AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) AS rejected_lots_12m,
    (SELECT COUNT(*) FROM quality.incoming_inspections ii
     WHERE ii.supplier_id = s.id
       AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) AS total_lots_12m,
    -- PPM defect rate (cálculo si hay datos)
    CASE
        WHEN (SELECT COUNT(*) FROM quality.incoming_inspections ii
              WHERE ii.supplier_id = s.id
                AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) > 0
        THEN CAST(
            (SELECT COUNT(*) FROM quality.incoming_inspections ii
             WHERE ii.supplier_id = s.id AND ii.result = 'rejected'
               AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) * 1000000.0 /
            (SELECT COUNT(*) FROM quality.incoming_inspections ii
             WHERE ii.supplier_id = s.id
               AND ii.created_at >= DATEADD(MONTH, -12, GETDATE()))
            AS DECIMAL(10,2))
        ELSE NULL
    END                              AS ppm_defect_rate,
    s.is_active
FROM master.suppliers s
LEFT JOIN procurement.purchase_orders po ON po.supplier_id = s.id
    AND po.created_at >= DATEADD(MONTH, -12, GETDATE())
LEFT JOIN procurement.purchase_order_lines pol ON pol.po_id = po.id
WHERE s.is_active = 1
GROUP BY
    s.id, s.code, s.name, s.kraljic_category, s.risk_level,
    s.financial_risk, s.geographic_risk, s.is_homologated,
    s.lead_time_days, s.avg_lead_deviation_days, s.is_active;
GO

PRINT 'V595 — procurement.v_supplier_kraljic_matrix creada.';
GO

-- Tabla mínima para multi-supplier comparison (cuando Director compara 3 ofertas)
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='supplier_comparison_drafts' AND schema_id=SCHEMA_ID('procurement'))
BEGIN
    CREATE TABLE procurement.supplier_comparison_drafts (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        draft_code          NVARCHAR(50) NOT NULL UNIQUE,
        title               NVARCHAR(200) NOT NULL,
        request_date        DATE NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
        material_type       NVARCHAR(50) NULL,
        quantity            DECIMAL(12,3) NULL,
        target_price_eur    DECIMAL(12,2) NULL,
        required_lead_days  INT NULL,
        winner_supplier_id  UNIQUEIDENTIFIER NULL,
        decision_rationale  NVARCHAR(MAX) NULL,
        approved_by_staff_id UNIQUEIDENTIFIER NULL,
        approved_at         DATETIME2 NULL,
        status              NVARCHAR(20) NOT NULL DEFAULT 'draft' CHECK (status IN
            ('draft','requesting','received','evaluating','approved','rejected','expired')),
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by          NVARCHAR(256) NULL,
        modified_at         DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by         NVARCHAR(256) NULL,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session())
    );
    PRINT 'V595 — procurement.supplier_comparison_drafts creada.';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='supplier_comparison_quotes' AND schema_id=SCHEMA_ID('procurement'))
BEGIN
    CREATE TABLE procurement.supplier_comparison_quotes (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        draft_id            UNIQUEIDENTIFIER NOT NULL,
        supplier_id         UNIQUEIDENTIFIER NOT NULL,
        quote_received_at   DATETIME2 NULL,
        unit_price_eur      DECIMAL(12,4) NULL,
        total_price_eur     DECIMAL(12,2) NULL,
        lead_time_days      INT NULL,
        payment_terms_days  INT NULL,
        warranty_months     INT NULL,
        notes               NVARCHAR(MAX) NULL,
        ranked_position     INT NULL,            -- 1=ganador, 2=2º, 3=3º (after evaluación)
        score_total         DECIMAL(5,2) NULL,    -- score ponderado 0-100
        is_active           BIT NOT NULL DEFAULT 1,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        CONSTRAINT FK_quotes_draft FOREIGN KEY (draft_id) REFERENCES procurement.supplier_comparison_drafts(id),
        CONSTRAINT FK_quotes_supplier FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id)
    );
    CREATE INDEX IX_quotes_draft ON procurement.supplier_comparison_quotes(draft_id, ranked_position);
    PRINT 'V595 — procurement.supplier_comparison_quotes creada.';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='595')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('595', 'V595_kraljic_matrix_view.sql', '__V595_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V595 — Kraljic matrix + multi-supplier comparison schema aplicado.';
GO
