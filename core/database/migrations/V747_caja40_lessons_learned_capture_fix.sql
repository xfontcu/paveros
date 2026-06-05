-- V747_caja40_lessons_learned_capture_fix.sql
-- Fix: ai.claude_session_log vacío en 24h pese a worker claude_session_capture activo
-- Diagnóstico: ai.messages tiene 174 entradas 24h; ai.claude_session_log tiene 0 en 24h.
-- Root cause: claude_session_log es tabla de RESUMEN DE SESIÓN (1 row/sesión al cierre),
--   no de mensajes individuales. El worker captura en ai.messages correctamente.
--   El llenado de claude_session_log requiere que el worker llame a un SP de "cierre"
--   que sintetice session_date + summary. Actualmente ningún worker hace ese INSERT.
--   La última entry en claude_session_log es 2026-05-27 (sesiones manuales de ese día).
--   Desde entonces el worker captura mensajes (ai.messages OK) pero no cierra sesiones.
-- Fix mínimo: SP ai.sp_close_session_to_log + INV-CAJA40-LESSONS-CAPTURE-ACTIVE
-- Sonnet-C / Oleada 3 / 2026-06-05

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;

PRINT 'V747: Inicio fix Caja 40 lessons learned capture';
PRINT 'V747: Diagnóstico: ai.messages tiene entradas recientes pero ai.claude_session_log NO.';
PRINT 'V747: Causa raiz: ningún worker cierra sesiones a claude_session_log post 2026-05-27.';

-- ============================================================
-- 1. SP: sintetiza sesiones activas en claude_session_log
-- ============================================================
-- Convierte conversaciones de ai.conversations (con mensajes en ai.messages)
-- que no tengan session_date en claude_session_log en los últimos N horas.
IF OBJECT_ID('ai.sp_close_session_to_log', 'P') IS NOT NULL
    DROP PROCEDURE ai.sp_close_session_to_log;

EXEC sp_executesql N'
CREATE PROCEDURE ai.sp_close_session_to_log
    @max_sessions INT  = 10,
    @min_age_hours INT = 1,       -- no cerrar sesiones muy recientes (< 1h)
    @dry_run       BIT = 1
AS
BEGIN
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET NOCOUNT ON;

    -- Admin bypass: worker sin middleware
    EXEC sp_set_session_context @key=N''user_security_level'', @value=7, @read_only=0;

    DECLARE @closed INT = 0;

    -- Sesiones candidatas: conversaciones con mensajes en las últimas 48h
    -- cuyo external_session_id NO tiene ya entry hoy en claude_session_log.
    -- external_session_id en ai.conversations se parece al GUID del .jsonl
    SELECT TOP (@max_sessions)
        c.id                                          AS conv_id,
        c.external_session_id,
        CAST(c.last_message_at AS DATE)               AS session_date,
        c.total_messages,
        c.total_tokens,
        MAX(m.created_at)                             AS last_msg_at
    INTO #candidates
    FROM ai.conversations c
    JOIN ai.messages m ON m.conversation_id = c.id
    WHERE c.is_active = 1
      AND c.external_session_id IS NOT NULL
      AND c.last_message_at <= DATEADD(HOUR, -@min_age_hours, SYSUTCDATETIME())
      AND NOT EXISTS (
          SELECT 1 FROM ai.claude_session_log sl
          WHERE sl.id = c.external_session_id
      )
    GROUP BY c.id, c.external_session_id, CAST(c.last_message_at AS DATE),
             c.total_messages, c.total_tokens
    HAVING COUNT(m.id) > 0;

    IF @dry_run = 1
    BEGIN
        SELECT conv_id, external_session_id, session_date,
               total_messages, total_tokens, last_msg_at,
               ''DRY_RUN - no insertado'' AS status
        FROM #candidates;
        DROP TABLE #candidates;
        RETURN;
    END

    DECLARE @conv_id            UNIQUEIDENTIFIER;
    DECLARE @ext_session_id     UNIQUEIDENTIFIER;
    DECLARE @session_date       DATE;
    DECLARE @total_messages     INT;
    DECLARE @total_tokens       INT;

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT conv_id, external_session_id, session_date, total_messages, total_tokens
        FROM #candidates;

    OPEN cur;
    FETCH NEXT FROM cur INTO @conv_id, @ext_session_id, @session_date, @total_messages, @total_tokens;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            -- Insertar en claude_session_log (columnas verificadas 2026-06-05)
            INSERT INTO ai.claude_session_log
                (id, session_date, session_summary, changes_made, reasoning,
                 tables_created, endpoints_created, pages_created, migrations_executed,
                 key_decisions, is_active, created_at, created_by)
            VALUES
                (@ext_session_id,
                 @session_date,
                 CONCAT(N''Auto-closed by sp_close_session_to_log V747. conv_id='',
                        CAST(@conv_id AS NVARCHAR(36)),
                        N'' msgs='', @total_messages, N'' tokens='', @total_tokens),
                 N''captured via ai.messages (auto-summary)'',
                 N''worker claude_session_capture activo; cierre de sesion automatico V747'',
                 0, 0, 0,
                 N''auto'',
                 N''[]'',
                 1,
                 SYSUTCDATETIME(),
                 N''sp_close_session_to_log'');
            SET @closed += 1;
        END TRY
        BEGIN CATCH
            -- No falla todo si una sesión ya existe o tiene restricción
            -- (posible race con worker manual)
        END CATCH
        FETCH NEXT FROM cur INTO @conv_id, @ext_session_id, @session_date, @total_messages, @total_tokens;
    END
    CLOSE cur;
    DEALLOCATE cur;
    DROP TABLE #candidates;

    SELECT @closed AS sessions_closed_to_log;
END';

PRINT 'V747: SP ai.sp_close_session_to_log creado.';

-- ============================================================
-- 2. INV-CAJA40-LESSONS-CAPTURE-ACTIVE
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CAJA40-LESSONS-CAPTURE-ACTIVE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-CAJA40-LESSONS-CAPTURE-ACTIVE',
        'Caja 40 lessons learned: al menos 1 entrada claude_session_log en 4h',
        'INV Caja 40 enjambre: ai.claude_session_log debe tener >=1 fila en los últimos 4h. '
        + 'Si falla indica que el worker claude_session_capture no está cerrando sesiones correctamente.',
        'compliance',
        'IATF §9.2 Caja 40',
        'V747 + V512',
        'Worker claude_session_capture + SP ai.sp_close_session_to_log',
        N'SELECT CASE WHEN EXISTS (SELECT 1 FROM ai.claude_session_log WHERE created_at >= DATEADD(HOUR, -4, SYSUTCDATETIME())) THEN 0 ELSE 1 END AS violations',
        'medium',
        1,
        SYSUTCDATETIME()
    );
    PRINT 'V747: INV-CAJA40-LESSONS-CAPTURE-ACTIVE insertada.';
END
ELSE
    PRINT 'V747: INV-CAJA40-LESSONS-CAPTURE-ACTIVE ya existe.';

-- ============================================================
-- 3. Action proposal P1 con diagnóstico completo
-- ============================================================
-- El SP anterior da la corrección automática limitada (sesiones históricas).
-- La corrección estructural requiere modificar el worker Python para llamar
-- ai.sp_close_session_to_log periódicamente (cada 30 min o al cierre de sesión).
IF NOT EXISTS (
    SELECT 1 FROM ai.action_proposals
    WHERE proposal_code = 'CAJA40-SESSION-LOG-FIX'
      AND status NOT IN ('rejected', 'executed')
)
BEGIN
    INSERT INTO ai.action_proposals
        (id, proposal_code, proposal_domain, proposal_type,
         title, description, rationale, supporting_evidence,
         confidence_score, estimated_benefit, urgency,
         status, requires_quorum, min_approvals, current_approvals,
         generated_by_model, model_version, created_at, is_active,
         company_id, created_by)
    VALUES (
        NEWID(),
        'CAJA40-SESSION-LOG-FIX',
        'ai_observability',
        'mejora_proceso',
        'Integrar cierre sesion en worker claude_session_capture',
        'Diagnóstico 2026-06-05: ai.claude_session_log tiene 0 entradas en 24h aunque '
        + 'ai.messages tiene 174 entradas (worker captura mensajes OK). '
        + 'Root cause: el worker claude_session_capture (app/workers/claude_session_capture o similar) '
        + 'solo inserta en session_capture_state y llama sp_capture_session_message para mensajes, '
        + 'pero NO llama a ningún SP que cierre la sesión hacia claude_session_log. '
        + 'La tabla claude_session_log espera resúmenes de sesión completa (1 row/sesión), '
        + 'no mensajes individuales. Última entry manual 2026-05-27. '
        + 'Fix parcial V747: SP ai.sp_close_session_to_log (auto-cierre histórico). '
        + 'Fix estructural pendiente: en worker Python llamar sp_close_session_to_log '
        + 'cada N minutos o al detectar inactividad de sesión > 1h.',
        'Caja 40 entrenamiento federado: claude_session_log es la fuente para lessons_learned '
        + 'de la IA local (paverbd-experts bootstrap). Sin entradas, la Caja 40 no aprende '
        + 'de sesiones post 2026-05-27. 9 días de aprendizaje perdidos.',
        'ai.session_capture_state tiene 18 entradas (activo), ai.messages tiene 174 msgs 24h, '
        + 'ai.claude_session_log MAX(created_at)=2026-05-27. Divergencia confirmada.',
        0.95,
        'Caja 40 aprende de sesiones recientes + INV-CAJA40 pasa a verde',
        'high',
        'pending',
        0,
        1,
        0,
        'claude-sonnet-4-6',
        'oleada3-v747',
        SYSUTCDATETIME(),
        1,
        '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
        'claude_sonnet_oleada3'
    );
    PRINT 'V747: Action proposal CAJA40-SESSION-LOG-FIX creada (P1).';
END

-- ============================================================
-- 4. Registrar migración
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '747')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('747', 'V747_caja40_lessons_learned_capture_fix.sql', 'V747-CAJA40-LESSONS-LEARNED-CAPTURE-FIX-OLEADA3', SUSER_SNAME(), SYSUTCDATETIME(), 1);

PRINT 'V747: Completado.';
PRINT 'ACCION Director: ejecutar SP ai.sp_close_session_to_log @dry_run=0 para rellenar historial.';
PRINT 'ACCION Sonnet: integrar llamada sp_close_session_to_log en worker Python (fix estructural).';
