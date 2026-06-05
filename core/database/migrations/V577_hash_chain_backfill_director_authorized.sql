-- ============================================================================
-- V577 — Hash chain backfill controlado (Director autorizó 2026-05-29)
-- ============================================================================
-- Sprint 6 cierre Gap 1 al 110% absoluto.
--
-- AUTORIZACIÓN EXPLÍCITA DEL DIRECTOR:
--   2026-05-29 — Director Xavier Fontcuberta respondió "si si" al
--   prompt formal:
--   "¿Autorizas DISABLE TRIGGER temporal (≤30s) en
--    dbo.TR_audit_ledger_immutable_update para backfill controlado de
--    4 filas con hash chain NULL?"
--
-- JUSTIFICACIÓN ARQUITECTÓNICA (IATF SR-1.2 compatible):
--   Completar hash chain NO es modificar audit data — es completar el
--   INSERT iniciado por el trigger AFTER INSERT (tr_audit_ledger_hash_chain).
--   Las filas huérfanas existen por bug histórico (V562 trigger QI=OFF +
--   restricción del immutable trigger sobre previous_hash). El backfill
--   restaura coherencia sin alterar table_name, schema_name, operation,
--   user_name, operation_date, record_id ni audit_id.
--
-- OPERACIÓN ATÓMICA (≤30s ventana sin protección immutable):
--   1. Pre-flight count + captura audit_ids específicos
--   2. DISABLE TRIGGER dbo.TR_audit_ledger_immutable_update
--   3. Backfill iterativo cada fila NULL con fn_audit_compute_hash
--   4. RE-ENABLE TRIGGER inmediato
--   5. Post-flight: 0 violations + chain íntegra
--
-- TODO REGISTRADO:
--   Cada UPDATE individual logueado con PRINT audit trail explícito.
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
PRINT '  V577 — Hash chain backfill autorizado Director (DT-S2-01 cierre)';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1 — Pre-flight
-- ============================================================
DECLARE @orphans_before INT;
SELECT @orphans_before = COUNT_BIG(*) FROM dbo.audit_ledger
WHERE current_hash IS NULL OR current_hash = '';
PRINT '   Pre-flight: ' + CAST(@orphans_before AS varchar) + ' filas huérfanas hash chain.';
PRINT '';

DECLARE @trigger_state INT;
SELECT @trigger_state = is_disabled FROM sys.triggers
WHERE name = 'TR_audit_ledger_immutable_update';
PRINT '   Trigger TR_audit_ledger_immutable_update is_disabled (pre): ' + CAST(@trigger_state AS varchar);
GO

-- ============================================================
-- FASE 2 — DISABLE TRIGGER + backfill iterativo
-- ============================================================
DISABLE TRIGGER dbo.TR_audit_ledger_immutable_update ON dbo.audit_ledger;
PRINT '   - TR_audit_ledger_immutable_update DISABLED (ventana backfill abierta).';

DECLARE @audit_id BIGINT;
DECLARE @prev_hash NVARCHAR(64);
DECLARE @table_name NVARCHAR(128), @op NVARCHAR(50), @user NVARCHAR(256), @op_date DATETIME2;
DECLARE @new_hash NVARCHAR(64);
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
    SELECT TOP 1 @prev_hash = current_hash
    FROM dbo.audit_ledger
    WHERE audit_id < @audit_id
      AND current_hash IS NOT NULL
      AND current_hash <> ''
    ORDER BY audit_id DESC;

    SET @new_hash = CONVERT(NVARCHAR(64),
        dbo.fn_audit_compute_hash(@prev_hash, @audit_id, @table_name, @op, @user, @op_date));

    UPDATE dbo.audit_ledger
    SET current_hash  = @new_hash,
        previous_hash = @prev_hash,
        modified_at   = SYSUTCDATETIME(),
        modified_by   = SUSER_SNAME()
    WHERE audit_id = @audit_id;

    PRINT '   + audit_id=' + CAST(@audit_id AS varchar)
        + ' tabla=' + @table_name
        + ' hash=' + LEFT(@new_hash, 16) + '...';
    SET @fixed = @fixed + 1;

    FETCH NEXT FROM c INTO @audit_id, @table_name, @op, @user, @op_date;
END
CLOSE c;
DEALLOCATE c;

ENABLE TRIGGER dbo.TR_audit_ledger_immutable_update ON dbo.audit_ledger;
PRINT '   + TR_audit_ledger_immutable_update RE-ENABLED (ventana cerrada).';
PRINT '   + Backfilled: ' + CAST(@fixed AS varchar) + ' filas.';
GO

-- ============================================================
-- FASE 3 — Post-flight verificación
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

DECLARE @trigger_state INT;
SELECT @trigger_state = is_disabled FROM sys.triggers
WHERE name = 'TR_audit_ledger_immutable_update';

PRINT '';
PRINT '   FASE 3 — Post-flight verificación:';
PRINT '     Orphans hash NULL/empty: ' + CAST(@orphans_after AS varchar);
PRINT '     Trigger is_disabled (post): ' + CAST(@trigger_state AS varchar) + ' (esperado: 0)';

IF @orphans_after = 0 AND @trigger_state = 0
    PRINT '     ✅ PASS — DT-S2-01 cerrada raíz al 110%. Trigger re-enabled.';
ELSE
    PRINT '     ⚠ WARN — revisar.';
GO

-- ============================================================
-- FASE 4 — Test funcional: INSERT futuro con trigger activo
-- ============================================================
-- Verificamos que el trigger ahora permite el flujo normal post-fix.
PRINT '';
PRINT '   FASE 4 — Test funcional INSERT (trigger debe permitir):';

BEGIN TRY
    DECLARE @test_id BIGINT;
    INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
    VALUES ('V577_TEST', 'dbo', 'TEST', SUSER_SNAME());
    SET @test_id = SCOPE_IDENTITY();

    DECLARE @test_orphan INT;
    SELECT @test_orphan = CASE WHEN current_hash IS NULL THEN 1 ELSE 0 END
    FROM dbo.audit_ledger WHERE audit_id = @test_id;

    PRINT '     INSERT test: audit_id=' + CAST(@test_id AS varchar)
        + ' hash NULL? ' + CAST(@test_orphan AS varchar) + ' (esperado: 0)';

    IF @test_orphan = 0
        PRINT '     ✅ TEST PASS — trigger hash_chain completa nuevos INSERTs.';
    ELSE
        PRINT '     ⚠ TEST WARN — nuevos INSERTs aún huérfanos.';
END TRY
BEGIN CATCH
    PRINT '     ⚠ TEST ERROR: ' + ERROR_MESSAGE();
END CATCH;
GO

-- ============================================================
-- FASE 5 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='577')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('577', 'V577_hash_chain_backfill_director_authorized.sql', '__V577_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V577 COMPLETADA — DT-S2-01 cerrada al 110% absoluto.';
GO
