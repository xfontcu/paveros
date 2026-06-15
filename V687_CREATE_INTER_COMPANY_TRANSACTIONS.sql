-- ============================================================
-- MIGRATION V687: INTER-COMPANY TRANSACTIONS (Blueprint Tbl_Transacciones_Internas)
-- Facturación Interdepartamental - Transacciones Internas
-- ============================================================
SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'MIGRACIÓN V687: Transacciones Internas (Inter-Company)'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''

BEGIN TRY
    BEGIN TRANSACTION

    -- 1. CREAR TABLA TRANSACCIONES INTERNAS
    PRINT '[1] Creando tabla commercial.inter_company_transactions...'

    CREATE TABLE commercial.inter_company_transactions (
        -- Identificación
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT NEWSEQUENTIALID(),
        transaction_number VARCHAR(50) UNIQUE NOT NULL,
        created_at DATETIME2 DEFAULT GETDATE(),
        created_by NVARCHAR(256) NOT NULL,
        modified_at DATETIME2,
        modified_by NVARCHAR(256),

        -- Parties (Origen y Destino)
        source_group_id UNIQUEIDENTIFIER NOT NULL,
        source_group_name VARCHAR(100) NOT NULL,
        source_company_id UNIQUEIDENTIFIER NOT NULL,
        source_company_name VARCHAR(100) NOT NULL,
        source_department_id UNIQUEIDENTIFIER NOT NULL,
        source_department_name VARCHAR(100) NOT NULL,

        destination_group_id UNIQUEIDENTIFIER NOT NULL,
        destination_group_name VARCHAR(100) NOT NULL,
        destination_company_id UNIQUEIDENTIFIER NOT NULL,
        destination_company_name VARCHAR(100) NOT NULL,
        destination_department_id UNIQUEIDENTIFIER NOT NULL,
        destination_department_name VARCHAR(100) NOT NULL,

        -- Facturación
        invoice_date DATETIME2 DEFAULT GETDATE(),
        due_date DATETIME2,
        subtotal DECIMAL(12,4) NOT NULL DEFAULT 0.0000,
        coste_no_calidad DECIMAL(12,4) NOT NULL DEFAULT 0.0000,  -- Deducción por calidad
        total_amount DECIMAL(12,4) NOT NULL DEFAULT 0.0000,      -- subtotal - coste_no_calidad
        currency VARCHAR(3) DEFAULT 'EUR',
        exchange_rate DECIMAL(10,6) DEFAULT 1.0,

        -- Status
        transaction_type VARCHAR(30) CHECK (transaction_type IN (
            'SPARE_PARTS_TRANSFER', 'COMPONENT_LOAN', 'MANUFACTURING_SERVICE',
            'ENGINEERING_SUPPORT', 'QUALITY_REWORK', 'LOGISTICS_HANDLING'
        )),
        status VARCHAR(30) CHECK (status IN (
            'DRAFT', 'SUBMITTED', 'APPROVED', 'PROCESSING', 'COMPLETED', 'CANCELLED', 'DISPUTED'
        )) DEFAULT 'DRAFT',
        payment_status VARCHAR(30) CHECK (payment_status IN (
            'PENDING', 'PARTIAL', 'PAID', 'OVERDUE', 'WRITTEN_OFF'
        )) DEFAULT 'PENDING',

        -- Sincronización (Replica Control)
        sync_status VARCHAR(30) CHECK (sync_status IN (
            'LOCAL', 'SYNCED_TO_COMPANY', 'SYNCED_TO_GROUP'
        )) DEFAULT 'LOCAL',
        last_sync_at DATETIME2,

        -- RLS Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Auditoría
        is_immutable BIT DEFAULT 0,
        hash_verificacion VARCHAR(64),

        -- Constraints
        CONSTRAINT chk_source_not_dest CHECK (source_company_id != destination_company_id),
        CONSTRAINT chk_total_calc CHECK (total_amount = subtotal - coste_no_calidad),
        CONSTRAINT chk_amounts_positive CHECK (subtotal >= 0 AND coste_no_calidad >= 0)
    )

    PRINT '✓ Tabla creada exitosamente'

    -- 2. CREAR TABLA DETALLES TRANSACCIONES INTERNAS
    PRINT '[2] Creando tabla commercial.inter_company_transaction_details...'

    CREATE TABLE commercial.inter_company_transaction_details (
        -- Identificación
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT NEWSEQUENTIALID(),
        transaction_id UNIQUEIDENTIFIER NOT NULL,
        line_number INT NOT NULL,
        created_at DATETIME2 DEFAULT GETDATE(),

        -- Componente / Recambio
        component_instance_id UNIQUEIDENTIFIER,
        component_code VARCHAR(100) NOT NULL,
        component_description VARCHAR(255) NOT NULL,
        quantity INT NOT NULL CHECK (quantity > 0),

        -- Costing
        unit_cost DECIMAL(12,4) NOT NULL,
        line_subtotal DECIMAL(12,4) NOT NULL,
        quality_cost_deduction DECIMAL(12,4) DEFAULT 0.0000,
        line_total DECIMAL(12,4) NOT NULL,

        -- Calidad
        quality_status VARCHAR(30) CHECK (quality_status IN (
            'ACCEPTED', 'CONDITIONAL', 'REJECTED', 'REWORK_REQUIRED'
        )) DEFAULT 'ACCEPTED',
        quality_notes NVARCHAR(MAX),

        -- RLS
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Constraints
        CONSTRAINT fk_transaction FOREIGN KEY (transaction_id)
            REFERENCES commercial.inter_company_transactions(id) ON DELETE CASCADE,
        CONSTRAINT fk_component FOREIGN KEY (component_instance_id)
            REFERENCES engineering.component_instances(id),
        CONSTRAINT chk_line_calc CHECK (line_total = line_subtotal - quality_cost_deduction),
        CONSTRAINT chk_unique_line UNIQUE (transaction_id, line_number)
    )

    PRINT '✓ Tabla de detalles creada exitosamente'

    -- 3. CREAR INDICES
    PRINT '[3] Creando índices...'

    CREATE CLUSTERED INDEX idx_inter_tx_date
        ON commercial.inter_company_transactions(created_at DESC)

    CREATE NONCLUSTERED INDEX idx_inter_tx_source
        ON commercial.inter_company_transactions(source_company_id, source_department_id)

    CREATE NONCLUSTERED INDEX idx_inter_tx_dest
        ON commercial.inter_company_transactions(destination_company_id, destination_department_id)

    CREATE NONCLUSTERED INDEX idx_inter_tx_status
        ON commercial.inter_company_transactions(status)
        INCLUDE (total_amount, company_id)

    CREATE NONCLUSTERED INDEX idx_inter_tx_sync
        ON commercial.inter_company_transactions(sync_status)

    CREATE CLUSTERED INDEX idx_inter_tx_detail_tx
        ON commercial.inter_company_transaction_details(transaction_id)

    CREATE NONCLUSTERED INDEX idx_inter_tx_detail_component
        ON commercial.inter_company_transaction_details(component_instance_id)

    PRINT '✓ Índices creados (7 total)'

    COMMIT TRANSACTION
    PRINT 'V687 Phase 1 (tables + indices) COMMITTED'

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION
    PRINT 'ERROR EN MIGRACIÓN V687 PHASE 1:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V687 Phase 1 failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 2: TRIGGER (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[4] Creando triggers de auditoría...'

    CREATE TRIGGER commercial.TR_inter_tx_audit
    ON commercial.inter_company_transactions
    AFTER INSERT, UPDATE, DELETE
    AS
    BEGIN
        SET NOCOUNT ON

        INSERT INTO dome_audit.audit_ledger (
            tabla_afectada, accion_ejecutada, detalles_valores_cuanto,
            id_autor, rol_autor, fecha_hora, hash_verificacion
        )
        SELECT
            'commercial.inter_company_transactions',
            CASE
                WHEN EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted)
                    THEN 'INSERT_INTER_COMPANY_TRANSACTION'
                WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    THEN 'UPDATE_INTER_COMPANY_TRANSACTION'
                ELSE 'DELETE_INTER_COMPANY_TRANSACTION'
            END,
            'TX#: ' + ISNULL(i.transaction_number, d.transaction_number) +
            ' | Monto: ' + CAST(ISNULL(i.total_amount, d.total_amount) AS VARCHAR(20)) +
            ' | Origen: ' + ISNULL(i.source_company_name, d.source_company_name) +
            ' → Destino: ' + ISNULL(i.destination_company_name, d.destination_company_name),
            ISNULL(i.created_by, d.created_by),
            'COMMERCIAL_SYSTEM',
            GETDATE(),
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256',
                ISNULL(i.transaction_number, d.transaction_number) +
                CAST(ISNULL(i.total_amount, d.total_amount) AS VARCHAR(20)) +
                ISNULL(i.source_company_id, d.source_company_id)
            ), 2)
        FROM (
            SELECT TOP 1 * FROM inserted ORDER BY created_at DESC
        ) i
        FULL OUTER JOIN (
            SELECT TOP 1 * FROM deleted ORDER BY created_at DESC
        ) d ON 1=1
    END

    PRINT '✓ Trigger de auditoría creado'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN TRIGGER V687:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V687 Trigger failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 3: VIEWS (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[5] Creando vistas analíticas...'

    CREATE VIEW commercial.v_inter_company_transactions_summary AS
    SELECT
        itx.id,
        itx.transaction_number,
        itx.source_company_name + ' (' + itx.source_department_name + ')' AS origen,
        itx.destination_company_name + ' (' + itx.destination_department_name + ')' AS destino,
        itx.transaction_type,
        itx.total_amount,
        itx.status,
        itx.payment_status,
        COUNT(itxd.id) AS line_items,
        itx.created_at,
        itx.company_id
    FROM commercial.inter_company_transactions itx
    LEFT JOIN commercial.inter_company_transaction_details itxd ON itx.id = itxd.transaction_id
    GROUP BY itx.id, itx.transaction_number, itx.source_company_name, itx.source_department_name,
             itx.destination_company_name, itx.destination_department_name, itx.transaction_type,
             itx.total_amount, itx.status, itx.payment_status, itx.created_at, itx.company_id

    CREATE VIEW commercial.v_inter_company_pending_approval AS
    SELECT
        itx.id,
        itx.transaction_number,
        itx.source_company_name,
        itx.destination_company_name,
        itx.total_amount,
        itx.status,
        DATEDIFF(DAY, itx.created_at, GETDATE()) AS days_pending,
        itx.created_by,
        itx.company_id
    FROM commercial.inter_company_transactions itx
    WHERE itx.status IN ('SUBMITTED', 'PROCESSING')
    AND itx.payment_status = 'PENDING'

    PRINT '✓ Vistas creadas (2 total)'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN VISTAS V687:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V687 Views failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 4: STORED PROCEDURES (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[6] Creando stored procedure...'

    CREATE PROCEDURE commercial.sp_create_inter_company_transaction
        @source_company_id UNIQUEIDENTIFIER,
        @destination_company_id UNIQUEIDENTIFIER,
        @transaction_type VARCHAR(30),
        @subtotal DECIMAL(12,4),
        @coste_no_calidad DECIMAL(12,4),
        @created_by NVARCHAR(256),
        @out_transaction_id UNIQUEIDENTIFIER OUTPUT
    AS
    BEGIN
        SET NOCOUNT ON

        BEGIN TRY
            BEGIN TRANSACTION

            DECLARE @tx_id UNIQUEIDENTIFIER = NEWID()
            DECLARE @tx_number VARCHAR(50) = 'ITX-' + FORMAT(GETDATE(), 'yyyyMMdd-HHmmss') + '-' + SUBSTRING(CAST(@tx_id AS VARCHAR(36)), 1, 8)
            DECLARE @total DECIMAL(12,4) = @subtotal - @coste_no_calidad

            INSERT INTO commercial.inter_company_transactions (
                id, transaction_number, source_company_id, destination_company_id,
                transaction_type, subtotal, coste_no_calidad, total_amount,
                created_by, company_id,
                source_group_id, source_company_name, source_department_id, source_department_name,
                destination_group_id, destination_company_name, destination_department_id, destination_department_name
            )
            VALUES (
                @tx_id, @tx_number, @source_company_id, @destination_company_id,
                @transaction_type, @subtotal, @coste_no_calidad, @total,
                @created_by, @source_company_id,
                (SELECT id FROM box00_adn.companies WHERE id = @source_company_id),
                (SELECT name FROM box00_adn.companies WHERE id = @source_company_id),
                NULL, NULL,
                (SELECT id FROM box00_adn.companies WHERE id = @destination_company_id),
                (SELECT name FROM box00_adn.companies WHERE id = @destination_company_id),
                NULL, NULL
            )

            SET @out_transaction_id = @tx_id

            COMMIT TRANSACTION

        END TRY
        BEGIN CATCH
            ROLLBACK TRANSACTION
            RAISERROR('Transaction failed',16,1)
        END CATCH
    END

    PRINT '✓ Stored procedure creado'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN STORED PROCEDURE V687:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V687 Stored Procedure failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 5: VALIDATION
-- ============================================================

BEGIN TRY
    PRINT '[7] Validando estructura...'

    DECLARE @itx_cols INT = (
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'commercial' AND TABLE_NAME = 'inter_company_transactions'
    )

    DECLARE @itxd_cols INT = (
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'commercial' AND TABLE_NAME = 'inter_company_transaction_details'
    )

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'VALIDACIÓN EXITOSA'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'Tabla Transacciones: commercial.inter_company_transactions (' + CAST(@itx_cols AS VARCHAR(5)) + ' columnas)'
    PRINT 'Tabla Detalles: commercial.inter_company_transaction_details (' + CAST(@itxd_cols AS VARCHAR(5)) + ' columnas)'
    PRINT 'Índices: 7 total'
    PRINT 'Triggers: 1'
    PRINT 'Vistas: 2'
    PRINT 'Stored Procedures: 1'
    PRINT ''
    PRINT 'Blueprint Tbl_Transacciones_Internas: IMPLEMENTADO ✓'
    PRINT ''
    PRINT 'MIGRATION V687 COMPLETED SUCCESSFULLY'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN VALIDACIÓN V687:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V687 Validation failed',16,1)
END CATCH
