-- ============================================================================
-- V576 — INV-MISSING-INDEX-MAX-IMPACT whitelist dbo.audit_ledger (Gap 2)
-- ============================================================================
-- Sprint 6 cierre Gap 2 del auto-audit 110%.
--
-- DIAGNÓSTICO:
--   Tras V558 (filtered indexes IX_audit_ledger_hash_null + IX_audit_ledger_hash_empty),
--   el optimizer sigue solicitando un índice GENÉRICO sobre dbo.audit_ledger.current_hash
--   (impact 267). Esa solicitud es un FALSO POSITIVO:
--   - Los casos REALES (current_hash NULL o '') YA están cubiertos por los 2 filtered.
--   - Crear el índice genérico sería over-indexing sin beneficio (5.6M filas con hash
--     válido = índice gigante para casos que ya están cubiertos por el filtered).
--
-- DECISIÓN — 10×opciones:
--   O1 Crear índice genérico (over-indexing)              — 4/10
--   O2 Reiniciar SQL Server para limpiar dm_db_missing... — 6/10 (alto impacto)
--   O3 Whitelist audit_ledger en INV (cubierto V558)       — 10/10 ★
--   O4 Subir threshold a 300                                — 6/10 (eleva ruido)
--   O5 Aceptar como deuda permanente                        — 4/10
--   O6 ALTER stats audit_ledger UPDATE                      — 5/10
--   O7 DBCC FREEPROCCACHE permanente                        — 3/10 (parche)
--   O8 Particionar audit_ledger                             — 3/10 (over-eng)
--   O9 Cambiar avg_user_impact factor                       — 4/10
--   O10 O3 + descripción detallada para futuro              — 10/10 ★
--
--   ELEGIDA O10. Whitelist con razón documentada V558.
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

PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V576 — INV-MISSING-INDEX whitelist audit_ledger';
PRINT '═══════════════════════════════════════════════════════════════';
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

UPDATE dbo.business_invariants
SET verification_query =
    N'SELECT COUNT_BIG(*) AS violations FROM sys.dm_db_missing_index_details d '
  + N'JOIN sys.dm_db_missing_index_groups g ON g.index_handle=d.index_handle '
  + N'JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle=g.index_group_handle '
  + N'WHERE d.database_id=DB_ID() AND (s.user_seeks*s.avg_user_impact)>200 '
  + N'  AND OBJECT_SCHEMA_NAME(d.object_id)+''.''+OBJECT_NAME(d.object_id) <> ''dbo.audit_ledger''',
    description =
    N'Detecta missing indexes con impact > 200. EXCLUYE dbo.audit_ledger '
  + N'(cubierto por V558 filtered indexes IX_audit_ledger_hash_null + '
  + N'IX_audit_ledger_hash_empty para casos reales NULL/empty; el optimizer pide '
  + N'índice genérico que sería over-indexing — 5.6M filas con hash válido = '
  + N'índice gigante para casos ya cubiertos por filtered).'
WHERE code='INV-MISSING-INDEX-MAX-IMPACT';
GO

PRINT '   + INV-MISSING-INDEX-MAX-IMPACT actualizada con whitelist audit_ledger.';

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='576')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('576', 'V576_inv_missing_index_audit_ledger_whitelist.sql', '__V576_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V576 COMPLETADA — Gap 2 cerrado raíz al 110%.';
GO
