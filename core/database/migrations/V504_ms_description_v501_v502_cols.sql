-- =============================================================================
-- V504 — MS_Description para 28 cols nuevas V501/V502 (regresión INV-DOC-100)
-- =============================================================================
-- Director 2026-05-27: regresión INV-DOC-100 0→28 tras V501 (ai.spoken_responses
-- 15 cols) + V502 (audit.dbcc_checkdb_log 13 cols) sin documentación.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V504 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── ai.spoken_responses (15 cols) ──────────────────────────────────────────
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Identificador primario único del utterance.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Texto entrada que generó la utterance (prompt al modelo).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'prompt';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Modelo IA usado: claude_opus_4_7_interim, paverbd-experts:7b, qwen2.5:72b...', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'model_used';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Idioma TTS: es-ES (default), es-MX, ca-ES, en-US, pt-PT, en-GB.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'language';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Formato audio generado por Piper TTS: wav (default), mp3, ogg.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'audio_format';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Duración audio sintetizado en milisegundos (para UI player progress bar).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'duration_ms';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Estado workflow: pending|synthesizing|ready|spoken|error|cancelled.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'status';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tipo contexto que originó la utterance (component/alert/report/etc.) para training corpus.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'context_type';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Origen disparador: manual|alert|report|assistant|disparador|low_stock|oee_drop|quality_ncr.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'triggered_by';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Empleado que solicitó/recibió la utterance (FK box00_adn.staff).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'staff_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Empresa propietaria del registro (RLS empresa-scoped, FK box00_adn.companies).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'company_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC creación del registro (INSERT vía ai.sp_speak).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'created_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC cuando el frontend reprodujo el audio (status spoken).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'spoken_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Mensaje error si TTS o servir audio falla (status error).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'error_message';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Token concurrencia optimista (ROWVERSION auto-managed) — ADR-014.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'concurrency_token';

-- ─── audit.dbcc_checkdb_log (13 cols) ──────────────────────────────────────
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Identificador secuencial ejecución DBCC CHECKDB.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC inicio ejecución CHECKDB.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'run_started_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC fin ejecución (NULL mientras running).', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'run_finished_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Modo CHECKDB: FULL|PHYSICAL_ONLY|DATA_PURITY|EXTENDED_LOGICAL.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'run_mode';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Resultado: success|error|running|aborted.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'result_status';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Conteo errores físicos detectados (0 = BD íntegra).', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'errors_count';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'1 = CHECKDB requiere REPAIR_ALLOW_DATA_LOSS o restore desde backup.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'repair_required';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Duración ejecución en segundos (COMPUTED PERSISTED desde started/finished).', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'duration_seconds';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Output completo CHECKDB (mensajes informativos + errores). NULL en éxito sin output.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'full_output';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Quién disparó: sql_agent|manual|emergency|sysadmin_*.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'triggered_by';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tamaño BD en MB al momento de la ejecución (proxy duración esperada).', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'db_size_mb';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC creación registro audit.', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'created_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Login Windows que ejecutó (SUSER_SNAME default).', @level0type=N'SCHEMA', @level0name=N'audit', @level1type=N'TABLE', @level1name=N'dbcc_checkdb_log', @level2type=N'COLUMN', @level2name=N'created_by';
GO

PRINT '  [V504] 28 MS_Description añadidas (15 ai.spoken_responses + 13 audit.dbcc_checkdb_log)';

-- Post-flight
DECLARE @post INT;
SELECT @post = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
  AND t.is_ms_shipped=0;
PRINT CONCAT('  [V504 POST] Cols sin MS_Description restantes: ', @post);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('504', 'V504_ms_description_v501_v502_cols.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V504 COMMIT ════';
GO
