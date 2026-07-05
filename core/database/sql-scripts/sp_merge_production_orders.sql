-- ============================================================================
-- sp_merge_production_orders.sql
-- SEMANA 1 / EQUIPO A / A1 -- Descentralizacion SQL: sync 48 departamentos
-- BD: PaverBD_STAGING | Patron: merge con resolucion de conflictos "central wins"
--
-- REQUISITO DE EJECUCION: QUOTED_IDENTIFIER ON (SSMS por defecto; sqlcmd -I).
--
-- SEMANTICA DE RESOLUCION (no obvia):
--   @force_central_override = 1 (defecto): central gana si
--       central.modified_at >= depto.modified_at (empates para central).
--   @force_central_override = 0: last-writer-wins estricto, central gana solo si
--       central.modified_at > depto.modified_at (empates para el depto).
--   Cuando gana el depto se respalda ANTES la version central en sync.po_history
--   (side = CENTRAL_PRIOR) y se aplica la version del depto. Cuando gana central,
--   la version rechazada del depto queda en sync.po_history (side = DEPTO_REJECTED).
--   Ambos lados quedan siempre recuperables.
--
--   Columnas inmutables en el merge: id, po_number, die_id, company_id, created_*.
--   po_number es clave de negocio con indice UNIQUE global (uq_po_number); un
--   po_number nuevo que colisione con otra orden central distinta aborta el lote.
--
-- MITIGACION DE DEADLOCK (SEMANA 2, A2.2 — hallazgo del test concurrente):
--   Con 6 sesiones simultaneas (deptos distintos), los range-locks SERIALIZABLE
--   sobre el PK de production.production_orders (po_id = NEWID(), rangos
--   solapados entre sesiones) producian Msg 1205 en 4/6 sesiones (medido
--   2026-07-05; rollback atomico correcto, lote recuperable, pero criterio
--   Gate 2 = 0 deadlocks). Fix estructural: sp_getapplock EXCLUSIVE con
--   @LockOwner='Transaction' — implementa literalmente la intencion de la
--   spec A4 de Semana 1 ("exclusive access during merge"): los merges de
--   deptos se serializan entre si de forma determinista y el lock se libera
--   solo con COMMIT/ROLLBACK (sin cleanup manual; el rechazo de applocks en
--   ADR-040 aplicaba a locks de larga vida propiedad de sesion para workers
--   singleton, no a locks transaccionales). SERIALIZABLE se conserva frente
--   a escritores OLTP ajenos a la capa sync. Timeout 60 s => THROW 51024
--   (el orquestador reintenta el depto en la siguiente ventana).
--   Retest 2026-07-05: 6/6 sesiones OK, 48/48 POs, 0 deadlocks.
--
-- CORRECCIONES PREVIAS OBLIGATORIAS (2 bloqueadores detectados en verificacion;
-- ambos hacian fallar CUALQUIER INSERT en production.production_orders):
--   1) production.TR_production_order_gates declaraba @company_id TINYINT siendo
--      production_orders.company_id UNIQUEIDENTIFIER => error de conversion
--      implicita en cada INSERT. quality.sp_generate_of_gates espera
--      @company_id UNIQUEIDENTIFIER (verificado en sys.parameters). Se corrige
--      el tipo; el resto del trigger es identico.
--   2) production.TR_readiness_check_notify insertaba en maintenance.audit_ledger
--      sin performed_by (UNIQUEIDENTIFIER NOT NULL, sin DEFAULT) => violacion de
--      NOT NULL en cada INSERT. Se anade performed_by = created_by de la orden
--      insertada (el actor que creo la orden); el resto del trigger es identico.
--   3) El mismo trigger usaba action='READINESS_CHECK', valor rechazado por el
--      CHECK ck_audit_ledger_action (vocabulario cerrado INSERT/UPDATE/SOFT_DELETE;
--      no se relaja un constraint del ledger de auditoria). Se registra como
--      action='INSERT' (el evento origen) y el marcador READINESS_CHECK viaja
--      dentro de new_values junto al resultado JSON.
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER production.TR_production_order_gates
ON production.production_orders
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- For each new production order, generate the 6 quality gates
    DECLARE @of_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER;

    DECLARE gate_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, company_id FROM inserted;

    OPEN gate_cursor;
    FETCH NEXT FROM gate_cursor INTO @of_id, @company_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC quality.sp_generate_of_gates @of_id = @of_id, @company_id = @company_id;
        FETCH NEXT FROM gate_cursor INTO @of_id, @company_id;
    END

    CLOSE gate_cursor;
    DEALLOCATE gate_cursor;
END
GO

CREATE OR ALTER TRIGGER production.TR_readiness_check_notify
ON production.production_orders
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @po_id UNIQUEIDENTIFIER;
    DECLARE @result NVARCHAR(MAX);
    DECLARE @company_id UNIQUEIDENTIFIER;
    DECLARE @created_by UNIQUEIDENTIFIER;

    DECLARE po_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, company_id, created_by FROM inserted WHERE die_id IS NOT NULL;

    OPEN po_cursor;
    FETCH NEXT FROM po_cursor INTO @po_id, @company_id, @created_by;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC production.sp_validate_production_readiness
            @production_order_id = @po_id,
            @result_json = @result OUTPUT;

        INSERT INTO maintenance.audit_ledger (
            id, company_id, table_name, record_id, action,
            new_values, performed_by, performed_at, created_at, is_active
        ) VALUES (
            NEWID(), @company_id, 'production.production_orders', @po_id,
            'INSERT', CONCAT(N'{"check_type":"READINESS_CHECK","result":', ISNULL(@result, N'null'), N'}'),
            @created_by, SYSDATETIME(), SYSDATETIME(), 1
        );

        FETCH NEXT FROM po_cursor INTO @po_id, @company_id, @created_by;
    END;

    CLOSE po_cursor;
    DEALLOCATE po_cursor;
END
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

-- Staging de entrada de ordenes de produccion desde los deptos.
IF OBJECT_ID(N'sync.production_orders_inbound', N'U') IS NULL
BEGIN
    CREATE TABLE sync.production_orders_inbound (
        inbound_id        BIGINT IDENTITY (1, 1) NOT NULL CONSTRAINT pk_sync_poi PRIMARY KEY,
        source_depto_id   INT              NOT NULL,
        po_id             UNIQUEIDENTIFIER NOT NULL,
        po_number         VARCHAR(30)      NOT NULL,
        row_version       INT              NOT NULL,
        depto_modified_at DATETIME2(7)     NOT NULL,
        die_id            UNIQUEIDENTIFIER NOT NULL,
        product_id        UNIQUEIDENTIFIER NULL,
        customer_id       UNIQUEIDENTIFIER NULL,
        workcenter_id     UNIQUEIDENTIFIER NULL,
        quantity_ordered  INT              NOT NULL,
        quantity_produced INT              NOT NULL CONSTRAINT df_sync_poi_qprod DEFAULT (0),
        quantity_scrap    INT              NOT NULL CONSTRAINT df_sync_poi_qscrap DEFAULT (0),
        status            VARCHAR(20)      NOT NULL,
        planned_start     DATETIME2(7)     NULL,
        planned_end       DATETIME2(7)     NULL,
        actual_start      DATETIME2(7)     NULL,
        actual_end        DATETIME2(7)     NULL,
        notes             NVARCHAR(MAX)    NULL,
        department_id     UNIQUEIDENTIFIER NULL,
        company_id        UNIQUEIDENTIFIER NOT NULL,
        created_by        UNIQUEIDENTIFIER NOT NULL,  -- -> box00_adn.staff
        received_at       DATETIME2(7)     NOT NULL CONSTRAINT df_sync_poi_received DEFAULT (SYSUTCDATETIME()),
        processed_at      DATETIME2(7)     NULL,
        merge_action      VARCHAR(30)      NULL,
        CONSTRAINT fk_sync_poi_depto FOREIGN KEY (source_depto_id) REFERENCES sync.depto_registry (depto_id),
        CONSTRAINT ck_sync_poi_version CHECK (row_version >= 1),
        CONSTRAINT ck_sync_poi_qty CHECK (quantity_ordered >= 0 AND quantity_produced >= 0 AND quantity_scrap >= 0),
        CONSTRAINT ck_sync_poi_status CHECK (status IN ('planificada', 'preparando', 'en_produccion',
                                                        'pausada', 'completada', 'cancelada')),
        CONSTRAINT ck_sync_poi_action CHECK (merge_action IS NULL OR merge_action IN
            ('INSERTED_NEW', 'MERGED_DEPTO_WINS', 'LOST_TO_CENTRAL', 'SKIPPED_SUPERSEDED'))
    );

    CREATE NONCLUSTERED INDEX ix_sync_poi_pending
        ON sync.production_orders_inbound (source_depto_id, po_id)
        WHERE processed_at IS NULL;
END
GO

-- Historial de versiones desplazadas en cada merge (recuperabilidad total).
IF OBJECT_ID(N'sync.po_history', N'U') IS NULL
BEGIN
    CREATE TABLE sync.po_history (
        history_id      BIGINT IDENTITY (1, 1) NOT NULL CONSTRAINT pk_sync_po_history PRIMARY KEY,
        merge_run_id    UNIQUEIDENTIFIER NOT NULL,
        po_id           UNIQUEIDENTIFIER NOT NULL,
        source_depto_id INT              NOT NULL,
        side            VARCHAR(20)      NOT NULL,
        row_version     INT              NULL,
        modified_at     DATETIME2(7)     NULL,
        payload         NVARCHAR(MAX)    NOT NULL,  -- snapshot JSON completo de la version desplazada
        created_at      DATETIME2(7)     NOT NULL CONSTRAINT df_sync_po_history_created DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT ck_sync_po_history_side CHECK (side IN ('CENTRAL_PRIOR', 'DEPTO_REJECTED'))
    );

    CREATE NONCLUSTERED INDEX ix_sync_po_history_po ON sync.po_history (po_id, created_at);
END
GO

CREATE OR ALTER PROCEDURE sync.sp_merge_production_orders
    @source_depto_id        INT,
    @force_central_override BIT = 1,
    @orders_merged          INT = NULL OUTPUT,  -- insertadas nuevas + actualizadas con version depto
    @orders_lost_to_central INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg          NVARCHAR(2048),
            @merge_run_id UNIQUEIDENTIFIER = NEWID(),
            @conflict_po  VARCHAR(30),
            @details      NVARCHAR(MAX);
    SET @orders_merged          = 0;
    SET @orders_lost_to_central = 0;

    IF ISNULL(IS_ROLEMEMBER(N'db_owner'), 0) <> 1 AND ISNULL(IS_ROLEMEMBER(N'rls_admin_bypass'), 0) <> 1
    BEGIN
        SET @msg = N'sp_merge_production_orders: la sesion no tiene visibilidad completa bajo RLS '
                 + N'(se requiere rol db_owner o rls_admin_bypass). Con visibilidad parcial el merge '
                 + N'no veria ordenes centrales existentes y crearia duplicados. Ejecute con la cuenta '
                 + N'de servicio de sincronizacion.';
        THROW 51020, @msg, 1;
    END

    IF NOT EXISTS (SELECT 1 FROM sync.depto_registry WHERE depto_id = @source_depto_id AND is_active = 1)
    BEGIN
        SET @msg = CONCAT(N'sp_merge_production_orders: el depto ', @source_depto_id,
                          N' no esta registrado o esta inactivo en sync.depto_registry. ',
                          N'De de alta el departamento antes de sincronizar.');
        THROW 51021, @msg, 1;
    END

    BEGIN TRY
        -- SERIALIZABLE: la clasificacion ganador/perdedor y la aplicacion del merge
        -- deben ser atomicas frente a escrituras concurrentes sobre las mismas ordenes.
        SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
        BEGIN TRANSACTION;

        -- Serializacion determinista de merges concurrentes (ver cabecera:
        -- MITIGACION DE DEADLOCK). Lock transaccional: se libera en COMMIT/ROLLBACK.
        DECLARE @lock_rc INT;
        EXEC @lock_rc = sys.sp_getapplock
             @Resource    = N'sync.sp_merge_production_orders',
             @LockMode    = N'Exclusive',
             @LockOwner   = N'Transaction',
             @LockTimeout = 60000;
        IF @lock_rc < 0
        BEGIN
            SET @msg = CONCAT(N'sp_merge_production_orders: timeout (60s) adquiriendo el lock de merge ',
                              N'(sp_getapplock rc=', @lock_rc, N') para depto ', @source_depto_id,
                              N'. Otro merge sigue en curso; reintente el depto en la siguiente ventana.');
            THROW 51024, @msg, 1;
        END

        DECLARE @work TABLE (
            inbound_id          BIGINT           NOT NULL PRIMARY KEY,
            po_id               UNIQUEIDENTIFIER NOT NULL,
            po_number           VARCHAR(30)      NOT NULL,
            row_version         INT              NOT NULL,
            depto_modified_at   DATETIME2(7)     NOT NULL,
            central_exists      BIT              NOT NULL,
            central_modified_at DATETIME2(7)     NULL,
            decision            VARCHAR(30)      NOT NULL
        );

        -- Si un mismo po_id llega varias veces en el lote, solo se evalua la version
        -- mas reciente; las anteriores se marcan SKIPPED_SUPERSEDED.
        WITH latest AS (
            SELECT i.inbound_id, i.po_id, i.po_number, i.row_version, i.depto_modified_at,
                   ROW_NUMBER() OVER (PARTITION BY i.po_id
                                      ORDER BY i.row_version DESC, i.depto_modified_at DESC,
                                               i.inbound_id DESC) AS rn
            FROM sync.production_orders_inbound i
            WHERE i.source_depto_id = @source_depto_id
              AND i.processed_at IS NULL
        )
        INSERT INTO @work (inbound_id, po_id, po_number, row_version, depto_modified_at,
                           central_exists, central_modified_at, decision)
        SELECT l.inbound_id, l.po_id, l.po_number, l.row_version, l.depto_modified_at,
               CASE WHEN po.id IS NULL THEN 0 ELSE 1 END,
               po.modified_at,
               CASE
                   WHEN l.rn > 1 THEN 'SKIPPED_SUPERSEDED'
                   WHEN po.id IS NULL THEN 'INSERTED_NEW'
                   WHEN @force_central_override = 1 AND po.modified_at >= l.depto_modified_at THEN 'LOST_TO_CENTRAL'
                   WHEN @force_central_override = 0 AND po.modified_at >  l.depto_modified_at THEN 'LOST_TO_CENTRAL'
                   ELSE 'MERGED_DEPTO_WINS'
               END
        FROM latest l
        LEFT JOIN production.production_orders po WITH (UPDLOCK, HOLDLOCK) ON po.id = l.po_id;

        -- po_number tiene UNIQUE global: una orden "nueva" cuyo numero ya pertenece a
        -- otra orden central distinta es un conflicto de identidad irresoluble aqui.
        SELECT TOP (1) @conflict_po = w.po_number
        FROM @work w
        WHERE w.decision = 'INSERTED_NEW'
          AND EXISTS (SELECT 1 FROM production.production_orders po WHERE po.po_number = w.po_number);

        IF @conflict_po IS NOT NULL
        BEGIN
            SET @msg = CONCAT(N'sp_merge_production_orders: conflicto de identidad en depto ', @source_depto_id,
                              N': el po_number ''', @conflict_po,
                              N''' ya existe en central con otro id (indice unico uq_po_number). ',
                              N'Reconcilie el po_id en el depto origen; el lote quedo SIN procesar.');
            THROW 51022, @msg, 1;
        END

        -- Respaldo del lado desplazado ANTES de aplicar cambios.
        INSERT INTO sync.po_history (merge_run_id, po_id, source_depto_id, side, row_version, modified_at, payload)
        SELECT @merge_run_id, w.po_id, @source_depto_id, 'CENTRAL_PRIOR', w.row_version, po.modified_at,
               (SELECT po.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        FROM @work w
        INNER JOIN production.production_orders po ON po.id = w.po_id
        WHERE w.decision = 'MERGED_DEPTO_WINS';

        INSERT INTO sync.po_history (merge_run_id, po_id, source_depto_id, side, row_version, modified_at, payload)
        SELECT @merge_run_id, w.po_id, @source_depto_id, 'DEPTO_REJECTED', w.row_version, w.depto_modified_at,
               (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        FROM @work w
        INNER JOIN sync.production_orders_inbound i ON i.inbound_id = w.inbound_id
        WHERE w.decision = 'LOST_TO_CENTRAL';

        UPDATE po
        SET po.product_id        = i.product_id,
            po.customer_id       = i.customer_id,
            po.workcenter_id     = i.workcenter_id,
            po.quantity_ordered  = i.quantity_ordered,
            po.quantity_produced = i.quantity_produced,
            po.quantity_scrap    = i.quantity_scrap,
            po.status            = i.status,
            po.planned_start     = i.planned_start,
            po.planned_end       = i.planned_end,
            po.actual_start      = i.actual_start,
            po.actual_end        = i.actual_end,
            po.notes             = i.notes,
            po.department_id     = i.department_id,
            po.modified_at       = i.depto_modified_at,
            po.modified_by       = i.created_by
        FROM production.production_orders po
        INNER JOIN @work w ON w.po_id = po.id AND w.decision = 'MERGED_DEPTO_WINS'
        INNER JOIN sync.production_orders_inbound i ON i.inbound_id = w.inbound_id;

        INSERT INTO production.production_orders
            (id, po_number, product_id, die_id, customer_id, workcenter_id,
             quantity_ordered, quantity_produced, quantity_scrap, status,
             planned_start, planned_end, actual_start, actual_end, notes,
             created_at, created_by, modified_at, modified_by, is_active,
             company_id, department_id, is_demo_data)
        SELECT i.po_id, i.po_number, i.product_id, i.die_id, i.customer_id, i.workcenter_id,
               i.quantity_ordered, i.quantity_produced, i.quantity_scrap, i.status,
               i.planned_start, i.planned_end, i.actual_start, i.actual_end, i.notes,
               SYSUTCDATETIME(), i.created_by, i.depto_modified_at, i.created_by, 1,
               i.company_id, i.department_id, 0
        FROM @work w
        INNER JOIN sync.production_orders_inbound i ON i.inbound_id = w.inbound_id
        WHERE w.decision = 'INSERTED_NEW';

        -- Resolucion por orden en el ledger (po_id, accion, ganador), set-based.
        INSERT INTO audit.audit_ledger
            (id, entity_type, entity_id, action, changed_by, [timestamp], details,
             company_id, is_active, created_at, created_by)
        SELECT NEWID(), N'production.production_orders', w.po_id,
               N'SYNC_PO_' + w.decision, NULL, SYSUTCDATETIME(),
               (SELECT w.po_id AS po_id, w.decision AS [action],
                       CASE WHEN w.decision = 'LOST_TO_CENTRAL' THEN 'central' ELSE 'depto' END AS winner,
                       w.row_version AS depto_row_version, @merge_run_id AS merge_run_id
                FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               NULL, 1, SYSUTCDATETIME(), SUSER_SNAME()
        FROM @work w
        WHERE w.decision <> 'SKIPPED_SUPERSEDED';

        UPDATE i
        SET i.processed_at = SYSUTCDATETIME(),
            i.merge_action = w.decision
        FROM sync.production_orders_inbound i
        INNER JOIN @work w ON w.inbound_id = i.inbound_id;

        SELECT @orders_merged          = COUNT(CASE WHEN decision IN ('INSERTED_NEW', 'MERGED_DEPTO_WINS') THEN 1 END),
               @orders_lost_to_central = COUNT(CASE WHEN decision = 'LOST_TO_CENTRAL' THEN 1 END)
        FROM @work;

        SET @details = (SELECT @source_depto_id        AS source_depto_id,
                               @force_central_override AS force_central_override,
                               @merge_run_id           AS merge_run_id,
                               @orders_merged          AS orders_merged,
                               @orders_lost_to_central AS orders_lost_to_central
                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

        INSERT INTO audit.audit_ledger
            (id, entity_type, entity_id, action, changed_by, [timestamp], details,
             company_id, is_active, created_at, created_by)
        VALUES
            (NEWID(), N'sync.production_orders', NULL, N'SYNC_PO_MERGE_COMPLETED', NULL,
             SYSUTCDATETIME(), @details, NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @orders_merged          = 0;
        SET @orders_lost_to_central = 0;

        IF ERROR_NUMBER() = 51022
        BEGIN
            -- Conflicto de identidad ya diagnosticado: registrar y relanzar sin re-envolver.
            SET @msg = ERROR_MESSAGE();
            BEGIN TRY
                INSERT INTO audit.audit_ledger
                    (id, entity_type, entity_id, action, changed_by, [timestamp], details,
                     company_id, is_active, created_at, created_by)
                VALUES
                    (NEWID(), N'sync.production_orders', NULL, N'SYNC_PO_MERGE_FAILED', NULL,
                     SYSUTCDATETIME(), LEFT(@msg, 4000), NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());
            END TRY
            BEGIN CATCH
            END CATCH;
            THROW 51022, @msg, 1;
        END

        SET @msg = CONCAT(N'sp_merge_production_orders fallo para depto ', @source_depto_id,
                          N' (error ', ERROR_NUMBER(), N', linea ', ERROR_LINE(), N'): ', ERROR_MESSAGE(),
                          N'. El lote quedo SIN procesar (rollback completo, merge atomico). Causas tipicas: ',
                          N'FKs inexistentes en central (die_id, company_id, created_by), transicion de estado ',
                          N'bloqueada por gates de material (en_produccion exige lote aprobado) o colision de po_number.');

        BEGIN TRY
            INSERT INTO audit.audit_ledger
                (id, entity_type, entity_id, action, changed_by, [timestamp], details,
                 company_id, is_active, created_at, created_by)
            VALUES
                (NEWID(), N'sync.production_orders', NULL, N'SYNC_PO_MERGE_FAILED', NULL,
                 SYSUTCDATETIME(), LEFT(@msg, 4000), NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());
        END TRY
        BEGIN CATCH
        END CATCH;

        THROW 51023, @msg, 1;
    END CATCH
END;
GO
