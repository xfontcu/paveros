/*
================================================================================
  PaverOS - Migracion V406 - Fix encoding acentos NVARCHAR
================================================================================
  Numero:      V406
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  Bug:         Director 2026-05-21: "acentos salen caracteres raros"

  Causa raiz:
    Strings insertados con encoding incorrecto (CP1252 viendo bytes UTF-8
    sin decode, o CP437/CP850 OEM en sqlcmd antiguo). Resultado:
      "P├áver"      en lugar de "Pàver"
      "IngenierÃ­a" en lugar de "Ingeniería"

  Fix: UPDATE con NCHAR(N) literals Unicode directos. NCHAR no depende del
       codepage del cliente sqlcmd, va directo a NVARCHAR.

  Codigos Unicode usados:
    à = NCHAR(224)
    á = NCHAR(225)
    é = NCHAR(233)
    í = NCHAR(237)
    ó = NCHAR(243)
    ú = NCHAR(250)
    ñ = NCHAR(241)
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '==> V406 Fix encoding acentos NVARCHAR';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 1) box00_adn.companies — Pàver, Grupo Pàver
-- ════════════════════════════════════════════════════════════════════════
PRINT '--- companies ---';

DECLARE @paver_name NVARCHAR(80) = N'P' + NCHAR(224) + N'ver';
DECLARE @grupo_paver_name NVARCHAR(80) = N'Grupo P' + NCHAR(224) + N'ver';
DECLARE @paver_short NVARCHAR(40) = N'P' + NCHAR(224) + N'ver';

UPDATE box00_adn.companies
SET name = @paver_name
WHERE id = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB' AND name <> @paver_name;
PRINT '   Updated Pàver: ' + CAST(@@ROWCOUNT AS VARCHAR);

UPDATE box00_adn.companies
SET name = @grupo_paver_name
WHERE id = '1860BF0D-541E-F111-BD92-3CE9F7C1ABEB' AND name <> @grupo_paver_name;
PRINT '   Updated Grupo Pàver: ' + CAST(@@ROWCOUNT AS VARCHAR);
GO

-- ════════════════════════════════════════════════════════════════════════
-- 2) nexus.sidebar_items — Ingeniería, Workflow ingeniería
-- ════════════════════════════════════════════════════════════════════════
PRINT '--- sidebar_items ---';

DECLARE @ingenieria NVARCHAR(200) = N'Ingenier' + NCHAR(237) + N'a';
DECLARE @workflow_ing NVARCHAR(200) = N'Workflow ingenier' + NCHAR(237) + N'a';

UPDATE nexus.sidebar_items
SET default_label_es = @ingenieria
WHERE label_i18n_key = 'sections.engineering' AND default_label_es <> @ingenieria;
PRINT '   Updated sections.engineering: ' + CAST(@@ROWCOUNT AS VARCHAR);

UPDATE nexus.sidebar_items
SET default_label_es = @workflow_ing
WHERE label_i18n_key = 'nav.engWorkflow' AND default_label_es <> @workflow_ing;
PRINT '   Updated nav.engWorkflow: ' + CAST(@@ROWCOUNT AS VARCHAR);

-- Buscar otros items con caracteres rotos
DECLARE @rotos INT;
SELECT @rotos = COUNT(*)
FROM nexus.sidebar_items
WHERE default_label_es LIKE N'%' + NCHAR(195) + N'%'  -- Ã = 195 (CP1252 ve UTF-8 byte alto)
   OR default_label_es LIKE N'%' + NCHAR(9568) + N'%';  -- ╠ box drawing CP437
PRINT '   Otros sidebar items con encoding potencialmente roto: ' + CAST(@rotos AS VARCHAR);
GO

-- ════════════════════════════════════════════════════════════════════════
-- 3) box00_adn.departments — buscar cualquier acento roto
-- ════════════════════════════════════════════════════════════════════════
PRINT '--- departments ---';

DECLARE @depts_rotos INT;
SELECT @depts_rotos = COUNT(*)
FROM box00_adn.departments
WHERE name LIKE N'%' + NCHAR(195) + N'%'
   OR name LIKE N'%' + NCHAR(9568) + N'%';
PRINT '   Departments con encoding roto: ' + CAST(@depts_rotos AS VARCHAR);

-- Listar para diagnostico
SELECT TOP 20 id, name FROM box00_adn.departments
WHERE name LIKE N'%' + NCHAR(195) + N'%' OR name LIKE N'%' + NCHAR(9568) + N'%';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 4) Verificacion final
-- ════════════════════════════════════════════════════════════════════════
PRINT '';
PRINT '==> Verificacion encoding companies + sidebar:';
SELECT name, UNICODE(SUBSTRING(name, CHARINDEX(N'P', name) + 1, 1)) AS unicode_2nd_char
FROM box00_adn.companies WHERE is_active = 1 ORDER BY name;

SELECT label_i18n_key, default_label_es
FROM nexus.sidebar_items
WHERE label_i18n_key IN ('sections.engineering','nav.engWorkflow');

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V406%')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('406','V406_fix_encoding_accents.sql', SYSTEM_USER, SYSDATETIME(), 1,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V406_2026-05-21'), 2));
    PRINT '   [OK] migration_history V406';
END

PRINT '';
EXEC dbo.sp_check_all_invariants;

PRINT '';
PRINT '==> V406 COMPLETADA';
GO
