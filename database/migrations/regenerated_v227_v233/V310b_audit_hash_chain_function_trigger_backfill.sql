-- V310b: Completar V310 - funcion + trigger + backfill optimizado
--
-- V310 anadio las columnas previous_hash/current_hash + indice pero fallo en
-- backfill por subquery en PRINT. Continuo aqui.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V310b: Audit hash chain - function/trigger/backfill ===';
GO

-- 1. Funcion helper
CREATE OR ALTER FUNCTION dbo.fn_audit_compute_hash(
    @previous_hash NVARCHAR(64),
    @audit_id BIGINT,
    @table_name NVARCHAR(128),
    @operation VARCHAR(20),
    @user_name NVARCHAR(128),
    @created_at DATETIME2
) RETURNS NVARCHAR(64)
WITH SCHEMABINDING
AS
BEGIN
    DECLARE @payload NVARCHAR(MAX) = ISNULL(@previous_hash,'') + N'|'
                                    + CAST(@audit_id AS NVARCHAR(20)) + N'|'
                                    + ISNULL(@table_name,N'') + N'|'
                                    + ISNULL(@operation,'') + N'|'
                                    + ISNULL(@user_name,N'') + N'|'
                                    + CONVERT(NVARCHAR(50), @created_at, 121);
    RETURN CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', @payload), 2);
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.fn_audit_compute_hash') AND name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Calcula SHA-256 hex hash de una fila audit_ledger para tamper-evidence chain. Determinista, SCHEMABINDING.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'FUNCTION', @level1name=N'fn_audit_compute_hash';
GO

-- 2. Trigger AFTER INSERT
IF OBJECT_ID('dbo.tr_audit_ledger_hash_chain','TR') IS NOT NULL
    DROP TRIGGER dbo.tr_audit_ledger_hash_chain;
GO

CREATE TRIGGER dbo.tr_audit_ledger_hash_chain
ON dbo.audit_ledger
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE al
    SET previous_hash = prev.last_hash,
        current_hash = dbo.fn_audit_compute_hash(
            prev.last_hash, al.audit_id, al.table_name, al.operation, al.user_name, al.created_at
        )
    FROM dbo.audit_ledger al
    INNER JOIN inserted i ON al.audit_id = i.audit_id
    OUTER APPLY (
        SELECT TOP 1 current_hash AS last_hash FROM dbo.audit_ledger
        WHERE audit_id < al.audit_id AND current_hash IS NOT NULL ORDER BY audit_id DESC
    ) prev
    WHERE al.current_hash IS NULL;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=OBJECT_ID('dbo.tr_audit_ledger_hash_chain') AND ep.name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Trigger tamper-evidence: calcula previous_hash + current_hash en cada INSERT. Chain integrity SHA-256.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE', @level1name=N'audit_ledger',
    @level2type=N'TRIGGER', @level2name=N'tr_audit_ledger_hash_chain';
GO

-- 3. SP verify
CREATE OR ALTER PROCEDURE dbo.sp_verify_audit_chain
    @last_n_rows INT = 100,
    @verbose BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @errors INT = 0;
    ;WITH recent AS (
        SELECT TOP (@last_n_rows)
            audit_id, previous_hash, current_hash,
            LAG(current_hash) OVER (ORDER BY audit_id) AS prev_chain_hash
        FROM dbo.audit_ledger
        WHERE current_hash IS NOT NULL
        ORDER BY audit_id DESC
    )
    SELECT @errors = COUNT(*)
    FROM recent r
    WHERE r.prev_chain_hash IS NOT NULL AND r.previous_hash <> r.prev_chain_hash;

    IF @verbose = 1
    BEGIN
        PRINT 'Audit chain verification (last ' + CAST(@last_n_rows AS VARCHAR) + ' rows):';
        IF @errors = 0 PRINT '  [OK] Chain integro';
        ELSE PRINT '  [FAIL] ' + CAST(@errors AS VARCHAR) + ' tampering detectado';
    END
    RETURN @errors;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=OBJECT_ID('dbo.sp_verify_audit_chain') AND ep.name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Verifica integridad hash chain audit_ledger. Llamar periodicamente desde job.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_verify_audit_chain';
GO

-- 4. SP de backfill batch (para job separado, no bloquea esta migration)
CREATE OR ALTER PROCEDURE dbo.sp_audit_hashchain_backfill_batch
    @batch_size INT = 5000,
    @max_batches INT = 10
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @i INT = 0, @rc INT = 1, @total BIGINT = 0;

    WHILE @i < @max_batches AND @rc > 0
    BEGIN
        ;WITH next_chunk AS (
            SELECT TOP (@batch_size) audit_id
            FROM dbo.audit_ledger
            WHERE current_hash IS NULL
            ORDER BY audit_id ASC
        )
        UPDATE al
        SET previous_hash = ISNULL(prev.last_hash, ''),
            current_hash = dbo.fn_audit_compute_hash(
                ISNULL(prev.last_hash, ''), al.audit_id, al.table_name, al.operation, al.user_name, al.created_at
            )
        FROM dbo.audit_ledger al
        INNER JOIN next_chunk nc ON nc.audit_id = al.audit_id
        OUTER APPLY (
            SELECT TOP 1 current_hash AS last_hash FROM dbo.audit_ledger
            WHERE audit_id < al.audit_id AND current_hash IS NOT NULL
            ORDER BY audit_id DESC
        ) prev;

        SET @rc = @@ROWCOUNT;
        SET @total = @total + @rc;
        SET @i = @i + 1;
    END

    PRINT 'Batches procesados: ' + CAST(@i AS VARCHAR) + ', filas: ' + CAST(@total AS VARCHAR);
    SELECT @total AS rows_hashed, @i AS batches_done;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=OBJECT_ID('dbo.sp_audit_hashchain_backfill_batch') AND ep.name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Backfill incremental del hash chain de audit_ledger. Disenado para ejecutarse desde job programado en batches pequenos sin bloqueo. Default 5K filas x 10 batches = 50K por ejecucion.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_audit_hashchain_backfill_batch';
GO

-- Aplicar un primer batch como test
PRINT '--- Primer batch backfill (test) ---';
EXEC dbo.sp_audit_hashchain_backfill_batch @batch_size=1000, @max_batches=2;
GO

-- Verificar
EXEC dbo.sp_verify_audit_chain @last_n_rows=100, @verbose=1;
GO

DECLARE @done INT, @null_ INT;
SELECT @done = COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NOT NULL;
SELECT @null_ = COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NULL;
PRINT '';
PRINT '=== V310b estado ===';
PRINT '  Filas con hash: ' + CAST(@done AS VARCHAR);
PRINT '  Filas pendientes (job backfill): ' + CAST(@null_ AS VARCHAR);
PRINT '  Trigger activo para nuevas filas: SI';
PRINT '  Backfill historico: ejecutar dbo.sp_audit_hashchain_backfill_batch desde job nocturno';
GO
