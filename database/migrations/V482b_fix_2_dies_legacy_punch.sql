-- =============================================================================
-- V482b — Fix legacy data: 2 piezas con component_category='die' incorrecto
-- =============================================================================
-- Director: Xavier Fontcuberta
-- Fecha: 2026-05-26
-- Origen: post-flight V482 detectó 2 violaciones residuales en INV-SPARE-COHERENT
-- Causa raíz: dato legacy con component_category='die' pero pos 3200/3206 ∈ rango Punzón MDCT 4.3.1
-- Doctrina: cero parches — arreglar en hilo actual antes de avanzar al siguiente

USE PaverBD;
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

DECLARE @before INT, @after INT;

BEGIN TRANSACTION V482b_fix_2_dies;

-- Snapshot pre
SELECT @before = COUNT(*)
FROM engineering.die_components dc
LEFT JOIN master.spare_part_categories spc
    ON  spc.component_category = dc.component_category
    AND (spc.mdct_subcategory = dc.mdct_subcategory OR spc.mdct_subcategory IS NULL)
    AND spc.is_active = 1
WHERE dc.is_active = 1
  AND dc.is_spare_part_effective = 1
  AND (spc.is_spare <> 1 OR spc.is_spare IS NULL);

PRINT CONCAT('[V482b PRE] Violaciones INV-SPARE-COHERENT: ', @before);

-- Reclasificar las 2 piezas legacy (system-versioned crea historial auto)
UPDATE engineering.die_components
SET component_category = 'punch',
    modified_at = SYSUTCDATETIME()
WHERE smart_code_canonical IN (N'3200-_-//-2303', N'3206-_-//-2303')
  AND component_category = 'die'
  AND mdct_subcategory = N'Punzón'
  AND position_code IN ('3200','3206');

IF @@ROWCOUNT <> 2
    THROW 50482, 'V482b: esperaba reclasificar exactamente 2 piezas, conteo distinto', 3;

-- Post
SELECT @after = COUNT(*)
FROM engineering.die_components dc
LEFT JOIN master.spare_part_categories spc
    ON  spc.component_category = dc.component_category
    AND (spc.mdct_subcategory = dc.mdct_subcategory OR spc.mdct_subcategory IS NULL)
    AND spc.is_active = 1
WHERE dc.is_active = 1
  AND dc.is_spare_part_effective = 1
  AND (spc.is_spare <> 1 OR spc.is_spare IS NULL);

PRINT CONCAT('[V482b POST] Violaciones INV-SPARE-COHERENT: ', @after);

-- Registro
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('482.1', 'V482b_fix_2_dies_legacy_punch.sql', '54B095A4D9E28668A642301C311AC5AC8FEE9FAF183BA444D1A673BB1FA0CBBD', SYSUTCDATETIME(), SUSER_SNAME(), 1);

COMMIT TRANSACTION V482b_fix_2_dies;
PRINT '[V482b] COMMIT — 2 piezas legacy reclasificadas de die→punch';
GO
