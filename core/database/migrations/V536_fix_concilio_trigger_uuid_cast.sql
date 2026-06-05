-- ============================================================================
-- V536 — Fix bug previo TR_migration_history_concilio_enqueue
-- ============================================================================
-- Bug detectado al aplicar V535: el trigger intenta INSERT en
-- ai.concilio_review_requests.requested_by (uniqueidentifier) con
-- i.applied_by (nvarchar) → "Error de conversión".
--
-- Causa raíz: V523 creó el trigger sin TRY_CAST. V525/V526 hicieron "fix
-- concilio trigger fk" y "fix concilio status check" pero NO arreglaron este
-- conversion bug porque nunca se disparó (sqlcmd no inserta en
-- migration_history).
--
-- Fix: ALTER trigger con TRY_CAST(applied_by AS uniqueidentifier) — devuelve
-- NULL si no es UUID válido (que es lo correcto: applied_by suele ser
-- 'DOMINIO\username', no GUID).
--
-- Mantiene SET XACT_ABORT ON añadido por V533.
-- Solo Aditivo: ALTER trigger (modifica, no DROP).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

ALTER TRIGGER dbo.TR_migration_history_concilio_enqueue
ON dbo.migration_history
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    INSERT INTO ai.concilio_review_requests
        (id, migration_version, migration_path, sql_content, requested_by, status, requested_at)
    SELECT
        NEWID(),
        i.version,
        i.script_name,
        N'(SQL no capturado — registrar manual)',
        TRY_CAST(i.applied_by AS uniqueidentifier),
        'queued',
        SYSUTCDATETIME()
    FROM inserted i;
END;
GO

PRINT '✅ V536 APLICADA — TR_migration_history_concilio_enqueue fix conversión uniqueidentifier';
GO
