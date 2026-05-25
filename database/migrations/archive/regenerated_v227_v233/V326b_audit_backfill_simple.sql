-- V326b: Backfill audit hash chain (version simplificada sin CTE no usado)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V326b: Backfill audit (simple) ===';
PRINT 'Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO

CREATE OR ALTER PROCEDURE dbo.sp_audit_hashchain_backfill_batch
    @batch_size INT = 25000,
    @max_batches INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @i INT = 0, @rc INT = 1, @total BIGINT = 0;
    DECLARE @last_hash NVARCHAR(64);

    WHILE @i < @max_batches AND @rc > 0
    BEGIN
        SET @last_hash = NULL;
        SELECT TOP 1 @last_hash = current_hash
        FROM dbo.audit_ledger
        WHERE current_hash IS NOT NULL
          AND audit_id < (SELECT MIN(audit_id) FROM dbo.audit_ledger WHERE current_hash IS NULL)
        ORDER BY audit_id DESC;

        ;WITH chunk AS (
            SELECT TOP (@batch_size)
                audit_id
            FROM dbo.audit_ledger
            WHERE current_hash IS NULL
            ORDER BY audit_id ASC
        )
        UPDATE al
        SET
            al.previous_hash = ISNULL(@last_hash, ''),
            al.current_hash = dbo.fn_audit_compute_hash(
                ISNULL(@last_hash, ''),
                al.audit_id, al.table_name, al.operation, al.user_name, al.created_at
            )
        FROM dbo.audit_ledger al
        INNER JOIN chunk c ON c.audit_id = al.audit_id;

        SET @rc = @@ROWCOUNT;
        SET @total = @total + @rc;
        SET @i = @i + 1;
    END

    PRINT 'Batches: ' + CAST(@i AS VARCHAR) + ', filas: ' + CAST(@total AS VARCHAR);
END;
GO

EXEC dbo.sp_audit_hashchain_backfill_batch @batch_size=50000, @max_batches=20;

DECLARE @hashed BIGINT, @pending BIGINT;
SELECT @hashed = COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NOT NULL;
SELECT @pending = COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NULL;
PRINT '';
PRINT 'Hashed: ' + CAST(@hashed AS VARCHAR);
PRINT 'Pending: ' + CAST(@pending AS VARCHAR);
PRINT 'Fin: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO
