-- Backup pre-V555 DROP - dbo.sp_verify_biometric_assertion
-- Date: 2026-05-29
-- Reason: orphan SP, target table never created, 0 callers

CREATE   PROCEDURE sp_verify_biometric_assertion
    @credential_id UNIQUEIDENTIFIER, @old_sign_count BIGINT, @new_sign_count BIGINT,
    @ip_address VARCHAR(45), @device_info VARCHAR(500), @request_duration_ms INT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRANSACTION
    DECLARE @staff_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER
    SELECT @staff_id = staff_id, @company_id = company_id FROM dome_iam.biometric_credentials
    WHERE credential_id = @credential_id AND is_active = 1
    IF @new_sign_count <= @old_sign_count
    BEGIN
        INSERT INTO dbo.biometric_audit_log (staff_id, company_id, credential_id, event_type, result, failure_reason, sign_count_old, sign_count_new, ip_address, device_info, request_duration_ms)
        VALUES (@staff_id, @company_id, @credential_id, 'CLONING_ATTEMPT', 'FAILED', 'sign_count_did_not_increment', @old_sign_count, @new_sign_count, @ip_address, @device_info, @request_duration_ms)
        ROLLBACK TRANSACTION
        RAISERROR('Biometric credential cloning detected', 16, 1)
        RETURN
    END
    UPDATE dome_iam.biometric_credentials SET sign_count = @new_sign_count, last_used = GETDATE(), last_ip_address = @ip_address WHERE credential_id = @credential_id
    INSERT INTO dbo.biometric_audit_log (staff_id, company_id, credential_id, event_type, result, sign_count_old, sign_count_new, ip_address, device_info, request_duration_ms)
    VALUES (@staff_id, @company_id, @credential_id, 'AUTHENTICATE', 'SUCCESS', @old_sign_count, @new_sign_count, @ip_address, @device_info, @request_duration_ms)
    COMMIT TRANSACTION
    SELECT @staff_id AS staff_id, @company_id AS company_id
END

