/*
================================================================================
  PaverOS - Migracion V384 - Drop SPs obsoletos QI residuales
================================================================================
  Numero:      V384
  Nombre:      drop_obsolete_qi_residuals
  Fecha:       2026-05-19
  Autores:     Opus + Concilio (dictamen analisis residuales V383)
  ADR:         ADR-008.2.1-residuales-qi-bugs-funcionales

  Alcance:
    Drop de 2 SPs residuales V383 que son codigo obsoleto:
      1. dbo.sp_load_test_single_company - test/benchmark con tipos INT obsoletos
         (BD real usa UUID, no se usaba)
      2. dbo.sp_set_rls_context - RLS legacy con tipos INT.
         RLS real implementado via set_dome_session_context en Python +
         SessionContextMiddleware. Este SP no se llama desde el codigo.

    Los 3 residuales restantes (credit_cards, webauthn) quedan documentados
    en ADR-008.2.1 para resolucion futura (PCI-DSS, WebAuthn = sensibles).

  Verificacion previa:
    - sp_load_test_single_company: no aparece en grep del backend
    - sp_set_rls_context: no aparece en grep del backend (RLS via Python)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V384 Drop obsoletos QI residuales: inicio';

    -- 1. dbo.sp_load_test_single_company (SP test/benchmark obsoleto)
    IF OBJECT_ID('dbo.sp_load_test_single_company', 'P') IS NOT NULL
    BEGIN
        DROP PROCEDURE dbo.sp_load_test_single_company;
        PRINT '   [OK] DROP dbo.sp_load_test_single_company';
    END
    ELSE PRINT '   [SKIP] dbo.sp_load_test_single_company ya no existe';

    -- 2. dbo.sp_set_rls_context (RLS legacy, reemplazado por Python)
    IF OBJECT_ID('dbo.sp_set_rls_context', 'P') IS NOT NULL
    BEGIN
        DROP PROCEDURE dbo.sp_set_rls_context;
        PRINT '   [OK] DROP dbo.sp_set_rls_context';
    END
    ELSE PRINT '   [SKIP] dbo.sp_set_rls_context ya no existe';

    -- 3. Verificar QI=0 final restante
    DECLARE @restantes INT = (
        SELECT COUNT(*) FROM sys.sql_modules
        WHERE uses_quoted_identifier = 0
          AND OBJECT_SCHEMA_NAME(object_id) NOT IN ('sys','dome_sentry')
    );

    PRINT CONCAT('   QI=0 restantes tras V384: ', @restantes);
    IF @restantes = 3
        PRINT '   [OK] Esperado: 3 residuales sensibles (credit_cards, webauthn x2) documentados en ADR-008.2.1';

    -- Registrar
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V384%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('384',
             'V384_drop_obsolete_qi_residuals.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V384_drop_obsolete_qi_residuals_2026-05-19'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V384 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V384 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V384 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
