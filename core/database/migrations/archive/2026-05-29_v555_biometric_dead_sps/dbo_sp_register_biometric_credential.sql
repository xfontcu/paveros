-- Backup pre-V555 DROP - dbo.sp_register_biometric_credential
-- Date: 2026-05-29
-- Reason: orphan SP, target table never created, 0 callers

CREATE PROCEDURE sp_register_biometric_credential
    @staff_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER, @public_key VARBINARY(MAX),
    @credential_type VARCHAR(50), @transports VARCHAR(255), @created_by UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRANSACTION
    DECLARE @credential_id UNIQUEIDENTIFIER = NEWID()
    INSERT INTO dome_iam.biometric_credentials (credential_id, staff_id, company_id, public_key, credential_type, transports, created_by)
    VALUES (@credential_id, @staff_id, @company_id, @public_key, @credential_type, @transports, @created_by)
    INSERT INTO dbo.biometric_audit_log (staff_id, company_id, credential_id, event_type, result)
    VALUES (@staff_id, @company_id, @credential_id, 'ENROLL', 'SUCCESS')
    COMMIT TRANSACTION
    SELECT @credential_id AS credential_id
END

