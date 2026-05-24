-- MIGRATION 219: Calibration Results Table & Traceability
-- PROMPT 10: Metrología/Calibración - create calibration_results with full traceability
-- Created: 2026-04-19

USE PaverBD;

-- Step 1: Create calibration_results table
IF NOT EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='calibration_results'
)
BEGIN
    CREATE TABLE maintenance.calibration_results (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        equipment_id UNIQUEIDENTIFIER NOT NULL,
        calibration_date DATETIME2 DEFAULT GETUTCDATE(),
        next_due_date DATETIME2 NOT NULL,
        result_status NVARCHAR(50) NOT NULL,
        technician_id UNIQUEIDENTIFIER,
        serial_number NVARCHAR(100),
        certificate_number NVARCHAR(100),
        calibration_method NVARCHAR(255),
        traceability_path NVARCHAR(MAX),
        measurement_results NVARCHAR(MAX),
        deviation_tolerance DECIMAL(10,4),
        actual_deviation DECIMAL(10,4),
        calibration_cost DECIMAL(12,2),
        created_by UNIQUEIDENTIFIER,
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        modified_by UNIQUEIDENTIFIER,
        modified_at DATETIME2,
        is_active BIT DEFAULT 1,
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Constraints
        CONSTRAINT fk_calibration_equipment
            FOREIGN KEY (equipment_id) REFERENCES engineering.machines(id),
        CONSTRAINT fk_calibration_technician
            FOREIGN KEY (technician_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT chk_result_status
            CHECK (result_status IN ('PASS', 'FAIL', 'CONDITIONAL', 'PENDING')),
        CONSTRAINT chk_next_due
            CHECK (next_due_date > calibration_date)
    );

    -- Indexes
    CREATE INDEX idx_calibration_equipment ON maintenance.calibration_results(equipment_id);
    CREATE INDEX idx_calibration_due_date ON maintenance.calibration_results(next_due_date);
    CREATE INDEX idx_calibration_status ON maintenance.calibration_results(result_status);
    CREATE INDEX idx_calibration_company ON maintenance.calibration_results(company_id);

    PRINT 'calibration_results table created';
END

-- Step 2: Create calibration audit trigger
CREATE TRIGGER maintenance.trg_audit_calibration
ON maintenance.calibration_results
AFTER INSERT, UPDATE
AS
BEGIN
  SET NOCOUNT ON;

  INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
  SELECT
    'CALIBRATION',
    i.id,
    CASE WHEN NOT EXISTS (SELECT 1 FROM maintenance.calibration_results WHERE id = i.id AND created_at < DATEADD(MINUTE, -1, GETUTCDATE()))
      THEN 'INSERT'
      ELSE 'UPDATE'
    END,
    i.created_by,
    GETUTCDATE(),
    CONCAT('Status: ', i.result_status, ' | Deviation: ', CAST(i.actual_deviation AS NVARCHAR), ' | Traceability: ', i.traceability_path),
    i.company_id
  FROM inserted i;
END;

-- Step 3: Create view for equipment overdue calibration
CREATE VIEW maintenance.v_equipment_calibration_due AS
SELECT
  e.id,
  e.name,
  cr.next_due_date,
  cr.result_status,
  DATEDIFF(DAY, CAST(GETUTCDATE() AS DATE), CAST(cr.next_due_date AS DATE)) as days_until_due,
  cr.company_id
FROM engineering.machines e
LEFT JOIN maintenance.calibration_results cr
  ON e.id = cr.equipment_id
  AND cr.is_active = 1
WHERE cr.next_due_date < DATEADD(DAY, 30, GETUTCDATE())
  OR cr.next_due_date IS NULL;

PRINT 'MIGRATION 219 COMPLETED: calibration_results table and traceability created';
