-- =============================================================================
-- V625 — Country of Origin + CN Code (Nomenclatura Combinada UE aduanas)
-- =============================================================================
-- CONTEXTO LEGAL:
--   · La Nomenclatura Combinada (CN) de la UE es el sistema de clasificación
--     arancelaria obligatorio para declaraciones CBAM, Intrastat, DUA de importación
--     y exportación. Capítulo 72 (hierro y acero) y 73 (manufacturas) son los
--     relevantes para troqueles y sus componentes.
--   · CBAM Annex I lista bienes por código CN: hierro y acero (CN 72xx/73xx),
--     aluminio (CN 76xx), fertilizantes, cemento, electricidad, hidrógeno.
--   · El país de origen del material puede diferir del país del proveedor
--     (un distribuidor alemán puede suministrar acero de origen chino).
--   · Esta migración añade trazabilidad origen en dos niveles:
--       1. master.materials: país + CN code del material en catálogo
--       2. engineering.die_components: override por proveedor/lote específico
--
-- TABLAS MODIFICADAS:
--   · ALTER master.materials — 3 columnas (country_of_origin_iso2, cn_code, cbam_goods)
--   · ALTER engineering.die_components — 2 columnas (material_country_of_origin,
--     supplier_country)
--
-- SEED CN CODES: no aplica (CN codes se introducen al registrar materiales).
-- Referencia: https://ec.europa.eu/taxation_customs/dds2/taric/taric_consultation.jsp
--
-- SOLO ADITIVO. CERO DROP. Idempotente completo.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
USE PaverBD;
GO

PRINT '════ V625 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ALTER master.materials — country_of_origin_iso2 ─────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('master.materials') AND name = 'country_of_origin_iso2'
)
BEGIN
    ALTER TABLE master.materials
        ADD country_of_origin_iso2 CHAR(2) NULL;
    -- ISO 3166-1 alpha-2 del país de origen del material.
    -- Ejemplo: 'DE' (Thyssen), 'AT' (Böhler/voestalpine), 'SE' (Uddeholm/SSAB),
    --          'CN' (barata pero CBAM aplicable), 'IN', 'TR'.
    -- NULL = no especificado en catálogo (rellenar al homologar material).
    PRINT '  [F1a] master.materials.country_of_origin_iso2 añadida';
END
ELSE PRINT '  [F1a] country_of_origin_iso2 ya existía en master.materials';
GO

-- ─── F2. ALTER master.materials — cn_code ────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('master.materials') AND name = 'cn_code'
)
BEGIN
    ALTER TABLE master.materials
        ADD cn_code VARCHAR(10) NULL;
    -- Código Nomenclatura Combinada UE (8 dígitos numéricos + subposición).
    -- Ejemplos tooling:
    --   7228 30 20 — barras de acero para herramientas (tool steel)
    --   7228 50 20 — barras de acero rápido (HSS)
    --   7229 20 00 — alambre de acero inoxidable
    --   7604 29 10 — perfiles aluminio aleaciones
    -- Fuente autoritativa: EUR-Lex TARIC / DG TAXUD.
    PRINT '  [F2a] master.materials.cn_code añadida';
END
ELSE PRINT '  [F2a] cn_code ya existía en master.materials';
GO

-- ─── F3. ALTER master.materials — cbam_goods ─────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('master.materials') AND name = 'cbam_goods'
)
BEGIN
    ALTER TABLE master.materials
        ADD cbam_goods BIT NOT NULL
            CONSTRAINT DF_materials_cbam_goods DEFAULT 0;
    -- 1 = el material está en el Annex I CBAM (EU 2023/956):
    --     hierro/acero (CN 72-73), aluminio (CN 76), cemento, fertilizantes,
    --     electricidad, hidrógeno.
    -- 0 = fuera de scope CBAM (normalizado DIN, elastómeros, etc.)
    -- Permite filtrar rápidamente materiales sujetos a declaración CBAM.
    PRINT '  [F3a] master.materials.cbam_goods añadida (DEFAULT 0)';
END
ELSE PRINT '  [F3a] cbam_goods ya existía en master.materials';
GO

-- ─── F4. Actualizar cbam_goods=1 en materiales acero/aluminio conocidos ───────
-- Marca automáticamente los materiales registrados en master.materials
-- cuyo código CN corresponde a Annex I CBAM (CN 72xx / 73xx / 76xx).
-- Idempotente: UPDATE SET cbam_goods=1 WHERE coincide prefijo CN.
UPDATE master.materials
    SET cbam_goods = 1
WHERE cbam_goods = 0
  AND (
      -- Hierro y acero (CN Capítulo 72)
      cn_code LIKE '72%'
      -- Manufacturas de hierro y acero (CN Capítulo 73) — troqueles y componentes
   OR cn_code LIKE '73%'
      -- Aluminio y sus manufacturas (CN Capítulo 76)
   OR cn_code LIKE '76%'
  );
IF @@ROWCOUNT > 0
    PRINT '  [F4] master.materials: cbam_goods=1 propagado a materiales CN 72xx/73xx/76xx existentes';
ELSE
    PRINT '  [F4] master.materials: sin materiales CN existentes que actualizar (normal en dev)';
GO

-- ─── F5. Índice en master.materials para lookup CBAM ─────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_materials_cbam_goods'
      AND object_id = OBJECT_ID('master.materials')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_materials_cbam_goods
        ON master.materials(cbam_goods, country_of_origin_iso2)
        INCLUDE (cn_code)
        WHERE cbam_goods = 1;
    PRINT '  [F5] IX_materials_cbam_goods creado (filtrado cbam_goods=1)';
END
GO

-- ─── F6. ALTER engineering.die_components — material_country_of_origin ────────
-- Override por componente: permite que un mismo material genérico tenga
-- origen diferente según lote/proveedor en ese pedido concreto.
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'material_country_of_origin'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD material_country_of_origin CHAR(2) NULL;
    -- Sobreescribe master.materials.country_of_origin_iso2 si el proveedor
    -- ha suministrado material de origen diferente al del catálogo.
    -- NULL = heredar de master.materials.country_of_origin_iso2.
    -- Ejemplo: material catalogado como 'DE' pero lote específico fabricado en 'CN'.
    PRINT '  [F6a] engineering.die_components.material_country_of_origin añadida';
END
ELSE PRINT '  [F6a] material_country_of_origin ya existía en die_components';
GO

-- ─── F7. ALTER engineering.die_components — supplier_country ──────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'supplier_country'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD supplier_country CHAR(2) NULL;
    -- País del proveedor que suministró el material/componente.
    -- DISTINTO de material_country_of_origin: el distribuidor puede ser EU
    -- pero el material ser de origen asiático (relevante para CBAM).
    -- Complementa la cadena de trazabilidad: origen_material → proveedor → componente.
    PRINT '  [F7a] engineering.die_components.supplier_country añadida';
END
ELSE PRINT '  [F7a] supplier_country ya existía en die_components';
GO

-- ─── F8. Índice para trazabilidad origen en die_components ────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_origin_country'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_origin_country
        ON engineering.die_components(material_country_of_origin, supplier_country)
        WHERE material_country_of_origin IS NOT NULL OR supplier_country IS NOT NULL;
    PRINT '  [F8] IX_die_components_origin_country creado';
END
GO

-- ─── F9. migration_history ────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '625')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '625', 'V625_country_origin_cn_code.sql', '__V625_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V625 DONE — 3 cols master.materials + 2 cols die_components + IX + cbam_goods propagado ════';
GO
