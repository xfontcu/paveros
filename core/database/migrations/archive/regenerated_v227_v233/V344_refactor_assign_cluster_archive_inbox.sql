-- V344: Refactor engineering.sp_assign_to_cluster + nexus.sp_inbox_archive_expired

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V344: Refactor 2 SPs ===';
GO

CREATE OR ALTER PROCEDURE engineering.sp_assign_to_cluster
    @part_3d_id UNIQUEIDENTIFIER,
    @cluster_id UNIQUEIDENTIFIER,
    @similarity_score DECIMAL(5,3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT INTO engineering.cluster_membership
            (part_3d_parameters_id, cluster_id, similarity_score)
        VALUES (@part_3d_id, @cluster_id, @similarity_score);

        UPDATE engineering.geometric_clusters
        SET member_count = member_count + 1
        WHERE id = @cluster_id;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json)
        VALUES ('engineering', 'sp_assign_to_cluster', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(),
                CONCAT(N'{"part_3d_id":"', CAST(@part_3d_id AS NVARCHAR(36)), N'","cluster_id":"', CAST(@cluster_id AS NVARCHAR(36)), N'"}'));
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE nexus.sp_inbox_archive_expired
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DECLARE @count INT;
        UPDATE nexus.inbox
        SET status='expired', is_active=0
        WHERE expires_at IS NOT NULL
          AND expires_at < SYSDATETIME()
          AND status NOT IN ('expired', 'dismissed', 'actioned');
        SET @count = @@ROWCOUNT;
        IF @count > 0 PRINT CAST(@count AS VARCHAR) + ' items archivados.';
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('nexus', 'sp_inbox_archive_expired', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='engineering' AND procedure_name='sp_assign_to_cluster')
    OR (schema_name='nexus' AND procedure_name='sp_inbox_archive_expired')
  );

DECLARE @objs TABLE (sch SYSNAME, pn SYSNAME);
INSERT INTO @objs VALUES
 ('engineering','sp_assign_to_cluster'),
 ('nexus','sp_inbox_archive_expired');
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

PRINT 'V344 batch 2 SPs OK.';
DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
