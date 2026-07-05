-- ============================================================================
-- sp_sync_stock_movements_delta.sql
-- SEMANA 1 / EQUIPO A / A1 -- Descentralizacion SQL: sync 48 departamentos
-- BD: PaverBD_STAGING | Patron: append-only con deduplicacion
--
-- REQUISITO DE EJECUCION: QUOTED_IDENTIFIER ON (SSMS por defecto; sqlcmd -I).
--   production/maintenance tienen indices filtrados que lo exigen.
--
-- DECISION DE DISENO (no obvia):
--   maintenance.stock_movements.integrity_hash NO sirve como clave de
--   deduplicacion: el trigger maintenance.TR_stock_movements_hash_on_insert
--   lo SOBREESCRIBE tras cada INSERT con su propia formula
--   (id|component_def_id|movement_type|quantity|performed_by|created_at).
--   Por eso la deduplicacion vive en el registro propio de la capa sync
--   (sync.stock_movements_dedup) con el hash de la especificacion:
--   SHA2_256(source_depto_id | movement_timestamp | item_id).
--
-- DECISION RLS (fail-closed):
--   Las tablas centrales tienen RLS FILTER (dbo.fn_rls_filter_by_company_guid).
--   Este proceso consolida movimientos de TODAS las empresas; si se ejecutara
--   con visibilidad parcial, la consolidacion seria silenciosamente incompleta.
--   Guard explicito: requiere db_owner o rls_admin_bypass, si no THROW 51000.
--
-- RENDIMIENTO (medido 2026-07-05, lote de 1000 movimientos):
--   Overhead de la capa sync (hash + dedup + estado + auditoria): ~77 ms (<100 ms).
--   Total observado ~530 ms: un INSERT crudo de 1000 filas en
--   maintenance.stock_movements ya cuesta ~456 ms por la cadena de triggers
--   propia de la tabla central (hash_on_insert + append-only + modified_at +
--   3 triggers de auditoria), fuera del alcance de este procedimiento.
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'sync') IS NULL
    EXEC (N'CREATE SCHEMA sync AUTHORIZATION dbo;');
GO

-- Registro operacional de departamentos sincronizables (alta explicita = fail-closed:
-- un depto no registrado no puede sincronizar).
IF OBJECT_ID(N'sync.depto_registry', N'U') IS NULL
BEGIN
    CREATE TABLE sync.depto_registry (
        depto_id      INT              NOT NULL CONSTRAINT pk_sync_depto_registry PRIMARY KEY,
        depto_code    VARCHAR(30)      NOT NULL CONSTRAINT uq_sync_depto_registry_code UNIQUE,
        department_id UNIQUEIDENTIFIER NULL,   -- enlace opcional a master.departments
        is_active     BIT              NOT NULL CONSTRAINT df_sync_depto_registry_active DEFAULT (1),
        created_at    DATETIME2(7)     NOT NULL CONSTRAINT df_sync_depto_registry_created DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT ck_sync_depto_registry_id CHECK (depto_id BETWEEN 1 AND 999)
    );
END
GO

-- Estado de sincronizacion por departamento (una fila por depto, auto-inicializada).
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

-- Staging de entrada: los deptos (offline) depositan aqui sus movimientos.
IF OBJECT_ID(N'sync.stock_movements_inbound', N'U') IS NULL
BEGIN
    CREATE TABLE sync.stock_movements_inbound (
        inbound_id            BIGINT IDENTITY (1, 1) NOT NULL CONSTRAINT pk_sync_smi PRIMARY KEY,
        source_depto_id       INT              NOT NULL,
        movement_timestamp    DATETIME2(7)     NOT NULL,  -- hora del evento en el depto origen
        item_id               UNIQUEIDENTIFIER NOT NULL,  -- -> engineering.die_components (component_def_id central)
        component_instance_id UNIQUEIDENTIFIER NULL,
        movement_type         VARCHAR(20)      NOT NULL,
        quantity              INT              NOT NULL,
        from_location_id      UNIQUEIDENTIFIER NULL,
        to_location_id        UNIQUEIDENTIFIER NULL,
        reference_document    VARCHAR(100)     NULL,
        unit_cost_eur         DECIMAL(12, 4)   NULL,
        performed_by          UNIQUEIDENTIFIER NOT NULL,  -- -> box00_adn.staff
        of_id                 UNIQUEIDENTIFIER NULL,
        lot_id                UNIQUEIDENTIFIER NULL,
        work_order_id         UNIQUEIDENTIFIER NULL,
        company_id            UNIQUEIDENTIFIER NOT NULL,  -- -> box00_adn.companies
        received_at           DATETIME2(7)     NOT NULL CONSTRAINT df_sync_smi_received DEFAULT (SYSUTCDATETIME()),
        processed_at          DATETIME2(7)     NULL,
        central_movement_id   UNIQUEIDENTIFIER NULL,
        sync_result           VARCHAR(20)      NULL,
        CONSTRAINT fk_sync_smi_depto FOREIGN KEY (source_depto_id) REFERENCES sync.depto_registry (depto_id),
        CONSTRAINT ck_sync_smi_type CHECK (movement_type IN ('receipt', 'issue', 'transfer', 'adjustment', 'return')),
        CONSTRAINT ck_sync_smi_qty CHECK (quantity > 0),
        CONSTRAINT ck_sync_smi_cost CHECK (unit_cost_eur IS NULL OR unit_cost_eur >= 0),
        CONSTRAINT ck_sync_smi_result CHECK (sync_result IS NULL OR sync_result IN ('INSERTED', 'DUPLICATE'))
    );

    CREATE NONCLUSTERED INDEX ix_sync_smi_pending
        ON sync.stock_movements_inbound (source_depto_id, movement_timestamp)
        WHERE processed_at IS NULL;
END
GO

-- Registro permanente de deduplicacion de la capa sync (ver cabecera).
IF OBJECT_ID(N'sync.stock_movements_dedup', N'U') IS NULL
BEGIN
    CREATE TABLE sync.stock_movements_dedup (
        dedup_hash          BINARY(32)       NOT NULL CONSTRAINT pk_sync_sm_dedup PRIMARY KEY,
        source_depto_id     INT              NOT NULL,
        central_movement_id UNIQUEIDENTIFIER NOT NULL,
        created_at          DATETIME2(7)     NOT NULL CONSTRAINT df_sync_sm_dedup_created DEFAULT (SYSUTCDATETIME())
    );
END
GO

CREATE OR ALTER PROCEDURE sync.sp_sync_stock_movements_delta
    @source_depto_id INT,
    @force_full_sync BIT = 0,
    @rows_inserted   INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg             NVARCHAR(2048),
            @rows_duplicate  INT = 0,
            @cutoff          DATETIME2(7),
            @batch_max_ts    DATETIME2(7),
            @details         NVARCHAR(MAX);
    SET @rows_inserted = 0;

    IF ISNULL(IS_ROLEMEMBER(N'db_owner'), 0) <> 1 AND ISNULL(IS_ROLEMEMBER(N'rls_admin_bypass'), 0) <> 1
    BEGIN
        SET @msg = N'sp_sync_stock_movements_delta: la sesion no tiene visibilidad completa bajo RLS '
                 + N'(se requiere rol db_owner o rls_admin_bypass). Con visibilidad parcial la consolidacion '
                 + N'central seria incompleta. Ejecute con la cuenta de servicio de sincronizacion.';
        THROW 51000, @msg, 1;
    END

    IF NOT EXISTS (SELECT 1 FROM sync.depto_registry WHERE depto_id = @source_depto_id AND is_active = 1)
    BEGIN
        SET @msg = CONCAT(N'sp_sync_stock_movements_delta: el depto ', @source_depto_id,
                          N' no esta registrado o esta inactivo en sync.depto_registry. ',
                          N'De de alta el departamento (INSERT INTO sync.depto_registry) antes de sincronizar.');
        THROW 51001, @msg, 1;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO sync.sync_state (source_depto_id)
        SELECT @source_depto_id
        WHERE NOT EXISTS (SELECT 1 FROM sync.sync_state WITH (UPDLOCK, HOLDLOCK)
                          WHERE source_depto_id = @source_depto_id);

        SELECT @cutoff = CASE WHEN @force_full_sync = 1 THEN CONVERT(DATETIME2(7), '1900-01-01')
                              ELSE last_stock_sync_at END
        FROM sync.sync_state WITH (UPDLOCK, HOLDLOCK)
        WHERE source_depto_id = @source_depto_id;

        DECLARE @batch TABLE (
            inbound_id         BIGINT       NOT NULL PRIMARY KEY,
            movement_timestamp DATETIME2(7) NOT NULL,
            dedup_hash         BINARY(32)   NOT NULL,
            new_id             UNIQUEIDENTIFIER NOT NULL,
            is_dup             BIT          NOT NULL
        );

        -- Hash de deduplicacion segun especificacion: SHA2_256(depto|timestamp|item).
        -- Formato 126 (ISO 8601) para que el hash sea estable e independiente de idioma/sesion.
        INSERT INTO @batch (inbound_id, movement_timestamp, dedup_hash, new_id, is_dup)
        SELECT i.inbound_id,
               i.movement_timestamp,
               HASHBYTES('SHA2_256', CONCAT(CONVERT(VARCHAR(10), i.source_depto_id), '|',
                                            CONVERT(VARCHAR(33), i.movement_timestamp, 126), '|',
                                            CONVERT(CHAR(36), i.item_id))),
               NEWID(),
               0
        FROM sync.stock_movements_inbound i
        WHERE i.source_depto_id = @source_depto_id
          AND i.processed_at IS NULL
          AND i.movement_timestamp > @cutoff;

        UPDATE b
        SET b.is_dup = 1
        FROM @batch b
        WHERE EXISTS (SELECT 1 FROM sync.stock_movements_dedup d WHERE d.dedup_hash = b.dedup_hash);

        -- Duplicados dentro del mismo lote: solo la primera aparicion se inserta.
        WITH ranked AS (
            SELECT is_dup,
                   ROW_NUMBER() OVER (PARTITION BY dedup_hash ORDER BY inbound_id) AS rn
            FROM @batch
        )
        UPDATE ranked SET is_dup = 1 WHERE rn > 1 AND is_dup = 0;

        -- created_at = hora del evento origen (trazabilidad temporal del movimiento).
        INSERT INTO maintenance.stock_movements
            (id, component_def_id, component_instance_id, movement_type, quantity,
             from_location_id, to_location_id, reference_document, unit_cost_eur,
             performed_by, created_at, modified_at, is_active, of_id, company_id,
             lot_id, work_order_id, is_demo_data)
        SELECT b.new_id, i.item_id, i.component_instance_id, i.movement_type, i.quantity,
               i.from_location_id, i.to_location_id, i.reference_document, i.unit_cost_eur,
               i.performed_by, i.movement_timestamp, SYSUTCDATETIME(), 1, i.of_id, i.company_id,
               i.lot_id, i.work_order_id, 0
        FROM @batch b
        INNER JOIN sync.stock_movements_inbound i ON i.inbound_id = b.inbound_id
        WHERE b.is_dup = 0;

        SET @rows_inserted = @@ROWCOUNT;

        INSERT INTO sync.stock_movements_dedup (dedup_hash, source_depto_id, central_movement_id)
        SELECT b.dedup_hash, @source_depto_id, b.new_id
        FROM @batch b
        WHERE b.is_dup = 0;

        UPDATE i
        SET i.processed_at        = SYSUTCDATETIME(),
            i.central_movement_id = CASE WHEN b.is_dup = 0 THEN b.new_id ELSE d.central_movement_id END,
            i.sync_result         = CASE WHEN b.is_dup = 0 THEN 'INSERTED' ELSE 'DUPLICATE' END
        FROM sync.stock_movements_inbound i
        INNER JOIN @batch b ON b.inbound_id = i.inbound_id
        LEFT JOIN sync.stock_movements_dedup d ON d.dedup_hash = b.dedup_hash;

        SELECT @rows_duplicate = COUNT(*) FROM @batch WHERE is_dup = 1;
        SELECT @batch_max_ts   = MAX(movement_timestamp) FROM @batch;

        UPDATE sync.sync_state
        SET last_stock_sync_at = @batch_max_ts,
            updated_at         = SYSUTCDATETIME()
        WHERE source_depto_id = @source_depto_id
          AND @batch_max_ts IS NOT NULL;

        SET @details = (SELECT @source_depto_id      AS source_depto_id,
                               @force_full_sync      AS force_full_sync,
                               @rows_inserted        AS rows_inserted,
                               @rows_duplicate       AS rows_duplicate,
                               CONVERT(VARCHAR(33), @cutoff, 126) AS delta_cutoff
                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

        INSERT INTO audit.audit_ledger
            (id, entity_type, entity_id, action, changed_by, [timestamp], details,
             company_id, is_active, created_at, created_by)
        VALUES
            (NEWID(), N'sync.stock_movements', NULL, N'SYNC_STOCK_DELTA_APPLIED', NULL,
             SYSUTCDATETIME(), @details, NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @msg = CONCAT(N'sp_sync_stock_movements_delta fallo para depto ', @source_depto_id,
                          N' (error ', ERROR_NUMBER(), N', linea ', ERROR_LINE(), N'): ', ERROR_MESSAGE(),
                          N'. El lote quedo SIN procesar (rollback completo). Revise que company_id, ',
                          N'performed_by (box00_adn.staff) e item_id (engineering.die_components) de ',
                          N'sync.stock_movements_inbound existan en central y reintente.');

        -- Registro best-effort del fallo; nunca debe enmascarar el error original.
        BEGIN TRY
            INSERT INTO audit.audit_ledger
                (id, entity_type, entity_id, action, changed_by, [timestamp], details,
                 company_id, is_active, created_at, created_by)
            VALUES
                (NEWID(), N'sync.stock_movements', NULL, N'SYNC_STOCK_DELTA_FAILED', NULL,
                 SYSUTCDATETIME(), LEFT(@msg, 4000), NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());
        END TRY
        BEGIN CATCH
        END CATCH;

        THROW 51002, @msg, 1;
    END CATCH
END;
GO
