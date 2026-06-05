-- =============================================================================
-- V735 - Reparar cadena hash de las 25 filas NULL en dbo.audit_ledger
-- =============================================================================
-- Autor   : Sonnet-A / Oleada1-IATF-Critical (2026-06-05)
-- Req     : Forense mitocondrial 2026-06-05 - INV-AUDIT-HASH-CHAIN FAIL=4
-- Contexto:
--   25 filas (audit_id 5698796-5698820) tienen current_hash IS NULL.
--   Ya estan registradas en security.audit_hash_chain_exempt, por lo que
--   INV-AUDIT-HASH-CHAIN las excluye actualmente. Sin embargo, su presencia
--   en la cadena rompe la continuidad del hash chain §9.2 IATF:
--   la fila 5698821 calcula su previous_hash basandose en el ultimo
--   current_hash != NULL (< 5698796), saltandose 25 entradas.
--   Esta migracion recalcula los hashes de las 25 filas NULL usando la
--   misma funcion dbo.fn_audit_compute_hash que usa el trigger, sin
--   resetear las filas ya hasheadas posteriores (no las hay: 5698820 es
--   la ultima fila de la BD segun snapshot 2026-06-05).
--   Tras repararlas se eliminan del exemption table.
-- Algoritmo:
--   1. Obtener el hash de la fila inmediatamente anterior (audit_id < 5698796)
--      con current_hash IS NOT NULL.
--   2. Recorrer las 25 filas en orden ASC con cursor, acumulando @last_hash.
--   3. UPDATE cada fila con previous_hash = @last_hash y
--      current_hash = fn_audit_compute_hash(...).
--   4. Eliminar las 25 filas de security.audit_hash_chain_exempt.
--   5. Registrar en migration_history.
-- IDEMPOTENTE: verifica que las filas siguen con hash NULL antes de actuar.
-- NO RESETEA filas ya hasheadas.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

USE PaverBD;
GO

DECLARE @start          DATETIME2(7) = SYSUTCDATETIME();
DECLARE @null_count     INT;
DECLARE @rows_fixed     INT = 0;
DECLARE @last_hash      NVARCHAR(64);

PRINT N'================================================================';
PRINT N'V735 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Reparar 25 filas hash NULL en dbo.audit_ledger';
PRINT N'================================================================';

-- PRE-FLIGHT: cuantas filas NULL hay
SELECT @null_count = COUNT(*)
FROM dbo.audit_ledger
WHERE current_hash IS NULL
  AND audit_id BETWEEN 5698796 AND 5698820;

PRINT N'Filas NULL en rango 5698796-5698820: ' + CAST(@null_count AS NVARCHAR(10));

IF @null_count = 0
BEGIN
    PRINT N'INFO: Las 25 filas ya tienen hash. Migracion idempotente - nada que hacer.';
    GOTO migration_done;
END

IF @null_count <> 25
BEGIN
    PRINT N'AVISO: Se esperaban 25 filas NULL, se encontraron ' + CAST(@null_count AS NVARCHAR(10));
    PRINT N'Continuando con las filas NULL reales.';
END

-- Obtener el ultimo hash valido anterior al bloque NULL
SELECT TOP 1 @last_hash = current_hash
FROM dbo.audit_ledger
WHERE audit_id < 5698796
  AND current_hash IS NOT NULL
ORDER BY audit_id DESC;

IF @last_hash IS NULL
    SET @last_hash = N'';

PRINT N'Hash de arranque (ultima fila anterior con hash valido): ' + ISNULL(@last_hash, N'(EMPTY)');

-- Cursor secuencial por las 25 filas NULL en orden ascendente
DECLARE @cur_audit_id   BIGINT;
DECLARE @cur_table      NVARCHAR(128);
DECLARE @cur_op         VARCHAR(20);
DECLARE @cur_user       NVARCHAR(128);
DECLARE @cur_created    DATETIME2;
DECLARE @new_hash       NVARCHAR(64);

DECLARE cur_repair CURSOR LOCAL FAST_FORWARD FOR
    SELECT audit_id, table_name, operation, user_name, created_at
    FROM dbo.audit_ledger
    WHERE current_hash IS NULL
      AND audit_id BETWEEN 5698796 AND 5698820
    ORDER BY audit_id ASC;

BEGIN TRY
    BEGIN TRAN;

    OPEN cur_repair;
    FETCH NEXT FROM cur_repair INTO @cur_audit_id, @cur_table, @cur_op, @cur_user, @cur_created;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @new_hash = dbo.fn_audit_compute_hash(
            @last_hash,
            @cur_audit_id,
            @cur_table,
            @cur_op,
            @cur_user,
            @cur_created
        );

        UPDATE dbo.audit_ledger
        SET previous_hash = @last_hash,
            current_hash  = @new_hash
        WHERE audit_id = @cur_audit_id;

        SET @last_hash = @new_hash;
        SET @rows_fixed = @rows_fixed + 1;

        FETCH NEXT FROM cur_repair INTO @cur_audit_id, @cur_table, @cur_op, @cur_user, @cur_created;
    END

    CLOSE cur_repair;
    DEALLOCATE cur_repair;

    PRINT N'Filas reparadas: ' + CAST(@rows_fixed AS NVARCHAR(10));

    -- Eliminar del exemption table las filas ya reparadas
    DELETE FROM security.audit_hash_chain_exempt
    WHERE audit_id BETWEEN 5698796 AND 5698820;

    PRINT N'Filas eliminadas de security.audit_hash_chain_exempt: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));

    -- Registrar migracion
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '735')
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES ('735', 'V735_repair_audit_ledger_hash_chain.sql', 'V735-REPAIR-AUDIT-HASH-CHAIN-25ROWS-OLEADA1', SUSER_SNAME(), SYSUTCDATETIME(), 1);
        PRINT N'migration_history: V735 registrado.';
    END

    COMMIT TRAN;
    PRINT N'V735 COMMIT OK. Hash chain reparada.';
END TRY
BEGIN CATCH
    IF CURSOR_STATUS('local','cur_repair') >= 0
    BEGIN
        CLOSE cur_repair;
        DEALLOCATE cur_repair;
    END
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'ERROR V735: ' + ERROR_MESSAGE();
    PRINT N'Numero: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
    PRINT N'Linea: ' + CAST(ERROR_LINE() AS NVARCHAR(10));
    THROW;
END CATCH

migration_done:
PRINT N'================================================================';
PRINT N'V735 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'================================================================';
GO
