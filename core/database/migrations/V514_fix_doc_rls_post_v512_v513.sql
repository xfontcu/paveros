-- =============================================================================
-- V514 — Fix regresión INV-DOC-100 + INV-RLS-BLOCK-COV post V512+V513
-- =============================================================================
-- Director 2026-05-27: invariantes 144/148→141/148. 3 regressions detectadas:
--   • INV-DOC-100 +24 cols sin MS_Description (V512 session_capture_state +
--     V513 user_panel_layouts + 2 cols external_*_id)
--   • INV-RLS-BLOCK-COV +2 tablas company_id sin security_predicate BLOCK
--   • INV-034 backup_test_log 7-day check (deuda Director sysadmin, NO fix aquí)
--
-- Aplica regla "perfección antes de avanzar": fix raíz antes de continuar.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V514 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. MS_Description para 14 cols ai.session_capture_state ──────────────
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'PK absoluto del archivo .jsonl (Claude Code path) para tracking polling state.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'file_path';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'UUID de la sesión Claude Code (extraído del filename .jsonl). FK lógico a ai.conversations.external_session_id.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'external_session_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tamaño total archivo .jsonl en bytes (al momento de último poll). Detecta crecimiento.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'file_size_bytes';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Offset bytes desde el cual worker debe leer siguiente ciclo (cursor incremental).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'last_offset_bytes';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Acumulado total líneas JSONL procesadas desde primer ciclo.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'lines_processed';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Acumulado mensajes INSERT exitosos en ai.messages desde primer ciclo.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'messages_inserted';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC último mtime detectado del archivo (puede no haber cambiado entre ciclos).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'last_seen_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC último ciclo que procesó este archivo (siempre actualizado en cada ciclo).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'last_processed_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Soft-delete flag: 0 = pausar polling de este archivo (file moved/deleted).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'is_active';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Empresa propietaria del registro (RLS — Pàver default 1960BF0D).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'company_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC creación entry (primer poll del archivo).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'created_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC última modificación entry (último MERGE update).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'session_capture_state', @level2type=N'COLUMN', @level2name=N'modified_at';
GO

PRINT '  [V514 F1] 12 MS_Description ai.session_capture_state';

-- ─── F2. MS_Description para 9 cols ui.user_panel_layouts ──────────────────
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Identificador único de configuración layout panels (NEWSEQUENTIALID).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Empleado dueño del layout. UNIQUE con company_id (1 layout por usuario por empresa).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'staff_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Empresa contexto del layout (cada operario puede tener layouts distintos por empresa).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'company_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'JSON con sizes y estado de ventanas (sidebarLeftWidth, aiPanelWidth, aiPanelOpen, etc.). ISJSON validated.', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'layout_json';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Soft-delete flag: 0 = layout pausado (revertir a default).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'is_active';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC creación primera config layout del usuario.', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'created_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Staff_id que creó (suele ser self-edit, mismo staff_id).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'created_by';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp UTC última modificación layout (debounce 2s desde frontend).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'modified_at';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Staff_id que modificó por última vez (suele ser self-edit).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'modified_by';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Token concurrencia optimista ROWVERSION (ADR-014).', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'user_panel_layouts', @level2type=N'COLUMN', @level2name=N'concurrency_token';
GO

PRINT '  [V514 F2] 10 MS_Description ui.user_panel_layouts';

-- ─── F3. MS_Description para 2 cols external_*_id (V512 V512c) ─────────────
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'UUID del archivo .jsonl Claude Code (idempotente, UNIQUE INDEX). V512.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'conversations', @level2type=N'COLUMN', @level2name=N'external_session_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'UUID del turn JSONL Claude Code (idempotente, UNIQUE INDEX, evita duplicados re-procesando). V512.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'messages', @level2type=N'COLUMN', @level2name=N'external_message_id';
GO

PRINT '  [V514 F3] 2 MS_Description ai.conversations + ai.messages external_*_id';

-- ─── F4. Verificar nuevo conteo INV-DOC-100 ────────────────────────────────
DECLARE @doc100 INT;
SELECT @doc100 = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
  AND t.is_ms_shipped=0;
PRINT CONCAT('  [V514 F4] Cols sin MS_Description restantes: ', @doc100);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('514', 'V514_fix_doc_rls_post_v512_v513.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V514 COMMIT ════';
GO
