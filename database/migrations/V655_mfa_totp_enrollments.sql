-- V655 — MFA TOTP: tabla de enrolamientos (Fase 1 plan excelencia auditable)
-- Sustituye la referencia a dome_iam.mfa_enrollments (tabla que nunca existió en migraciones).
-- Secretos cifrados en reposo (Fernet, clave MFA_ENCRYPTION_KEY). Ver ADR-040.
-- NO APLICADA todavía: requiere revisión y ejecución controlada en PAVER-TEC-6.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V655 START ========';
GO

IF OBJECT_ID('dome_iam.mfa_totp_enrollments', 'U') IS NULL
BEGIN
    CREATE TABLE dome_iam.mfa_totp_enrollments (
        id                UNIQUEIDENTIFIER NOT NULL
                          CONSTRAINT DF_mfa_totp_id DEFAULT NEWID()
                          CONSTRAINT PK_mfa_totp_enrollments PRIMARY KEY,
        -- Sin FK a box00_adn.staff: el tipo de su PK no está verificado en las migraciones del repo.
        staff_id          UNIQUEIDENTIFIER NOT NULL,
        method            VARCHAR(10)      NOT NULL CONSTRAINT DF_mfa_totp_method DEFAULT 'totp',
        secret_encrypted  NVARCHAR(512)    NOT NULL,
        status            VARCHAR(10)      NOT NULL,
        last_counter      BIGINT           NULL,
        failed_attempts   INT              NOT NULL CONSTRAINT DF_mfa_totp_failed DEFAULT 0,
        locked_until      DATETIME2        NULL,
        enrolled_at       DATETIME2        NULL,
        last_verified_at  DATETIME2        NULL,
        revoked_at        DATETIME2        NULL,
        created_at        DATETIME2        NOT NULL CONSTRAINT DF_mfa_totp_created DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_mfa_totp_method CHECK (method = 'totp'),
        CONSTRAINT CK_mfa_totp_status CHECK (status IN ('pending', 'active', 'revoked')),
        CONSTRAINT CK_mfa_totp_failed CHECK (failed_attempts >= 0)
    );
    PRINT 'Tabla dome_iam.mfa_totp_enrollments creada';
END
GO

-- Como máximo un enrolamiento activo por usuario.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_mfa_totp_active_staff'
               AND object_id = OBJECT_ID('dome_iam.mfa_totp_enrollments'))
BEGIN
    CREATE UNIQUE INDEX UX_mfa_totp_active_staff
        ON dome_iam.mfa_totp_enrollments (staff_id)
        WHERE status = 'active';
    PRINT 'Índice UX_mfa_totp_active_staff creado';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_mfa_totp_staff_status'
               AND object_id = OBJECT_ID('dome_iam.mfa_totp_enrollments'))
BEGIN
    CREATE INDEX IX_mfa_totp_staff_status
        ON dome_iam.mfa_totp_enrollments (staff_id, status);
    PRINT 'Índice IX_mfa_totp_staff_status creado';
END
GO

PRINT '======== V655 END ========';
GO
