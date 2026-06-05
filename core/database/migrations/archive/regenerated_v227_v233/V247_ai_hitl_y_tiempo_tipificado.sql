-- ============================================================================
-- MIGRATION V247: IA HITL (Human-In-The-Loop) + Tipificacion de Tiempo
-- Date: 2026-05-10
-- Purpose:
--   ERS Nexus 4.0 §2.C: IA propone, humano valida/edita/veta
--   ERS Nexus 4.0 §2.A: Cada segundo de presencia tipificado
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V247: IA HITL + Tipificacion Tiempo';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Schema ai
-- ============================================================================

IF SCHEMA_ID('ai') IS NULL
    EXEC('CREATE SCHEMA ai AUTHORIZATION dbo');
PRINT '  [OK] Schema ai verificado.';
GO

-- ============================================================================
-- BLOQUE 2: ai.suggestions — propuestas de IA pendientes de validacion
-- ============================================================================

IF OBJECT_ID('ai.suggestions', 'U') IS NULL
BEGIN
    CREATE TABLE ai.suggestions (
        id                     UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_ai_id DEFAULT NEWSEQUENTIALID(),
        suggestion_type        NVARCHAR(40)     NOT NULL,
        target_entity_type     NVARCHAR(50)     NOT NULL,
        target_entity_id       UNIQUEIDENTIFIER NULL,
        ai_model               NVARCHAR(100)    NOT NULL,
        ai_confidence_pct      DECIMAL(5,2)     NULL,
        proposal_payload_json  NVARCHAR(MAX)    NOT NULL,
        rationale_text         NVARCHAR(MAX)    NULL,
        company_id             UNIQUEIDENTIFIER NOT NULL,
        department_id          UNIQUEIDENTIFIER NULL,
        status                 NVARCHAR(20)     NOT NULL CONSTRAINT DF_ai_status DEFAULT 'pending',
        created_at             DATETIME2        NOT NULL CONSTRAINT DF_ai_at DEFAULT SYSUTCDATETIME(),
        expires_at             DATETIME2        NULL,
        applied_at             DATETIME2        NULL,
        CONSTRAINT PK_ai_suggestions PRIMARY KEY (id),
        CONSTRAINT FK_ai_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_ai_dept FOREIGN KEY (department_id) REFERENCES master.departments(id),
        CONSTRAINT CK_ai_type CHECK (suggestion_type IN
            ('purchase_order','sales_quote','production_plan','maintenance_priority',
             'staff_assignment','inventory_reorder','quality_action','other')),
        CONSTRAINT CK_ai_status CHECK (status IN ('pending','approved','rejected','edited','applied','expired')),
        CONSTRAINT CK_ai_confidence CHECK (ai_confidence_pct IS NULL OR (ai_confidence_pct BETWEEN 0 AND 100))
    );
    CREATE INDEX IX_ai_pending ON ai.suggestions(company_id, suggestion_type) WHERE status = 'pending';
    PRINT '  [OK] ai.suggestions creada.';
END
ELSE PRINT '  [SKIP] ai.suggestions ya existe.';
GO

-- ============================================================================
-- BLOQUE 3: ai.suggestion_reviews — auditoria de validaciones humanas
-- ============================================================================

IF OBJECT_ID('ai.suggestion_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE ai.suggestion_reviews (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_air_id DEFAULT NEWSEQUENTIALID(),
        suggestion_id       UNIQUEIDENTIFIER NOT NULL,
        reviewer_id         UNIQUEIDENTIFIER NOT NULL,
        action              NVARCHAR(20)     NOT NULL,
        reason              NVARCHAR(1000)   NULL,
        edited_payload_json NVARCHAR(MAX)    NULL,
        reviewed_at         DATETIME2        NOT NULL CONSTRAINT DF_air_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_ai_reviews PRIMARY KEY (id),
        CONSTRAINT FK_air_suggestion FOREIGN KEY (suggestion_id) REFERENCES ai.suggestions(id),
        CONSTRAINT FK_air_reviewer FOREIGN KEY (reviewer_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_air_action CHECK (action IN ('approved','rejected','edited','escalated'))
    );
    CREATE INDEX IX_air_suggestion ON ai.suggestion_reviews(suggestion_id);
    PRINT '  [OK] ai.suggestion_reviews creada.';
END
ELSE PRINT '  [SKIP] ai.suggestion_reviews ya existe.';
GO

-- ============================================================================
-- BLOQUE 4: SP ai.sp_create_suggestion (IA invoca esto)
-- ============================================================================

CREATE OR ALTER PROCEDURE ai.sp_create_suggestion
    @suggestion_type    NVARCHAR(40),
    @target_entity_type NVARCHAR(50),
    @target_entity_id   UNIQUEIDENTIFIER = NULL,
    @ai_model           NVARCHAR(100),
    @ai_confidence_pct  DECIMAL(5,2)    = NULL,
    @proposal_json      NVARCHAR(MAX),
    @rationale          NVARCHAR(MAX)   = NULL,
    @company_id         UNIQUEIDENTIFIER,
    @department_id      UNIQUEIDENTIFIER = NULL,
    @ttl_hours          INT             = 24
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @new_id UNIQUEIDENTIFIER = NEWID();

    INSERT INTO ai.suggestions
        (id, suggestion_type, target_entity_type, target_entity_id,
         ai_model, ai_confidence_pct, proposal_payload_json, rationale_text,
         company_id, department_id, expires_at)
    VALUES
        (@new_id, @suggestion_type, @target_entity_type, @target_entity_id,
         @ai_model, @ai_confidence_pct, @proposal_json, @rationale,
         @company_id, @department_id, DATEADD(HOUR, @ttl_hours, SYSUTCDATETIME()));

    SELECT @new_id AS suggestion_id;
END;
GO

PRINT '  [OK] sp_create_suggestion creado.';
GO

-- ============================================================================
-- BLOQUE 5: SP ai.sp_review_suggestion (humano valida/edita/veta)
-- ============================================================================

CREATE OR ALTER PROCEDURE ai.sp_review_suggestion
    @suggestion_id      UNIQUEIDENTIFIER,
    @reviewer_id        UNIQUEIDENTIFIER,
    @action             NVARCHAR(20),
    @reason             NVARCHAR(1000) = NULL,
    @edited_payload     NVARCHAR(MAX)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @company_id UNIQUEIDENTIFIER;
    SELECT @company_id = company_id FROM ai.suggestions WHERE id = @suggestion_id;
    IF @company_id IS NULL
    BEGIN
        DECLARE @msg_no NVARCHAR(200) = N'suggestion_id no existe';
        RAISERROR(@msg_no, 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    INSERT INTO ai.suggestion_reviews
        (suggestion_id, reviewer_id, action, reason, edited_payload_json)
    VALUES
        (@suggestion_id, @reviewer_id, @action, @reason, @edited_payload);

    -- Actualizar status de la sugerencia
    DECLARE @new_status NVARCHAR(20) =
        CASE @action
            WHEN 'approved' THEN 'approved'
            WHEN 'rejected' THEN 'rejected'
            WHEN 'edited'   THEN 'edited'
            WHEN 'escalated' THEN 'pending'  -- sigue pendiente para nivel superior
        END;

    UPDATE ai.suggestions SET status = @new_status WHERE id = @suggestion_id;

    -- Audit en notario HITL
    INSERT INTO security.notary_validations
        (level_scope, scope_id, entity_type, entity_id, validation_type,
         validation_result, validated_by, validation_method,
         evidence_payload, company_id)
    VALUES
        ('company', @company_id, 'ai.suggestions', @suggestion_id,
         'AI_HITL_REVIEW',
         CASE WHEN @action IN ('approved','edited') THEN 'passed' ELSE 'failed' END,
         @reviewer_id, 'manual',
         CONCAT(N'{"action":"', @action, N'","reason":"', LEFT(ISNULL(@reason, N''), 200), N'"}'),
         @company_id);

    COMMIT TRANSACTION;

    SELECT @suggestion_id AS suggestion_id, @action AS action_applied;
END;
GO

PRINT '  [OK] sp_review_suggestion creado.';
GO

-- ============================================================================
-- BLOQUE 6: ALTER OMS para tipificacion de tiempo (V248)
-- ============================================================================

BEGIN TRY
    IF COL_LENGTH('production.operator_machine_sessions','time_segments_json') IS NULL
        ALTER TABLE production.operator_machine_sessions
            ADD time_segments_json NVARCHAR(MAX) NULL
                CONSTRAINT CK_oms_time_seg_json CHECK (time_segments_json IS NULL OR ISJSON(time_segments_json) = 1);

    IF COL_LENGTH('production.operator_machine_sessions','primary_time_category') IS NULL
        ALTER TABLE production.operator_machine_sessions
            ADD primary_time_category NVARCHAR(20) NULL
                CONSTRAINT CK_oms_time_cat CHECK (primary_time_category IS NULL OR primary_time_category IN
                    ('production','setup','maintenance','five_s','pause','training','other'));
    PRINT '  [OK] Columnas time_segments_json + primary_time_category anadidas a OMS.';
END TRY
BEGIN CATCH
    PRINT '  [WARN] OMS ALTER fallo: ' + ERROR_MESSAGE();
END CATCH
GO

-- ============================================================================
-- BLOQUE 7: production.session_time_segments — registro detallado de tipificacion
-- ============================================================================

IF OBJECT_ID('production.session_time_segments', 'U') IS NULL
BEGIN
    CREATE TABLE production.session_time_segments (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_sts_id DEFAULT NEWSEQUENTIALID(),
        session_id          UNIQUEIDENTIFIER NOT NULL,
        segment_started_at  DATETIME2        NOT NULL,
        segment_ended_at    DATETIME2        NULL,
        time_category       NVARCHAR(20)     NOT NULL,
        notes               NVARCHAR(500)    NULL,
        created_at          DATETIME2        NOT NULL CONSTRAINT DF_sts_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_session_time_segments PRIMARY KEY (id),
        CONSTRAINT FK_sts_session FOREIGN KEY (session_id) REFERENCES production.operator_machine_sessions(id),
        CONSTRAINT CK_sts_category CHECK (time_category IN
            ('production','setup','maintenance','five_s','pause','training','other')),
        CONSTRAINT CK_sts_dates CHECK (segment_ended_at IS NULL OR segment_ended_at >= segment_started_at)
    );
    CREATE INDEX IX_sts_session ON production.session_time_segments(session_id, segment_started_at);
    PRINT '  [OK] production.session_time_segments creada.';
END
ELSE PRINT '  [SKIP] session_time_segments ya existe.';
GO

-- ============================================================================
-- BLOQUE 8: SP production.sp_kiosk_change_time_category
-- Operario cambia categoria de tiempo (cierra segmento anterior, abre nuevo)
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_change_time_category
    @session_id     UNIQUEIDENTIFIER,
    @operator_id    UNIQUEIDENTIFIER,
    @new_category   NVARCHAR(20),
    @notes          NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @owner UNIQUEIDENTIFIER;
    SELECT @owner = operator_id FROM production.operator_machine_sessions WHERE id = @session_id AND ended_at IS NULL;
    IF @owner IS NULL OR @owner <> @operator_id
    BEGIN
        DECLARE @msg NVARCHAR(200) = N'session_id no abierta o no es tuya';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    -- Cerrar segmento abierto si existe
    UPDATE production.session_time_segments
    SET segment_ended_at = SYSUTCDATETIME()
    WHERE session_id = @session_id AND segment_ended_at IS NULL;

    -- Abrir nuevo segmento
    INSERT INTO production.session_time_segments
        (session_id, segment_started_at, time_category, notes)
    VALUES
        (@session_id, SYSUTCDATETIME(), @new_category, @notes);

    -- Actualizar primary_time_category de la sesion
    UPDATE production.operator_machine_sessions
    SET primary_time_category = @new_category
    WHERE id = @session_id;

    COMMIT TRANSACTION;

    SELECT @session_id AS session_id, @new_category AS active_category;
END;
GO

PRINT '  [OK] sp_kiosk_change_time_category creado.';
GO

-- ============================================================================
-- BLOQUE 9: Vista v_session_time_breakdown_by_category
-- ============================================================================

CREATE OR ALTER VIEW production.v_time_breakdown_by_category
AS
SELECT
    sts.session_id,
    op.first_name + N' ' + op.last_name AS operario,
    m.asset_code AS maquina,
    sts.time_category,
    SUM(DATEDIFF(SECOND, sts.segment_started_at, ISNULL(sts.segment_ended_at, SYSUTCDATETIME()))) AS total_segundos,
    COUNT(*) AS num_segmentos
FROM production.session_time_segments sts
INNER JOIN production.operator_machine_sessions s ON s.id = sts.session_id
INNER JOIN box00_adn.staff op ON op.id = s.operator_id
INNER JOIN master.machines m ON m.id = s.machine_id
GROUP BY sts.session_id, op.first_name, op.last_name, m.asset_code, sts.time_category;
GO

PRINT '  [OK] v_time_breakdown_by_category creada.';
GO

PRINT '============================================================================';
PRINT 'V247 COMPLETADA — IA HITL + Tipificacion Tiempo';
PRINT '  IA HITL: ai.suggestions, ai.suggestion_reviews + 2 SPs';
PRINT '  Tiempo:  session_time_segments (5+ categorias) + sp_change_time_category';
PRINT '  Cumple ERS Nexus 4.0 §2.A + §2.C.';
PRINT '============================================================================';
GO
