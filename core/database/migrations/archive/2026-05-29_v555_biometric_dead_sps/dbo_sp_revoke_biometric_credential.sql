-- Backup pre-V555 DROP - dbo.sp_revoke_biometric_credential
-- Date: 2026-05-29
-- Reason: orphan SP, target table never created, 0 callers

CREATE PROCEDURE sp_revoke_biometric_credential @credential_id UNIQUEIDENTIFIER, @revoked_by UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRANSACTION
    DECLARE @staff_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER
    SELECT @staff_id = staff_id, @company_id = company_id FROM dome_iam.biometric_credentials WHERE credential_id = @credential_id
    UPDATE dome_iam.biometric_credentials SET is_active = 0, deleted_at = GETDATE(), public_key = NULL, modified_by = @revoked_by, modified_at = GETDATE() WHERE credential_id = @credential_id
    INSERT INTO dbo.biometric_audit_log (staff_id, company_id, credential_id, event_type, result) VALUES (@staff_id, @company_id, @credential_id, 'REVOKE', 'SUCCESS')
    COMMIT TRANSACTION
END

