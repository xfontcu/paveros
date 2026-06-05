-- V267: Master Data Management — vistas canónicas y funciones de companies
-- Fuente única de verdad: box00_adn.companies
-- Provee: vistas semánticas + funciones helper para backend/frontend

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V267: MDM canonical views companies ===';
GO

-- 1. Schema MDM
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name='mdm')
    EXEC('CREATE SCHEMA mdm AUTHORIZATION dbo');
GO

PRINT 'OK: schema mdm verificado';
GO

-- 2. Vista canónica principal (envuelta en EXEC para sobrevivir el batch)
EXEC('
CREATE OR ALTER VIEW mdm.v_companies AS
SELECT
    c.id              AS company_id,
    c.name            AS company_name,
    c.tax_id          AS tax_id,
    c.address         AS address,
    c.is_headquarters AS is_headquarters,
    c.is_active       AS is_active,
    c.created_at      AS created_at,
    c.modified_at     AS modified_at,
    CASE
        WHEN c.is_headquarters = 1 THEN ''GROUP''
        WHEN c.name LIKE ''Pàver%'' AND c.is_headquarters = 0 THEN ''OPERATIVE''
        ELSE ''SUBSIDIARY''
    END AS company_tier
FROM box00_adn.companies c
');
PRINT 'OK: mdm.v_companies';
GO

-- 3. Vista de empresas activas
EXEC('
CREATE OR ALTER VIEW mdm.v_companies_active AS
SELECT * FROM mdm.v_companies WHERE is_active = 1
');
PRINT 'OK: mdm.v_companies_active';
GO

-- 4. Vista jerárquica
EXEC('
CREATE OR ALTER VIEW mdm.v_companies_hierarchical AS
SELECT
    grp.company_id   AS group_id,
    grp.company_name AS group_name,
    sub.company_id   AS subsidiary_id,
    sub.company_name AS subsidiary_name,
    sub.tax_id       AS subsidiary_tax_id,
    sub.is_active    AS subsidiary_active
FROM mdm.v_companies grp
LEFT JOIN mdm.v_companies sub
    ON grp.is_headquarters = 1
    AND sub.is_headquarters = 0
WHERE grp.is_headquarters = 1
');
PRINT 'OK: mdm.v_companies_hierarchical';
GO

-- 5. Function: lookup por tax_id
EXEC('
CREATE OR ALTER FUNCTION mdm.fn_company_by_tax_id (@tax_id NVARCHAR(50))
RETURNS UNIQUEIDENTIFIER
AS
BEGIN
    RETURN (SELECT TOP 1 company_id FROM mdm.v_companies WHERE tax_id = @tax_id AND is_active = 1);
END
');
PRINT 'OK: mdm.fn_company_by_tax_id';
GO

-- 6. Function: lookup por nombre fuzzy
EXEC('
CREATE OR ALTER FUNCTION mdm.fn_company_by_name (@name_pattern NVARCHAR(200))
RETURNS UNIQUEIDENTIFIER
AS
BEGIN
    RETURN (SELECT TOP 1 company_id FROM mdm.v_companies WHERE company_name LIKE @name_pattern AND is_active = 1);
END
');
PRINT 'OK: mdm.fn_company_by_name';
GO

-- 7. SP: validar company_id
EXEC('
CREATE OR ALTER PROCEDURE mdm.sp_validate_company_id
    @company_id UNIQUEIDENTIFIER,
    @is_valid BIT OUTPUT
AS
BEGIN
    SET @is_valid = CASE
        WHEN EXISTS (SELECT 1 FROM mdm.v_companies_active WHERE company_id = @company_id) THEN 1
        ELSE 0
    END;
END
');
PRINT 'OK: mdm.sp_validate_company_id';
GO

-- 8. Verificación
SELECT 'mdm.v_companies' AS objeto, COUNT(*) AS filas FROM mdm.v_companies
UNION ALL SELECT 'mdm.v_companies_active', COUNT(*) FROM mdm.v_companies_active
UNION ALL SELECT 'mdm.v_companies_hierarchical', COUNT(*) FROM mdm.v_companies_hierarchical;

PRINT '=== V267 COMPLETADA ===';
GO
