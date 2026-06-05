-- ══════════════════════════════════════════════════════════════════════════════
-- GRUPO 4-6 FIXES: MIGRACIONES AUXILIARES (2026-10-27)
-- ══════════════════════════════════════════════════════════════════════════════
-- Creación de 2 tablas para soportar FIXES MEJORADOS:
-- 1. rrhh.biometric_decode_attempts — Tracking retry logic para biometric template decode
-- 2. rrhh.pii_decryption_failures — Tracking PII decryption failures para RRHH review
-- ══════════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- TABLE 1: rrhh.biometric_decode_attempts
-- Purpose: Tracks failed biometric template decode attempts per employee per day
-- Usage: Limit retries to 3 per day, escalate after 3 failures
-- ══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'rrhh' AND TABLE_NAME = 'biometric_decode_attempts')
BEGIN
    CREATE TABLE rrhh.biometric_decode_attempts (
        employee_id VARCHAR(36) NOT NULL,
        error_msg VARCHAR(200),
        timestamp DATETIME DEFAULT GETDATE(),

        -- Constraints
        CONSTRAINT PK_biometric_decode_attempts PRIMARY KEY (employee_id, timestamp),
        CONSTRAINT FK_biometric_decode_emp FOREIGN KEY (employee_id) REFERENCES rrhh.empleados(id)
    );

    -- Index untuk fast query by date
    CREATE INDEX IX_biometric_decode_date ON rrhh.biometric_decode_attempts(employee_id, CAST(timestamp AS DATE));

    PRINT 'TABLE CREATED: rrhh.biometric_decode_attempts';
END
ELSE
BEGIN
    PRINT 'TABLE EXISTS: rrhh.biometric_decode_attempts (skipped)';
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- TABLE 2: rrhh.pii_decryption_failures
-- Purpose: Tracks PII decryption failures for RRHH manager review
-- Usage: Alert RRHH when PII cannot be decrypted, mark for manual review
-- ══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'rrhh' AND TABLE_NAME = 'pii_decryption_failures')
BEGIN
    CREATE TABLE rrhh.pii_decryption_failures (
        failure_id VARCHAR(36) DEFAULT NEWID() PRIMARY KEY,
        employee_id VARCHAR(36) NOT NULL,
        failure_reason VARCHAR(200),
        masked_at DATETIME DEFAULT GETDATE(),
        status VARCHAR(30) DEFAULT 'NEEDS_RRHH_REVIEW',  -- NEEDS_RRHH_REVIEW, IN_REVIEW, RESOLVED
        reviewed_at DATETIME NULL,
        reviewed_by VARCHAR(36) NULL,
        resolution_notes VARCHAR(500) NULL,

        -- Constraints
        CONSTRAINT FK_pii_failure_emp FOREIGN KEY (employee_id) REFERENCES rrhh.empleados(id),
        CONSTRAINT FK_pii_failure_reviewer FOREIGN KEY (reviewed_by) REFERENCES rrhh.empleados(id),
        CONSTRAINT CK_pii_failure_status CHECK (status IN ('NEEDS_RRHH_REVIEW', 'IN_REVIEW', 'RESOLVED'))
    );

    -- Index for RRHH queries
    CREATE INDEX IX_pii_failure_status ON rrhh.pii_decryption_failures(status, masked_at DESC);
    CREATE INDEX IX_pii_failure_emp ON rrhh.pii_decryption_failures(employee_id);

    PRINT 'TABLE CREATED: rrhh.pii_decryption_failures';
END
ELSE
BEGIN
    PRINT 'TABLE EXISTS: rrhh.pii_decryption_failures (skipped)';
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- VERIFICATION QUERIES
-- ══════════════════════════════════════════════════════════════════════════════

-- Verify tables exist
SELECT 'biometric_decode_attempts' AS table_name, COUNT(*) as column_count
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'rrhh' AND TABLE_NAME = 'biometric_decode_attempts'

UNION ALL

SELECT 'pii_decryption_failures' AS table_name, COUNT(*) as column_count
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'rrhh' AND TABLE_NAME = 'pii_decryption_failures';

-- Verify indexes
PRINT '';
PRINT 'Biometric decode attempts indexes:';
SELECT name FROM sys.indexes WHERE object_id = OBJECT_ID('rrhh.biometric_decode_attempts');

PRINT '';
PRINT 'PII decryption failures indexes:';
SELECT name FROM sys.indexes WHERE object_id = OBJECT_ID('rrhh.pii_decryption_failures');

PRINT '';
PRINT '✅ MIGRATION COMPLETE: Tablas auxiliares creadas correctamente';
GO
