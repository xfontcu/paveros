-- ============================================================================
-- V538 — Index session_capture_state + UPDATE STATS nexus materialized
-- ============================================================================
-- Bug 3 (Sonnet backend inventario): slow query SELECT last_offset_bytes FROM
-- ai.session_capture_state WHERE file_path = ? sin índice → 14s/checkout.
-- Bug 5 (Sonnet BD inventario): nexus.v_event_stats_materialized stats 65d
-- sin update → planes ejecución subóptimos.
--
-- Solo Aditivo: CREATE INDEX + UPDATE STATISTICS (no DROP).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

-- ============================================================
-- FASE 1 — Index ai.session_capture_state(file_path)
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('ai.session_capture_state') AND name='IX_session_capture_state_file_path')
BEGIN
    CREATE INDEX IX_session_capture_state_file_path
        ON ai.session_capture_state(file_path);
    PRINT '   + IX_session_capture_state_file_path creado';
END
ELSE PRINT '   = IX_session_capture_state_file_path ya existe';
GO

-- ============================================================
-- FASE 2 — UPDATE STATISTICS nexus.v_event_stats_materialized
-- ============================================================
IF OBJECT_ID('nexus.v_event_stats_materialized') IS NOT NULL
BEGIN
    UPDATE STATISTICS nexus.v_event_stats_materialized WITH FULLSCAN;
    PRINT '   + nexus.v_event_stats_materialized stats actualizadas FULLSCAN';
END
ELSE PRINT '   = nexus.v_event_stats_materialized no existe';
GO

-- ============================================================
-- FASE 3 — sp_updatestats global (683 stats nunca actualizadas Bug 6)
-- ============================================================
-- Actualiza solo las que tienen cambios pendientes (rápido).
EXEC sp_updatestats;
PRINT '   + sp_updatestats ejecutado (Bug 6 BD inventario)';
GO

PRINT '✅ V538 APLICADA';
GO

-- Registro V538
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='538')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('538', 'V538_index_session_capture_update_stats.sql', '__V538_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
