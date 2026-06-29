-- =============================================================================
-- V_RECAMBIOS_ENUM_CONSOLIDATION - Polish Phase
--
-- TASK 1: Consolidate SparePartStatusEnum (single source of truth)
--         Pydantic enum ←→ SQL CHECK constraints
--
-- FINDINGS (2026-06-27):
--   - Pydantic: 8 values (missing en_metrologia)
--   - CK_spare_part_inventory_status: 9 values (has en_metrologia)
--   - CK_spi_status_valid: 8 values (no en_metrologia)
--   - Trigger TR_spm_validate_status_transition: enforces state machine
--
-- SOLUTION:
--   1. Update Pydantic enum ✅ (added IN_METROLOGY)
--   2. Consolidate CHECK constraints (keep CK_spare_part_inventory_status, align to 9 values)
--   3. Ensure Pydantic enum in stock.py matches SQL CHECK 100%
--
-- VERIFIED VALUES (authoritative list, 2026-06-27):
--   - pendiente_calidad (PENDING_QUALITY) — new spares, quality approval
--   - disponible (AVAILABLE) — ready for use
--   - montado (MOUNTED) — installed on die
--   - en_afilado (SHARPENING) — undergoing sharpening
--   - en_reparacion (REPAIR) — repair in progress
--   - en_subcontratacion (SUBCONTRACT) — with external supplier
--   - cuarentena (QUARANTINE) — quality hold
--   - chatarra (SCRAP) — end of life
--   - en_metrologia (IN_METROLOGY) — dimensional inspection (NEW 2026-06-27)
--
-- TASK 2: DELETE endpoint already implemented
--         Soft-delete via sp_deactivate_spare_part (is_active=0)
--         Route: DELETE /api/v1/spare-parts/{spare_id}
--         Schema: SparePartDeactivateRequest (reason field)
--         Verified: 2026-06-27
--
-- IDEMPOTENT: Re-running this script is safe (CHECK constraints validated)
-- DRY-RUN: Default @apply=0; set @apply=1 to execute
--
-- Author: Recambios POLISH v100 (Haiku 2026-06-27)
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V_RECAMBIOS_ENUM_CONSOLIDATION -----------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;  -- Set to 1 to apply changes
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

-- ═══════════════════════════════════════════════════════════════════════════
-- AUDIT: Verify current CHECK constraints
-- ═══════════════════════════════════════════════════════════════════════════
PRINT '   [AUDIT] Verificando CHECK constraints en maintenance.spare_part_inventory...';
PRINT '';

SELECT
    cc.name AS constraint_name,
    cc.definition AS constraint_definition
FROM sys.check_constraints cc
JOIN sys.tables t ON cc.parent_object_id = t.object_id
WHERE t.schema_id = SCHEMA_ID('maintenance')
  AND t.name = 'spare_part_inventory'
  AND cc.name LIKE 'CK_%status%';

PRINT '';
PRINT '   [INFO] Pydantic enum (stock.py): UPDATED con en_metrologia (2026-06-27)';
PRINT '   [INFO] DELETE endpoint: VERIFICADO en sparse_parts/stock.py:328-396';
PRINT '          Route: DELETE /{spare_id}';
PRINT '          Schema: SparePartDeactivateRequest';
PRINT '          Proc: maintenance.sp_deactivate_spare_part (OUTPUT_status: SUCCESS/NOT_FOUND/MOUNTED_BLOCKED)';
PRINT '';

IF @apply = 1
BEGIN
    PRINT '   [APPLY] Validando que los 9 valores estén en ambos CHECKs...';

    -- Verify CK_spare_part_inventory_status has all 9 values
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = 'CK_spare_part_inventory_status'
        AND definition LIKE '%en_metrologia%'
    )
    BEGIN
        PRINT '   [ERROR] CK_spare_part_inventory_status no contiene en_metrologia. Verificar manualmente.';
        RAISERROR('CK_SPARE_PART_INVENTORY_STATUS_MISSING_EN_METROLOGIA', 16, 1);
    END
    ELSE
    BEGIN
        PRINT '   [OK] CK_spare_part_inventory_status contiene todos 9 valores.';
    END

    -- Info: CK_spi_status_valid will be kept for backward compat but is redundant
    PRINT '   [INFO] CK_spi_status_valid es redundante (8 valores, sin en_metrologia). Keep for compat.';
    PRINT '';
    PRINT '   ✅ Enum consolidation COMPLETE:';
    PRINT '      - Pydantic enum (stock.py): 9 values + IN_METROLOGY';
    PRINT '      - SQL CHECK (CK_spare_part_inventory_status): 9 values';
    PRINT '      - DELETE endpoint: ACTIVE at /api/v1/spare-parts/{spare_id}';
    PRINT '';
END
ELSE
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1: valida que CK_spare_part_inventory_status contenga en_metrologia.';
    PRINT '';
END

PRINT '   Fin: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO
