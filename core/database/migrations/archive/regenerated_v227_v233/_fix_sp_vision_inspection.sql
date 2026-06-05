SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE quality.sp_ingest_vision_inspection
    @inspection_code    NVARCHAR(50),
    @session_id         UNIQUEIDENTIFIER = NULL,
    @machine_id         UNIQUEIDENTIFIER = NULL,
    @die_id             UNIQUEIDENTIFIER = NULL,
    @ai_model           NVARCHAR(100),
    @ai_confidence_pct  DECIMAL(5,2)     = NULL,
    @defects_found_json NVARCHAR(MAX)    = NULL,
    @defect_count       INT              = 0,
    @decision           NVARCHAR(20),
    @company_id         UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO quality.vision_inspections
        (id, inspection_code, related_session_id, machine_id, related_die_id,
         ai_model, ai_confidence_pct, defects_found_json, defect_count,
         decision, company_id)
    VALUES
        (@id, @inspection_code, @session_id, @machine_id, @die_id,
         @ai_model, @ai_confidence_pct, @defects_found_json, @defect_count,
         @decision, @company_id);

    IF @decision = 'failed' AND @machine_id IS NOT NULL
    BEGIN
        DECLARE @msg NVARCHAR(500) = CONCAT(N'Vision IA: ', CAST(@defect_count AS NVARCHAR(10)), N' defectos detectados (', @inspection_code, N')');
        DECLARE @dept_id UNIQUEIDENTIFIER = (SELECT department_id FROM master.machines WHERE id = @machine_id);
        INSERT INTO visual_management.andon_events
            (machine_id, company_id, event_category, urgency, message, related_session_id, department_id)
        VALUES
            (@machine_id, @company_id, 'quality_issue', 'high', @msg, @session_id, @dept_id);
    END

    SELECT @id AS inspection_id;
END;
GO

PRINT 'sp_ingest_vision_inspection recreado';
GO
