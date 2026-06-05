-- =============================================================================
--  V657 — Worker Leadership Lock (ADR-040)
--  2026-06-01
--
--  Objetivo: permitir uvicorn --workers N sin duplicar los 27 asyncio workers.
--  Cada worker compite por un lock de liderazgo en BD; el ganador ejecuta,
--  los demás se mantienen en standby y promueven si el lider cae.
--
--  Esquema: dome_core (ya existente)
--  Objetos creados:
--    1. dome_core.worker_leadership_lock  (tabla)
--    2. dome_core.sp_TryAcquireWorkerLock  (SP)
--    3. dome_core.sp_HeartbeatWorkerLock   (SP)
--    4. dome_core.sp_ReleaseWorkerLock     (SP)
--    5. INV-WORKER-LOCK-STALE              (invariante BD)
--    6. dbo.migration_history entry v657
--
--  Para aplicar:
--    sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i V657_worker_leadership_lock.sql
-- =============================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '-- V657 Worker Leadership Lock ----------------------------------------';
PRINT '   Iniciando migracion en ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

-- =============================================================================
-- 1. Tabla dome_core.worker_leadership_lock
-- =============================================================================
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'dome_core' AND t.name = 'worker_leadership_lock'
)
BEGIN
    CREATE TABLE dome_core.worker_leadership_lock (
        worker_name  VARCHAR(80)    NOT NULL
            CONSTRAINT PK_worker_leadership_lock PRIMARY KEY CLUSTERED,
        process_id   INT            NOT NULL,
        host_name    NVARCHAR(128)  NOT NULL
            CONSTRAINT DF_wll_host_name DEFAULT (CAST(SERVERPROPERTY('MachineName') AS NVARCHAR(128))),
        acquired_at  DATETIME2      NOT NULL
            CONSTRAINT DF_wll_acquired_at DEFAULT (SYSUTCDATETIME()),
        expires_at   DATETIME2      NOT NULL,
        heartbeat_at DATETIME2      NOT NULL
            CONSTRAINT DF_wll_heartbeat_at DEFAULT (SYSUTCDATETIME()),
        is_active    BIT            NOT NULL
            CONSTRAINT DF_wll_is_active DEFAULT (1),
        CONSTRAINT CK_wll_expires_after_acquired
            CHECK (expires_at > acquired_at)
    );

    CREATE INDEX IX_wll_expires_active
        ON dome_core.worker_leadership_lock (expires_at, is_active)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] Tabla dome_core.worker_leadership_lock creada.';
END
ELSE
    PRINT '   [SKIP] Tabla dome_core.worker_leadership_lock ya existe.';
GO

-- =============================================================================
-- 2. SP: dome_core.sp_TryAcquireWorkerLock
--
--   Devuelve 1 si este proceso adquirio el lock, 0 si ya lo tiene otro.
--   Isolation SERIALIZABLE + UPDLOCK + HOLDLOCK evitan race condition.
--   Casos:
--     a) No existe fila  → INSERT → return 1
--     b) Existe, activo, no expirado, mismo process_id → renew → return 1
--     c) Existe, activo, no expirado, otro process_id  → return 0
--     d) Existe, expirado o inactivo → reclaim → return 1
-- =============================================================================
IF OBJECT_ID('dome_core.sp_TryAcquireWorkerLock', 'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_TryAcquireWorkerLock;
GO

CREATE PROCEDURE dome_core.sp_TryAcquireWorkerLock
    @worker_name  VARCHAR(80),
    @process_id   INT,
    @ttl_seconds  INT = 90
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @result        BIT = 0;
    DECLARE @now           DATETIME2 = SYSUTCDATETIME();
    DECLARE @expires       DATETIME2 = DATEADD(SECOND, @ttl_seconds, @now);
    DECLARE @current_pid   INT;
    DECLARE @current_exp   DATETIME2;
    DECLARE @current_act   BIT;

    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

    BEGIN TRANSACTION;

    BEGIN TRY
        -- Lock the row (or absence of row) exclusively before reading
        SELECT
            @current_pid = process_id,
            @current_exp = expires_at,
            @current_act = is_active
        FROM dome_core.worker_leadership_lock WITH (UPDLOCK, HOLDLOCK)
        WHERE worker_name = @worker_name;

        IF @@ROWCOUNT = 0
        BEGIN
            -- Case a: no row exists — acquire fresh
            INSERT INTO dome_core.worker_leadership_lock
                (worker_name, process_id, host_name, acquired_at, expires_at, heartbeat_at, is_active)
            VALUES (
                @worker_name,
                @process_id,
                CAST(SERVERPROPERTY('MachineName') AS NVARCHAR(128)),
                @now,
                @expires,
                @now,
                1
            );
            SET @result = 1;
        END
        ELSE IF @current_pid = @process_id
        BEGIN
            -- Case b: same process re-acquiring (restart within TTL) — renew
            UPDATE dome_core.worker_leadership_lock
            SET
                expires_at   = @expires,
                heartbeat_at = @now,
                is_active    = 1
            WHERE worker_name = @worker_name;
            SET @result = 1;
        END
        ELSE IF @current_act = 0 OR @current_exp <= @now
        BEGIN
            -- Case d: lock expired or released — reclaim
            UPDATE dome_core.worker_leadership_lock
            SET
                process_id   = @process_id,
                host_name    = CAST(SERVERPROPERTY('MachineName') AS NVARCHAR(128)),
                acquired_at  = @now,
                expires_at   = @expires,
                heartbeat_at = @now,
                is_active    = 1
            WHERE worker_name = @worker_name;
            SET @result = 1;
        END
        ELSE
        BEGIN
            -- Case c: held by another active process — deny
            SET @result = 0;
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH

    SELECT @result AS acquired;
END
GO

PRINT '   [OK] SP dome_core.sp_TryAcquireWorkerLock creado.';
GO

-- =============================================================================
-- 3. SP: dome_core.sp_HeartbeatWorkerLock
--
--   Renueva expires_at mientras el proceso lider sigue vivo.
--   Devuelve numero de filas actualizadas (0 si el lock ya fue robado).
-- =============================================================================
IF OBJECT_ID('dome_core.sp_HeartbeatWorkerLock', 'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_HeartbeatWorkerLock;
GO

CREATE PROCEDURE dome_core.sp_HeartbeatWorkerLock
    @worker_name  VARCHAR(80),
    @process_id   INT,
    @ttl_seconds  INT = 90
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dome_core.worker_leadership_lock
    SET
        heartbeat_at = SYSUTCDATETIME(),
        expires_at   = DATEADD(SECOND, @ttl_seconds, SYSUTCDATETIME())
    WHERE
        worker_name = @worker_name
        AND process_id = @process_id
        AND is_active  = 1;

    SELECT @@ROWCOUNT AS rows_updated;
END
GO

PRINT '   [OK] SP dome_core.sp_HeartbeatWorkerLock creado.';
GO

-- =============================================================================
-- 4. SP: dome_core.sp_ReleaseWorkerLock
--
--   Libera el lock al shutdown limpio del proceso lider.
--   Solo libera el lock propio (process_id debe coincidir).
-- =============================================================================
IF OBJECT_ID('dome_core.sp_ReleaseWorkerLock', 'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_ReleaseWorkerLock;
GO

CREATE PROCEDURE dome_core.sp_ReleaseWorkerLock
    @worker_name  VARCHAR(80),
    @process_id   INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dome_core.worker_leadership_lock
    SET is_active = 0
    WHERE
        worker_name = @worker_name
        AND process_id = @process_id
        AND is_active  = 1;

    SELECT @@ROWCOUNT AS rows_released;
END
GO

PRINT '   [OK] SP dome_core.sp_ReleaseWorkerLock creado.';
GO

-- =============================================================================
-- 5. Invariante INV-WORKER-LOCK-STALE
--
--   Alerta cuando hay locks con expires_at vencido pero is_active=1 por mas
--   de 5 minutos — indica proceso muerto sin release limpio.
--   is_active=0 por defecto; nightly runner la activa al registrar la BD.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1
    FROM dbo.business_invariants
    WHERE code = 'INV-WORKER-LOCK-STALE'
)
BEGIN
    INSERT INTO dbo.business_invariants (
        code,
        name,
        description,
        category,
        ers_section,
        biblia_reference,
        enforcement_mechanism,
        verification_query,
        violation_severity,
        is_active
    )
    VALUES (
        'INV-WORKER-LOCK-STALE',
        'Worker leadership lock no liberado tras expiracion',
        N'Si un proceso muere sin llamar sp_ReleaseWorkerLock, '
        + N'la fila queda is_active=1 pero expires_at en el pasado. '
        + N'Tolerancia 5 min (heartbeat_at + 5m < GETUTCDATE()). '
        + N'Violation indica workers zombie — puede bloquear eleccion de nuevo lider.',
        N'arquitectura',
        N'ADR-040 §4',
        N'Concilio 2026-06-01 DBA+Arquitecto Enjambre',
        N'nightly_check',
        N'SELECT COUNT(*) FROM dome_core.worker_leadership_lock '
        + N'WHERE is_active = 1 '
        + N'AND expires_at < GETUTCDATE() '
        + N'AND DATEDIFF(MINUTE, heartbeat_at, GETUTCDATE()) > 5',
        N'high',
        0   -- is_active=0: activar tras primer despliegue con workers N>1
    );
    PRINT '   [OK] INV-WORKER-LOCK-STALE creada (is_active=0).';
END
ELSE
    PRINT '   [SKIP] INV-WORKER-LOCK-STALE ya existe.';
GO

-- =============================================================================
-- 6. Registro en migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '657')
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by
    )
    VALUES (
        '657',
        'V657_worker_leadership_lock.sql',
        '__V657_AUTO__',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );
GO

PRINT '   [OK] Registro en dbo.migration_history version=657.';
PRINT '-- V657 DONE -----------------------------------------------------------';
GO
