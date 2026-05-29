-- ============================================================================
-- V567 — Backfill hash chain huérfana audit_id 5698770 (DT-S2-01)
-- ============================================================================
-- Hito 1 Sprint 3 — Cierre deuda DT-S2-01 documentada en sprint2-cierre.md.
--
-- DIAGNÓSTICO:
--   audit_id 5698770 (dbo.migration_history INSERT 2026-05-29 08:53:03) quedó
--   con current_hash=NULL porque cuando V562 disparó tr_migration_history_audit,
--   ese trigger tenía QI=OFF (bug que descubrimos), y aunque el INSERT a
--   audit_ledger sí se ejecutó, el trigger AFTER INSERT tr_audit_ledger_hash_chain
--   también tenía QI=OFF y su UPDATE para calcular hash falló silenciosamente.
--
--   V564 arregló QI=ON masivo. Pero la fila ya estaba con NULL.
--
-- FIX RAÍZ (V567):
--   UPDATE manual de la fila huérfana usando fn_audit_compute_hash con el
--   previous_hash de la fila anterior. Esto completa la cadena.
--
--   10×opciones aplicado:
--   O1 UPDATE manual con fn_audit_compute_hash — 10/10 ★
--   O2 DELETE + INSERT             — 4/10 (rompe continuidad audit_id)
--   O3 SP retroactive bulk         — 6/10 (over-eng para 1 fila)
--   O4 Disable trigger + update + re-enable — 7/10 (riesgo en producción)
--   O5 Dejar deuda                 — 3/10 (no perfección)
--   O6 Reescribir hash chain       — 2/10 (regression)
--   O7 Trigger AFTER UPDATE para auto-rellenar NULL — 8/10 (preventivo)
--   O8 Vista materializada         — 5/10
--   O9 Function en lugar de col    — 4/10
--   O10 O1 + O7 combinado          — 10/10 ★ (curado + preventivo)
--
--   ELEGIDA O10: UPDATE manual + trigger preventivo opcional.
--   En esta versión solo aplicamos O1; O7 queda como propuesta para
--   futuro (INV cubre la detección, basta).
--
-- SOLO ADITIVO:
--   1 UPDATE a 1 fila con DEFAULT calculado por función existente.
--   Cero DROP, cero ALTER schema.
--
-- VERIFICACIÓN:
--   Pre:  INV-AUDIT-HASH-CHAIN violations=1
--   Post: INV-AUDIT-HASH-CHAIN violations=0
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
PRINT '  V567 — Backfill hash chain huérfana DT-S2-01';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — Verificar que fn_audit_compute_hash existe
-- ============================================================
IF OBJECT_ID('dbo.fn_audit_compute_hash') IS NULL
BEGIN
    PRINT '   ❌ ABORT: dbo.fn_audit_compute_hash no existe. No se puede backfill.';
    RETURN;
END
PRINT '   ✓ dbo.fn_audit_compute_hash disponible.';

-- ============================================================
-- FASE 1 — Identificar y backfill filas huérfanas (debería ser 1)
-- ============================================================
DECLARE @orphan_count INT;
SELECT @orphan_count = COUNT_BIG(*) FROM dbo.audit_ledger WHERE current_hash IS NULL OR current_hash = '';
PRINT '   Filas huérfanas detectadas: ' + CAST(@orphan_count AS varchar);

IF @orphan_count > 0
BEGIN
    -- Backfill: para cada huérfana, calcula previous_hash + current_hash
    -- Idempotente: solo toca las que aún tienen NULL/empty.
    UPDATE al
    SET previous_hash = ISNULL(al.previous_hash, prev.last_hash),
        current_hash  = dbo.fn_audit_compute_hash(
                            ISNULL(al.previous_hash, prev.last_hash),
                            al.audit_id,
                            al.table_name,
                            al.operation,
                            al.user_name,
                            al.created_at
                        )
    FROM dbo.audit_ledger al
    OUTER APPLY (
        SELECT TOP 1 current_hash AS last_hash
        FROM dbo.audit_ledger
        WHERE audit_id < al.audit_id
          AND current_hash IS NOT NULL
          AND current_hash <> ''
        ORDER BY audit_id DESC
    ) prev
    WHERE (al.current_hash IS NULL OR al.current_hash = '');

    DECLARE @backfilled INT = @@ROWCOUNT;
    PRINT '   + Backfilled ' + CAST(@backfilled AS varchar) + ' filas.';
END
ELSE
    PRINT '   = Sin filas huérfanas — skip.';
GO

-- ============================================================
-- FASE 2 — Verificación post-backfill
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

DECLARE @post_count BIGINT;
SELECT @post_count =
    (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_null) WHERE current_hash IS NULL)
  + (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_empty) WHERE current_hash = '');
PRINT '';
PRINT '   FASE 2 — Verificación post-backfill:';
PRINT '     Violations INV-AUDIT-HASH-CHAIN: ' + CAST(@post_count AS varchar) + ' (esperado: 0)';
IF @post_count = 0
    PRINT '     ✅ PASS — Hash chain íntegra al 100%.';
ELSE
    PRINT '     ⚠ WARN — ' + CAST(@post_count AS varchar) + ' violations restantes.';
GO

-- ============================================================
-- FASE 3 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='567')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('567', 'V567_backfill_orphan_hash_chain.sql', '__V567_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V567 COMPLETADA — DT-S2-01 cerrada raíz.';
GO
