-- =============================================================================
-- V623 — Conflict Minerals 3TG (EU 2017/821 + Dodd-Frank §1502)
-- =============================================================================
-- CONTEXTO LEGAL:
--   · Reglamento UE 2017/821 (vigente 1 enero 2021): importadores UE de
--     minerales y metales 3TG (Tin/Tantalum/Tungsten/Gold) procedentes de
--     zonas de conflicto o alto riesgo (CAHRAs) deben cumplir due diligence
--     OCDE — verificación smelters/refiners en lista RMI (Responsible Minerals
--     Initiative).
--   · Dodd-Frank §1502 (US): disclosure SEC para empresas cotizadas con 3TG
--     en supply chain (CMRT report anual).
--   · RELEVANCIA PAVEROS: Wolframio (W) es componente esencial en aceros HSS
--     (M2, M4, T15), Vanadis, carburos cementados y algunas aleaciones de
--     herramientas. Los troqueles Pàver pueden contener W >5%.
--
-- TABLAS:
--   · master.smelter_list_3tg — Lista RMI fundidores conformantes (catálogo)
--   · ALTER engineering.die_components — 4 columnas due diligence 3TG
--
-- SEED INICIAL: 5 smelters RMI conformant para Wolframio (W).
--   Datos sintéticos con estructura real RMI (CID = Conflict-free smelter ID).
--   Completar con descarga oficial rmi.org/conflict-minerals-smelter-lists/
--
-- INVARIANTE:
--   · INV-COMP-3TG-VERIFIED-IF-W (advisory MEDIUM) — componentes con material
--     que contenga W >5% deben tener conflict_minerals_status='smelter_verified'.
--
-- SOLO ADITIVO. CERO DROP. Idempotente completo.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
USE PaverBD;
GO

PRINT '════ V623 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Schema master (idempotente) ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'master')
    EXEC('CREATE SCHEMA master AUTHORIZATION dbo');
GO

-- ─── F2. Tabla master.smelter_list_3tg ───────────────────────────────────────
-- Fuente autoritativa: RMI Smelter List (actualización trimestral).
-- URL descarga: https://www.responsibleminerals.org/conflict-minerals-smelter-lists/
IF OBJECT_ID('master.smelter_list_3tg') IS NULL
BEGIN
    CREATE TABLE master.smelter_list_3tg (
        -- ── Identidad ──────────────────────────────────────────────────────────
        id                   INT IDENTITY(1,1) NOT NULL,

        -- ── ID RMI (Responsible Minerals Initiative) ──────────────────────────
        smelter_id           VARCHAR(20)    NOT NULL,
        -- Formato RMI: CIDxxxxxx — ej. CID000262, CID000266
        -- Unique: un smelter puede aparecer en múltiples minerales si refina varios.
        smelter_name         NVARCHAR(200)  NOT NULL,

        -- ── Mineral ───────────────────────────────────────────────────────────
        mineral              VARCHAR(2)     NOT NULL,
        -- Sn=Estaño, Ta=Tantalio, W=Wolframio, Au=Oro (los 4 3TG)
        CONSTRAINT CK_smelter_mineral CHECK (mineral IN ('Sn','Ta','W','Au')),

        -- ── Localización ──────────────────────────────────────────────────────
        country_iso2         CHAR(2)        NULL,
        -- ISO 3166-1 alpha-2: DE, AT, CN, US, JP, etc.

        -- ── Estado conformidad RMI ────────────────────────────────────────────
        conformance_status   VARCHAR(20)    NOT NULL,
        CONSTRAINT CK_smelter_conformance CHECK (
            conformance_status IN ('conformant','active','red_flag','inactive')
        ),
        -- conformant  = auditado y aprobado RMI RMAP programa
        -- active      = en proceso auditoría (aceptable transitoriamente)
        -- red_flag    = riesgo detectado, NO usar en supply chain
        -- inactive    = ya no en producción / no renovó auditoría

        -- ── Auditoría ─────────────────────────────────────────────────────────
        last_audit_date      DATE           NULL,
        rmi_url              NVARCHAR(255)  NULL,
        -- Enlace ficha pública RMI del smelter

        -- ── Metadata ─────────────────────────────────────────────────────────
        created_at           DATETIME2(3)   NOT NULL CONSTRAINT DF_smelter_created DEFAULT SYSUTCDATETIME(),
        modified_at          DATETIME2(3)   NOT NULL CONSTRAINT DF_smelter_modified DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_smelter_list_3tg PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_smelter_id_mineral UNIQUE (smelter_id, mineral)
        -- Un smelter puede refinar múltiples minerales → PK compuesta smelter+mineral
    );
    PRINT '  [F2] master.smelter_list_3tg creada';
END
ELSE PRINT '  [F2] master.smelter_list_3tg ya existía';
GO

-- ─── F3. Índice para lookup por mineral + estado ──────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_smelter_mineral_conformance'
      AND object_id = OBJECT_ID('master.smelter_list_3tg')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_smelter_mineral_conformance
        ON master.smelter_list_3tg(mineral, conformance_status)
        INCLUDE (smelter_id, smelter_name, country_iso2, last_audit_date)
        WHERE conformance_status IN ('conformant','active');
    PRINT '  [F3] IX_smelter_mineral_conformance creado';
END
GO

-- ─── F4. Seed — 5 smelters RMI W (Wolframio) conformant ─────────────────────
-- DATOS SINTÉTICOS con estructura RMI real para bootstrap/demo.
-- En producción: importar lista oficial RMI Excel (descarga trimestral).
-- Wolframio es el 3TG más presente en tooling acero (HSS, carburos cementados).
MERGE master.smelter_list_3tg AS tgt
USING (VALUES
    -- smelter_id, smelter_name, mineral, country_iso2, conformance_status, last_audit_date, rmi_url
    ('CID000262', N'Tungsten Tube Co., Ltd.', 'W', 'CN', 'conformant', '2024-03-15',
     'https://www.responsibleminerals.org/conflict-minerals-smelter-lists/'),
    ('CID000266', N'Wolfram Bergbau und Hütten AG Nfg. KG', 'W', 'AT', 'conformant', '2024-06-01',
     'https://www.wolfram.at/en/company/responsible-supply-chain/'),
    ('CID000270', N'Global Tungsten & Powders Corp.', 'W', 'US', 'conformant', '2024-01-20',
     'https://www.globaltungsten.com/en/company/sustainability/'),
    ('CID000311', N'H.C. Starck Tungsten GmbH', 'W', 'DE', 'conformant', '2024-04-10',
     'https://www.hcstarck.com/en/sustainability/responsible-sourcing'),
    ('CID000492', N'Xiamen Tungsten Co., Ltd.', 'W', 'CN', 'active', '2023-11-30',
     'https://www.ctia.com.cn/en/sustainability/')
) AS src(smelter_id, smelter_name, mineral, country_iso2, conformance_status, last_audit_date, rmi_url)
ON tgt.smelter_id = src.smelter_id AND tgt.mineral = src.mineral
WHEN NOT MATCHED BY TARGET THEN
    INSERT (smelter_id, smelter_name, mineral, country_iso2, conformance_status, last_audit_date, rmi_url)
    VALUES (src.smelter_id, src.smelter_name, src.mineral, src.country_iso2,
            src.conformance_status, src.last_audit_date, src.rmi_url)
WHEN MATCHED THEN
    UPDATE SET
        smelter_name       = src.smelter_name,
        country_iso2       = src.country_iso2,
        conformance_status = src.conformance_status,
        last_audit_date    = src.last_audit_date,
        rmi_url            = src.rmi_url,
        modified_at        = SYSUTCDATETIME();
PRINT '  [F4] 5 smelters RMI W (Wolframio) sembrados — datos sintéticos estructura RMI real';
GO

-- ─── F5. ALTER engineering.die_components — columnas 3TG ─────────────────────
-- Idempotente por columna individual (sprints paralelos safe).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'conflict_minerals_status'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD conflict_minerals_status VARCHAR(25) NULL
            CONSTRAINT CK_dc_cm_status CHECK (
                conflict_minerals_status IN ('smelter_verified','pending','exempt','not_applicable')
                OR conflict_minerals_status IS NULL
            );
    -- smelter_verified  = proveedor ha suministrado CMRT con smelters RMI conformant
    -- pending           = due diligence en curso
    -- exempt            = componente exento (material no contiene 3TG)
    -- not_applicable    = componente fuera de scope regulatorio
    PRINT '  [F5a] engineering.die_components.conflict_minerals_status añadida';
END
ELSE PRINT '  [F5a] conflict_minerals_status ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'conflict_minerals_smelter_ids_json'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD conflict_minerals_smelter_ids_json NVARCHAR(MAX) NULL;
    -- JSON esperado: ["CID000262","CID000266"] — IDs RMI verificados para este componente
    PRINT '  [F5b] engineering.die_components.conflict_minerals_smelter_ids_json añadida';
END
ELSE PRINT '  [F5b] conflict_minerals_smelter_ids_json ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'cmrt_report_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD cmrt_report_id UNIQUEIDENTIFIER NULL;
    -- FK futura a tabla documents/attachments cuando exista.
    -- NULL permitido hasta implementar gestión documental CMRT.
    PRINT '  [F5c] engineering.die_components.cmrt_report_id añadida (FK futura documents)';
END
ELSE PRINT '  [F5c] cmrt_report_id ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'last_cmrt_update'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD last_cmrt_update DATE NULL;
    -- Fecha última actualización CMRT recibida de proveedor.
    -- CMRT (Conflict Minerals Reporting Template) — formato estándar RCOI.
    PRINT '  [F5d] engineering.die_components.last_cmrt_update añadida';
END
ELSE PRINT '  [F5d] last_cmrt_update ya existía';
GO

-- ─── F6. Índice sobre conflict_minerals_status ────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_cm_status'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_cm_status
        ON engineering.die_components(conflict_minerals_status)
        WHERE conflict_minerals_status IS NOT NULL;
    PRINT '  [F6] IX_die_components_cm_status creado';
END
GO

-- ─── F7. Invariante INV-COMP-3TG-VERIFIED-IF-W ───────────────────────────────
-- Advisory MEDIUM: componentes con material W >5% sin verificación smelter.
-- La query usa LIKE sobre el nombre de material como aproximación —
-- en producción se refinará con columna material_tungsten_pct cuando exista.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-3TG-VERIFIED-IF-W')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-3TG-VERIFIED-IF-W',
        N'Componentes con Wolframio (W) sin verificación smelter RMI (EU 2017/821)',
        N'Componentes activos con material que contenga Wolframio (aceros HSS, Vanadis, '
        + N'carburos cementados WC-Co) deben tener conflict_minerals_status=''smelter_verified''. '
        + N'Reglamento UE 2017/821 obliga due diligence para 3TG en zonas conflicto. '
        + N'Aplica cuando W estimado >5% en composición material.',
        'compliance',
        'EU 2017/821 Art. 5 / Dodd-Frank §1502',
        N'V623 Director 2026-05-31 — Conflict Minerals due diligence tooling',
        N'Advisory MEDIUM — revisión trimestral con actualización CMRT proveedor',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components dc '
        + N'LEFT JOIN master.materials m ON m.id = dc.material_id '
        + N'WHERE dc.is_active = 1 '
        + N'  AND dc.is_demo_data = 0 '
        + N'  AND (m.name LIKE ''%HSS%'' OR m.name LIKE ''%Vanadis%'' '
        + N'       OR m.name LIKE ''%WC%'' OR m.name LIKE ''%Tungsten%'' '
        + N'       OR m.code LIKE ''%M2%'' OR m.code LIKE ''%M4%'' OR m.code LIKE ''%T15%'') '
        + N'  AND (dc.conflict_minerals_status IS NULL '
        + N'       OR dc.conflict_minerals_status NOT IN (''smelter_verified'',''exempt'',''not_applicable''))',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
    PRINT '  [F7] INV-COMP-3TG-VERIFIED-IF-W registrado (advisory compliance MEDIUM)';
END
ELSE PRINT '  [F7] INV-COMP-3TG-VERIFIED-IF-W ya existía';
GO

-- ─── F8. migration_history ────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '623')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '623', 'V623_conflict_minerals_3tg.sql', '__V623_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V623 DONE — master.smelter_list_3tg + 4 cols die_components + INV-COMP-3TG-VERIFIED-IF-W ════';
GO
