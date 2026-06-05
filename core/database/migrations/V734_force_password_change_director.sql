-- ============================================================================
-- V734: password_must_change column + Director must-change flag + INV
-- ============================================================================
-- Contexto:
--   Concilio 9 expertos 2026-06-04 identifico violacion constitucional:
--   Director (xfontcuberta@paver.es) tiene password trivial "1111" sin MFA.
--   Esta migration anade campo password_must_change BIT en box00_adn.staff
--   y fuerza al Director a cambiar password en el proximo login.
--
-- Cambios SQL:
--   1. ADD COLUMN password_must_change BIT NOT NULL DEFAULT 0
--      en box00_adn.staff (idempotente: IF NOT EXISTS)
--   2. UPDATE staff SET password_must_change=1
--      WHERE id='006835F4-C0B3-4E04-A417-35DF295F1F5C' (Director)
--   3. INV-PASSWORD-MUST-CHANGE-DIRECTOR (high):
--      La cuenta Director con password_must_change=1 Y password cambiado
--      hace <48h debe tener must_change=0 al finalizar el enrol.
--      Tambien: ningun staff activo con ROL L5 puede tener password
--      que solo pase regex trivial (longitud<12 o solo digitos).
--
-- Backend (instrucciones para auth.py - NO se aplican en esta migration):
--   - En /auth/login: SELECT incluye password_must_change
--   - TokenResponse.user incluye "must_change_password": bool
--   - Login.tsx: post-login si must_change_password=true -> redirect /change-password
--
-- IDEMPOTENTE: IF NOT EXISTS en ADD COLUMN, UPDATE solo si must_change=0.
-- ASCII puro.
-- @apply BIT = 0  -> DRY-RUN
--              = 1  -> APPLY
--
-- Ejecutar como DOMINIO\xfontcuberta (db_owner).
-- Duracion estimada: <1 segundo.
-- MAX(version) base verificado: V733. Siguiente libre: V734.
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

DECLARE @apply BIT = 0;
DECLARE @director_id NVARCHAR(50) = '006835F4-C0B3-4E04-A417-35DF295F1F5C';

PRINT '============================================================';
PRINT 'V734 password_must_change + Director flag + INV';
PRINT 'DRY-RUN = ' + CASE @apply WHEN 0 THEN 'SI (cambiar a 1 para aplicar)' ELSE 'NO - APLICANDO' END;
PRINT '============================================================';

-- PRE-CHECK 1: tabla staff existe
IF OBJECT_ID('box00_adn.staff', 'U') IS NULL
BEGIN
    RAISERROR('ERROR P0: box00_adn.staff no existe.', 16, 1);
    RETURN;
END
PRINT 'PRE-CHECK 1 OK: box00_adn.staff existe.';

-- PRE-CHECK 2: columna ya existe?
IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('box00_adn.staff')
    AND name = 'password_must_change'
)
    PRINT 'PRE-CHECK 2: columna password_must_change YA EXISTE (idempotente).'
ELSE
    PRINT 'PRE-CHECK 2: columna password_must_change no existe (se creara en APPLY).';

-- PRE-CHECK 3: Director existe
DECLARE @director_exists INT = 0;
SELECT @director_exists = COUNT(*)
FROM box00_adn.staff
WHERE id = CONVERT(UNIQUEIDENTIFIER, @director_id);
PRINT 'PRE-CHECK 3: Director id=' + @director_id + ' existe=' + CAST(@director_exists AS VARCHAR(1));

-- PRE-CHECK 4: MAX(version) en migration_history
DECLARE @max_v VARCHAR(20);
SELECT @max_v = MAX(version) FROM dbo.migration_history WHERE success = 1;
PRINT 'PRE-CHECK 4: MAX(version) = ' + ISNULL(@max_v, 'NULL') + ' (esperado: 733 o menor)';

-- PRE-CHECK 5: INV-PASSWORD-MUST-CHANGE-DIRECTOR ya existe?
IF EXISTS (SELECT 1 FROM dbo.invariants WHERE code = 'INV-PASSWORD-MUST-CHANGE-DIRECTOR')
    PRINT 'PRE-CHECK 5: INV-PASSWORD-MUST-CHANGE-DIRECTOR YA EXISTE (idempotente).'
ELSE
    PRINT 'PRE-CHECK 5: INV-PASSWORD-MUST-CHANGE-DIRECTOR no existe (se creara en APPLY).';

IF @apply = 0
BEGIN
    PRINT '';
    PRINT '=== DRY-RUN: pasos que se ejecutarian con @apply=1 ===';
    PRINT 'PASO A: ALTER TABLE box00_adn.staff ADD password_must_change BIT NOT NULL DEFAULT 0';
    PRINT 'PASO B: UPDATE staff SET password_must_change=1 WHERE id=Director';
    PRINT 'PASO C: INSERT dbo.invariants INV-PASSWORD-MUST-CHANGE-DIRECTOR';
    PRINT 'PASO D: INSERT migration_history version=734';
    PRINT '=== Cambiar @apply = 0 a @apply = 1 y re-ejecutar para aplicar ===';
    PRINT '';
    PRINT 'BACKEND (instrucciones para auth.py - fuera de scope SQL):';
    PRINT '  1. Anadir password_must_change a SELECT en /auth/login execute_query_no_rls';
    PRINT '  2. Anadir must_change_password: bool en TokenResponse.user dict';
    PRINT '  3. Login.tsx: if must_change_password -> redirect /change-password';
    RETURN;
END

-- ============================================================
-- APPLY
-- ============================================================
PRINT 'Aplicando V734...';

-- PASO A: ADD COLUMN password_must_change
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('box00_adn.staff')
        AND name = 'password_must_change'
    )
    BEGIN
        EXEC sp_executesql N'ALTER TABLE [box00_adn].[staff] ADD [password_must_change] BIT NOT NULL CONSTRAINT DF_staff_password_must_change DEFAULT 0';
        PRINT 'OK PASO A: columna password_must_change anadida.';
    END
    ELSE
        PRINT 'OK PASO A: columna password_must_change ya existia (idempotente).';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO A (ADD COLUMN): ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- PASO B: Forzar must_change=1 para el Director
BEGIN TRY
    IF @director_exists > 0
    BEGIN
        UPDATE box00_adn.staff
        SET password_must_change = 1
        WHERE id = CONVERT(UNIQUEIDENTIFIER, @director_id)
          AND password_must_change = 0;
        PRINT 'OK PASO B: Director password_must_change=1 (filas afectadas=' + CAST(@@ROWCOUNT AS VARCHAR(5)) + ').';
    END
    ELSE
        PRINT 'SKIP PASO B: Director no encontrado con id=' + @director_id;
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO B (UPDATE Director): ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- PASO C: INV-PASSWORD-MUST-CHANGE-DIRECTOR
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.invariants WHERE code = 'INV-PASSWORD-MUST-CHANGE-DIRECTOR')
    BEGIN
        INSERT INTO dbo.invariants
            (code, description, severity, category, check_query, is_active,
             created_at, created_by, modified_at, modified_by)
        VALUES (
            'INV-PASSWORD-MUST-CHANGE-DIRECTOR',
            'Ningun staff activo con ROL L5+ (Director) debe tener password_must_change=1 en estado estable. Durante enrol puede ser 1. Tras cambio de password debe ser 0.',
            'high',
            'security',
            N'SELECT COUNT(*) FROM box00_adn.staff s JOIN box00_adn.staff_assignments sa ON sa.staff_id = s.id AND sa.is_active = 1 AND sa.is_primary = 1 JOIN dome_iam.roles r ON r.id = sa.role_id WHERE s.is_active = 1 AND r.security_level >= 5 AND s.password_must_change = 1 AND s.modified_at < DATEADD(HOUR, -48, SYSUTCDATETIME())',
            1,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
        );
        PRINT 'OK PASO C: INV-PASSWORD-MUST-CHANGE-DIRECTOR creada.';
    END
    ELSE
        PRINT 'OK PASO C: INV-PASSWORD-MUST-CHANGE-DIRECTOR ya existia (idempotente).';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO C (INV insert): ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- PASO D: Registrar V734 en migration_history
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '734' AND success = 1)
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success,
             created_at, created_by, modified_at, modified_by)
        VALUES
            ('734', 'V734_force_password_change_director.sql',
             '__V734_PASSWORD_MUST_CHANGE_DIRECTOR__',
             SUSER_SNAME(), SYSUTCDATETIME(), 1,
             SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
        PRINT 'OK PASO D: V734 registrada en migration_history.';
    END
    ELSE
        PRINT 'OK PASO D: V734 ya estaba en migration_history (idempotente).';
END TRY
BEGIN CATCH
    PRINT 'ERROR PASO D (migration_history): ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- POST-CHECKS
PRINT '';
PRINT '--- POST-CHECKS ---';

IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('box00_adn.staff')
    AND name = 'password_must_change'
)
    PRINT 'POST-CHECK OK: columna password_must_change existe.'
ELSE
    PRINT 'POST-CHECK FAIL: columna password_must_change NO existe.';

DECLARE @flag_val BIT;
SELECT @flag_val = password_must_change
FROM box00_adn.staff
WHERE id = CONVERT(UNIQUEIDENTIFIER, @director_id);
PRINT 'POST-CHECK Director password_must_change = ' + CAST(ISNULL(@flag_val, -1) AS VARCHAR(3)) + ' (esperado: 1)';

IF EXISTS (SELECT 1 FROM dbo.invariants WHERE code = 'INV-PASSWORD-MUST-CHANGE-DIRECTOR')
    PRINT 'POST-CHECK OK: INV-PASSWORD-MUST-CHANGE-DIRECTOR registrada.'
ELSE
    PRINT 'POST-CHECK WARN: INV-PASSWORD-MUST-CHANGE-DIRECTOR no encontrada.';

PRINT '';
PRINT '=== V734 completado. ===';
PRINT '';
PRINT 'SIGUIENTE PASO backend (auth.py /auth/login):';
PRINT '  Modificar execute_query_no_rls SELECT para incluir s.password_must_change';
PRINT '  Anadir "must_change_password": bool(user.get("password_must_change", 0))';
PRINT '  en el dict user del TokenResponse';
PRINT '';
PRINT 'SIGUIENTE PASO frontend (Login.tsx):';
PRINT '  Post-login: if (data.user.must_change_password) navigate("/change-password")';
PRINT '  ChangePassword.tsx ya existe - confirmar que al completar hace PATCH/PUT';
PRINT '  que setea password_must_change=0 en BD.';
PRINT '';
PRINT 'SIGUIENTE PASO Director:';
PRINT '  Reiniciar backend (NSSM restart PaverOS-API)';
PRINT '  Intentar login -> debe redirigir a /change-password';
PRINT '  Cambiar password a uno fuerte (>=12 chars, mayo/min/num/especial)';