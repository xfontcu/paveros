-- V349: Refactor 2 SPs

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V349: Refactor 2 SPs ===';
GO

CREATE OR ALTER PROCEDURE dome_core.sp_purge_journal
    @max_entries INT = 100000
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DECLARE @current_count BIGINT;
        SELECT @current_count = COUNT(*) FROM dome_core.survival_journal;

        IF @current_count > @max_entries
        BEGIN
            DECLARE @to_delete BIGINT = @current_count - @max_entries;
            ;WITH cte AS (
                SELECT TOP (@to_delete) id
                FROM dome_core.survival_journal
                WHERE sync_status = 'synced'
                ORDER BY id ASC
            )
            DELETE FROM cte;

            INSERT INTO dome_core.cupula_audit_log (action_type, action_detail, performed_by)
            VALUES ('JOURNAL_PURGE', 'Purgados ' + CAST(@to_delete AS VARCHAR) + ' entradas', 'SYSTEM');
        END
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dome_core', 'sp_purge_journal', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE engineering.sp_create_cluster
    @cluster_name VARCHAR(100),
    @centroid_length_mm DECIMAL(12,3),
    @centroid_width_mm DECIMAL(12,3),
    @centroid_height_mm DECIMAL(12,3),
    @centroid_volume_mm3 DECIMAL(18,2),
    @cluster_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO engineering.geometric_clusters
            (cluster_name, centroid_bbox_length_mm, centroid_bbox_width_mm,
             centroid_bbox_height_mm, centroid_volume_mm3)
        VALUES (@cluster_name, @centroid_length_mm, @centroid_width_mm,
                @centroid_height_mm, @centroid_volume_mm3);

        SELECT TOP 1 @cluster_id = id FROM engineering.geometric_clusters
        WHERE cluster_name = @cluster_name AND is_active = 1
        ORDER BY created_at DESC;
    END TRY
    BEGIN CATCH
        SET @cluster_id = NULL;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('engineering', 'sp_create_cluster', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='dome_core' AND procedure_name='sp_purge_journal')
    OR (schema_name='engineering' AND procedure_name='sp_create_cluster')
  );

DECLARE @objs TABLE (sch SYSNAME, pn SYSNAME);
INSERT INTO @objs VALUES ('dome_core','sp_purge_journal'), ('engineering','sp_create_cluster');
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

PRINT 'V349 OK.';
DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
