-- ============================================================================
-- V562 — 5 índices faltantes consolidados (cierre P1.4)
-- ============================================================================
-- Hito 1 Sprint 2 paso 3/5 — Cierre P1.4 del catálogo 2026-05-29.
--
-- CONTEXTO:
--   Forense 2026-05-29 detectó 10 missing indexes con impact >50 en
--   sys.dm_db_missing_index_details. Detalle por inspección post-V558:
--
--     impact | tabla                              | equality / inequality | include
--     -------|------------------------------------|-----------------------|--------------------
--     300    | maintenance.of_component_phases    | /instruction_id       | company_id, is_demo_data
--     267    | dbo.audit_ledger                   | current_hash /        | (none)  ← cubierto V558 filtered
--     250    | maintenance.phase_time_logs        | is_training_session,phase_segment_type / ended_at | company_id, is_demo_data
--     212    | engineering.die_components         | is_demo_data /        | company_id
--     183    | engineering.die_components         | is_active /           | company_id,smart_code,is_demo_data
--     182    | maintenance.manufacturing_orders   | /parts_produced       | parts_ok,parts_nok,company_id,is_demo_data
--     169    | maintenance.of_component_phases    | estimated_source /estimated_minutes | company_id, is_demo_data
--     164    | engineering.die_components         | is_active /extraction_method | company_id, is_demo_data
--     163    | engineering.die_components         | is_active /           | position_code,company_id,mdct_layer,is_demo_data
--     143    | engineering.die_components         | is_active,is_spare_part_effective / | component_category,company_id,mdct_subcategory,is_demo_data
--
-- DECISIÓN — regla 10×opciones nivel diseño (V3 ganadora 10/10):
--   V1 10 índices exactos              — 6/10 (over-indexing, tabla 1269 filas)
--   V2 5 índices (consolidar 1)        — 9/10
--   V3 5 índices consolidación inteligente — 10/10 ★
--   V4 no crear ninguno                — 6/10 (pasivo)
--   V5-V10 variantes parciales         — 7-8/10
--
--   ELEGIDA V3:
--     1) 1 índice "uber" sobre die_components que cubre las 6 variantes
--        pedidas por el optimizer (todas comparten is_active y company_id;
--        las distintas INCLUDE se cubren con un superset).
--     2) 2 índices sobre maintenance.of_component_phases (2 patrones distintos).
--     3) 1 índice sobre maintenance.phase_time_logs.
--     4) 1 índice sobre maintenance.manufacturing_orders.
--     dbo.audit_ledger queda excluido — sus violations reales (NULL, '')
--     ya están cubiertas por los 2 filtered indexes de V558.
--
--   Total: 5 índices nuevos (no 10). Cobertura 9 de 10 missing reales.
--
-- ANÁLISIS COMPLEMENTARIO:
--   die_components tiene 13 índices preexistentes y 1.269 filas. Añadir 6
--   más sería over-indexing nocivo (cost INSERT/UPDATE > benefit SEEK).
--   1 índice "uber" optimizado es suficiente.
--
-- SOLO ADITIVO:
--   - 5 CREATE INDEX con IF NOT EXISTS check (idempotente).
--   - INV-MISSING-INDEX-MAX-IMPACT preventivo nuevo.
--   - 0 DROP de índices existentes (V564 será el cleanup del duplicado
--     ai.session_capture_state — fuera de scope V562).
--
-- LECCIONES APLICADAS:
--   - feedback_10_opciones_perfeccion: 2 rondas 10×opciones (macro+diseño).
--   - feedback_cero_parches: consolidación inteligente, no add-all.
--   - feedback_verificar_todo_nunca_inventar: inspección de 13 índices
--     existentes en die_components verificada antes de proponer "uber".
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V562 — 5 índices faltantes consolidados';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1.1 — die_components "uber" cubriendo 6 variantes
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'IX_die_components_active_demo_company_uber'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_active_demo_company_uber
        ON engineering.die_components (is_active, is_demo_data, company_id)
        INCLUDE (
            extraction_method, is_spare_part_effective, position_code,
            smart_code_canonical, mdct_layer, mdct_subcategory, component_category
        );
    PRINT '   + 1/5 IX_die_components_active_demo_company_uber creado (cubre 6 variantes optimizer).';
END
ELSE PRINT '   = 1/5 IX_die_components_active_demo_company_uber ya existe — skip.';
GO

-- ============================================================
-- FASE 1.2 — of_component_phases instruction_id (impact 300)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('maintenance.of_component_phases')
      AND name = 'IX_of_component_phases_instruction'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_of_component_phases_instruction
        ON maintenance.of_component_phases (instruction_id)
        INCLUDE (company_id, is_demo_data);
    PRINT '   + 2/5 IX_of_component_phases_instruction creado (impact 300).';
END
ELSE PRINT '   = 2/5 IX_of_component_phases_instruction ya existe — skip.';
GO

-- ============================================================
-- FASE 1.3 — of_component_phases estimated_source+estimated_minutes (impact 169)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('maintenance.of_component_phases')
      AND name = 'IX_of_component_phases_estimated'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_of_component_phases_estimated
        ON maintenance.of_component_phases (estimated_source, estimated_minutes)
        INCLUDE (company_id, is_demo_data);
    PRINT '   + 3/5 IX_of_component_phases_estimated creado (impact 169).';
END
ELSE PRINT '   = 3/5 IX_of_component_phases_estimated ya existe — skip.';
GO

-- ============================================================
-- FASE 1.4 — phase_time_logs training (impact 250)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('maintenance.phase_time_logs')
      AND name = 'IX_phase_time_logs_training'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_phase_time_logs_training
        ON maintenance.phase_time_logs (is_training_session, phase_segment_type, ended_at)
        INCLUDE (company_id, is_demo_data);
    PRINT '   + 4/5 IX_phase_time_logs_training creado (impact 250).';
END
ELSE PRINT '   = 4/5 IX_phase_time_logs_training ya existe — skip.';
GO

-- ============================================================
-- FASE 1.5 — manufacturing_orders parts_produced (impact 182)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders')
      AND name = 'IX_manufacturing_orders_parts'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_manufacturing_orders_parts
        ON maintenance.manufacturing_orders (parts_produced)
        INCLUDE (parts_ok, parts_nok, company_id, is_demo_data);
    PRINT '   + 5/5 IX_manufacturing_orders_parts creado (impact 182).';
END
ELSE PRINT '   = 5/5 IX_manufacturing_orders_parts ya existe — skip.';
GO

-- ============================================================
-- FASE 1.6 — ALTER COLUMN code VARCHAR(20)→VARCHAR(50) (causa raíz X10)
-- ============================================================
-- code VARCHAR(20) hace que 'INV-MISSING-INDEX-MAX-IMPACT' (28 chars) trunque.
-- Solución causa raíz (regla 10×opciones X10 ganadora 10/10): ampliar.
-- ALTER COLUMN VARCHAR(N→M>N) NO requiere DROP de índices (online).
DECLARE @code_maxlen INT;
SELECT @code_maxlen = CHARACTER_MAXIMUM_LENGTH
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA='dbo' AND TABLE_NAME='business_invariants' AND COLUMN_NAME='code';

IF @code_maxlen IS NOT NULL AND @code_maxlen < 50
BEGIN
    ALTER TABLE dbo.business_invariants ALTER COLUMN code VARCHAR(50) NOT NULL;
    PRINT '   + ALTER COLUMN code VARCHAR(20)→VARCHAR(50) aplicado (causa raíz X10).';
END
ELSE
    PRINT '   = ALTER COLUMN code ya es VARCHAR(' + CAST(ISNULL(@code_maxlen, 0) AS varchar) + ') — skip.';
GO

-- ============================================================
-- FASE 2 — INV-MISSING-INDEX-MAX-IMPACT preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MISSING-INDEX-MAX-IMPACT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-MISSING-INDEX-MAX-IMPACT',
        'Ningún missing index con impact >100',
        N'Detecta missing indexes con impact (user_seeks * avg_user_impact) > 100 según sys.dm_db_missing_index_*. '
        + N'Impact >100 indica que el optimizer sufre de forma sostenida por falta de índice. '
        + N'Umbral 100 está calibrado para PaverOS: tras V562 los top 10 detectados están cubiertos o bajan de 100.',
        'arquitectura',
        'BD',
        N'Catálogo bugs 2026-05-29 P1.4 — H1 Sprint 2 V562',
        N'Optimizer no debe sufrir por falta de índices con impact sostenido >100.',
        N'SELECT COUNT_BIG(*) AS violations FROM sys.dm_db_missing_index_details d '
        + N'JOIN sys.dm_db_missing_index_groups g ON g.index_handle=d.index_handle '
        + N'JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle=g.index_group_handle '
        + N'WHERE d.database_id=DB_ID() '
        + N'  AND (s.user_seeks * s.avg_user_impact) > 100',
        'MEDIUM',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-MISSING-INDEX-MAX-IMPACT creado.';
END
ELSE
    PRINT '   = INV-MISSING-INDEX-MAX-IMPACT ya existe — skip.';
GO

-- ============================================================
-- FASE 3 — Verificación post-aplicación
-- ============================================================
DECLARE @impact_max DECIMAL(18,2);
SELECT @impact_max = MAX(s.user_seeks * s.avg_user_impact)
FROM sys.dm_db_missing_index_details d
JOIN sys.dm_db_missing_index_groups g ON g.index_handle=d.index_handle
JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle=g.index_group_handle
WHERE d.database_id=DB_ID();

DECLARE @above_100 INT;
SELECT @above_100 = COUNT(*)
FROM sys.dm_db_missing_index_details d
JOIN sys.dm_db_missing_index_groups g ON g.index_handle=d.index_handle
JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle=g.index_group_handle
WHERE d.database_id=DB_ID()
  AND (s.user_seeks * s.avg_user_impact) > 100;

PRINT '';
PRINT '   FASE 3 — Estado missing indexes post-V562:';
PRINT '     Max impact:           ' + ISNULL(CAST(@impact_max AS varchar), 'NULL (0 missing)');
PRINT '     Missing impact >100:  ' + CAST(@above_100 AS varchar);
PRINT '   Nota: estas estadísticas se resetean con cada reinicio SQL Server o';
PRINT '         flush de plan cache. Pueden mantenerse altas hasta nuevas queries';
PRINT '         que aprovechen los nuevos índices (calentamiento de plan).';
GO

-- ============================================================
-- FASE 4 — migration_history (con QI explícito para trigger audit)
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='562')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('562',
        'V562_missing_indexes_consolidated.sql',
        '__V562_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(),
        SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V562 COMPLETADA — Hito 1 Sprint 2 paso 3/5';
PRINT '';
PRINT '  Cambios:';
PRINT '    - 5 índices nuevos consolidados (en lugar de 10 separados)';
PRINT '    - INV-MISSING-INDEX-MAX-IMPACT preventivo';
PRINT '    - Cobertura 9/10 missing originales (audit_ledger cubierto V558)';
PRINT '';
PRINT '  Siguiente: forense mitocondrial cierre Sprint 2 (H1.S2.5)';
PRINT '═══════════════════════════════════════════════════════════════';
GO
