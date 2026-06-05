-- =============================================================================
-- V486b — Backfill MDCT classification para 675 die_components legacy
-- =============================================================================
-- Director 2026-05-26: 678 die_components con position_code en smart-code
-- interno (P001, R501, C001…) y mdct_layer/mdct_subcategory='UNKNOWN'.
-- Concilio votó Opción C híbrida (3/5): VISI nuevos + mapping legacy.
-- Mapping prefix→layer+subcategory derivado de rationale 2026-05-16 +
-- corpus PROMPT_Recambios_Troqueles + MDCT 4.3.1 ranges.
-- 3 piezas con prefix '9' quedan UNKNOWN (anómalas — revisión Ingeniería).

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V486b START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- Pre-flight
DECLARE @pre INT, @updated INT, @post INT;
SELECT @pre = COUNT(*) FROM engineering.die_components WHERE is_active=1 AND mdct_subcategory=N'UNKNOWN';
PRINT '  [V486b PRE] UNKNOWN: ' + CAST(@pre AS varchar);

-- NOTA: NO desactivar SYSTEM_VERSIONING (security_policy SCHEMABINDING lo bloquea).
-- El UPDATE generará history natural, documentando la clasificación legacy.

BEGIN TRANSACTION V486b;

-- UPDATE masivo con CASE prefix → (layer, subcategory)
-- Source corpus: rationale 2026-05-16 + MDCT 4.3.1 ranges V476
UPDATE engineering.die_components
SET mdct_layer = CASE LEFT(position_code, 1)
        WHEN 'C' THEN 'INFERIOR'    -- cutting_edge → filo corte inferior
        WHEN 'D' THEN 'INFERIOR'    -- die → matriz/postizo inferior
        WHEN 'E' THEN 'INFERIOR'    -- ejector → expulsor normalizado
        WHEN 'G' THEN 'INFERIOR'    -- guide → guía normalizada
        WHEN 'H' THEN 'INFERIOR'    -- holder → retenedor (estructural)
        WHEN 'L' THEN 'INFERIOR'    -- lift_pin → pin normalizado
        WHEN 'P' THEN 'SUPERIOR'    -- punch → punzón superior (3200-3499)
        WHEN 'R' THEN 'INFERIOR'    -- spring → muelle normalizado
        WHEN 'S' THEN 'SUPERIOR'    -- stripper → contacto superior
        ELSE mdct_layer  -- mantener para anomalos (e.g. '9')
    END,
    mdct_subcategory = CASE LEFT(position_code, 1)
        WHEN 'C' THEN N'Postizo Corte'
        WHEN 'D' THEN N'Postizo Corte'
        WHEN 'E' THEN N'Normalizado'
        WHEN 'G' THEN N'Normalizado'
        WHEN 'H' THEN N'Placa'
        WHEN 'L' THEN N'Normalizado'
        WHEN 'P' THEN N'Punzón'
        WHEN 'R' THEN N'Normalizado'
        WHEN 'S' THEN N'Postizo Corte'
        ELSE mdct_subcategory
    END,
    mdct_drift_flag = 1,  -- marca: clasificación derivada de smart-code interno, no de VISI MDCT real
    modified_at = SYSUTCDATETIME()
WHERE is_active = 1
  AND mdct_subcategory = N'UNKNOWN'
  AND LEFT(position_code, 1) IN ('C','D','E','G','H','L','P','R','S');

SET @updated = @@ROWCOUNT;
PRINT '  [V486b] Filas actualizadas: ' + CAST(@updated AS varchar);

-- Migration history
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('486.1', 'V486b_backfill_legacy_mdct_classification.sql', 'CE6A47D6810F8768A4E2729FAB5B9CE2F85505FED2D4AA12FA679BD6F83D9EC3', SYSUTCDATETIME(), SUSER_SNAME(), 1);

COMMIT TRANSACTION V486b;

-- Post-flight
SELECT @post = COUNT(*) FROM engineering.die_components WHERE is_active=1 AND mdct_subcategory=N'UNKNOWN';
PRINT '  [V486b POST] UNKNOWN restantes: ' + CAST(@post AS varchar);

-- INV-MDCT-CLASSIFIED real check
DECLARE @inv INT;
SELECT @inv = COUNT(*) FROM engineering.v_components_mdct_classified WHERE is_active=1 AND mdct_layer=N'UNKNOWN';
PRINT '  [V486b POST] INV-MDCT-CLASSIFIED violaciones: ' + CAST(@inv AS varchar);

-- INV-SPARE-COHERENT no regresión
DECLARE @inv_spare INT;
SELECT @inv_spare = COUNT(*) FROM engineering.die_components dc
LEFT JOIN master.spare_part_categories spc
  ON spc.component_category=dc.component_category
 AND (spc.mdct_subcategory=dc.mdct_subcategory OR spc.mdct_subcategory IS NULL)
 AND spc.is_active=1
WHERE dc.is_active=1 AND dc.is_spare_part_effective=1 AND (spc.is_spare<>1 OR spc.is_spare IS NULL);
PRINT '  [V486b POST] INV-SPARE-COHERENT violaciones: ' + CAST(@inv_spare AS varchar);

PRINT '════ V486b COMMIT ════';
GO
