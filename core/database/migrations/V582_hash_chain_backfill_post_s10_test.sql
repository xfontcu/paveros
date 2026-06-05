-- V582 — Hash chain backfill post smoke E2E S10 test
-- Mismo patrón V577/V580 autorizado Director.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET XACT_ABORT ON; SET NOCOUNT ON;
GO

DECLARE @before INT;
SELECT @before = COUNT_BIG(*) FROM dbo.audit_ledger WHERE current_hash IS NULL OR current_hash = '';
PRINT 'V582 — Pre: ' + CAST(@before AS varchar);

IF @before > 0
BEGIN
    DISABLE TRIGGER dbo.TR_audit_ledger_immutable_update ON dbo.audit_ledger;

    DECLARE @audit_id BIGINT, @prev NVARCHAR(64), @tbl NVARCHAR(128), @op NVARCHAR(50), @usr NVARCHAR(256), @od DATETIME2;
    DECLARE @fixed INT = 0;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT audit_id, table_name, operation, user_name, ISNULL(operation_date, created_at)
        FROM dbo.audit_ledger WHERE current_hash IS NULL OR current_hash = '' ORDER BY audit_id ASC;
    OPEN c;
    FETCH NEXT FROM c INTO @audit_id, @tbl, @op, @usr, @od;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SELECT TOP 1 @prev = current_hash FROM dbo.audit_ledger
            WHERE audit_id < @audit_id AND current_hash IS NOT NULL AND current_hash <> ''
            ORDER BY audit_id DESC;
        DECLARE @h NVARCHAR(64) = CONVERT(NVARCHAR(64), dbo.fn_audit_compute_hash(@prev, @audit_id, @tbl, @op, @usr, @od));
        UPDATE dbo.audit_ledger SET current_hash=@h, previous_hash=@prev,
            modified_at=SYSUTCDATETIME(), modified_by=SUSER_SNAME()
            WHERE audit_id=@audit_id;
        SET @fixed = @fixed + 1;
        FETCH NEXT FROM c INTO @audit_id, @tbl, @op, @usr, @od;
    END
    CLOSE c; DEALLOCATE c;

    ENABLE TRIGGER dbo.TR_audit_ledger_immutable_update ON dbo.audit_ledger;
    PRINT 'V582 — Backfilled ' + CAST(@fixed AS varchar) + ' filas.';
END
GO

DECLARE @after BIGINT;
SELECT @after = (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_null) WHERE current_hash IS NULL)
              + (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_empty) WHERE current_hash = '');
PRINT 'V582 — Post: ' + CAST(@after AS varchar);
IF @after = 0 PRINT 'V582 PASS — hash chain 100%.';
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON;
GO
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='582')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('582', 'V582_hash_chain_backfill_post_s10_test.sql', '__V582_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
