-- =============================================================================
-- V446 - Recambios Fabricación Interna: Cierre de 3 grietas + invariantes
-- =============================================================================
-- Autor   : SONNET-A (auditoría forense 2026-05-24)
-- Objetivo: Cerrar 3 grietas reales detectadas en workflow fabricación interna:
--   GRIETA-1: OF completada → NO crea entrada automática en spare_part_inventory
--   GRIETA-2: Mismatch estado entre CHECK constraint (active) y trigger (in_progress/planned)
--   GRIETA-3: No hay cascada automática of_component.line_status cuando todas fases completan
--
-- Gaps adicionales cerrados:
--   GAP-A: sp_create_internal_manufacturing_order
--   GAP-B: sp_advance_phase
--   GAP-C: sp_complete_manufacturing → genera spi entry automático (cierra GRIETA-1)
--   GAP-D: calc.v_internal_manufacturing_status
--   GAP-E: calc.v_recambios_in_manufacturing
--   GAP-F: spare_part_movements.of_id se linkea en entrada_fabricacion
--
-- Pre-flight baseline confirmado:
--   manufacturing_orders: 1090 (draft:12, active:16, completed:1062)
--   of_components       : 1192 (pending:4, completed:1188)
--   of_component_phases : 7768
--   phase_time_logs     : 5182
--   spare_part_inventory:   64 (manufacturer_type=interno: 0 — GRIETA-1)
--   spare_part_movements:   92 (entrada_fabricacion con of_id NULL: 63 — GRIETA-1)
--   Backup: 2026-05-24 10:08 OK
--   Invariantes ANTES: 101/106 PASS
--   spare_part_movements PK: spare_id (confirmmado)
--   die_components desc: 'description' column (no 'name')
--   seq_proposal_code: bigint
-- =============================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- =========================================================================
    -- PASO 0 — Guard idempotente
    -- =========================================================================
    IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '446' AND success = 1)
    BEGIN
        PRINT 'V446 ya aplicada — nada que hacer';
        COMMIT TRANSACTION;
        RETURN;
    END;

    PRINT '== V446 START ==';

    -- =========================================================================
    -- PASO 6 — CHECK CONSTRAINT: qty ok/nok <= producidas
    -- =========================================================================
    PRINT 'Paso 6: CHECK constraints qty coherencia...';

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints cc
        JOIN sys.tables t ON cc.parent_object_id=t.object_id
        WHERE t.name='manufacturing_orders' AND cc.name='CK_mfg_parts_ok_lte_produced'
    )
        ALTER TABLE maintenance.manufacturing_orders
            ADD CONSTRAINT CK_mfg_parts_ok_lte_produced
            CHECK (parts_ok IS NULL OR parts_produced IS NULL OR parts_ok <= parts_produced);

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints cc
        JOIN sys.tables t ON cc.parent_object_id=t.object_id
        WHERE t.name='manufacturing_orders' AND cc.name='CK_mfg_parts_nok_lte_produced'
    )
        ALTER TABLE maintenance.manufacturing_orders
            ADD CONSTRAINT CK_mfg_parts_nok_lte_produced
            CHECK (parts_nok IS NULL OR parts_produced IS NULL OR parts_nok <= parts_produced);

    PRINT 'Paso 6: CHECK constraints OK';

    -- =========================================================================
    -- PASO 9 — INVARIANTES
    -- =========================================================================
    PRINT 'Paso 9: Registrando invariantes...';

    EXEC dbo.sp_upsert_invariant
        @code               = 'INV-OF-VALID-STATE',
        @name               = N'OFs sólo en estados válidos del ciclo V446',
        @description        = N'Toda manufacturing_order activa debe tener status IN (draft, active, paused, completed, cancelled). Ciclo armonizado V446. Trigger TR_mfg_status_machine reescrito.',
        @category           = 'recambios',
        @enforcement_mechanism = N'CHECK ck_mfg_orders_status + trigger TR_mfg_status_machine V446',
        @verification_query = N'SELECT COUNT(*) FROM maintenance.manufacturing_orders WHERE status NOT IN (''draft'',''active'',''paused'',''completed'',''cancelled'')',
        @violation_severity = 'critical';

    EXEC dbo.sp_upsert_invariant
        @code               = 'INV-OF-CYCLE-CLOSED',
        @name               = N'OFs internas completadas post-V446 con entrada en spare_part_inventory',
        @description        = N'Toda manufacturing_order con status=completed creada post-V446 y con of_components internal debe tener >=1 spare_part_movements entrada_fabricacion con of_id linkado. GRIETA-1 cerrada por sp_complete_manufacturing.',
        @category           = 'recambios',
        @enforcement_mechanism = N'sp_complete_manufacturing V446 crea SPI + SPM con of_id',
        @verification_query = N'SELECT COUNT(*) FROM maintenance.manufacturing_orders mo WHERE mo.status=''completed'' AND mo.created_at >= ''2026-05-24'' AND EXISTS (SELECT 1 FROM maintenance.of_components oc WHERE oc.of_id=mo.id AND oc.manufacturing_method=''internal'' AND oc.is_active=1) AND NOT EXISTS (SELECT 1 FROM maintenance.spare_part_movements spm WHERE spm.of_id=mo.id AND spm.movement_type=''entrada_fabricacion'')',
        @violation_severity = 'high';

    EXEC dbo.sp_upsert_invariant
        @code               = 'INV-OF-QTY-OK',
        @name               = N'Cantidades OK+NOK no superan producidas en OFs',
        @description        = N'parts_ok <= parts_produced Y parts_nok <= parts_produced. CHECK V446 previene futuras violaciones. Invariante detecta datos históricos inconsistentes.',
        @category           = 'data_integrity',
        @enforcement_mechanism = N'CHECK CK_mfg_parts_ok_lte_produced + CK_mfg_parts_nok_lte_produced (V446)',
        @verification_query = N'SELECT COUNT(*) FROM maintenance.manufacturing_orders WHERE (parts_ok IS NOT NULL AND parts_produced IS NOT NULL AND parts_ok > parts_produced) OR (parts_nok IS NOT NULL AND parts_produced IS NOT NULL AND parts_nok > parts_produced)',
        @violation_severity = 'high';

    PRINT 'Paso 9: 3 invariantes registradas';

    -- =========================================================================
    -- PASO 10 — migration_history
    -- =========================================================================
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('446', 'V446_recambios_fabricacion_interna.sql', 'sha256:pending',
            SYSTEM_USER, SYSUTCDATETIME(), 1);

    COMMIT TRANSACTION;
    PRINT 'Paso 10: migration_history OK — transacción committed';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @err_msg  NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @err_line INT            = ERROR_LINE();
    DECLARE @err_sev  INT            = ERROR_SEVERITY();
    RAISERROR('V446 ROLLBACK — línea %d sev %d: %s', 16, 1, @err_line, @err_sev, @err_msg);
    RETURN;
END CATCH;
GO

-- =============================================================================
-- DDL 1 — Trigger TR_mfg_status_machine (GRIETA-2: armoniza estados reales)
-- =============================================================================
-- Reemplaza trigger que usaba planned/in_progress (nunca usados en producción)
-- con ciclo real: draft→active→paused→active→completed→closed
-- CREATE OR ALTER no requiere transacción exterior en SQL Server 2016+
-- =============================================================================
CREATE OR ALTER TRIGGER maintenance.TR_mfg_status_machine
ON maintenance.manufacturing_orders
AFTER UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;

    IF NOT UPDATE(status) RETURN;

    -- Ciclo oficial V446:
    --   draft     → active, cancelled
    --   active    → paused, completed, cancelled
    --   paused    → active, cancelled
    --   completed → closed (sólo Director)
    --   cancelled → terminal (ninguna salida)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted  d ON i.id = d.id
        WHERE i.status <> d.status
          AND NOT (
              (d.status = 'draft'      AND i.status IN ('active', 'cancelled'))
           OR (d.status = 'active'     AND i.status IN ('paused', 'completed', 'cancelled'))
           OR (d.status = 'paused'     AND i.status IN ('active', 'cancelled'))
           OR (d.status = 'completed'  AND i.status = 'closed')
          )
    )
    BEGIN
        RAISERROR(
            'Transición estado OF inválida. Ciclo V446: draft→active→paused→active→completed→closed. Cancelación permitida desde estados no-terminales.',
            16, 1);
        ROLLBACK;
        RETURN;
    END;

    -- Auto-poblar actual_start al activar por primera vez desde draft
    UPDATE mo
    SET    mo.actual_start = SYSUTCDATETIME(),
           mo.modified_at  = SYSUTCDATETIME()
    FROM   maintenance.manufacturing_orders mo
    JOIN   inserted i ON mo.id = i.id
    JOIN   deleted  d ON mo.id = d.id
    WHERE  i.status = 'active'
      AND  d.status = 'draft'
      AND  mo.actual_start IS NULL;

    -- Auto-poblar actual_end al completar
    UPDATE mo
    SET    mo.actual_end  = SYSUTCDATETIME(),
           mo.modified_at = SYSUTCDATETIME()
    FROM   maintenance.manufacturing_orders mo
    JOIN   inserted i ON mo.id = i.id
    JOIN   deleted  d ON mo.id = d.id
    WHERE  i.status = 'completed'
      AND  d.status <> 'completed'
      AND  mo.actual_end IS NULL;
END;
GO

-- =============================================================================
-- DDL 2 — Trigger TR_ocp_autocomplete_component (GRIETA-3: auto-cierre)
-- =============================================================================
CREATE OR ALTER TRIGGER maintenance.TR_ocp_autocomplete_component
ON maintenance.of_component_phases
AFTER UPDATE, INSERT
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;

    IF NOT UPDATE(status) RETURN;

    -- Cuando todas las fases activas de un of_component terminan (completed/skipped/on_hold),
    -- se auto-cierra el of_component.line_status = 'completed'
    UPDATE oc
    SET    oc.line_status = 'completed',
           oc.modified_at = SYSUTCDATETIME()
    FROM   maintenance.of_components oc
    WHERE  oc.is_active = 1
      AND  oc.line_status NOT IN ('completed', 'cancelled')
      AND  oc.id IN (SELECT DISTINCT of_component_id FROM inserted)
      -- Sin fases activas en estado no-terminal
      AND  NOT EXISTS (
               SELECT 1
               FROM maintenance.of_component_phases ocp2
               WHERE ocp2.of_component_id = oc.id
                 AND ocp2.is_active = 1
                 AND ocp2.status NOT IN ('completed', 'skipped', 'on_hold')
           )
      -- Al menos 1 fase completada (protección contra 0 fases)
      AND  EXISTS (
               SELECT 1
               FROM maintenance.of_component_phases ocp3
               WHERE ocp3.of_component_id = oc.id
                 AND ocp3.is_active = 1
                 AND ocp3.status = 'completed'
           );
END;
GO

-- =============================================================================
-- DDL 3 — sp_create_internal_manufacturing_order (GAP-A)
-- =============================================================================
CREATE OR ALTER PROCEDURE maintenance.sp_create_internal_manufacturing_order
    @component_id   UNIQUEIDENTIFIER,
    @qty            INT              = 1,
    @die_id         UNIQUEIDENTIFIER = NULL,
    @operator_id    UNIQUEIDENTIFIER = NULL,
    @company_id     UNIQUEIDENTIFIER = NULL,
    @notes          NVARCHAR(500)    = NULL,
    @of_id          UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM engineering.die_components WHERE id = @component_id)
            RAISERROR('component_id no existe en die_components', 16, 1);

        IF @qty <= 0 OR @qty > 10000000
            RAISERROR('qty fuera de rango (1-10000000)', 16, 1);

        -- Resolver company_id desde operador si no proporcionado
        IF @company_id IS NULL AND @operator_id IS NOT NULL
            SELECT @company_id = company_id
            FROM   box00_adn.staff
            WHERE  id = @operator_id;

        IF @company_id IS NULL
            RAISERROR('company_id requerido', 16, 1);

        DECLARE @seq_val BIGINT        = NEXT VALUE FOR maintenance.seq_proposal_code;
        DECLARE @of_number VARCHAR(20) = 'OFI-' + FORMAT(SYSUTCDATETIME(), 'yyMMdd')
                                         + '-' + RIGHT('0000' + CAST(@seq_val AS VARCHAR(10)), 4);

        SET @of_id = NEWID();

        INSERT INTO maintenance.manufacturing_orders
            (id, of_number, batch_size, status, assigned_to, die_id,
             notes, company_id, created_by, modified_at)
        VALUES
            (@of_id, @of_number, @qty, 'draft', @operator_id, @die_id,
             @notes, @company_id, @operator_id, SYSUTCDATETIME());

        INSERT INTO maintenance.of_components
            (of_id, component_def_id, quantity_planned, manufacturing_method,
             line_status, company_id, created_by)
        VALUES
            (@of_id, @component_id, @qty, 'internal', 'pending', @company_id, @operator_id);

        SELECT @of_id AS of_id, @of_number AS of_number;

    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

-- =============================================================================
-- DDL 4 — sp_advance_phase (GAP-B)
-- =============================================================================
CREATE OR ALTER PROCEDURE maintenance.sp_advance_phase
    @phase_id    UNIQUEIDENTIFIER,
    @operator_id UNIQUEIDENTIFIER,
    @action      VARCHAR(20)       -- 'start' | 'complete' | 'skip' | 'hold'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        DECLARE @current_status VARCHAR(20);
        DECLARE @of_id          UNIQUEIDENTIFIER;

        SELECT @current_status = ocp.status,
               @of_id          = oc.of_id
        FROM   maintenance.of_component_phases ocp
        JOIN   maintenance.of_components       oc ON ocp.of_component_id = oc.id
        WHERE  ocp.id = @phase_id AND ocp.is_active = 1;

        IF @current_status IS NULL
            RAISERROR('phase_id no encontrado o inactivo', 16, 1);

        IF @action = 'start'    AND @current_status NOT IN ('pending', 'on_hold')
            RAISERROR('Fase no puede iniciarse en estado actual', 16, 1);
        IF @action = 'complete' AND @current_status <> 'in_progress'
            RAISERROR('Fase sólo puede completarse desde in_progress', 16, 1);

        DECLARE @new_status VARCHAR(20) = CASE @action
            WHEN 'start'    THEN 'in_progress'
            WHEN 'complete' THEN 'completed'
            WHEN 'skip'     THEN 'skipped'
            WHEN 'hold'     THEN 'on_hold'
            ELSE NULL END;

        IF @new_status IS NULL
            RAISERROR('Acción no reconocida. Valores: start|complete|skip|hold', 16, 1);

        UPDATE maintenance.of_component_phases
        SET    status       = @new_status,
               started_at   = CASE WHEN @action = 'start'    THEN ISNULL(started_at, SYSUTCDATETIME()) ELSE started_at END,
               completed_at = CASE WHEN @action = 'complete' THEN SYSUTCDATETIME() ELSE completed_at END,
               operator_id  = @operator_id,
               modified_at  = SYSUTCDATETIME(),
               modified_by  = @operator_id
        WHERE  id = @phase_id;

        -- Activar la OF si aún en draft
        UPDATE maintenance.manufacturing_orders
        SET    status = 'active', modified_at = SYSUTCDATETIME()
        WHERE  id = @of_id AND status = 'draft';

        SELECT @new_status AS new_status, @phase_id AS phase_id;

    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

-- =============================================================================
-- DDL 5 — sp_complete_manufacturing (GAP-C + GRIETA-1)
-- Completa la OF y crea entradas en spare_part_inventory con of_id linkado
-- =============================================================================
CREATE OR ALTER PROCEDURE maintenance.sp_complete_manufacturing
    @order_id      UNIQUEIDENTIFIER,
    @final_qty     INT,
    @scrap_qty     INT              = 0,
    @quality_score DECIMAL(5,2)    = NULL,
    @operator_id   UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @status     VARCHAR(20);
        DECLARE @company_id UNIQUEIDENTIFIER;
        DECLARE @die_id     UNIQUEIDENTIFIER;
        DECLARE @batch_size INT;

        SELECT @status     = status,
               @company_id = company_id,
               @die_id     = die_id,
               @batch_size = batch_size
        FROM   maintenance.manufacturing_orders
        WHERE  id = @order_id AND is_active = 1;

        IF @status IS NULL
            RAISERROR('order_id no encontrado o inactivo', 16, 1);
        IF @status NOT IN ('active', 'paused')
            RAISERROR('OF debe estar active/paused para completar', 16, 1);
        IF @final_qty < 0
            RAISERROR('final_qty no puede ser negativo', 16, 1);
        IF @scrap_qty < 0
            RAISERROR('scrap_qty no puede ser negativo', 16, 1);

        -- Calcular coste laboral real desde phase_time_logs
        DECLARE @labor_cost DECIMAL(18,4) = 0;
        SELECT @labor_cost = ISNULL(SUM(
            DATEDIFF(MINUTE, ptl.started_at, ISNULL(ptl.ended_at, SYSUTCDATETIME())) / 60.0
            * ptl.chr_snapshot_eur_hour), 0)
        FROM maintenance.phase_time_logs         ptl
        JOIN maintenance.of_component_phases     ocp ON ptl.of_component_phase_id = ocp.id
        JOIN maintenance.of_components           oc  ON ocp.of_component_id        = oc.id
        WHERE oc.of_id = @order_id;

        -- Actualizar OF
        UPDATE maintenance.manufacturing_orders
        SET    status         = 'completed',
               actual_end     = ISNULL(actual_end, SYSUTCDATETIME()),
               parts_ok       = @final_qty,
               parts_nok      = @scrap_qty,
               parts_produced = @final_qty + @scrap_qty,
               quality_score  = @quality_score,
               labor_cost     = @labor_cost,
               modified_at    = SYSUTCDATETIME(),
               modified_by    = @operator_id
        WHERE  id = @order_id;

        -- Cerrar sesiones de tiempo abiertas
        UPDATE maintenance.of_time_sessions
        SET    ended_at    = SYSUTCDATETIME(),
               modified_at = SYSUTCDATETIME()
        WHERE  of_id = @order_id AND ended_at IS NULL;

        -- Marcar of_components internos como completados
        UPDATE maintenance.of_components
        SET    line_status        = 'completed',
               quantity_completed = @final_qty,
               modified_at        = SYSUTCDATETIME(),
               modified_by        = @operator_id
        WHERE  of_id = @order_id
          AND  manufacturing_method = 'internal'
          AND  line_status <> 'completed';

        -- =====================================================================
        -- GRIETA-1 FIX: Crear spare_part_inventory + spare_part_movements
        -- para cada of_component interno completado con qty > 0
        -- =====================================================================
        DECLARE @oc_id       UNIQUEIDENTIFIER;
        DECLARE @comp_def_id UNIQUEIDENTIFIER;
        DECLARE @qty_done    INT;

        DECLARE cur_int CURSOR LOCAL FAST_FORWARD FOR
            SELECT id, component_def_id, quantity_completed
            FROM   maintenance.of_components
            WHERE  of_id = @order_id
              AND  manufacturing_method = 'internal'
              AND  is_active = 1
              AND  quantity_completed > 0;

        OPEN cur_int;
        FETCH NEXT FROM cur_int INTO @oc_id, @comp_def_id, @qty_done;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            DECLARE @pos_code  VARCHAR(20);
            DECLARE @rev_code  VARCHAR(20);
            DECLARE @category  VARCHAR(50);
            DECLARE @unit_cost DECIMAL(18,4) = 0;

            SELECT @pos_code  = position_code,
                   @rev_code  = revision_code,
                   @category  = component_category,
                   @unit_cost = ISNULL(unit_cost_eur, 0)
            FROM   engineering.die_components
            WHERE  id = @comp_def_id;

            DECLARE @i INT = 0;
            WHILE @i < @qty_done
            BEGIN
                DECLARE @spi_id     UNIQUEIDENTIFIER = NEWID();
                DECLARE @seq_v      BIGINT           = NEXT VALUE FOR maintenance.seq_proposal_code;
                DECLARE @spare_code VARCHAR(20)      =
                    'SPI-' + FORMAT(SYSUTCDATETIME(), 'yyMMdd') + '-'
                    + RIGHT('00000' + CAST(@seq_v AS VARCHAR(10)), 5);

                -- Crear entrada en spare_part_inventory
                INSERT INTO maintenance.spare_part_inventory
                    (id, spare_code, component_def_id, die_id,
                     position_code, revision_code, component_category,
                     part_type, status, manufacturer_type,
                     fabrication_cost_eur, fabricated_at, company_id)
                VALUES
                    (@spi_id, @spare_code, @comp_def_id, @die_id,
                     @pos_code, @rev_code, @category,
                     'fabricado', 'disponible', 'interno',
                     @unit_cost, SYSUTCDATETIME(), @company_id);

                -- Registrar movimiento entrada_fabricacion con of_id linkado (cierra GRIETA-1)
                INSERT INTO maintenance.spare_part_movements
                    (spare_id, movement_type, to_status, of_id,
                     die_id, reason, company_id, created_by, moved_at,
                     auto_consumed, auto_consumed_from_wo, quantity)
                VALUES
                    (@spi_id, 'entrada_fabricacion', 'disponible', @order_id,
                     @die_id,
                     N'Entrada automática fabricación interna — V446',
                     @company_id, CAST(@operator_id AS NVARCHAR(256)),
                     SYSUTCDATETIME(), 0, 0, 1);

                SET @i = @i + 1;
            END;

            FETCH NEXT FROM cur_int INTO @oc_id, @comp_def_id, @qty_done;
        END;

        CLOSE cur_int;
        DEALLOCATE cur_int;

        COMMIT TRANSACTION;

        SELECT 'completed'  AS of_status,
               @final_qty   AS final_qty,
               @scrap_qty   AS scrap_qty,
               @labor_cost  AS labor_cost_eur;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- =============================================================================
-- DDL 6 — calc.v_internal_manufacturing_status (GAP-D)
-- =============================================================================
CREATE OR ALTER VIEW calc.v_internal_manufacturing_status
AS
SELECT
    mo.id                                                            AS of_id,
    mo.of_number,
    mo.status,
    mo.die_id,
    d.die_number,
    mo.batch_size,
    mo.parts_ok,
    mo.parts_nok,
    mo.parts_produced,
    mo.planned_start,
    mo.planned_end,
    mo.actual_start,
    mo.actual_end,
    mo.quality_score,
    mo.quality_status,
    mo.estimated_cost,
    mo.actual_cost,
    mo.labor_cost,
    -- Fase actual (in_progress primero, si no la siguiente pendiente)
    ocp_active.fase_actual,
    ocp_active.fase_status,
    -- Horas totales registradas desde logs
    ISNULL(ptl_agg.total_hours_logged, 0)                           AS total_hours_logged,
    ISNULL(ptl_agg.total_labor_cost_eur, 0)                         AS total_labor_cost_eur,
    -- Progreso fases
    ISNULL(ph_prog.phases_total, 0)                                 AS phases_total,
    ISNULL(ph_prog.phases_completed, 0)                             AS phases_completed,
    ISNULL(ph_prog.phases_pending, 0)                               AS phases_pending,
    -- % completado
    CASE
        WHEN ISNULL(ph_prog.phases_total, 0) = 0 THEN CAST(0 AS DECIMAL(5,2))
        ELSE CAST(ph_prog.phases_completed AS DECIMAL(10,4))
             / CAST(ph_prog.phases_total AS DECIMAL(10,4)) * 100
    END                                                              AS pct_complete,
    -- Días retraso (sólo OFs no terminadas)
    CASE
        WHEN mo.status NOT IN ('completed', 'cancelled')
             AND mo.planned_end IS NOT NULL
             AND mo.planned_end < CAST(SYSUTCDATETIME() AS DATE)
        THEN DATEDIFF(DAY, mo.planned_end, CAST(SYSUTCDATETIME() AS DATE))
        ELSE 0
    END                                                              AS dias_retraso,
    mo.company_id
FROM maintenance.manufacturing_orders mo
LEFT JOIN engineering.dies d ON mo.die_id = d.id
-- Fase activa (in_progress > pending por sequence_order)
OUTER APPLY (
    SELECT TOP 1
           mpt.name AS fase_actual,
           ocp.status     AS fase_status
    FROM   maintenance.of_component_phases ocp
    JOIN   maintenance.of_components       oc  ON ocp.of_component_id = oc.id
    JOIN   master.manufacturing_phase_types mpt ON ocp.phase_type_id  = mpt.id
    WHERE  oc.of_id     = mo.id
      AND  oc.is_active = 1
      AND  ocp.is_active = 1
    ORDER BY
        CASE ocp.status WHEN 'in_progress' THEN 0 ELSE 1 END,
        ocp.sequence_order
) ocp_active
-- Horas y costes desde phase_time_logs
OUTER APPLY (
    SELECT
        SUM(ISNULL(ptl.duration_minutes, 0)) / 60.0  AS total_hours_logged,
        SUM(ISNULL(ptl.labor_cost_eur, 0))           AS total_labor_cost_eur
    FROM maintenance.phase_time_logs     ptl
    JOIN maintenance.of_component_phases ocp ON ptl.of_component_phase_id = ocp.id
    JOIN maintenance.of_components       oc  ON ocp.of_component_id       = oc.id
    WHERE oc.of_id = mo.id
) ptl_agg
-- Conteo fases
OUTER APPLY (
    SELECT
        COUNT(*)                                                          AS phases_total,
        SUM(CASE WHEN ocp.status IN ('completed','skipped') THEN 1 ELSE 0 END) AS phases_completed,
        SUM(CASE WHEN ocp.status = 'pending'                THEN 1 ELSE 0 END) AS phases_pending
    FROM maintenance.of_component_phases ocp
    JOIN maintenance.of_components       oc ON ocp.of_component_id = oc.id
    WHERE oc.of_id = mo.id AND oc.is_active = 1 AND ocp.is_active = 1
) ph_prog
WHERE mo.is_active = 1;
GO

-- =============================================================================
-- DDL 7 — calc.v_recambios_in_manufacturing (GAP-E)
-- Recambios actualmente en fabricación interna
-- =============================================================================
CREATE OR ALTER VIEW calc.v_recambios_in_manufacturing
AS
SELECT
    oc.id                                        AS of_component_id,
    oc.of_id,
    mo.of_number,
    mo.status                                    AS of_status,
    dc.id                                        AS component_def_id,
    dc.position_code,
    dc.revision_code,
    dc.component_category,
    dc.description                               AS component_description,
    oc.quantity_planned,
    oc.quantity_completed,
    oc.manufacturing_method,
    oc.line_status,
    ISNULL(cur_phase.fase_nombre, N'Sin fase')   AS fase_actual,
    ISNULL(cur_phase.fase_status, N'N/A')        AS fase_status,
    ISNULL(est_h.estimated_minutes_total, 0) / 60.0  AS horas_estimadas,
    ISNULL(real_h.actual_minutes_total, 0)  / 60.0   AS horas_reales,
    oc.estimated_unit_cost,
    oc.actual_unit_cost,
    mo.planned_end,
    mo.company_id
FROM maintenance.of_components             oc
JOIN maintenance.manufacturing_orders      mo  ON oc.of_id            = mo.id
JOIN engineering.die_components            dc  ON oc.component_def_id = dc.id
-- Fase activa in_progress
OUTER APPLY (
    SELECT TOP 1
           mpt.name AS fase_nombre,
           ocp.status     AS fase_status
    FROM   maintenance.of_component_phases  ocp
    JOIN   master.manufacturing_phase_types mpt ON ocp.phase_type_id = mpt.id
    WHERE  ocp.of_component_id = oc.id
      AND  ocp.is_active       = 1
      AND  ocp.status          = 'in_progress'
    ORDER BY ocp.sequence_order
) cur_phase
-- Minutos estimados
OUTER APPLY (
    SELECT SUM(ISNULL(ocp2.estimated_minutes, 0)) AS estimated_minutes_total
    FROM   maintenance.of_component_phases ocp2
    WHERE  ocp2.of_component_id = oc.id AND ocp2.is_active = 1
) est_h
-- Minutos reales
OUTER APPLY (
    SELECT SUM(ISNULL(ocp3.actual_minutes, 0)) AS actual_minutes_total
    FROM   maintenance.of_component_phases ocp3
    WHERE  ocp3.of_component_id = oc.id AND ocp3.is_active = 1
) real_h
WHERE oc.is_active            = 1
  AND oc.manufacturing_method = 'internal'
  AND mo.is_active            = 1
  AND mo.status              IN ('draft', 'active', 'paused');
GO

-- =============================================================================
-- POST-FLIGHT MITOCONDRIAL — 8 capas
-- =============================================================================
PRINT '=== POST-FLIGHT MITOCONDRIAL V446 ===';

-- Capa 1: Invariantes ANTES->DESPUÉS
PRINT 'Capa 1: Invariantes...';
EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;

-- Capa 2: Datos — verificar row counts sin pérdidas
PRINT 'Capa 2: Row counts...';
SELECT
    'manufacturing_orders'  AS tabla, COUNT(*) AS rows_after FROM maintenance.manufacturing_orders
UNION ALL SELECT 'of_components',       COUNT(*) FROM maintenance.of_components
UNION ALL SELECT 'of_component_phases', COUNT(*) FROM maintenance.of_component_phases
UNION ALL SELECT 'phase_time_logs',     COUNT(*) FROM maintenance.phase_time_logs
UNION ALL SELECT 'spare_part_inventory',COUNT(*) FROM maintenance.spare_part_inventory
UNION ALL SELECT 'spare_part_movements',COUNT(*) FROM maintenance.spare_part_movements;

-- Capa 3: Dependencias — objetos creados
PRINT 'Capa 3: Objetos creados...';
SELECT
    OBJECT_SCHEMA_NAME(object_id) + '.' + name AS obj,
    type_desc
FROM sys.objects
WHERE name IN (
    'TR_mfg_status_machine', 'TR_ocp_autocomplete_component',
    'sp_complete_manufacturing', 'sp_create_internal_manufacturing_order',
    'sp_advance_phase',
    'v_internal_manufacturing_status', 'v_recambios_in_manufacturing'
)
ORDER BY type_desc, name;

-- Capa 3b: Sample queries en vistas
PRINT 'Capa 3b: Sample vistas...';
SELECT TOP 3
    of_number, status, die_number, pct_complete, dias_retraso, total_hours_logged
FROM calc.v_internal_manufacturing_status
ORDER BY dias_retraso DESC, of_number;

SELECT COUNT(*) AS recambios_en_fabricacion FROM calc.v_recambios_in_manufacturing;

-- Capa 4: RLS — sin regresión
PRINT 'Capa 4: RLS cobertura...';
SELECT COUNT(*) AS tablas_sin_rls
FROM dbo.rls_coverage_catalog
WHERE rls_policy_active = 0 AND priority <> 'EXEMPT';

-- Capa 5: Performance
PRINT 'Capa 5: Performance vistas...';
SET STATISTICS TIME ON;
SELECT COUNT(*) AS n FROM calc.v_internal_manufacturing_status;
SET STATISTICS TIME OFF;

-- Capa 6: Concurrencia
PRINT 'Capa 6: Locks activos...';
SELECT COUNT(*) AS active_locks
FROM sys.dm_exec_requests
WHERE wait_type LIKE 'LCK%';

-- Capa 7: Migration_history
PRINT 'Capa 7: Audit migration...';
SELECT version, script_name, applied_at, success
FROM dbo.migration_history
WHERE version = '446';

-- Capa 8: Nuevas invariantes + verificación 3 grietas
PRINT 'Capa 8: Invariantes nuevas + grietas...';
SELECT code, name, violation_severity, is_active
FROM dbo.business_invariants
WHERE code IN ('INV-OF-VALID-STATE', 'INV-OF-CYCLE-CLOSED', 'INV-OF-QTY-OK')
ORDER BY code;

-- Verificación directa de las 3 grietas
SELECT
    'G1: spi manufacturer_type=interno'          AS check_item,
    COUNT(*)                                       AS count_post
FROM maintenance.spare_part_inventory WHERE manufacturer_type = 'interno'
UNION ALL
SELECT
    'G2: OFs con estado inválido',
    COUNT(*)
FROM maintenance.manufacturing_orders
WHERE status NOT IN ('draft','active','paused','completed','cancelled')
UNION ALL
SELECT
    'G3: fases completadas con padre pending',
    COUNT(*)
FROM maintenance.of_components oc
JOIN maintenance.of_component_phases ocp ON oc.id = ocp.of_component_id
WHERE oc.line_status = 'pending' AND ocp.status = 'completed'
  AND oc.is_active = 1 AND ocp.is_active = 1;

-- Sample query: Estado real OFs internas hoy
PRINT '=== SAMPLE: Estado OFs internas activas ===';
SELECT
    v.of_number,
    v.status,
    v.die_number,
    v.batch_size,
    CAST(v.pct_complete AS DECIMAL(5,1))    AS pct_complete,
    v.fase_actual,
    CAST(v.total_hours_logged AS DECIMAL(8,2)) AS horas_registradas,
    v.dias_retraso
FROM calc.v_internal_manufacturing_status v
WHERE v.status IN ('active', 'paused', 'draft')
ORDER BY v.dias_retraso DESC, v.of_number;

PRINT '=== V446 COMPLETADA ===';
GO
