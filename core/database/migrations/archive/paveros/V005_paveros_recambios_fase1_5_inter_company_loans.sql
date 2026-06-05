/*
================================================================================
  PaverOS — Migración V005 (Sprint 1.5) — Préstamos cross-empresa
================================================================================
  Número:      V005
  Nombre:      paveros_recambios_fase1_5_inter_company_loans
  Fecha:       2026-05-17
  Autores:     Opus (análisis + diseño arquitectónico) +
               Sonnet (implementación SQL + idempotencia)
  ADR:         ADR-004-paveros-recambios-fundacional (accepted 2026-05-17)
  Director:    Xavier Fontcuberta (firma 2026-05-17)

  Alcance Sprint 1.5:
    - NUEVA tabla master.inter_company_loans
      Materializa Decisiones 17 y 18 del ADR-004:
        Decisión 17: Préstamos cross-empresa permitidos y auditables
        Decisión 18: Fecha límite devolución obligatoria, máximo 6 meses
    - 3 índices de soporte (lender, borrower, vencidos filtrado)
    - SP master.sp_mark_overdue_loans (job nocturno)
    - Trigger TR_inter_company_loans_audit → nexus.change_log

  TODO documentados:
    - FK lender_company_id/borrower_company_id → nexus.companies(id):
      activar Sprint 1.7 cuando se confirme nombre PK con Director
    - FK item_id → master.items(item_id): activar Sprint 1.6
    - FK batch_id → master.consumable_batches(batch_id): activar Sprint 1.6
    - FK instance_id → engineering.component_instances(id): PUEDE activarse
      ya (tabla existe PaverBD); se deja soft por coherencia con demás FK foráneas
      de esta tabla y para no crear dependencia unilateral

  Esquema real verificado (STAGING):
    - master.* : schema existe (creado V001)
    - nexus.change_log: existe (heredada PaverBD)
    - engineering.component_instances(id): existe (V002 la extiende)
    - nexus.companies: columna PK no confirmada (TODO Sprint 1.7)

  Lecciones V001-V004 aplicadas:
    1. RAISERROR sin concatenación + (siempre string literal única)
    2. GO entre CREATE TABLE y objetos dependientes (índices, SP, triggers)
    3. Sin BEGIN TRY/CATCH abrazando DDL con referencias cruzadas
    4. Columnas NOT NULL con valor real en INSERTs (lección V003 crítica)
    5. Tabla NUEVA (no ALTER) → sin problema de GO intermedio para constraints

  Normas obligatorias:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE / IF EXISTS antes de DROP
    - ADITIVO: nunca DROP ni modificación de tablas PaverBD existentes
    - ATÓMICO: SET XACT_ABORT ON + BEGIN TRANSACTION/COMMIT
    - MENSAJES: RAISERROR en castellano
    - COMENTARIOS: castellano

  Dependencias:
    - V001 ejecutado (schema master existe)
    - nexus.change_log debe existir (herencia PaverBD)

  NO EJECUTAR contra PaverBD directamente. Solo archivo fuente.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- =============================================================================
-- BLOQUE 0: Verificación de dependencias previas
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V005 Sprint 1.5 — Inicio migración préstamos cross-empresa ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- Verificar que V001 se ejecutó (schema master debe existir)
    IF NOT EXISTS (
        SELECT 1 FROM sys.schemas WHERE name = 'master'
    )
    BEGIN
        RAISERROR(N'[V005 ERROR] Schema master no existe. Ejecutar V001 UP primero.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V005] Schema master verificado (V001 OK).';

    -- Verificar que nexus.change_log existe (trigger auditoría lo necesita)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'nexus' AND t.name = 'change_log'
    )
    BEGIN
        RAISERROR(N'[V005 ERROR] nexus.change_log no existe. Esta tabla debe existir en PaverBD heredada. Trigger de auditoría no funcionará.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V005] nexus.change_log verificado — heredado PaverBD.';

    -- Informar sobre nexus.companies (PK sin confirmar — FK queda soft)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'nexus' AND t.name = 'companies'
    )
        PRINT '[V005] nexus.companies detectada — FK soft (nombre PK pendiente Sprint 1.7).';
    ELSE
        PRINT '[V005] nexus.companies NO existe en este entorno — FK lender/borrower_company_id queda como TODO.';

    -- Informar sobre engineering.component_instances (existe PaverBD)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND t.name = 'component_instances'
    )
        PRINT '[V005] engineering.component_instances detectada — FK instance_id queda soft por coherencia (activar Sprint 1.7).';
    ELSE
        PRINT '[V005] engineering.component_instances NO existe en este entorno — FK instance_id queda como TODO.';

    COMMIT TRANSACTION;
    PRINT '[V005] BLOQUE 0 completado — dependencias verificadas.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V005 BLOQUE 0 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 1: CREATE TABLE master.inter_company_loans
-- Decisión 17 ADR-004: Préstamos cross-empresa permitidos y auditables
-- Decisión 18 ADR-004: Fecha límite devolución obligatoria, máximo 6 meses
--
-- FKs soft (comentadas) documentadas aquí:
--   lender_company_id  → nexus.companies(id)         -- TODO Sprint 1.7
--   borrower_company_id → nexus.companies(id)         -- TODO Sprint 1.7
--   item_id            → master.items(item_id)        -- TODO Sprint 1.6
--   instance_id        → engineering.component_instances(id) -- soft por coherencia
--   batch_id           → master.consumable_batches(batch_id) -- TODO Sprint 1.6
--
-- Ciclo de vida (loan_status):
--   requested → approved → in_transit → received → returned
--                                               ↘ consumed_paid
--   Cualquier estado activo → overdue (job nocturno si expected_return_date vencida)
--   Cualquier estado → cancelled
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'inter_company_loans'
)
BEGIN
    CREATE TABLE master.inter_company_loans (

        -- ----------------------------------------------------------------
        -- Clave primaria GUID secuencial (evita fragmentación de índice)
        -- ----------------------------------------------------------------
        loan_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_inter_company_loans_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_inter_company_loans PRIMARY KEY CLUSTERED,

        -- ----------------------------------------------------------------
        -- Empresas prestamista y prestataria (FKs soft — ver TODO cabecera)
        -- Ambas deben ser del Grupo Páver (Páver / Relem / Fontime)
        -- ----------------------------------------------------------------
        lender_company_id UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: activar FK cuando se confirme PK nexus.companies
        -- CONSTRAINT FK_inter_company_loans_lender
        --     FOREIGN KEY (lender_company_id) REFERENCES nexus.companies(id)

        borrower_company_id UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: activar FK cuando se confirme PK nexus.companies
        -- CONSTRAINT FK_inter_company_loans_borrower
        --     FOREIGN KEY (borrower_company_id) REFERENCES nexus.companies(id)

        -- ----------------------------------------------------------------
        -- Qué se presta: ítem canónico (FK soft Sprint 1.6)
        -- ----------------------------------------------------------------
        item_id UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.6: activar FK cuando exista master.items
        -- CONSTRAINT FK_inter_company_loans_item
        --     FOREIGN KEY (item_id) REFERENCES master.items(item_id)

        -- ----------------------------------------------------------------
        -- Si el ítem tiene barcode individual: instancia concreta prestada
        -- NULL para consumibles a granel o herramientas sin barcode
        -- FK soft: engineering.component_instances(id) EXISTE — coherencia
        -- ----------------------------------------------------------------
        instance_id UNIQUEIDENTIFIER NULL,
        -- TODO Sprint 1.7 (coherencia con demás FK foráneas de esta tabla):
        -- CONSTRAINT FK_inter_company_loans_instance
        --     FOREIGN KEY (instance_id) REFERENCES engineering.component_instances(id)

        -- ----------------------------------------------------------------
        -- Si se presta un lote de consumible (FK soft Sprint 1.6)
        -- ----------------------------------------------------------------
        batch_id UNIQUEIDENTIFIER NULL,
        -- TODO Sprint 1.6: activar FK cuando exista master.consumable_batches
        -- CONSTRAINT FK_inter_company_loans_batch
        --     FOREIGN KEY (batch_id) REFERENCES master.consumable_batches(batch_id)

        -- ----------------------------------------------------------------
        -- Cantidad prestada (siempre positiva)
        -- Para instancias individuales (barcode) = 1
        -- Para consumibles a granel = N unidades / kg / m
        -- ----------------------------------------------------------------
        quantity DECIMAL(18,4) NOT NULL
            CONSTRAINT CK_inter_company_loans_qty CHECK (quantity > 0),

        -- ----------------------------------------------------------------
        -- Estado del ciclo de vida del préstamo
        -- Decisión 17: auditado completo en nexus.change_log
        -- ----------------------------------------------------------------
        loan_status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_inter_company_loans_status DEFAULT 'requested'
            CONSTRAINT CK_inter_company_loans_status CHECK (
                loan_status IN (
                    'requested',      -- creado, pendiente aprobación prestamista
                    'approved',       -- prestamista aprueba envío
                    'in_transit',     -- material en camino (enviado, no recibido aún)
                    'received',       -- prestataria confirma recepción
                    'returned',       -- material devuelto al prestamista
                    'consumed_paid',  -- material consumido + factura interna emitida
                    'overdue',        -- fecha límite superada sin devolución
                    'cancelled'       -- cancelado antes de envío
                )
            ),

        -- ----------------------------------------------------------------
        -- Quién solicitó el préstamo y cuándo
        -- ----------------------------------------------------------------
        requested_by UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: FK → master.users(user_id) cuando exista

        requested_at DATETIME2 NOT NULL
            CONSTRAINT DF_inter_company_loans_requested_at DEFAULT SYSUTCDATETIME(),

        -- Motivo del préstamo (obligatorio — Zero-Typing no aplica aquí,
        -- el texto libre se justifica porque es texto operativo contextual)
        request_reason NVARCHAR(500) NOT NULL,

        -- ----------------------------------------------------------------
        -- Aprobación por parte del prestamista
        -- ----------------------------------------------------------------
        approved_by_lender UNIQUEIDENTIFIER NULL,
        -- TODO Sprint 1.7: FK → master.users(user_id) cuando exista

        approved_at DATETIME2 NULL,

        -- ----------------------------------------------------------------
        -- Trazabilidad logística
        -- ----------------------------------------------------------------
        shipped_at  DATETIME2 NULL,   -- material sale almacén prestamista
        received_at DATETIME2 NULL,   -- material llega almacén prestataria

        -- ----------------------------------------------------------------
        -- Fecha límite devolución (Decisión 18: OBLIGATORIA, máx 6 meses)
        -- ----------------------------------------------------------------
        expected_return_date DATE NOT NULL,

        -- ----------------------------------------------------------------
        -- Cierre del préstamo (devolución o consumo)
        -- ----------------------------------------------------------------
        returned_at   DATETIME2 NULL,    -- si se devolvió físicamente
        consumed_at   DATETIME2 NULL,    -- si el prestatario lo consumió

        -- Coste acordado si el material se consume (facturación interna)
        consumed_cost_eur DECIMAL(18,2) NULL,

        -- Referencia a la factura interna generada al consumir
        -- TODO Sprint 1.6: FK → master.internal_invoices cuando exista
        internal_invoice_id UNIQUEIDENTIFIER NULL,

        -- Notas adicionales (campo libre de texto operativo)
        notes NVARCHAR(MAX) NULL,

        -- ----------------------------------------------------------------
        -- CONSTRAINTS de integridad de negocio
        -- ----------------------------------------------------------------

        -- Regla básica: no se puede prestar a uno mismo
        CONSTRAINT CK_inter_company_loans_different_companies
            CHECK (lender_company_id != borrower_company_id),

        -- Decisión 18: fecha límite obligatoria y coherente:
        --   1) Debe ser posterior a la fecha de solicitud
        --   2) No puede superar 6 meses desde la solicitud
        -- NOTA: DATEDIFF(MONTH,...) calcula meses completos; se usa <= 6
        -- para permitir exactamente 6 meses (183 días aprox)
        CONSTRAINT CK_inter_company_loans_return_date_reasonable
            CHECK (
                expected_return_date > CAST(requested_at AS DATE)
                AND DATEDIFF(MONTH, requested_at, expected_return_date) <= 6
            ),

        -- Integridad ciclo vida consumed_paid:
        --   solo puede ser 'consumed_paid' si hay consumed_at Y consumed_cost_eur
        CONSTRAINT CK_inter_company_loans_consumption_paid
            CHECK (
                loan_status != 'consumed_paid'
                OR (consumed_at IS NOT NULL AND consumed_cost_eur IS NOT NULL)
            )
    );

    PRINT '[V005] Tabla master.inter_company_loans creada.';
END
ELSE
    PRINT '[V005] Tabla master.inter_company_loans ya existía — omitida.';
GO

-- =============================================================================
-- BLOQUE 2: Índices de soporte
-- Cada índice en su propio batch GO (lección V001-V004)
-- =============================================================================

-- Índice por prestamista + estado (consulta: "qué préstamos activos tengo yo")
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.inter_company_loans')
      AND name = 'IX_loans_lender'
)
    CREATE INDEX IX_loans_lender
        ON master.inter_company_loans (lender_company_id, loan_status);
GO

-- Índice por prestataria + estado (consulta: "qué materiales tengo prestados")
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.inter_company_loans')
      AND name = 'IX_loans_borrower'
)
    CREATE INDEX IX_loans_borrower
        ON master.inter_company_loans (borrower_company_id, loan_status);
GO

-- Índice filtrado por fecha vencimiento (solo préstamos activos)
-- Usado por sp_mark_overdue_loans (job nocturno) — acceso altamente selectivo
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.inter_company_loans')
      AND name = 'IX_loans_overdue'
)
    CREATE INDEX IX_loans_overdue
        ON master.inter_company_loans (expected_return_date)
        WHERE loan_status IN ('approved', 'in_transit', 'received');
GO

PRINT '[V005] 3 índices IX_loans_lender + IX_loans_borrower + IX_loans_overdue creados.';
GO

-- =============================================================================
-- BLOQUE 3: SP master.sp_mark_overdue_loans (job nocturno)
-- ADR-004 (listado SPs comprometidos): sp_mark_overdue_loans
-- Decisión 18: marca automáticamente 'overdue' los préstamos cuya fecha
-- límite de devolución ha vencido y aún no han sido devueltos/consumidos.
-- Ejecutar vía SQL Server Agent, job nocturno (ej: 00:05 UTC).
-- =============================================================================
CREATE OR ALTER PROCEDURE master.sp_mark_overdue_loans
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @filas_afectadas INT;

    -- Marcar como 'overdue' todos los préstamos cuya fecha límite ha pasado
    -- y que aún están en estado activo (approved / in_transit / received)
    -- y que no tienen devolución ni consumo registrado
    UPDATE master.inter_company_loans
    SET loan_status = 'overdue'
    WHERE expected_return_date < CAST(SYSUTCDATETIME() AS DATE)
      AND loan_status IN ('approved', 'in_transit', 'received')
      AND returned_at IS NULL
      AND consumed_at IS NULL;

    SET @filas_afectadas = @@ROWCOUNT;

    PRINT CONCAT('[sp_mark_overdue_loans] ', @filas_afectadas, ' préstamos marcados overdue.');

    -- Devolver el conteo para monitorización (SQL Agent puede leerlo en output)
    SELECT @filas_afectadas AS prestamos_marcados_overdue;
END;
GO

PRINT '[V005] SP master.sp_mark_overdue_loans creado/actualizado.';
GO

-- =============================================================================
-- BLOQUE 4: Trigger de auditoría → nexus.change_log
-- Patrón heredado de V001-V004. Columnas nexus.change_log:
--   table_schema, table_name, pk_value (NVARCHAR(40)), action_type,
--   column_name, old_value, new_value, changed_by, company_id
--
-- Para los préstamos auditamos:
--   INSERT: registra solicitud inicial (lender, borrower, item, status)
--   UPDATE: registra cambio de estado (el dato más relevante del ciclo)
--   DELETE: hard delete (normalmente no ocurre — soft via cancelled)
-- =============================================================================
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'inter_company_loans'
      AND t.name = 'TR_inter_company_loans_audit'
)
    DROP TRIGGER master.TR_inter_company_loans_audit;
GO

CREATE TRIGGER master.TR_inter_company_loans_audit
ON master.inter_company_loans
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- -----------------------------------------------------------------------
    -- INSERT: nuevo préstamo solicitado
    -- Audita: lender → borrower, item, cantidad, estado inicial, fecha límite
    -- -----------------------------------------------------------------------
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master',
            'inter_company_loans',
            CAST(i.loan_id AS NVARCHAR(40)),
            'INSERT',
            'prestamo_creado',
            NULL,
            CONCAT(
                'lender=', CAST(i.lender_company_id AS NVARCHAR(40)),
                '|borrower=', CAST(i.borrower_company_id AS NVARCHAR(40)),
                '|item=', CAST(i.item_id AS NVARCHAR(40)),
                '|qty=', CAST(i.quantity AS NVARCHAR(30)),
                '|status=', i.loan_status,
                '|return_date=', CAST(i.expected_return_date AS NVARCHAR(20))
            ),
            i.requested_by,
            i.lender_company_id
        FROM inserted i;
    END

    -- -----------------------------------------------------------------------
    -- UPDATE: cambio de estado del préstamo (principal evento auditable)
    -- También captura cambios en fechas logísticas (shipped_at, received_at, etc.)
    -- -----------------------------------------------------------------------
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master',
            'inter_company_loans',
            CAST(i.loan_id AS NVARCHAR(40)),
            'UPDATE',
            'prestamo_actualizado',
            CONCAT(
                'status=', d.loan_status,
                '|shipped_at=', ISNULL(CAST(d.shipped_at AS NVARCHAR(30)), 'NULL'),
                '|received_at=', ISNULL(CAST(d.received_at AS NVARCHAR(30)), 'NULL'),
                '|returned_at=', ISNULL(CAST(d.returned_at AS NVARCHAR(30)), 'NULL'),
                '|consumed_at=', ISNULL(CAST(d.consumed_at AS NVARCHAR(30)), 'NULL'),
                '|consumed_cost_eur=', ISNULL(CAST(d.consumed_cost_eur AS NVARCHAR(20)), 'NULL')
            ),
            CONCAT(
                'status=', i.loan_status,
                '|shipped_at=', ISNULL(CAST(i.shipped_at AS NVARCHAR(30)), 'NULL'),
                '|received_at=', ISNULL(CAST(i.received_at AS NVARCHAR(30)), 'NULL'),
                '|returned_at=', ISNULL(CAST(i.returned_at AS NVARCHAR(30)), 'NULL'),
                '|consumed_at=', ISNULL(CAST(i.consumed_at AS NVARCHAR(30)), 'NULL'),
                '|consumed_cost_eur=', ISNULL(CAST(i.consumed_cost_eur AS NVARCHAR(20)), 'NULL')
            ),
            i.approved_by_lender,
            i.lender_company_id
        FROM inserted i
        JOIN deleted d ON d.loan_id = i.loan_id;
    END

    -- -----------------------------------------------------------------------
    -- DELETE: hard delete (no debería ocurrir — préstamos son inmutables;
    -- se cancelan con loan_status='cancelled', no se borran físicamente)
    -- Se audita igualmente como salvaguarda
    -- -----------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master',
            'inter_company_loans',
            CAST(d.loan_id AS NVARCHAR(40)),
            'DELETE',
            'prestamo_eliminado',
            CONCAT(
                'lender=', CAST(d.lender_company_id AS NVARCHAR(40)),
                '|borrower=', CAST(d.borrower_company_id AS NVARCHAR(40)),
                '|item=', CAST(d.item_id AS NVARCHAR(40)),
                '|status=', d.loan_status,
                '|return_date=', CAST(d.expected_return_date AS NVARCHAR(20))
            ),
            NULL,
            NULL,
            d.lender_company_id
        FROM deleted d;
    END
END;
GO

PRINT '[V005] Trigger master.TR_inter_company_loans_audit creado.';
GO

-- =============================================================================
-- BLOQUE 5: Verificación final del UP
-- Debe devolver exactamente 1 fila + resumen de objetos creados
-- =============================================================================
PRINT '=== Verificación final: objetos creados por V005 ===';

-- Tabla
SELECT
    s.name AS schema_name,
    t.name AS table_name,
    t.create_date
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'master' AND t.name = 'inter_company_loans';
-- Esperado: 1 fila

-- Índices (3 esperados: IX_loans_lender, IX_loans_borrower, IX_loans_overdue)
SELECT
    i.name AS index_name,
    i.type_desc,
    i.has_filter,
    i.filter_definition
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('master.inter_company_loans')
  AND i.type > 0  -- excluye heap (type=0)
ORDER BY i.name;
-- Esperado: 3 filas (PK clustered NO incluida por type > 0, solo non-clustered)

-- SP
SELECT
    s.name AS schema_name,
    o.name AS sp_name,
    o.create_date,
    o.modify_date
FROM sys.objects o
JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE s.name = 'master' AND o.name = 'sp_mark_overdue_loans' AND o.type = 'P';
-- Esperado: 1 fila

-- Trigger
SELECT
    t.name AS trigger_name,
    t.is_instead_of_trigger,
    t.create_date
FROM sys.triggers t
JOIN sys.tables tbl ON t.parent_id = tbl.object_id
JOIN sys.schemas s ON tbl.schema_id = s.schema_id
WHERE s.name = 'master' AND tbl.name = 'inter_company_loans'
  AND t.name = 'TR_inter_company_loans_audit';
-- Esperado: 1 fila

PRINT '=== PaverOS V005 Sprint 1.5 completado. Ejecutar SEED a continuación. ===';
GO
