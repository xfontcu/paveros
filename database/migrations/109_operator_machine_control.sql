/*
 * Migration 109 — Multi-Machine Operator Control
 * PaverBD — 2026-03-26
 *
 * Tracks when one operator manages 2+ machines simultaneously.
 * Roles: primary (active work), monitoring (CNC autonomous), secondary (helping).
 * Capacity rules per machine category prevent overloading.
 * Cost allocation splits labor across machines.
 *
 * Experto #7  (Resp. Produccion): seguimiento operarios multi-maquina.
 * Experto #20 (Prensista Senior): control de asignaciones en planta.
 * Experto #11 (Resp. Mantenimiento): disponibilidad maquinas.
 */

SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- ══════════════════════════════════════════════════════════════════════
-- 1. TABLA: production.operator_machine_sessions
-- ══════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'operator_machine_sessions' AND schema_id = SCHEMA_ID('production'))
BEGIN
    CREATE TABLE production.operator_machine_sessions (
        id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id            TINYINT          NOT NULL DEFAULT 1,
        operator_id           UNIQUEIDENTIFIER NOT NULL,
        machine_id            UNIQUEIDENTIFIER NOT NULL,

        -- Assignment type
        role                  VARCHAR(20)      NOT NULL DEFAULT 'primary',

        -- Context
        wo_id                 UNIQUEIDENTIFIER NULL,
        of_id                 UNIQUEIDENTIFIER NULL,
        run_id                UNIQUEIDENTIFIER NULL,

        -- Timing
        started_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        ended_at              DATETIME2        NULL,
        duration_minutes      AS DATEDIFF(MINUTE, started_at, ISNULL(ended_at, SYSUTCDATETIME())),

        -- Cost allocation
        cost_allocation_pct   DECIMAL(5,2)     NOT NULL DEFAULT 100.00,

        is_active             BIT              NOT NULL DEFAULT 1,

        created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        updated_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_operator_machine_sessions PRIMARY KEY (id),
        CONSTRAINT CK_oms_role CHECK (role IN ('primary','monitoring','secondary')),
        CONSTRAINT CK_oms_allocation CHECK (cost_allocation_pct BETWEEN 0.00 AND 100.00),
        CONSTRAINT FK_oms_operator FOREIGN KEY (operator_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_oms_machine  FOREIGN KEY (machine_id)  REFERENCES master.machines(id)
    );

    PRINT '  [+] production.operator_machine_sessions created';
END
ELSE
    PRINT '  [=] production.operator_machine_sessions already exists';

-- Indexes
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_operator_active')
    CREATE NONCLUSTERED INDEX IX_oms_operator_active
        ON production.operator_machine_sessions (operator_id, is_active)
        INCLUDE (machine_id, role, cost_allocation_pct, started_at);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_machine_active')
    CREATE NONCLUSTERED INDEX IX_oms_machine_active
        ON production.operator_machine_sessions (machine_id, is_active)
        INCLUDE (operator_id, role, started_at);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_started_at')
    CREATE NONCLUSTERED INDEX IX_oms_started_at
        ON production.operator_machine_sessions (started_at DESC)
        INCLUDE (operator_id, machine_id, is_active);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_company_active')
    CREATE NONCLUSTERED INDEX IX_oms_company_active
        ON production.operator_machine_sessions (company_id, is_active)
        INCLUDE (operator_id, machine_id);

PRINT '  [+] Indexes on operator_machine_sessions created';


-- ══════════════════════════════════════════════════════════════════════
-- 2. TABLA: production.operator_capacity_rules
-- ══════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'operator_capacity_rules' AND schema_id = SCHEMA_ID('production'))
BEGIN
    CREATE TABLE production.operator_capacity_rules (
        id                              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        machine_category                VARCHAR(50)      NOT NULL,
        max_machines_per_operator       INT              NOT NULL DEFAULT 1,
        allows_monitoring               BIT              NOT NULL DEFAULT 0,
        default_monitoring_allocation_pct DECIMAL(5,2)   NULL DEFAULT 40.00,
        default_primary_allocation_pct  DECIMAL(5,2)     NULL DEFAULT 60.00,
        notes                           NVARCHAR(500)    NULL,
        is_active                       BIT              NOT NULL DEFAULT 1,
        created_at                      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        updated_at                      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_operator_capacity_rules PRIMARY KEY (id),
        CONSTRAINT UQ_ocr_category UNIQUE (machine_category),
        CONSTRAINT CK_ocr_max CHECK (max_machines_per_operator BETWEEN 1 AND 10)
    );

    PRINT '  [+] production.operator_capacity_rules created';
END
ELSE
    PRINT '  [=] production.operator_capacity_rules already exists';


-- ══════════════════════════════════════════════════════════════════════
-- 3. SEED: Capacity Rules
-- ══════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM production.operator_capacity_rules)
BEGIN
    INSERT INTO production.operator_capacity_rules
        (machine_category, max_machines_per_operator, allows_monitoring,
         default_monitoring_allocation_pct, default_primary_allocation_pct, notes)
    VALUES
        ('cnc_mill',          3, 1, 30.00, 70.00, N'CNC fresadora: ciclos largos, operario puede supervisar 3'),
        ('cnc_lathe',         3, 1, 30.00, 70.00, N'CNC torno: similar a fresadora, ciclos largos'),
        ('edm_wire',          2, 1, 40.00, 60.00, N'Electroerosion hilo: proceso lento, max 2'),
        ('edm_sink',          2, 1, 40.00, 60.00, N'Electroerosion penetracion: proceso lento, max 2'),
        ('grinder',           1, 0, NULL,  NULL,   N'Rectificadora: requiere atencion continua'),
        ('press_hydraulic',   1, 0, NULL,  NULL,   N'Prensa hidraulica: requiere operario dedicado'),
        ('press_mechanical',  1, 0, NULL,  NULL,   N'Prensa mecanica: requiere operario dedicado'),
        ('press_servo',       1, 0, NULL,  NULL,   N'Prensa servo: requiere operario dedicado'),
        ('saw',               2, 1, 20.00, 80.00, N'Sierra: cortes largos, puede supervisar 2'),
        ('cmm',               1, 0, NULL,  NULL,   N'CMM Mitutoyo: medicion requiere atencion'),
        ('bench',             1, 0, NULL,  NULL,   N'Banco manual: trabajo manual');

    PRINT '  [+] 11 capacity rules seeded';
END
ELSE
    PRINT '  [=] Capacity rules already seeded';


-- ══════════════════════════════════════════════════════════════════════
-- 4. VIEW: production.v_operator_current_assignments
-- ══════════════════════════════════════════════════════════════════════
EXEC('
CREATE OR ALTER VIEW production.v_operator_current_assignments AS
SELECT
    s.operator_id,
    st.first_name + '' '' + st.last_name AS operator_name,
    st.badge_number,
    oms.company_id,
    COUNT(*)                              AS machine_count,
    STRING_AGG(m.name, '', '')
        WITHIN GROUP (ORDER BY oms.role)  AS machines_list,
    MAX(CASE WHEN oms.role = ''primary'' THEN m.name END) AS primary_machine,
    STRING_AGG(
        CASE WHEN oms.role = ''monitoring'' THEN m.name END, '', ''
    )                                     AS monitoring_machines,
    SUM(oms.cost_allocation_pct)          AS total_allocation_pct,
    MIN(oms.started_at)                   AS earliest_start
FROM production.operator_machine_sessions oms
INNER JOIN box00_adn.staff s  ON s.id = oms.operator_id
INNER JOIN (
    SELECT id, first_name, last_name, badge_number FROM box00_adn.staff
) st ON st.id = oms.operator_id
INNER JOIN master.machines m  ON m.id = oms.machine_id
WHERE oms.is_active = 1
GROUP BY s.operator_id, st.first_name, st.last_name, st.badge_number, oms.company_id
');

PRINT '  [+] View production.v_operator_current_assignments created';


-- ══════════════════════════════════════════════════════════════════════
-- 5. VIEW: production.v_machine_operator_status
-- ══════════════════════════════════════════════════════════════════════
EXEC('
CREATE OR ALTER VIEW production.v_machine_operator_status AS
SELECT
    m.id           AS machine_id,
    m.name         AS machine_name,
    m.machine_category,
    oms.operator_id,
    s.first_name + '' '' + s.last_name AS operator_name,
    oms.role,
    oms.cost_allocation_pct,
    oms.started_at,
    oms.duration_minutes,
    oms.wo_id,
    oms.of_id,
    oms.run_id,
    oms.id         AS session_id,
    oms.company_id
FROM master.machines m
LEFT JOIN production.operator_machine_sessions oms
    ON oms.machine_id = m.id AND oms.is_active = 1
LEFT JOIN box00_adn.staff s ON s.id = oms.operator_id
WHERE m.is_active = 1
');

PRINT '  [+] View production.v_machine_operator_status created';


-- ══════════════════════════════════════════════════════════════════════
-- 6. SP: production.sp_assign_operator_to_machine
-- ══════════════════════════════════════════════════════════════════════
EXEC('
CREATE OR ALTER PROCEDURE production.sp_assign_operator_to_machine
    @operator_id UNIQUEIDENTIFIER,
    @machine_id  UNIQUEIDENTIFIER,
    @role        VARCHAR(20) = ''primary'',
    @wo_id       UNIQUEIDENTIFIER = NULL,
    @of_id       UNIQUEIDENTIFIER = NULL,
    @run_id      UNIQUEIDENTIFIER = NULL,
    @company_id  TINYINT = 1,
    @new_session_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Validate role
    IF @role NOT IN (''primary'', ''monitoring'', ''secondary'')
    BEGIN
        RAISERROR(''Role must be primary, monitoring, or secondary'', 16, 1);
        RETURN;
    END

    -- Get machine category
    DECLARE @category VARCHAR(50);
    SELECT @category = machine_category FROM master.machines WHERE id = @machine_id;
    IF @category IS NULL
    BEGIN
        RAISERROR(''Machine not found'', 16, 1);
        RETURN;
    END

    -- Check if operator already assigned to this machine
    IF EXISTS (
        SELECT 1 FROM production.operator_machine_sessions
        WHERE operator_id = @operator_id AND machine_id = @machine_id AND is_active = 1
    )
    BEGIN
        RAISERROR(''Operator already assigned to this machine'', 16, 1);
        RETURN;
    END

    -- Get capacity rules
    DECLARE @max_machines INT = 1,
            @allows_monitoring BIT = 0,
            @monitoring_pct DECIMAL(5,2) = 40.00,
            @primary_pct DECIMAL(5,2) = 60.00;

    SELECT @max_machines = max_machines_per_operator,
           @allows_monitoring = allows_monitoring,
           @monitoring_pct = ISNULL(default_monitoring_allocation_pct, 40.00),
           @primary_pct = ISNULL(default_primary_allocation_pct, 60.00)
    FROM production.operator_capacity_rules
    WHERE machine_category = @category AND is_active = 1;

    -- Count current active sessions for this operator
    DECLARE @current_count INT;
    SELECT @current_count = COUNT(*)
    FROM production.operator_machine_sessions
    WHERE operator_id = @operator_id AND is_active = 1;

    -- Check capacity
    IF @current_count >= @max_machines
    BEGIN
        DECLARE @msg NVARCHAR(200) = CONCAT(
            N''Operator already has '', @current_count,
            N'' machines (max '', @max_machines, N'' for '', @category, N'')''
        );
        RAISERROR(@msg, 16, 1);
        RETURN;
    END

    -- Check monitoring allowed
    IF @role = ''monitoring'' AND @allows_monitoring = 0
    BEGIN
        RAISERROR(''Monitoring not allowed for this machine category'', 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    -- If role=primary and operator already has a primary, switch old to monitoring
    IF @role = ''primary''
    BEGIN
        UPDATE production.operator_machine_sessions
        SET role = ''monitoring'', updated_at = SYSUTCDATETIME()
        WHERE operator_id = @operator_id AND is_active = 1 AND role = ''primary'';
    END

    -- Calculate new allocation percentages
    DECLARE @new_total INT = @current_count + 1;
    DECLARE @new_alloc DECIMAL(5,2);

    IF @new_total = 1
        SET @new_alloc = 100.00;
    ELSE IF @role = ''primary''
        SET @new_alloc = @primary_pct;
    ELSE
        SET @new_alloc = @monitoring_pct;

    -- Insert new session
    SET @new_session_id = NEWID();
    INSERT INTO production.operator_machine_sessions
        (id, company_id, operator_id, machine_id, role, wo_id, of_id, run_id, cost_allocation_pct)
    VALUES
        (@new_session_id, @company_id, @operator_id, @machine_id, @role, @wo_id, @of_id, @run_id, @new_alloc);

    -- Recalculate all allocations for this operator
    IF @new_total > 1
    BEGIN
        -- Primary gets primary_pct, others share the rest
        DECLARE @non_primary_count INT;
        SELECT @non_primary_count = COUNT(*)
        FROM production.operator_machine_sessions
        WHERE operator_id = @operator_id AND is_active = 1 AND role <> ''primary'';

        DECLARE @non_primary_pct DECIMAL(5,2);
        IF @non_primary_count > 0
            SET @non_primary_pct = (100.00 - @primary_pct) / @non_primary_count;
        ELSE
            SET @non_primary_pct = 100.00 / @new_total;

        -- Update primary
        UPDATE production.operator_machine_sessions
        SET cost_allocation_pct = @primary_pct, updated_at = SYSUTCDATETIME()
        WHERE operator_id = @operator_id AND is_active = 1 AND role = ''primary'';

        -- Update non-primary
        UPDATE production.operator_machine_sessions
        SET cost_allocation_pct = @non_primary_pct, updated_at = SYSUTCDATETIME()
        WHERE operator_id = @operator_id AND is_active = 1 AND role <> ''primary'';
    END

    COMMIT;

    -- Return the new session
    SELECT * FROM production.operator_machine_sessions WHERE id = @new_session_id;
END
');

PRINT '  [+] SP production.sp_assign_operator_to_machine created';


-- ══════════════════════════════════════════════════════════════════════
-- 7. SP: production.sp_end_operator_session
-- ══════════════════════════════════════════════════════════════════════
EXEC('
CREATE OR ALTER PROCEDURE production.sp_end_operator_session
    @session_id  UNIQUEIDENTIFIER = NULL,
    @operator_id UNIQUEIDENTIFIER = NULL,
    @machine_id  UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Resolve session_id if not given
    IF @session_id IS NULL AND @operator_id IS NOT NULL AND @machine_id IS NOT NULL
    BEGIN
        SELECT TOP 1 @session_id = id
        FROM production.operator_machine_sessions
        WHERE operator_id = @operator_id AND machine_id = @machine_id AND is_active = 1
        ORDER BY started_at DESC;
    END

    IF @session_id IS NULL
    BEGIN
        RAISERROR(''No active session found'', 16, 1);
        RETURN;
    END

    -- Get operator for rebalance
    SELECT @operator_id = operator_id
    FROM production.operator_machine_sessions
    WHERE id = @session_id AND is_active = 1;

    IF @operator_id IS NULL
    BEGIN
        RAISERROR(''Session not found or already ended'', 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    -- End the session
    UPDATE production.operator_machine_sessions
    SET ended_at = SYSUTCDATETIME(),
        is_active = 0,
        updated_at = SYSUTCDATETIME()
    WHERE id = @session_id;

    -- Recalculate allocations for remaining sessions
    DECLARE @remaining INT;
    SELECT @remaining = COUNT(*)
    FROM production.operator_machine_sessions
    WHERE operator_id = @operator_id AND is_active = 1;

    IF @remaining = 1
    BEGIN
        -- Only one left: 100%
        UPDATE production.operator_machine_sessions
        SET cost_allocation_pct = 100.00, updated_at = SYSUTCDATETIME()
        WHERE operator_id = @operator_id AND is_active = 1;
    END
    ELSE IF @remaining > 1
    BEGIN
        -- Get category-based allocations from the primary session
        DECLARE @cat VARCHAR(50);
        SELECT TOP 1 @cat = m.machine_category
        FROM production.operator_machine_sessions oms
        INNER JOIN master.machines m ON m.id = oms.machine_id
        WHERE oms.operator_id = @operator_id AND oms.is_active = 1 AND oms.role = ''primary'';

        DECLARE @p_pct DECIMAL(5,2) = 60.00, @m_pct DECIMAL(5,2);

        SELECT @p_pct = ISNULL(default_primary_allocation_pct, 60.00)
        FROM production.operator_capacity_rules
        WHERE machine_category = @cat AND is_active = 1;

        DECLARE @non_pri INT;
        SELECT @non_pri = COUNT(*)
        FROM production.operator_machine_sessions
        WHERE operator_id = @operator_id AND is_active = 1 AND role <> ''primary'';

        IF @non_pri > 0
            SET @m_pct = (100.00 - @p_pct) / @non_pri;
        ELSE
            SET @m_pct = 100.00 / @remaining;

        UPDATE production.operator_machine_sessions
        SET cost_allocation_pct = @p_pct, updated_at = SYSUTCDATETIME()
        WHERE operator_id = @operator_id AND is_active = 1 AND role = ''primary'';

        UPDATE production.operator_machine_sessions
        SET cost_allocation_pct = @m_pct, updated_at = SYSUTCDATETIME()
        WHERE operator_id = @operator_id AND is_active = 1 AND role <> ''primary'';
    END

    COMMIT;

    -- Return updated assignments
    SELECT * FROM production.operator_machine_sessions
    WHERE operator_id = @operator_id AND is_active = 1
    ORDER BY role, started_at;
END
');

PRINT '  [+] SP production.sp_end_operator_session created';


-- ══════════════════════════════════════════════════════════════════════
-- 8. TRIGGER: auto-update updated_at
-- ══════════════════════════════════════════════════════════════════════
EXEC('
CREATE OR ALTER TRIGGER production.TR_oms_updated_at
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE t SET updated_at = SYSUTCDATETIME()
    FROM production.operator_machine_sessions t
    INNER JOIN inserted i ON t.id = i.id;
END
');

PRINT '  [+] Trigger TR_oms_updated_at created';


COMMIT;
PRINT '';
PRINT '=== Migration 109: Multi-Machine Operator Control COMPLETE ===';
PRINT '  Tables: operator_machine_sessions, operator_capacity_rules';
PRINT '  Views:  v_operator_current_assignments, v_machine_operator_status';
PRINT '  SPs:    sp_assign_operator_to_machine, sp_end_operator_session';
PRINT '  Seeds:  11 capacity rules';
GO
