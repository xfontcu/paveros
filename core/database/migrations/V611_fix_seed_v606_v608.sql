-- V611 — Seed final V606+V608 con INSERTs simples cumpliendo todos los NOT NULL
-- 33 proveedores normalizados (32 VISI + Fibro) + 20 tipos MDCT v6.4
-- Idempotente (IF NOT EXISTS antes de cada INSERT)
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V611 START ========';
GO

-- F1. SEED MDCT tipos (insert individual idempotente)
DECLARE @r_inf_placa INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='INFERIOR' AND sub_category='Placa');
DECLARE @r_inf_pc    INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='INFERIOR' AND sub_category='Postizo Corte');
DECLARE @r_inf_pd    INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='INFERIOR' AND sub_category='Postizo Doblado');
DECLARE @r_inf_n     INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='INFERIOR' AND sub_category='Normalizado');
DECLARE @r_int_placa INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='INTERMEDIA' AND sub_category='Placa');
DECLARE @r_int_pd    INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='INTERMEDIA' AND sub_category='Postizo Doblado');
DECLARE @r_int_n     INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='INTERMEDIA' AND sub_category='Normalizado');
DECLARE @r_sup_placa INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='SUPERIOR' AND sub_category='Placa');
DECLARE @r_sup_pz    INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='SUPERIOR' AND sub_category='Punzón');
DECLARE @r_sup_n     INT = (SELECT id FROM engineering.mdct_position_ranges WHERE layer='SUPERIOR' AND sub_category='Normalizado');

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='placa_base_comun')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('placa_base_comun', N'Placa Base Común', N'Common Base Plate', '4.3.5', @r_inf_placa, 'ST-52', NULL, 0, 1, N'Placa base estructural del troquel', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='placa_matriz')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('placa_matriz', N'Placa Matriz', N'Die Plate', '4.3.7', @r_inf_pc, '1.2379', '60-62 HRc', 0, NULL, N'Postizo de corte inferior', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='postizo_doblado_inf')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('postizo_doblado_inf', N'Postizo Doblado Inferior', N'Bending Insert (Lower)', '4.3.24', @r_inf_pd, '1.2379', '60-62 HRc', 0, NULL, N'Postizo de doblado capa inferior', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='tornillo_inf')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('tornillo_inf', N'Tornillo DIN 912 (Inf.)', N'Screw DIN 912 (Lower)', '4.3.28', @r_inf_n, 'DIN 912 8.8/12.9', NULL, 1, 4, N'Tornillo cabeza Allen DIN 912 inferior', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='pasador_inf')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('pasador_inf', N'Pasador DIN 6325 (Inf.)', N'Dowel Pin DIN 6325 (Lower)', '4.3.28', @r_inf_n, 'DIN 6325', NULL, 1, 2, N'Pasador posicionado inferior', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='casquillo_guiado_inf')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('casquillo_guiado_inf', N'Casquillo Guiado (Inf.)', N'Guide Bushing (Lower)', '4.3.28', @r_inf_n, 'DIN 9831', NULL, 1, 4, N'Casquillo guiado inferior', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='casquillo_corte')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('casquillo_corte', N'Casquillo de Corte', N'Cutting Bushing', '4.3.28', @r_inf_n, '1.2379', '60-62 HRc', 1, NULL, N'Casquillo alojamiento punzones corte', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='casquillo_doblado')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('casquillo_doblado', N'Casquillo de Doblado', N'Bending Bushing', '4.3.28', @r_inf_n, '1.2379', '60-62 HRc', 1, NULL, N'Casquillo doblado', 100);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='placa_intermedia')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('placa_intermedia', N'Placa Intermedia', N'Intermediate Plate', '4.3.19', @r_int_placa, 'ST-52', NULL, 0, 1, N'Placa intermedia estructural', 200);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='postizo_doblado_int')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('postizo_doblado_int', N'Postizo Doblado Intermedio', N'Bending Insert (Inter.)', '4.3.24', @r_int_pd, '1.2379', '60-62 HRc', 0, NULL, N'Postizo doblado intermedio', 200);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='tornillo_int')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('tornillo_int', N'Tornillo DIN 912 (Int.)', N'Screw DIN 912 (Inter.)', '4.3.28', @r_int_n, 'DIN 912 8.8/12.9', NULL, 1, 4, N'Tornillo DIN 912 intermedio', 200);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='pasador_int')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('pasador_int', N'Pasador DIN 6325 (Int.)', N'Dowel Pin DIN 6325 (Inter.)', '4.3.28', @r_int_n, 'DIN 6325', NULL, 1, 2, N'Pasador posicionado intermedio', 200);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='casquillo_guiado_int')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('casquillo_guiado_int', N'Casquillo Guiado (Int.)', N'Guide Bushing (Inter.)', '4.3.28', @r_int_n, 'DIN 9831', NULL, 1, 4, N'Casquillo guiado intermedio', 200);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='placa_superior')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('placa_superior', N'Placa Superior / Tapa', N'Upper Plate / Cap', '4.3.20', @r_sup_placa, 'ST-52', NULL, 0, 1, N'Placa superior / tapa troquel', 300);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='punzon_corte')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('punzon_corte', N'Punzón de Corte', N'Cutting Punch', '4.3.9', @r_sup_pz, '1.2379', '60-62 HRc', 0, NULL, N'Punzón corte superior', 300);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='punzon_doblado')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('punzon_doblado', N'Punzón de Doblado', N'Bending Punch', '4.3.24', @r_sup_pz, '1.2379', '60-62 HRc', 0, NULL, N'Punzón doblado superior', 300);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='tornillo_sup')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('tornillo_sup', N'Tornillo DIN 912 (Sup.)', N'Screw DIN 912 (Upper)', '4.3.28', @r_sup_n, 'DIN 912 8.8/12.9', NULL, 1, 4, N'Tornillo DIN 912 superior', 300);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='pasador_sup')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('pasador_sup', N'Pasador DIN 6325 (Sup.)', N'Dowel Pin DIN 6325 (Upper)', '4.3.28', @r_sup_n, 'DIN 6325', NULL, 1, 2, N'Pasador posicionado superior', 300);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='columna_guiado')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('columna_guiado', N'Columna de Guiado', N'Guide Column', '4.3.28', @r_sup_n, 'DIN 9825', NULL, 1, 4, N'Columna guiado entre capas', 300);

IF NOT EXISTS(SELECT 1 FROM master.mdct_component_types WHERE code='punzon_normalizado')
INSERT INTO master.mdct_component_types (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
VALUES ('punzon_normalizado', N'Punzón Normalizado', N'Standardized Punch', '4.3.28', @r_sup_n, '1.2379', '60-62 HRc', 1, NULL, N'Punzón normalizado catálogo', 300);
PRINT '  [F1] 20 tipos MDCT insertados';
GO

-- F2. SEED 33 proveedores con todas las NOT NULL satisfechas
-- supplier_type IN ('distributor','manufacturer','subcontractor') — uso 'manufacturer' (catálogo industrial)
DECLARE @sup_data TABLE (code VARCHAR(50), sup_name NVARCHAR(200), country_code CHAR(2), website NVARCHAR(255), visi BIT, sector VARCHAR(20), tier TINYINT);
INSERT INTO @sup_data VALUES
    ('MEUSBURGER', N'Meusburger Georg GmbH & Co KG', 'AT', 'https://www.meusburger.com', 1, 'general', 1),
    ('HASCO',      N'Hasco Hasenclever GmbH + Co KG', 'DE', 'https://www.hasco.com',     1, 'mould',   1),
    ('HASCO_I',    N'Hasco Italia',                   'IT', 'https://www.hasco.com',     1, 'mould',   1),
    ('FUTABA',     N'Futaba Corporation',             'JP', 'https://www.futaba.co.jp',  1, 'mould',   1),
    ('DME',        N'DME Company',                    'US', 'https://www.dme.net',       1, 'mould',   1),
    ('DME_I',      N'DME Italia',                     'IT', 'https://www.dme.net',       1, 'mould',   1),
    ('DMS',        N'DMS Mould',                      'IT', NULL,                        1, 'mould',   2),
    ('DANLY',      N'Danly IEM',                      'US', 'https://www.danly.com',     1, 'progress',1),
    ('STRACK',     N'Strack Norma GmbH & Co KG',      'DE', 'https://www.strack.de',     1, 'general', 1),
    ('KNARR',      N'Knarr Vertriebs GmbH',           'DE', 'https://www.knarr.com',     1, 'mould',   2),
    ('LKM',        N'LKM Mould Standard',             'CN', 'https://www.lkm.com.hk',    1, 'mould',   2),
    ('RABOURDIN',  N'Rabourdin Industrie',            'FR', 'https://www.rabourdin.fr',  1, 'general', 2),
    ('FCL',        N'FCL Components',                 NULL, NULL,                        1, 'mould',   3),
    ('FCPK',       N'FCPK Bytow S.A.',                'PL', 'https://www.fcpk.pl',       1, 'mould',   3),
    ('PCS_I',      N'PCS Italia',                     'IT', 'https://www.pcs-comp.com',  1, 'mould',   3),
    ('HALES',      N'Hales Engineering Mould',        'GB', NULL,                        1, 'mould',   3),
    ('VICTORIA',   N'Victoria Mould Standards',       NULL, NULL,                        1, 'mould',   3),
    ('CABE',       N'CABE Stampi',                    'IT', NULL,                        1, 'mould',   3),
    ('CENI',       N'CENI Mould Standards',           'IT', NULL,                        1, 'mould',   3),
    ('SIAM',       N'SIAM Standards',                 'IT', NULL,                        1, 'mould',   3),
    ('SIDECO',     N'Sideco Mould',                   NULL, NULL,                        1, 'mould',   3),
    ('SISCAT',     N'SisCat Mould Standards',         NULL, NULL,                        1, 'mould',   3),
    ('TVMP',       N'TVMP Mould Standards',           NULL, NULL,                        1, 'mould',   3),
    ('UMC',        N'UMC Mould Standards',            NULL, NULL,                        1, 'mould',   3),
    ('VAP',        N'VAP Mould Standards',            NULL, NULL,                        1, 'mould',   3),
    ('MDL',        N'MDL Mould Standards',            NULL, NULL,                        1, 'mould',   3),
    ('PEDROTTI',   N'Pedrotti Mould Standards',       'IT', NULL,                        1, 'mould',   3),
    ('SIDERURGICA',N'Siderurgica (cat. generico)',    'ES', NULL,                        1, 'general', 3),
    ('BRUYRUBIO',  N'Bruy Rubio (cat. generico)',     'ES', NULL,                        1, 'general', 3),
    ('GENERAL',    N'Generic VISI Standards EN',      NULL, NULL,                        1, 'general', 3),
    ('GENERAL_I',  N'Generic VISI Standards IT',      'IT', NULL,                        1, 'general', 3),
    ('VERO',       N'Vero Software (ShkMatVERO)',     'GB', 'https://www.verosoftware.com',1,'general',3),
    ('FIBRO',      N'FIBRO GmbH',                     'DE', 'https://www.fibro.com',     0, 'progress',1);

INSERT INTO master.suppliers
    (id, code, name, supplier_type, country_code, website_url, is_visi_catalog, sector_focus, tier,
     is_homologated, payment_terms_days, currency_code, freight_included,
     cert_iso_9001, cert_iso_14001, cert_iatf_16949, cert_nadcap, homologation_status,
     is_active, created_at, modified_at)
SELECT NEWID(), s.code, s.sup_name, 'manufacturer', s.country_code, s.website,
       s.visi, s.sector, s.tier,
       0, 30, 'EUR', 0,
       0, 0, 0, 0, 'pending',
       1, SYSUTCDATETIME(), SYSUTCDATETIME()
FROM @sup_data s
WHERE NOT EXISTS (SELECT 1 FROM master.suppliers x WHERE x.code = s.code);

DECLARE @inserted INT = @@ROWCOUNT;
PRINT '  [F2] proveedores VISI insertados: ' + CAST(@inserted AS VARCHAR(10));
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='611')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('611', 'V611_fix_seed_v606_v608.sql', '__V611_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V611 DONE ========';
GO
