-- V351: Generador dinamico TRY/CATCH wrapping para SPs HIGH
--
-- Estrategia: en lugar de re-escribir cada SP (riesgo), creo SP wrapper que:
--   1. Lee definicion original
--   2. Detecta CREATE PROCEDURE ... AS BEGIN ... END
--   3. Wraps el body interno con BEGIN TRY ... END TRY BEGIN CATCH ... END CATCH
--   4. ALTER PROCEDURE con el body wrapped
--
-- Esto preserva 100% la lógica funcional + añade error handling consistente.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V351: SP wrapper generator ===';
GO

CREATE OR ALTER PROCEDURE dbo.sp_wrap_sp_with_try_catch
    @schema_name SYSNAME,
    @sp_name SYSNAME,
    @dry_run BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @original_def NVARCHAR(MAX);
    SELECT @original_def = OBJECT_DEFINITION(OBJECT_ID(@schema_name + '.' + @sp_name));

    IF @original_def IS NULL
    BEGIN
        PRINT 'SP not found: ' + @schema_name + '.' + @sp_name;
        RETURN;
    END

    -- Detectar 'AS' standalone que abre el cuerpo SP
    DECLARE @as_pos INT;
    DECLARE @search_pos INT = 0;
    DECLARE @found_as INT = 0;

    -- Buscar 'AS' después de los parámetros (heurística: el AS que va después del último parámetro)
    -- Estrategia simple: buscar el primer "\nAS\n" o "\nAS\r\n" o "AS\n" después del último ')' top-level
    -- Para mantener simple: usar PATINDEX con CR/LF
    SET @as_pos = PATINDEX('%' + CHAR(10) + 'AS' + CHAR(13) + '%', @original_def);
    IF @as_pos = 0 SET @as_pos = PATINDEX('%' + CHAR(10) + 'AS' + CHAR(10) + '%', @original_def);
    IF @as_pos = 0 SET @as_pos = PATINDEX('%' + CHAR(13) + CHAR(10) + 'AS' + CHAR(13) + '%', @original_def);
    IF @as_pos = 0 SET @as_pos = PATINDEX('%' + CHAR(13) + CHAR(10) + 'AS' + CHAR(13) + CHAR(10) + '%', @original_def);

    IF @as_pos = 0
    BEGIN
        PRINT 'Cannot locate body AS keyword for ' + @schema_name + '.' + @sp_name;
        RETURN;
    END

    -- Body empieza después de 'AS\n' o 'AS\r\n'
    DECLARE @body_start INT = @as_pos + 4;  -- aproximado (CHAR(10)+AS+CHAR(13)+CHAR(10) = 5)
    -- Refinar: buscar siguiente CRLF tras AS
    DECLARE @crlf_after INT = CHARINDEX(CHAR(10), @original_def, @as_pos + 1);
    IF @crlf_after > 0 SET @body_start = @crlf_after + 1;

    -- Detectar si ya tiene TRY/CATCH
    DECLARE @body NVARCHAR(MAX) = SUBSTRING(@original_def, @body_start, LEN(@original_def));
    IF CHARINDEX('BEGIN TRY', @body) > 0
    BEGIN
        PRINT 'SP already has BEGIN TRY: ' + @schema_name + '.' + @sp_name;
        RETURN;
    END

    -- Sustituir CREATE PROCEDURE -> CREATE OR ALTER PROCEDURE
    DECLARE @new_def NVARCHAR(MAX) = REPLACE(@original_def, 'CREATE PROCEDURE', 'CREATE OR ALTER PROCEDURE');
    SET @new_def = REPLACE(@new_def, 'CREATE   PROCEDURE', 'CREATE OR ALTER PROCEDURE');

    -- Wrap body: localizar BEGIN ... END del cuerpo SP
    -- Estrategia: buscar primer 'BEGIN' después de AS y último END del SP
    DECLARE @begin_pos INT = CHARINDEX('BEGIN', @new_def, @as_pos);
    DECLARE @last_end_pos INT = LEN(@new_def);
    -- Buscar el END que cierra el SP (final del string)
    WHILE @last_end_pos > 0 AND SUBSTRING(@new_def, @last_end_pos, 1) IN (' ', CHAR(9), CHAR(10), CHAR(13), ';')
        SET @last_end_pos = @last_end_pos - 1;
    -- Posición real del END final
    IF @last_end_pos > 3 AND UPPER(SUBSTRING(@new_def, @last_end_pos - 2, 3)) = 'END'
        SET @last_end_pos = @last_end_pos - 2;
    ELSE
    BEGIN
        PRINT 'Cannot locate closing END for ' + @schema_name + '.' + @sp_name;
        RETURN;
    END

    DECLARE @body_after_begin NVARCHAR(MAX) = SUBSTRING(@new_def, @begin_pos + 5, @last_end_pos - @begin_pos - 5);
    DECLARE @sp_quoted NVARCHAR(256) = REPLACE(@schema_name + '.' + @sp_name, '''', '''''');

    DECLARE @wrapped NVARCHAR(MAX) =
        SUBSTRING(@new_def, 1, @begin_pos + 4) + N'
    SET NOCOUNT ON;
    BEGIN TRY
        ' + @body_after_begin + N'
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES (''' + @schema_name + N''', ''' + @sp_name + N''', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END';

    IF @dry_run = 1
    BEGIN
        PRINT '=== DRY RUN: ' + @schema_name + '.' + @sp_name + ' ===';
        PRINT LEFT(@wrapped, 2000);
    END
    ELSE
    BEGIN
        BEGIN TRY
            EXEC sp_executesql @wrapped;
            PRINT 'WRAPPED: ' + @schema_name + '.' + @sp_name;
            -- Limpiar audit
            DELETE FROM dbo.sp_quality_audit WHERE schema_name=@schema_name AND procedure_name=@sp_name AND issue_type='MISSING_TRY_CATCH';
            IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID(@schema_name+'.'+@sp_name) AND name='PENDING_TRY_CATCH_REFACTOR')
                EXEC sys.sp_dropextendedproperty @name=N'PENDING_TRY_CATCH_REFACTOR', @level0type=N'SCHEMA', @level0name=@schema_name, @level1type=N'PROCEDURE', @level1name=@sp_name;
        END TRY
        BEGIN CATCH
            PRINT 'WRAP ERR ' + @schema_name + '.' + @sp_name + ': ' + ERROR_MESSAGE();
        END CATCH
    END
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Wrapper generator V351: envuelve SP con BEGIN TRY/CATCH preservando body original. Solo aplicar a SPs simples sin TRY interno.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_wrap_sp_with_try_catch';
GO

-- Test dry-run con un SP corto
PRINT '=== TEST DRY-RUN ===';
EXEC dbo.sp_wrap_sp_with_try_catch @schema_name='dbo', @sp_name='sp_register_biometric_credential', @dry_run=1;
GO
