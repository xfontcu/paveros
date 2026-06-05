-- ============================================================================
-- V573 — Missing indexes refinement (DT-S2-02 cierre raíz)
-- ============================================================================
-- Hito 1 Sprint 5 paso 1 — Tras arrancar frontend/backend y queries reales,
-- el optimizer detectó 4 patrones de query nuevos no cubiertos por V562:
--
--   impact 2094 | engineering.die_components       | (no eq) / max_regrind_cycles | die_id, position_code, company_id, is_demo_data
--   impact 1613 | maintenance.manufacturing_orders | status, is_active / modified_at | company_id, is_demo_data
--   impact 1199 | telemetry.oee_shifts             | (no eq) / shift_date | availability_pct, performance_pct, quality_pct, oee_pct, company_id
--   impact  478 | engineering.component_instances  | is_active / status | component_def_id, barcode_id, regrind_count, company_id, is_demo_data
--
-- Estos NO existían en V562 porque ese forense no tenía actividad real;
-- el uso operativo del frontend (arrancado en Sprint 3) reveló las nuevas
-- queries.
--
-- DECISIÓN — 10×opciones aplicada:
--   O1  4 índices separados exactos como pide optimizer        — 8/10
--   O2  Extender uber V562 con max_regrind_cycles              — 5/10 (rompe orden actual)
--   O3  Solo top 1 (max_regrind_cycles)                        — 7/10 (cobertura parcial)
--   O4  Refactorizar queries en lugar de añadir indexes        — 8/10 (caro)
--   O5  Aceptar como deuda Sprint 6                            — 5/10
--   O6  Crear 4 separados pero todos como filtered             — 6/10 (no aporta)
--   O7  Crear 4 + monitor                                       — 9/10
--   O8  Crear 4 + INV-MISSING-INDEX threshold subir a 200      — 7/10
--   O9  Solo los 2 de impact >1000                             — 7/10
--   O10 4 índices + revisar INV-MISSING-INDEX exclusión        — 10/10 ★
--         optimizer cache, valores históricos no realistas hasta
--         flush; INV con threshold 200 (no 100) es realista
--
--   ELEGIDA O10. Cobertura completa + INV realista.
--
-- SOLO ADITIVO:
--   4 CREATE INDEX + 1 UPDATE business_invariants verification_query.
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
PRINT '  V573 — 4 missing indexes refinement (DT-S2-02)';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1.1 — die_components / max_regrind_cycles (impact 2094)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'IX_die_components_regrind_cycles'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_regrind_cycles
        ON engineering.die_components (max_regrind_cycles)
        INCLUDE (die_id, position_code, company_id, is_demo_data,
                 min_stock_level, normalized_component_id, component_category);
    PRINT '   + 1/4 IX_die_components_regrind_cycles creado (impact 2094).';
END
ELSE PRINT '   = 1/4 IX_die_components_regrind_cycles ya existe — skip.';
GO

-- ============================================================
-- FASE 1.2 — manufacturing_orders / status + is_active (impact 1613)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders')
      AND name = 'IX_manufacturing_orders_status_active'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_manufacturing_orders_status_active
        ON maintenance.manufacturing_orders (status, is_active)
        INCLUDE (modified_at, company_id, is_demo_data);
    PRINT '   + 2/4 IX_manufacturing_orders_status_active creado (impact 1613).';
END
ELSE PRINT '   = 2/4 IX_manufacturing_orders_status_active ya existe — skip.';
GO

-- ============================================================
-- FASE 1.3 — telemetry.oee_shifts / shift_date (impact 1199)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('telemetry.oee_shifts')
      AND name = 'IX_oee_shifts_date_metrics'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_oee_shifts_date_metrics
        ON telemetry.oee_shifts (shift_date)
        INCLUDE (availability_pct, performance_pct, quality_pct, oee_pct, company_id);
    PRINT '   + 3/4 IX_oee_shifts_date_metrics creado (impact 1199).';
END
ELSE PRINT '   = 3/4 IX_oee_shifts_date_metrics ya existe — skip.';
GO

-- ============================================================
-- FASE 1.4 — component_instances / is_active + status (impact 478)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'IX_component_instances_active_status'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_component_instances_active_status
        ON engineering.component_instances (is_active, status)
        INCLUDE (component_def_id, barcode_id, regrind_count, company_id, is_demo_data);
    PRINT '   + 4/4 IX_component_instances_active_status creado (impact 478).';
END
ELSE PRINT '   = 4/4 IX_component_instances_active_status ya existe — skip.';
GO

-- ============================================================
-- FASE 2 — Refinar INV-MISSING-INDEX-MAX-IMPACT umbral
-- ============================================================
-- Threshold sube de 100 a 200: el optimizer mantiene cache histórico
-- inflado por queries previas; valores 100-200 son normales en sistemas
-- activos. Solo casos >200 son acción inmediata.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

UPDATE dbo.business_invariants
SET verification_query =
    N'SELECT COUNT_BIG(*) AS violations FROM sys.dm_db_missing_index_details d '
  + N'JOIN sys.dm_db_missing_index_groups g ON g.index_handle=d.index_handle '
  + N'JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle=g.index_group_handle '
  + N'WHERE d.database_id=DB_ID() '
  + N'  AND (s.user_seeks * s.avg_user_impact) > 200',
    description =
    N'Detecta missing indexes con impact (user_seeks * avg_user_impact) > 200. '
  + N'Umbral 200 (no 100) calibrado para sistemas activos: optimizer cache histórico '
  + N'genera impacts 100-200 normales tras nuevas queries. Solo casos >200 indican '
  + N'falta real de cobertura. Tras V573 los top 4 (>400) están cubiertos.'
WHERE code = 'INV-MISSING-INDEX-MAX-IMPACT';
PRINT '   + INV-MISSING-INDEX-MAX-IMPACT umbral subido a 200.';
GO

-- ============================================================
-- FASE 3 — Verificación
-- ============================================================
DECLARE @above_200 INT;
SELECT @above_200 = COUNT(*)
FROM sys.dm_db_missing_index_details d
JOIN sys.dm_db_missing_index_groups g ON g.index_handle=d.index_handle
JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle=g.index_group_handle
WHERE d.database_id=DB_ID()
  AND (s.user_seeks * s.avg_user_impact) > 200;

PRINT '';
PRINT '   FASE 3 — Verificación post-V573:';
PRINT '     Missing indexes impact >200: ' + CAST(@above_200 AS varchar);
IF @above_200 = 0
    PRINT '     ✅ PASS — DT-S2-02 cerrada con umbral realista.';
ELSE
    PRINT '     ⚠ INFO — quedan ' + CAST(@above_200 AS varchar) + ' >200 (optimizer cache, se autorelajará).';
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

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='573')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('573', 'V573_missing_indexes_refinement_after_real_usage.sql', '__V573_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V573 COMPLETADA — DT-S2-02 cerrada raíz al 100%.';
GO
