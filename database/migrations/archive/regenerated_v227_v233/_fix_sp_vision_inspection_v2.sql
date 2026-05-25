SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
GO

-- Adaptado al esquema real de quality.vision_inspections (preexistente, distinto de V248)
CREATE OR ALTER PROCEDURE quality.sp_ingest_vision_inspection
    @inspection_code    NVARCHAR(50)     = NULL,
    @session_id         UNIQUEIDENTIFIER = NULL,
    @machine_id         UNIQUEIDENTIFIER = NULL,
    @die_id             UNIQUEIDENTIFIER = NULL,
    @ai_model           NVARCHAR(100)    = NULL,
    @ai_confidence_pct  DECIMAL(5,2)     = NULL,
    @defects_found_json NVARCHAR(MAX)    = NULL,
    @defect_count       INT              = 0,
    @decision           NVARCHAR(20)     = NULL,
    @company_id         UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @id UNIQUEIDENTIFIER = NEWID();

    -- Map al esquema real existente
    INSERT INTO quality.vision_inspections
        (id, die_id, work_order_id, image_path, model_used, confidence_pct,
         defects_found, defect_details, verdict, inspection_type,
         inspected_at, company_id, created_at, is_active)
    VALUES
        (@id, @die_id, @session_id, NULL, @ai_model, @ai_confidence_pct,
         @defect_count, @defects_found_json, @decision, 'vision_ai',
         SYSUTCDATETIME(), @company_id, SYSUTCDATETIME(), 1);

    IF @decision = 'failed' AND @machine_id IS NOT NULL
    BEGIN
        DECLARE @msg NVARCHAR(500) = CONCAT(N'Vision IA: ', CAST(@defect_count AS NVARCHAR(10)), N' defectos detectados');
        DECLARE @dept_id UNIQUEIDENTIFIER = (SELECT department_id FROM master.machines WHERE id = @machine_id);
        INSERT INTO visual_management.andon_events
            (machine_id, company_id, event_category, urgency, message, related_session_id, department_id)
        VALUES
            (@machine_id, @company_id, 'quality_issue', 'high', @msg, @session_id, @dept_id);
    END

    SELECT @id AS inspection_id;
END;
GO

PRINT 'sp_ingest_vision_inspection adaptado al esquema real';
GO
