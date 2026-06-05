-- V612 — Seed final 33 proveedores VISI corrigiendo homologation_status='pendiente'
-- V611 falló con 'pending' (no era válido), valor correcto es 'pendiente'.
-- Idempotente IF NOT EXISTS.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V612 START ========';
GO

INSERT INTO master.suppliers
    (id, code, name, supplier_type, country_code, website_url, is_visi_catalog, sector_focus, tier,
     is_homologated, payment_terms_days, currency_code, freight_included,
     cert_iso_9001, cert_iso_14001, cert_iatf_16949, cert_nadcap, homologation_status,
     is_active, created_at, modified_at)
SELECT NEWID(), s.code, s.sup_name, 'manufacturer', s.country_code, s.website,
       s.visi, s.sector, s.tier, 0, 30, 'EUR', 0, 0, 0, 0, 0, 'pendiente',
       1, SYSUTCDATETIME(), SYSUTCDATETIME()
FROM (VALUES
    ('MEUSBURGER', N'Meusburger Georg GmbH & Co KG', 'AT', 'https://www.meusburger.com', CAST(1 AS BIT), 'general', CAST(1 AS TINYINT)),
    ('HASCO',      N'Hasco Hasenclever GmbH + Co KG', 'DE', 'https://www.hasco.com',     CAST(1 AS BIT), 'mould',   CAST(1 AS TINYINT)),
    ('HASCO_I',    N'Hasco Italia',                   'IT', 'https://www.hasco.com',     CAST(1 AS BIT), 'mould',   CAST(1 AS TINYINT)),
    ('FUTABA',     N'Futaba Corporation',             'JP', 'https://www.futaba.co.jp',  CAST(1 AS BIT), 'mould',   CAST(1 AS TINYINT)),
    ('DME',        N'DME Company',                    'US', 'https://www.dme.net',       CAST(1 AS BIT), 'mould',   CAST(1 AS TINYINT)),
    ('DME_I',      N'DME Italia',                     'IT', 'https://www.dme.net',       CAST(1 AS BIT), 'mould',   CAST(1 AS TINYINT)),
    ('DMS',        N'DMS Mould',                      'IT', NULL,                        CAST(1 AS BIT), 'mould',   CAST(2 AS TINYINT)),
    ('DANLY',      N'Danly IEM',                      'US', 'https://www.danly.com',     CAST(1 AS BIT), 'progress',CAST(1 AS TINYINT)),
    ('STRACK',     N'Strack Norma GmbH + Co KG',      'DE', 'https://www.strack.de',     CAST(1 AS BIT), 'general', CAST(1 AS TINYINT)),
    ('KNARR',      N'Knarr Vertriebs GmbH',           'DE', 'https://www.knarr.com',     CAST(1 AS BIT), 'mould',   CAST(2 AS TINYINT)),
    ('LKM',        N'LKM Mould Standard',             'CN', 'https://www.lkm.com.hk',    CAST(1 AS BIT), 'mould',   CAST(2 AS TINYINT)),
    ('RABOURDIN',  N'Rabourdin Industrie',            'FR', 'https://www.rabourdin.fr',  CAST(1 AS BIT), 'general', CAST(2 AS TINYINT)),
    ('FCL',        N'FCL Components',                 NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('FCPK',       N'FCPK Bytow S.A.',                'PL', 'https://www.fcpk.pl',       CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('PCS_I',      N'PCS Italia',                     'IT', 'https://www.pcs-comp.com',  CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('HALES',      N'Hales Engineering Mould',        'GB', NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('VICTORIA',   N'Victoria Mould Standards',       NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('CABE',       N'CABE Stampi',                    'IT', NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('CENI',       N'CENI Mould Standards',           'IT', NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('SIAM',       N'SIAM Standards',                 'IT', NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('SIDECO',     N'Sideco Mould',                   NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('SISCAT',     N'SisCat Mould Standards',         NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('TVMP',       N'TVMP Mould Standards',           NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('UMC',        N'UMC Mould Standards',            NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('VAP',        N'VAP Mould Standards',            NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('MDL',        N'MDL Mould Standards',            NULL, NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('PEDROTTI',   N'Pedrotti Mould Standards',       'IT', NULL,                        CAST(1 AS BIT), 'mould',   CAST(3 AS TINYINT)),
    ('SIDERURGICA',N'Siderurgica (cat. generico)',    'ES', NULL,                        CAST(1 AS BIT), 'general', CAST(3 AS TINYINT)),
    ('BRUYRUBIO',  N'Bruy Rubio (cat. generico)',     'ES', NULL,                        CAST(1 AS BIT), 'general', CAST(3 AS TINYINT)),
    ('GENERAL',    N'Generic VISI Standards EN',      NULL, NULL,                        CAST(1 AS BIT), 'general', CAST(3 AS TINYINT)),
    ('GENERAL_I',  N'Generic VISI Standards IT',      'IT', NULL,                        CAST(1 AS BIT), 'general', CAST(3 AS TINYINT)),
    ('VERO',       N'Vero Software (ShkMatVERO)',     'GB', 'https://www.verosoftware.com',CAST(1 AS BIT),'general',CAST(3 AS TINYINT)),
    ('FIBRO',      N'FIBRO GmbH',                     'DE', 'https://www.fibro.com',     CAST(0 AS BIT), 'progress',CAST(1 AS TINYINT))
) AS s(code, sup_name, country_code, website, visi, sector, tier)
WHERE NOT EXISTS (SELECT 1 FROM master.suppliers x WHERE x.code = s.code);
PRINT '  V612 suppliers inserted: ' + CAST(@@ROWCOUNT AS VARCHAR(10));
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='612')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('612', 'V612_seed_suppliers_visi_final.sql', '__V612_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V612 DONE ========';
GO
