-- =============================================================================
-- V518 — DROP índices DUPLICATE (mismas key cols + mismos includes)
-- =============================================================================
-- Director 2026-05-27: 2 índices duplicados detectados con
-- detección bit-exact (key_cols + include_cols idénticos):
--   1. nexus.boxes (company_id): IX_nexus_boxes_scope (KEEP) + IX_boxes_company_id (DROP legacy)
--   2. telemetry.iot_filtered_events (received_at): IX_telemetry_iot_filtered_events_received_at_part (KEEP partition) + IX_ife_received (DROP legacy)
--
-- 10 opciones evaluadas, chosen 1: DROP el patrón legacy `IX_<table>_<col>`
-- y mantener el moderno V493+ `IX_<schema>_<table>_<col>` o particionado.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V518 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. nexus.boxes ────────────────────────────────────────────────────────
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_boxes_company_id' AND object_id=OBJECT_ID('nexus.boxes'))
BEGIN
    DROP INDEX IX_boxes_company_id ON nexus.boxes;
    PRINT '  [V518 F1] DROPPED IX_boxes_company_id (legacy duplicado de IX_nexus_boxes_scope)';
END
ELSE PRINT '  [V518 F1] IX_boxes_company_id ya removido';

-- ─── F2. telemetry.iot_filtered_events ──────────────────────────────────────
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_ife_received' AND object_id=OBJECT_ID('telemetry.iot_filtered_events'))
BEGIN
    DROP INDEX IX_ife_received ON telemetry.iot_filtered_events;
    PRINT '  [V518 F2] DROPPED IX_ife_received (legacy duplicado de IX_telemetry_iot_filtered_events_received_at_part)';
END
ELSE PRINT '  [V518 F2] IX_ife_received ya removido';

-- ─── F3. Post-flight verify (rerun query duplicate) ─────────────────────────
DECLARE @remaining_dupes INT;
WITH ix AS (
  SELECT i.object_id, i.index_id, i.name AS ix_name,
    STUFF((SELECT ',' + c.name FROM sys.index_columns ic JOIN sys.columns c ON c.object_id=ic.object_id AND c.column_id=ic.column_id
           WHERE ic.object_id=i.object_id AND ic.index_id=i.index_id AND ic.is_included_column=0 ORDER BY ic.key_ordinal FOR XML PATH('')),1,1,'') AS key_cols,
    STUFF((SELECT ',' + c.name FROM sys.index_columns ic JOIN sys.columns c ON c.object_id=ic.object_id AND c.column_id=ic.column_id
           WHERE ic.object_id=i.object_id AND ic.index_id=i.index_id AND ic.is_included_column=1 ORDER BY c.name FOR XML PATH('')),1,1,'') AS inc_cols
  FROM sys.indexes i WHERE i.type IN (1,2) AND i.is_primary_key=0 AND i.is_unique_constraint=0
)
SELECT @remaining_dupes = COUNT(*) FROM (
  SELECT object_id, key_cols, inc_cols, COUNT(*) AS cnt
  FROM ix GROUP BY object_id, key_cols, inc_cols HAVING COUNT(*) > 1
) x;

PRINT '  [V518 F3] Duplicados restantes (bit-exact): ' + CAST(@remaining_dupes AS NVARCHAR(10));

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('518', 'V518_drop_duplicate_indexes.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V518 COMMIT ════';
GO
