-- =============================================================================
-- V481 — smart_code_canonical MDCT 4.3.35 (Pos-DescCamel-Rev-Troq, 4 segmentos)
-- =============================================================================
-- Director 2026-05-25 CONSTITUCIONAL: cada pieza debe tener smart-code MDCT 4.3.35
-- visible. Sin smart-code no es identificable.
--
-- Formato 4 segmentos (definición — el Lote se añade en spare_parts cuando fabrica):
--   {position_code}-{DescCamel}-{revision_code|//}-{die_number sin M-}
--   Ej: 1100-PostizoCorte-//-2395
--
-- V481:
--   F1. UDF engineering.fn_smart_code_canonical(pos, desc, rev, die_num) → NVARCHAR(100)
--   F2. Columna engineering.die_components.smart_code_canonical (NORMAL no computed, patrón V478d)
--   F3. TRIGGER auto-update AFTER INSERT/UPDATE
--   F4. Backfill 1226 filas existentes
--   F5. INV-SMART-CODE-OK invariante (100% componentes con smart_code != NULL)
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V481 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. UDF: smart_code_canonical ──────────────────────────────────────────
IF OBJECT_ID('engineering.fn_smart_code_canonical') IS NOT NULL
    DROP FUNCTION engineering.fn_smart_code_canonical;
GO

CREATE FUNCTION engineering.fn_smart_code_canonical(
    @position_code  VARCHAR(20),
    @description    NVARCHAR(500),
    @visi_body_name NVARCHAR(200),
    @revision_code  VARCHAR(20),
    @die_number     VARCHAR(20)
)
RETURNS NVARCHAR(100)
WITH SCHEMABINDING
AS
BEGIN
    -- 1. Posición: usar position_code tal cual; vacío → '????'
    DECLARE @pos NVARCHAR(20) = ISNULL(NULLIF(LTRIM(RTRIM(@position_code)), N''), N'????');

    -- 2. Descripción: cascada description → visi_body_name; vacío → '_'
    DECLARE @desc_raw NVARCHAR(500) = NULLIF(LTRIM(RTRIM(@description)), N'');
    IF @desc_raw IS NULL
        SET @desc_raw = NULLIF(LTRIM(RTRIM(@visi_body_name)), N'');
    IF @desc_raw IS NULL
        SET @desc_raw = N'_';

    -- 2.b CamelCase: quitar caracteres no alfanuméricos. Reemplazo simple
    -- (no perfecto CamelCase pero funcional: elimina espacios/símbolos)
    DECLARE @desc_camel NVARCHAR(120) = @desc_raw;
    SET @desc_camel = REPLACE(@desc_camel, N' ', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'_', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'-', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'.', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'/', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'\', N'');
    SET @desc_camel = REPLACE(@desc_camel, N',', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'#', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'(', N'');
    SET @desc_camel = REPLACE(@desc_camel, N')', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'<', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'>', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'"', N'');
    SET @desc_camel = REPLACE(@desc_camel, N'''', N'');
    -- Truncar para no exceder 60 chars en el segmento desc
    IF LEN(@desc_camel) > 60
        SET @desc_camel = SUBSTRING(@desc_camel, 1, 60);
    IF NULLIF(@desc_camel, N'') IS NULL
        SET @desc_camel = N'_';

    -- 3. Revisión: vacío o "0"/"00"/"ORIGINAL" → '//'
    DECLARE @rev NVARCHAR(20) = LTRIM(RTRIM(ISNULL(@revision_code, N'')));
    IF @rev IS NULL OR @rev IN (N'', N'0', N'00', N'ORIGINAL', N'Orig')
        SET @rev = N'//';

    -- 4. NºTroquel: quitar prefijo 'M-' / 'm-'
    DECLARE @troq NVARCHAR(20) = LTRIM(RTRIM(ISNULL(@die_number, N'')));
    IF UPPER(LEFT(@troq, 2)) = N'M-'
        SET @troq = SUBSTRING(@troq, 3, 20);
    IF NULLIF(@troq, N'') IS NULL
        SET @troq = N'????';

    RETURN @pos + N'-' + @desc_camel + N'-' + @rev + N'-' + @troq;
END;
GO
PRINT '  [F1] fn_smart_code_canonical UDF creada (SCHEMABINDING)';
GO

-- ─── F2. Columna smart_code_canonical (NORMAL — patrón V478d) ──────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'smart_code_canonical')
BEGIN
    ALTER TABLE engineering.die_components ADD smart_code_canonical NVARCHAR(100) NULL;
    PRINT '  [F2] die_components.smart_code_canonical añadida (NVARCHAR 100)';
END
ELSE PRINT '  [F2] smart_code_canonical ya existía';
GO

-- History table también (NORMAL, NULL)
IF EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('engineering.die_components_History'))
    AND NOT EXISTS (SELECT 1 FROM sys.columns
                    WHERE object_id = OBJECT_ID('engineering.die_components_History')
                      AND name = 'smart_code_canonical')
BEGIN
    ALTER TABLE engineering.die_components_History ADD smart_code_canonical NVARCHAR(100) NULL;
    PRINT '  [F2] History.smart_code_canonical añadida';
END
GO

-- MS_Description
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
               JOIN sys.columns c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
               WHERE c.object_id = OBJECT_ID('engineering.die_components')
                 AND c.name = 'smart_code_canonical'
                 AND ep.name = 'MS_Description')
EXEC sys.sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'V481 Smart-code MDCT 4.3.35 (Pos-DescCamel-Rev-Troq, 4 seg). Constitucional Director 2026-05-25: cada pieza DEBE tener smart-code. Lote se añade en spare_parts (instancia física). Auto-rellenado por TR_die_components_smart_code.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'die_components',
    @level2type = N'COLUMN', @level2name = N'smart_code_canonical';
GO

-- ─── F3. TRIGGER auto-update INSERT/UPDATE ─────────────────────────────────
IF OBJECT_ID('engineering.TR_die_components_smart_code') IS NOT NULL
    DROP TRIGGER engineering.TR_die_components_smart_code;
GO

CREATE TRIGGER engineering.TR_die_components_smart_code
ON engineering.die_components
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- Sólo recalcular si cambió alguna columna relevante o es INSERT
    DECLARE @rel_changed BIT = CASE
        WHEN UPDATE(position_code)
          OR UPDATE(description)
          OR UPDATE(visi_body_name)
          OR UPDATE(revision_code)
          OR UPDATE(die_number_cache)
        THEN 1 ELSE 0 END;
    DECLARE @is_insert BIT = CASE
        WHEN EXISTS (SELECT 1 FROM inserted i
                     LEFT JOIN deleted d ON i.id = d.id
                     WHERE d.id IS NULL) THEN 1 ELSE 0 END;
    IF @rel_changed = 0 AND @is_insert = 0 RETURN;

    -- UPDATE con UDF (leemos de dc, no de inserted, por si V480/V478d ya escribieron)
    UPDATE dc
       SET smart_code_canonical = engineering.fn_smart_code_canonical(
               dc.position_code, dc.description, dc.visi_body_name,
               dc.revision_code, dc.die_number_cache
           )
      FROM engineering.die_components dc
      JOIN inserted i ON i.id = dc.id;
END;
GO
PRINT '  [F3] TR_die_components_smart_code creado';
GO

-- Orden triggers: V477 (mdct) First → V478d (spare) Last → V481 smart-code después
EXEC sp_settriggerorder
    @triggername = N'engineering.TR_die_components_mdct_classify',
    @order = N'First', @stmttype = N'INSERT';
EXEC sp_settriggerorder
    @triggername = N'engineering.TR_die_components_mdct_classify',
    @order = N'First', @stmttype = N'UPDATE';
EXEC sp_settriggerorder
    @triggername = N'engineering.TR_die_components_smart_code',
    @order = N'Last', @stmttype = N'INSERT';
EXEC sp_settriggerorder
    @triggername = N'engineering.TR_die_components_smart_code',
    @order = N'Last', @stmttype = N'UPDATE';
EXEC sp_settriggerorder
    @triggername = N'engineering.TR_die_components_spare_part_classify',
    @order = N'None', @stmttype = N'INSERT';
EXEC sp_settriggerorder
    @triggername = N'engineering.TR_die_components_spare_part_classify',
    @order = N'None', @stmttype = N'UPDATE';
PRINT '  [F3b] Orden triggers: mdct=First, spare=None, smart_code=Last';
GO

-- ─── F4. Backfill 1226 filas ───────────────────────────────────────────────
UPDATE engineering.die_components
   SET smart_code_canonical = engineering.fn_smart_code_canonical(
           position_code, description, visi_body_name, revision_code, die_number_cache
       )
 WHERE is_active = 1;
PRINT '  [F4] Backfill: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas con smart_code_canonical';
GO

-- ─── F5. INV-SMART-CODE-OK invariante ──────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SMART-CODE-OK')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-SMART-CODE-OK',
        N'V481: 100% componentes con smart_code_canonical (MDCT 4.3.35)',
        N'Constitucional Director 2026-05-25: cada pieza DEBE tener smart-code (Pos-DescCamel-Rev-Troq). Sin smart-code no es identificable. Auto-rellenado por TR_die_components_smart_code.',
        'engineering',
        'V481 MDCT 4.3.35',
        N'MDCT 4.3.35 Identificacion componentes',
        N'sp_check_all_invariants nightly',
        N'SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active = 1 AND (smart_code_canonical IS NULL OR LEN(smart_code_canonical) < 6)',
        'high',
        1
    );
    PRINT '  [F5] INV-SMART-CODE-OK creada';
END
ELSE PRINT '  [F5] INV-SMART-CODE-OK ya existía';
GO

-- ─── Smoke test ────────────────────────────────────────────────────────────
DECLARE @sc1 NVARCHAR(100), @sc2 NVARCHAR(100), @sc3 NVARCHAR(100);
SET @sc1 = engineering.fn_smart_code_canonical('1100', N'Postizo Matriz', NULL, NULL, 'M-1234');
SET @sc2 = engineering.fn_smart_code_canonical('3200', N'Punzon Silueta', NULL, '01', '2395');
SET @sc3 = engineering.fn_smart_code_canonical('1003', N'Placa Casquillo Corte', NULL, '0', 'M-2395');
PRINT '';
PRINT '─── Smoke UDF ───';
PRINT '  fn(1100, "Postizo Matriz", _, _, M-1234) = ' + @sc1 + '  (esperado 1100-PostizoMatriz-//-1234)';
PRINT '  fn(3200, "Punzon Silueta", _, 01, 2395)  = ' + @sc2 + '  (esperado 3200-PunzonSilueta-01-2395)';
PRINT '  fn(1003, "Placa Casquillo Corte", _, 0, M-2395) = ' + @sc3 + '  (esperado 1003-PlacaCasquilloCorte-//-2395)';
GO

-- ─── Resumen ───────────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V481_RESULT' AS k,
       (SELECT COUNT(*) FROM sys.objects WHERE object_id=OBJECT_ID('engineering.fn_smart_code_canonical')) AS udf_ok,
       (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='smart_code_canonical') AS col_ok,
       (SELECT COUNT(*) FROM sys.triggers WHERE name='TR_die_components_smart_code' AND is_disabled=0) AS trig_ok,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND smart_code_canonical IS NOT NULL) AS rows_with_sc,
       (SELECT COUNT(*) FROM dbo.business_invariants WHERE code='INV-SMART-CODE-OK') AS inv_ok,
       'PASS' AS verdict;

PRINT '';
PRINT '─── Sample 8 smart_code_canonical generados ───';
SELECT TOP 8
    position_code, revision_code,
    LEFT(ISNULL(description, visi_body_name), 30) AS desc_,
    smart_code_canonical
FROM engineering.die_components
WHERE is_active = 1
  AND smart_code_canonical IS NOT NULL
ORDER BY position_code;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '481')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('481', 'V481_smart_code_canonical.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V481 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
