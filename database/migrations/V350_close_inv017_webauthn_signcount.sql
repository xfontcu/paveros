-- =============================================================================
-- V350: Cierre del invariante INV-017 (WebAuthn anti-clonación)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Objetivo: Activar INV-017 (deshabilitado desde su creacion por deuda V317).
--
-- DIAGNOSTICO PREVIO (verificado contra SSMS):
--   1. La deuda V317 originaria decia "columna sign_count no existe en
--      security.session_signatures". Esto es FALSO en el estado actual:
--      la columna se llama `sign_count_used BIGINT NOT NULL` y existe.
--   2. El trigger `security.trg_ss_signcount_monotonic` (AFTER INSERT)
--      ya implementa la validacion monotonica + rollback si se detecta
--      clonacion + actualizacion de sign_count en biometric_signatures.
--   3. business_invariants.INV-017 tiene is_active=0 y description con
--      texto de deuda obsoleto.
--
-- ACCIONES:
--   A. Verificar precondiciones (columna + trigger habilitado + invariante).
--   B. Actualizar descripcion del invariante reflejando estado real.
--   C. Sustituir verification_query por una que detecta si el trigger
--      pierde proteccion (drop/disable). El propio trigger garantiza que
--      no haya filas violadoras post-INSERT.
--   D. Marcar is_active=1.
--   E. Registrar en migration_history.
--
-- IDEMPOTENCIA: Si V350 ya se aplico (version='350' en migration_history),
-- aborta limpio sin tocar nada.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

BEGIN TRY
    -- Idempotencia
    IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'350')
    BEGIN
        PRINT 'V350 ya aplicada previamente. Saltando.';
        RETURN;
    END

    BEGIN TRANSACTION;

    -- (A) Precondiciones
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('security.session_signatures')
          AND name = 'sign_count_used'
    )
    BEGIN
        RAISERROR('V350 PRECONDICION FALLO: columna security.session_signatures.sign_count_used no existe.', 16, 1);
    END

    IF NOT EXISTS (
        SELECT 1 FROM sys.triggers
        WHERE name = 'trg_ss_signcount_monotonic'
          AND parent_id = OBJECT_ID('security.session_signatures')
    )
    BEGIN
        RAISERROR('V350 PRECONDICION FALLO: trigger security.trg_ss_signcount_monotonic no existe.', 16, 1);
    END

    IF EXISTS (
        SELECT 1 FROM sys.triggers
        WHERE name = 'trg_ss_signcount_monotonic'
          AND parent_id = OBJECT_ID('security.session_signatures')
          AND is_disabled = 1
    )
    BEGIN
        RAISERROR('V350 PRECONDICION FALLO: trigger trg_ss_signcount_monotonic esta deshabilitado.', 16, 1);
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-017')
    BEGIN
        RAISERROR('V350 PRECONDICION FALLO: invariante INV-017 no encontrado.', 16, 1);
    END

    -- (B,C,D) Actualizar invariante
    DECLARE @new_desc NVARCHAR(MAX) = N'sign_count_used de security.session_signatures debe ser estrictamente monotonico creciente respecto a sign_count del credential en security.biometric_signatures (mismo biometric_id). El trigger AFTER INSERT security.trg_ss_signcount_monotonic enforce esta regla: bloquea con RAISERROR + ROLLBACK si la insercion violaria monotonia y actualiza biometric_signatures.sign_count + last_used_at al pasar la validacion. Implementacion: WebAuthn FIDO2 anti-clonacion de credenciales criptograficas. Una credencial clonada presentaria un sign_count menor o igual al ultimo conocido por el authenticator legitimo.';

    DECLARE @new_verif NVARCHAR(MAX) = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name = ''trg_ss_signcount_monotonic'' AND parent_id = OBJECT_ID(''security.session_signatures'') AND is_disabled = 0) THEN 0 ELSE 1 END';

    UPDATE dbo.business_invariants
    SET
        description        = @new_desc,
        verification_query = @new_verif,
        is_active          = 1
    WHERE code = N'INV-017';

    IF @@ROWCOUNT <> 1
    BEGIN
        RAISERROR('V350 ERROR: UPDATE business_invariants no afecto exactamente 1 fila.', 16, 1);
    END

    -- (E) Registrar migracion
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        error_message, created_at, created_by, modified_at, modified_by
    )
    VALUES (
        N'350',
        N'V350_close_inv017_webauthn_signcount.sql',
        N'SHA256_V350_INV017_CLOSE_DEBT',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        NULL,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );

    COMMIT TRANSACTION;
    PRINT 'V350 OK: INV-017 (WebAuthn anti-clonacion) activado. Trigger preexistente sigue enforcing.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @err NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @sev INT = ERROR_SEVERITY();
    DECLARE @st INT = ERROR_STATE();
    RAISERROR(@err, @sev, @st);
END CATCH;
GO

-- =============================================================================
-- VERIFICACION POST-APLICACION (ejecutar manualmente para confirmar):
--
-- 1. Estado del invariante:
--    SELECT code, name, is_active, LEFT(description, 200) AS desc_short
--    FROM dbo.business_invariants WHERE code = 'INV-017';
--    -- Debe devolver is_active = 1 y descripcion nueva.
--
-- 2. Trigger sigue activo:
--    SELECT name, is_disabled FROM sys.triggers
--    WHERE name = 'trg_ss_signcount_monotonic';
--    -- Debe devolver is_disabled = 0.
--
-- 3. Test de anti-clonacion (en STAGING solo, NO en PROD):
--    Insertar una session_signature con sign_count_used <= sign_count actual
--    del biometric. Debe fallar con RAISERROR 'CUPULA: sign_count NO monotonico'.
--
-- 4. Re-ejecutar sp_check_all_invariants:
--    EXEC dbo.sp_check_all_invariants;
--    -- INV-017 debe aparecer entre los checks que pasan.
-- =============================================================================
