-- V593 — quality.calibration_records ISO 17025 §6.4 instrumentos medición
-- Concilio Normativas NM3-1 2026-05-29: gap CRÍTICO BLOQUEANTE.
-- maintenance.calibration_instruments ya existe (catálogo) pero falta tabla registros individuales:
--   cert escaneado, fecha, lab acreditado, MSA Gauge R&R, próxima fecha calculada.
-- machine_calibrations es para máquinas producción, NO para calibres/CMM/micrómetros.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='calibration_records' AND schema_id=SCHEMA_ID('quality'))
BEGIN
    CREATE TABLE quality.calibration_records (
        id                          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        instrument_id               UNIQUEIDENTIFIER NOT NULL,
        calibration_date            DATE NOT NULL,
        next_calibration_due        DATE NOT NULL,
        certificate_number          NVARCHAR(50) NOT NULL,
        calibration_lab_name        NVARCHAR(200) NOT NULL,
        calibration_lab_iso17025    BIT NOT NULL DEFAULT 0,  -- lab acreditado ISO 17025
        calibration_lab_enac        NVARCHAR(50) NULL,        -- código ENAC España
        result                      NVARCHAR(20) NOT NULL CHECK (result IN
            ('approved', 'approved_with_adjustment', 'rejected', 'limited_use')),
        uncertainty_declared        DECIMAL(10,4) NULL,
        uncertainty_unit            NVARCHAR(20) NULL,         -- ej: '0.001 mm'
        traceability_chain          NVARCHAR(500) NULL,        -- ej: 'PTB → INTA → AppliedLab'
        environmental_conditions    NVARCHAR(200) NULL,        -- temp+humedad
        -- MSA Gauge R&R (Measurement Systems Analysis 4ª ed AIAG-VDA)
        msa_gage_rr_pct             DECIMAL(5,2) NULL,         -- % variación
        msa_ndc                     INT NULL,                  -- Number of Distinct Categories
        msa_verdict                 NVARCHAR(20) NULL CHECK (msa_verdict IN
            ('acceptable', 'marginal', 'unacceptable', NULL)),
        certificate_scan_path       NVARCHAR(500) NULL,        -- ruta PDF cert escaneado
        certificate_scan_sha256     NVARCHAR(64) NULL,         -- hash auditoría
        performed_by                NVARCHAR(256) NULL,        -- staff/tecnico
        approved_by_staff_id        UNIQUEIDENTIFIER NULL,     -- aprobación interna
        approved_at                 DATETIME2 NULL,
        notes                       NVARCHAR(MAX) NULL,
        is_active                   BIT NOT NULL DEFAULT 1,
        company_id                  UNIQUEIDENTIFIER NOT NULL,
        created_at                  DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by                  NVARCHAR(256) NULL,
        modified_at                 DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by                 NVARCHAR(256) NULL,
        is_demo_data                BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        CONSTRAINT FK_calibration_records_instrument FOREIGN KEY (instrument_id)
            REFERENCES maintenance.calibration_instruments(id)
    );
    CREATE INDEX IX_cal_records_instrument ON quality.calibration_records(instrument_id, calibration_date DESC);
    CREATE INDEX IX_cal_records_company ON quality.calibration_records(company_id, next_calibration_due);
    CREATE INDEX IX_cal_records_due ON quality.calibration_records(next_calibration_due) WHERE is_active=1;
    PRINT 'V593 — quality.calibration_records creada.';
END
GO

-- Vista: instrumentos con calibración vencida o próxima a vencer
IF OBJECT_ID('quality.v_calibration_status') IS NOT NULL DROP VIEW quality.v_calibration_status;
GO
CREATE VIEW quality.v_calibration_status AS
SELECT
    i.id                            AS instrument_id,
    i.instrument_code,
    i.description,
    i.instrument_type,
    i.manufacturer,
    i.model,
    i.serial_number,
    i.calibration_status            AS current_status,
    i.calibration_interval_days,
    i.company_id,
    i.is_demo_data,
    -- Último record si existe
    latest.calibration_date         AS last_calibration_date,
    latest.next_calibration_due,
    latest.certificate_number,
    latest.calibration_lab_name,
    latest.result                   AS last_result,
    latest.msa_gage_rr_pct,
    latest.msa_verdict,
    latest.certificate_scan_path,
    -- Verdict ISO 17025
    CASE
        WHEN latest.id IS NULL THEN 'NEVER_CALIBRATED'
        WHEN latest.next_calibration_due IS NULL THEN 'INTERVAL_UNDEFINED'
        WHEN latest.next_calibration_due < CAST(GETDATE() AS DATE) THEN 'OVERDUE'
        WHEN DATEDIFF(DAY, GETDATE(), latest.next_calibration_due) <= 7 THEN 'DUE_7D'
        WHEN DATEDIFF(DAY, GETDATE(), latest.next_calibration_due) <= 30 THEN 'DUE_30D'
        ELSE 'OK'
    END                             AS iso17025_status,
    DATEDIFF(DAY, GETDATE(), latest.next_calibration_due) AS days_to_due
FROM maintenance.calibration_instruments i
OUTER APPLY (
    SELECT TOP 1 *
    FROM quality.calibration_records r
    WHERE r.instrument_id = i.id AND r.is_active = 1
    ORDER BY r.calibration_date DESC
) latest
WHERE i.is_active = 1;
GO

PRINT 'V593 — vista quality.v_calibration_status creada.';
GO

-- Invariante INV-CAL-VALID: 0 instrumentos OVERDUE en operativa
-- (registro automático en check_invariants.py futuro)

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='593')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('593', 'V593_calibration_records_iso17025.sql', '__V593_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V593 — ISO 17025 §6.4 calibration_records aplicada.';
GO
