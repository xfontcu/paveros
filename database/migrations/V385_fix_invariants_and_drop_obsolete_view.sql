/*
================================================================================
  PaverOS - Migracion V385 - Fix invariantes INV-036 + drop view obsoleta
================================================================================
  Numero:      V385
  Nombre:      fix_invariants_and_drop_obsolete_view
  Fecha:       2026-05-19
  Autores:     Opus + Concilio (analisis barrido bugs sesion 2026-05-19)
  ADR:         ADR-008 (epica BD Perfecta) accion A1 + sub-accion ADR-008.2.1

  Bugs que resuelve:
    1. INV-036 ERROR "El nombre de columna 'cvv' no es valido"
       - La tabla dome_sec.customer_credit_cards NO tiene columna 'cvv'
       - Solo card_number / card_number_encrypted / card_number_last4
       - Query del invariante asume schema obsoleto
       - Fix: ajustar verification_query a columnas reales

    2. dome_sec.v_customer_credit_cards_decrypted (residual QI=0 V383)
       - View asume columnas cvv y cvv_encrypted que NO existen
       - 0 referencias en backend (grep verificado)
       - DROP: cuando se necesite, recrear con schema actual

  Alcance:
    - DROP VIEW dome_sec.v_customer_credit_cards_decrypted
    - UPDATE dbo.business_invariants WHERE code='INV-036' SET verification_query
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V385 inicio';

    -- 1. DROP v_customer_credit_cards_decrypted (obsoleta, sin uso)
    IF OBJECT_ID('dome_sec.v_customer_credit_cards_decrypted', 'V') IS NOT NULL
    BEGIN
        DROP VIEW dome_sec.v_customer_credit_cards_decrypted;
        PRINT '   [OK] DROP VIEW dome_sec.v_customer_credit_cards_decrypted';
    END
    ELSE PRINT '   [SKIP] view no existe';

    -- 2. Fix INV-036: quitar referencia a cvv (no existe en schema actual)
    UPDATE dbo.business_invariants
    SET verification_query =
        'SELECT COUNT(*) FROM dome_sec.customer_credit_cards '
      + 'WHERE card_number IS NOT NULL '
      + 'AND customer_name NOT LIKE ''%AEGIS%'' '
      + 'AND customer_name NOT LIKE ''%TRAP%'''
    WHERE code = 'INV-036';
    PRINT '   [OK] INV-036 query corregida (sin referencia a cvv)';

    -- 3. Smoke test INV-036 con la nueva query
    DECLARE @qry NVARCHAR(MAX) = (SELECT verification_query FROM dbo.business_invariants WHERE code = 'INV-036');
    DECLARE @r TABLE (v INT);
    INSERT INTO @r EXEC sp_executesql @qry;
    DECLARE @violations INT = (SELECT TOP 1 v FROM @r);
    PRINT CONCAT('   [SMOKE INV-036] violations=', @violations);

    -- 4. Registrar V385
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V385%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('385',
             'V385_fix_invariants_and_drop_obsolete_view.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V385_fix_invariants_2026-05-19'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V385 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V385 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V385 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
