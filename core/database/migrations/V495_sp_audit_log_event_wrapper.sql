-- =============================================================================
-- V495 — sp_audit_log_event wrapper (middleware → canónica dbo.audit_ledger)
-- =============================================================================
-- Director 2026-05-26: middleware audit.py:146 escribe a maintenance.audit_ledger
-- (deprecada por V430). 31 inserts dome_core.ai_interactions + 9 más = 40 drift.
-- V495 crea SP wrapper que acepta contract legacy (table_name, record_id, action,
-- performed_by, performed_at, ip_address, session_context, new_values) y mapea
-- a las cols de dbo.audit_ledger (operation, user_name, operation_date, etc.).
-- Backend cambia 1 línea: INSERT → EXEC sp_audit_log_event.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V495 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

IF OBJECT_ID('dbo.sp_audit_log_event') IS NOT NULL
    DROP PROCEDURE dbo.sp_audit_log_event;
GO

CREATE PROCEDURE dbo.sp_audit_log_event
    @company_id       UNIQUEIDENTIFIER,
    @table_name       NVARCHAR(255),   -- e.g. 'dome_core.ai_interactions' o 'visi'
    @record_id        NVARCHAR(100)   = NULL,
    @action           NVARCHAR(50),    -- INSERT|UPDATE|DELETE|SELECT|OP
    @new_values       NVARCHAR(MAX)   = NULL,
    @performed_by     NVARCHAR(255)   = NULL,
    @ip_address       NVARCHAR(45)    = NULL,
    @session_context  NVARCHAR(500)   = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;

    -- Split table_name → schema_name + table_name si trae punto
    DECLARE @schema_split NVARCHAR(128), @table_split NVARCHAR(128);
    IF CHARINDEX('.', @table_name) > 0
    BEGIN
        SET @schema_split = LEFT(@table_name, CHARINDEX('.', @table_name) - 1);
        SET @table_split  = SUBSTRING(@table_name, CHARINDEX('.', @table_name) + 1, 255);
    END
    ELSE
    BEGIN
        SET @schema_split = N'unknown';
        SET @table_split  = @table_name;
    END

    -- Convert record_id text → UUID si parseable, si no NEWID()
    DECLARE @record_uuid UNIQUEIDENTIFIER = ISNULL(TRY_CAST(@record_id AS UNIQUEIDENTIFIER), NEWID());

    -- INSERT dbo.audit_ledger (trigger tr_audit_ledger_hash_chain calcula hashes)
    INSERT INTO dbo.audit_ledger
        (table_name, schema_name, operation, user_name, operation_date,
         new_values, company_id, record_id,
         created_at, created_by, modified_at, modified_by)
    VALUES
        (@table_split, @schema_split, @action,
         ISNULL(@performed_by, SUSER_SNAME()), SYSUTCDATETIME(),
         @new_values, @company_id, @record_uuid,
         SYSUTCDATETIME(), ISNULL(@performed_by, SUSER_SNAME()),
         SYSUTCDATETIME(), ISNULL(@performed_by, SUSER_SNAME()));
END;
GO

PRINT '  [V495] sp_audit_log_event creado (wrapper → dbo.audit_ledger canónica)';

-- Verificar
IF OBJECT_ID('dbo.sp_audit_log_event') IS NULL THROW 50495, 'V495: SP no creado', 1;

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('495', 'V495_sp_audit_log_event_wrapper.sql', 'DCB326D37CD6095A0C73DF66541D8A3D48C8F1356B0C0BF73B36D93E83DE19BA', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V495 COMMIT ════';
GO
