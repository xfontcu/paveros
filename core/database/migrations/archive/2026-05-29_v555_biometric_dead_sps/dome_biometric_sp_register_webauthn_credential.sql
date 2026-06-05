-- Backup pre-V555 DROP - dome_biometric.sp_register_webauthn_credential
-- Date: 2026-05-29
-- Reason: orphan SP, target table never created, 0 callers

-- SP: Register WebAuthn credential
CREATE PROCEDURE dome_biometric.sp_register_webauthn_credential
    @company_id INT,
    @user_id INT,
    @webauthn_id VARCHAR(500),
    @public_key VARBINARY(MAX),
    @public_key_hash CHAR(64),
    @transports VARCHAR(500),
    @attestation_type VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    IF @public_key_hash IS NULL OR LEN(@public_key_hash) != 64
        RAISERROR('Invalid public key hash (must be 64 chars SHA-256)', 16, 1);

    INSERT INTO dome_biometric.fido2_credentials (
        company_id, user_id, webauthn_id, public_key, public_key_hash,
        transports, attestation_type, verified_at
    )
    VALUES (
        @company_id, @user_id, @webauthn_id, @public_key, @public_key_hash,
        @transports, @attestation_type, GETUTCDATE()
    );

    SELECT SCOPE_IDENTITY() AS credential_id;
END;

PRINT '  ƒo. SP: sp_register_webauthn_credential';
PRINT '     - Registers FIDO2/WebAuthn key with SHA-256 public key hash';
PRINT '     - Supports: transports (USB, NFC, BLE), attestation types';
PRINT '     - RLS: company_id enforced, multi-tenant isolation guaranteed';
PRINT '';


