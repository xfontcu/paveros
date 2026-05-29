-- Backup pre-V555 DROP - dbo.sp_list_biometric_credentials
-- Date: 2026-05-29
-- Reason: orphan SP, target table never created, 0 callers

CREATE PROCEDURE sp_list_biometric_credentials @staff_id UNIQUEIDENTIFIER
AS BEGIN
    SELECT credential_id, credential_type, transports, created_at, last_used, is_active,
           CASE WHEN is_active = 1 THEN 'ACTIVE' ELSE 'REVOKED' END AS status
    FROM dome_iam.biometric_credentials WHERE staff_id = @staff_id ORDER BY created_at DESC
END

