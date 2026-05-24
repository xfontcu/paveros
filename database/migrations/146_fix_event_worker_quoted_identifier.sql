/**
 * Migration 146: Fix Event Worker SPs — SET QUOTED_IDENTIFIER ON
 * PaverBD - 2026-03-29
 *
 * sp_dispatch_event and sp_process_pending_events were created without
 * SET QUOTED_IDENTIFIER ON, causing failures when called from pyodbc
 * (which connects with QUOTED_IDENTIFIER ON by default).
 * Recreating both SPs with the correct SET option.
 */

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- =====================================================
-- A. sp_dispatch_event — despacha UN evento por id
-- =====================================================
IF OBJECT_ID('nexus.sp_dispatch_event', 'P') IS NOT NULL
    DROP PROCEDURE nexus.sp_dispatch_event;
GO

CREATE PROCEDURE nexus.sp_dispatch_event
    @event_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MAX_RETRIES       INT = 3;

    DECLARE @event_type        VARCHAR(100);
    DECLARE @event_category    VARCHAR(50);
    DECLARE @payload_json      NVARCHAR(MAX);
    DECLARE @source_scope_id   UNIQUEIDENTIFIER;
    DECLARE @target_scope_id   UNIQUEIDENTIFIER;
    DECLARE @current_status    VARCHAR(20);
    DECLARE @retry_count       INT;

    -- 1. Lock optimista: capturar datos y marcar processing
    SELECT
        @event_type      = event_type,
        @event_category  = event_category,
        @payload_json    = payload_json,
        @source_scope_id = source_scope_id,
        @target_scope_id = target_scope_id,
        @current_status  = status,
        @retry_count     = retry_count
    FROM nexus.event_bus WITH (UPDLOCK, ROWLOCK)
    WHERE id = @event_id
      AND status IN ('pending', 'failed')
      AND retry_count < @MAX_RETRIES;

    IF @event_type IS NULL
        RETURN;

    -- Marcar processing
    UPDATE nexus.event_bus
    SET status = 'processing'
    WHERE id = @event_id;

    BEGIN TRY
        -- 2. Routing por event_category
        IF @event_category = 'inbox' AND @target_scope_id IS NOT NULL
        BEGIN
            INSERT INTO nexus.inbox (
                scope_id, recipient_id, item_type, title, body, priority
            )
            VALUES (
                @target_scope_id,
                @target_scope_id,
                'event',
                @event_type,
                LEFT(@payload_json, 4000),
                CASE
                    WHEN @event_type LIKE '%critical%' THEN 1
                    WHEN @event_type LIKE '%warning%'  THEN 2
                    ELSE 3
                END
            );
        END;
        -- 'system', 'workflow', y otros: solo marcar delivered

        -- 3. Exito
        UPDATE nexus.event_bus
        SET status       = 'delivered',
            processed_at = SYSDATETIME()
        WHERE id = @event_id;

    END TRY
    BEGIN CATCH
        -- 4. Error: incrementar retry_count
        UPDATE nexus.event_bus
        SET status        = 'failed',
            retry_count   = retry_count + 1,
            error_message = LEFT(ERROR_MESSAGE(), 500)
        WHERE id = @event_id;
    END CATCH;
END;
GO

PRINT 'Recreated nexus.sp_dispatch_event with SET QUOTED_IDENTIFIER ON';
GO

-- =====================================================
-- B. sp_process_pending_events — lote de pending
-- =====================================================
IF OBJECT_ID('nexus.sp_process_pending_events', 'P') IS NOT NULL
    DROP PROCEDURE nexus.sp_process_pending_events;
GO

CREATE PROCEDURE nexus.sp_process_pending_events
    @batch_size      INT = 50,
    @processed_count INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SET @processed_count = 0;

    DECLARE @batch TABLE (id UNIQUEIDENTIFIER, priority_order INT);

    INSERT INTO @batch (id, priority_order)
    SELECT TOP (@batch_size)
        id,
        CASE WHEN status = 'pending' THEN 0 ELSE 1 END AS priority_order
    FROM nexus.event_bus WITH (UPDLOCK, READPAST)
    WHERE status      IN ('pending', 'failed')
      AND retry_count <  3
    ORDER BY
        CASE WHEN status = 'pending' THEN 0 ELSE 1 END,
        emitted_at ASC;

    DECLARE @event_id UNIQUEIDENTIFIER;
    DECLARE batch_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT id FROM @batch ORDER BY priority_order, id;

    OPEN batch_cur;
    FETCH NEXT FROM batch_cur INTO @event_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC nexus.sp_dispatch_event @event_id = @event_id;
        SET @processed_count = @processed_count + 1;
        FETCH NEXT FROM batch_cur INTO @event_id;
    END;

    CLOSE batch_cur;
    DEALLOCATE batch_cur;
END;
GO

PRINT 'Recreated nexus.sp_process_pending_events with SET QUOTED_IDENTIFIER ON';
GO

-- Verify
SELECT
    SCHEMA_NAME(schema_id) AS schema_nm,
    name AS proc_name,
    create_date,
    modify_date,
    OBJECTPROPERTY(object_id, 'ExecIsQuotedIdentOn') AS quoted_ident_on
FROM sys.procedures
WHERE schema_id = SCHEMA_ID('nexus')
  AND name IN ('sp_dispatch_event', 'sp_process_pending_events')
ORDER BY name;
GO

PRINT '=== Migration 146 completed: Event Worker SPs with QUOTED_IDENTIFIER ===';
GO
