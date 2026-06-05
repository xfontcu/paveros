-- ============================================================================
-- MIGRATION V237: NEXUS LAYER — Caja Nexus de los 3 niveles fractales
-- Date: 2026-05-09
-- Purpose: Implementar la Caja Nexus (motor logico, balanceador de carga,
--          enrutador de tareas) en los 3 niveles que define la Biblia:
--          Nivel 1 (Departamento), Nivel 2 (Empresa), Nivel 3 (Hub Central).
--          Sustituye nexus.dead_letter_queue actual (anemico) por una
--          arquitectura de colas jerarquica con priorizacion.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V237: NEXUS LAYER (Caja Nexus de los 3 niveles fractales)';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: nexus.department_queues — Nivel 1 (micro-cola tactica)
-- ============================================================================

BEGIN TRY
    IF OBJECT_ID('nexus.department_queues', 'U') IS NULL
    BEGIN
        CREATE TABLE nexus.department_queues (
            id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_dq_id DEFAULT NEWSEQUENTIALID(),
            department_id       UNIQUEIDENTIFIER NOT NULL,
            company_id          UNIQUEIDENTIFIER NOT NULL,
            task_type           NVARCHAR(50)     NOT NULL,
            entity_type         NVARCHAR(50)     NULL,
            entity_id           UNIQUEIDENTIFIER NULL,
            assigned_to         UNIQUEIDENTIFIER NULL,
            machine_id          UNIQUEIDENTIFIER NULL,
            priority            INT              NOT NULL CONSTRAINT DF_dq_priority DEFAULT 5,
            status              NVARCHAR(20)     NOT NULL CONSTRAINT DF_dq_status DEFAULT 'pending',
            payload_json        NVARCHAR(MAX)    NULL,
            error_message       NVARCHAR(MAX)    NULL,
            retry_count         INT              NOT NULL CONSTRAINT DF_dq_retry DEFAULT 0,
            scheduled_for       DATETIME2        NULL,
            created_at          DATETIME2        NOT NULL CONSTRAINT DF_dq_created DEFAULT SYSUTCDATETIME(),
            picked_at           DATETIME2        NULL,
            completed_at        DATETIME2        NULL,
            CONSTRAINT PK_department_queues PRIMARY KEY (id),
            CONSTRAINT FK_dq_department FOREIGN KEY (department_id) REFERENCES master.departments(id),
            CONSTRAINT FK_dq_company    FOREIGN KEY (company_id)    REFERENCES box00_adn.companies(id),
            CONSTRAINT FK_dq_assigned   FOREIGN KEY (assigned_to)   REFERENCES box00_adn.staff(id),
            CONSTRAINT FK_dq_machine    FOREIGN KEY (machine_id)    REFERENCES master.machines(id),
            CONSTRAINT CK_dq_priority   CHECK (priority BETWEEN 1 AND 9),
            CONSTRAINT CK_dq_status     CHECK (status IN ('pending','processing','done','failed','cancelled','escalated'))
        );

        CREATE INDEX IX_dq_pending ON nexus.department_queues(department_id, priority, created_at)
            WHERE status = 'pending';
        CREATE INDEX IX_dq_company ON nexus.department_queues(company_id, status);

        PRINT '  [OK] nexus.department_queues creada (Nivel 1).';
    END
    ELSE
        PRINT '  [SKIP] nexus.department_queues ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 2: nexus.company_queues — Nivel 2 (cola de empresa con balanceo)
-- ============================================================================

BEGIN TRY
    IF OBJECT_ID('nexus.company_queues', 'U') IS NULL
    BEGIN
        CREATE TABLE nexus.company_queues (
            id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_cq_id DEFAULT NEWSEQUENTIALID(),
            company_id          UNIQUEIDENTIFIER NOT NULL,
            originating_dept_id UNIQUEIDENTIFIER NULL,
            target_dept_id      UNIQUEIDENTIFIER NULL,
            task_type           NVARCHAR(50)     NOT NULL,
            entity_type         NVARCHAR(50)     NULL,
            entity_id           UNIQUEIDENTIFIER NULL,
            priority            INT              NOT NULL CONSTRAINT DF_cq_priority DEFAULT 5,
            status              NVARCHAR(20)     NOT NULL CONSTRAINT DF_cq_status DEFAULT 'pending',
            bottleneck_detected BIT              NOT NULL CONSTRAINT DF_cq_bottle DEFAULT 0,
            payload_json        NVARCHAR(MAX)    NULL,
            cost_of_delay_eur   DECIMAL(12,2)    NULL,
            created_at          DATETIME2        NOT NULL CONSTRAINT DF_cq_created DEFAULT SYSUTCDATETIME(),
            resolved_at         DATETIME2        NULL,
            CONSTRAINT PK_company_queues PRIMARY KEY (id),
            CONSTRAINT FK_cq_company       FOREIGN KEY (company_id)          REFERENCES box00_adn.companies(id),
            CONSTRAINT FK_cq_orig_dept     FOREIGN KEY (originating_dept_id) REFERENCES master.departments(id),
            CONSTRAINT FK_cq_target_dept   FOREIGN KEY (target_dept_id)      REFERENCES master.departments(id),
            CONSTRAINT CK_cq_priority      CHECK (priority BETWEEN 1 AND 9),
            CONSTRAINT CK_cq_status        CHECK (status IN ('pending','balancing','transferred','resolved','escalated','cancelled'))
        );

        CREATE INDEX IX_cq_company_pending ON nexus.company_queues(company_id, priority, created_at)
            WHERE status IN ('pending','balancing');
        CREATE INDEX IX_cq_bottleneck ON nexus.company_queues(company_id) WHERE bottleneck_detected = 1;

        PRINT '  [OK] nexus.company_queues creada (Nivel 2).';
    END
    ELSE
        PRINT '  [SKIP] nexus.company_queues ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 2: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 3: nexus.global_priority_queue — Nivel 3 (orquestador holding)
-- ============================================================================

BEGIN TRY
    IF OBJECT_ID('nexus.global_priority_queue', 'U') IS NULL
    BEGIN
        CREATE TABLE nexus.global_priority_queue (
            id                       UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_gq_id DEFAULT NEWSEQUENTIALID(),
            originating_company_id   UNIQUEIDENTIFIER NOT NULL,
            target_company_id        UNIQUEIDENTIFIER NULL,
            hub_target               NVARCHAR(50)     NULL,
            task_type                NVARCHAR(50)     NOT NULL,
            entity_type              NVARCHAR(50)     NULL,
            entity_id                UNIQUEIDENTIFIER NULL,
            global_priority          INT              NOT NULL CONSTRAINT DF_gq_priority DEFAULT 5,
            status                   NVARCHAR(20)     NOT NULL CONSTRAINT DF_gq_status DEFAULT 'pending',
            stoppage_cost_eur_hour   DECIMAL(12,2)    NULL,
            margin_eur               DECIMAL(12,2)    NULL,
            score                    DECIMAL(18,4)    NULL,
            payload_json             NVARCHAR(MAX)    NULL,
            created_at               DATETIME2        NOT NULL CONSTRAINT DF_gq_created DEFAULT SYSUTCDATETIME(),
            scored_at                DATETIME2        NULL,
            assigned_at              DATETIME2        NULL,
            resolved_at              DATETIME2        NULL,
            CONSTRAINT PK_global_priority_queue PRIMARY KEY (id),
            CONSTRAINT FK_gq_orig_company   FOREIGN KEY (originating_company_id) REFERENCES box00_adn.companies(id),
            CONSTRAINT FK_gq_target_company FOREIGN KEY (target_company_id)      REFERENCES box00_adn.companies(id),
            CONSTRAINT CK_gq_priority       CHECK (global_priority BETWEEN 1 AND 9),
            CONSTRAINT CK_gq_status         CHECK (status IN ('pending','scoring','assigned','processing','resolved','escalated','cancelled')),
            CONSTRAINT CK_gq_hub            CHECK (hub_target IS NULL OR hub_target IN ('matriceria','gesim','ofertas','soporte_tecnico'))
        );

        CREATE INDEX IX_gq_pending ON nexus.global_priority_queue(global_priority DESC, created_at)
            WHERE status IN ('pending','scoring');
        CREATE INDEX IX_gq_score ON nexus.global_priority_queue(score DESC) WHERE status = 'pending';

        PRINT '  [OK] nexus.global_priority_queue creada (Nivel 3).';
    END
    ELSE
        PRINT '  [SKIP] nexus.global_priority_queue ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 4: SP nexus.sp_enqueue_task — encolar a Nivel 1
-- ============================================================================

CREATE OR ALTER PROCEDURE nexus.sp_enqueue_task
    @department_id  UNIQUEIDENTIFIER,
    @task_type      NVARCHAR(50),
    @entity_type    NVARCHAR(50)     = NULL,
    @entity_id      UNIQUEIDENTIFIER = NULL,
    @priority       INT              = 5,
    @payload_json   NVARCHAR(MAX)    = NULL,
    @assigned_to    UNIQUEIDENTIFIER = NULL,
    @machine_id     UNIQUEIDENTIFIER = NULL,
    @scheduled_for  DATETIME2        = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id UNIQUEIDENTIFIER = (
        SELECT company_id FROM master.departments WHERE id = @department_id
    );

    IF @company_id IS NULL
    BEGIN
        DECLARE @msg_no_dept NVARCHAR(200) = N'sp_enqueue_task: department_id no valido';
        RAISERROR(@msg_no_dept, 16, 1);
        RETURN;
    END

    INSERT INTO nexus.department_queues
        (department_id, company_id, task_type, entity_type, entity_id,
         assigned_to, machine_id, priority, payload_json, scheduled_for)
    VALUES
        (@department_id, @company_id, @task_type, @entity_type, @entity_id,
         @assigned_to, @machine_id, @priority, @payload_json, @scheduled_for);

    SELECT SCOPE_IDENTITY() AS dummy_id, @@ROWCOUNT AS rows_inserted;
END;
GO

PRINT '  [OK] SP nexus.sp_enqueue_task creado.';
GO

-- ============================================================================
-- BLOQUE 5: SP nexus.sp_get_next_task — obtener siguiente tarea pendiente
-- ============================================================================

CREATE OR ALTER PROCEDURE nexus.sp_get_next_task
    @department_id  UNIQUEIDENTIFIER,
    @worker_id      UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @task_id UNIQUEIDENTIFIER;

    BEGIN TRANSACTION;

    -- Bloquear la primera tarea pendiente con mayor prioridad
    SELECT TOP 1 @task_id = id
    FROM nexus.department_queues WITH (UPDLOCK, READPAST, ROWLOCK)
    WHERE department_id = @department_id
      AND status = 'pending'
      AND (scheduled_for IS NULL OR scheduled_for <= SYSUTCDATETIME())
    ORDER BY priority ASC, created_at ASC;

    IF @task_id IS NOT NULL
    BEGIN
        UPDATE nexus.department_queues
        SET status = 'processing',
            picked_at = SYSUTCDATETIME(),
            assigned_to = ISNULL(@worker_id, assigned_to)
        WHERE id = @task_id;
    END

    COMMIT TRANSACTION;

    SELECT * FROM nexus.department_queues WHERE id = @task_id;
END;
GO

PRINT '  [OK] SP nexus.sp_get_next_task creado.';
GO

-- ============================================================================
-- BLOQUE 6: SP nexus.sp_detect_bottleneck_and_balance — Nivel 2
-- ============================================================================

CREATE OR ALTER PROCEDURE nexus.sp_detect_bottleneck_and_balance
    @company_id  UNIQUEIDENTIFIER,
    @threshold   INT = 20  -- numero de tareas pendientes para considerar cuello de botella
AS
BEGIN
    SET NOCOUNT ON;

    -- Identificar departamentos con cola pendiente excesiva
    ;WITH pendientes AS (
        SELECT
            d.id                AS dept_id,
            d.department_code,
            d.department_type,
            COUNT(q.id)         AS pendientes
        FROM master.departments d
        LEFT JOIN nexus.department_queues q
            ON q.department_id = d.id AND q.status = 'pending'
        WHERE d.company_id = @company_id AND d.is_active = 1
        GROUP BY d.id, d.department_code, d.department_type
    )
    INSERT INTO nexus.company_queues
        (company_id, originating_dept_id, task_type, status,
         bottleneck_detected, priority, payload_json)
    SELECT
        @company_id,
        p.dept_id,
        'BOTTLENECK_BALANCE_REQUEST',
        'pending',
        1,
        2, -- alta prioridad
        CONCAT(N'{"dept_code":"', p.department_code,
               N'","pendientes":', CAST(p.pendientes AS NVARCHAR(10)),
               N',"threshold":', CAST(@threshold AS NVARCHAR(10)), N'}')
    FROM pendientes p
    WHERE p.pendientes >= @threshold
      AND NOT EXISTS (
          SELECT 1 FROM nexus.company_queues cq
          WHERE cq.company_id = @company_id
            AND cq.originating_dept_id = p.dept_id
            AND cq.status IN ('pending','balancing')
            AND cq.task_type = 'BOTTLENECK_BALANCE_REQUEST'
      );

    SELECT @@ROWCOUNT AS bottlenecks_detectados;
END;
GO

PRINT '  [OK] SP nexus.sp_detect_bottleneck_and_balance creado.';
GO

-- ============================================================================
-- BLOQUE 7: SP nexus.sp_orchestrate_global — Nivel 3 (Hub priorización)
-- ============================================================================

CREATE OR ALTER PROCEDURE nexus.sp_orchestrate_global
AS
BEGIN
    SET NOCOUNT ON;

    -- Calcular score = stoppage_cost * priority + margin
    UPDATE nexus.global_priority_queue
    SET
        score = (ISNULL(stoppage_cost_eur_hour, 0) * (10 - global_priority))
              + ISNULL(margin_eur, 0) * 0.1,
        scored_at = SYSUTCDATETIME(),
        status = 'scoring'
    WHERE status = 'pending';

    -- Marcar para procesamiento (top 50 por score)
    ;WITH top_tasks AS (
        SELECT TOP 50 id
        FROM nexus.global_priority_queue
        WHERE status = 'scoring'
        ORDER BY score DESC, created_at ASC
    )
    UPDATE q
    SET status = 'assigned',
        assigned_at = SYSUTCDATETIME()
    FROM nexus.global_priority_queue q
    INNER JOIN top_tasks t ON t.id = q.id;

    SELECT @@ROWCOUNT AS tasks_assigned_to_hub;
END;
GO

PRINT '  [OK] SP nexus.sp_orchestrate_global creado.';
GO

-- ============================================================================
-- BLOQUE 8: Vistas de monitoreo Nexus
-- ============================================================================

CREATE OR ALTER VIEW nexus.v_queue_health
AS
SELECT
    'department' AS nivel,
    CAST(d.id AS NVARCHAR(36)) AS scope_id,
    d.department_code AS scope_code,
    c.name AS company_name,
    SUM(CASE WHEN q.status = 'pending' THEN 1 ELSE 0 END)    AS pendientes,
    SUM(CASE WHEN q.status = 'processing' THEN 1 ELSE 0 END) AS procesando,
    SUM(CASE WHEN q.status = 'failed' THEN 1 ELSE 0 END)     AS fallidas,
    MAX(q.created_at) AS ultima_tarea
FROM master.departments d
LEFT JOIN nexus.department_queues q ON q.department_id = d.id
INNER JOIN box00_adn.companies c ON c.id = d.company_id
WHERE d.is_active = 1
GROUP BY d.id, d.department_code, c.name
UNION ALL
SELECT
    'company',
    CAST(c.id AS NVARCHAR(36)),
    c.name,
    c.name,
    SUM(CASE WHEN cq.status = 'pending' THEN 1 ELSE 0 END),
    SUM(CASE WHEN cq.status = 'balancing' THEN 1 ELSE 0 END),
    SUM(CASE WHEN cq.bottleneck_detected = 1 THEN 1 ELSE 0 END),
    MAX(cq.created_at)
FROM box00_adn.companies c
LEFT JOIN nexus.company_queues cq ON cq.company_id = c.id
WHERE c.is_active = 1
GROUP BY c.id, c.name
UNION ALL
SELECT
    'global',
    'HOLDING',
    'Holding',
    'Paver Group',
    SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END),
    SUM(CASE WHEN status IN ('scoring','assigned','processing') THEN 1 ELSE 0 END),
    SUM(CASE WHEN status = 'escalated' THEN 1 ELSE 0 END),
    MAX(created_at)
FROM nexus.global_priority_queue;
GO

PRINT '  [OK] Vista nexus.v_queue_health creada.';
GO

PRINT '============================================================================';
PRINT 'V237 COMPLETADA — NEXUS LAYER operativa';
PRINT '  Nivel 1: nexus.department_queues + sp_enqueue_task + sp_get_next_task';
PRINT '  Nivel 2: nexus.company_queues + sp_detect_bottleneck_and_balance';
PRINT '  Nivel 3: nexus.global_priority_queue + sp_orchestrate_global';
PRINT '  Vista:   nexus.v_queue_health (health de los 3 niveles)';
PRINT '============================================================================';
GO
