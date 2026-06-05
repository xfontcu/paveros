-- ============================================================
-- V722 - dbo.fn_validate_mdct_v64
-- Ref spec: MDCT v6.4 section 4.2.6 (formato canonico grabado fisico)
--           MDCT v6.4 section 4.3.1  (rangos posicion numerica)
--
-- Crea funcion escalar dbo.fn_validate_mdct_v64(@code NVARCHAR(50))
-- Valida formato estricto MDCT v6.4: POS-TRQ-REV-LOT
--   POS : 4 digitos numericos exactos (0000-9999), SIN prefijo letra
--   TRQ : 1-6 chars alfanumericos (tipicamente 4 digitos, sin prefijo M-)
--   REV : 2 chars: '00'-'99' o '//' (pieza original sin revision)
--   LOT : 2 digitos numericos exactos (00-99)
--   SEP : guion '-' como separador (exactamente 3 guiones en total)
-- Devuelve: 1 = valido, 0 = invalido, NULL = @code IS NULL
--
-- POS numerica obligatoria: decision Director 2026-06-04 - migrar prefijos
-- letra a numericos segun MDCT v6.4 sec 4.3.1 antes de activar constraint.
-- La funcion NO acepta POS con letras (ej. P001, C001) - son pre-backfill.
--
-- ESTADO : DRY-RUN (@apply = 0). NO APLICAR sin orden Director.
-- AUTOR  : Sonnet (Claude Code) 2026-06-04
-- PILAR  : Pilar 10 MDCT al 100%
-- PREV   : MAX(version) verificado = 717 (2026-06-04)
-- NEXT   : V723_add_mdct_code_v64_column.sql
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '--- V722 fn_validate_mdct_v64 --- DRY-RUN ---';
GO

DECLARE @apply BIT = 0;

-- Pre-validacion: V717 aplicada
DECLARE @max_v INT;
SELECT @max_v = MAX(CAST(version AS INT))
FROM dbo.migration_history
WHERE ISNUMERIC(version) = 1 AND CAST(version AS FLOAT) <= 717;

IF @max_v < 717
BEGIN
    PRINT '[ERROR] V717 no aplicada. MAX version base = ' + CAST(ISNULL(@max_v, 0) AS VARCHAR(10));
    RAISERROR('V722-PRE: base V717 no confirmada', 16, 1);
END
ELSE
BEGIN
    PRINT '[OK] Pre-validacion: MAX version base = ' + CAST(@max_v AS VARCHAR(10));

    DECLARE @already INT;
    SELECT @already = COUNT(1) FROM dbo.migration_history WHERE version = '722';

    IF @already > 0
    BEGIN
        PRINT '[SKIP] V722 ya aplicada. Nada que hacer.';
    END
    ELSE
    BEGIN
        IF @apply = 0
        BEGIN
            PRINT '[DRY-RUN] Se crearia: dbo.fn_validate_mdct_v64';
            PRINT '[DRY-RUN] Logica POS: exactamente 4 digitos numericos (sec 4.3.1)';
            PRINT '[DRY-RUN] Logica TRQ: 1-6 alfanum (sin M- prefix)';
            PRINT '[DRY-RUN] Logica REV: [0-9][0-9] o //';
            PRINT '[DRY-RUN] Logica LOT: [0-9][0-9]';
            PRINT '[DRY-RUN] Test 1110-2003-00-00 -> 1 (valido)';
            PRINT '[DRY-RUN] Test 3200-2003-00-00 -> 1 (valido)';
            PRINT '[DRY-RUN] Test 2500-2011-//-00 -> 1 (valido, REV original)';
            PRINT '[DRY-RUN] Test P001-2003-00-00 -> 0 (POS con letra, invalido post-backfill)';
            PRINT '[DRY-RUN] Test 1110-2003-0-00  -> 0 (REV 1 digito, invalido)';
            PRINT '[DRY-RUN] Test 1110-2003-00    -> 0 (solo 2 separadores, invalido)';
            PRINT '[DRY-RUN] Test NULL             -> NULL';
            PRINT '[DRY-RUN] @apply=0: NO se ejecuta DDL.';
        END
        ELSE
        BEGIN
            BEGIN TRY
                BEGIN TRANSACTION tx_v722;

                IF OBJECT_ID('dbo.fn_validate_mdct_v64', 'FN') IS NOT NULL
                    EXEC sp_executesql N'DROP FUNCTION dbo.fn_validate_mdct_v64;';

                -- EXEC sp_executesql en 1 LINEA (pitfall #2 memoria feedback_sql_server_redaccion_scripts_pitfalls)
                -- Logica: 4 segmentos separados por '-'; POS=4 dig numericos; TRQ=1-6 alfanum; REV=2dig o '//'; LOT=2dig num
                EXEC sp_executesql N'CREATE FUNCTION dbo.fn_validate_mdct_v64 (@code NVARCHAR(50)) RETURNS BIT WITH SCHEMABINDING AS BEGIN IF @code IS NULL RETURN NULL; DECLARE @d1 INT, @d2 INT, @d3 INT, @s1 NVARCHAR(10), @s2 NVARCHAR(10), @s3 NVARCHAR(10), @s4 NVARCHAR(10); IF (LEN(@code) - LEN(REPLACE(@code, N''-'', N''''))) <> 3 RETURN 0; SET @d1 = CHARINDEX(N''-'', @code, 1); SET @d2 = CHARINDEX(N''-'', @code, @d1 + 1); SET @d3 = CHARINDEX(N''-'', @code, @d2 + 1); IF @d1 < 1 OR @d2 <= @d1 OR @d3 <= @d2 RETURN 0; SET @s1 = SUBSTRING(@code, 1, @d1 - 1); SET @s2 = SUBSTRING(@code, @d1 + 1, @d2 - @d1 - 1); SET @s3 = SUBSTRING(@code, @d2 + 1, @d3 - @d2 - 1); SET @s4 = SUBSTRING(@code, @d3 + 1, LEN(@code)); IF LEN(@s1) <> 4 RETURN 0; IF @s1 LIKE N''%[^0-9]%'' RETURN 0; IF LEN(@s2) < 1 OR LEN(@s2) > 6 RETURN 0; IF @s2 LIKE N''%[^A-Za-z0-9]%'' RETURN 0; IF NOT (@s3 = N''//'' OR @s3 LIKE N''[0-9][0-9]'') RETURN 0; IF @s4 NOT LIKE N''[0-9][0-9]'' RETURN 0; RETURN 1; END;';
                PRINT '[OK] dbo.fn_validate_mdct_v64 creada.';

                INSERT INTO dbo.migration_history
                    (version, script_name, checksum, applied_by, applied_at, success)
                VALUES
                    ('722', 'V722_fn_validate_mdct_v64.sql', 'V722-FN-VALIDATE-MDCT-V64-PILAR10', SUSER_SNAME(), GETDATE(), 1);
                PRINT '[OK] V722 registrada en migration_history.';

                COMMIT TRANSACTION tx_v722;
                PRINT '[DONE] V722 aplicada con exito.';
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION tx_v722;
                PRINT '[FAIL] V722 revertida. Error: ' + ERROR_MESSAGE();
                THROW;
            END CATCH
        END
    END
END
GO
