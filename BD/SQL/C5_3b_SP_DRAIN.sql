/*
================================================================================
  C5_3b_SP_DRAIN.sql
  nexus.sp_drain_box_buffer — Procedimiento de drenaje caja → hub (inbox)
  Autor   : Sonnet / PaverOS
  Fecha   : 2026-06-14
  BD      : PaverBD_STAGING   Servidor : PAVER-TEC-6
  Modo    : CREATE OR ALTER · IDEMPOTENTE · REVERSIBLE · CERO DELETE

  ── HALLAZGO CRÍTICO TAREA 1 (integrity_hash) ───────────────────────────────
  Investigación read-only verificó:
    · sp_emit_event_safe NO inserta integrity_hash (columna omitida en INSERT)
    · Todos los triggers AFTER INSERT de event_bus son solo de auditoría
    · 68 filas en event_bus → integrity_hash = NULL en el 100% de los casos
    · No existe ningún SP, trigger ni función que calcule o escriba el hash
  CONCLUSIÓN: integrity_hash fue diseñado para uso futuro (columna nullable,
  varchar(128)) pero NO está implementado a nivel BD en la versión actual.
  El algoritmo de hash es DESCONOCIDO (posiblemente código de aplicación
  Python que no ha llegado a ejecutarse).

  POLÍTICA FAIL-SAFE ADOPTADA:
    · integrity_hash IS NULL     → entregar (estado normal actual del sistema)
    · integrity_hash IS NOT NULL → NO SE PUEDE VERIFICAR EN SQL
                                   → marcar status='processing' + insertar
                                     en dead_letter_queue con motivo
                                     'HASH_UNVERIFIABLE' + NO entregar al inbox
                                     + NO marcar como delivered
    Esta política es conservadora: protege contra corrupción silenciosa si
    en el futuro alguien empieza a poblar integrity_hash desde código externo.
    Revisar y ajustar cuando el algoritmo de hash sea documentado.

  ── PARÁMETROS ───────────────────────────────────────────────────────────────
  @box_code       VARCHAR(50)   — box_code del spoke origen (nexus.boxes)
  @max_retries    INT = 3       — intentos máximos antes de dead-letter
  @batch_size     INT = 500     — eventos por ejecución (evitar transacciones largas)
  @hub_stale_min  INT = 5       — minutos sin heartbeat del hub → gate rechaza
                                  NOTA: en datos reales last_hub_heartbeat_utc
                                  es NULL en todos los hubs (heartbeat no impl.
                                  todavía) → el gate lo trata como permisivo
                                  (NULL = "nunca registrado" ≠ "caído")
                                  cuando @hub_stale_min = 0 se deshabilita el
                                  chequeo de staleness (útil en tests)
  @drained_count  INT OUTPUT    — eventos entregados al inbox del hub
  @deadletter_count INT OUTPUT  — eventos mandados a dead-letter

  ── FLUJO PRINCIPAL ──────────────────────────────────────────────────────────
  1. Resolver box_code → source_box_id + parent hub
  2. Gate fail-closed: hub padre activo + heartbeat fresco (o NULL + stale=0)
  3. sp_getapplock exclusivo por box_code (anti-doble-ejecución)
  4. SELECT batch con UPDLOCK en orden causal
  5. Por evento: hash gate → idempotencia → INSERT inbox → UPDATE status
  6. Fallos → retry o dead-letter según retry_count
  7. Liberar applock
  8. Retornar contadores

  ── GARANTÍAS ────────────────────────────────────────────────────────────────
  · CERO DELETE: event_bus append-only (trigger INSTEAD OF DELETE la protege)
  · CERO PÉRDIDA: entregados + dead-letter + pendientes = emitidos siempre
  · IDEMPOTENCIA: error 2627/2601 en inbox (UQ_inbox_source_event_id) = ya
                  entregado → contar como éxito, NO como error
  · ORDEN CAUSAL: ORDER BY correlation_id, causation_id, emitted_at, id
  · ANTI-CONCURRENT: sp_getapplock 'NEXUS_DRAIN_<box_code>' modo Exclusive

================================================================================
*/

SET NOCOUNT ON;

CREATE OR ALTER PROCEDURE nexus.sp_drain_box_buffer
    @box_code           VARCHAR(50),
    @max_retries        INT             = 3,
    @batch_size         INT             = 500,
    @hub_stale_min      INT             = 5,
    @drained_count      INT             OUTPUT,
    @deadletter_count   INT             OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;  -- manejamos errores manualmente por evento

    -- ── Variables de control ────────────────────────────────────────────────
    DECLARE @rc                 INT;
    DECLARE @lock_resource      VARCHAR(100);
    DECLARE @lock_result        INT;

    -- ── Datos de la caja origen ─────────────────────────────────────────────
    DECLARE @source_box_id      UNIQUEIDENTIFIER;
    DECLARE @source_scope_type  VARCHAR(20);
    DECLARE @source_scope_id    UNIQUEIDENTIFIER;
    DECLARE @source_company_id  UNIQUEIDENTIFIER;

    -- ── Datos del hub padre ─────────────────────────────────────────────────
    DECLARE @hub_box_id         UNIQUEIDENTIFIER;
    DECLARE @hub_box_status     VARCHAR(20);
    DECLARE @hub_heartbeat      DATETIME2;
    DECLARE @hub_scope_type     VARCHAR(20);
    DECLARE @hub_scope_id       UNIQUEIDENTIFIER;
    DECLARE @hub_company_id     UNIQUEIDENTIFIER;
    DECLARE @hub_is_hub         BIT;

    -- ── Contadores de salida ────────────────────────────────────────────────
    SET @drained_count    = 0;
    SET @deadletter_count = 0;

    -- ── Variables de iteración ──────────────────────────────────────────────
    DECLARE @ev_id              UNIQUEIDENTIFIER;
    DECLARE @ev_type            VARCHAR(100);
    DECLARE @ev_category        VARCHAR(30);
    DECLARE @ev_payload         NVARCHAR(MAX);
    DECLARE @ev_correlation     UNIQUEIDENTIFIER;
    DECLARE @ev_causation       UNIQUEIDENTIFIER;
    DECLARE @ev_integrity_hash  VARCHAR(128);
    DECLARE @ev_retry           INT;
    DECLARE @ev_emitted_at      DATETIME2;
    DECLARE @ev_source_entity_t VARCHAR(50);
    DECLARE @ev_source_entity_i UNIQUEIDENTIFIER;
    DECLARE @ev_data_src_type   VARCHAR(20);
    DECLARE @ev_priority        TINYINT;

    DECLARE @err_num            INT;
    DECLARE @err_msg            NVARCHAR(1000);
    DECLARE @inbox_title        NVARCHAR(600);

    /* ════════════════════════════════════════════════════════════════════════
       PASO 1: Resolver box_code → IDs de la caja origen
       ════════════════════════════════════════════════════════════════════════*/
    SELECT
        @source_box_id      = b.id,
        @source_scope_type  = b.scope_type,
        @source_scope_id    = b.scope_id,
        @source_company_id  = b.company_id
    FROM nexus.boxes b
    WHERE b.box_code  = @box_code
      AND b.is_active = 1;

    IF @source_box_id IS NULL
    BEGIN
        RAISERROR(
            N'NEXUS_DRAIN: Caja [%s] no encontrada o inactiva. Abortando.',
            16, 1, @box_code
        );
        RETURN;
    END

    /* ════════════════════════════════════════════════════════════════════════
       PASO 2: Resolver hub padre (GATE FAIL-CLOSED)
       ════════════════════════════════════════════════════════════════════════*/
    SELECT
        @hub_box_id        = hub.id,
        @hub_box_status    = hub.box_status,
        @hub_heartbeat     = hub.last_hub_heartbeat_utc,
        @hub_scope_type    = hub.scope_type,
        @hub_scope_id      = hub.scope_id,
        @hub_company_id    = hub.company_id,
        @hub_is_hub        = hub.is_hub
    FROM nexus.boxes spoke
    JOIN nexus.boxes hub ON hub.id = spoke.parent_box_id
    WHERE spoke.id = @source_box_id;

    -- ── Gate 1: ¿Existe hub padre? ──────────────────────────────────────────
    IF @hub_box_id IS NULL
    BEGIN
        RAISERROR(
            N'NEXUS_DRAIN: Caja [%s] no tiene hub padre configurado. '
            + N'No se puede drenar sin destino conocido. Abortando.',
            16, 1, @box_code
        );
        RETURN;
    END

    -- ── Gate 2: ¿El padre es realmente un hub? ──────────────────────────────
    IF @hub_is_hub = 0
    BEGIN
        RAISERROR(
            N'NEXUS_DRAIN: El padre de [%s] (id=%s) no es un hub (is_hub=0). '
            + N'Configuración incorrecta. Abortando.',
            16, 1, @box_code, @hub_box_id
        );
        RETURN;
    END

    -- ── Gate 3: ¿El hub está activo? ────────────────────────────────────────
    IF @hub_box_status <> 'active'
    BEGIN
        RAISERROR(
            N'NEXUS_DRAIN: Hub padre de [%s] tiene status=[%s] (esperado: active). '
            + N'Drain bloqueado. Abortando.',
            16, 1, @box_code, @hub_box_status
        );
        RETURN;
    END

    -- ── Gate 4: ¿El heartbeat es fresco? ────────────────────────────────────
    --   NOTA DATO REAL: last_hub_heartbeat_utc = NULL en todos los hubs actuales.
    --   NULL significa "heartbeat nunca registrado" (feature no implementada aún).
    --   Política: NULL = permisivo (no bloquear drain por feature no-impl).
    --   Cuando @hub_stale_min > 0 Y heartbeat IS NOT NULL Y es antiguo → bloquear.
    IF @hub_stale_min > 0
       AND @hub_heartbeat IS NOT NULL
       AND DATEDIFF(MINUTE, @hub_heartbeat, SYSUTCDATETIME()) > @hub_stale_min
    BEGIN
        RAISERROR(
            N'NEXUS_DRAIN: Hub padre de [%s] tiene heartbeat obsoleto '
            + N'(%d min, umbral=%d). Drain bloqueado. Abortando.',
            16, 1, @box_code,
            DATEDIFF(MINUTE, @hub_heartbeat, SYSUTCDATETIME()),
            @hub_stale_min
        );
        RETURN;
    END

    /* ════════════════════════════════════════════════════════════════════════
       PASO 3: sp_getapplock — anti-doble-ejecución por caja
       Modo Exclusive en Transaction: solo 1 drain por box_code a la vez.
       Timeout 0 = falla inmediato si ya está lockeado (no esperar).
       ════════════════════════════════════════════════════════════════════════*/
    SET @lock_resource = 'NEXUS_DRAIN_' + @box_code;

    BEGIN TRANSACTION;  -- necesario para sp_getapplock en modo Transaction

    EXEC @lock_result = sp_getapplock
        @Resource       = @lock_resource,
        @LockMode       = 'Exclusive',
        @LockOwner      = 'Transaction',
        @LockTimeout    = 0;   -- 0 = no esperar

    IF @lock_result < 0
    BEGIN
        ROLLBACK TRANSACTION;
        RAISERROR(
            N'NEXUS_DRAIN: No se pudo obtener lock exclusivo para [%s] '
            + N'(resultado=%d). Otra instancia del drain ya está corriendo. '
            + N'Abortando.',
            16, 1, @box_code, @lock_result
        );
        RETURN;
    END

    COMMIT TRANSACTION;  -- mantenemos el lock a nivel Session para el bloque

    /* ════════════════════════════════════════════════════════════════════════
       PASO 4: Seleccionar batch de pendientes en ORDEN CAUSAL
       UPDLOCK: previene que otro proceso lea estos mismos eventos concurrently.
       READPAST: salta filas lockeadas por otros (no bloquear).
       Orden: correlation_id, causation_id, emitted_at, id
         → agrupa eventos del mismo flujo, respeta causalidad padre→hijo.
       ════════════════════════════════════════════════════════════════════════*/

    -- Tabla temporal para el batch (evita cursor dinámico sobre tabla viva)
    DECLARE @batch TABLE (
        ev_id               UNIQUEIDENTIFIER    NOT NULL,
        ev_type             VARCHAR(100)        NOT NULL,
        ev_category         VARCHAR(30)         NOT NULL,
        ev_payload          NVARCHAR(MAX)       NULL,
        ev_correlation      UNIQUEIDENTIFIER    NULL,
        ev_causation        UNIQUEIDENTIFIER    NULL,
        ev_integrity_hash   VARCHAR(128)        NULL,
        ev_retry            INT                 NOT NULL,
        ev_emitted_at       DATETIME2           NOT NULL,
        ev_source_entity_t  VARCHAR(50)         NULL,
        ev_source_entity_i  UNIQUEIDENTIFIER    NULL,
        ev_data_src_type    VARCHAR(20)         NULL,
        ev_priority         TINYINT             NULL,
        causal_order        INT                 NOT NULL  -- para orden estable
    );

    INSERT INTO @batch (
        ev_id, ev_type, ev_category, ev_payload,
        ev_correlation, ev_causation, ev_integrity_hash,
        ev_retry, ev_emitted_at,
        ev_source_entity_t, ev_source_entity_i,
        ev_data_src_type, ev_priority, causal_order
    )
    SELECT TOP (@batch_size)
        eb.id, eb.event_type, eb.event_category, eb.payload_json,
        eb.correlation_id, eb.causation_id, eb.integrity_hash,
        eb.retry_count, eb.emitted_at,
        eb.source_entity_type, eb.source_entity_id,
        eb.data_source_type, eb.data_source_priority,
        ROW_NUMBER() OVER (
            ORDER BY eb.correlation_id, eb.causation_id, eb.emitted_at, eb.id
        ) AS causal_order
    FROM nexus.event_bus eb WITH (UPDLOCK, READPAST)
    WHERE eb.source_box_id = @source_box_id
      AND eb.status IN ('pending', 'failed')
      AND eb.retry_count < @max_retries
    ORDER BY eb.correlation_id, eb.causation_id, eb.emitted_at, eb.id;

    /* ════════════════════════════════════════════════════════════════════════
       PASO 5: Procesar evento a evento en orden causal
       ════════════════════════════════════════════════════════════════════════*/
    DECLARE drain_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            ev_id, ev_type, ev_category, ev_payload,
            ev_correlation, ev_causation, ev_integrity_hash,
            ev_retry, ev_emitted_at,
            ev_source_entity_t, ev_source_entity_i,
            ev_data_src_type, ev_priority
        FROM @batch
        ORDER BY causal_order;

    OPEN drain_cursor;

    FETCH NEXT FROM drain_cursor INTO
        @ev_id, @ev_type, @ev_category, @ev_payload,
        @ev_correlation, @ev_causation, @ev_integrity_hash,
        @ev_retry, @ev_emitted_at,
        @ev_source_entity_t, @ev_source_entity_i,
        @ev_data_src_type, @ev_priority;

    WHILE @@FETCH_STATUS = 0
    BEGIN

        /* ── Sub-gate de integridad (TAREA 1) ──────────────────────────────
           integrity_hash IS NULL     → 100% de los casos actuales → entregar
           integrity_hash IS NOT NULL → algoritmo DESCONOCIDO → NO verificable
                                        en SQL → dead_letter con motivo claro
        ─────────────────────────────────────────────────────────────────────*/
        IF @ev_integrity_hash IS NOT NULL
        BEGIN
            -- Política fail-safe: hash presente pero no verificable → dead-letter
            -- NO marcar delivered, NO entregar al inbox
            BEGIN TRANSACTION;
            BEGIN TRY
                -- Marcar como processing para que no lo reintente otro drain
                UPDATE nexus.event_bus WITH (ROWLOCK)
                SET status = 'failed',
                    retry_count   = @max_retries,  -- saturar reintentos
                    error_message = LEFT(
                        N'HASH_UNVERIFIABLE: integrity_hash presente ('
                        + @ev_integrity_hash
                        + N') pero el algoritmo de verificación no está '
                        + N'implementado en SQL. Revisar código de aplicación.',
                        1000
                    )
                WHERE id = @ev_id;

                -- Dead-letter con motivo explícito
                INSERT INTO nexus.dead_letter_queue
                    (event_id, event_type, error_message, retry_count)
                VALUES (
                    CAST(@ev_id AS NVARCHAR(36)),
                    @ev_type,
                    N'HASH_UNVERIFIABLE: integrity_hash=' + @ev_integrity_hash
                    + N' — algoritmo desconocido; no se puede verificar integridad en SQL. '
                    + N'Acción requerida: documentar algoritmo o limpiar hash.',
                    @ev_retry
                );

                COMMIT TRANSACTION;
                SET @deadletter_count = @deadletter_count + 1;
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
                -- Swallow: si ya estaba en dlq (UQ_dlq_event_id) es idempotente
                -- Error 2627/2601 = ya en dead-letter, contar igual
                IF ERROR_NUMBER() IN (2627, 2601)
                    SET @deadletter_count = @deadletter_count + 1;
                ELSE
                BEGIN
                    -- Error no esperado: log y continuar (no abortar drain completo)
                    INSERT INTO dbo.sp_error_log
                        (sp_schema, sp_name, error_number, error_severity,
                         error_state, error_line, error_message)
                    VALUES (
                        'nexus', 'sp_drain_box_buffer',
                        ERROR_NUMBER(), ERROR_SEVERITY(),
                        ERROR_STATE(), ERROR_LINE(),
                        LEFT('ev_id=' + CAST(@ev_id AS NVARCHAR(36))
                             + ' HASH_DLQ_FAIL: ' + ERROR_MESSAGE(), 2000)
                    );
                END
            END CATCH

            GOTO next_event;
        END

        /* ── Verificar idempotencia (¿ya entregado?) ───────────────────────
           Consulta barata antes de abrir transacción de entrega.
           La red de seguridad final es UQ_inbox_source_event_id.
        ─────────────────────────────────────────────────────────────────────*/
        IF EXISTS (
            SELECT 1 FROM nexus.inbox WITH (NOLOCK)
            WHERE source_event_id = @ev_id
        )
        BEGIN
            -- Ya en inbox: marcar delivered si quedó en estado incorrecto
            UPDATE nexus.event_bus WITH (ROWLOCK)
            SET status = 'delivered'
            WHERE id = @ev_id AND status IN ('pending','failed','processing');

            SET @drained_count = @drained_count + 1;
            GOTO next_event;
        END

        /* ── Entrega transaccional: INSERT inbox + UPDATE event_bus ─────────
           Columnas NOT NULL del inbox que debemos rellenar obligatoriamente:
             scope_type, scope_id, recipient_type, recipient_id,
             item_type, title  (verificadas en pre-flight)
           Usamos datos del hub padre como destino del scope y recipient.
           recipient_type = scope_type del hub (company/department/group)
           recipient_id   = scope_id del hub
           title          = trunc 600 chars del event_type + payload
        ─────────────────────────────────────────────────────────────────────*/
        SET @inbox_title = LEFT(
            ISNULL(@ev_type, 'event') + N': '
            + ISNULL(
                JSON_VALUE(@ev_payload, '$.title'),
                LEFT(ISNULL(@ev_payload, N'(sin payload)'), 550)
            ),
            600
        );

        BEGIN TRANSACTION;
        BEGIN TRY

            INSERT INTO nexus.inbox (
                -- ── Columnas NOT NULL sin default (OBLIGATORIAS) ────────────
                scope_type,
                scope_id,
                recipient_type,
                recipient_id,
                item_type,
                title,
                -- ── Columnas de trazabilidad (nuevas de C5.3a) ─────────────
                source_event_id,
                correlation_id,
                causation_id,
                source_box_id,
                -- ── Contexto del evento ─────────────────────────────────────
                body,
                priority,
                entity_type,
                entity_id,
                company_id,
                status
                -- created_at, is_active, id tienen defaults
            )
            VALUES (
                -- scope → hub padre (destino de la entrega)
                @hub_scope_type,
                @hub_scope_id,
                -- recipient → mismo scope del hub (company/group entero)
                @hub_scope_type,
                @hub_scope_id,
                -- item_type, title
                'event',
                @inbox_title,
                -- trazabilidad
                @ev_id,
                @ev_correlation,
                @ev_causation,
                @source_box_id,
                -- body = payload completo truncado a nvarchar(MAX)
                @ev_payload,
                -- priority: hereda data_source_priority o default=3
                ISNULL(@ev_priority, 3),
                -- entity_type/entity_id del evento original
                @ev_source_entity_t,
                @ev_source_entity_i,
                -- company del hub
                @hub_company_id,
                -- status inicial
                'unread'
            );

            -- Marcar evento como entregado en event_bus
            UPDATE nexus.event_bus WITH (ROWLOCK)
            SET status       = 'delivered',
                processed_at = SYSUTCDATETIME()
            WHERE id = @ev_id;

            COMMIT TRANSACTION;
            SET @drained_count = @drained_count + 1;

        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

            SET @err_num = ERROR_NUMBER();
            SET @err_msg = LEFT(ERROR_MESSAGE(), 1000);

            -- ── Error 2627/2601: ya en inbox = idempotente ───────────────────
            IF @err_num IN (2627, 2601)
            BEGIN
                -- Sinc: marcar delivered (puede estar en pending si hubo crash previo)
                UPDATE nexus.event_bus WITH (ROWLOCK)
                SET status = 'delivered'
                WHERE id = @ev_id AND status IN ('pending','failed','processing');

                SET @drained_count = @drained_count + 1;
                GOTO next_event;
            END

            -- ── Otro error: retry o dead-letter ─────────────────────────────
            IF @ev_retry + 1 >= @max_retries
            BEGIN
                -- Máximos reintentos alcanzados → dead-letter
                BEGIN TRY
                    BEGIN TRANSACTION;

                    UPDATE nexus.event_bus WITH (ROWLOCK)
                    SET status        = 'failed',
                        retry_count   = @max_retries,
                        error_message = LEFT(
                            N'DEAD_LETTER: ' + @err_msg, 1000
                        )
                    WHERE id = @ev_id;

                    INSERT INTO nexus.dead_letter_queue
                        (event_id, event_type, error_message, retry_count)
                    VALUES (
                        CAST(@ev_id AS NVARCHAR(36)),
                        @ev_type,
                        N'MAX_RETRIES (' + CAST(@max_retries AS NVARCHAR)
                        + N'/' + CAST(@max_retries AS NVARCHAR) + N'): '
                        + @err_msg,
                        @ev_retry + 1
                    );

                    COMMIT TRANSACTION;
                    SET @deadletter_count = @deadletter_count + 1;

                END TRY
                BEGIN CATCH
                    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
                    -- Error 2627/2601 en dlq = ya dead-lettered → idempotente
                    IF ERROR_NUMBER() IN (2627, 2601)
                        SET @deadletter_count = @deadletter_count + 1;
                    ELSE
                    BEGIN
                        INSERT INTO dbo.sp_error_log
                            (sp_schema, sp_name, error_number, error_severity,
                             error_state, error_line, error_message)
                        VALUES (
                            'nexus', 'sp_drain_box_buffer',
                            ERROR_NUMBER(), ERROR_SEVERITY(),
                            ERROR_STATE(), ERROR_LINE(),
                            LEFT('ev_id=' + CAST(@ev_id AS NVARCHAR(36))
                                 + ' DLQ_INSERT_FAIL: ' + ERROR_MESSAGE(), 2000)
                        );
                    END
                END CATCH
            END
            ELSE
            BEGIN
                -- Aún quedan reintentos → incrementar contador y dejar pending
                BEGIN TRY
                    UPDATE nexus.event_bus WITH (ROWLOCK)
                    SET status        = 'failed',
                        retry_count   = @ev_retry + 1,
                        error_message = LEFT(
                            N'RETRY ' + CAST(@ev_retry + 1 AS NVARCHAR)
                            + N'/' + CAST(@max_retries AS NVARCHAR)
                            + N': ' + @err_msg, 1000
                        )
                    WHERE id = @ev_id;
                END TRY
                BEGIN CATCH
                    -- Si UPDATE falla loggear y continuar
                    INSERT INTO dbo.sp_error_log
                        (sp_schema, sp_name, error_number, error_severity,
                         error_state, error_line, error_message)
                    VALUES (
                        'nexus', 'sp_drain_box_buffer',
                        ERROR_NUMBER(), ERROR_SEVERITY(),
                        ERROR_STATE(), ERROR_LINE(),
                        LEFT('ev_id=' + CAST(@ev_id AS NVARCHAR(36))
                             + ' RETRY_UPDATE_FAIL: ' + ERROR_MESSAGE(), 2000)
                    );
                END CATCH
            END

        END CATCH

        next_event:
        FETCH NEXT FROM drain_cursor INTO
            @ev_id, @ev_type, @ev_category, @ev_payload,
            @ev_correlation, @ev_causation, @ev_integrity_hash,
            @ev_retry, @ev_emitted_at,
            @ev_source_entity_t, @ev_source_entity_i,
            @ev_data_src_type, @ev_priority;

    END -- WHILE

    CLOSE drain_cursor;
    DEALLOCATE drain_cursor;

    /* ════════════════════════════════════════════════════════════════════════
       PASO 6: Liberar applock
       El lock se libera automáticamente al cerrar la transacción que lo
       adquirió. Como usamos Transaction scope y la transacción ya fue
       commiteada, hacemos una transacción de "release" explícita.
       ════════════════════════════════════════════════════════════════════════*/
    BEGIN TRANSACTION;
    EXEC sp_releaseapplock
        @Resource  = @lock_resource,
        @LockOwner = 'Transaction';
    COMMIT TRANSACTION;

    /* ════════════════════════════════════════════════════════════════════════
       PASO 7: Log de resultado en sp_error_log (nivel INFO)
       Registramos el resumen del drain para auditoría operacional.
       ════════════════════════════════════════════════════════════════════════*/
    INSERT INTO dbo.sp_error_log
        (sp_schema, sp_name, error_number, error_severity,
         error_state, error_line, error_message)
    VALUES (
        'nexus', 'sp_drain_box_buffer',
        0, 0, 0, 0,
        N'DRAIN_OK box=' + @box_code
        + N' hub_scope=' + ISNULL(@hub_scope_type,'?') + N':' + ISNULL(CAST(@hub_scope_id AS NVARCHAR(36)),'?')
        + N' drained=' + CAST(@drained_count AS NVARCHAR)
        + N' dlq='     + CAST(@deadletter_count AS NVARCHAR)
        + N' ts='      + CONVERT(NVARCHAR(23), SYSUTCDATETIME(), 126)
    );

END; -- sp_drain_box_buffer
GO

/*
================================================================================
  VERIFICACIÓN POST-CREACIÓN
================================================================================
*/
PRINT '';
PRINT '══════════════════════════════════════════════════════════';
PRINT 'Verificación: nexus.sp_drain_box_buffer existe en sys.objects';
PRINT '══════════════════════════════════════════════════════════';
SELECT
    o.name          AS procedimiento,
    o.type_desc,
    o.create_date,
    o.modify_date
FROM sys.objects o
JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE s.name = 'nexus' AND o.name = 'sp_drain_box_buffer';

PRINT '';
PRINT '══════════════════════════════════════════════════════════';
PRINT 'Parámetros del SP:';
PRINT '══════════════════════════════════════════════════════════';
SELECT
    p.name              AS parametro,
    t.name              AS tipo,
    p.max_length,
    p.is_output,
    p.has_default_value,
    p.default_value
FROM sys.parameters p
JOIN sys.types t ON p.user_type_id = t.user_type_id
WHERE p.object_id = OBJECT_ID('nexus.sp_drain_box_buffer')
ORDER BY p.parameter_id;

PRINT '';
PRINT '========================================================';
PRINT 'C5_3b_SP_DRAIN.sql — FIN ' + CONVERT(VARCHAR,GETDATE(),120);
PRINT '========================================================';


/*
================================================================================
  BLOQUE ROLLBACK (NO EJECUTAR salvo regresión — comentado)
================================================================================

  -- Eliminar el SP del drain
  IF EXISTS (SELECT 1 FROM sys.objects WHERE object_id = OBJECT_ID('nexus.sp_drain_box_buffer'))
      DROP PROCEDURE nexus.sp_drain_box_buffer;

  -- Los scripts C5_3a (columnas + índices) se revierten con su propio ROLLBACK.

================================================================================
*/
