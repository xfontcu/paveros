-- V352: Batch wrap SPs HIGH sin transacciones explícitas
--
-- Aplica sp_wrap_sp_with_try_catch a SPs simples (sin BEGIN TRANSACTION) que
-- son los más seguros para auto-refactor.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V352: Batch wrap SPs sin TRAN ===';
GO

DECLARE @sch SYSNAME, @sp SYSNAME, @applied INT = 0, @errs INT = 0;
DECLARE @sps TABLE (sch SYSNAME, sp SYSNAME);

INSERT INTO @sps (sch, sp)
SELECT TOP 50 s.name, p.name
FROM dbo.sp_quality_audit q
JOIN sys.procedures p ON p.name=q.procedure_name
JOIN sys.schemas s ON p.schema_id=s.schema_id AND s.name=q.schema_name
JOIN sys.sql_modules sm ON sm.object_id=p.object_id
WHERE q.severity='HIGH' AND q.issue_type='MISSING_TRY_CATCH'
  AND sm.definition NOT LIKE '%BEGIN TRANSACTION%'
  AND sm.definition NOT LIKE '%BEGIN TRAN%'
  AND LEN(sm.definition) < 2500;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, sp FROM @sps;
OPEN cur; FETCH NEXT FROM cur INTO @sch, @sp;
WHILE @@FETCH_STATUS=0
BEGIN
    BEGIN TRY
        EXEC dbo.sp_wrap_sp_with_try_catch @schema_name=@sch, @sp_name=@sp, @dry_run=0;
        SET @applied = @applied + 1;
    END TRY
    BEGIN CATCH
        SET @errs = @errs + 1;
        PRINT 'ERR ' + @sch+'.'+@sp + ': ' + LEFT(ERROR_MESSAGE(), 200);
    END CATCH
    FETCH NEXT FROM cur INTO @sch, @sp;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V352 wrapped: ' + CAST(@applied AS VARCHAR);
PRINT 'V352 errors: ' + CAST(@errs AS VARCHAR);

DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
