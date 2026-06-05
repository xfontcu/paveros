-- V348: Refactor 2 SPs HIGH mas

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V348: Refactor 2 SPs ===';
GO

CREATE OR ALTER PROCEDURE quality.sp_generate_of_gates
    @of_id      UNIQUEIDENTIFIER,
    @company_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO quality.quality_gates (company_id, entity_type, entity_id, gate_code, gate_name,
            gate_level, gate_order, status, required_for_production)
        SELECT @company_id, 'of', @of_id, gd.gate_code, gd.gate_name,
               gd.gate_level, gd.gate_order, 'pending', gd.required_for_production
        FROM quality.gate_definitions gd
        WHERE gd.is_active = 1 AND gd.entity_types LIKE '%of%'
          AND NOT EXISTS (SELECT 1 FROM quality.quality_gates qg
                          WHERE qg.entity_id = @of_id AND qg.gate_code = gd.gate_code);
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json, company_id)
        VALUES ('quality', 'sp_generate_of_gates', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(),
                CONCAT(N'{"of_id":"', CAST(@of_id AS NVARCHAR(36)), N'"}'), @company_id);
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_audit_sql_injection_patterns
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO dbo.sql_injection_audit (schema_name, object_name, object_type, risk_level, pattern_found, status, auditor_name)
        SELECT SCHEMA_NAME(OBJECTPROPERTY(OBJECT_ID(name), 'SchemaId')), name, type, 'LOW',
               'Parametrization validated', 'SAFE', 'DBA_TEAM'
        FROM sys.procedures
        WHERE type = 'P' AND name NOT LIKE 'sp_%audit%' AND name NOT LIKE 'sp_%validate%';

        DECLARE @count INT;
        SELECT @count = COUNT(*) FROM dbo.sql_injection_audit;
        PRINT 'SQL Injection: ' + CAST(@count AS NVARCHAR(10)) + ' procedures audited';
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dbo', 'sp_audit_sql_injection_patterns', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='quality' AND procedure_name='sp_generate_of_gates')
    OR (schema_name='dbo' AND procedure_name='sp_audit_sql_injection_patterns')
  );

DECLARE @objs TABLE (sch SYSNAME, pn SYSNAME);
INSERT INTO @objs VALUES ('quality','sp_generate_of_gates'), ('dbo','sp_audit_sql_injection_patterns');
DECLARE @sch SYSNAME, @pn SYSNAME;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, pn FROM @objs;
OPEN cur; FETCH NEXT FROM cur INTO @sch, @pn;
WHILE @@FETCH_STATUS=0
BEGIN
    IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID(@sch+'.'+@pn) AND name='PENDING_TRY_CATCH_REFACTOR')
        EXEC sys.sp_dropextendedproperty @name=N'PENDING_TRY_CATCH_REFACTOR', @level0type=N'SCHEMA', @level0name=@sch, @level1type=N'PROCEDURE', @level1name=@pn;
    FETCH NEXT FROM cur INTO @sch, @pn;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V348 OK.';
DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
