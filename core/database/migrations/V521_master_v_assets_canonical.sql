-- =============================================================================
-- V521 — Vista master.v_assets canonical (ISO 55001 #39 opción B)
-- =============================================================================
-- Director 2026-05-27: 5 tablas distintas representan "activo industrial" sin FK
-- común. Vista UNION ALL no toca FK existentes, cumple ISO 55001 cláusula 9.1.2
-- (TCO end-to-end calculable). Lectura unificada SI, escritura por dominio.
--
-- 10 opciones evaluadas, chosen B: vista canonical sin refactor invasivo.
-- maintenance.asset_condition_assessments excluida (es assessment, no asset).

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V521 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

IF OBJECT_ID('master.v_assets','V') IS NOT NULL DROP VIEW master.v_assets;
GO

CREATE VIEW master.v_assets
AS
SELECT
    CAST(d.id AS NVARCHAR(36))           AS asset_id,
    CAST('die' AS VARCHAR(50))           AS asset_type,
    CAST(d.die_number AS NVARCHAR(100))  AS asset_code,
    CAST(d.die_number AS NVARCHAR(255))  AS asset_name,
    CAST(d.status AS NVARCHAR(50))       AS asset_status,
    d.company_id                          AS company_id,
    d.is_active                           AS is_active,
    d.created_at                          AS created_at,
    CAST('engineering.dies' AS VARCHAR(64)) AS source_table
FROM engineering.dies d
UNION ALL
SELECT CAST(m.id AS NVARCHAR(36)), CAST('machine' AS VARCHAR(50)),
       CAST(m.asset_code AS NVARCHAR(100)), CAST(m.name AS NVARCHAR(255)),
       CAST(m.status AS NVARCHAR(50)), m.company_id, m.is_active, m.created_at,
       CAST('master.machines' AS VARCHAR(64))
FROM master.machines m
UNION ALL
SELECT CAST(al.id AS NVARCHAR(36)), CAST(al.asset_type AS VARCHAR(50)),
       CAST(NULL AS NVARCHAR(100)), CAST(al.asset_name AS NVARCHAR(255)),
       CAST(NULL AS NVARCHAR(50)), al.company_id, al.is_active, al.created_at,
       CAST('master.asset_lifecycle' AS VARCHAR(64))
FROM master.asset_lifecycle al
UNION ALL
SELECT CAST(ar.id AS NVARCHAR(36)), CAST('asset_register' AS VARCHAR(50)),
       CAST(ar.asset_code AS NVARCHAR(100)), CAST(ar.asset_name AS NVARCHAR(255)),
       CAST(NULL AS NVARCHAR(50)), ar.company_id, ISNULL(ar.is_active, 1), ar.created_at,
       CAST('maintenance.asset_register' AS VARCHAR(64))
FROM maintenance.asset_register ar
UNION ALL
SELECT CAST(ga.id AS NVARCHAR(36)), CAST('gct_asset' AS VARCHAR(50)),
       CAST(NULL AS NVARCHAR(100)), CAST(ga.asset_name AS NVARCHAR(255)),
       CAST(NULL AS NVARCHAR(50)), ga.company_id, ga.is_active, ga.created_at,
       CAST('costing.gct_assets' AS VARCHAR(64))
FROM costing.gct_assets ga;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Vista canonical ISO 55001 cláusula 9.1.2: UNION ALL de 5 tablas asset distintas (dies, machines, asset_lifecycle, asset_register, gct_assets). Escritura por dominio, lectura unificada.',
    @level0type=N'SCHEMA', @level0name=N'master',
    @level1type=N'VIEW',   @level1name=N'v_assets';
GO

-- Verify
DECLARE @rows BIGINT = (SELECT COUNT_BIG(*) FROM master.v_assets);
PRINT '  [V521] master.v_assets creada — total assets canonical: ' + CAST(@rows AS NVARCHAR(20));

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('521', 'V521_master_v_assets_canonical.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V521 COMMIT ════';
GO
