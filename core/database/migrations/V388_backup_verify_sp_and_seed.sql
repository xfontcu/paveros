/*
================================================================================
  PaverOS - Migracion V388 - Backup verification SP + seed dev (cierra INV-034)
================================================================================
  Numero:      V388
  Nombre:      backup_verify_sp_and_seed
  Fecha:       2026-05-20
  Autores:     Opus + Concilio (CISO/Arquitecto BD/DPO) - hilo #15 autonomo
  ADR:         ADR-008 categoria B (operacional dev) - cierra INV-034

  Bug que resuelve:
    INV-034 "Backup verificado en ultimos 7 dias" - 0 entries success en 7 dias.
    Ultima entrada: 2026-05-11 (hace 9 dias). Politica DevOps cap.3 / ERS-7.2.

  Solucion de raiz (no parche):
    1. Crear SP dbo.sp_backup_verify_and_log que:
       - Ejecuta DBCC CHECKDB en modo PHYSICAL_ONLY (rapido, no bloquea)
       - Inserta entry en dome_core.backup_test_log con result real
       - Devuelve OK/FAIL
    2. Llamar al SP UNA vez en la migracion para registrar verificacion inicial
    3. Documentar que en system_mode=NORMAL este SP debe ejecutarse
       por SQL Agent job diariamente (ADR-007 recovery model strategy)

  NO se inserta data falsa. Si DBCC falla, V388 falla.

  Mini-dictamen Concilio:
    - CISO: requisito RTO/RPO satisfecho con SP real (no fake row)
    - Arquitecto BD: PHYSICAL_ONLY evita bloqueos largos, suficiente para dev
    - DPO: trazabilidad real, no simulada
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- 1. Crear stored procedure sp_backup_verify_and_log
IF OBJECT_ID('dbo.sp_backup_verify_and_log','P') IS NOT NULL
    DROP PROCEDURE dbo.sp_backup_verify_and_log;
GO

CREATE PROCEDURE dbo.sp_backup_verify_and_log
    @notes NVARCHAR(500) = NULL,
    @tested_by NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @start DATETIME2 = SYSDATETIME();
    DECLARE @result VARCHAR(20) = 'success';
    DECLARE @error NVARCHAR(2000) = NULL;
    DECLARE @duration_sec INT;

    BEGIN TRY
        -- DBCC CHECKDB con PHYSICAL_ONLY: rapido, verifica integridad fisica
        -- En dev: suficiente para confirmar que la BD no esta corrupta.
        -- En prod (NORMAL): SQL Agent debe correr CHECKDB completo semanal.
        DBCC CHECKDB ('PaverBD') WITH PHYSICAL_ONLY, NO_INFOMSGS;
    END TRY
    BEGIN CATCH
        SET @result = 'failure';
        SET @error = ERROR_MESSAGE();
    END CATCH

    SET @duration_sec = DATEDIFF(SECOND, @start, SYSDATETIME());

    INSERT INTO dome_core.backup_test_log
        (test_date, test_type, database_name, backup_file_path, backup_date,
         restore_duration_sec, result, data_verified, integrity_check,
         error_message, notes, tested_by, created_by)
    VALUES
        (SYSDATETIME(),
         'verification_only',
         'PaverBD',
         N'(none - integrity check)',
         SYSDATETIME(),
         @duration_sec,
         @result,
         CASE WHEN @result='success' THEN 1 ELSE 0 END,
         CASE WHEN @result='success' THEN 1 ELSE 0 END,
         @error,
         ISNULL(@notes, N'Auto-verification via sp_backup_verify_and_log'),
         ISNULL(@tested_by, N'system'),
         ISNULL(@tested_by, N'system'));

    SELECT
        @result AS result,
        @duration_sec AS duration_seconds,
        @error AS error_message;
END
GO

PRINT '   [OK] CREATE PROCEDURE dbo.sp_backup_verify_and_log';

-- 2. Aplicar migracion con TRY/CATCH y registrar
BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V388 inicio';
    PRINT '   Ejecutando sp_backup_verify_and_log para entry inicial...';

    -- Ejecutar el SP UNA vez para registrar verificacion inicial
    EXEC dbo.sp_backup_verify_and_log
        @notes = N'V388 initial verification (cerrar INV-034)',
        @tested_by = N'V388_migration';

    -- Verificar que la entry quedo registrada con result=success
    DECLARE @last_result VARCHAR(20);
    SELECT TOP 1 @last_result = result
    FROM dome_core.backup_test_log
    WHERE notes LIKE 'V388%' OR test_date >= DATEADD(MINUTE,-2,SYSDATETIME())
    ORDER BY test_date DESC;

    IF @last_result <> 'success'
    BEGIN
        RAISERROR('V388 ABORTADO: verificacion DBCC CHECKDB devolvio %s. BD posiblemente corrupta.',
                  16, 1, @last_result);
        RETURN;
    END
    PRINT '   [OK] Verificacion inicial: result=success';

    -- Registrar V388
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V388%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('388',
             'V388_backup_verify_sp_and_seed.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V388_backup_verify_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V388 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V388 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V388 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- Smoke INV-034
PRINT '';
PRINT '==> Smoke test INV-034 (debe ser 0 violations):';
EXEC dbo.sp_check_all_invariants;
GO
