-- V268: tabla auth.webauthn_challenges para persistencia multi-nodo
-- Sustituye dict in-memory del webauthn_real router (Sprint 4)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V268: auth.webauthn_challenges ===';
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name='auth')
    EXEC('CREATE SCHEMA auth AUTHORIZATION dbo');
GO

IF OBJECT_ID('auth.webauthn_challenges') IS NULL
BEGIN
    CREATE TABLE auth.webauthn_challenges (
        challenge_id    NVARCHAR(128) NOT NULL,
        staff_id        UNIQUEIDENTIFIER NULL,
        challenge_b64   NVARCHAR(256) NOT NULL,
        kind            VARCHAR(32) NOT NULL,  -- 'register' | 'authenticate'
        expires_at      DATETIME2 NOT NULL,
        created_at      DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_webauthn_challenges PRIMARY KEY CLUSTERED (challenge_id),
        CONSTRAINT CK_webauthn_kind CHECK (kind IN ('register','authenticate'))
    );
    CREATE INDEX IX_webauthn_challenges_expires ON auth.webauthn_challenges(expires_at);
    CREATE INDEX IX_webauthn_challenges_staff ON auth.webauthn_challenges(staff_id);
    PRINT 'OK: auth.webauthn_challenges creada';
END
ELSE PRINT 'SKIP: ya existe';
GO

-- Cleanup job: borrar challenges expirados (llamar desde worker cada 5 min)
IF OBJECT_ID('auth.sp_cleanup_expired_challenges') IS NOT NULL
    DROP PROCEDURE auth.sp_cleanup_expired_challenges;
GO

CREATE PROCEDURE auth.sp_cleanup_expired_challenges
AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM auth.webauthn_challenges WHERE expires_at < SYSUTCDATETIME();
    SELECT @@ROWCOUNT AS challenges_purged;
END
GO

PRINT 'OK: auth.sp_cleanup_expired_challenges';
PRINT '=== V268 COMPLETADA ===';
GO
