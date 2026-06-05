-- Backup pre-V555 DROP - dome_biometric.sp_verify_biometric_match
-- Date: 2026-05-29
-- Reason: orphan SP, target table never created, 0 callers

-- SP: Verify biometric match (authentication)
CREATE PROCEDURE dome_biometric.sp_verify_biometric_match
    @company_id INT,
    @user_id INT,
    @biometric_type VARCHAR(50),
    @match_vector VARBINARY(MAX),
    @match_hash CHAR(64)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP 1
        enrollment_id,
        quality_score,
        enrollment_date,
        CASE WHEN @match_hash = enrollment_hash THEN 1 ELSE 0 END AS hash_match
    FROM dome_biometric.biometric_enrollments
    WHERE company_id = @company_id
        AND user_id = @user_id
        AND biometric_type = @biometric_type
        AND is_active = 1
        AND is_primary = 1
    ORDER BY quality_score DESC;
END;

PRINT '  ƒo. SP: sp_verify_biometric_match';
PRINT '     - Authenticates user via biometric (hash-based comparison)';
PRINT '     - Parameterized: @company_id, @user_id, @match_hash';
PRINT '     - Returns: Enrollment info + hash match result (1=match, 0=no match)';
PRINT '';


