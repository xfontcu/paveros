/* ============================================================================
   GAP 1 — Distributed Event Bus: replay / recovery (Redis Streams + BD offset)
   Fecha: 2026-06-30
   DB:    PaverBD_STAGING (la que lee la app)
   Doctrina: cero parches, idempotente, triple verification, fail-closed.

   Problema: el event bus (68 eventos en nexus.event_bus) NO tiene replay.
             Bajo crash del worker/Redis se pierden eventos no procesados y
             no hay forma de re-consumir desde un offset conocido.

   Solución (lado BD):
     1. maintenance.event_bus_snapshot      — snapshot durable de cada evento
        publicado al stream Redis (fuente de verdad para replay).
     2. maintenance.event_bus_consumer_offset — offset por consumer group
        (último stream_id / last_event_id confirmado en BD).
     3. maintenance.event_bus_dead_letter   — DLQ específica del bus distribuido
        (separada de nexus.dead_letter_queue, que es del event_worker legacy).
     4. maintenance.sp_event_bus_snapshot_upsert — registra un evento publicado.
     5. maintenance.sp_event_bus_commit_offset   — confirma offset de un group.
     6. maintenance.sp_event_bus_replay           — REPLAY: devuelve los eventos
        posteriores al offset confirmado de un group (recovery tras crash).
     7. maintenance.sp_event_bus_dead_letter      — mueve evento a DLQ.
     8. maintenance.v_event_bus_replay_status      — monitoreo (verificación B).

   El worker Python (app/workers/event_bus_worker.py) usa Redis Streams como
   transporte caliente y estas tablas/procs como log durable + offset tracking.
   Si Redis cae o el worker crashea, el replay reconstruye desde BD.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE PaverBD_STAGING;
GO

/* ---------------------------------------------------------------------------
   1) maintenance.event_bus_snapshot — log durable de eventos publicados
      Fuente de verdad para replay. Indexado por (stream_id) y por estado.
   --------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
               WHERE s.name='maintenance' AND t.name='event_bus_snapshot')
BEGIN
    CREATE TABLE maintenance.event_bus_snapshot
    (
        snapshot_id     BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_event_bus_snapshot PRIMARY KEY CLUSTERED,
        -- ID lógico del evento (correlaciona con nexus.event_bus.id si aplica)
        event_id        UNIQUEIDENTIFIER NOT NULL,
        -- ID asignado por Redis Streams (XADD) p.ej. '1718745600000-0'.
        -- NULL si el evento se snapshotó antes de llegar a Redis (durable-first).
        stream_id       VARCHAR(40)      NULL,
        stream_name     VARCHAR(120)     NOT NULL
            CONSTRAINT DF_ebs_stream DEFAULT ('paveros:event_bus'),
        event_type      VARCHAR(60)      NOT NULL,
        event_category  VARCHAR(30)      NULL,
        payload_json    NVARCHAR(MAX)    NULL,
        correlation_id  UNIQUEIDENTIFIER NULL,
        causation_id    UNIQUEIDENTIFIER NULL,
        -- pending: en stream, no confirmado por todos los groups
        -- delivered: confirmado / procesado
        -- failed: agotó reintentos -> DLQ
        status          VARCHAR(20)      NOT NULL
            CONSTRAINT DF_ebs_status DEFAULT ('pending')
            CONSTRAINT CK_ebs_status CHECK (status IN ('pending','delivered','failed','archived')),
        retry_count     INT              NOT NULL CONSTRAINT DF_ebs_retry DEFAULT (0),
        published_at    DATETIME2(3)     NOT NULL CONSTRAINT DF_ebs_pub DEFAULT (SYSUTCDATETIME()),
        delivered_at    DATETIME2(3)     NULL,
        created_at      DATETIME2(3)     NOT NULL CONSTRAINT DF_ebs_created DEFAULT (SYSUTCDATETIME()),
        created_by      NVARCHAR(256)    NULL CONSTRAINT DF_ebs_createdby DEFAULT (SUSER_SNAME()),
        is_demo_data    BIT              NOT NULL CONSTRAINT DF_ebs_demo DEFAULT (0)
    );

    -- Replay scan: por stream y orden de publicación (snapshot_id monotónico)
    CREATE NONCLUSTERED INDEX IX_ebs_stream_snapshot
        ON maintenance.event_bus_snapshot (stream_name, snapshot_id);

    -- Recovery de pendientes
    CREATE NONCLUSTERED INDEX IX_ebs_pending
        ON maintenance.event_bus_snapshot (stream_name, status, snapshot_id)
        WHERE status = 'pending';

    -- Lookup por event_id lógico
    CREATE UNIQUE NONCLUSTERED INDEX UX_ebs_event_id
        ON maintenance.event_bus_snapshot (event_id);

    PRINT '✓ Tabla maintenance.event_bus_snapshot creada';
END
ELSE
    PRINT '= Tabla maintenance.event_bus_snapshot ya existe (skip)';
GO

/* ---------------------------------------------------------------------------
   2) maintenance.event_bus_consumer_offset — offset por consumer group
      Una fila por (stream_name, consumer_group). Guarda el último snapshot_id
      y stream_id confirmados en BD => punto de reanudación tras crash.
   --------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
               WHERE s.name='maintenance' AND t.name='event_bus_consumer_offset')
BEGIN
    CREATE TABLE maintenance.event_bus_consumer_offset
    (
        stream_name        VARCHAR(120) NOT NULL,
        consumer_group     VARCHAR(120) NOT NULL,
        -- último snapshot_id confirmado (offset durable BD)
        last_snapshot_id   BIGINT       NOT NULL CONSTRAINT DF_ebco_snap DEFAULT (0),
        -- último stream_id Redis confirmado (para XACK / reanudar XREADGROUP)
        last_stream_id     VARCHAR(40)  NULL,
        committed_count    BIGINT       NOT NULL CONSTRAINT DF_ebco_count DEFAULT (0),
        updated_at         DATETIME2(3) NOT NULL CONSTRAINT DF_ebco_upd DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_event_bus_consumer_offset
            PRIMARY KEY CLUSTERED (stream_name, consumer_group)
    );
    PRINT '✓ Tabla maintenance.event_bus_consumer_offset creada';
END
ELSE
    PRINT '= Tabla maintenance.event_bus_consumer_offset ya existe (skip)';
GO

/* ---------------------------------------------------------------------------
   3) maintenance.event_bus_dead_letter — DLQ del bus distribuido
   --------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
               WHERE s.name='maintenance' AND t.name='event_bus_dead_letter')
BEGIN
    CREATE TABLE maintenance.event_bus_dead_letter
    (
        dlq_id          BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_event_bus_dead_letter PRIMARY KEY CLUSTERED,
        event_id        UNIQUEIDENTIFIER NOT NULL,
        stream_id       VARCHAR(40)      NULL,
        stream_name     VARCHAR(120)     NOT NULL,
        consumer_group  VARCHAR(120)     NULL,
        event_type      VARCHAR(60)      NOT NULL,
        payload_json    NVARCHAR(MAX)    NULL,
        error_message   NVARCHAR(1000)   NULL,
        retry_count     INT              NOT NULL CONSTRAINT DF_ebdl_retry DEFAULT (0),
        recorded_at     DATETIME2(3)     NOT NULL CONSTRAINT DF_ebdl_rec DEFAULT (SYSUTCDATETIME()),
        is_resolved     BIT              NOT NULL CONSTRAINT DF_ebdl_resolved DEFAULT (0)
    );
    CREATE NONCLUSTERED INDEX IX_ebdl_unresolved
        ON maintenance.event_bus_dead_letter (recorded_at)
        WHERE is_resolved = 0;
    PRINT '✓ Tabla maintenance.event_bus_dead_letter creada';
END
ELSE
    PRINT '= Tabla maintenance.event_bus_dead_letter ya existe (skip)';
GO

/* ---------------------------------------------------------------------------
   4) sp_event_bus_snapshot_upsert — registra un evento publicado al stream.
      Durable-first: el worker llama ESTE proc ANTES de confiar en Redis.
      Idempotente por event_id (UX_ebs_event_id) => MERGE-like vía IF EXISTS.
   --------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE maintenance.sp_event_bus_snapshot_upsert
    @event_id        UNIQUEIDENTIFIER,
    @event_type      VARCHAR(60),
    @event_category  VARCHAR(30)      = NULL,
    @payload_json    NVARCHAR(MAX)    = NULL,
    @stream_name     VARCHAR(120)     = 'paveros:event_bus',
    @stream_id       VARCHAR(40)      = NULL,
    @correlation_id  UNIQUEIDENTIFIER = NULL,
    @causation_id    UNIQUEIDENTIFIER = NULL,
    @snapshot_id     BIGINT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Idempotencia: si el event_id ya existe, actualizamos stream_id (recién
    -- asignado por Redis XADD) sin duplicar; si no, insertamos pending.
    UPDATE maintenance.event_bus_snapshot
        SET stream_id   = COALESCE(@stream_id, stream_id),
            payload_json = COALESCE(@payload_json, payload_json)
    WHERE event_id = @event_id;

    IF @@ROWCOUNT = 0
    BEGIN
        INSERT INTO maintenance.event_bus_snapshot
            (event_id, stream_id, stream_name, event_type, event_category,
             payload_json, correlation_id, causation_id, status)
        VALUES
            (@event_id, @stream_id, @stream_name, @event_type, @event_category,
             @payload_json, @correlation_id, @causation_id, 'pending');
    END

    SELECT @snapshot_id = snapshot_id
    FROM maintenance.event_bus_snapshot
    WHERE event_id = @event_id;
END;
GO
PRINT '✓ Proc maintenance.sp_event_bus_snapshot_upsert creado/actualizado';
GO

/* ---------------------------------------------------------------------------
   5) sp_event_bus_commit_offset — confirma el offset de un consumer group.
      Marca como 'delivered' los snapshots <= @snapshot_id de ese stream y
      avanza el offset durable del group. Monótono (nunca retrocede).
   --------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE maintenance.sp_event_bus_commit_offset
    @stream_name      VARCHAR(120),
    @consumer_group   VARCHAR(120),
    @snapshot_id      BIGINT,
    @stream_id        VARCHAR(40)  = NULL,
    @committed_count  INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @committed_count = 0;

    BEGIN TRAN;

        -- Marcar entregados los eventos hasta el offset (solo pendientes)
        UPDATE maintenance.event_bus_snapshot
            SET status       = 'delivered',
                delivered_at = SYSUTCDATETIME()
        WHERE stream_name = @stream_name
          AND snapshot_id <= @snapshot_id
          AND status = 'pending';

        SET @committed_count = @@ROWCOUNT;

        -- Upsert offset del group (monótono: solo avanza)
        UPDATE maintenance.event_bus_consumer_offset
            SET last_snapshot_id = @snapshot_id,
                last_stream_id   = COALESCE(@stream_id, last_stream_id),
                committed_count  = committed_count + @committed_count,
                updated_at       = SYSUTCDATETIME()
        WHERE stream_name = @stream_name
          AND consumer_group = @consumer_group
          AND last_snapshot_id < @snapshot_id;

        IF @@ROWCOUNT = 0
        AND NOT EXISTS (SELECT 1 FROM maintenance.event_bus_consumer_offset
                        WHERE stream_name=@stream_name AND consumer_group=@consumer_group)
        BEGIN
            INSERT INTO maintenance.event_bus_consumer_offset
                (stream_name, consumer_group, last_snapshot_id, last_stream_id, committed_count)
            VALUES (@stream_name, @consumer_group, @snapshot_id, @stream_id, @committed_count);
        END

    COMMIT TRAN;
END;
GO
PRINT '✓ Proc maintenance.sp_event_bus_commit_offset creado/actualizado';
GO

/* ---------------------------------------------------------------------------
   6) sp_event_bus_replay — RECOVERY.
      Devuelve los eventos snapshot posteriores al offset confirmado del group.
      El worker invoca esto tras un crash para re-emitir/re-procesar lo perdido
      desde la BD (sin depender de la retención del stream Redis).
   --------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE maintenance.sp_event_bus_replay
    @stream_name      VARCHAR(120),
    @consumer_group   VARCHAR(120),
    @from_snapshot_id BIGINT = NULL,   -- si NULL, usa el offset confirmado del group
    @batch_size       INT    = 500
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @offset BIGINT =
        COALESCE(
            @from_snapshot_id,
            (SELECT last_snapshot_id
               FROM maintenance.event_bus_consumer_offset
              WHERE stream_name = @stream_name AND consumer_group = @consumer_group),
            0
        );

    SELECT TOP (@batch_size)
        snapshot_id,
        event_id,
        stream_id,
        event_type,
        event_category,
        payload_json,
        correlation_id,
        causation_id,
        status,
        retry_count,
        published_at
    FROM maintenance.event_bus_snapshot
    WHERE stream_name = @stream_name
      AND snapshot_id > @offset
      AND status IN ('pending','failed')   -- delivered ya consumidos
    ORDER BY snapshot_id ASC;
END;
GO
PRINT '✓ Proc maintenance.sp_event_bus_replay creado/actualizado';
GO

/* ---------------------------------------------------------------------------
   7) sp_event_bus_dead_letter — mueve un evento a la DLQ del bus distribuido.
   --------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE maintenance.sp_event_bus_dead_letter
    @event_id        UNIQUEIDENTIFIER,
    @stream_name     VARCHAR(120),
    @consumer_group  VARCHAR(120)  = NULL,
    @stream_id       VARCHAR(40)   = NULL,
    @event_type      VARCHAR(60),
    @payload_json    NVARCHAR(MAX) = NULL,
    @error_message   NVARCHAR(1000)= NULL,
    @retry_count     INT           = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;
        INSERT INTO maintenance.event_bus_dead_letter
            (event_id, stream_id, stream_name, consumer_group, event_type,
             payload_json, error_message, retry_count)
        VALUES
            (@event_id, @stream_id, @stream_name, @consumer_group, @event_type,
             @payload_json, @error_message, @retry_count);

        UPDATE maintenance.event_bus_snapshot
            SET status = 'failed', retry_count = @retry_count
        WHERE event_id = @event_id;
    COMMIT TRAN;
END;
GO
PRINT '✓ Proc maintenance.sp_event_bus_dead_letter creado/actualizado';
GO

/* ---------------------------------------------------------------------------
   8) v_event_bus_replay_status — monitoreo (verificación B)
   --------------------------------------------------------------------------- */
CREATE OR ALTER VIEW maintenance.v_event_bus_replay_status
AS
SELECT
    s.stream_name,
    COUNT(*)                                                   AS total_events,
    SUM(CASE WHEN s.status = 'pending'   THEN 1 ELSE 0 END)    AS pending_events,
    SUM(CASE WHEN s.status = 'delivered' THEN 1 ELSE 0 END)    AS delivered_events,
    SUM(CASE WHEN s.status = 'failed'    THEN 1 ELSE 0 END)    AS failed_events,
    MAX(s.snapshot_id)                                         AS max_snapshot_id,
    (SELECT COUNT(*) FROM maintenance.event_bus_dead_letter dl
        WHERE dl.stream_name = s.stream_name AND dl.is_resolved = 0) AS dlq_unresolved,
    (SELECT MIN(o.last_snapshot_id) FROM maintenance.event_bus_consumer_offset o
        WHERE o.stream_name = s.stream_name)                   AS min_committed_offset
FROM maintenance.event_bus_snapshot s
GROUP BY s.stream_name;
GO
PRINT '✓ Vista maintenance.v_event_bus_replay_status creada/actualizada';
GO

PRINT '✓✓ GAP 1 SQL deployment COMPLETO (snapshot + offset + replay + DLQ + view)';
GO
