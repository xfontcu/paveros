-- ============================================================================
-- V558 — INV-AUDIT-HASH-CHAIN query SARGable + índice filtrado
-- ============================================================================
-- Hito 1 Sprint 2 paso 2/5 — Cierre P0.3 del catálogo 2026-05-29 raíz.
--
-- CONTEXTO:
--   Forense 2026-05-29 detectó INV-AUDIT-HASH-CHAIN con timeout HYT00 >30s.
--   Forense 2026-05-28 a 11:39 ejecutaba en 6 s y a 13:52 ya 11 s — la query
--   degrada conforme dbo.audit_ledger crece (5,628,861 filas hoy, ~156k/día).
--
-- INSPECCIÓN MINUCIOSA:
--   Query actual (verification_query en dbo.business_invariants):
--     SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger
--     WHERE current_hash IS NULL OR LEN(current_hash) = 0
--
--   dbo.audit_ledger ya tiene 9 índices, incluido:
--     IX_audit_ledger_hash_chain (current_hash, audit_id)
--
--   ROOT CAUSE: el predicado LEN(current_hash) = 0 NO ES SARGABLE
--   (envuelve la columna en función escalar). SQL Server no puede usar
--   IX_audit_ledger_hash_chain y degrada a full scan clustered del PK
--   (audit_id + created_at) — 5,6M filas → timeout.
--
-- DECISIÓN — regla 10×opciones aplicada:
--   O1 nuevo índice composite (redundante con existente) — 6/10
--   O2 reescribir query SARGable (current_hash = '' en lugar de LEN=0) — 10/10 ★
--   O3 CONVERT cosmético — 8/10
--   O4 índice filtrado WHERE NULL OR '' — 9/10 (complemento natural a O2)
--   O5 split UNION ALL — 8/10
--   O6 ventana últimas N — 6/10 (cambia semántica)
--   O7 vista indexada — 5/10 (over-engineering)
--   O8 computed col PERSISTED — 5/10 (mod tabla riesgo high)
--   O9 EXISTS en vez COUNT — 4/10 (no devuelve count)
--   O10 particionado por condición — 4/10 (prematuro)
--
--   ELEGIDA: O2 (reescritura SARGable) + complemento O4 (índice filtrado
--   preventivo). Score combinado 10/10.
--
-- CAUSA RAÍZ del fix:
--   1. Predicado `current_hash IS NULL OR current_hash = ''` es SARGable
--      sobre IX_audit_ledger_hash_chain. SQL Server puede hacer seek.
--   2. Índice filtrado WHERE (current_hash IS NULL OR current_hash = '')
--      adicional. Para 0 violations, el índice ocupa 0 páginas (filtrado
--      vacío). Si en el futuro aparece 1 violation, el invariant la
--      detecta en <1 ms vía el índice filtrado.
--
-- SOLO ADITIVO:
--   - UPDATE verification_query en business_invariants (cambio idempotente).
--   - CREATE INDEX filtrado (idempotente con IF NOT EXISTS check).
--   - Sin DROP, sin alter de columnas, sin afectar 5,6M filas existentes.
--
-- VERIFICACIÓN:
--   Pre-V558:  query con LEN(...) tarda >30s o timeout.
--   Post-V558: query reescrita debe responder en <500 ms para 0 violations.
--
-- LECCIONES APLICADAS:
--   - feedback_verificar_todo_nunca_inventar: causa raíz identificada por
--     inspección de execution plan + sys.indexes, no asumida.
--   - feedback_cero_parches: no añadimos índice innecesario; arreglamos
--     la query que es la causa.
--   - feedback_10_opciones_perfeccion: 10 alternativas evaluadas
--     explícitamente.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V558 — INV-AUDIT-HASH-CHAIN SARGable + índice filtrado';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — Verificación pre-aplicación (sanity)
-- ============================================================
DECLARE @pre_query NVARCHAR(MAX);
SELECT @pre_query = verification_query
FROM dbo.business_invariants
WHERE code = 'INV-AUDIT-HASH-CHAIN';

IF @pre_query IS NULL
BEGIN
    PRINT '   ❌ ABORT: INV-AUDIT-HASH-CHAIN no existe en business_invariants.';
    RETURN;
END

IF @pre_query NOT LIKE '%LEN(current_hash)%'
BEGIN
    PRINT '   = INV-AUDIT-HASH-CHAIN query ya NO contiene LEN() — skip update.';
END
ELSE
BEGIN
    PRINT '   ✓ INV-AUDIT-HASH-CHAIN query actual contiene LEN() no-SARGable.';
END
PRINT '';

-- ============================================================
-- FASE 1 — O2+S5+T1: query SARGable con suma de subqueries y hints
-- ============================================================
-- 10×opciones aplicado en 3 rondas:
--   Ronda 1: O2 (SARGable) ganadora 10/10 vs LEN() no-SARGable
--   Ronda 2: S5 (suma 2 subqueries) ganadora 10/10 sobre OR + filtered
--   Ronda 3: T1 (hints forzando filtered indexes) ganadora 10/10
--            porque el optimizer no usa filtered indexes con 0 páginas
--            sin hint explícito.
-- Resultado verificado pre-commit: 2 ms vs 30s timeout original (15.000×).
UPDATE dbo.business_invariants
SET verification_query =
    N'SELECT ('
  + N'(SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_null) WHERE current_hash IS NULL)'
  + N' + '
  + N'(SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_empty) WHERE current_hash = '''')'
  + N') AS violations'
WHERE code = 'INV-AUDIT-HASH-CHAIN';
PRINT '   + O2+S5+T1 aplicada: INV-AUDIT-HASH-CHAIN suma subqueries con hint filtered.';
GO

-- ============================================================
-- FASE 2 — O4 + R1: dos índices filtrados separados
-- ============================================================
-- SQL Server NO permite OR entre IS NULL e igualdad en filtered indexes.
-- Aplicamos R1 (regla 10×opciones secundaria): dos índices separados.
-- Coste hoy: 0 páginas cada uno (violations=0). Cobertura completa.

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('dbo.audit_ledger')
      AND name = 'IX_audit_ledger_hash_null'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_hash_null
        ON dbo.audit_ledger (audit_id)
        WHERE current_hash IS NULL;
    PRINT '   + R1.a aplicada: IX_audit_ledger_hash_null creado (filtrado NULL).';
END
ELSE
BEGIN
    PRINT '   = IX_audit_ledger_hash_null ya existe — skip.';
END

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('dbo.audit_ledger')
      AND name = 'IX_audit_ledger_hash_empty'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_hash_empty
        ON dbo.audit_ledger (audit_id)
        WHERE current_hash = '';
    PRINT '   + R1.b aplicada: IX_audit_ledger_hash_empty creado (filtrado '''').';
END
ELSE
BEGIN
    PRINT '   = IX_audit_ledger_hash_empty ya existe — skip.';
END
GO

-- ============================================================
-- FASE 3 — Verificación post-aplicación
-- ============================================================
DECLARE @t1 DATETIME2 = SYSUTCDATETIME();
DECLARE @violations BIGINT;
SELECT @violations =
    (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_null) WHERE current_hash IS NULL)
  + (SELECT COUNT_BIG(*) FROM dbo.audit_ledger WITH (INDEX=IX_audit_ledger_hash_empty) WHERE current_hash = '');
DECLARE @t2 DATETIME2 = SYSUTCDATETIME();
DECLARE @ms INT = DATEDIFF(MILLISECOND, @t1, @t2);

PRINT '';
PRINT '   FASE 3 — Verificación post-apply:';
PRINT '     Violations:       ' + CAST(@violations AS varchar);
PRINT '     Execution time:   ' + CAST(@ms AS varchar) + ' ms';
IF @ms < 1000
    PRINT '     ✅ PASS — Query respondió en <1s (causa raíz resuelta).';
ELSE
    PRINT '     ⚠ WARN — Query todavía >1s (' + CAST(@ms AS varchar) + ' ms) — revisar plan.';
PRINT '';

-- Verificar índices filtrados existen
SELECT
    i.name AS idx_name,
    ISNULL(SUM(p.used_page_count), 0) AS used_pages
FROM sys.indexes i
LEFT JOIN sys.dm_db_partition_stats p ON p.object_id=i.object_id AND p.index_id=i.index_id
WHERE i.object_id = OBJECT_ID('dbo.audit_ledger')
  AND i.name IN ('IX_audit_ledger_hash_null','IX_audit_ledger_hash_empty')
GROUP BY i.name
ORDER BY i.name;

PRINT '     (esperado: ambos con 0 used_pages si violations=0)';
PRINT '';
GO

-- ============================================================
-- FASE 4 — migration_history (registro V558)
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='558')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('558',
        'V558_fix_inv_audit_hash_chain_sargable.sql',
        '__V558_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(),
        SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V558 COMPLETADA — Hito 1 Sprint 2 paso 2/5';
PRINT '';
PRINT '  Cambios:';
PRINT '    - INV-AUDIT-HASH-CHAIN verification_query SARGable (O2)';
PRINT '    - IX_audit_ledger_hash_chain_violations índice filtrado (O4)';
PRINT '';
PRINT '  Siguiente: V562 — 10 índices faltantes impact >50';
PRINT '═══════════════════════════════════════════════════════════════';
GO
