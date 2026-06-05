-- ============================================================================
-- V734b: FIX V734 - usar sp_executesql para PASO B (compile-time deferral)
-- ============================================================================
-- V734 fallo porque SQL Server compila el batch entero antes de ejecutar.
-- PASO A (ADD COLUMN password_must_change) y PASO B (UPDATE usando la columna)
-- en mismo batch -> al compilar PASO B la columna NO existe aun -> error 207.
--
-- Fix V734b: envolver PASO B y PASO C en sp_executesql N'...' para deferral
-- de compilacion (se compila solo en runtime, despues de PASO A).
--
-- Idempotente. @apply=0 DRY-RUN default.
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET QUOTED_IDENTIFIER ON;

DECLARE @apply BIT = 0;
DECLARE @director_id NVARCHAR(50) = '006835F4-C0B3-4E04-A417-35DF295F1F5C';

PRINT '============================================================';
PRINT 'V734b force_password_change_director (compile-time fix)';
PRINT 'DRY-RUN = ' + CASE @apply WHEN 0 THEN 'SI' ELSE 'NO - APLICANDO' END;
PRINT '============================================================';

-- PRE-CHECK director existe
DECLARE @director_exists INT;
SELECT @director_exists = COUNT(*) FROM box00_adn.staff WHERE id = CONVERT(UNIQUEIDENTIFIER, @director_id);
PRINT 'PRE-CHECK: Director encontrado = ' + CAST(@director_exists AS VARCHAR(5));

IF @apply = 0
BEGIN
    PRINT '';
    PRINT '=== DRY-RUN: PASO A ADD COLUMN + PASO B sp_executesql UPDATE + PASO C INV ===';
    RETURN;
END

PRINT 'Aplicando V734b...';

-- PASO A: ADD COLUMN (mismo que V734 - idempotente)
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('box00_adn.staff') AND name = 'password_must_change'
    )
    BEGIN
        EXEC sp_executesql N'ALTER TABLE [box00_adn].[staff] ADD [password_must_change] BIT NOT NULL CONSTRAINT DF_staff_password_must_change DEFAULT 0';
        PRINT 'OK PASO A: columna password_must_change anadida.';
    END
    ELSE
        PRINT 'OK PASO A: columna password_must_change ya existia.';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO A: ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- PASO B: UPDATE Director - via sp_executesql para deferral compile-time
BEGIN TRY
    IF @director_exists > 0
    BEGIN
        DECLARE @sql_update NVARCHAR(MAX) = N'UPDATE box00_adn.staff SET password_must_change = 1 WHERE id = @did AND password_must_change = 0';
        DECLARE @rc INT;
        EXEC sp_executesql @sql_update, N'@did UNIQUEIDENTIFIER', @did = @director_id;
        SET @rc = @@ROWCOUNT;
        PRINT 'OK PASO B: Director password_must_change=1 (rowcount=' + CAST(@rc AS VARCHAR(5)) + ').';
    END
    ELSE
        PRINT 'SKIP PASO B: Director no encontrado.';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO B: ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- PASO C: registro migration_history
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '734b' AND success = 1)
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('734b', 'V734b_force_password_change_director.sql', '__V734B_PASSWORD_MUST_CHANGE__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
        PRINT 'OK PASO C: V734b registrada en migration_history.';
    END
    ELSE
        PRINT 'OK PASO C: V734b ya estaba en migration_history.';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO C: ' + ERROR_MESSAGE();
    THROW;
END CATCH

PRINT '';
PRINT '=== V734b completado ===';
PRINT 'Backend ya leera password_must_change en /auth/login (auth.py editado por Opus).';
PRINT 'Frontend Login.tsx: si user.must_change_password=true -> redirect /change-password';
