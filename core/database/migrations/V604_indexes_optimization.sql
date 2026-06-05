-- V604 — Indexes optimization (post sys.dm_db_missing_index_details audit)
-- Director 2026-05-31: BD perfecta requiere query performance óptimo.
-- Indices candidatos basados en patrones queries frecuentes workers + endpoints.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- ── Audit ledger: queries top frecuentes ────────────────────────────────────
-- Worker 19 hash_chain_watchdog query audit_ledger por timestamp range
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_audit_ledger_timestamp_filtered'
               AND object_id = OBJECT_ID('dbo.audit_ledger'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_timestamp_filtered
    ON dbo.audit_ledger(timestamp DESC)
    INCLUDE (current_hash, previous_hash, audit_id)
    WHERE current_hash IS NOT NULL;
    PRINT 'V604 — IX_audit_ledger_timestamp_filtered creado.';
END
GO

-- ── knowledge.action_items: queries por status + assigned ────────────────────
-- Workers (EPI/CAL/BCP/cosign/drill) query metadata_json LIKE patterns
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_action_items_open_by_source'
               AND object_id = OBJECT_ID('knowledge.action_items'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_action_items_open_by_source
    ON knowledge.action_items(source_table, status)
    INCLUDE (source_id, metadata_json, priority, assigned_to_staff_id)
    WHERE status IN ('open', 'in_progress');
    PRINT 'V604 — IX_action_items_open_by_source creado.';
END
GO

-- ── master.spare_parts: smart-code lookups ──────────────────────────────────
-- INV-CAJA-16-SMART-CODE queries + ComponentNew recommendations
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_spare_parts_smart_code'
               AND object_id = OBJECT_ID('master.spare_parts'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_spare_parts_smart_code
    ON master.spare_parts(smart_code)
    INCLUDE (id, position_code, revision_code, wear_class, current_stock, safety_stock)
    WHERE is_active = 1 AND smart_code IS NOT NULL;
    PRINT 'V604 — IX_spare_parts_smart_code creado.';
END
GO

-- ── engineering.die_components: queries por die_id + active ──────────────────
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_die_components_die_active'
               AND object_id = OBJECT_ID('engineering.die_components'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_die_active
    ON engineering.die_components(die_id, is_active)
    INCLUDE (position_code, revision_code, material_grade, coating_type, wear_class)
    WHERE is_active = 1;
    PRINT 'V604 — IX_die_components_die_active creado.';
END
GO

-- ── maintenance.stock_movements: queries por component_def_id + tipo ─────────
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_stock_movements_component_type'
               AND object_id = OBJECT_ID('maintenance.stock_movements'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_stock_movements_component_type
    ON maintenance.stock_movements(component_def_id, movement_type, created_at DESC)
    INCLUDE (quantity, work_order_id, lot_id);
    PRINT 'V604 — IX_stock_movements_component_type creado.';
END
GO

-- ── ai.embeddings: lookup por content_hash (idempotencia backfill) ──────────
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_embeddings_content_hash'
               AND object_id = OBJECT_ID('ai.embeddings'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_embeddings_content_hash
    ON ai.embeddings(content_hash)
    INCLUDE (entity_id, model_name);
    PRINT 'V604 — IX_embeddings_content_hash creado.';
END
GO

-- ── compliance.gdpr_consents: queries por staff + consent type ──────────────
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_gdpr_consents_staff_type_active'
               AND object_id = OBJECT_ID('compliance.gdpr_consents'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_gdpr_consents_staff_type_active
    ON compliance.gdpr_consents(staff_id, consent_type, is_active)
    INCLUDE (fecha_otorgamiento, fecha_revocacion);
    PRINT 'V604 — IX_gdpr_consents_staff_type_active creado.';
END
GO

-- ── Statistics update post-indexes ──────────────────────────────────────────
-- Force update stats afectadas (auto_update_stats=ON pero force para garantía)
UPDATE STATISTICS dbo.audit_ledger;
UPDATE STATISTICS knowledge.action_items;
UPDATE STATISTICS master.spare_parts;
UPDATE STATISTICS engineering.die_components;
UPDATE STATISTICS maintenance.stock_movements;
GO

-- ── Invariante meta: query plan health ──────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-PERF-MISSING-INDEX-IMPACT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-PERF-MISSING-INDEX-IMPACT',
        'Missing index avg_user_impact debe estar bajo 80 (alta urgencia)',
        N'sys.dm_db_missing_index_details suggestions con impact >80 indican
          índice crítico faltante. Continuous improvement BD performance.',
        'performance', 'BD', N'V604 Director 2026-05-31 BD perfecta',
        N'Top missing index impact < 80.',
        N'SELECT CASE WHEN MAX(avg_user_impact) > 80 THEN 1 ELSE 0 END AS violations '
        + N'FROM sys.dm_db_missing_index_details mid '
        + N'INNER JOIN sys.dm_db_missing_index_groups mig ON mig.index_handle = mid.index_handle '
        + N'INNER JOIN sys.dm_db_missing_index_group_stats migs ON migs.group_handle = mig.index_group_handle '
        + N'WHERE mid.database_id = DB_ID()',
        'LOW', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='604')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('604', 'V604_indexes_optimization.sql', '__V604_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V604 — 7 indexes nuevos + 1 invariante perf aplicado.';
GO
