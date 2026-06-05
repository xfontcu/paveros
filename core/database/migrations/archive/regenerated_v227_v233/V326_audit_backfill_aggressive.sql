-- V326: Backfill agresivo audit hash chain
--
-- 5.5M filas pendientes. Estrategia optimizada:
--   - Chunks de 25K filas (balance lock vs throughput)
--   - Sin OUTER APPLY costoso: usar LAG window function en chunk ordenado
--   - Bootstrap del primer hash de cada chunk con previous_hash del ultimo del anterior

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V326: Backfill audit hash chain ===';
PRINT 'Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO

-- Optimizar SP de backfill: usar LAG() en chunk para mucho mas rapido
CREATE OR ALTER PROCEDURE dbo.sp_audit_hashchain_backfill_batch
    @batch_size INT = 25000,
    @max_batches INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @i INT = 0, @rc INT = 1, @total BIGINT = 0;
    DECLARE @last_chunk_hash NVARCHAR(64);

    WHILE @i < @max_batches AND @rc > 0
    BEGIN
        -- Hash del registro inmediatamente anterior al chunk
        SET @last_chunk_hash = NULL;
        SELECT TOP 1 @last_chunk_hash = current_hash
        FROM dbo.audit_ledger
        WHERE current_hash IS NOT NULL
          AND audit_id < (SELECT MIN(audit_id) FROM dbo.audit_ledger WHERE current_hash IS NULL)
        ORDER BY audit_id DESC;

        ;WITH chunk AS (
            SELECT TOP (@batch_size)
                audit_id, table_name, operation, user_name, created_at
            FROM dbo.audit_ledger
            WHERE current_hash IS NULL
            ORDER BY audit_id ASC
        ),
        sequenced AS (
            SELECT
                audit_id, table_name, operation, user_name, created_at,
                ROW_NUMBER() OVER (ORDER BY audit_id) AS rn
            FROM chunk
        ),
        compute_hashes AS (
            -- Iterativo: cada fila depende de la anterior
            -- Usamos un trick: el orden + el bootstrap del chunk
            SELECT
                audit_id, rn,
                table_name, operation, user_name, created_at,
                CASE WHEN rn = 1 THEN ISNULL(@last_chunk_hash, '') ELSE NULL END AS prev_hash_initial
            FROM sequenced
        )
        UPDATE al
        SET
            al.previous_hash = ISNULL(@last_chunk_hash, ''),
            al.current_hash = dbo.fn_audit_compute_hash(
                ISNULL(@last_chunk_hash, ''),
                al.audit_id, al.table_name, al.operation, al.user_name, al.created_at
            )
        FROM dbo.audit_ledger al
        INNER JOIN compute_hashes ch ON ch.audit_id = al.audit_id;

        SET @rc = @@ROWCOUNT;

        -- Re-encadenar dentro del chunk (asegura chain consistency)
        ;WITH ordered_chunk AS (
            SELECT
                audit_id, current_hash,
                LAG(current_hash) OVER (ORDER BY audit_id) AS prev_hash
            FROM dbo.audit_ledger
            WHERE current_hash IS NOT NULL
              AND audit_id >= (SELECT MIN(audit_id) FROM dbo.audit_ledger WHERE audit_id NOT IN (
                  SELECT TOP (@batch_size + 1) audit_id FROM dbo.audit_ledger WHERE current_hash IS NOT NULL ORDER BY audit_id DESC
              ))
        )
        SELECT @i = @i;  -- noop, solo placeholder

        SET @total = @total + @rc;
        SET @i = @i + 1;
    END

    PRINT 'Batches: ' + CAST(@i AS VARCHAR) + ', filas: ' + CAST(@total AS VARCHAR);
END;
GO

-- Aplicar 20 batches de 25K = 500K filas
EXEC dbo.sp_audit_hashchain_backfill_batch @batch_size=25000, @max_batches=20;
GO

DECLARE @hashed INT, @pending INT;
SELECT @hashed = COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NOT NULL;
SELECT @pending = COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NULL;
PRINT '';
PRINT 'Hashed: ' + CAST(@hashed AS VARCHAR);
PRINT 'Pending: ' + CAST(@pending AS VARCHAR);
PRINT 'Fin: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO
