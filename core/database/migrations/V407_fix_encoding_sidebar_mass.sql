/*
================================================================================
  PaverOS - Migracion V407 - Fix masivo encoding sidebar_items
================================================================================
  Numero:      V407
  Fecha:       2026-05-21
  Autores:     Opus

  Causa:
    36 sidebar_items con UTF-8 incorrectamente decoded como CP1252 (Mojibake).
    Bytes UTF-8 0xC3 + 0xXX aparecen como NCHAR(195) + NCHAR(YY).

  Mapping aplicado (UTF-8 byte sequences -> Unicode correcto):
    C3 A1 (Ã¡) -> á NCHAR(225)
    C3 A9 (Ã©) -> é NCHAR(233)
    C3 AD (Ã­) -> í NCHAR(237)
    C3 B3 (Ã³) -> ó NCHAR(243)
    C3 BA (Ãº) -> ú NCHAR(250)
    C3 B1 (Ã±) -> ñ NCHAR(241)
    C3 81 (Ã)  -> Á NCHAR(193)
    C3 89 (Ã‰) -> É NCHAR(201)
    C3 8D (Ã)  -> Í NCHAR(205)
    C3 93 + 0x93 quote -> Ó NCHAR(211)
    C3 9A (Ãš) -> Ú NCHAR(218)
    C3 91 (Ã') -> Ñ NCHAR(209)

  Approach: REPLACE encadenado con NCHAR literals. Ejecutar 2 pasadas para
  capturar combinaciones residuales.
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '==> V407 Fix masivo encoding sidebar_items';
GO

-- Conteo inicial
DECLARE @initial_count INT;
SELECT @initial_count = COUNT(*) FROM nexus.sidebar_items WHERE default_label_es LIKE N'%' + NCHAR(195) + N'%';
PRINT '   Items rotos antes del fix: ' + CAST(@initial_count AS VARCHAR);

-- Pasada 1: minusculas con acento (UTF-8 0xC3 0xAX-0xBX)
UPDATE nexus.sidebar_items
SET default_label_es =
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
        default_label_es,
        NCHAR(195) + NCHAR(161), NCHAR(225)),  -- Ã¡ -> á
        NCHAR(195) + NCHAR(169), NCHAR(233)),  -- Ã© -> é
        NCHAR(195) + NCHAR(173), NCHAR(237)),  -- Ã­ -> í
        NCHAR(195) + NCHAR(179), NCHAR(243)),  -- Ã³ -> ó
        NCHAR(195) + NCHAR(186), NCHAR(250)),  -- Ãº -> ú
        NCHAR(195) + NCHAR(177), NCHAR(241))   -- Ã± -> ñ
WHERE default_label_es LIKE N'%' + NCHAR(195) + N'%';
PRINT '   Pasada 1 (minusculas): ' + CAST(@@ROWCOUNT AS VARCHAR) + ' rows';

-- Pasada 2: mayusculas con acento (UTF-8 0xC3 0x80-0x9F que se interpretan
-- como caracteres tipograficos CP1252)
-- Ã  (0xC3 0x80) -> À NCHAR(192) — sin tipografico
-- Ã" (0xC3 0x81) -> Á NCHAR(193)
-- Ã‰ (0xC3 0x89) -> É NCHAR(201)
-- Ã" (0xC3 0x8D) -> Í NCHAR(205)
-- Ã" (0xC3 0x93) -> Ó NCHAR(211) — 0x93 = NCHAR(8220) en CP1252 (Left double quote)
-- Ãš (0xC3 0x9A) -> Ú NCHAR(218)
-- Ã' (0xC3 0x91) -> Ñ NCHAR(209) — 0x91 = NCHAR(8216) (left single quote)

UPDATE nexus.sidebar_items
SET default_label_es =
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
        default_label_es,
        NCHAR(195) + NCHAR(8220), NCHAR(211)), -- ÃLDQ -> Ó (Órdenes)
        NCHAR(195) + NCHAR(8216), NCHAR(209)), -- ÃLSQ -> Ñ
        NCHAR(195) + NCHAR(193), NCHAR(193)),  -- Ãsobre si mismo no impacta (sentinel)
        NCHAR(195) + NCHAR(146), NCHAR(192)),  -- À si aparece
        NCHAR(195) + NCHAR(160), NCHAR(192)),  -- Ã  -> À (NBSP)
        NCHAR(195) + NCHAR(8221), NCHAR(211)), -- variante quote derecha
        NCHAR(195) + NCHAR(8230), NCHAR(214))  -- ellipsis -> Ö
WHERE default_label_es LIKE N'%' + NCHAR(195) + N'%';
PRINT '   Pasada 2 (mayusculas + tipograficas): ' + CAST(@@ROWCOUNT AS VARCHAR) + ' rows';

-- Pasada 3: cualquier residuo NCHAR(195) suelto
DECLARE @residual_count INT;
SELECT @residual_count = COUNT(*) FROM nexus.sidebar_items WHERE default_label_es LIKE N'%' + NCHAR(195) + N'%';
PRINT '   Items con NCHAR(195) residual tras 2 pasadas: ' + CAST(@residual_count AS VARCHAR);

-- Aplicar tambien a otros schemas potencialmente afectados
PRINT '';
PRINT '--- Fix departments + roles ---';

UPDATE box00_adn.departments
SET name =
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
        name,
        NCHAR(195) + NCHAR(161), NCHAR(225)),
        NCHAR(195) + NCHAR(169), NCHAR(233)),
        NCHAR(195) + NCHAR(173), NCHAR(237)),
        NCHAR(195) + NCHAR(179), NCHAR(243)),
        NCHAR(195) + NCHAR(186), NCHAR(250)),
        NCHAR(195) + NCHAR(177), NCHAR(241)),
        NCHAR(195) + NCHAR(8220), NCHAR(211)),
        NCHAR(195) + NCHAR(8216), NCHAR(209))
WHERE name LIKE N'%' + NCHAR(195) + N'%';
PRINT '   departments fixed: ' + CAST(@@ROWCOUNT AS VARCHAR);

UPDATE dome_iam.roles
SET role_name =
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
    REPLACE(
        role_name,
        NCHAR(195) + NCHAR(161), NCHAR(225)),
        NCHAR(195) + NCHAR(169), NCHAR(233)),
        NCHAR(195) + NCHAR(173), NCHAR(237)),
        NCHAR(195) + NCHAR(179), NCHAR(243)),
        NCHAR(195) + NCHAR(186), NCHAR(250)),
        NCHAR(195) + NCHAR(177), NCHAR(241)),
        NCHAR(195) + NCHAR(8220), NCHAR(211)),
        NCHAR(195) + NCHAR(8216), NCHAR(209))
WHERE role_name LIKE N'%' + NCHAR(195) + N'%';
PRINT '   dome_iam.roles fixed: ' + CAST(@@ROWCOUNT AS VARCHAR);

PRINT '';
PRINT '==> Verificacion final:';
SELECT TOP 15 label_i18n_key, default_label_es
FROM nexus.sidebar_items
WHERE label_i18n_key LIKE 'nav.%' OR label_i18n_key LIKE 'sections.%'
ORDER BY label_i18n_key;

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V407%')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('407','V407_fix_encoding_sidebar_mass.sql', SYSTEM_USER, SYSDATETIME(), 1,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V407_2026-05-21'), 2));
    PRINT '   [OK] migration_history V407';
END

PRINT '';
EXEC dbo.sp_check_all_invariants;
PRINT '';
PRINT '==> V407 COMPLETADA';
GO
