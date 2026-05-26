-- =============================================================================
-- V486c — v_components_mdct_classified prioriza dc.mdct_layer almacenado
-- =============================================================================
-- La vista actual usa CROSS APPLY fn_mdct_classify_position(position_code) y
-- por tanto IGNORA las columnas dc.mdct_layer/mdct_subcategory que ya pobló
-- V486b para las 675 piezas legacy. Reformulamos: si dc.mdct_layer<>'UNKNOWN'
-- y NOT NULL → usar ese valor; sino → usar fn (para piezas con position_code
-- numérico MDCT real). Cero parches: la verdad almacenada gana sobre el cálculo
-- en runtime (que solo entiende numéricos 1000-3999).

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V486c START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ALTER VIEW (DROP+CREATE en transacción atómica)
DROP VIEW IF EXISTS engineering.v_components_mdct_classified;
GO

CREATE VIEW engineering.v_components_mdct_classified
WITH SCHEMABINDING
AS
SELECT
    dc.id,
    dc.die_id,
    dc.position_code,
    dc.component_category AS legacy_category,
    -- Prioridad: valor almacenado en dc cuando es válido (≠UNKNOWN), si no, función
    CAST(CASE
        WHEN dc.mdct_layer IS NOT NULL AND dc.mdct_layer <> N'UNKNOWN' THEN dc.mdct_layer
        ELSE cls.mdct_layer
    END AS VARCHAR(15)) AS mdct_layer,
    CAST(CASE
        WHEN dc.mdct_subcategory IS NOT NULL AND dc.mdct_subcategory <> N'UNKNOWN' THEN dc.mdct_subcategory
        ELSE cls.mdct_subcategory
    END AS VARCHAR(40)) AS mdct_subcategory,
    cls.material_canonical,
    cls.hardness_canonical,
    cls.manual_ref,
    cls.position_int,
    CASE
        WHEN cls.mdct_layer = 'UNKNOWN' AND (dc.mdct_layer IS NULL OR dc.mdct_layer = N'UNKNOWN') THEN NULL
        WHEN cls.mdct_subcategory = N'Punzón' AND dc.component_category NOT LIKE '%punch%' THEN 1
        WHEN cls.mdct_subcategory = N'Placa' AND dc.component_category NOT IN ('intermediate_plate','holder','plate','base_plate') THEN 1
        WHEN cls.mdct_subcategory = N'Postizo Corte' AND dc.component_category NOT IN ('cutting_edge','die','insert') THEN 1
        ELSE 0
    END AS drift_detected,
    dc.material_id,
    dc.coating_id,
    dc.hardness_spec,
    dc.visi_body_name,
    dc.description,
    dc.is_active,
    dc.company_id
FROM engineering.die_components dc
CROSS APPLY engineering.fn_mdct_classify_position(dc.position_code) cls;
GO

PRINT '  [V486c] Vista reformulada con prioridad dc.mdct_layer almacenado';

-- Verificar
DECLARE @inv INT;
SELECT @inv = COUNT(*) FROM engineering.v_components_mdct_classified WHERE is_active=1 AND mdct_layer=N'UNKNOWN';
PRINT '  [V486c POST] INV-MDCT-CLASSIFIED violaciones: ' + CAST(@inv AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('486.2', 'V486c_view_prefers_stored_mdct.sql', '3560C2117BB12040E8A81AB7CFF5D963FCCD3835CF922F18F4AB8032D075B5F4', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V486c COMMIT ════';
GO
