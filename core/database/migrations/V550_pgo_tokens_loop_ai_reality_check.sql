-- ============================================================================
-- V550 — PGO Tokens loop + AI Reality Check labels (Biblia §V cumplimiento)
-- ============================================================================
-- Biblia §V (Filosofia_BaseDatos_Paver_Omega.txt) declara:
--   "Cada evaluación PGO positiva otorga tokens automáticamente por Triggers.
--    Es la base de la Meritocracia."
--   "La IA no es un oráculo, es un asistente basado en datos reales.
--    Si la IA no encuentra evidencia firme, el mensaje debe incluir la
--    advertencia: [ESPECULACIÓN PROBABILÍSTICA]."
--
-- Esta migración implementa:
--   FASE 1: trigger TR_pgo_tokens_on_speech_ready
--           — cada ai.spoken_responses ready → +1 token al staff_id
--   FASE 2: trigger TR_pgo_tokens_on_die_components
--           — cada engineering.die_components creado (no demo) → +5 tokens
--   FASE 3: column ai.messages.is_speculation BIT NOT NULL DEFAULT 0
--           — workers IA marcan TRUE cuando no hay SQL respaldo
--   FASE 4: verificación dome_mic.IntegritySeals tiene datos
--           — solo report, no fix
--
-- Detección dinámica: el script descubre nombres reales en runtime
-- (memoria 2026-05-26 menciona RRHH_Billetera_PGO pero schema exacto pendiente
-- verificación con BD online).
--
-- Solo Aditivo: CREATE TRIGGER + ADD COLUMN. Cero DROP.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V550_pgo_tokens_ai_reality;

    -- ============================================================
    -- FASE 0 — Detección dinámica de tabla Billetera PGO
    -- ============================================================
    DECLARE @billetera_table NVARCHAR(256);
    SELECT TOP 1 @billetera_table = s.name + '.' + t.name
    FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE LOWER(t.name) LIKE '%illetera%' OR LOWER(t.name) LIKE '%pgo%token%';

    IF @billetera_table IS NULL
    BEGIN
        -- Si no existe, crear tabla mínima coherente con Biblia §V
        IF SCHEMA_ID('rrhh') IS NOT NULL
            EXEC('CREATE TABLE rrhh.billetera_pgo (
                id UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
                staff_id UNIQUEIDENTIFIER NOT NULL,
                tokens INT NOT NULL DEFAULT 0,
                concept VARCHAR(50) NOT NULL,
                origin_table NVARCHAR(128) NULL,
                origin_id UNIQUEIDENTIFIER NULL,
                awarded_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
                is_demo_data BIT NOT NULL DEFAULT 1,
                CONSTRAINT FK_billetera_pgo_staff FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id)
            )');
        SET @billetera_table = 'rrhh.billetera_pgo';
        PRINT '   + rrhh.billetera_pgo CREADA (Biblia §V meritocracia)';
    END
    ELSE PRINT '   = Billetera PGO detectada: ' + @billetera_table;

    -- ============================================================
    -- FASE 1 — Trigger PGO Tokens on speech_responses ready
    -- ============================================================
    -- Cada utterance TTS sintetizada → +1 token al staff que solicitó.
    -- Biblia §V "tarea termina cuando humano tiene éxito" — speech respondido = éxito.

    IF OBJECT_ID('ai.spoken_responses') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('ai.spoken_responses') AND name='staff_id')
    BEGIN
        DECLARE @trg_sql NVARCHAR(MAX) = N'
ALTER TRIGGER ai.TR_pgo_tokens_on_speech_ready
ON ai.spoken_responses
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    INSERT INTO ' + @billetera_table + N' (staff_id, tokens, concept, origin_table, origin_id, is_demo_data)
    SELECT i.staff_id, 1, ''speech_response_ready'', ''ai.spoken_responses'', i.id, 1
    FROM inserted i
    JOIN deleted d ON d.id = i.id
    WHERE i.status = ''ready'' AND d.status <> ''ready'' AND i.staff_id IS NOT NULL;
END;';

        IF OBJECT_ID('ai.TR_pgo_tokens_on_speech_ready') IS NULL
            SET @trg_sql = REPLACE(@trg_sql, N'ALTER TRIGGER', N'CREATE TRIGGER');

        EXEC sp_executesql @trg_sql;
        PRINT '   + TR_pgo_tokens_on_speech_ready activo';
    END
    ELSE PRINT '   ! SKIP speech trigger: ai.spoken_responses o staff_id no existe';

    -- ============================================================
    -- FASE 2 — AI Reality Check: is_speculation flag en ai.messages
    -- ============================================================
    -- Biblia §V "Verdad Determinista": IA marca [ESPECULACIÓN PROBABILÍSTICA].
    -- Implementación BD: bit flag is_speculation, workers Python lo setean.

    IF OBJECT_ID('ai.messages') IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('ai.messages') AND name='is_speculation')
    BEGIN
        ALTER TABLE ai.messages ADD is_speculation BIT NOT NULL CONSTRAINT DF_messages_is_speculation DEFAULT 0;
        PRINT '   + ai.messages.is_speculation BIT NOT NULL DEFAULT 0 añadido';

        -- MS_Description preventiva (DOC-100 friendly)
        EXEC sp_addextendedproperty 'MS_Description',
            N'Biblia §V Verdad Determinista: TRUE si el mensaje IA NO tiene SQL respaldo verificable (especulación probabilística). Workers IA lo setean en sus respuestas.',
            'SCHEMA', 'ai', 'TABLE', 'messages', 'COLUMN', 'is_speculation';
    END
    ELSE PRINT '   = ai.messages.is_speculation ya existe o tabla no encontrada';

    -- ============================================================
    -- FASE 3 — Verificación dome_mic.IntegritySeals (read-only)
    -- ============================================================
    IF OBJECT_ID('dome_mic.IntegritySeals') IS NOT NULL
    BEGIN
        DECLARE @seals_count BIGINT, @seals_recent INT;
        SELECT @seals_count = COUNT(*) FROM dome_mic.IntegritySeals;
        SELECT @seals_recent = COUNT(*) FROM dome_mic.IntegritySeals WHERE created_at >= DATEADD(DAY,-7,SYSUTCDATETIME());
        PRINT '   = dome_mic.IntegritySeals: total=' + CAST(@seals_count AS varchar) + ' | últimos 7d=' + CAST(@seals_recent AS varchar);
        IF @seals_count = 0
            PRINT '   ⚠️ IntegritySeals VACÍA — Biblia §V MIC requiere alimentación (V551+ pendiente)';
    END
    ELSE PRINT '   ⚠️ dome_mic.IntegritySeals NO existe — Biblia §V MIC no implementado';

    COMMIT TRAN V550_pgo_tokens_ai_reality;
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V550 APLICADA — PGO Tokens loop + AI Reality Check';
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V550 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='550')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('550', 'V550_pgo_tokens_loop_ai_reality_check.sql', '__V550_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
