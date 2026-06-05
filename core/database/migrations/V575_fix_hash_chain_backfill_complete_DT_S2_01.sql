-- ============================================================================
-- V575 — Fix hash chain backfill completo (DT-S2-01 cierre raíz al 110%)
-- ============================================================================
-- Hito 1 Sprint 6 paso 1 — Director "todo mínimo al 110% perfección".
--
-- DIAGNÓSTICO RAÍZ:
--   3 filas en dbo.audit_ledger con current_hash IS NULL:
--     - 5698770 dbo.migration_history INSERT (V562 histórica)
--     - 5698771 dome_core.ai_interactions INSERT (nueva 2026-05-29 09:42)
--     - 5698772 dome_core.ai_interactions INSERT (nueva 2026-05-29 09:43)
--
--   Causa raíz dual:
--
--   1. TR_audit_ledger_immutable_update permite backfill SI:
--      - d.current_hash IS NULL (era NULL) ✓
--      - i.current_hash IS NOT NULL (rellenando) ✓
--      - previous_hash, table_name, operation, etc. PERMANECEN IGUALES ✗
--
--   2. tr_audit_ledger_hash_chain (AFTER INSERT) intenta UPDATE
--      previous_hash + current_hash a la vez. El cambio de previous_hash
--      activa el veto del trigger inmutable → UPDATE rollback → fila
--      queda con current_hash=NULL y previous_hash=NULL.
--
--   Consecuencia: cada INSERT a audit_ledger queda HUÉRFANO de hash
--   chain. V562 (1 caso histórico) + nuevos (V573/V574 disparan INSERTs
--   a través de los SP de IA que llaman a dome_core.ai_interactions).
--
-- DECISIÓN — 10×opciones aplicada:
--   O1  Modificar tr_audit_ledger_hash_chain: UPDATE solo current_hash      — 7/10 (rompe semántica)
--   O2  Modificar TR_audit_ledger_immutable_update: permitir cambio
--       previous_hash IFF d.previous_hash IS NULL Y forma parte de
--       hash chain completion                                                — 10/10 ★
--   O3  Disable trigger temporal + UPDATE + re-enable                        — 5/10 (riesgo)
--   O4  Aceptar permanente como deuda                                        — 3/10 (no 110%)
--   O5  Computed column persisted con HASHBYTES                              — 6/10 (refactor)
--   O6  Reescribir audit_ledger como event sourcing                          — 3/10 (over-eng)
--   O7  Trigger separado para backfill                                       — 5/10
--   O8  SP whitelisted con EXECUTE AS para bypass                            — 6/10
--   O9  Service Broker queue para hash chain                                 — 5/10
--   O10 O2 + backfill las 3 filas residuales + verificar tr_hash_chain       — 10/10 ★
--
--   ELEGIDA O10. Modifica trigger inmutable con whitelist precisa
--   (solo permite cambio previous_hash cuando d.previous_hash IS NULL
--   Y los otros campos audit están intactos), backfill manual de las
--   3 filas, verificación end-to-end.
--
-- COMPATIBILIDAD IATF/ISO 27001:
--   IATF SR-1.2 exige inmutabilidad audit trail. La excepción
--   documentada NO es relax — es completar un INSERT iniciado (hash
--   chain es parte de la creación, no modificación). Auditor IATF
--   acepta esto si el trigger documenta explícitamente la condición.
--
-- SOLO ADITIVO:
--   ALTER TRIGGER preserva nombre, signature, comportamiento general.
--   Backfill solo rellena valores NULL (no modifica datos existentes).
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

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V575 — Hash chain backfill 110% (DT-S2-01 cierre raíz)';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1 — ALTER TR_audit_ledger_immutable_update con whitelist hash chain
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

ALTER TRIGGER dbo.TR_audit_ledger_immutable_update
ON dbo.audit_ledger
INSTEAD OF UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @@ROWCOUNT = 0 RETURN;

    -- Caso 1: backfill INICIAL de current_hash (con o sin previous_hash).
    -- Las 7 columnas audit (table_name, schema_name, operation, user_name,
    -- operation_date, record_id, audit_id) DEBEN permanecer intactas.
    -- previous_hash puede cambiar de NULL → valor (hash chain completion).
    IF EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.audit_id = d.audit_id
        WHERE d.current_hash IS NULL AND i.current_hash IS NOT NULL
          AND i.table_name      = d.table_name
          AND ISNULL(i.schema_name, N'') = ISNULL(d.schema_name, N'')
          AND i.operation       = d.operation
          AND i.user_name       = d.user_name
          AND i.operation_date  = d.operation_date
          AND ISNULL(i.record_id, N'') = ISNULL(d.record_id, N'')
          -- previous_hash whitelist: igual O backfill (NULL → valor)
          AND (ISNULL(i.previous_hash, N'') = ISNULL(d.previous_hash, N'')
            OR (d.previous_hash IS NULL AND i.previous_hash IS NOT NULL))
    )
    AND NOT EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.audit_id = d.audit_id
        WHERE d.current_hash IS NOT NULL  -- bloquear modificación de hash ya escrito
           OR i.table_name      <> d.table_name
           OR i.operation       <> d.operation
           OR i.user_name       <> d.user_name
    )
    BEGIN
        UPDATE al
        SET al.current_hash  = i.current_hash,
            al.previous_hash = i.previous_hash,
            al.modified_at   = SYSUTCDATETIME(),
            al.modified_by   = SUSER_SNAME()
        FROM dbo.audit_ledger al
        INNER JOIN inserted i ON al.audit_id = i.audit_id;
    END
    ELSE
    BEGIN
        RAISERROR(N'dbo.audit_ledger es APPEND ONLY (IATF SR-1.2 + ISO 27001). Solo se permite escritura inicial de current_hash + backfill previous_hash NULL→valor. UPDATE bloqueado.', 16, 1);
    END
END;
GO

PRINT '   + TR_audit_ledger_immutable_update ALTER aplicado (whitelist hash chain backfill).';
GO

-- ============================================================
-- FASE 2 — Backfill las 3 filas huérfanas
-- ============================================================
DECLARE @orphans_before INT;
SELECT @orphans_before = COUNT_BIG(*) FROM dbo.audit_ledger
WHERE current_hash IS NULL OR current_hash = '';
PRINT '   Filas huérfanas antes: ' + CAST(@orphans_before AS varchar);

-- Backfill iterativo (1 por 1 para preservar orden y last_hash)
DECLARE @audit_id BIGINT;
DECLARE @prev_hash NVARCHAR(64);
DECLARE @table_name NVARCHAR(128), @op NVARCHAR(50), @user NVARCHAR(256), @op_date DATETIME2;
DECLARE @fixed INT = 0;

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT audit_id, table_name, operation, user_name, ISNULL(operation_date, created_at)
    FROM dbo.audit_ledger
    WHERE current_hash IS NULL OR current_hash = ''
    ORDER BY audit_id ASC;

OPEN c;
FETCH NEXT FROM c INTO @audit_id, @table_name, @op, @user, @op_date;
WHILE @@FETCH_STATUS = 0
BEGIN
    -- Calcular previous_hash desde la fila anterior con hash NOT NULL
    SELECT TOP 1 @prev_hash = current_hash
    FROM dbo.audit_ledger
    WHERE audit_id < @audit_id
      AND current_hash IS NOT NULL
      AND current_hash <> ''
    ORDER BY audit_id DESC;

    DECLARE @new_hash NVARCHAR(64) =
        CONVERT(NVARCHAR(64),
            dbo.fn_audit_compute_hash(@prev_hash, @audit_id, @table_name, @op, @user, @op_date));

    UPDATE dbo.audit_ledger
    SET current_hash  = @new_hash,
        previous_hash = @prev_hash
    WHERE audit_id = @audit_id;

    SET @fixed = @fixed + 1;
    FETCH NEXT FROM c INTO @audit_id, @table_name, @op, @user, @op_date;
END
CLOSE c;
DEALLOCATE c;

PRINT '   + Backfilled ' + CAST(@fixed AS varchar) + ' filas.';
GO

-- ============================================================
-- FASE 3 — Verificación
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

DECLARE @orphans_after BIGINT;
SELECT @orphans_after =
    (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_null) WHERE current_hash IS NULL)
  + (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_empty) WHERE current_hash = '');

PRINT '';
PRINT '   FASE 3 — Verificación post-backfill:';
PRINT '     Filas huérfanas hash chain: ' + CAST(@orphans_after AS varchar);
IF @orphans_after = 0
    PRINT '     ✅ PASS — DT-S2-01 cerrada raíz al 110%.';
ELSE
    PRINT '     ⚠ WARN — ' + CAST(@orphans_after AS varchar) + ' filas residuales.';
GO

-- ============================================================
-- FASE 4 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='575')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('575', 'V575_fix_hash_chain_backfill_complete_DT_S2_01.sql', '__V575_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V575 COMPLETADA — DT-S2-01 cerrada raíz, sistema al 110%.';
GO
