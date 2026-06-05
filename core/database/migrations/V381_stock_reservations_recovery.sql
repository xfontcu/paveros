/*
================================================================================
  PaverOS - Migracion V381 - Stock Reservations Recovery
================================================================================
  Numero:      V381
  Nombre:      stock_reservations_recovery
  Fecha:       2026-05-19
  Autores:     Opus (analisis bug + diseno esquema + ADR-006)
               Xavier Fontcuberta (Director, aprobacion textual literal "si lo apruebo")
  ADR:         ADR-006-stock-reservations-recovery (approved 2026-05-19)
  Hilo:        Sesion cierre de hilos abiertos, hilo #5

  Bug que resuelve:
    CLAUDE.md V038 documentaba la creacion de maintenance.stock_reservations
    con 5 FKs, pero la tabla nunca se creo en BD. El codigo
    F:/PaverOS/backend/app/api/routes/work_orders.py:846 la referencia en
    UPDATE dentro del endpoint POST /work-orders/{wo_id}/complete. Sin la
    tabla, completar una OT real devuelve 500 Internal Server Error.

  Alcance:
    - CREATE TABLE maintenance.stock_reservations (16 columnas, PK clustered)
    - 5 FOREIGN KEYs (work_orders, die_components, component_instances,
      companies, users)
    - 4 CHECK CONSTRAINTs (quantity > 0, status valido, consistencia
      consumed_at, consistencia cancelled_at)
    - 3 indices estrategicos (work_order+status, component_def filtered active,
      company+status)
    - Registro en dbo.migration_history

  Normas obligatorias aplicadas:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE
    - ADITIVO: nueva tabla, no modifica nada existente
    - ATOMICO: SET XACT_ABORT ON + BEGIN TRY/BEGIN TRANSACTION/COMMIT/CATCH
    - MENSAJES: castellano sin acentos para compat sqlcmd
    - REGISTRO: insert en migration_history al final

  Compatibilidad backend:
    work_orders.py:846 ejecuta:
      UPDATE maintenance.stock_reservations
      SET status='consumed', consumed_at=SYSDATETIME()
      WHERE work_order_id=? AND status='active'
    Tras V381 esta query funciona correctamente.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- NOTA: NO usar 'USE <db>' aqui. La BD destino se determina por la conexion
-- (sqlcmd -d PaverBD o -d PaverBD_STAGING). Norma project_paverbd.md.

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V381 stock_reservations_recovery: inicio';
    PRINT '';

    ---------------------------------------------------------------------------
    -- 1. Validar dependencias FK destino (fail-fast si falta alguna)
    ---------------------------------------------------------------------------
    IF OBJECT_ID('maintenance.work_orders') IS NULL
        RAISERROR('FK destino maintenance.work_orders no existe.', 16, 1);
    IF OBJECT_ID('engineering.die_components') IS NULL
        RAISERROR('FK destino engineering.die_components no existe.', 16, 1);
    IF OBJECT_ID('engineering.component_instances') IS NULL
        RAISERROR('FK destino engineering.component_instances no existe.', 16, 1);
    IF OBJECT_ID('box00_adn.companies') IS NULL
        RAISERROR('FK destino box00_adn.companies no existe.', 16, 1);
    IF OBJECT_ID('dome_iam.users') IS NULL
        RAISERROR('FK destino dome_iam.users no existe.', 16, 1);

    PRINT '   [OK] 5 tablas destino FK verificadas';

    ---------------------------------------------------------------------------
    -- 2. Crear tabla (idempotente)
    ---------------------------------------------------------------------------
    IF OBJECT_ID('maintenance.stock_reservations', 'U') IS NULL
    BEGIN
        CREATE TABLE maintenance.stock_reservations (
            id                     UNIQUEIDENTIFIER NOT NULL
                                   CONSTRAINT DF_stock_reservations_id DEFAULT NEWSEQUENTIALID(),
            work_order_id          UNIQUEIDENTIFIER NOT NULL,
            component_def_id       UNIQUEIDENTIFIER NOT NULL,
            component_instance_id  UNIQUEIDENTIFIER NULL,
            company_id             UNIQUEIDENTIFIER NOT NULL,
            quantity_reserved      DECIMAL(18,4) NOT NULL,
            status                 VARCHAR(20) NOT NULL
                                   CONSTRAINT DF_stock_reservations_status DEFAULT 'active',
            reserved_at            DATETIME2 NOT NULL
                                   CONSTRAINT DF_stock_reservations_reserved_at DEFAULT SYSDATETIME(),
            consumed_at            DATETIME2 NULL,
            cancelled_at           DATETIME2 NULL,
            expires_at             DATETIME2 NULL,
            reserved_by            UNIQUEIDENTIFIER NOT NULL,
            notes                  NVARCHAR(500) NULL,
            created_at             DATETIME2 NOT NULL
                                   CONSTRAINT DF_stock_reservations_created_at DEFAULT SYSDATETIME(),
            created_by             UNIQUEIDENTIFIER NOT NULL,
            modified_at            DATETIME2 NULL,
            modified_by            UNIQUEIDENTIFIER NULL,
            is_active              BIT NOT NULL
                                   CONSTRAINT DF_stock_reservations_is_active DEFAULT 1,

            CONSTRAINT PK_stock_reservations PRIMARY KEY CLUSTERED (id),

            CONSTRAINT FK_stock_reservations_work_order
                FOREIGN KEY (work_order_id) REFERENCES maintenance.work_orders(id),
            CONSTRAINT FK_stock_reservations_component_def
                FOREIGN KEY (component_def_id) REFERENCES engineering.die_components(id),
            CONSTRAINT FK_stock_reservations_component_instance
                FOREIGN KEY (component_instance_id) REFERENCES engineering.component_instances(id),
            CONSTRAINT FK_stock_reservations_company
                FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
            CONSTRAINT FK_stock_reservations_reserved_by
                FOREIGN KEY (reserved_by) REFERENCES dome_iam.users(id),

            CONSTRAINT CK_stock_reservations_quantity_positive
                CHECK (quantity_reserved > 0),
            CONSTRAINT CK_stock_reservations_status_valid
                CHECK (status IN ('active','consumed','cancelled','expired')),
            CONSTRAINT CK_stock_reservations_consumed_consistency
                CHECK ( (status = 'consumed' AND consumed_at IS NOT NULL)
                     OR (status <> 'consumed' AND consumed_at IS NULL) ),
            CONSTRAINT CK_stock_reservations_cancelled_consistency
                CHECK ( (status = 'cancelled' AND cancelled_at IS NOT NULL)
                     OR (status <> 'cancelled' AND cancelled_at IS NULL) )
        );
        PRINT '   [OK] Tabla maintenance.stock_reservations creada';
    END
    ELSE
    BEGIN
        PRINT '   [SKIP] Tabla maintenance.stock_reservations ya existe (idempotencia)';
    END

    ---------------------------------------------------------------------------
    -- 3. Indices (idempotentes)
    ---------------------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_stock_reservations_work_order_status'
          AND object_id = OBJECT_ID('maintenance.stock_reservations')
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_stock_reservations_work_order_status
            ON maintenance.stock_reservations(work_order_id, status)
            INCLUDE (component_def_id, quantity_reserved);
        PRINT '   [OK] IX_stock_reservations_work_order_status creado';
    END
    ELSE PRINT '   [SKIP] IX_stock_reservations_work_order_status ya existe';

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_stock_reservations_component_def_active'
          AND object_id = OBJECT_ID('maintenance.stock_reservations')
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_stock_reservations_component_def_active
            ON maintenance.stock_reservations(component_def_id)
            INCLUDE (quantity_reserved, reserved_at)
            WHERE status = 'active';
        PRINT '   [OK] IX_stock_reservations_component_def_active creado (filtered)';
    END
    ELSE PRINT '   [SKIP] IX_stock_reservations_component_def_active ya existe';

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_stock_reservations_company_status'
          AND object_id = OBJECT_ID('maintenance.stock_reservations')
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_stock_reservations_company_status
            ON maintenance.stock_reservations(company_id, status)
            INCLUDE (reserved_at);
        PRINT '   [OK] IX_stock_reservations_company_status creado';
    END
    ELSE PRINT '   [SKIP] IX_stock_reservations_company_status ya existe';

    ---------------------------------------------------------------------------
    -- 4. Registrar en migration_history
    ---------------------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V381_stock_reservations%'
    )
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('381',
             'V381_stock_reservations_recovery.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V381_stock_reservations_recovery_2026-05-19'), 2));
        PRINT '   [OK] Registrada en dbo.migration_history';
    END
    ELSE PRINT '   [SKIP] V381 ya registrada en migration_history';

    ---------------------------------------------------------------------------
    -- 5. Validacion final (tests del ADR-006)
    ---------------------------------------------------------------------------
    DECLARE @fk_count INT, @ix_count INT, @ck_count INT;

    SELECT @fk_count = COUNT(*) FROM sys.foreign_keys
        WHERE parent_object_id = OBJECT_ID('maintenance.stock_reservations');
    SELECT @ix_count = COUNT(*) FROM sys.indexes
        WHERE object_id = OBJECT_ID('maintenance.stock_reservations')
          AND name LIKE 'IX_%';
    SELECT @ck_count = COUNT(*) FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID('maintenance.stock_reservations');

    IF @fk_count <> 5
        RAISERROR('Validacion fallida: esperaba 5 FKs, encontre %d', 16, 1, @fk_count);
    IF @ix_count <> 3
        RAISERROR('Validacion fallida: esperaba 3 indices IX_, encontre %d', 16, 1, @ix_count);
    IF @ck_count <> 4
        RAISERROR('Validacion fallida: esperaba 4 CHECK, encontre %d', 16, 1, @ck_count);

    PRINT '';
    PRINT '   [VALIDADO] 5 FKs, 3 indices, 4 CHECK constraints';

    COMMIT TRANSACTION;

    PRINT '';
    PRINT '==> V381 stock_reservations_recovery: COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V381 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
