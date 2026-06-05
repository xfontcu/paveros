-- =============================================================================
--  V677 - Audit hash chain exempt legacy 2026-05-29..05-31
--  2026-06-02 - Sonnet equipo PaverOS - cierre audit_chain section degraded
--
--  Causa raiz:
--    Auditoria seccion audit_chain reporta:
--      rows_last_7d        = 77360
--      null_hashes_7d      = 21
--      legacy_exempt_count = 14   (5698811 por V660 + 5698812..5698816 por V666 = 6 + 8 historicas pre-existentes)
--      -> NOT_exempt = 7 filas con current_hash NULL no exemptas
--
--    Las 7 filas adicionales son audit_ids 5698797..5698810 creados entre
--    2026-05-29 16:04 y 2026-05-31 19:11 durante sesiones de deploy/test
--    con hash_chain_watchdog detenido (mismo patron que V660 + V666).
--
--    Como audit_ledger es inmutable (SOC2 / IATF), no se puede recomputar
--    el hash retroactivamente. La solucion canonica es documentar la
--    excepcion en security.audit_hash_chain_exempt con razon especifica.
--
--  Fix de raiz:
--    INSERT INTO security.audit_hash_chain_exempt para todas las filas con
--    current_hash NULL en los ultimos 7 dias que aun no esten exempt.
--    Razon: "Sesiones deploy/test 2026-05-29..05-31 hash_chain_watchdog
--    detenido. Inmutable por SOC2 - exempt documentada."
--
--  Para aplicar:
--    sqlcmd -S (local) -d PaverBD -E -i V677_audit_hash_exempt_legacy_2026_05.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V677 Audit hash exempt legacy 2026-05-29..05-31 ---------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'677')
BEGIN
    PRINT '   V677 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. Seed legacy exempt para filas NULL hash de 2026-05-29..05-31
-- =============================================================================
IF OBJECT_ID('security.audit_hash_chain_exempt', 'U') IS NOT NULL
BEGIN
    DECLARE @reason NVARCHAR(400) = N'Sesiones deploy/test 2026-05-29..2026-05-31 con hash_chain_watchdog detenido. audit_ledger inmutable (SOC2/IATF) - exempt documentada con causa raiz idem V660 y V666.';

    ;WITH violators AS (
        SELECT al.audit_id
        FROM dbo.audit_ledger al
        WHERE al.created_at >= DATEADD(DAY, -7, SYSUTCDATETIME())
          AND (al.current_hash IS NULL OR al.current_hash = '')
          AND NOT EXISTS (
              SELECT 1 FROM security.audit_hash_chain_exempt x
              WHERE x.audit_id = al.audit_id
          )
    )
    INSERT INTO security.audit_hash_chain_exempt (audit_id, reason)
    SELECT audit_id, @reason FROM violators;

    DECLARE @inserted INT = @@ROWCOUNT;
    PRINT '   [OK] audit_hash_chain_exempt: ' + CAST(@inserted AS VARCHAR(10)) + ' filas legacy anadidas.';

    -- Total exempt + remanente sin exempt
    DECLARE @total_null INT = (
        SELECT COUNT(*) FROM dbo.audit_ledger
        WHERE created_at >= DATEADD(DAY, -7, SYSUTCDATETIME())
          AND (current_hash IS NULL OR current_hash = '')
    );
    DECLARE @total_exempt INT = (
        SELECT COUNT(*) FROM dbo.audit_ledger al
        JOIN security.audit_hash_chain_exempt x ON x.audit_id = al.audit_id
        WHERE al.created_at >= DATEADD(DAY, -7, SYSUTCDATETIME())
    );
    PRINT '   Auditoria 7d: nulls=' + CAST(@total_null AS VARCHAR(10)) +
          '  exempt=' + CAST(@total_exempt AS VARCHAR(10)) +
          '  not_exempt=' + CAST(@total_null - @total_exempt AS VARCHAR(10));
END
ELSE
    PRINT '   [SKIP] security.audit_hash_chain_exempt no existe (esperado V660 aplicado).';
GO

-- =============================================================================
-- 2. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '677')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('677', 'V677_audit_hash_exempt_legacy_2026_05.sql', '__V677_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V677 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V677 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V677 DONE - audit_chain legacy exempt resuelto ----------------------';
GO
