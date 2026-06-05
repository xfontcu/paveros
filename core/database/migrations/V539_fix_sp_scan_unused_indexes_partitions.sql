-- ============================================================================
-- V539 — Fix sp_scan_unused_indexes UNIQUE KEY violation por partitioned tables
-- ============================================================================
-- Bug 4 inventario BD 2026-05-28: el SP usa sys.dm_db_partition_stats que
-- retorna 1 fila POR PARTITION. Tablas particionadas como dbo.audit_ledger
-- (37 particiones) producen 37 filas con misma (schema, table, index) en la
-- subquery USING, causando UNIQUE KEY violation en INSERT del MERGE.
--
-- Fix: agregar con SUM(p.used_page_count) + GROUP BY para colapsar particiones.
-- Solo Aditivo: ALTER PROCEDURE.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

ALTER PROCEDURE ai.sp_scan_unused_indexes
AS
BEGIN
    SET NOCOUNT ON;
    SET QUOTED_IDENTIFIER ON;

    -- Escanea sys.dm_db_index_usage_stats e inserta candidatos NUEVOS en
    -- ai.index_drop_proposals. Solo índices NONCLUSTERED sin seeks/scans/lookups
    -- pero con user_updates > 0 (peso de mantenimiento sin beneficio de lectura).
    -- MERGE para no duplicar propuestas existentes (UQ en schema+table+index).
    --
    -- V539 fix: GROUP BY (schema, table, index) — agrega particiones para
    -- evitar 37 filas duplicadas en tablas particionadas.

    MERGE ai.index_drop_proposals AS tgt
    USING (
        SELECT
            s.name                                          AS schema_name,
            t.name                                          AS table_name,
            ix.name                                         AS index_name,
            MAX(N'0 seeks/scans/lookups con ' +
                CAST(ISNULL(us.user_updates,0) AS NVARCHAR(20)) +
                N' writes - candidato a eliminación (O-01 AI Index Scanner)')
                                                            AS reason,
            CAST(SUM(p.used_page_count) * 8192 AS BIGINT)   AS bytes_saved,
            MAX(ISNULL(us.user_updates, 0))                 AS user_updates_count
        FROM sys.indexes ix
        JOIN sys.tables  t  ON ix.object_id = t.object_id
        JOIN sys.schemas s  ON t.schema_id  = s.schema_id
        JOIN sys.dm_db_partition_stats p
            ON p.object_id = ix.object_id AND p.index_id = ix.index_id
        LEFT JOIN sys.dm_db_index_usage_stats us
            ON us.object_id   = ix.object_id
           AND us.index_id    = ix.index_id
           AND us.database_id = DB_ID()
        WHERE
            ix.type = 2                         -- NONCLUSTERED
            AND ix.is_primary_key         = 0
            AND ix.is_unique_constraint   = 0
            AND ix.is_disabled            = 0
            AND t.is_ms_shipped           = 0
            AND ISNULL(us.user_seeks,   0) = 0
            AND ISNULL(us.user_scans,   0) = 0
            AND ISNULL(us.user_lookups, 0) = 0
            AND ISNULL(us.user_updates, 0) > 0
        GROUP BY s.name, t.name, ix.name        -- V539 fix: agrega particiones
    ) AS src ON  tgt.schema_name = src.schema_name
             AND tgt.table_name  = src.table_name
             AND tgt.index_name  = src.index_name
    WHEN NOT MATCHED BY TARGET THEN INSERT
        (schema_name, table_name, index_name, reason, bytes_saved, user_updates_count)
    VALUES
        (src.schema_name, src.table_name, src.index_name, src.reason,
         src.bytes_saved, src.user_updates_count);

    DECLARE @inserted INT = @@ROWCOUNT;
    RAISERROR(N'[sp_scan_unused_indexes] Nuevos candidatos insertados: %d', 0, 1, @inserted) WITH NOWAIT;
END;
GO

PRINT '✅ V539 APLICADA — sp_scan_unused_indexes GROUP BY para partitions';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='539')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('539', 'V539_fix_sp_scan_unused_indexes_partitions.sql', '__V539_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
