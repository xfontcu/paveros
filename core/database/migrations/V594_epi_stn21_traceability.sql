-- V594 — EPI STN-21 trazabilidad + alertas caducidad proactivas (NM3-3 ISO 45001 §8.1.2)
-- Concilio Normativas NM3-3 2026-05-29: epi_catalog falta batch_number/manufacturer_ref/manufacture_date.
-- epi_deliveries muestra expiry_date sin alerta proactiva 30d. STN-21 exige trazabilidad lote completa.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- safety.epi_catalog — añadir trazabilidad STN-21
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('safety.epi_catalog') AND name='batch_number')
    ALTER TABLE safety.epi_catalog ADD batch_number NVARCHAR(50) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('safety.epi_catalog') AND name='manufacturer_ref')
    ALTER TABLE safety.epi_catalog ADD manufacturer_ref NVARCHAR(100) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('safety.epi_catalog') AND name='manufacture_date')
    ALTER TABLE safety.epi_catalog ADD manufacture_date DATE NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('safety.epi_catalog') AND name='ce_marking_number')
    ALTER TABLE safety.epi_catalog ADD ce_marking_number NVARCHAR(50) NULL;  -- CE marking EN/ISO
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('safety.epi_catalog') AND name='en_norm')
    ALTER TABLE safety.epi_catalog ADD en_norm NVARCHAR(50) NULL;  -- ej: 'EN 388:2016 4543' (guantes)
GO

-- safety.epi_deliveries — añadir staff biométrico + foto entrega
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('safety.epi_deliveries') AND name='biometric_confirmed')
    ALTER TABLE safety.epi_deliveries ADD biometric_confirmed BIT NOT NULL DEFAULT 0;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('safety.epi_deliveries') AND name='photo_evidence_path')
    ALTER TABLE safety.epi_deliveries ADD photo_evidence_path NVARCHAR(500) NULL;
GO

-- Vista alertas proactivas caducidad
IF OBJECT_ID('safety.v_epi_expiry_alerts') IS NOT NULL DROP VIEW safety.v_epi_expiry_alerts;
GO
CREATE VIEW safety.v_epi_expiry_alerts AS
SELECT
    d.id AS delivery_id,
    d.staff_id,
    d.epi_id,
    e.epi_code,
    e.name AS epi_name,
    e.category,
    e.batch_number,
    e.manufacturer_ref,
    e.en_norm,
    d.delivered_at,
    d.expiry_date,
    DATEDIFF(DAY, GETDATE(), d.expiry_date) AS days_to_expiry,
    CASE
        WHEN d.expiry_date IS NULL THEN 'NO_EXPIRY_SET'
        WHEN d.expiry_date < CAST(GETDATE() AS DATE) THEN 'EXPIRED'
        WHEN DATEDIFF(DAY, GETDATE(), d.expiry_date) <= 7 THEN 'EXPIRES_7D'
        WHEN DATEDIFF(DAY, GETDATE(), d.expiry_date) <= 30 THEN 'EXPIRES_30D'
        ELSE 'OK'
    END AS alert_level,
    d.created_at
FROM safety.epi_deliveries d
INNER JOIN safety.epi_catalog e ON e.id = d.epi_id AND e.is_active = 1;
GO

PRINT 'V594 — safety.v_epi_expiry_alerts creada.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='594')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('594', 'V594_epi_stn21_traceability.sql', '__V594_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V594 — EPI STN-21 + alertas caducidad ISO 45001 §8.1.2 aplicada.';
GO
