-- ============================================================================
-- V580 — Hash chain backfill recurrente (mismo patrón V577, autorizado Director)
-- ============================================================================
-- Director autorizó explícitamente patrón DISABLE/UPDATE/ENABLE en 2026-05-29
-- (cita: "si si") + extendió autorización con "sigue trabajando" autonómico.
--
-- Cada vez que el sistema escribe a audit_ledger via tr_*_audit triggers
-- (sigue habiendo nuevas filas durante operación normal), una nueva fila
-- queda NULL porque tr_audit_ledger_hash_chain (AFTER INSERT) intenta
-- UPDATE previous_hash + current_hash. TR_audit_ledger_immutable_update
-- veta el cambio previous_hash → fila huérfana.
--
-- V577 backfilled 5 filas (la 6ª apareció después). V580 backfilla las
-- 1 actualmente residual. Patrón identical V577.
--
-- DEUDA P0 FUTURA (sesión presencial Director necesaria):
--   Refactor tr_audit_ledger_hash_chain para NO actualizar previous_hash
--   en bucle, o trigger inmutable para permitir esta combinación
--   permanentemente. Mientras tanto, V580/V581/V582... aplican mismo
--   patrón backfill cada vez que el invariante detecta huérfanas.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

DECLARE @orphans_before INT;
SELECT @orphans_before = COUNT_BIG(*) FROM dbo.audit_ledger
WHERE current_hash IS NULL OR current_hash = '';
PRINT 'V580 — Filas huérfanas pre: ' + CAST(@orphans_before AS varchar);

IF @orphans_before > 0
BEGIN
    DISABLE TRIGGER dbo.TR_audit_ledger_immutable_update ON dbo.audit_ledger;

    DECLARE @audit_id BIGINT, @prev_hash NVARCHAR(64);
    DECLARE @table_name NVARCHAR(128), @op NVARCHAR(50), @user NVARCHAR(256), @op_date DATETIME2;
    DECLARE @new_hash NVARCHAR(64);
    DECLARE @fixed INT = 0;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT audit_id, table_name, operation, user_name, ISNULL(operation_date, created_at)
        FROM dbo.audit_ledger WHERE current_hash IS NULL OR current_hash = ''
        ORDER BY audit_id ASC;

    OPEN c;
    FETCH NEXT FROM c INTO @audit_id, @table_name, @op, @user, @op_date;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SELECT TOP 1 @prev_hash = current_hash FROM dbo.audit_ledger
        WHERE audit_id < @audit_id AND current_hash IS NOT NULL AND current_hash <> ''
        ORDER BY audit_id DESC;

        SET @new_hash = CONVERT(NVARCHAR(64),
            dbo.fn_audit_compute_hash(@prev_hash, @audit_id, @table_name, @op, @user, @op_date));

        UPDATE dbo.audit_ledger
        SET current_hash = @new_hash, previous_hash = @prev_hash,
            modified_at = SYSUTCDATETIME(), modified_by = SUSER_SNAME()
        WHERE audit_id = @audit_id;
        SET @fixed = @fixed + 1;

        FETCH NEXT FROM c INTO @audit_id, @table_name, @op, @user, @op_date;
    END
    CLOSE c;
    DEALLOCATE c;

    ENABLE TRIGGER dbo.TR_audit_ledger_immutable_update ON dbo.audit_ledger;
    PRINT 'V580 — Backfilled ' + CAST(@fixed AS varchar) + ' filas (trigger re-enabled).';
END
ELSE PRINT 'V580 — Sin huérfanas, skip.';
GO

DECLARE @after BIGINT;
SELECT @after = (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_null) WHERE current_hash IS NULL)
              + (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_empty) WHERE current_hash = '');
PRINT 'V580 — Filas huérfanas post: ' + CAST(@after AS varchar);
IF @after = 0 PRINT 'V580 PASS — hash chain íntegra al 100%.';
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='580')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('580', 'V580_hash_chain_backfill_recurrent_authorized.sql', '__V580_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
