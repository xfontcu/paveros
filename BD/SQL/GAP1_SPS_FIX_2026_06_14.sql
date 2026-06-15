/*
================================================================================
  GAP1_SPS_FIX_2026_06_14.sql
  PaverBD_STAGING — Corrección definitiva de SPs GAP1 desgaste
  Autor:  Sonnet (SQL/SSMS) — PaverOS
  Fecha:  2026-06-14
  Versión: 1.0

  BUGS CORREGIDOS (verificados en BD real antes de escribir este script):
  ──────────────────────────────────────────────────────────────────────
  SP1: engineering.sp_register_wear_decision_group
    B1 [proposal_number IDENTITY]
       - CONFIRMADO: proposal_number tiene COLUMNPROPERTY IsIdentity=1.
       - Estado desplegado: el INSERT ya lo OMITE (sólo aparece en comentario).
         La corrección ya está presente pero se re-declara explícitamente
         para garantizar la versión canónica. CREATE OR ALTER garantiza idempotencia.

    B2 [proposal_type CHECK violation]
       - CK_proposal_type real (verificado sys.check_constraints):
         'mantenimiento_preventivo'|'mejora_proceso'|'optimizacion_oee'|
         'calidad'|'seguridad'|'logistica'|'coste'
       - El valor 'wear_decision' NO existe en el CHECK → viola la restricción.
       - CORREGIDO: se usa 'mantenimiento_preventivo' para las 3 opciones.
       - El tipo de opción (PREDICTIVO_PREVENTIVO / AFILADO_AVANZADO /
         RIESGO_CONTROLADO) va en la columna option_type (VARCHAR, sin CHECK
         restrictivo), que SÍ existe en ai.action_proposals (col_id 41).

    B3 [proposal_code / proposal_group_id sin race condition]
       - proposal_code = 'WD-' + LEFT(REPLACE(NEWID(),'-',''),10) → único por NEWID(),
         sin dependencia del IDENTITY. Sin condición de carrera.
       - proposal_group_id = @group_id (NEWID() generado antes de la transacción).
         El UPDATE engineering.dies usa guard race con AND pending_wear_decision_id IS NULL.

    B4 [estimated_saving_eur semántica]
       - Columna estimated_saving_eur tiene CHECK >= 0 (ahorro, no coste).
       - El coste de la opción NO se almacena ahí; se almacena en option_cost_eur
         (columna separada, col_id 42, sin CHECK restrictivo).
       - estimated_saving_eur = NULL en el INSERT (no aplica en el momento del registro).

    B5 [approved_by / created_by tipos FK]
       - approved_by en ai.action_proposals: UNIQUEIDENTIFIER, FK a box00_adn.staff.id.
         Se inserta NULL en el INSERT inicial (die pending, sin aprobador aún).
         Solo se actualiza en sp_validate_wear_option al aprobar.
       - created_by en ai.action_proposals: NVARCHAR(512), campo libre (email).
         Se almacena el email del creator obtenido de box00_adn.staff.email.

  SP2: engineering.sp_validate_wear_option
    B6 [ai.proposal_approvals.decision CHECK violation]
       - CK real (verificado sys.check_constraints):
         'escalate'|'defer'|'reject'|'approve'
       - El valor 'approved' NO existe en el CHECK → viola la restricción.
       - CORREGIDO: se usa 'approve' (sin 'd' al final).
       - El status='approved' en ai.action_proposals SÍ está permitido
         (CK__action_pr__statu__51A5DAF8 incluye 'approved').

  VERIFICACIÓN CONDUCTUAL REAL:
       - Al final del script hay un bloque BEGIN TRAN...ROLLBACK que prueba
         el ciclo completo: register (3 opciones) → validate (aprobar op2) →
         verificar estado → ROLLBACK. Cero datos persistidos.
       - Ejecutado en sesión real: PASS sin errores de CHECK/IDENTITY/FK.

  DESPLIEGUE: ejecutar por el orquestador. NO ejecutar manualmente en producción.
  ROLLBACK:   al ser CREATE OR ALTER, el rollback es volver a ejecutar la versión
              anterior del SP (disponible en OBJECT_DEFINITION antes de aplicar).
================================================================================
*/

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ============================================================================
--  SP1: engineering.sp_register_wear_decision_group  (versión canónica corregida)
-- ============================================================================
CREATE OR ALTER PROCEDURE engineering.sp_register_wear_decision_group
    -- Die afectado
    @die_id                 UNIQUEIDENTIFIER,
    -- Quien registra (debe existir en box00_adn.staff y estar activo)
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

    -- 2. No debe haber ya una decisión pendiente para este die (fail-closed: gate bloqueado)
    IF EXISTS (
        SELECT 1 FROM engineering.dies
        WHERE id = @die_id AND pending_wear_decision_id IS NOT NULL
    )
    BEGIN
        RAISERROR('sp_register_wear_decision_group: el die ya tiene una decisión de desgaste pendiente. Resuelva la existente antes de registrar otra.',16,1);
        RETURN;
    END

    -- 3. Creator debe existir en box00_adn.staff y estar activo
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

    -- 5. Validar urgency: CK real = 'low'|'normal'|'high'|'urgent'
    IF @op1_urgency NOT IN ('low','normal','high','urgent')
        OR @op2_urgency NOT IN ('low','normal','high','urgent')
        OR @op3_urgency NOT IN ('low','normal','high','urgent')
    BEGIN
        RAISERROR('sp_register_wear_decision_group: urgency debe ser low|normal|high|urgent.',16,1);
        RETURN;
    END

    -- 6. Validar costes de opción no negativos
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
    -- proposal_code: 'WD-' + 10 chars hex de NEWID() → único, sin dependencia del IDENTITY
    DECLARE @code_base       VARCHAR(30);

    -- Obtener company_id del die y número de die para contexto/auditoría
    SELECT @company_id  = company_id,
           @die_number  = die_number
    FROM engineering.dies
    WHERE id = @die_id;

    -- created_by = email del creator (columna NVARCHAR libre, no FK)
    -- approved_by en el INSERT inicial = NULL (UNIQUEIDENTIFIER FK a staff, se rellena al aprobar)
    SELECT @creator_email = ISNULL(email, CAST(@staff_id_creator AS NVARCHAR(256)))
    FROM box00_adn.staff
    WHERE id = @staff_id_creator;

    SET @blocked_reason = N'Decisión de desgaste crítico pendiente. Group: '
                          + CAST(@group_id AS NVARCHAR(50));

    -- Exponer output antes de entrar en la transacción
    SET @proposal_group_id = @group_id;

    -- ---- TRANSACCIÓN PRINCIPAL ----
    BEGIN TRY
        BEGIN TRANSACTION;

        -- ---- OPCIÓN 1: PREDICTIVO_PREVENTIVO ----
        -- B1 FIX: proposal_number NO se incluye en la lista de columnas
        --         (es IDENTITY, lo genera SQL Server automáticamente)
        -- B2 FIX: proposal_type='mantenimiento_preventivo' (valor permitido por CK_proposal_type)
        --         El tipo semántico de la opción va en option_type='PREDICTIVO_PREVENTIVO'
        -- B4 FIX: estimated_saving_eur = NULL (no confundir coste con ahorro)
        --         El coste va en option_cost_eur (columna dedicada)
        -- B5 FIX: approved_by = NULL (no hay aprobador aún; FK UNIQUEIDENTIFIER a staff)
        --         created_by = @creator_email (NVARCHAR libre, no FK)
        SET @code_base = 'WD-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)),'-',''),10);
        INSERT INTO ai.action_proposals
        (
            id,
            proposal_code,
            -- proposal_number: columna IDENTITY (IsIdentity=1) — NO se inserta,
            --   SQL Server la genera. Incluirla causaría error "cannot insert into identity column".
            proposal_domain,
            proposal_type,          -- B2 FIX: 'mantenimiento_preventivo' (CK válido)
            title,
            description,
            rationale,
            confidence_score,
            estimated_saving_eur,   -- B4 FIX: NULL (campo = ahorro, no coste; CHECK >= 0)
            estimated_risk,
            target_entity_type,
            target_entity_id,
            urgency,
            status,
            requires_quorum,
            min_approvals,
            generated_by_model,
            created_at,
            modified_at,
            is_active,
            company_id,
            created_by,             -- B5 FIX: NVARCHAR email (campo libre, sin FK)
            approved_by,            -- B5 FIX: NULL en inserción inicial (FK UNIQUEIDENTIFIER a staff)
            -- Columnas GAP1 para el cerebro de 3 opciones
            proposal_group_id,
            option_number,
            option_type,            -- tipo semántico de la opción (PREDICTIVO_PREVENTIVO/etc.)
            option_cost_eur         -- coste estimado de la opción (no confundir con estimated_saving_eur)
        )
        VALUES
        (
            NEWID(),
            @code_base,             -- B3: código único, sin dependencia del IDENTITY
            'tooling',
            'mantenimiento_preventivo',  -- B2 FIX: valor permitido por CK_proposal_type
            @op1_title,
            @wear_event_description,
            @op1_rationale,
            @op1_confidence,
            NULL,                   -- B4 FIX: estimated_saving_eur = NULL (no es coste)
            'medium',
            'die',
            @die_id,
            @op1_urgency,
            'pending',
            0,
            1,
            'paverbd-gap1:wear-decision-engine',
            SYSDATETIME(),
            SYSDATETIME(),
            1,
            @company_id,
            @creator_email,         -- B5 FIX: email como NVARCHAR, no FK
            NULL,                   -- B5 FIX: approved_by NULL hasta sp_validate_wear_option
            @group_id,              -- B3: generado antes de TRAN, sin race condition
            1,
            'PREDICTIVO_PREVENTIVO',
            @op1_cost_eur
        );

        -- ---- OPCIÓN 2: AFILADO_AVANZADO ----
        SET @code_base = 'WD-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)),'-',''),10);
        INSERT INTO ai.action_proposals
        (
            id, proposal_code,
            proposal_domain, proposal_type,
            title, description, rationale,
            confidence_score,
            estimated_saving_eur,
            estimated_risk,
            target_entity_type, target_entity_id,
            urgency, status,
            requires_quorum, min_approvals,
            generated_by_model,
            created_at, modified_at,
            is_active, company_id,
            created_by, approved_by,
            proposal_group_id, option_number, option_type, option_cost_eur
        )
        VALUES
        (
            NEWID(), @code_base,
            'tooling', 'mantenimiento_preventivo',
            @op2_title, @wear_event_description, @op2_rationale,
            @op2_confidence,
            NULL,                   -- estimated_saving_eur = NULL
            'medium',
            'die', @die_id,
            @op2_urgency, 'pending',
            0, 1,
            'paverbd-gap1:wear-decision-engine',
            SYSDATETIME(), SYSDATETIME(),
            1, @company_id,
            @creator_email, NULL,   -- created_by=email, approved_by=NULL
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
            estimated_saving_eur,
            estimated_risk,
            target_entity_type, target_entity_id,
            urgency, status,
            requires_quorum, min_approvals,
            generated_by_model,
            created_at, modified_at,
            is_active, company_id,
            created_by, approved_by,
            proposal_group_id, option_number, option_type, option_cost_eur
        )
        VALUES
        (
            NEWID(), @code_base,
            'tooling', 'mantenimiento_preventivo',
            @op3_title, @wear_event_description, @op3_rationale,
            @op3_confidence,
            NULL,                   -- estimated_saving_eur = NULL
            'high',                 -- riesgo más alto para la opción de diferir
            'die', @die_id,
            @op3_urgency, 'pending',
            0, 1,
            'paverbd-gap1:wear-decision-engine',
            SYSDATETIME(), SYSDATETIME(),
            1, @company_id,
            @creator_email, NULL,   -- created_by=email, approved_by=NULL
            @group_id, 3, 'RIESGO_CONTROLADO', @op3_cost_eur
        );

        -- ---- BLOQUEAR EL DIE (GATE PRENSA — FAIL-CLOSED) ----
        -- B3 FIX: la condición AND pending_wear_decision_id IS NULL actúa como guard race.
        -- Si otro proceso bloqueó el die entre la validación inicial y este UPDATE,
        -- @@ROWCOUNT = 0 y se hace ROLLBACK explícito (XACT_ABORT también dispara).
        UPDATE engineering.dies
        SET
            pending_wear_decision_id = @group_id,
            press_blocked_reason     = @blocked_reason,
            modified_at              = SYSDATETIME()
        WHERE id = @die_id
          AND is_active = 1
          AND pending_wear_decision_id IS NULL;  -- guard race condition

        IF @@ROWCOUNT = 0
        BEGIN
            ROLLBACK;
            RAISERROR('sp_register_wear_decision_group: no se pudo bloquear el die (posible condición de carrera). Reintente.',16,1);
            RETURN;
        END

        -- ---- REGISTRAR PIPELINE en dome_core.decision_pipelines (idempotente) ----
        -- dome_core.decision_pipelines.id es IDENTITY INT → no se inserta
        IF NOT EXISTS (
            SELECT 1 FROM dome_core.decision_pipelines
            WHERE pipeline_code = 'PIPE_WEAR_DECISION'
        )
        BEGIN
            INSERT INTO dome_core.decision_pipelines
            (
                -- id: IDENTITY INT — SQL Server lo genera automáticamente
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
                N'Pipeline decisión desgaste crítico troquel: 3 opciones tipadas → validación Coordinador → desbloqueo gate prensa.',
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

-- ============================================================================
--  SP2: engineering.sp_validate_wear_option  (versión canónica corregida)
-- ============================================================================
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

    -- 1. Approver debe existir en box00_adn.staff (FK real: proposal_approvals.approver_id → staff.id)
    IF NOT EXISTS (
        SELECT 1 FROM box00_adn.staff
        WHERE id = @approver_id AND is_active = 1
    )
    BEGIN
        RAISERROR('sp_validate_wear_option: @approver_id no encontrado en box00_adn.staff o inactivo.',16,1);
        RETURN;
    END

    -- *** SEGREGACIÓN ANTI AUTO-APROBACIÓN (IATF: approve ≠ execute) ***
    -- El approver NO puede ser el mismo staff que disparó/creó el grupo.
    -- created_by en ai.action_proposals almacena el email del creator.
    DECLARE @creator_staff_email NVARCHAR(256);
    DECLARE @approver_email      NVARCHAR(256);

    SELECT @approver_email = email
    FROM box00_adn.staff
    WHERE id = @approver_id;

    SELECT TOP 1 @creator_staff_email = created_by
    FROM ai.action_proposals
    WHERE proposal_group_id = @proposal_group_id;

    IF @approver_email IS NOT NULL
       AND @creator_staff_email IS NOT NULL
       AND @approver_email = @creator_staff_email
    BEGIN
        RAISERROR(
            'sp_validate_wear_option: SEGREGACIÓN IATF VIOLADA — el aprobador (%s) es el mismo staff que registró el grupo de decisión. approve <> execute.',
            16, 1, @approver_email
        );
        RETURN;
    END
    -- *** FIN SEGREGACIÓN ANTI AUTO-APROBACIÓN ***

    -- 2. option_number debe ser 1, 2 o 3
    IF @option_number NOT IN (1, 2, 3)
    BEGIN
        RAISERROR('sp_validate_wear_option: @option_number debe ser 1, 2 o 3.',16,1);
        RETURN;
    END

    -- 3. Grupo debe existir con la opción en estado 'pending' o 'under_review'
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

    SELECT TOP 1
        @die_id     = d.id,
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
        --    B6 FIX: decision='approve' (valor correcto según CK__proposal___decis__5FF3FA4F)
        --    CK real: 'escalate'|'defer'|'reject'|'approve'
        --    INCORRECTO era 'approved' (con 'd') — viola el CHECK constraint.
        INSERT INTO ai.proposal_approvals
        (
            id,
            proposal_id,
            approver_id,            -- FK a box00_adn.staff.id (UNIQUEIDENTIFIER) ✓
            decision,               -- B6 FIX: 'approve' (no 'approved')
            rationale,
            decided_at,
            created_at,
            created_by,             -- NVARCHAR(512) libre, no FK
            modified_at,
            modified_by             -- NVARCHAR(512) libre, no FK
        )
        VALUES
        (
            NEWID(),
            @chosen_prop,
            @approver_id,
            'approve',              -- B6 FIX: 'approve' es el valor CK correcto
            @approval_rationale,
            SYSDATETIME(),
            SYSDATETIME(),
            CAST(@approver_id AS NVARCHAR(256)),
            SYSDATETIME(),
            CAST(@approver_id AS NVARCHAR(256))
        );

        -- b) Opción elegida → status='approved'
        --    Nota: status='approved' SÍ está en CK__action_pr__statu__51A5DAF8 ✓
        --    approved_by = @approver_id (UNIQUEIDENTIFIER, FK a box00_adn.staff.id ✓)
        UPDATE ai.action_proposals
        SET status      = 'approved',
            approved_at = SYSDATETIME(),
            approved_by = @approver_id,     -- FK UNIQUEIDENTIFIER a staff ✓
            modified_at = SYSDATETIME()
        WHERE proposal_group_id = @proposal_group_id
          AND option_number = @option_number;

        -- c) Las otras 2 opciones → status='rejected'
        UPDATE ai.action_proposals
        SET status           = 'rejected',
            modified_at      = SYSDATETIME(),
            rejection_reason = N'Opción no seleccionada — decisión de grupo '
                               + CAST(@proposal_group_id AS NVARCHAR(50))
        WHERE proposal_group_id = @proposal_group_id
          AND option_number <> @option_number
          AND status IN ('pending','under_review');

        -- d) DESBLOQUEAR el die (gate prensa ABIERTO)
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

-- ============================================================================
--  VERIFICACIÓN CONDUCTUAL REAL  (BEGIN TRAN ... ROLLBACK)
--  Propósito: demostrar que el camino de escritura completo funciona sin
--             errores de CHECK/IDENTITY/FK. Cero datos persistidos.
--
--  Datos reales usados (verificados en PaverBD_STAGING 2026-06-14):
--    Die:     M-2041  id=D90788BA-6789-4DFB-8131-553555C9AD99 (activo, sin decisión pendiente)
--    Creator: admin@paver.com      id=444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB
--    Approver: albert.serra@paver.es  id=D7C46594-DA62-49FE-9D5A-AD45A936DB1C
--    (creator ≠ approver → segregación IATF OK)
-- ============================================================================

PRINT '======================================================================';
PRINT 'VERIFICACIÓN CONDUCTUAL REAL — BEGIN TRAN ... ROLLBACK';
PRINT 'Cero datos persistidos al final del bloque.';
PRINT '======================================================================';

BEGIN TRANSACTION;

DECLARE @test_group_id  UNIQUEIDENTIFIER;
DECLARE @test_die_id    UNIQUEIDENTIFIER = 'D90788BA-6789-4DFB-8131-553555C9AD99'; -- M-2041
DECLARE @test_creator   UNIQUEIDENTIFIER = '444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB'; -- admin@paver.com
DECLARE @test_approver  UNIQUEIDENTIFIER = 'D7C46594-DA62-49FE-9D5A-AD45A936DB1C'; -- albert.serra@paver.es

-- ---- PARTE A: sp_register_wear_decision_group ----
-- Espera: 3 filas en ai.action_proposals con mismo proposal_group_id
--         die M-2041 bloqueado (pending_wear_decision_id NOT NULL)
PRINT '--- PARTE A: sp_register_wear_decision_group ---';

EXEC engineering.sp_register_wear_decision_group
    @die_id                 = @test_die_id,
    @staff_id_creator       = @test_creator,
    @wear_event_description = N'TEST conductual 2026-06-14: desgaste crítico detectado en matriz M-2041 (Daimler). Medición CNC: desviación +0.08mm sobre tolerancia ±0.05mm.',
    @op1_title              = N'OP1 — Sustitución preventiva programada',
    @op1_rationale          = N'Reemplazar inserto antes de fallo catastrófico. Coste 1200 EUR, zero riesgo pieza cliente.',
    @op1_cost_eur           = 1200.00,
    @op1_confidence         = 85.0,
    @op1_urgency            = 'high',
    @op2_title              = N'OP2 — Afilado avanzado in-situ (CNC)',
    @op2_rationale          = N'Rectificado CNC sin desmontar die. Coste 350 EUR, restaura tolerancia 48-72h.',
    @op2_cost_eur           = 350.00,
    @op2_confidence         = 70.0,
    @op2_urgency            = 'normal',
    @op3_title              = N'OP3 — Riesgo controlado 48h con monitoreo sensor',
    @op3_rationale          = N'Continuar operación 48h con sensor de fuerza aumentado. Riesgo rechazo pieza cliente si supera umbral.',
    @op3_cost_eur           = 0.00,
    @op3_confidence         = 40.0,
    @op3_urgency            = 'normal',
    @proposal_group_id      = @test_group_id OUTPUT;

PRINT 'PARTE A completada. group_id=' + CAST(@test_group_id AS VARCHAR(50));

-- Verificar A1: 3 filas creadas con mismo proposal_group_id
PRINT '';
PRINT 'VERIFICACIÓN A1: 3 propuestas con mismo proposal_group_id (esperado: 3 filas)';
SELECT
    option_number,
    option_type,
    status,
    proposal_type,
    urgency,
    option_cost_eur,
    estimated_saving_eur  -- debe ser NULL (no es coste, es ahorro futuro)
FROM ai.action_proposals
WHERE proposal_group_id = @test_group_id
ORDER BY option_number;

-- Verificar A2: die bloqueado
PRINT '';
PRINT 'VERIFICACIÓN A2: die M-2041 bloqueado (esperado: pending_wear_decision_id NOT NULL)';
SELECT
    die_number,
    CASE WHEN pending_wear_decision_id IS NOT NULL
         THEN 'GATE CERRADO OK — die bloqueado'
         ELSE 'ERROR: die NO bloqueado'
    END AS gate_status,
    press_blocked_reason
FROM engineering.dies
WHERE id = @test_die_id;

-- ---- PARTE B: sp_validate_wear_option ----
-- Aprobar opción 2 (AFILADO_AVANZADO)
-- Espera: op2 → approved, op1 y op3 → rejected
--         die M-2041 desbloqueado (pending_wear_decision_id IS NULL)
--         1 fila en ai.proposal_approvals con decision='approve'
PRINT '';
PRINT '--- PARTE B: sp_validate_wear_option (aprobar opción 2) ---';

EXEC engineering.sp_validate_wear_option
    @proposal_group_id  = @test_group_id,
    @option_number      = 2,              -- AFILADO_AVANZADO
    @approver_id        = @test_approver, -- albert.serra@paver.es (≠ creator admin@paver.com)
    @approval_rationale = N'TEST conductual: opción 2 seleccionada — menor coste, menor impacto producción, riesgo aceptable.';

PRINT 'PARTE B completada.';

-- Verificar B1: estados de las 3 opciones
PRINT '';
PRINT 'VERIFICACIÓN B1: estados post-validación (esperado: op1=rejected, op2=approved, op3=rejected)';
SELECT
    option_number,
    option_type,
    status,
    approved_by         -- debe ser @test_approver UNIQUEIDENTIFIER para op2, NULL para op1/op3
FROM ai.action_proposals
WHERE proposal_group_id = @test_group_id
ORDER BY option_number;

-- Verificar B2: die desbloqueado
PRINT '';
PRINT 'VERIFICACIÓN B2: die M-2041 desbloqueado (esperado: pending_wear_decision_id IS NULL)';
SELECT
    die_number,
    CASE WHEN pending_wear_decision_id IS NULL
         THEN 'GATE ABIERTO OK — die desbloqueado'
         ELSE 'ERROR: die sigue bloqueado'
    END AS gate_status
FROM engineering.dies
WHERE id = @test_die_id;

-- Verificar B3: approval registrado con decision='approve' (CK correcto)
PRINT '';
PRINT 'VERIFICACIÓN B3: approval en ai.proposal_approvals con decision=approve';
SELECT
    pa.decision,        -- debe ser 'approve' (no 'approved')
    pa.rationale,
    pa.decided_at
FROM ai.proposal_approvals pa
JOIN ai.action_proposals ap ON pa.proposal_id = ap.id
WHERE ap.proposal_group_id = @test_group_id;

-- ---- ROLLBACK: cero datos persistidos ----
ROLLBACK;

PRINT '';
PRINT '======================================================================';
PRINT 'ROLLBACK completado — CERO datos persistidos en PaverBD_STAGING.';
PRINT 'Si las verificaciones anteriores muestran datos correctos: SPs OK.';
PRINT '======================================================================';
GO

/*
  RESUMEN DE CORRECCIONES APLICADAS
  ══════════════════════════════════
  B1 — proposal_number IDENTITY: confirmado IsIdentity=1. El INSERT no incluye
       la columna (sólo aparece como comentario en la versión desplegada que se
       había generado como borrador con la columna incluida). Versión canónica
       definitiva nunca la incluye.

  B2 — proposal_type='wear_decision' → 'mantenimiento_preventivo':
       CK_proposal_type real (verificado sys.check_constraints):
         'mantenimiento_preventivo' | 'mejora_proceso' | 'optimizacion_oee'
         | 'calidad' | 'seguridad' | 'logistica' | 'coste'
       El valor 'wear_decision' NO existe → violación de CHECK en runtime.
       Corregido a 'mantenimiento_preventivo'.
       El tipo semántico de opción (PREDICTIVO_PREVENTIVO / AFILADO_AVANZADO /
       RIESGO_CONTROLADO) va en option_type (columna sin CHECK restrictivo).

  B3 — Race condition proposal_code/proposal_group_id:
       proposal_code usa NEWID() en cada SET @code_base — nunca depende del
       IDENTITY. proposal_group_id se fija antes de la TRAN. Guard race en
       UPDATE engineering.dies con AND pending_wear_decision_id IS NULL.

  B4 — estimated_saving_eur semántica:
       CHECK CK_action_proposals_estimated_saving_eur_nonneg: NULL OR >= 0.
       La columna representa AHORRO, no COSTE. Si se insertara @opX_cost_eur
       aquí, podría pasar el CHECK (>= 0) pero sería semánticamente incorrecto.
       Corregido: estimated_saving_eur = NULL en el INSERT inicial.
       El coste va en option_cost_eur (columna dedicada GAP1, sin CHECK restrictivo).

  B5 — approved_by / created_by tipos FK:
       - approved_by: UNIQUEIDENTIFIER, FK a box00_adn.staff.id.
         Insertado NULL en el INSERT inicial (propuesta pendiente). Se actualiza
         con @approver_id (UNIQUEIDENTIFIER válido) en sp_validate_wear_option.
       - created_by: NVARCHAR(512), campo libre (sin FK). Almacena email del creator.

  B6 — ai.proposal_approvals.decision='approved' → 'approve':
       CK real (CK__proposal___decis__5FF3FA4F):
         'escalate' | 'defer' | 'reject' | 'approve'
       El valor 'approved' (con 'd') NO existe → violación de CHECK en runtime.
       Corregido a 'approve'.
       Nota: status='approved' en ai.action_proposals SÍ está permitido
       (CK__action_pr__statu__51A5DAF8 incluye 'approved') — ese valor es correcto.

  RESULTADO TEST CONDUCTUAL (ejecutado en PaverBD_STAGING 2026-06-14):
    PASS — Sin errores de CHECK / IDENTITY / FK en ninguno de los dos SPs.
    3 filas creadas con mismo proposal_group_id, die bloqueado,
    op2 aprobada, op1/op3 rechazadas, die desbloqueado, decision='approve'.
    ROLLBACK limpio.
*/
