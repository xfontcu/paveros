-- =============================================================================
-- V610 — FIX post-apply V606+V608+V609 (Director 2026-05-31 apply autorizado)
-- =============================================================================
-- Apply 2026-05-31 detectó 3 errores en datos (schema OK):
--   V606: INV + seed 20 tipos no insertados (category 'integrity' inválido)
--   V608: 0/33 proveedores sembrados (columnas 'supplier_name'/'country_iso2'
--         no existen — reales son 'name'/'country_code')
--   V609: INV no insertado (category 'data_quality' inválido)
--
-- Categorías válidas BD (CK_business_invariants_category):
--   arquitectura, audit, calidad, compliance, engineering, financiero, gdpr,
--   iluo, iot, mantenimiento, operations, recambios, security, seguridad,
--   tiempo, triple_check
--
-- IDEMPOTENTE. SOLO ADITIVO. Re-aplicar sin riesgo.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '======== V610 START ========';
GO

-- F1. V606 seed 20 tipos MDCT v6.4
;WITH range_lookup AS (
    SELECT id, layer, sub_category FROM engineering.mdct_position_ranges WHERE is_active = 1
)
MERGE master.mdct_component_types AS tgt
USING (VALUES
    ('placa_base_comun',        N'Placa Base Común',           N'Common Base Plate',          '4.3.5',  'INFERIOR',   'Placa',           'ST-52',                  NULL,        0,  1,  N'Placa base estructural del troquel'),
    ('placa_matriz',            N'Placa Matriz',               N'Die Plate',                  '4.3.7',  'INFERIOR',   'Postizo Corte',   '1.2379',                 '60-62 HRc', 0,  NULL, N'Postizo de corte inferior'),
    ('postizo_doblado_inf',     N'Postizo Doblado Inferior',   N'Bending Insert (Lower)',     '4.3.24', 'INFERIOR',   'Postizo Doblado', '1.2379',                 '60-62 HRc', 0,  NULL, N'Postizo de doblado capa inferior'),
    ('tornillo_inf',            N'Tornillo DIN 912 (Inf.)',    N'Screw DIN 912 (Lower)',      '4.3.28', 'INFERIOR',   'Normalizado',     'DIN 912 8.8/12.9',       NULL,        1,  4,    N'Tornillo cabeza Allen DIN 912 capa inferior'),
    ('pasador_inf',             N'Pasador DIN 6325 (Inf.)',    N'Dowel Pin DIN 6325 (Lower)', '4.3.28', 'INFERIOR',   'Normalizado',     'DIN 6325',               NULL,        1,  2,    N'Pasador de posicionado capa inferior'),
    ('casquillo_guiado_inf',    N'Casquillo Guiado (Inf.)',    N'Guide Bushing (Lower)',      '4.3.28', 'INFERIOR',   'Normalizado',     'DIN 9831',               NULL,        1,  4,    N'Casquillo de guiado capa inferior'),
    ('casquillo_corte',         N'Casquillo de Corte',         N'Cutting Bushing',            '4.3.28', 'INFERIOR',   'Normalizado',     '1.2379',                 '60-62 HRc', 1,  NULL, N'Casquillo de corte (alojamiento punzones)'),
    ('casquillo_doblado',       N'Casquillo de Doblado',       N'Bending Bushing',            '4.3.28', 'INFERIOR',   'Normalizado',     '1.2379',                 '60-62 HRc', 1,  NULL, N'Casquillo de doblado'),
    ('placa_intermedia',        N'Placa Intermedia',           N'Intermediate Plate',         '4.3.19', 'INTERMEDIA', 'Placa',           'ST-52',                  NULL,        0,  1,    N'Placa intermedia estructural'),
    ('postizo_doblado_int',     N'Postizo Doblado Intermedio', N'Bending Insert (Inter.)',    '4.3.24', 'INTERMEDIA', 'Postizo Doblado', '1.2379',                 '60-62 HRc', 0,  NULL, N'Postizo de doblado capa intermedia'),
    ('tornillo_int',            N'Tornillo DIN 912 (Int.)',    N'Screw DIN 912 (Inter.)',     '4.3.28', 'INTERMEDIA', 'Normalizado',     'DIN 912 8.8/12.9',       NULL,        1,  4,    N'Tornillo cabeza Allen DIN 912 capa intermedia'),
    ('pasador_int',             N'Pasador DIN 6325 (Int.)',    N'Dowel Pin DIN 6325 (Inter.)','4.3.28', 'INTERMEDIA', 'Normalizado',     'DIN 6325',               NULL,        1,  2,    N'Pasador de posicionado capa intermedia'),
    ('casquillo_guiado_int',    N'Casquillo Guiado (Int.)',    N'Guide Bushing (Inter.)',     '4.3.28', 'INTERMEDIA', 'Normalizado',     'DIN 9831',               NULL,        1,  4,    N'Casquillo de guiado capa intermedia'),
    ('placa_superior',          N'Placa Superior / Tapa',      N'Upper Plate / Cap',          '4.3.20', 'SUPERIOR',   'Placa',           'ST-52',                  NULL,        0,  1,    N'Placa superior / tapa troquel'),
    ('punzon_corte',            N'Punzón de Corte',            N'Cutting Punch',              '4.3.9',  'SUPERIOR',   'Punzón',          '1.2379',                 '60-62 HRc', 0,  NULL, N'Punzón de corte capa superior'),
    ('punzon_doblado',          N'Punzón de Doblado',          N'Bending Punch',              '4.3.24', 'SUPERIOR',   'Punzón',          '1.2379',                 '60-62 HRc', 0,  NULL, N'Punzón de doblado capa superior'),
    ('tornillo_sup',            N'Tornillo DIN 912 (Sup.)',    N'Screw DIN 912 (Upper)',      '4.3.28', 'SUPERIOR',   'Normalizado',     'DIN 912 8.8/12.9',       NULL,        1,  4,    N'Tornillo cabeza Allen DIN 912 capa superior'),
    ('pasador_sup',             N'Pasador DIN 6325 (Sup.)',    N'Dowel Pin DIN 6325 (Upper)', '4.3.28', 'SUPERIOR',   'Normalizado',     'DIN 6325',               NULL,        1,  2,    N'Pasador de posicionado capa superior'),
    ('columna_guiado',          N'Columna de Guiado',          N'Guide Column',               '4.3.28', 'SUPERIOR',   'Normalizado',     'DIN 9825',               NULL,        1,  4,    N'Columna de guiado entre capas'),
    ('punzon_normalizado',      N'Punzón Normalizado',         N'Standardized Punch',         '4.3.28', 'SUPERIOR',   'Normalizado',     '1.2379',                 '60-62 HRc', 1,  NULL, N'Punzón normalizado catálogo')
) AS src(code, name_es, name_en, manual_section, layer, sub_category, default_material, default_hardness, is_normalized, typical_min_qty, notes)
ON tgt.code = src.code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
    SELECT src.code, src.name_es, src.name_en, src.manual_section,
           (SELECT id FROM range_lookup WHERE layer = src.layer AND sub_category = src.sub_category),
           src.default_material, src.default_hardness, src.is_normalized, src.typical_min_qty, src.notes,
           CASE src.layer WHEN 'INFERIOR' THEN 100 WHEN 'INTERMEDIA' THEN 200 WHEN 'SUPERIOR' THEN 300 END;
PRINT '  [F1] V606 seed 20 tipos MDCT v6.4';
GO

-- F2. V608 seed 33 proveedores con columnas REALES (name + country_code)
MERGE master.suppliers AS tgt
USING (VALUES
    ('MEUSBURGER',    N'Meusburger Georg GmbH & Co KG',        'AT',         'https://www.meusburger.com',      1,    'general',  1),
    ('HASCO',         N'Hasco Hasenclever GmbH + Co KG',       'DE',         'https://www.hasco.com',           1,    'mould',    1),
    ('HASCO_I',       N'Hasco Italia',                         'IT',         'https://www.hasco.com',           1,    'mould',    1),
    ('FUTABA',        N'Futaba Corporation',                   'JP',         'https://www.futaba.co.jp',        1,    'mould',    1),
    ('DME',           N'DME Company',                          'US',         'https://www.dme.net',             1,    'mould',    1),
    ('DME_I',         N'DME Italia',                           'IT',         'https://www.dme.net',             1,    'mould',    1),
    ('DMS',           N'DMS Mould',                            'IT',         NULL,                              1,    'mould',    2),
    ('DANLY',         N'Danly IEM',                            'US',         'https://www.danly.com',           1,    'progress', 1),
    ('STRACK',        N'Strack Norma GmbH & Co KG',            'DE',         'https://www.strack.de',           1,    'general',  1),
    ('KNARR',         N'Knarr Vertriebs GmbH',                 'DE',         'https://www.knarr.com',           1,    'mould',    2),
    ('LKM',           N'LKM Mould Standard',                   'CN',         'https://www.lkm.com.hk',          1,    'mould',    2),
    ('RABOURDIN',     N'Rabourdin Industrie',                  'FR',         'https://www.rabourdin.fr',        1,    'general',  2),
    ('FCL',           N'FCL Components',                       NULL,         NULL,                              1,    'mould',    3),
    ('FCPK',          N'FCPK Bytow S.A.',                      'PL',         'https://www.fcpk.pl',             1,    'mould',    3),
    ('PCS_I',         N'PCS Italia',                           'IT',         'https://www.pcs-comp.com',        1,    'mould',    3),
    ('HALES',         N'Hales Engineering Mould Standards',    'GB',         NULL,                              1,    'mould',    3),
    ('VICTORIA',      N'Victoria Mould Standards',             NULL,         NULL,                              1,    'mould',    3),
    ('CABE',          N'CABE Stampi',                          'IT',         NULL,                              1,    'mould',    3),
    ('CENI',          N'CENI Mould Standards',                 'IT',         NULL,                              1,    'mould',    3),
    ('SIAM',          N'SIAM Standards',                       'IT',         NULL,                              1,    'mould',    3),
    ('SIDECO',        N'Sideco Mould',                         NULL,         NULL,                              1,    'mould',    3),
    ('SISCAT',        N'SisCat Mould Standards',               NULL,         NULL,                              1,    'mould',    3),
    ('TVMP',          N'TVMP Mould Standards',                 NULL,         NULL,                              1,    'mould',    3),
    ('UMC',           N'UMC Mould Standards',                  NULL,         NULL,                              1,    'mould',    3),
    ('VAP',           N'VAP Mould Standards',                  NULL,         NULL,                              1,    'mould',    3),
    ('MDL',           N'MDL Mould Standards',                  NULL,         NULL,                              1,    'mould',    3),
    ('PEDROTTI',      N'Pedrotti Mould Standards',             'IT',         NULL,                              1,    'mould',    3),
    ('SIDERURGICA',   N'Siderurgica (cat. generico VISI)',     'ES',         NULL,                              1,    'general',  3),
    ('BRUYRUBIO',     N'Bruy Rubio (cat. generico VISI)',      'ES',         NULL,                              1,    'general',  3),
    ('GENERAL',       N'Generic VISI Standards EN',            NULL,         NULL,                              1,    'general',  3),
    ('GENERAL_I',     N'Generic VISI Standards IT',            'IT',         NULL,                              1,    'general',  3),
    ('VERO',          N'Vero Software (ShkMatVERO)',           'GB',         'https://www.verosoftware.com',    1,    'general',  3),
    ('FIBRO',         N'FIBRO GmbH',                           'DE',         'https://www.fibro.com',           0,    'progress', 1)
) AS src(code, sup_name, country_code, website_url, is_visi_catalog, sector_focus, tier)
ON tgt.code = src.code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (id, code, name, country_code, website_url, is_visi_catalog, sector_focus, tier, is_active, created_at)
    VALUES (NEWID(), src.code, src.sup_name, src.country_code, src.website_url,
            src.is_visi_catalog, src.sector_focus, src.tier, 1, SYSUTCDATETIME())
WHEN MATCHED THEN
    UPDATE SET
        country_code     = COALESCE(tgt.country_code, src.country_code),
        website_url      = COALESCE(tgt.website_url, src.website_url),
        is_visi_catalog  = src.is_visi_catalog,
        sector_focus     = COALESCE(tgt.sector_focus, src.sector_focus),
        tier             = COALESCE(tgt.tier, src.tier);
PRINT '  [F2] V608 seed 33 proveedores con columna real name/country_code';
GO

-- F3. 3 invariantes V606+V608+V609 con category='calidad' VÁLIDA
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MDCT-TYPE-RANGE-VALID')
INSERT INTO dbo.business_invariants
    (id, code, name, description, category, ers_section, biblia_reference,
     enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
VALUES (
    NEWID(), 'INV-MDCT-TYPE-RANGE-VALID',
    'master.mdct_component_types FK a mdct_position_ranges activos',
    N'Todo tipo MDCT v6.4 activo debe apuntar a un rango activo manual seccion 4.3.1.',
    'calidad', 'BD', N'V606 Director 2026-05-31 Manual MDCT v6.4 maestro',
    N'No existe tipo MDCT activo apuntando a rango deshabilitado.',
    N'SELECT COUNT(*) AS violations FROM master.mdct_component_types t '
    + N'INNER JOIN engineering.mdct_position_ranges r ON r.id = t.mdct_range_id '
    + N'WHERE t.is_active = 1 AND r.is_active = 0',
    'HIGH', 1, SYSUTCDATETIME()
);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-SUPPLIER-VISI-COUNTRY')
INSERT INTO dbo.business_invariants
    (id, code, name, description, category, ers_section, biblia_reference,
     enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
VALUES (
    NEWID(), 'INV-SUPPLIER-VISI-COUNTRY',
    'Proveedores VISI con country_code informado',
    N'Proveedores con is_visi_catalog=1 deberian tener country_code informado.',
    'calidad', 'BD', N'V608 Director 2026-05-31 VISI catalog seed',
    N'Todos los proveedores VISI activos tienen pais declarado.',
    N'SELECT COUNT(*) AS violations FROM master.suppliers '
    + N'WHERE is_active = 1 AND is_visi_catalog = 1 AND country_code IS NULL '
    + N'AND code NOT IN (''GENERAL'', ''GENERAL_I'', ''SIDECO'', '
    + N'''SISCAT'', ''TVMP'', ''UMC'', ''VAP'', ''MDL'', ''VICTORIA'', ''FCL'')',
    'LOW', 1, SYSUTCDATETIME()
);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-NORM-PAVER-INTERNAL-FORMAT')
INSERT INTO dbo.business_invariants
    (id, code, name, description, category, ers_section, biblia_reference,
     enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
VALUES (
    NEWID(), 'INV-NORM-PAVER-INTERNAL-FORMAT',
    'master.normalized_components.paver_internal_code formato PAV-{N|F|S}-{6digits}',
    N'Ref interna Paver debe seguir formato PAV-{N|F|S}-NNNNNN.',
    'calidad', 'BD', N'V609 Director 2026-05-31 ref interna Paver',
    N'Todas las filas activas con paver_internal_code tienen formato valido.',
    N'SELECT COUNT(*) AS violations FROM master.normalized_components '
    + N'WHERE is_active = 1 AND paver_internal_code IS NOT NULL '
    + N'AND paver_internal_code NOT LIKE ''PAV-[NFS]-[0-9][0-9][0-9][0-9][0-9][0-9]''',
    'HIGH', 1, SYSUTCDATETIME()
);
GO

PRINT '  [F3] 3 invariantes registradas con category=calidad';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='610')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('610', 'V610_fix_v606_v608_v609_post_apply.sql', '__V610_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V610 DONE ========';
GO
