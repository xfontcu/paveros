-- =============================================================================
-- V413 — Deduplicar master.materials: MAT-D2 y MAT-1.2379 son el mismo acero.
-- =============================================================================
-- ADR-019 BD perfecta v2 / sesión 2026-05-23.
--
-- Hallazgo: 2 entradas representan el mismo material:
--   MAT-1.2379  "Acero 1.2379 (D2)"   ← canónico (689 refs)
--   MAT-D2      "Acero D2 (1.2379)"   ← duplicado (1 ref)
--
-- Acciones:
--   1. Reasignar FKs material_id de MAT-D2 → MAT-1.2379 en las 8 tablas FK.
--   2. Reemplazar texto material_code en maintenance.material_traceability
--      (esa tabla usa código texto, no UUID).
--   3. Soft-delete MAT-D2 (is_active=0). NO hard-delete para preservar
--      historial auditable.
--   4. Idempotente: si MAT-D2 ya no existe o is_active=0, skip.
-- =============================================================================

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;

DECLARE @canonical UNIQUEIDENTIFIER = (SELECT id FROM master.materials WHERE code='MAT-1.2379');
DECLARE @duplicate UNIQUEIDENTIFIER = (SELECT id FROM master.materials WHERE code='MAT-D2' AND is_active=1);

IF @canonical IS NULL
BEGIN
    RAISERROR('V413 abort: canonical MAT-1.2379 no encontrado.', 16, 1);
    RETURN;
END

IF @duplicate IS NULL
BEGIN
    PRINT 'V413 SKIP: MAT-D2 ya no existe o está inactivo. Idempotente.';
    RETURN;
END

BEGIN TRANSACTION;

DECLARE @c_dc INT, @c_tl INT, @c_si INT, @c_rl INT,
        @c_nc INT, @c_we INT, @c_rml INT, @c_cl INT, @c_mt INT;

-- 1. engineering.die_components
UPDATE engineering.die_components
SET material_id = @canonical, modified_at = SYSDATETIME()
WHERE material_id = @duplicate;
SET @c_dc = @@ROWCOUNT;

-- 2. engineering.toollife_stats (stamped_material_id)
UPDATE engineering.toollife_stats
SET stamped_material_id = @canonical
WHERE stamped_material_id = @duplicate;
SET @c_tl = @@ROWCOUNT;

-- 3. logistics.stock_inventory
UPDATE logistics.stock_inventory
SET material_id = @canonical
WHERE material_id = @duplicate;
SET @c_si = @@ROWCOUNT;

-- 4. procurement.requisition_lines
UPDATE procurement.requisition_lines
SET material_id = @canonical
WHERE material_id = @duplicate;
SET @c_rl = @@ROWCOUNT;

-- 5. master.normalized_components (default_material_id)
UPDATE master.normalized_components
SET default_material_id = @canonical
WHERE default_material_id = @duplicate;
SET @c_nc = @@ROWCOUNT;

-- 6. engineering.wire_edm_calculations
UPDATE engineering.wire_edm_calculations
SET material_id = @canonical
WHERE material_id = @duplicate;
SET @c_we = @@ROWCOUNT;

-- 7. engineering.raw_material_lots
UPDATE engineering.raw_material_lots
SET material_id = @canonical
WHERE material_id = @duplicate;
SET @c_rml = @@ROWCOUNT;

-- 8. maintenance.component_lifecycle_log (stamped_material_id)
UPDATE maintenance.component_lifecycle_log
SET stamped_material_id = @canonical
WHERE stamped_material_id = @duplicate;
SET @c_cl = @@ROWCOUNT;

-- 9. maintenance.material_traceability — usa material_code (texto), no UUID.
UPDATE maintenance.material_traceability
SET material_code = 'MAT-1.2379'
WHERE material_code = 'MAT-D2';
SET @c_mt = @@ROWCOUNT;

-- 10. Soft-delete duplicado (preserva historial).
UPDATE master.materials
SET is_active = 0,
    modified_at = SYSDATETIME(),
    name = name + ' [DEPRECATED V413→MAT-1.2379]'
WHERE id = @duplicate;

COMMIT TRANSACTION;

PRINT 'V413 OK: MAT-D2 deduplicado → MAT-1.2379.';
PRINT '  die_components:                 ' + CAST(@c_dc AS VARCHAR);
PRINT '  toollife_stats:                 ' + CAST(@c_tl AS VARCHAR);
PRINT '  stock_inventory:                ' + CAST(@c_si AS VARCHAR);
PRINT '  requisition_lines:              ' + CAST(@c_rl AS VARCHAR);
PRINT '  normalized_components:          ' + CAST(@c_nc AS VARCHAR);
PRINT '  wire_edm_calculations:          ' + CAST(@c_we AS VARCHAR);
PRINT '  raw_material_lots:              ' + CAST(@c_rml AS VARCHAR);
PRINT '  component_lifecycle_log:        ' + CAST(@c_cl AS VARCHAR);
PRINT '  material_traceability (text):   ' + CAST(@c_mt AS VARCHAR);
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
VALUES (413, 'V413_dedupe_materials_mat_d2.sql', 'sha256:pending', SYSTEM_USER, SYSDATETIME(), 1);
GO
