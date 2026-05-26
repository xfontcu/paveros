-- =============================================================================
-- V490 — Fix INV-TRG-XACT (3 triggers sin XACT_ABORT ON) + SYSTEM_MODE NORMAL
-- =============================================================================
-- Director 2026-05-26: cerrar 3 fails residuales operations + activar NORMAL
-- (memoria 2026-05-23 declaró NORMAL pero state_mode actual = SIMULACION).

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V490 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Fix 3 triggers die_components añadiendo SET XACT_ABORT ON ───────────
DECLARE @trigger_id INT, @name NVARCHAR(128), @def NVARCHAR(MAX), @i INT;
DECLARE @fixed_count INT = 0;

DECLARE trg_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT tr.object_id, tr.name
    FROM sys.triggers tr
    JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
    JOIN sys.tables t ON t.object_id = tr.parent_id
    WHERE tr.is_disabled = 0
      AND tr.parent_class = 1
      AND sm.uses_quoted_identifier = 1
      AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%'
      AND SCHEMA_NAME(t.schema_id) = 'engineering'
      AND OBJECT_NAME(tr.parent_id) = 'die_components';

OPEN trg_cursor;
FETCH NEXT FROM trg_cursor INTO @trigger_id, @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @def = OBJECT_DEFINITION(@trigger_id);
    -- Sustituir CREATE TRIGGER → ALTER TRIGGER (primera ocurrencia)
    SET @i = CHARINDEX('CREATE TRIGGER', @def);
    IF @i = 0 SET @i = CHARINDEX('CREATE   TRIGGER', @def);
    IF @i > 0
        SET @def = STUFF(@def, @i, 6, 'ALTER');  -- 'CREATE' → 'ALTER'

    -- Inyectar SET XACT_ABORT ON; en la primera línea AS\nBEGIN o AS BEGIN
    DECLARE @as_pos INT = CHARINDEX(CHAR(10)+'AS', @def);
    IF @as_pos = 0 SET @as_pos = CHARINDEX(CHAR(13)+CHAR(10)+'AS', @def);
    IF @as_pos > 0
    BEGIN
        DECLARE @begin_pos INT = CHARINDEX('BEGIN', @def, @as_pos);
        IF @begin_pos > 0
            SET @def = STUFF(@def, @begin_pos + 5, 0, CHAR(13)+CHAR(10)+'    SET XACT_ABORT ON;');
        ELSE
            -- No hay BEGIN explícito, añadir después de AS
            SET @def = STUFF(@def, @as_pos + 3, 0, CHAR(13)+CHAR(10)+'SET XACT_ABORT ON;');
    END

    BEGIN TRY
        EXEC sp_executesql @def;
        SET @fixed_count = @fixed_count + 1;
        PRINT '  [V490 F1] Trigger fixed: ' + @name;
    END TRY
    BEGIN CATCH
        PRINT '  [V490 F1] ERROR fixing ' + @name + ': ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM trg_cursor INTO @trigger_id, @name;
END
CLOSE trg_cursor;
DEALLOCATE trg_cursor;

PRINT '  [V490 F1] Triggers fixed total: ' + CAST(@fixed_count AS varchar);

-- Verificar post-fix
DECLARE @remaining INT;
SELECT @remaining = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
WHERE tr.is_disabled = 0 AND tr.parent_class = 1
  AND sm.uses_quoted_identifier = 1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';
PRINT '  [V490 F1] INV-TRG-XACT remaining violations: ' + CAST(@remaining AS varchar);

-- ─── F2. SYSTEM_STATE → NORMAL ──────────────────────────────────────────────
DECLARE @current_mode NVARCHAR(50);
SELECT @current_mode = state_mode FROM dome_core.system_state WHERE id=(SELECT MAX(id) FROM dome_core.system_state);
PRINT '  [V490 F2] SYSTEM_STATE actual: ' + ISNULL(@current_mode,'NULL');

IF @current_mode <> 'NORMAL'
BEGIN
    INSERT INTO dome_core.system_state (state_mode, activated_by, activated_at, reason)
    VALUES (
        'NORMAL',
        '006835F4-C0B3-4E04-A417-35DF295F1F5C',  -- Director xfontcuberta
        SYSUTCDATETIME(),
        N'V490: Re-activar NORMAL tras regresión a SIMULACION. Sprint Recambios 100%. Auth dev-login bloqueado por SYSTEM_MODE.'
    );
    PRINT '  [V490 F2] SYSTEM_STATE → NORMAL insertado';
END
ELSE PRINT '  [V490 F2] SYSTEM_STATE ya en NORMAL, skip';

-- ─── Migration history ──────────────────────────────────────────────────────
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('490', 'V490_xact_abort_3_triggers_plus_sysmode.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V490 COMMIT ════';
GO
