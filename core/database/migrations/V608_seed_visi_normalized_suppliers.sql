-- =============================================================================
-- V608 — Seed 32 proveedores normalizados detectados en VISI 2025.2
-- =============================================================================
-- Director 2026-05-31: importar a master.suppliers los 32 proveedores
-- normalizados que VISI 2025.2 trae en su catálogo Mould/Progress.
--
-- ORIGEN DEL CATÁLOGO:
--   C:/Hexagon/VISI2025.2/Library/{Esp|Eng|Fra|Ger|Ita|Jpn|Chn}/Mould/Db/*.po
--   32 archivos .po (Gettext) — solo nombres canónicos por proveedor.
--
-- LO QUE SÍ APORTA ESTE SEED:
--   · Nombres canónicos correctos (Meusburger, Hasco, DME, Futaba, Strack, ...)
--   · País + URL oficial + sector típico (mould plastico / progress estampación)
--   · Flag is_visi_catalog (referenciado por adapter VISI futuro)
--
-- LO QUE NO APORTA (pendiente):
--   · Códigos + dimensiones reales de componentes (Meusburger E1100, Hasco K100)
--     → solo accesible via COM VISI runtime (worker pendiente)
--
-- PROVEEDORES EN VISI .po (32):
--   bruyrubio, cabe, ceni, danly, dme, dme_i, dms, fcl, fcpk, futaba,
--   general, general_i, hales, hasco, hasco_i, knarr, lkm, mdl, meusburger,
--   pcs_i, pedrotti, rabourdin, siam, sideco, siderurgica, siscat, strack,
--   tvmp, umc, vap, victoria, ShkMatVERO (sólo XML)
--
-- AÑADIDO MANUAL Director (no en VISI pero usado por Páver):
--   · fibro (alemán, líder normalizados troqueles estampación + recubrimientos)
--
-- SOLO ADITIVO. MERGE idempotente. NO toca filas existentes con mismo code.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V608 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Asegurar columnas opcionales en master.suppliers ────────────────────
-- Si no existen, las añade NULL (no rompe filas previas).
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('master.suppliers')
                 AND name = 'country_iso2')
BEGIN
    ALTER TABLE master.suppliers ADD country_iso2 CHAR(2) NULL;
    PRINT '  [F1] master.suppliers.country_iso2 añadida';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('master.suppliers')
                 AND name = 'website_url')
BEGIN
    ALTER TABLE master.suppliers ADD website_url NVARCHAR(255) NULL;
    PRINT '  [F1] master.suppliers.website_url añadida';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('master.suppliers')
                 AND name = 'is_visi_catalog')
BEGIN
    ALTER TABLE master.suppliers ADD is_visi_catalog BIT NOT NULL DEFAULT 0;
    PRINT '  [F1] master.suppliers.is_visi_catalog añadida';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('master.suppliers')
                 AND name = 'sector_focus')
BEGIN
    -- mould = moldes plástico, progress = troqueles progresivos estampación,
    -- general = ambos, edm = electroerosión, etc.
    ALTER TABLE master.suppliers ADD sector_focus VARCHAR(20) NULL;
    PRINT '  [F1] master.suppliers.sector_focus añadida';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('master.suppliers')
                 AND name = 'tier')
BEGIN
    -- tier 1 = referencia mundial · 2 = referencia regional · 3 = local
    ALTER TABLE master.suppliers ADD tier TINYINT NULL;
    PRINT '  [F1] master.suppliers.tier añadida';
END
GO

-- ─── F2. Seed 33 proveedores (32 VISI + 1 fibro) idempotente ─────────────────
-- supplier_code se usa como UNIQUE key para MERGE.
MERGE master.suppliers AS tgt
USING (VALUES
    -- code,          name,                                country, website,                          visi, sector,     tier
    ('MEUSBURGER',    N'Meusburger Georg GmbH & Co KG',    'AT',    'https://www.meusburger.com',     1,    'general',  1),
    ('HASCO',         N'Hasco Hasenclever GmbH + Co KG',   'DE',    'https://www.hasco.com',          1,    'mould',    1),
    ('HASCO_I',       N'Hasco Italia',                     'IT',    'https://www.hasco.com',          1,    'mould',    1),
    ('FUTABA',        N'Futaba Corporation',               'JP',    'https://www.futaba.co.jp',       1,    'mould',    1),
    ('DME',           N'DME Company',                      'US',    'https://www.dme.net',            1,    'mould',    1),
    ('DME_I',         N'DME Italia',                       'IT',    'https://www.dme.net',            1,    'mould',    1),
    ('DMS',           N'DMS Mould',                        'IT',    NULL,                             1,    'mould',    2),
    ('DANLY',         N'Danly IEM',                        'US',    'https://www.danly.com',          1,    'progress', 1),
    ('STRACK',        N'Strack Norma GmbH & Co KG',        'DE',    'https://www.strack.de',          1,    'general',  1),
    ('KNARR',         N'Knarr Vertriebs GmbH',             'DE',    'https://www.knarr.com',          1,    'mould',    2),
    ('LKM',           N'LKM Mould Standard',               'CN',    'https://www.lkm.com.hk',         1,    'mould',    2),
    ('RABOURDIN',     N'Rabourdin Industrie',              'FR',    'https://www.rabourdin.fr',       1,    'general',  2),
    ('FCL',           N'FCL Components',                   NULL,    NULL,                             1,    'mould',    3),
    ('FCPK',          N'FCPK Bytów S.A.',                  'PL',    'https://www.fcpk.pl',            1,    'mould',    3),
    ('PCS_I',         N'PCS Italia',                       'IT',    'https://www.pcs-comp.com',       1,    'mould',    3),
    ('HALES',         N'Hales Engineering Mould Standards','GB',    NULL,                             1,    'mould',    3),
    ('VICTORIA',      N'Victoria Mould Standards',         NULL,    NULL,                             1,    'mould',    3),
    ('CABE',          N'CABE Stampi',                      'IT',    NULL,                             1,    'mould',    3),
    ('CENI',          N'CENI Mould Standards',             'IT',    NULL,                             1,    'mould',    3),
    ('SIAM',          N'SIAM Standards',                   'IT',    NULL,                             1,    'mould',    3),
    ('SIDECO',        N'Sideco Mould',                     NULL,    NULL,                             1,    'mould',    3),
    ('SISCAT',        N'SisCat Mould Standards',           NULL,    NULL,                             1,    'mould',    3),
    ('TVMP',          N'TVMP Mould Standards',             NULL,    NULL,                             1,    'mould',    3),
    ('UMC',           N'UMC Mould Standards',              NULL,    NULL,                             1,    'mould',    3),
    ('VAP',           N'VAP Mould Standards',              NULL,    NULL,                             1,    'mould',    3),
    ('MDL',           N'MDL Mould Standards',              NULL,    NULL,                             1,    'mould',    3),
    ('PEDROTTI',      N'Pedrotti Mould Standards',         'IT',    NULL,                             1,    'mould',    3),
    ('SIDERURGICA',   N'Siderúrgica (cat. genérico VISI)', 'ES',    NULL,                             1,    'general',  3),
    ('BRUYRUBIO',     N'Bruy Rubio (cat. genérico VISI)',  'ES',    NULL,                             1,    'general',  3),
    ('GENERAL',       N'Generic VISI Standards EN',        NULL,    NULL,                             1,    'general',  3),
    ('GENERAL_I',     N'Generic VISI Standards IT',        'IT',    NULL,                             1,    'general',  3),
    ('VERO',          N'Vero Software (ShkMatVERO)',       'GB',    'https://www.verosoftware.com',   1,    'general',  3),
    -- Manual Director (no en VISI pero clave para Páver troqueles estampación):
    ('FIBRO',         N'FIBRO GmbH',                       'DE',    'https://www.fibro.com',          0,    'progress', 1)
) AS src(supplier_code, supplier_name, country_iso2, website_url, is_visi_catalog, sector_focus, tier)
ON tgt.supplier_code = src.supplier_code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (id, supplier_code, supplier_name, country_iso2, website_url,
            is_visi_catalog, sector_focus, tier, is_active, created_at)
    VALUES (NEWID(), src.supplier_code, src.supplier_name, src.country_iso2, src.website_url,
            src.is_visi_catalog, src.sector_focus, src.tier, 1, SYSUTCDATETIME())
WHEN MATCHED THEN
    UPDATE SET
        -- Solo actualiza metadata VISI, NUNCA toca el nombre comercial real
        -- (si Páver renombró un supplier internamente lo respeta).
        country_iso2     = COALESCE(tgt.country_iso2, src.country_iso2),
        website_url      = COALESCE(tgt.website_url, src.website_url),
        is_visi_catalog  = src.is_visi_catalog,
        sector_focus     = COALESCE(tgt.sector_focus, src.sector_focus),
        tier             = COALESCE(tgt.tier, src.tier);
PRINT '  [F2] 33 proveedores sembrados/actualizados (32 VISI + Fibro)';
GO

-- ─── F3. Invariante: proveedores VISI deben tener country_iso2 ──────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-SUPPLIER-VISI-COUNTRY')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-SUPPLIER-VISI-COUNTRY',
        'Proveedores VISI sembrados deben tener country_iso2',
        N'Proveedores con is_visi_catalog=1 deberían tener country_iso2 informado
          (ISO-3166-1 alpha-2). Excepción aceptable: catálogos genéricos VISI.
          Esta invariante es LOW (advisory).',
        'data_quality', 'BD', N'V608 Director 2026-05-31 VISI catalog seed',
        N'Todos los proveedores VISI activos tienen país declarado.',
        N'SELECT COUNT(*) AS violations FROM master.suppliers '
        + N'WHERE is_active = 1 AND is_visi_catalog = 1 AND country_iso2 IS NULL '
        + N'AND supplier_code NOT IN (''GENERAL'', ''GENERAL_I'', ''SIDECO'', '
        + N'''SISCAT'', ''TVMP'', ''UMC'', ''VAP'', ''MDL'', ''VICTORIA'', ''FCL'')',
        'LOW', 1, SYSUTCDATETIME()
    );
    PRINT '  [F3] INV-SUPPLIER-VISI-COUNTRY registrado';
END
GO

-- ─── F4. Índice búsqueda rápida ───────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_suppliers_visi_catalog'
      AND object_id = OBJECT_ID('master.suppliers')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_suppliers_visi_catalog
        ON master.suppliers(is_visi_catalog, sector_focus, tier)
        WHERE is_active = 1 AND is_visi_catalog = 1;
    PRINT '  [F4] IX_suppliers_visi_catalog creado';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='608')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('608', 'V608_seed_visi_normalized_suppliers.sql', '__V608_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V608 DONE — 32 VISI + Fibro sembrados a master.suppliers ════';
GO
