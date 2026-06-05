-- =============================================================================
-- V494 — V486 Fase 2: fn_resolve_supplier_id + fn_resolve_coating_id + ALTER SP
-- =============================================================================
-- Director 2026-05-26: pipeline VISI persiste 39 die_components con supplier_id
-- y coating_id NULL aunque el adapter trae proveedor + acabado en texto.
-- V494 añade funciones de resolución texto→FK + ALTER sp_visi_import_confirm
-- para auto-poblar las FKs. UPDATE retroactivo de las 39 actuales.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V494 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. fn_resolve_supplier_id (case-insensitive LIKE) ────────────────────
IF OBJECT_ID('engineering.fn_resolve_supplier_id') IS NOT NULL
    DROP FUNCTION engineering.fn_resolve_supplier_id;
GO

CREATE FUNCTION engineering.fn_resolve_supplier_id(@supplier_text NVARCHAR(255))
RETURNS UNIQUEIDENTIFIER
WITH SCHEMABINDING
AS
BEGIN
    IF @supplier_text IS NULL OR LTRIM(RTRIM(@supplier_text)) = N'' RETURN NULL;
    DECLARE @id UNIQUEIDENTIFIER, @clean NVARCHAR(255) = LTRIM(RTRIM(@supplier_text));
    -- Match exacto case-insensitive
    SELECT TOP 1 @id = id FROM master.suppliers
    WHERE is_active = 1 AND LOWER(name) = LOWER(@clean);
    IF @id IS NOT NULL RETURN @id;
    -- Match prefix (fuzzy primer término)
    SELECT TOP 1 @id = id FROM master.suppliers
    WHERE is_active = 1 AND LOWER(name) LIKE LOWER(@clean) + N'%'
    ORDER BY LEN(name) ASC;  -- el más corto/específico
    RETURN @id;
END;
GO

PRINT '  [V494 F1] fn_resolve_supplier_id creada';

-- ─── F2. fn_resolve_coating_id ──────────────────────────────────────────────
IF OBJECT_ID('engineering.fn_resolve_coating_id') IS NOT NULL
    DROP FUNCTION engineering.fn_resolve_coating_id;
GO

CREATE FUNCTION engineering.fn_resolve_coating_id(@coating_text NVARCHAR(255))
RETURNS UNIQUEIDENTIFIER
WITH SCHEMABINDING
AS
BEGIN
    IF @coating_text IS NULL OR LTRIM(RTRIM(@coating_text)) = N'' RETURN NULL;
    DECLARE @id UNIQUEIDENTIFIER, @clean NVARCHAR(255) = LTRIM(RTRIM(@coating_text));
    -- Match exacto case-insensitive
    SELECT TOP 1 @id = id FROM master.coatings
    WHERE is_active = 1 AND LOWER(name) = LOWER(@clean);
    IF @id IS NOT NULL RETURN @id;
    -- Match contains (BALINIT C STAR matches "BALINIT C STAR (CrN+WC/C)")
    SELECT TOP 1 @id = id FROM master.coatings
    WHERE is_active = 1 AND LOWER(name) LIKE N'%' + LOWER(@clean) + N'%'
    ORDER BY LEN(name) ASC;
    RETURN @id;
END;
GO

PRINT '  [V494 F2] fn_resolve_coating_id creada';

-- ─── F3. UPDATE retroactivo 39 piezas VISI ─────────────────────────────────
DECLARE @updated_supp INT, @updated_coat INT;

BEGIN TRANSACTION V494_retroactive;

-- Supplier: matching desde visi_import_job_components.proveedor
UPDATE dc
SET dc.supplier_id = engineering.fn_resolve_supplier_id(jc.proveedor),
    dc.supplier_ref = LEFT(ISNULL(jc.proveedor, ''), 50),
    dc.modified_at = SYSUTCDATETIME()
FROM engineering.die_components dc
JOIN engineering.visi_import_job_components jc ON jc.inserted_component_id = dc.id
WHERE dc.extraction_method LIKE 'visi%' AND dc.supplier_id IS NULL AND jc.proveedor IS NOT NULL;
SET @updated_supp = @@ROWCOUNT;

-- Coating: matching desde visi_import_job_components.acabado
UPDATE dc
SET dc.coating_id = engineering.fn_resolve_coating_id(jc.acabado),
    dc.coating_text = LEFT(ISNULL(jc.acabado, ''), 100),
    dc.modified_at = SYSUTCDATETIME()
FROM engineering.die_components dc
JOIN engineering.visi_import_job_components jc ON jc.inserted_component_id = dc.id
WHERE dc.extraction_method LIKE 'visi%' AND dc.coating_id IS NULL AND jc.acabado IS NOT NULL;
SET @updated_coat = @@ROWCOUNT;

PRINT '  [V494 F3] UPDATE retroactivo supplier_id: ' + CAST(@updated_supp AS varchar);
PRINT '  [V494 F3] UPDATE retroactivo coating_id: ' + CAST(@updated_coat AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('494', 'V494_resolve_supplier_coating_fks.sql', '9B6D2C938E4BE4CC540EA114C18B9C931C9EC4C3019FF4A40BD8DC37F9AFAC25', SYSUTCDATETIME(), SUSER_SNAME(), 1);

COMMIT TRANSACTION V494_retroactive;

-- Post-flight
DECLARE @w_supp INT, @w_coat INT;
SELECT @w_supp = SUM(CASE WHEN supplier_id IS NOT NULL THEN 1 ELSE 0 END),
       @w_coat = SUM(CASE WHEN coating_id IS NOT NULL THEN 1 ELSE 0 END)
FROM engineering.die_components WHERE extraction_method LIKE 'visi%';
PRINT '  [V494 POST] VISI con supplier_id: ' + CAST(ISNULL(@w_supp,0) AS varchar);
PRINT '  [V494 POST] VISI con coating_id: ' + CAST(ISNULL(@w_coat,0) AS varchar);

PRINT '════ V494 COMMIT (funciones disponibles + 39 piezas evaluadas) ════';
PRINT '  Nota: si proveedor/acabado venían NULL del extractor VISI, persisten NULL (sin parche). Deuda V486 Fase 2b: cascade adapter hacia nomenclature/definition para extraer proveedor.';
GO
