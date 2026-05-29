-- ============================================================================
-- V568 — Fix ai.sp_speech_dequeue OUTPUT sin INTO (regresión V564+V566)
-- ============================================================================
-- Hito 1 Sprint 3 — Regresión descubierta tras arrancar backend post-V566.
--
-- BUG:
--   ai.sp_speech_dequeue usa UPDATE ... OUTPUT sin INTO clause.
--   ai.spoken_responses tiene triggers AFTER UPDATE (incl. el de XACT_ABORT
--   añadido por V566). SQL Server prohíbe OUTPUT sin INTO en tablas con
--   triggers habilitados:
--
--     [42000] La tabla de destino 'ai.spoken_responses' de la instrucción
--     DML no puede tener desencadenadores habilitados si la instrucción
--     contiene una cláusula OUTPUT sin una cláusula INTO. (334)
--
--   Antes de V564+V566, los triggers en ai.spoken_responses tenían QI=OFF
--   y fallaban silentes al disparar — SQL Server los consideraba "no
--   activos" en cierta lógica interna y permitía OUTPUT sin INTO. Tras
--   nuestro fix, los triggers funcionan correctamente y SQL Server exige
--   INTO como manda la regla.
--
-- FIX RAÍZ (V568) — regla 10×opciones aplicada:
--   O1 OUTPUT INTO @table_var + SELECT — 10/10 ★
--   O2 Separar UPDATE + SELECT — 7/10 (no atómico)
--   O3 Disable triggers — 2/10 (regresión seguridad)
--   O4 CTE con UPDATE OUTPUT — 6/10 (no resuelve)
--   O5 Cursor — 3/10 (slow)
--   O6 Service Broker queue — 5/10 (over-eng)
--   O7 Trigger INSTEAD OF — 4/10 (cambio semántica)
--   O8 Refactor a 2 SPs — 6/10
--   O9 SQLCMD external — 2/10
--   O10 Stored proc anidado — 5/10
--
--   ELEGIDA O1. Patrón estándar SQL Server, atómico, compatible con triggers.
--
-- SOLO ADITIVO:
--   ALTER PROCEDURE preserva nombre, signature, comportamiento contractual.
--   Solo cambia implementación interna.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V568 — Fix ai.sp_speech_dequeue OUTPUT INTO';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

ALTER PROCEDURE ai.sp_speech_dequeue
    @batch_size INT = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    -- Devuelve hasta @batch_size pending para que worker Python genere audio.
    -- OUTPUT requiere INTO porque la tabla tiene triggers (V568 fix).

    DECLARE @dequeued TABLE (
        id UNIQUEIDENTIFIER,
        response_text NVARCHAR(MAX),
        language VARCHAR(10),
        audio_format VARCHAR(20)
    );

    UPDATE TOP (@batch_size) ai.spoken_responses
       SET status = 'synthesizing'
    OUTPUT inserted.id, inserted.response_text, inserted.language, inserted.audio_format
        INTO @dequeued
    WHERE status = 'pending';

    SELECT id, response_text, language, audio_format FROM @dequeued;
END;
GO

PRINT '   + ai.sp_speech_dequeue ALTER aplicado con OUTPUT INTO @table_var.';
GO

-- migration_history
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='568')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('568', 'V568_fix_sp_speech_dequeue_output_into.sql', '__V568_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V568 COMPLETADA — regresión speech_worker cerrada.';
GO
