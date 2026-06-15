-- ============================================================
-- GAP1: CEREBRO DE 3 OPCIONES — DESGASTE CRITICO DE TROQUEL
-- PaverOS · PaverBD_STAGING
-- Autor: Sonnet (SQL/SSMS) — PaverOS Engineering Team
-- Fecha: 2026-06-14
-- Dependencias: ai.action_proposals, engineering.dies,
--               ai.proposal_approvals, dome_core.decision_pipelines,
--               dome_sentry.object_registry, box00_adn.staff
-- Estrategia: ADITIVO · IDEMPOTENTE · REVERSIBLE
-- ============================================================
--
-- RESUMEN HALLAZGOS READ-ONLY
-- ----------------------------
-- CK_proposal_type valores permitidos:
--   'coste' | 'logistica' | 'seguridad' | 'calidad' |
--   'optimizacion_oee' | 'mejora_proceso' | 'mantenimiento_preventivo'
--   → usamos 'mantenimiento_preventivo' para las 3 opciones.
--
-- action_proposals.status (CK):
--   'pending' | 'under_review' | 'approved' | 'rejected' |
--   'executed' | 'expired' | 'cancelled'
--
-- proposal_approvals.decision (CK):
--   'approve' | 'reject' | 'defer' | 'escalate'
--
-- proposal_number: IDENTITY — NUNCA insertar explícito.
-- proposal_code:   UNIQUE NOT NULL VARCHAR(30) — usar NEWID() truncado.
-- approved_by FK → box00_adn.staff(id)  (uniqueidentifier)
-- created_by:      nvarchar(256) — texto libre (sin FK)
-- approver_id FK → box00_adn.staff(id)  (uniqueidentifier)
--
-- engineering.dies: SYSTEM_VERSIONED_TEMPORAL_TABLE
--   → ALTER TABLE con columnas NULLABLE OK.
--   → ROLLBACK (DROP cols) requiere SET SYSTEM_VERSIONING=OFF/ON.
--
-- ai.action_proposals: NON_TEMPORAL.
--
-- Rol "Coordinador Matricería": NO EXISTE en dome_iam.roles.
--   Rol más próximo: ROL27 'Matricero Ajuste' (security_level=2).
--   Control de segregación documentado como PENDIENTE en sp_validate_wear_option.
--
-- CK_action_target_entity_type valores: 'production'|'quality'|
--   'maintenance'|'process'|'order'|'product'|'die'|'machine'
--   → target_entity_type = 'die' es VÁLIDO.
--
-- dome_sentry: trigger DDL tr_dome_sentry_auto_register activo.
--   Cada CREATE FUNCTION/PROCEDURE auto-registra en dome_sentry.object_registry.
--   ROLLBACK: el DROP de func/SPs debe limpiar dome_sentry.object_registry.
--
-- Staff de prueba (tests conductuales):
--   id='4F5D3F6E-1582-4E10-BFD0-31EA9749EF07' (francesc.mas@paver.es)
--   id='591EAC43-0490-436A-BA73-3214116739F1' (david.lopez@paver.es)
-- Die de prueba activo: id='D90788BA-6789-4DFB-8131-553555C9AD99' (M-2041)
--   company_id='1960BF0D-541E-F111-BD92-3CE9F7C1ABEB' (Pàver)
-- ============================================================

SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- ============================================================
-- BLOQUE 0 — GUARDA DE ENTORNO
-- ============================================================
PRINT '=== GAP1 CEREBRO 3 OPCIONES — INICIO ' + CONVERT(VARCHAR,SYSDATETIME(),120) + ' ===';
PRINT 'Base de datos: ' + DB_NAME();
IF DB_NAME() <> 'PaverBD_STAGING'
BEGIN
    RAISERROR('ERROR: Este script debe ejecutarse en PaverBD_STAGING. Abortando.',16,1);
    RETURN;
END
GO

-- ============================================================
-- BLOQUE 1 — ALTER ai.action_proposals (4 columnas opcionales)
-- Idempotente: IF NOT EXISTS sys.columns
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '--- BLOQUE 1: ALTER ai.action_proposals ---';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('ai.action_proposals')
      AND name = 'proposal_group_id'
)
BEGIN
    ALTER TABLE ai.action_proposals
        ADD proposal_group_id UNIQUEIDENTIFIER NULL;
    PRINT '  + ai.action_proposals: columna proposal_group_id AÑADIDA';
END
ELSE
    PRINT '  ~ ai.action_proposals: columna proposal_group_id YA EXISTE (skip)';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('ai.action_proposals')
      AND name = 'option_number'
)
BEGIN
    ALTER TABLE ai.action_proposals
        ADD option_number TINYINT NULL;
    PRINT '  + ai.action_proposals: columna option_number AÑADIDA';
END
ELSE
    PRINT '  ~ ai.action_proposals: columna option_number YA EXISTE (skip)';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('ai.action_proposals')
      AND name = 'option_type'
)
BEGIN
    ALTER TABLE ai.action_proposals
        ADD option_type VARCHAR(40) NULL;
    PRINT '  + ai.action_proposals: columna option_type AÑADIDA';
END
ELSE
    PRINT '  ~ ai.action_proposals: columna option_type YA EXISTE (skip)';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('ai.action_proposals')
      AND name = 'option_cost_eur'
)
BEGIN
    ALTER TABLE ai.action_proposals
        ADD option_cost_eur DECIMAL(12,2) NULL;
    PRINT '  + ai.action_proposals: columna option_cost_eur AÑADIDA';
END
ELSE
    PRINT '  ~ ai.action_proposals: columna option_cost_eur YA EXISTE (skip)';
GO

-- ============================================================
-- BLOQUE 2 — ALTER engineering.dies (2 columnas opcionales)
-- dies es SYSTEM_VERSIONED → ADD NULL columns = OK sin SYSTEM_VERSIONING OFF.
-- ROLLBACK (DROP): requiere SET SYSTEM_VERSIONING=OFF, DROP, SET ON.
-- Plantilla rollback documentada al final del script.
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '--- BLOQUE 2: ALTER engineering.dies ---';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.dies')
      AND name = 'pending_wear_decision_id'
)
BEGIN
    ALTER TABLE engineering.dies
        ADD pending_wear_decision_id UNIQUEIDENTIFIER NULL;
    PRINT '  + engineering.dies: columna pending_wear_decision_id AÑADIDA';
END
ELSE
    PRINT '  ~ engineering.dies: columna pending_wear_decision_id YA EXISTE (skip)';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.dies')
      AND name = 'press_blocked_reason'
)
BEGIN
    ALTER TABLE engineering.dies
        ADD press_blocked_reason NVARCHAR(200) NULL;
    PRINT '  + engineering.dies: columna press_blocked_reason AÑADIDA';
END
ELSE
    PRINT '  ~ engineering.dies: columna press_blocked_reason YA EXISTE (skip)';
GO

-- ============================================================
-- BLOQUE 3 — ÍNDICES (patrón IF NOT EXISTS en sys.indexes)
-- "CREATE INDEX IF NOT EXISTS" no existe en SQL Server — usar patrón correcto.
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '--- BLOQUE 3: ÍNDICES ---';
GO

-- Índice en ai.action_proposals(proposal_group_id)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('ai.action_proposals')
      AND name = 'IX_action_proposals_proposal_group_id'
)
BEGIN
    CREATE INDEX IX_action_proposals_proposal_group_id
        ON ai.action_proposals (proposal_group_id)
        WHERE proposal_group_id IS NOT NULL;
    PRINT '  + IX_action_proposals_proposal_group_id CREADO';
END
ELSE
    PRINT '  ~ IX_action_proposals_proposal_group_id YA EXISTE (skip)';
GO

-- Índice en engineering.dies(pending_wear_decision_id)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.dies')
      AND name = 'IX_dies_pending_wear_decision_id'
)
BEGIN
    CREATE INDEX IX_dies_pending_wear_decision_id
        ON engineering.dies (pending_wear_decision_id)
        WHERE pending_wear_decision_id IS NOT NULL;
    PRINT '  + IX_dies_pending_wear_decision_id CREADO';
END
ELSE
    PRINT '  ~ IX_dies_pending_wear_decision_id YA EXISTE (skip)';
GO

-- ============================================================
-- BLOQUE 4 — FUNCIÓN engineering.fn_die_press_gate
-- [H1 RED-TEAM APLICADO 2026-06-14]
-- FAIL-CLOSED AUTORITATIVO SOBRE PUNTERO:
--   El gate es autoritativo sobre engineering.dies.pending_wear_decision_id,
--   NO sobre el status de las propuestas en ai.action_proposals.
--
--   LÓGICA:
--     RETURN 0 (DENEGAR) si el die NO existe o is_active <> 1.
--     RETURN 0 (DENEGAR) si pending_wear_decision_id IS NOT NULL,
--              SIEMPRE — sin importar si las propuestas expiraron/cancelaron.
--              Solo sp_validate_wear_option puede limpiar el puntero.
--     RETURN 1 (AUTORIZAR) ÚNICAMENTE tras confirmar positivamente:
--              die existe + is_active=1 + pending_wear_decision_id IS NULL.
--
--   ELIMINADO: EXISTS sobre ai.action_proposals.status (era causa del fail-open).
--   El puntero es la fuente de verdad; mientras no sea NULL el die NUNCA se autoriza.
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '--- BLOQUE 4: FUNCIÓN engineering.fn_die_press_gate ---';
GO

CREATE OR ALTER FUNCTION engineering.fn_die_press_gate
(
    @die_id UNIQUEIDENTIFIER
)
RETURNS BIT
AS
BEGIN
    -- FAIL-CLOSED EXPLÍCITO:
    -- Devuelve 0 (DENEGADO) por defecto.
    -- AUTORIZA solo tras 3 confirmaciones positivas encadenadas.

    -- Paso 1: El die debe existir y estar activo.
    --         Cualquier duda (NULL, inactivo, inexistente) → DENEGAR.
    IF NOT EXISTS (
        SELECT 1
        FROM engineering.dies
        WHERE id = @die_id
          AND is_active = 1
    )
        RETURN 0;  -- Die no encontrado o inactivo → DENEGAR

    -- Paso 2: El puntero pending_wear_decision_id es autoritativo.
    --         Si IS NOT NULL → DENEGAR SIEMPRE, sin consultar ai.action_proposals.
    --         El estado de las propuestas (expired, cancelled, etc.) es IRRELEVANTE.
    --         Solo sp_validate_wear_option limpia el puntero tras resolver.
    --         Este es el bloqueo anti-fail-open: puntero sucio = gate cerrado.
    IF EXISTS (
        SELECT 1
        FROM engineering.dies
        WHERE id = @die_id
          AND is_active = 1
          AND pending_wear_decision_id IS NOT NULL
    )
        RETURN 0;  -- Puntero de decisión pendiente presente → DENEGAR (puntero autoritativo)

    -- Paso 3: Confirmación positiva explícita: die existe, activo, puntero NULL.
    --         Solo llegamos aquí tras pasar los dos filtros anteriores.
    IF EXISTS (
        SELECT 1
        FROM engineering.dies
        WHERE id = @die_id
          AND is_active = 1
          AND pending_wear_decision_id IS NULL
    )
        RETURN 1;  -- AUTORIZADO (confirmación triple positiva)

    -- Defensa de profundidad: cualquier otro caso → DENEGAR
    RETURN 0;
END;
GO

PRINT '  + engineering.fn_die_press_gate CREADA/ACTUALIZADA (H1: FAIL-CLOSED autoritativo sobre puntero)';
GO

-- ============================================================
-- BLOQUE 5 — SP engineering.sp_register_wear_decision_group
-- Inserta las 3 opciones en ai.action_proposals con el mismo
-- proposal_group_id, bloquea el die en la MISMA transacción.
-- CORRECCIONES aplicadas:
--   - proposal_number: IDENTITY → NO insertado
--   - proposal_code: NEWID() truncado (sin colisión, sin MAX+1)
--   - proposal_type: 'mantenimiento_preventivo' (valor CK válido)
--   - estimated_saving_eur: NO usado para coste → option_cost_eur
--   - confidence_score: validado 0-100
--   - created_by: nvarchar (texto libre, no FK)
--   - approved_by: NO se inserta en propuestas (es post-aprobación)
--   - FK @staff_id_creator validado contra box00_adn.staff
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '--- BLOQUE 5: SP engineering.sp_register_wear_decision_group ---';
GO

CREATE OR ALTER PROCEDURE engineering.sp_register_wear_decision_group
    -- Die afectado
    @die_id                 UNIQUEIDENTIFIER,
    -- Quien registra (debe existir en box00_adn.staff)
    @staff_id_creator       UNIQUEIDENTIFIER,
    -- Contexto / descripción del evento de desgaste
    @wear_event_description NVARCHAR(500),
    -- OPCIÓN 1: PREDICTIVO_PREVENTIVO
    @op1_title              NVARCHAR(200),
    @op1_rationale          NVARCHAR(2000),
    @op1_cost_eur           DECIMAL(12,2),
    @op1_confidence         DECIMAL(5,2),   -- 0-100
    @op1_urgency            VARCHAR(20) = 'high',
    -- OPCIÓN 2: AFILADO_AVANZADO
    @op2_title              NVARCHAR(200),
    @op2_rationale          NVARCHAR(2000),
    @op2_cost_eur           DECIMAL(12,2),
    @op2_confidence         DECIMAL(5,2),   -- 0-100
    @op2_urgency            VARCHAR(20) = 'high',
    -- OPCIÓN 3: RIESGO_CONTROLADO
    @op3_title              NVARCHAR(200),
    @op3_rationale          NVARCHAR(2000),
    @op3_cost_eur           DECIMAL(12,2),
    @op3_confidence         DECIMAL(5,2),   -- 0-100
    @op3_urgency            VARCHAR(20) = 'normal',
    -- Salida: el group_id generado
    @proposal_group_id      UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;  -- Rollback automático ante cualquier error

    -- ---- VALIDACIONES PRE-TRANSACCIÓN ----

    -- 1. Die debe existir y estar activo
    IF NOT EXISTS (
        SELECT 1 FROM engineering.dies
        WHERE id = @die_id AND is_active = 1
    )
    BEGIN
        RAISERROR('sp_register_wear_decision_group: die_id no encontrado o inactivo.',16,1);
        RETURN;
    END

    -- 2. No debe haber ya una decisión pendiente para este die
    IF EXISTS (
        SELECT 1 FROM engineering.dies
        WHERE id = @die_id AND pending_wear_decision_id IS NOT NULL
    )
    BEGIN
        RAISERROR('sp_register_wear_decision_group: el die ya tiene una decisión de desgaste pendiente. Resuelva la existente antes de registrar otra.',16,1);
        RETURN;
    END

    -- 3. Creator debe existir en box00_adn.staff
    IF NOT EXISTS (
        SELECT 1 FROM box00_adn.staff
        WHERE id = @staff_id_creator AND is_active = 1
    )
    BEGIN
        RAISERROR('sp_register_wear_decision_group: @staff_id_creator no encontrado en box00_adn.staff o inactivo.',16,1);
        RETURN;
    END

    -- 4. Validar confidence_score 0-100 para las 3 opciones
    IF @op1_confidence < 0 OR @op1_confidence > 100
        OR @op2_confidence < 0 OR @op2_confidence > 100
        OR @op3_confidence < 0 OR @op3_confidence > 100
    BEGIN
        RAISERROR('sp_register_wear_decision_group: confidence_score debe estar entre 0 y 100.',16,1);
        RETURN;
    END

    -- 5. Validar urgency valores permitidos (CK real: 'low'|'normal'|'high'|'urgent')
    IF @op1_urgency NOT IN ('low','normal','high','urgent')
        OR @op2_urgency NOT IN ('low','normal','high','urgent')
        OR @op3_urgency NOT IN ('low','normal','high','urgent')
    BEGIN
        RAISERROR('sp_register_wear_decision_group: urgency debe ser low|normal|high|urgent.',16,1);
        RETURN;
    END

    -- 6. Validar costes no negativos
    IF @op1_cost_eur < 0 OR @op2_cost_eur < 0 OR @op3_cost_eur < 0
    BEGIN
        RAISERROR('sp_register_wear_decision_group: option_cost_eur no puede ser negativo.',16,1);
        RETURN;
    END

    -- ---- VARIABLES LOCALES ----
    DECLARE @group_id        UNIQUEIDENTIFIER = NEWID();
    DECLARE @company_id      UNIQUEIDENTIFIER;
    DECLARE @creator_email   NVARCHAR(256);
    DECLARE @die_number      VARCHAR(20);
    DECLARE @blocked_reason  NVARCHAR(200);
    -- proposal_code: 'WD-' + 10 chars de NEWID() hex → único, sin colisión
    DECLARE @code_base       VARCHAR(30);

    -- Obtener company_id del die y número de die para contexto
    SELECT @company_id  = company_id,
           @die_number  = die_number
    FROM engineering.dies
    WHERE id = @die_id;

    -- Obtener email del creator para created_by (nvarchar libre)
    SELECT @creator_email = ISNULL(email, CAST(@staff_id_creator AS NVARCHAR(256)))
    FROM box00_adn.staff
    WHERE id = @staff_id_creator;

    SET @blocked_reason = N'Decisión de desgaste crítico pendiente. Group: '
                          + CAST(@group_id AS NVARCHAR(50));

    -- Exponer output
    SET @proposal_group_id = @group_id;

    -- ---- TRANSACCIÓN PRINCIPAL ----
    BEGIN TRY
        BEGIN TRANSACTION;

        -- ---- OPCIÓN 1: PREDICTIVO_PREVENTIVO ----
        SET @code_base = 'WD-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)),'-',''),10);
        INSERT INTO ai.action_proposals
        (
            id, proposal_code,
            -- proposal_number: IDENTITY, no se inserta
            proposal_domain, proposal_type,
            title, description, rationale,
            confidence_score,
            estimated_risk,
            target_entity_type, target_entity_id,
            urgency, status,
            requires_quorum, min_approvals,
            generated_by_model,
            created_at, modified_at,
            is_active, company_id,
            created_by,
            -- Columnas nuevas GAP1
            proposal_group_id, option_number, option_type, option_cost_eur
        )
        VALUES
        (
            NEWID(), @code_base,
            'tooling', 'mantenimiento_preventivo',
            @op1_title,
            @wear_event_description,
            @op1_rationale,
            @op1_confidence,
            'medium',
            'die', @die_id,
            @op1_urgency, 'pending',
            0, 1,
            'paverbd-gap1:wear-decision-engine',
            SYSDATETIME(), SYSDATETIME(),
            1, @company_id,
            @creator_email,
            @group_id, 1, 'PREDICTIVO_PREVENTIVO', @op1_cost_eur
        );

        -- ---- OPCIÓN 2: AFILADO_AVANZADO ----
        SET @code_base = 'WD-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)),'-',''),10);
        INSERT INTO ai.action_proposals
        (
            id, proposal_code,
            proposal_domain, proposal_type,
            title, description, rationale,
            confidence_score,
            estimated_risk,
            target_entity_type, target_entity_id,
            urgency, status,
            requires_quorum, min_approvals,
            generated_by_model,
            created_at, modified_at,
            is_active, company_id,
            created_by,
            proposal_group_id, option_number, option_type, option_cost_eur
        )
        VALUES
        (
            NEWID(), @code_base,
            'tooling', 'mantenimiento_preventivo',
            @op2_title,
            @wear_event_description,
            @op2_rationale,
            @op2_confidence,
            'medium',
            'die', @die_id,
            @op2_urgency, 'pending',
            0, 1,
            'paverbd-gap1:wear-decision-engine',
            SYSDATETIME(), SYSDATETIME(),
            1, @company_id,
            @creator_email,
            @group_id, 2, 'AFILADO_AVANZADO', @op2_cost_eur
        );

        -- ---- OPCIÓN 3: RIESGO_CONTROLADO ----
        SET @code_base = 'WD-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)),'-',''),10);
        INSERT INTO ai.action_proposals
        (
            id, proposal_code,
            proposal_domain, proposal_type,
            title, description, rationale,
            confidence_score,
            estimated_risk,
            target_entity_type, target_entity_id,
            urgency, status,
            requires_quorum, min_approvals,
            generated_by_model,
            created_at, modified_at,
            is_active, company_id,
            created_by,
            proposal_group_id, option_number, option_type, option_cost_eur
        )
        VALUES
        (
            NEWID(), @code_base,
            'tooling', 'mantenimiento_preventivo',
            @op3_title,
            @wear_event_description,
            @op3_rationale,
            @op3_confidence,
            'high',
            'die', @die_id,
            @op3_urgency, 'pending',
            0, 1,
            'paverbd-gap1:wear-decision-engine',
            SYSDATETIME(), SYSDATETIME(),
            1, @company_id,
            @creator_email,
            @group_id, 3, 'RIESGO_CONTROLADO', @op3_cost_eur
        );

        -- ---- BLOQUEAR EL DIE (GATE PRENSA) ----
        -- Mismo grupo en la misma transacción → die bloqueado atómicamente
        UPDATE engineering.dies
        SET
            pending_wear_decision_id = @group_id,
            press_blocked_reason     = @blocked_reason,
            modified_at              = SYSDATETIME()
        WHERE id = @die_id
          AND is_active = 1
          AND pending_wear_decision_id IS NULL;  -- guard race

        IF @@ROWCOUNT = 0
        BEGIN
            ROLLBACK;
            RAISERROR('sp_register_wear_decision_group: no se pudo bloquear el die (posible condición de carrera). Reintente.',16,1);
            RETURN;
        END

        -- ---- REGISTRAR PIPELINE en dome_core.decision_pipelines ----
        -- Idempotente: si ya existe PIPE_WEAR_DECISION, no insertar de nuevo
        IF NOT EXISTS (
            SELECT 1 FROM dome_core.decision_pipelines
            WHERE pipeline_code = 'PIPE_WEAR_DECISION'
        )
        BEGIN
            INSERT INTO dome_core.decision_pipelines
            (
                pipeline_code, pipeline_name, description,
                engine_chain, trigger_event,
                stop_on_failure, notify_on_complete,
                is_active, execution_count,
                created_at, created_by,
                modified_at, modified_by
            )
            VALUES
            (
                'PIPE_WEAR_DECISION',
                N'Wear Decision 3-Option Pipeline',
                N'Pipeline de decisión de desgaste crítico de troquel: 3 opciones tipadas → validación Coordinador → desbloqueo gate prensa.',
                N'sp_register_wear_decision_group → fn_die_press_gate → sp_validate_wear_option',
                'DIE_CRITICAL_WEAR_DETECTED',
                1, 1,
                1, 0,
                SYSDATETIME(), @creator_email,
                SYSDATETIME(), @creator_email
            );
        END

        COMMIT;

        PRINT '  OK: Grupo de desgaste registrado. Group_ID=' + CAST(@group_id AS VARCHAR(50));
        PRINT '  OK: Die ' + @die_number + ' bloqueado (gate prensa CERRADO).';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @err_msg  NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @err_sev  INT            = ERROR_SEVERITY();
        DECLARE @err_sta  INT            = ERROR_STATE();
        RAISERROR(@err_msg, @err_sev, @err_sta);
    END CATCH
END;
GO

PRINT '  + engineering.sp_register_wear_decision_group CREADO/ACTUALIZADO';
GO

-- ============================================================
-- BLOQUE 6 — SP engineering.sp_validate_wear_option
-- El Coordinador Matricería aprueba UNA opción.
-- CORRECCIONES aplicadas:
--   - decision='approve' (no 'approved') — CK real verificado
--   - status 'approved'/'rejected' — valores CK reales verificados
--   - approver_id FK → box00_adn.staff(id)
--   - Segregación: "Coordinador Matricería" NO EXISTE como rol formal.
--     El control se documenta como PENDIENTE. Se acepta cualquier
--     staff activo hasta que se cree el rol formal.
--     Recomendación: crear ROL_COORD_MATRICERIA con security_level>=3
--     y añadir validación aquí.
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '--- BLOQUE 6: SP engineering.sp_validate_wear_option ---';
GO

CREATE OR ALTER PROCEDURE engineering.sp_validate_wear_option
    @proposal_group_id  UNIQUEIDENTIFIER,   -- grupo de las 3 opciones
    @option_number      TINYINT,            -- 1, 2 o 3
    @approver_id        UNIQUEIDENTIFIER,   -- debe existir en box00_adn.staff
    @approval_rationale NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- ---- VALIDACIONES ----

    -- 1. Approver debe existir en box00_adn.staff (FK real)
    IF NOT EXISTS (
        SELECT 1 FROM box00_adn.staff
        WHERE id = @approver_id AND is_active = 1
    )
    BEGIN
        RAISERROR('sp_validate_wear_option: @approver_id no encontrado en box00_adn.staff o inactivo.',16,1);
        RETURN;
    END

    -- *** H3 RED-TEAM 2026-06-14: SEGREGACIÓN ANTI AUTO-APROBACIÓN (IATF — approve ≠ execute) ***
    -- El approver NO puede ser el mismo staff que disparó/creó el grupo de decisión.
    -- Fuente de verdad del creador: columna created_by de las propuestas del grupo
    -- (se guarda como email del creator en sp_register_wear_decision_group).
    -- Comparamos @approver_id contra la columna created_by buscando el email del approver.
    DECLARE @creator_staff_email NVARCHAR(256);
    DECLARE @approver_email      NVARCHAR(256);

    -- Obtener email del approver
    SELECT @approver_email = email
    FROM box00_adn.staff
    WHERE id = @approver_id;

    -- Obtener el created_by (email) del grupo de propuestas (el que disparó el grupo)
    SELECT TOP 1 @creator_staff_email = created_by
    FROM ai.action_proposals
    WHERE proposal_group_id = @proposal_group_id;

    IF @approver_email IS NOT NULL
       AND @creator_staff_email IS NOT NULL
       AND @approver_email = @creator_staff_email
    BEGIN
        RAISERROR(
            'sp_validate_wear_option: SEGREGACIÓN IATF VIOLADA — el aprobador (%s) es el mismo staff que registró el grupo de decisión. approve <> execute. Use un aprobador diferente.',
            16, 1, @approver_email
        );
        RETURN;
    END
    -- *** FIN H3: SEGREGACIÓN ANTI AUTO-APROBACIÓN ***

    -- *** CONTROL DE SEGREGACIÓN POR ROL — PENDIENTE DE IMPLEMENTAR FORMALMENTE ***
    -- El rol "Coordinador Matricería" NO existe en dome_iam.roles (verificado 2026-06-14).
    -- El rol más próximo es ROL27 'Matricero Ajuste' (security_level=2, id=47431270-551E-F111-BD92-3CE9F7C1ABEB).
    -- Hasta que se cree un rol específico de Coordinador con los permisos adecuados,
    -- se acepta cualquier staff activo. CREAR rol ROL_COORD_MATRICERIA y añadir validación aquí:
    --
    --   IF NOT EXISTS (
    --       SELECT 1 FROM dome_iam.user_roles ur
    --       JOIN dome_iam.roles r ON ur.role_id = r.id
    --       WHERE ur.user_id = @approver_id
    --         AND r.role_code = 'ROL_COORD_MATRICERIA'
    --   )
    --   BEGIN
    --       RAISERROR('sp_validate_wear_option: approver no tiene rol Coordinador Matricería.',16,1);
    --       RETURN;
    --   END
    -- *** FIN CONTROL ROL PENDIENTE ***

    -- 2. option_number debe ser 1, 2 o 3
    IF @option_number NOT IN (1, 2, 3)
    BEGIN
        RAISERROR('sp_validate_wear_option: @option_number debe ser 1, 2 o 3.',16,1);
        RETURN;
    END

    -- 3. Grupo debe existir con propuestas en estado 'pending' o 'under_review'
    IF NOT EXISTS (
        SELECT 1 FROM ai.action_proposals
        WHERE proposal_group_id = @proposal_group_id
          AND option_number = @option_number
          AND status IN ('pending','under_review')
    )
    BEGIN
        RAISERROR('sp_validate_wear_option: la opción indicada no existe en el grupo, ya fue procesada, o está en un estado no apto para aprobación.',16,1);
        RETURN;
    END

    -- 4. Obtener el die bloqueado asociado a este grupo
    DECLARE @die_id        UNIQUEIDENTIFIER;
    DECLARE @chosen_prop   UNIQUEIDENTIFIER;
    DECLARE @die_number    VARCHAR(20);

    SELECT TOP 1 @die_id = d.id,
                 @die_number = d.die_number
    FROM engineering.dies d
    WHERE d.pending_wear_decision_id = @proposal_group_id
      AND d.is_active = 1;

    IF @die_id IS NULL
    BEGIN
        RAISERROR('sp_validate_wear_option: no se encontró die bloqueado con ese proposal_group_id. Posible die inactivo o grupo ya resuelto.',16,1);
        RETURN;
    END

    -- 5. Obtener ID de la propuesta elegida
    SELECT @chosen_prop = id
    FROM ai.action_proposals
    WHERE proposal_group_id = @proposal_group_id
      AND option_number = @option_number;

    -- ---- TRANSACCIÓN ----
    BEGIN TRY
        BEGIN TRANSACTION;

        -- a) Registrar aprobación en ai.proposal_approvals
        --    decision='approve' (valor CK correcto)
        INSERT INTO ai.proposal_approvals
        (
            id, proposal_id, approver_id,
            decision, rationale,
            decided_at, created_at, created_by,
            modified_at, modified_by
        )
        VALUES
        (
            NEWID(), @chosen_prop, @approver_id,
            'approve', @approval_rationale,
            SYSDATETIME(), SYSDATETIME(),
            CAST(@approver_id AS NVARCHAR(256)),
            SYSDATETIME(),
            CAST(@approver_id AS NVARCHAR(256))
        );

        -- b) Opción elegida → status='approved'
        UPDATE ai.action_proposals
        SET status      = 'approved',
            approved_at = SYSDATETIME(),
            approved_by = @approver_id,
            modified_at = SYSDATETIME()
        WHERE proposal_group_id = @proposal_group_id
          AND option_number = @option_number;

        -- c) Las otras 2 opciones → status='rejected'
        UPDATE ai.action_proposals
        SET status      = 'rejected',
            modified_at = SYSDATETIME(),
            rejection_reason = N'Opción no seleccionada — decisión de grupo ' + CAST(@proposal_group_id AS NVARCHAR(50))
        WHERE proposal_group_id = @proposal_group_id
          AND option_number <> @option_number
          AND status IN ('pending','under_review');

        -- d) DESBLOQUEAR el die (gate prensa abierto)
        UPDATE engineering.dies
        SET pending_wear_decision_id = NULL,
            press_blocked_reason     = NULL,
            modified_at              = SYSDATETIME()
        WHERE id = @die_id
          AND pending_wear_decision_id = @proposal_group_id;

        IF @@ROWCOUNT = 0
        BEGIN
            ROLLBACK;
            RAISERROR('sp_validate_wear_option: no se pudo desbloquear el die. Posible condición de carrera.',16,1);
            RETURN;
        END

        COMMIT;

        PRINT '  OK: Opción ' + CAST(@option_number AS VARCHAR) + ' aprobada para grupo ' + CAST(@proposal_group_id AS VARCHAR(50));
        PRINT '  OK: Die ' + @die_number + ' DESBLOQUEADO (gate prensa ABIERTO).';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @err_msg  NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @err_sev  INT            = ERROR_SEVERITY();
        DECLARE @err_sta  INT            = ERROR_STATE();
        RAISERROR(@err_msg, @err_sev, @err_sta);
    END CATCH
END;
GO

PRINT '  + engineering.sp_validate_wear_option CREADO/ACTUALIZADO';
GO

-- ============================================================
-- BLOQUE 6B — RE-SELLO dome_sentry.object_registry (H2 RED-TEAM 2026-06-14)
-- ============================================================
-- PROBLEMA IDENTIFICADO: CREATE OR ALTER = ALTER DDL.
-- El trigger tr_dome_sentry_auto_register solo se dispara en CREATE, NO en ALTER.
-- Tras aplicar este script, los hashes en object_registry quedan DESFASADOS.
-- Este bloque re-sella los 3 objetos GAP1 idempotentemente.
--
-- Columnas verificadas read-only (sys.columns 2026-06-14):
--   schema_name  VARCHAR  object_name  VARCHAR  object_type  VARCHAR
--   expected_hash VARBINARY(32)        last_verified_hash VARBINARY(32)
--   registered_at DATETIME2            registered_by NVARCHAR
--   last_verified_at DATETIME2
--
-- expected_hash es VARBINARY(32) = HASHBYTES('SHA2_256', ...) directo (NO CONVERT a VARCHAR).
-- Si la fila no existe (primer CREATE vs re-ejecución), INSERT idempotente.
-- Si existe, UPDATE expected_hash con el hash del OBJECT_DEFINITION actual.
--
-- NOTA ROLLBACK: Si se hace DROP de los 3 objetos,
--   también limpiar dome_sentry.object_registry:
--   DELETE FROM dome_sentry.object_registry
--   WHERE schema_name='engineering'
--     AND object_name IN ('fn_die_press_gate','sp_register_wear_decision_group','sp_validate_wear_option');
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '--- BLOQUE 6B: RE-SELLO dome_sentry.object_registry (H2) ---';
GO

-- ---- fn_die_press_gate ----
IF EXISTS (
    SELECT 1 FROM dome_sentry.object_registry
    WHERE schema_name = 'engineering' AND object_name = 'fn_die_press_gate'
)
BEGIN
    UPDATE dome_sentry.object_registry
    SET expected_hash      = HASHBYTES('SHA2_256',
                                 CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.fn_die_press_gate'))
                                      AS NVARCHAR(MAX))),
        last_verified_hash = HASHBYTES('SHA2_256',
                                 CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.fn_die_press_gate'))
                                      AS NVARCHAR(MAX))),
        last_verified_at   = SYSDATETIME(),
        is_tampered        = 0,
        modified_at        = SYSDATETIME(),
        modified_by        = N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO'
    WHERE schema_name = 'engineering'
      AND object_name = 'fn_die_press_gate';
    PRINT '  ~ dome_sentry: fn_die_press_gate hash RE-SELLADO (UPDATE)';
END
ELSE
BEGIN
    INSERT INTO dome_sentry.object_registry
        (schema_name, object_name, object_type,
         expected_hash, last_verified_hash,
         is_tampered, registered_at, registered_by,
         last_verified_at, created_at, created_by,
         modified_at, modified_by)
    VALUES
        ('engineering', 'fn_die_press_gate', 'FUNCTION',
         HASHBYTES('SHA2_256', CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.fn_die_press_gate')) AS NVARCHAR(MAX))),
         HASHBYTES('SHA2_256', CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.fn_die_press_gate')) AS NVARCHAR(MAX))),
         0, SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO',
         SYSDATETIME(), SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO',
         SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO');
    PRINT '  + dome_sentry: fn_die_press_gate INSERTADO (primera vez)';
END
GO

-- ---- sp_register_wear_decision_group ----
IF EXISTS (
    SELECT 1 FROM dome_sentry.object_registry
    WHERE schema_name = 'engineering' AND object_name = 'sp_register_wear_decision_group'
)
BEGIN
    UPDATE dome_sentry.object_registry
    SET expected_hash      = HASHBYTES('SHA2_256',
                                 CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_register_wear_decision_group'))
                                      AS NVARCHAR(MAX))),
        last_verified_hash = HASHBYTES('SHA2_256',
                                 CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_register_wear_decision_group'))
                                      AS NVARCHAR(MAX))),
        last_verified_at   = SYSDATETIME(),
        is_tampered        = 0,
        modified_at        = SYSDATETIME(),
        modified_by        = N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO'
    WHERE schema_name = 'engineering'
      AND object_name = 'sp_register_wear_decision_group';
    PRINT '  ~ dome_sentry: sp_register_wear_decision_group hash RE-SELLADO (UPDATE)';
END
ELSE
BEGIN
    INSERT INTO dome_sentry.object_registry
        (schema_name, object_name, object_type,
         expected_hash, last_verified_hash,
         is_tampered, registered_at, registered_by,
         last_verified_at, created_at, created_by,
         modified_at, modified_by)
    VALUES
        ('engineering', 'sp_register_wear_decision_group', 'PROCEDURE',
         HASHBYTES('SHA2_256', CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_register_wear_decision_group')) AS NVARCHAR(MAX))),
         HASHBYTES('SHA2_256', CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_register_wear_decision_group')) AS NVARCHAR(MAX))),
         0, SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO',
         SYSDATETIME(), SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO',
         SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO');
    PRINT '  + dome_sentry: sp_register_wear_decision_group INSERTADO (primera vez)';
END
GO

-- ---- sp_validate_wear_option ----
IF EXISTS (
    SELECT 1 FROM dome_sentry.object_registry
    WHERE schema_name = 'engineering' AND object_name = 'sp_validate_wear_option'
)
BEGIN
    UPDATE dome_sentry.object_registry
    SET expected_hash      = HASHBYTES('SHA2_256',
                                 CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_validate_wear_option'))
                                      AS NVARCHAR(MAX))),
        last_verified_hash = HASHBYTES('SHA2_256',
                                 CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_validate_wear_option'))
                                      AS NVARCHAR(MAX))),
        last_verified_at   = SYSDATETIME(),
        is_tampered        = 0,
        modified_at        = SYSDATETIME(),
        modified_by        = N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO'
    WHERE schema_name = 'engineering'
      AND object_name = 'sp_validate_wear_option';
    PRINT '  ~ dome_sentry: sp_validate_wear_option hash RE-SELLADO (UPDATE)';
END
ELSE
BEGIN
    INSERT INTO dome_sentry.object_registry
        (schema_name, object_name, object_type,
         expected_hash, last_verified_hash,
         is_tampered, registered_at, registered_by,
         last_verified_at, created_at, created_by,
         modified_at, modified_by)
    VALUES
        ('engineering', 'sp_validate_wear_option', 'PROCEDURE',
         HASHBYTES('SHA2_256', CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_validate_wear_option')) AS NVARCHAR(MAX))),
         HASHBYTES('SHA2_256', CAST(OBJECT_DEFINITION(OBJECT_ID('engineering.sp_validate_wear_option')) AS NVARCHAR(MAX))),
         0, SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO',
         SYSDATETIME(), SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO',
         SYSDATETIME(), N'GAP1_CEREBRO_3OPCIONES_H2_RESELLO');
    PRINT '  + dome_sentry: sp_validate_wear_option INSERTADO (primera vez)';
END
GO

PRINT '  OK: dome_sentry re-sello GAP1 completado (3 objetos, idempotente)';
GO

-- ============================================================
-- BLOQUE 7 — VERIFICACIÓN TRIPLE
-- TODO en BEGIN TRAN...ROLLBACK → datos de prueba NO persisten.
-- Usa IDs reales de la BD verificados en read-only:
--   Die prueba:    D90788BA-6789-4DFB-8131-553555C9AD99 (M-2041, activo)
--   Staff creator: 4F5D3F6E-1582-4E10-BFD0-31EA9749EF07 (francesc.mas@paver.es)
--   Staff approver:591EAC43-0490-436A-BA73-3214116739F1 (david.lopez@paver.es)
-- ============================================================
SET QUOTED_IDENTIFIER ON;
PRINT '';
PRINT '=== VERIFICACIÓN TRIPLE — BEGIN TRAN/ROLLBACK ===';
GO

BEGIN TRANSACTION; -- Todo revertido al final
SAVE TRANSACTION triple_verificacion;  -- punto de guardado

-- ----------------------------------------------------------------
-- FORMA 1: Verificación estructural (sys.columns / sys.objects)
-- ----------------------------------------------------------------
PRINT '';
PRINT '--- FORMA 1: Verificación estructural ---';

-- Columnas nuevas en ai.action_proposals
SELECT 'ai.action_proposals' AS tabla, name AS columna, type_name(system_type_id) AS tipo, is_nullable
FROM sys.columns
WHERE object_id = OBJECT_ID('ai.action_proposals')
  AND name IN ('proposal_group_id','option_number','option_type','option_cost_eur')
ORDER BY name;

-- Columnas nuevas en engineering.dies
SELECT 'engineering.dies' AS tabla, name AS columna, type_name(system_type_id) AS tipo, is_nullable
FROM sys.columns
WHERE object_id = OBJECT_ID('engineering.dies')
  AND name IN ('pending_wear_decision_id','press_blocked_reason')
ORDER BY name;

-- Función creada
SELECT 'FUNCIÓN' AS tipo_objeto, SCHEMA_NAME(schema_id) AS esquema, name
FROM sys.objects
WHERE name = 'fn_die_press_gate'
  AND type = 'FN';

-- SPs creados
SELECT 'SP' AS tipo_objeto, SCHEMA_NAME(schema_id) AS esquema, name
FROM sys.objects
WHERE name IN ('sp_register_wear_decision_group','sp_validate_wear_option')
  AND type = 'P';

-- Índices creados
SELECT 'ÍNDICE' AS tipo_objeto, OBJECT_NAME(object_id) AS tabla, name
FROM sys.indexes
WHERE name IN ('IX_action_proposals_proposal_group_id','IX_dies_pending_wear_decision_id');

-- ----------------------------------------------------------------
-- FORMA 2: Verificación conductual (comportamiento real)
-- ----------------------------------------------------------------
PRINT '';
PRINT '--- FORMA 2: Verificación conductual ---';

-- Variables de prueba (IDs reales verificados)
DECLARE @test_die_id       UNIQUEIDENTIFIER = 'D90788BA-6789-4DFB-8131-553555C9AD99';  -- M-2041
DECLARE @test_creator      UNIQUEIDENTIFIER = '4F5D3F6E-1582-4E10-BFD0-31EA9749EF07';  -- francesc.mas
DECLARE @test_approver     UNIQUEIDENTIFIER = '591EAC43-0490-436A-BA73-3214116739F1';  -- david.lopez
DECLARE @test_group_id     UNIQUEIDENTIFIER;
DECLARE @gate_before_block BIT;
DECLARE @gate_after_block  BIT;
DECLARE @gate_after_unlock BIT;
DECLARE @gate_nonexistent  BIT;

-- Prueba FAIL-CLOSED previa: die inexistente devuelve 0
SELECT @gate_nonexistent = engineering.fn_die_press_gate('00000000-0000-0000-0000-000000000001');
PRINT 'FAIL-CLOSED (die inexistente): fn_die_press_gate = ' + CAST(ISNULL(@gate_nonexistent,-1) AS VARCHAR)
    + CASE WHEN @gate_nonexistent = 0 THEN '  ✓ CORRECTO (0=DENEGAR)' ELSE '  ✗ ERROR: esperaba 0' END;

-- Gate ANTES del bloqueo (die activo sin decisión pendiente → debe ser 1)
SELECT @gate_before_block = engineering.fn_die_press_gate(@test_die_id);
PRINT 'Gate ANTES de bloqueo (M-2041 activo): fn_die_press_gate = ' + CAST(ISNULL(@gate_before_block,-1) AS VARCHAR)
    + CASE WHEN @gate_before_block = 1 THEN '  ✓ CORRECTO (1=AUTORIZADO)' ELSE '  ✗ ERROR: esperaba 1' END;

-- Registrar grupo de 3 opciones (dentro de la misma transacción)
EXEC engineering.sp_register_wear_decision_group
    @die_id                 = @test_die_id,
    @staff_id_creator       = @test_creator,
    @wear_event_description = N'[TEST] Desgaste crítico detectado en M-2041: strokes_since_sharpen superado 98%',
    @op1_title              = N'[TEST] Op1: Sustitución preventiva inmediata',
    @op1_rationale          = N'[TEST] Reemplazar troquel ahora para evitar rotura en producción',
    @op1_cost_eur           = 2500.00,
    @op1_confidence         = 85.00,
    @op1_urgency            = 'high',
    @op2_title              = N'[TEST] Op2: Afilado avanzado ciclo corto',
    @op2_rationale          = N'[TEST] Afilado de urgencia extiende vida útil 3-4 semanas',
    @op2_cost_eur           = 450.00,
    @op2_confidence         = 72.00,
    @op2_urgency            = 'high',
    @op3_title              = N'[TEST] Op3: Continuar bajo monitorización intensiva',
    @op3_rationale          = N'[TEST] Producción crítica cliente: opción de riesgo controlado con inspección cada 500 golpes',
    @op3_cost_eur           = 80.00,
    @op3_confidence         = 45.00,
    @op3_urgency            = 'normal',
    @proposal_group_id      = @test_group_id OUTPUT;

PRINT 'Group_ID generado: ' + CAST(@test_group_id AS VARCHAR(50));

-- Verificar die bloqueado
DECLARE @pending_id    UNIQUEIDENTIFIER;
DECLARE @blocked_reason NVARCHAR(200);
SELECT @pending_id = pending_wear_decision_id,
       @blocked_reason = press_blocked_reason
FROM engineering.dies
WHERE id = @test_die_id;

PRINT 'Die M-2041 pending_wear_decision_id: ' + ISNULL(CAST(@pending_id AS VARCHAR(50)),'NULL')
    + CASE WHEN @pending_id = @test_group_id THEN '  ✓ BLOQUEADO CORRECTAMENTE' ELSE '  ✗ ERROR' END;
PRINT 'Die M-2041 press_blocked_reason: ' + ISNULL(@blocked_reason,'NULL');

-- Gate DESPUÉS del bloqueo (die bloqueado → debe ser 0)
SELECT @gate_after_block = engineering.fn_die_press_gate(@test_die_id);
PRINT 'Gate DESPUÉS de bloqueo (M-2041 bloqueado): fn_die_press_gate = ' + CAST(ISNULL(@gate_after_block,-1) AS VARCHAR)
    + CASE WHEN @gate_after_block = 0 THEN '  ✓ CORRECTO (0=DENEGAR — FAIL-CLOSED activo)' ELSE '  ✗ ERROR: esperaba 0' END;

-- Verificar 3 propuestas creadas
DECLARE @count_props INT;
DECLARE @count_types INT;
SELECT @count_props = COUNT(*),
       @count_types = COUNT(DISTINCT option_type)
FROM ai.action_proposals
WHERE proposal_group_id = @test_group_id;

PRINT 'Propuestas en el grupo: ' + CAST(@count_props AS VARCHAR)
    + CASE WHEN @count_props = 3 THEN '  ✓ CORRECTO' ELSE '  ✗ ERROR: esperaba 3' END;
PRINT 'Tipos distintos de opción: ' + CAST(@count_types AS VARCHAR)
    + CASE WHEN @count_types = 3 THEN '  ✓ CORRECTO' ELSE '  ✗ ERROR: esperaba 3' END;

-- Aprobar opción 2 (AFILADO_AVANZADO)
EXEC engineering.sp_validate_wear_option
    @proposal_group_id  = @test_group_id,
    @option_number      = 2,
    @approver_id        = @test_approver,
    @approval_rationale = N'[TEST] Aprobada opción de afilado avanzado por balance coste-riesgo';

-- Verificar estados post-aprobación
DECLARE @cnt_approved INT, @cnt_rejected INT;
SELECT
    @cnt_approved = SUM(CASE WHEN status='approved' THEN 1 ELSE 0 END),
    @cnt_rejected = SUM(CASE WHEN status='rejected' THEN 1 ELSE 0 END)
FROM ai.action_proposals
WHERE proposal_group_id = @test_group_id;

PRINT 'Propuestas approved: ' + CAST(@cnt_approved AS VARCHAR)
    + CASE WHEN @cnt_approved = 1 THEN '  ✓ CORRECTO' ELSE '  ✗ ERROR: esperaba 1' END;
PRINT 'Propuestas rejected: ' + CAST(@cnt_rejected AS VARCHAR)
    + CASE WHEN @cnt_rejected = 2 THEN '  ✓ CORRECTO' ELSE '  ✗ ERROR: esperaba 2' END;

-- Verificar die desbloqueado
SELECT @pending_id = pending_wear_decision_id
FROM engineering.dies
WHERE id = @test_die_id;

PRINT 'Die M-2041 pending_wear_decision_id post-validación: ' + ISNULL(CAST(@pending_id AS VARCHAR(50)),'NULL')
    + CASE WHEN @pending_id IS NULL THEN '  ✓ DESBLOQUEADO' ELSE '  ✗ ERROR: esperaba NULL' END;

-- Gate DESPUÉS del desbloqueo (debe ser 1 otra vez)
SELECT @gate_after_unlock = engineering.fn_die_press_gate(@test_die_id);
PRINT 'Gate DESPUÉS de desbloqueo: fn_die_press_gate = ' + CAST(ISNULL(@gate_after_unlock,-1) AS VARCHAR)
    + CASE WHEN @gate_after_unlock = 1 THEN '  ✓ CORRECTO (1=AUTORIZADO)' ELSE '  ✗ ERROR: esperaba 1' END;

-- ----------------------------------------------------------------
-- PRUEBA H1: PUNTERO-HUÉRFANO (caso fail-open que existía antes)
-- Escenario: die bloqueado (puntero IS NOT NULL) pero las 3 propuestas
-- han expirado/cancelado. Con la lógica original, el gate devolvía 1
-- porque el EXISTS sobre status='pending'/'under_review' era falso.
-- Con H1 el gate DEBE devolver 0 porque el puntero sigue presente.
-- ----------------------------------------------------------------
PRINT '';
PRINT '--- PRUEBA H1 PUNTERO-HUÉRFANO ---';

DECLARE @orphan_group_id   UNIQUEIDENTIFIER = NEWID();
DECLARE @gate_orphan_ptr   BIT;

-- Simular: bloquear un die con un puntero sin pasar por el SP
-- (el SP ya validaría que no hay puntero previo, así que lo forzamos directo)
UPDATE engineering.dies
SET pending_wear_decision_id = @orphan_group_id,
    press_blocked_reason     = N'[TEST H1] Puntero huérfano — propuestas expiradas sin resolver',
    modified_at              = SYSDATETIME()
WHERE id = @test_die_id
  AND is_active = 1;

PRINT 'Puntero huérfano forzado: ' + CAST(@orphan_group_id AS VARCHAR(50));
PRINT '(No se insertan propuestas en ai.action_proposals — simula propuestas expiradas/eliminadas)';

-- El die ahora tiene puntero IS NOT NULL pero NO hay propuestas en estado pending/under_review
-- Con la lógica original (EXISTS sobre status): gate devolvería 1 → FAIL-OPEN
-- Con H1 (puntero autoritativo):               gate debe devolver 0 → CORRECTO

SELECT @gate_orphan_ptr = engineering.fn_die_press_gate(@test_die_id);
PRINT 'Gate PUNTERO-HUÉRFANO (puntero IS NOT NULL, 0 propuestas activas): fn_die_press_gate = '
    + CAST(ISNULL(@gate_orphan_ptr,-1) AS VARCHAR)
    + CASE WHEN @gate_orphan_ptr = 0
           THEN '  ✓ CORRECTO (0=DENEGAR — fail-open H1 CERRADO)'
           ELSE '  ✗ CRÍTICO: esperaba 0 — FAIL-OPEN DETECTADO, H1 no funciona' END;

-- Limpiar el puntero huérfano para no interferir con otras pruebas
UPDATE engineering.dies
SET pending_wear_decision_id = NULL,
    press_blocked_reason     = NULL,
    modified_at              = SYSDATETIME()
WHERE id = @test_die_id
  AND pending_wear_decision_id = @orphan_group_id;

PRINT 'Puntero huérfano limpiado para continuar pruebas.';
PRINT '--- FIN PRUEBA H1 PUNTERO-HUÉRFANO ---';

-- Verificar dome_sentry (auto-registro de función y SPs)
PRINT '';
PRINT 'dome_sentry.object_registry — objetos GAP1:';
SELECT schema_name, object_name, object_type, registered_at
FROM dome_sentry.object_registry
WHERE (schema_name='engineering' AND object_name IN ('fn_die_press_gate','sp_register_wear_decision_group','sp_validate_wear_option'))
ORDER BY registered_at DESC;

-- Verificar pipeline registrado
PRINT '';
PRINT 'dome_core.decision_pipelines PIPE_WEAR_DECISION:';
SELECT pipeline_code, pipeline_name, trigger_event, is_active
FROM dome_core.decision_pipelines
WHERE pipeline_code = 'PIPE_WEAR_DECISION';

-- ----------------------------------------------------------------
-- FORMA 3: Conteo de objetos creados
-- ----------------------------------------------------------------
PRINT '';
PRINT '--- FORMA 3: Conteo de objetos ---';

SELECT
    (SELECT COUNT(*) FROM sys.columns
     WHERE object_id = OBJECT_ID('ai.action_proposals')
       AND name IN ('proposal_group_id','option_number','option_type','option_cost_eur')) AS cols_action_proposals_nuevas,
    (SELECT COUNT(*) FROM sys.columns
     WHERE object_id = OBJECT_ID('engineering.dies')
       AND name IN ('pending_wear_decision_id','press_blocked_reason')) AS cols_dies_nuevas,
    (SELECT COUNT(*) FROM sys.objects
     WHERE name = 'fn_die_press_gate' AND type='FN') AS fn_press_gate,
    (SELECT COUNT(*) FROM sys.objects
     WHERE name IN ('sp_register_wear_decision_group','sp_validate_wear_option') AND type='P') AS sps_creados,
    (SELECT COUNT(*) FROM sys.indexes
     WHERE name IN ('IX_action_proposals_proposal_group_id','IX_dies_pending_wear_decision_id')) AS indices_creados,
    (SELECT COUNT(*) FROM dome_core.decision_pipelines
     WHERE pipeline_code='PIPE_WEAR_DECISION') AS pipeline_registrado;

-- ---- ROLLBACK — ningún dato de prueba persiste ----
ROLLBACK TRANSACTION;
PRINT '';
PRINT '=== VERIFICACIÓN TRIPLE COMPLETADA — ROLLBACK APLICADO ===';
PRINT '    (Los datos de prueba NO han persistido. Los objetos DDL SÍ persisten.)';
GO

-- ============================================================
-- BLOQUE 8 — RESUMEN FINAL
-- ============================================================
PRINT '';
PRINT '=== GAP1 CEREBRO 3 OPCIONES — FIN ' + CONVERT(VARCHAR,SYSDATETIME(),120) + ' ===';
PRINT '';
PRINT 'OBJETOS CREADOS/ACTUALIZADOS:';
PRINT '  1. ai.action_proposals          +4 cols: proposal_group_id, option_number, option_type, option_cost_eur';
PRINT '  2. engineering.dies             +2 cols: pending_wear_decision_id, press_blocked_reason';
PRINT '  3. IX_action_proposals_proposal_group_id (filtered WHERE NOT NULL)';
PRINT '  4. IX_dies_pending_wear_decision_id      (filtered WHERE NOT NULL)';
PRINT '  5. engineering.fn_die_press_gate         (H1: FAIL-CLOSED autoritativo sobre puntero)';
PRINT '  6. engineering.sp_register_wear_decision_group';
PRINT '  7. engineering.sp_validate_wear_option   (H3: anti auto-aprobación IATF)';
PRINT '  8. dome_core.decision_pipelines PIPE_WEAR_DECISION (idempotente)';
PRINT '  9. dome_sentry.object_registry           (H2: re-sello 3 objetos GAP1, idempotente)';
PRINT '';
PRINT 'CORRECCIONES RED-TEAM APLICADAS (2026-06-14):';
PRINT '  H1: fn_die_press_gate — gate autoritativo sobre puntero (NO sobre status propuestas).';
PRINT '       Eliminado EXISTS sobre ai.action_proposals.status (causa fail-open).';
PRINT '       Puntero IS NOT NULL = DENEGAR SIEMPRE.';
PRINT '  H2: dome_sentry re-sello — CREATE OR ALTER no dispara trigger auto-registro.';
PRINT '       BLOQUE 6B re-sella expected_hash/last_verified_hash de los 3 objetos (idempotente).';
PRINT '       expected_hash = VARBINARY(32) = HASHBYTES(SHA2_256) directo.';
PRINT '  H3: sp_validate_wear_option — segregación anti auto-aprobación (IATF approve<>execute).';
PRINT '       Compara email del @approver_id vs created_by del grupo. RAISERROR si coinciden.';
PRINT '';
PRINT 'VERIFICACIÓN TRIPLE AÑADIDA:';
PRINT '  PRUEBA H1 PUNTERO-HUÉRFANO: puntero IS NOT NULL con 0 propuestas activas → gate=0.';
PRINT '  Esta es la prueba exacta del caso fail-open que existía antes de H1.';
PRINT '';
PRINT 'PENDIENTE (acción Xavier):';
PRINT '  - Crear rol ROL_COORD_MATRICERIA en dome_iam.roles (security_level>=3)';
PRINT '  - Activar validación de segregación POR ROL en sp_validate_wear_option (bloque comentado)';
PRINT '';
PRINT '--- PLANTILLA ROLLBACK COMPLETO (NO EJECUTAR SALVO EMERGENCIA) ---';
PRINT '-- PASO 1: Eliminar SPs y función';
PRINT '--   IF OBJECT_ID(''engineering.sp_validate_wear_option'',''P'') IS NOT NULL DROP PROCEDURE engineering.sp_validate_wear_option;';
PRINT '--   IF OBJECT_ID(''engineering.sp_register_wear_decision_group'',''P'') IS NOT NULL DROP PROCEDURE engineering.sp_register_wear_decision_group;';
PRINT '--   IF OBJECT_ID(''engineering.fn_die_press_gate'',''FN'') IS NOT NULL DROP FUNCTION engineering.fn_die_press_gate;';
PRINT '-- PASO 2: Eliminar índices';
PRINT '--   DROP INDEX IF EXISTS IX_action_proposals_proposal_group_id ON ai.action_proposals;';
PRINT '--   DROP INDEX IF EXISTS IX_dies_pending_wear_decision_id ON engineering.dies;';
PRINT '-- PASO 3: DROP columnas ai.action_proposals (no temporal — directo)';
PRINT '--   ALTER TABLE ai.action_proposals DROP COLUMN proposal_group_id, option_number, option_type, option_cost_eur;';
PRINT '-- PASO 4: DROP columnas engineering.dies (temporal — requiere SYSTEM_VERSIONING OFF)';
PRINT '--   ALTER TABLE engineering.dies SET (SYSTEM_VERSIONING=OFF);';
PRINT '--   ALTER TABLE engineering.dies DROP COLUMN pending_wear_decision_id, press_blocked_reason;';
PRINT '--   ALTER TABLE engineering.dies SET (SYSTEM_VERSIONING=ON (HISTORY_TABLE=engineering.dies_History));';
PRINT '-- PASO 5 (H2): Limpiar/re-sellar dome_sentry.object_registry de los objetos eliminados';
PRINT '--   DELETE FROM dome_sentry.object_registry';
PRINT '--   WHERE schema_name=''engineering''';
PRINT '--     AND object_name IN (''fn_die_press_gate'',''sp_register_wear_decision_group'',''sp_validate_wear_option'');';
PRINT '--   (El trigger no lo limpia al DROP — la fila queda huérfana si no se borra manualmente)';
PRINT '-- PASO 6: Limpiar pipeline (si no hay dependencias)';
PRINT '--   DELETE FROM dome_core.decision_pipelines WHERE pipeline_code=''PIPE_WEAR_DECISION'';';
GO
