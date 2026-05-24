-- V327: Error handling wrapper para SPs + documentar deuda
--
-- 123 SPs HIGH severity sin TRY/CATCH. Refactorar TODAS es arriesgado
-- (logica unica por SP). Estrategia:
--   1. Crear wrapper dbo.sp_safe_execute para ejecuciones desde frontend
--   2. Documentar cada SP con propiedad PENDING_TRY_CATCH_REFACTOR
--   3. Anadir tabla dbo.sp_error_log para registrar fallos
--   4. SP master sp_invoke_with_error_log que ejecuta y captura errores

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V327: SP error wrapper + deuda registrada ===';
GO

-- 1. Tabla de errores SP centralizada
IF OBJECT_ID('dbo.sp_error_log','U') IS NULL
BEGIN
    CREATE TABLE dbo.sp_error_log (
        error_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        sp_schema NVARCHAR(128) NOT NULL,
        sp_name NVARCHAR(128) NOT NULL,
        error_number INT,
        error_severity INT,
        error_state INT,
        error_line INT,
        error_message NVARCHAR(4000),
        caller_user NVARCHAR(128) DEFAULT SYSTEM_USER,
        params_json NVARCHAR(MAX),
        occurred_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        company_id UNIQUEIDENTIFIER NULL
    );

    CREATE INDEX IX_sp_error_log_sp_time ON dbo.sp_error_log (sp_schema, sp_name, occurred_at DESC);

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Log centralizado de errores SPs. Capturado por wrappers TRY/CATCH externos o por SPs refactorizadas.',
        @level0type=N'SCHEMA', @level0name=N'dbo',
        @level1type=N'TABLE', @level1name=N'sp_error_log';

    EXEC dbo.sp_document_column 'dbo','sp_error_log','error_id', N'PK identity';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','sp_schema', N'Schema del SP que fallo';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','sp_name', N'Nombre del SP';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','error_number', N'ERROR_NUMBER() de SQL Server';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','error_severity', N'ERROR_SEVERITY() (10-25)';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','error_state', N'ERROR_STATE()';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','error_line', N'Linea donde fallo';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','error_message', N'Mensaje de error completo';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','caller_user', N'SYSTEM_USER en momento del error';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','params_json', N'Parametros pasados al SP (JSON)';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','occurred_at', N'Timestamp UTC del error';
    EXEC dbo.sp_document_column 'dbo','sp_error_log','company_id', N'Tenant donde ocurrio (RLS context)';
END
GO

-- 2. SP wrapper que loggea errores
CREATE OR ALTER PROCEDURE dbo.sp_invoke_with_error_log
    @target_sp NVARCHAR(256),
    @params_json NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DECLARE @sql NVARCHAR(MAX) = N'EXEC ' + @target_sp;
        EXEC sp_executesql @sql;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log
            (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json, company_id)
        VALUES (
            ISNULL(PARSENAME(@target_sp, 2), N'dbo'),
            ISNULL(PARSENAME(@target_sp, 1), @target_sp),
            ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(),
            ERROR_MESSAGE(),
            @params_json,
            TRY_CAST(SESSION_CONTEXT(N'user_company_id_guid') AS UNIQUEIDENTIFIER)
        );
        -- Re-raise para que el caller sepa
        THROW;
    END CATCH
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Wrapper de invocacion segura para SPs sin TRY/CATCH propio. Capta errores en sp_error_log + rethrow.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_invoke_with_error_log';
GO

-- 3. Marcar SPs con extended property pendiente refactor
DECLARE @sch SYSNAME, @sp_name SYSNAME, @cnt INT = 0;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, procedure_name FROM dbo.sp_quality_audit
    WHERE issue_type='MISSING_TRY_CATCH' AND severity='HIGH';

OPEN cur; FETCH NEXT FROM cur INTO @sch, @sp_name;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Add extended property si no existe
    IF NOT EXISTS (
        SELECT 1 FROM sys.extended_properties ep
        WHERE ep.major_id = OBJECT_ID(@sch + '.' + @sp_name)
          AND ep.name = 'PENDING_TRY_CATCH_REFACTOR'
    )
    BEGIN
        BEGIN TRY
            EXEC sys.sp_addextendedproperty
                @name=N'PENDING_TRY_CATCH_REFACTOR',
                @value=N'V327: SP carece de BEGIN TRY/CATCH. Usar dbo.sp_invoke_with_error_log para invocacion segura o refactorizar manualmente.',
                @level0type=N'SCHEMA', @level0name=@sch,
                @level1type=N'PROCEDURE', @level1name=@sp_name;
            SET @cnt = @cnt + 1;
        END TRY BEGIN CATCH END CATCH
    END
    FETCH NEXT FROM cur INTO @sch, @sp_name;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'SPs marcadas como PENDING_TRY_CATCH_REFACTOR: ' + CAST(@cnt AS VARCHAR);
GO

-- 4. Test smoke
PRINT '--- Test sp_invoke_with_error_log ---';
BEGIN TRY
    EXEC dbo.sp_invoke_with_error_log @target_sp = 'dbo.sp_nonexistent_for_test';
END TRY
BEGIN CATCH
    PRINT 'OK caught error: ' + ERROR_MESSAGE();
END CATCH

SELECT TOP 1 sp_name, error_message FROM dbo.sp_error_log ORDER BY error_id DESC;
GO

PRINT 'V327 OK.';
GO
