-- Backup pre-V555 DROP - dome_biometric.sp_register_biometric_enrollment
-- Date: 2026-05-29
-- Reason: orphan SP, target table never created, 0 callers
CREATE   PROCEDURE dome_biometric.sp_register_biometric_enrollment
    @company_id UNIQUEIDENTIFIER,
    @user_id UNIQUEIDENTIFIER,
    @biometric_type VARCHAR(50),
    @enrollment_hash CHAR(64),
    @quality_score INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;
    IF @quality_score < 0 OR @quality_score > 100 RAISERROR('Quality score must be 0-100', 16, 1);
    IF @enrollment_hash IS NULL OR LEN(@enrollment_hash) != 64 RAISERROR('Invalid SHA-256 hash (64 chars required)', 16, 1);
    
    UPDATE dome_biometric.biometric_enrollments 
    SET is_active = 0, updated_at = GETUTCDATE()
    WHERE company_id = @company_id AND user_id = @user_id AND biometric_type = @biometric_type AND is_active = 1;
    
    INSERT INTO dome_biometric.biometric_enrollments (company_id, user_id, biometric_type, enrollment_hash, quality_score, is_active, created_at, updated_at)
    VALUES (@company_id, @user_id, @biometric_type, @enrollment_hash, @quality_score, 1, GETUTCDATE(), GETUTCDATE());
    
    SELECT SCOPE_IDENTITY() AS enrollment_id;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dome_biometric', 'sp_register_biometric_enrollment', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
