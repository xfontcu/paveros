-- ============================================================================
-- sp_replay_audit_logs_to_central.sql
-- SEMANA 1 / EQUIPO A / A1 -- Descentralizacion SQL: sync 48 departamentos
-- BD: PaverBD_STAGING | Patron: hash-chain federada, fail-closed
--
-- REQUISITO DE EJECUCION: QUOTED_IDENTIFIER ON (SSMS por defecto; sqlcmd -I).
--
-- DECISION DE DISENO (no obvia):
--   dbo.audit_ledger tiene su cadena de hashes PROPIA, mantenida por el trigger
--   dbo.tr_audit_ledger_hash_chain con dbo.fn_audit_compute_hash(audit_id,
--   table_name, operation, user_name, created_at). Insertar ahi hashes calculados
--   con la formula de los deptos romperia la verificacion de esa cadena.
--   Por eso el ledger central FEDERADO de replay es sync.audit_ledger_central:
--   una cadena independiente POR DEPARTAMENTO (previous_hash -> current_hash,
--   genesis = 64 ceros), y el RESULTADO de cada replay se registra en
--   audit.audit_ledger. Asi ninguna de las dos cadenas se contamina.
--
-- FAIL-CLOSED:
--   La cadena completa del lote se verifica ANTES de escribir nada en central.
--   Al primer previous_hash que no coincida: no se persiste NINGUNA entrada del
--   lote, la entrada envenenada (poison-pill) se marca FAILED con el motivo y las
--   posteriores permanecen PENDING_REPLAY (pueden ser validas tras reparar la
--   cadena en origen). El fallo de integridad se DEVUELVE como dato
--   (@integrity_failures = 1, RETURN 1) y queda auditado; no se lanza excepcion
--   porque T-SQL no devuelve parametros OUTPUT cuando el procedimiento lanza,
--   y el orquestador necesita el contador para decidir. Los errores de sistema
--   (FK, deadlock, etc.) si lanzan (51034).
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'sync') IS NULL
    EXEC (N'CREATE SCHEMA sync AUTHORIZATION dbo;');
GO

IF OBJECT_ID(N'sync.depto_registry', N'U') IS NULL
BEGIN
    CREATE TABLE sync.depto_registry (
        depto_id      INT              NOT NULL CONSTRAINT pk_sync_depto_registry PRIMARY KEY,
        depto_code    VARCHAR(30)      NOT NULL CONSTRAINT uq_sync_depto_registry_code UNIQUE,
        department_id UNIQUEIDENTIFIER NULL,
        is_active     BIT              NOT NULL CONSTRAINT df_sync_depto_registry_active DEFAULT (1),
        created_at    DATETIME2(7)     NOT NULL CONSTRAINT df_sync_depto_registry_created DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT ck_sync_depto_registry_id CHECK (depto_id BETWEEN 1 AND 999)
    );
END
GO

IF OBJECT_ID(N'sync.sync_state', N'U') IS NULL
BEGIN
    CREATE TABLE sync.sync_state (
        source_depto_id         INT          NOT NULL CONSTRAINT pk_sync_sync_state PRIMARY KEY,
        last_stock_sync_at      DATETIME2(7) NOT NULL CONSTRAINT df_sync_state_last_stock DEFAULT ('1900-01-01'),
        last_audit_hash         CHAR(64)     NULL,
        reported_schema_version INT          NULL,
        last_validation_at      DATETIME2(7) NULL,
        last_validation_result  BIT          NULL,
        updated_at              DATETIME2(7) NOT NULL CONSTRAINT df_sync_state_updated DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT fk_sync_state_depto FOREIGN KEY (source_depto_id) REFERENCES sync.depto_registry (depto_id)
    );
END
GO

-- Entradas de audit-log de los deptos pendientes de replay.
IF OBJECT_ID(N'sync.audit_log_inbound', N'U') IS NULL
BEGIN
    CREATE TABLE sync.audit_log_inbound (
        entry_id        BIGINT IDENTITY (1, 1) NOT NULL CONSTRAINT pk_sync_ali PRIMARY KEY,
        source_depto_id INT           NOT NULL,
        entry_seq       BIGINT        NOT NULL,  -- secuencia monotona asignada en el depto origen
        entry_data      NVARCHAR(MAX) NOT NULL,
        previous_hash   CHAR(64)      NOT NULL,  -- hex SHA2_256 de la entrada anterior de la cadena del depto
        status          VARCHAR(20)   NOT NULL CONSTRAINT df_sync_ali_status DEFAULT ('PENDING_REPLAY'),
        received_at     DATETIME2(7)  NOT NULL CONSTRAINT df_sync_ali_received DEFAULT (SYSUTCDATETIME()),
        replayed_at     DATETIME2(7)  NULL,
        failure_reason  NVARCHAR(500) NULL,
        CONSTRAINT fk_sync_ali_depto FOREIGN KEY (source_depto_id) REFERENCES sync.depto_registry (depto_id),
        CONSTRAINT uq_sync_ali_seq UNIQUE (source_depto_id, entry_seq),
        CONSTRAINT ck_sync_ali_status CHECK (status IN ('PENDING_REPLAY', 'REPLAYED', 'FAILED')),
        CONSTRAINT ck_sync_ali_prevhash CHECK (previous_hash NOT LIKE '%[^0-9A-Fa-f]%')
    );
END
GO

-- Ledger central federado: cadena de hashes verificada, una por departamento.
IF OBJECT_ID(N'sync.audit_ledger_central', N'U') IS NULL
BEGIN
    CREATE TABLE sync.audit_ledger_central (
        ledger_id       BIGINT IDENTITY (1, 1) NOT NULL CONSTRAINT pk_sync_alc PRIMARY KEY,
        source_depto_id INT           NOT NULL,
        entry_seq       BIGINT        NOT NULL,
        entry_data      NVARCHAR(MAX) NOT NULL,
        previous_hash   CHAR(64)      NOT NULL,
        current_hash    CHAR(64)      NOT NULL,
        replayed_at     DATETIME2(7)  NOT NULL CONSTRAINT df_sync_alc_replayed DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT fk_sync_alc_depto FOREIGN KEY (source_depto_id) REFERENCES sync.depto_registry (depto_id),
        CONSTRAINT uq_sync_alc_seq UNIQUE (source_depto_id, entry_seq)
    );
END
GO

CREATE OR ALTER PROCEDURE sync.sp_replay_audit_logs_to_central
    @source_depto_id    INT,
    @batch_size         INT = 1000,
    @entries_replayed   INT = NULL OUTPUT,
    @integrity_failures INT = NULL OUTPUT  -- 0 o 1: fail-closed aborta en el primer fallo
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg           NVARCHAR(2048),
            @GENESIS       CHAR(64) = REPLICATE('0', 64),
            @run_hash      CHAR(64),
            @n             INT,
            @i             INT = 1,
            @entry_id      BIGINT,
            @entry_seq     BIGINT,
            @prev          CHAR(64),
            @data          NVARCHAR(MAX),
            @poison_id     BIGINT = NULL,
            @poison_seq    BIGINT,
            @poison_prev   CHAR(64),
            @expected_hash CHAR(64),
            @details       NVARCHAR(MAX);
    SET @entries_replayed   = 0;
    SET @integrity_failures = 0;

    IF ISNULL(IS_ROLEMEMBER(N'db_owner'), 0) <> 1 AND ISNULL(IS_ROLEMEMBER(N'rls_admin_bypass'), 0) <> 1
    BEGIN
        SET @msg = N'sp_replay_audit_logs_to_central: la sesion no tiene visibilidad completa bajo RLS '
                 + N'(se requiere rol db_owner o rls_admin_bypass). Ejecute con la cuenta de servicio '
                 + N'de sincronizacion.';
        THROW 51030, @msg, 1;
    END

    IF NOT EXISTS (SELECT 1 FROM sync.depto_registry WHERE depto_id = @source_depto_id AND is_active = 1)
    BEGIN
        SET @msg = CONCAT(N'sp_replay_audit_logs_to_central: el depto ', @source_depto_id,
                          N' no esta registrado o esta inactivo en sync.depto_registry. ',
                          N'De de alta el departamento antes de sincronizar.');
        THROW 51031, @msg, 1;
    END

    IF @batch_size IS NULL OR @batch_size < 1 OR @batch_size > 10000
    BEGIN
        SET @msg = CONCAT(N'sp_replay_audit_logs_to_central: @batch_size invalido (',
                          ISNULL(CONVERT(VARCHAR(20), @batch_size), 'NULL'),
                          N'). Rango permitido: 1 a 10000.');
        THROW 51033, @msg, 1;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO sync.sync_state (source_depto_id)
        SELECT @source_depto_id
        WHERE NOT EXISTS (SELECT 1 FROM sync.sync_state WITH (UPDLOCK, HOLDLOCK)
                          WHERE source_depto_id = @source_depto_id);

        -- UPDLOCK sobre la fila de estado serializa replays concurrentes del mismo depto.
        SELECT @run_hash = ISNULL(last_audit_hash, @GENESIS)
        FROM sync.sync_state WITH (UPDLOCK, HOLDLOCK)
        WHERE source_depto_id = @source_depto_id;

        DECLARE @batch TABLE (
            rn            INT           NOT NULL PRIMARY KEY,
            entry_id      BIGINT        NOT NULL,
            entry_seq     BIGINT        NOT NULL,
            entry_data    NVARCHAR(MAX) NOT NULL,
            previous_hash CHAR(64)      NOT NULL,
            computed_hash CHAR(64)      NULL
        );

        INSERT INTO @batch (rn, entry_id, entry_seq, entry_data, previous_hash)
        SELECT TOP (@batch_size)
               ROW_NUMBER() OVER (ORDER BY i.entry_seq),
               i.entry_id, i.entry_seq, i.entry_data, UPPER(i.previous_hash)
        FROM sync.audit_log_inbound i
        WHERE i.source_depto_id = @source_depto_id
          AND i.status = 'PENDING_REPLAY'
        ORDER BY i.entry_seq;

        SELECT @n = COUNT(*) FROM @batch;

        -- Fase 1: verificacion completa de la cadena en memoria, sin escribir en central.
        WHILE @i <= @n
        BEGIN
            SELECT @entry_id = entry_id, @entry_seq = entry_seq,
                   @prev = previous_hash, @data = entry_data
            FROM @batch WHERE rn = @i;

            IF @prev <> @run_hash
            BEGIN
                SELECT @poison_id = @entry_id, @poison_seq = @entry_seq,
                       @poison_prev = @prev, @expected_hash = @run_hash;
                BREAK;
            END

            -- current = SHA2_256(previous_hash + entry_data), hex en mayusculas.
            SELECT @run_hash = CONVERT(CHAR(64),
                       HASHBYTES('SHA2_256', CONVERT(NVARCHAR(MAX), @run_hash) + @data), 2);

            UPDATE @batch SET computed_hash = @run_hash WHERE rn = @i;
            SET @i += 1;
        END

        IF @poison_id IS NOT NULL
        BEGIN
            -- Fail-closed: se descarta el lote COMPLETO (nada se ha escrito en central).
            ROLLBACK TRANSACTION;
            SET @integrity_failures = 1;
            SET @entries_replayed   = 0;

            UPDATE sync.audit_log_inbound
            SET status         = 'FAILED',
                failure_reason = CONCAT('HASH_CHAIN_MISMATCH: previous_hash recibido ', @poison_prev,
                                        ' pero la cabeza de cadena central es ', @expected_hash)
            WHERE entry_id = @poison_id;

            SET @msg = CONCAT(N'sp_replay_audit_logs_to_central: FALLO DE INTEGRIDAD en depto ', @source_depto_id,
                              N', entrada entry_id=', @poison_id, N' (entry_seq=', @poison_seq,
                              N'): previous_hash=', @poison_prev, N' no coincide con la cabeza de cadena central ',
                              @expected_hash, N'. NINGUNA entrada del lote fue persistida (fail-closed). ',
                              N'La entrada quedo FAILED (poison-pill); las posteriores siguen PENDING_REPLAY. ',
                              N'Verifique la cadena en el depto origen antes de reintentar.');

            INSERT INTO audit.audit_ledger
                (id, entity_type, entity_id, action, changed_by, [timestamp], details,
                 company_id, is_active, created_at, created_by)
            VALUES
                (NEWID(), N'sync.audit_replay', NULL, N'SYNC_AUDIT_REPLAY_INTEGRITY_FAIL', NULL,
                 SYSUTCDATETIME(), LEFT(@msg, 4000), NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());

            RETURN 1;
        END

        -- Fase 2: cadena verificada; persistencia set-based del lote completo.
        INSERT INTO sync.audit_ledger_central
            (source_depto_id, entry_seq, entry_data, previous_hash, current_hash)
        SELECT @source_depto_id, b.entry_seq, b.entry_data, b.previous_hash, b.computed_hash
        FROM @batch b;

        UPDATE i
        SET i.status      = 'REPLAYED',
            i.replayed_at = SYSUTCDATETIME()
        FROM sync.audit_log_inbound i
        INNER JOIN @batch b ON b.entry_id = i.entry_id;

        UPDATE sync.sync_state
        SET last_audit_hash = @run_hash,
            updated_at      = SYSUTCDATETIME()
        WHERE source_depto_id = @source_depto_id
          AND @n > 0;

        SET @entries_replayed = @n;

        SET @details = (SELECT @source_depto_id    AS source_depto_id,
                               @entries_replayed   AS entries_replayed,
                               @integrity_failures AS integrity_failures,
                               @run_hash           AS chain_head_hash
                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

        INSERT INTO audit.audit_ledger
            (id, entity_type, entity_id, action, changed_by, [timestamp], details,
             company_id, is_active, created_at, created_by)
        VALUES
            (NEWID(), N'sync.audit_replay', NULL, N'SYNC_AUDIT_REPLAY_COMPLETED', NULL,
             SYSUTCDATETIME(), @details, NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @entries_replayed = 0;
        SET @msg = CONCAT(N'sp_replay_audit_logs_to_central fallo para depto ', @source_depto_id,
                          N' (error ', ERROR_NUMBER(), N', linea ', ERROR_LINE(), N'): ', ERROR_MESSAGE(),
                          N'. El lote quedo SIN procesar (rollback completo). Revise sync.audit_log_inbound ',
                          N'y el estado de cadena en sync.sync_state.last_audit_hash.');

        BEGIN TRY
            INSERT INTO audit.audit_ledger
                (id, entity_type, entity_id, action, changed_by, [timestamp], details,
                 company_id, is_active, created_at, created_by)
            VALUES
                (NEWID(), N'sync.audit_replay', NULL, N'SYNC_AUDIT_REPLAY_FAILED', NULL,
                 SYSUTCDATETIME(), LEFT(@msg, 4000), NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());
        END TRY
        BEGIN CATCH
        END CATCH;

        THROW 51034, @msg, 1;
    END CATCH
END;
GO
