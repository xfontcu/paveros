-- ============================================================================
-- MIGRATION V228: TRAZABILIDAD DE LOTES DE MATERIAL
-- Date: 2026-05-09
-- Purpose: Trazabilidad obligatoria de material según Biblia Mecanizados
--          (HRC + colada + espectrometría antes del primer corte).
--          Sin este registro no existe trazabilidad ante reclamación IATF/VDA 6.3.
-- ============================================================================
-- ESQUEMA VERIFICADO CONTRA BD PRODUCTIVA:
--   box00_adn.companies  → PK id UNIQUEIDENTIFIER  (NO company_id TINYINT)
--   box00_adn.staff      → PK id UNIQUEIDENTIFIER, first_name + last_name (NO full_name)
--   master.suppliers     → PK id UNIQUEIDENTIFIER
--   quality.incoming_inspections → PK id UNIQUEIDENTIFIER
--   production.production_orders → PK id UNIQUEIDENTIFIER, estado: status VARCHAR(20),
--                                   raw_material_lot_id ya existe (diferente de material_lot_id nueva)
--   maintenance.manufacturing_orders → PK id UNIQUEIDENTIFIER, estado: status VARCHAR(20)
--   maintenance.audit_ledger → tabla de auditoría real (NO audit.audit_ledger)
--   DDL TRIGGER trg_protect_critical_tables:
--       BLOQUEA ALTER/DROP en production.production_orders y maintenance.manufacturing_orders
-- ============================================================================
-- PRE-REQUISITO OBLIGATORIO (ejecutar MANUALMENTE antes de aplicar V228):
-- ============================================================================
-- Los ALTER TABLE sobre production.production_orders y maintenance.manufacturing_orders
-- están BLOQUEADOS por el DDL trigger trg_protect_critical_tables.
-- Ejecutar con sqlcmd (! desde Claude Code o directamente en SSMS):
--
--   DISABLE TRIGGER trg_protect_critical_tables ON DATABASE;
--
--   ALTER TABLE production.production_orders
--       ADD material_lot_id UNIQUEIDENTIFIER NULL
--           CONSTRAINT FK_po_material_lot REFERENCES materials.material_lots(id);
--
--   ALTER TABLE maintenance.manufacturing_orders
--       ADD material_lot_id UNIQUEIDENTIFIER NULL
--           CONSTRAINT FK_mo_material_lot REFERENCES materials.material_lots(id);
--
--   ENABLE TRIGGER trg_protect_critical_tables ON DATABASE;
--
-- NOTA: Si NO se ejecuta este pre-requisito, los bloques de trigger que
-- dependen de la columna material_lot_id emitirán WARN y se omitirán
-- (la migración NO falla, pero los gates de calidad no estarán activos).
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V228: TRAZABILIDAD DE LOTES DE MATERIAL';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';
PRINT 'AVISO: Verificar que se ejecutó el pre-requisito manual antes de continuar.';
PRINT 'Ver cabecera del fichero para instrucciones de ALTER TABLE con DDL trigger.';
PRINT '';

-- ============================================================================
-- BLOQUE 1: SCHEMA materials
-- ============================================================================

PRINT 'BLOQUE 1: Creando schema materials (si no existe)...';

BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'materials')
    BEGIN
        EXEC sp_executesql N'CREATE SCHEMA materials';
        PRINT '  [OK] Schema materials creado.';
    END
    ELSE
        PRINT '  [SKIP] Schema materials ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando schema materials: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 2: TABLA materials.material_lots
-- - company_id UNIQUEIDENTIFIER (NO TINYINT) — FK a box00_adn.companies(id)
-- - internal_lot_code: sin UNIQUE constraint en tabla; se aplica como
--   unique index filtrado en bloque posterior (soporta múltiples NULLs)
-- - CHECK ISJSON en chemical_composition_json
-- - lot_code UNIQUE (código proveedor — sí único, no nullable)
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 2: Creando tabla materials.material_lots...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'materials' AND t.name = 'material_lots'
    )
    BEGIN
        CREATE TABLE materials.material_lots
        (
            -- ── Clave primaria ──────────────────────────────────────────────────
            id                              UNIQUEIDENTIFIER    NOT NULL
                                            CONSTRAINT PK_material_lots PRIMARY KEY
                                            DEFAULT NEWSEQUENTIALID(),

            -- ── Identificación del lote ──────────────────────────────────────────
            -- lot_code: código de colada/lote del proveedor (certificado 3.1 EN10204)
            lot_code                        NVARCHAR(50)        NOT NULL,
            -- internal_lot_code: código interno Paver (ej: LOT-2026-00001)
            -- Nullable; unicidad se garantiza con unique index filtrado (bloque 3)
            internal_lot_code               NVARCHAR(50)        NULL,

            -- ── Tipo y grado de material ───────────────────────────────────────
            material_type                   NVARCHAR(100)       NOT NULL
                                            CONSTRAINT CK_material_lots_type
                                            CHECK (material_type IN (
                                                'steel_tool', 'steel_structural',
                                                'aluminum', 'copper', 'carbide', 'other'
                                            )),
            material_grade                  NVARCHAR(100)       NOT NULL,

            -- ── Proveedor ──────────────────────────────────────────────────────
            supplier_id                     UNIQUEIDENTIFIER    NULL
                                            CONSTRAINT FK_material_lots_supplier
                                                REFERENCES master.suppliers(id)
                                                ON UPDATE NO ACTION
                                                ON DELETE SET NULL,

            -- ── Multitenant: UNIQUEIDENTIFIER — FK a box00_adn.companies(id) ──
            company_id                      UNIQUEIDENTIFIER    NOT NULL
                                            CONSTRAINT FK_material_lots_company
                                                REFERENCES box00_adn.companies(id)
                                                ON UPDATE NO ACTION
                                                ON DELETE NO ACTION,

            -- ── Recepción ──────────────────────────────────────────────────────
            reception_date                  DATETIME2           NOT NULL
                                            CONSTRAINT DF_material_lots_reception_date
                                                DEFAULT SYSUTCDATETIME(),
            reception_inspection_id         UNIQUEIDENTIFIER    NULL
                                            CONSTRAINT FK_material_lots_inspection
                                                REFERENCES quality.incoming_inspections(id)
                                                ON UPDATE NO ACTION
                                                ON DELETE SET NULL,

            -- ── Dureza Rockwell C (medida real, no nominal) ──────────────────
            hardness_hrc                    DECIMAL(4, 1)       NULL
                                            CONSTRAINT CK_material_lots_hrc
                                            CHECK (hardness_hrc IS NULL
                                                   OR (hardness_hrc >= 0 AND hardness_hrc <= 80)),

            -- ── Espectrometría ────────────────────────────────────────────────
            -- CHECK ISJSON: impide insertar texto libre en columna JSON
            chemical_composition_json       NVARCHAR(MAX)       NULL
                                            CONSTRAINT CK_material_lots_json
                                            CHECK (chemical_composition_json IS NULL
                                                   OR ISJSON(chemical_composition_json) = 1),
            spectrometry_test_date          DATETIME2           NULL,
            spectrometry_passed             BIT                 NULL,
            spectrometry_certificate_path   NVARCHAR(500)       NULL,

            -- ── Tratamiento térmico ───────────────────────────────────────────
            heat_treatment_certificate_path NVARCHAR(500)       NULL,

            -- ── Dimensiones y masa ────────────────────────────────────────────
            dimensions_specification        NVARCHAR(200)       NULL,
            weight_kg                       DECIMAL(10, 3)      NULL,

            -- ── Cantidades ────────────────────────────────────────────────────
            quantity_received               INT                 NOT NULL
                                            CONSTRAINT CK_material_lots_qty_received
                                            CHECK (quantity_received > 0),
            quantity_remaining              INT                 NOT NULL
                                            CONSTRAINT CK_material_lots_qty_remaining
                                            CHECK (quantity_remaining >= 0),

            -- ── Estado del lote ───────────────────────────────────────────────
            -- El gate trigger verifica status = 'approved' antes de permitir mecanizado
            status                          NVARCHAR(30)        NOT NULL
                                            CONSTRAINT DF_material_lots_status DEFAULT 'pending_inspection'
                                            CONSTRAINT CK_material_lots_status
                                            CHECK (status IN (
                                                'pending_inspection', 'approved',
                                                'quarantined', 'rejected', 'consumed', 'blocked'
                                            )),
            approved_at                     DATETIME2           NULL,
            approved_by                     UNIQUEIDENTIFIER    NULL
                                            CONSTRAINT FK_material_lots_approved_by
                                                REFERENCES box00_adn.staff(id)
                                                ON UPDATE NO ACTION
                                                ON DELETE SET NULL,
            blocked_reason                  NVARCHAR(500)       NULL,

            -- ── Soft delete ───────────────────────────────────────────────────
            is_active                       BIT                 NOT NULL
                                            CONSTRAINT DF_material_lots_is_active DEFAULT 1,

            -- ── Auditoría estándar ────────────────────────────────────────────
            created_at                      DATETIME2           NOT NULL
                                            CONSTRAINT DF_material_lots_created_at DEFAULT SYSUTCDATETIME(),
            created_by                      UNIQUEIDENTIFIER    NULL,
            updated_at                      DATETIME2           NOT NULL
                                            CONSTRAINT DF_material_lots_updated_at DEFAULT SYSUTCDATETIME(),
            updated_by                      UNIQUEIDENTIFIER    NULL,

            -- ── UNIQUE en lot_code (código proveedor es único) ──────────────
            CONSTRAINT UQ_material_lots_lot_code UNIQUE (lot_code)
        );

        PRINT '  [OK] Tabla materials.material_lots creada.';
        PRINT '       company_id UNIQUEIDENTIFIER FK → box00_adn.companies(id)';
        PRINT '       CHECK ISJSON en chemical_composition_json';
    END
    ELSE
        PRINT '  [SKIP] Tabla materials.material_lots ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando materials.material_lots: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 3: ÍNDICES de materials.material_lots
-- UX_material_lots_internal_lot_code: unique filtrado WHERE NOT NULL
-- (soporta múltiples NULLs, prohíbe duplicados entre valores no nulos)
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 3: Creando índices de materials.material_lots...';

BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_material_lots_lot_code'
                     AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE NONCLUSTERED INDEX IX_material_lots_lot_code
            ON materials.material_lots (lot_code);

    -- Unique index filtrado: permite NULLs múltiples, prohíbe valores duplicados
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'UX_material_lots_internal_lot_code'
                     AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE UNIQUE NONCLUSTERED INDEX UX_material_lots_internal_lot_code
            ON materials.material_lots (internal_lot_code)
            WHERE internal_lot_code IS NOT NULL;

    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_material_lots_supplier_id'
                     AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE NONCLUSTERED INDEX IX_material_lots_supplier_id
            ON materials.material_lots (supplier_id);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_material_lots_company_id'
                     AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE NONCLUSTERED INDEX IX_material_lots_company_id
            ON materials.material_lots (company_id);

    -- Índice filtrado: solo lotes activos por estado (consultas operativas)
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_material_lots_status_active'
                     AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE NONCLUSTERED INDEX IX_material_lots_status_active
            ON materials.material_lots (status)
            WHERE is_active = 1;

    -- Índice para ordenación cronológica de recepciones
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_material_lots_reception_date'
                     AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE NONCLUSTERED INDEX IX_material_lots_reception_date
            ON materials.material_lots (reception_date DESC);

    PRINT '  [OK] Índices de materials.material_lots creados.';
    PRINT '       UX_material_lots_internal_lot_code (unique filtrado, soporta NULLs múltiples)';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando índices de material_lots: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 4: TABLA materials.material_lot_consumption
-- Todos los tipos de FK: UNIQUEIDENTIFIER
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 4: Creando tabla materials.material_lot_consumption...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'materials' AND t.name = 'material_lot_consumption'
    )
    BEGIN
        CREATE TABLE materials.material_lot_consumption
        (
            -- ── Clave primaria ──────────────────────────────────────────────────
            id                          UNIQUEIDENTIFIER    NOT NULL
                                        CONSTRAINT PK_material_lot_consumption PRIMARY KEY
                                        DEFAULT NEWSEQUENTIALID(),

            -- ── Lote consumido ────────────────────────────────────────────────
            material_lot_id             UNIQUEIDENTIFIER    NOT NULL
                                        CONSTRAINT FK_mlc_material_lot
                                            REFERENCES materials.material_lots(id)
                                            ON UPDATE NO ACTION
                                            ON DELETE NO ACTION,

            -- ── Entidad que consume (polimorfismo controlado) ──────────────────
            consumed_in_entity_type     NVARCHAR(50)        NOT NULL
                                        CONSTRAINT CK_mlc_entity_type
                                        CHECK (consumed_in_entity_type IN (
                                            'production_order', 'manufacturing_order',
                                            'work_order', 'die_component'
                                        )),
            consumed_in_entity_id       UNIQUEIDENTIFIER    NOT NULL,

            -- ── Cantidad consumida ────────────────────────────────────────────
            quantity_consumed           INT                 NOT NULL
                                        CONSTRAINT CK_mlc_qty_consumed
                                        CHECK (quantity_consumed > 0),

            -- ── Cuándo y quién ────────────────────────────────────────────────
            consumed_at                 DATETIME2           NOT NULL
                                        CONSTRAINT DF_mlc_consumed_at DEFAULT SYSUTCDATETIME(),
            consumed_by                 UNIQUEIDENTIFIER    NULL
                                        CONSTRAINT FK_mlc_consumed_by
                                            REFERENCES box00_adn.staff(id)
                                            ON UPDATE NO ACTION
                                            ON DELETE SET NULL,

            -- ── Fase de operación ──────────────────────────────────────────────
            operation_phase             NVARCHAR(50)        NULL,

            -- ── Reversión ─────────────────────────────────────────────────────
            reverted                    BIT                 NOT NULL
                                        CONSTRAINT DF_mlc_reverted DEFAULT 0,
            revert_reason               NVARCHAR(500)       NULL,

            -- ── Notas libres ──────────────────────────────────────────────────
            notes                       NVARCHAR(500)       NULL
        );

        PRINT '  [OK] Tabla materials.material_lot_consumption creada.';
    END
    ELSE
        PRINT '  [SKIP] Tabla materials.material_lot_consumption ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando materials.material_lot_consumption: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- Índices de materials.material_lot_consumption
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_mlc_material_lot_id'
                     AND object_id = OBJECT_ID('materials.material_lot_consumption'))
        CREATE NONCLUSTERED INDEX IX_mlc_material_lot_id
            ON materials.material_lot_consumption (material_lot_id);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_mlc_entity_type_id'
                     AND object_id = OBJECT_ID('materials.material_lot_consumption'))
        CREATE NONCLUSTERED INDEX IX_mlc_entity_type_id
            ON materials.material_lot_consumption (consumed_in_entity_type, consumed_in_entity_id);

    PRINT '  [OK] Índices de materials.material_lot_consumption creados.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando índices de material_lot_consumption: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 5: TRIGGER GATE EN production.production_orders
-- CONDICIÓN: solo si la columna material_lot_id existe (pre-requisito ejecutado).
-- Si no existe, emite WARN y se omite el bloque.
-- Usa i.status (NO production_status) — columna verificada en esquema real.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 5: Creando trigger trg_prod_orders_material_gate...';

IF COL_LENGTH('production.production_orders', 'material_lot_id') IS NULL
BEGIN
    PRINT '  [WARN] Columna material_lot_id NO existe en production.production_orders.';
    PRINT '         Ejecutar el pre-requisito manual (ver cabecera del fichero).';
    PRINT '         OMITIENDO trigger trg_prod_orders_material_gate.';
END
GO

-- El bloque condicional anterior no puede envolver un CREATE TRIGGER.
-- Se usa OBJECT_ID para detectar si el trigger puede crearse de forma segura.
-- Si la columna no existe, el cuerpo del trigger fallará en compilación diferida,
-- por lo que usamos sp_executesql para creación dinámica solo si la columna existe.
BEGIN TRY
    IF COL_LENGTH('production.production_orders', 'material_lot_id') IS NOT NULL
    BEGIN
        IF OBJECT_ID('production.trg_prod_orders_material_gate', 'TR') IS NOT NULL
            DROP TRIGGER production.trg_prod_orders_material_gate;

        EXEC sp_executesql N'
CREATE TRIGGER production.trg_prod_orders_material_gate
ON production.production_orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Filtrar: solo actuar cuando status cambia a ''in_progress''
    IF NOT EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = ''in_progress''
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (
                  SELECT 1 FROM deleted AS d
                  WHERE d.id = i.id
                    AND (d.status IS NULL OR d.status <> ''in_progress'')
              )
          )
    )
        RETURN;

    -- Verificación (a): material_lot_id debe estar asignado
    IF EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = ''in_progress''
          AND i.material_lot_id IS NULL
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> ''in_progress''))
          )
    )
    BEGIN
        RAISERROR(
            N''BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id ''
            + N''asignado en production.production_orders. ''
            + N''Asigne un lote de material aprobado antes de cambiar status a in_progress.'',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Verificación (b) + (c): HRC, espectrometría Y status = ''approved'' en el lote
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
        WHERE i.status = ''in_progress''
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> ''in_progress''))
          )
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
              OR ml.status <> ''approved''
          )
    )
    BEGIN
        RAISERROR(
            N''BIBLIA MECANIZADOS Ley 2: el lote de material no cumple los requisitos de entrada. ''
            + N''El lote debe tener: hardness_hrc medido, spectrometry_passed = 1 ''
            + N''y status = ''''approved'''' antes del primer corte.'',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Auditoría del gate aprobado en maintenance.audit_ledger
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        ''production.production_orders'',
        i.id,
        ''MACHINING_GATE_PASSED'',
        CONCAT(''{"material_lot_id":"'', CAST(i.material_lot_id AS NVARCHAR(36)), ''"}'' ),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
               ''00000000-0000-0000-0000-000000000000''),
        SYSUTCDATETIME(),
        i.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted AS i
    WHERE i.status = ''in_progress''
      AND i.material_lot_id IS NOT NULL;
END;
';
        PRINT '  [OK] Trigger production.trg_prod_orders_material_gate creado.';
        PRINT '       Usa i.status = ''in_progress'' (columna real verificada).';
        PRINT '       Auditoría en maintenance.audit_ledger.';
    END
    ELSE
        PRINT '  [SKIP] Trigger omitido: material_lot_id no existe en production_orders.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando trigger trg_prod_orders_material_gate: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 6: TRIGGER GATE EN maintenance.manufacturing_orders
-- Misma lógica que el de production_orders.
-- Usa i.status (NO production_status) — columna verificada en esquema real.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 6: Creando trigger trg_mfg_orders_material_gate...';

BEGIN TRY
    IF COL_LENGTH('maintenance.manufacturing_orders', 'material_lot_id') IS NOT NULL
    BEGIN
        IF OBJECT_ID('maintenance.trg_mfg_orders_material_gate', 'TR') IS NOT NULL
            DROP TRIGGER maintenance.trg_mfg_orders_material_gate;

        EXEC sp_executesql N'
CREATE TRIGGER maintenance.trg_mfg_orders_material_gate
ON maintenance.manufacturing_orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Solo actuar cuando status cambia a ''in_progress''
    IF NOT EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = ''in_progress''
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (
                  SELECT 1 FROM deleted AS d
                  WHERE d.id = i.id
                    AND (d.status IS NULL OR d.status <> ''in_progress'')
              )
          )
    )
        RETURN;

    -- Verificación (a): material_lot_id debe estar asignado
    IF EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = ''in_progress''
          AND i.material_lot_id IS NULL
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> ''in_progress''))
          )
    )
    BEGIN
        RAISERROR(
            N''BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id ''
            + N''asignado en maintenance.manufacturing_orders. ''
            + N''Asigne un lote de material aprobado antes de cambiar status a in_progress.'',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Verificación (b) + (c): HRC, espectrometría Y status = ''approved'' en el lote
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
        WHERE i.status = ''in_progress''
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> ''in_progress''))
          )
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
              OR ml.status <> ''approved''
          )
    )
    BEGIN
        RAISERROR(
            N''BIBLIA MECANIZADOS Ley 2: el lote de material no cumple los requisitos de entrada ''
            + N''en maintenance.manufacturing_orders. ''
            + N''El lote debe tener: hardness_hrc medido, spectrometry_passed = 1 ''
            + N''y status = ''''approved'''' antes del primer corte.'',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Auditoría del gate aprobado en maintenance.audit_ledger
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        ''maintenance.manufacturing_orders'',
        i.id,
        ''MACHINING_GATE_PASSED'',
        CONCAT(''{"material_lot_id":"'', CAST(i.material_lot_id AS NVARCHAR(36)), ''"}'' ),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
               ''00000000-0000-0000-0000-000000000000''),
        SYSUTCDATETIME(),
        i.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted AS i
    WHERE i.status = ''in_progress''
      AND i.material_lot_id IS NOT NULL;
END;
';
        PRINT '  [OK] Trigger maintenance.trg_mfg_orders_material_gate creado.';
        PRINT '       Usa i.status = ''in_progress'' (columna real verificada).';
    END
    ELSE
    BEGIN
        PRINT '  [WARN] Columna material_lot_id NO existe en maintenance.manufacturing_orders.';
        PRINT '         Ejecutar el pre-requisito manual (ver cabecera del fichero).';
        PRINT '         OMITIENDO trigger trg_mfg_orders_material_gate.';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando trigger trg_mfg_orders_material_gate: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 7: TRIGGER trg_mlc_descuenta_stock
-- Anti-stock-negativo con UPDLOCK + HOLDLOCK para serializar consumos
-- concurrentes sobre el mismo lote (anti-race-condition).
-- Si stock queda en 0 y lote estaba aprobado, lo marca como 'consumed'.
-- Auditoría en maintenance.audit_ledger.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 7: Creando trigger materials.trg_mlc_descuenta_stock...';

IF OBJECT_ID('materials.trg_mlc_descuenta_stock', 'TR') IS NOT NULL
    DROP TRIGGER materials.trg_mlc_descuenta_stock;
GO

CREATE TRIGGER materials.trg_mlc_descuenta_stock
ON materials.material_lot_consumption
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- UPDLOCK + HOLDLOCK: serializa consumos concurrentes sobre el mismo lote.
    -- Sin esto, dos transacciones concurrentes podrían verificar el mismo saldo
    -- positivo y ambas pasar, generando stock negativo.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml WITH (UPDLOCK, HOLDLOCK)
            ON ml.id = i.material_lot_id
        WHERE i.reverted = 0
          AND (ml.quantity_remaining - i.quantity_consumed) < 0
    )
    BEGIN
        RAISERROR(
            N'Stock insuficiente en el lote de material: quantity_remaining quedaría negativo. '
            + N'Verifique la cantidad disponible antes de registrar el consumo.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Descontar quantity_consumed de quantity_remaining
    -- Si el stock llega a 0 y el lote estaba aprobado, marcarlo como 'consumed'
    UPDATE ml
    SET
        ml.quantity_remaining = ml.quantity_remaining - i.quantity_consumed,
        ml.updated_at         = SYSUTCDATETIME(),
        ml.status             = CASE
                                    WHEN (ml.quantity_remaining - i.quantity_consumed) = 0
                                         AND ml.status = 'approved'
                                    THEN 'consumed'
                                    ELSE ml.status
                                END
    FROM materials.material_lots AS ml
    INNER JOIN inserted AS i ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;

    -- Auditoría del consumo en maintenance.audit_ledger
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        'materials.material_lots',
        i.material_lot_id,
        'STOCK_CONSUMED',
        CONCAT(
            '{"quantity_consumed":', CAST(i.quantity_consumed AS NVARCHAR(10)),
            ',"entity_type":"', i.consumed_in_entity_type,
            '","entity_id":"', CAST(i.consumed_in_entity_id AS NVARCHAR(36)), '"}'
        ),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               '00000000-0000-0000-0000-000000000000'),
        SYSUTCDATETIME(),
        ml.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted AS i
    INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;
END;
GO

PRINT '  [OK] Trigger materials.trg_mlc_descuenta_stock creado.';
PRINT '       UPDLOCK + HOLDLOCK anti-race-condition de stock negativo.';
PRINT '       Auditoría en maintenance.audit_ledger.';
GO

-- ============================================================================
-- BLOQUE 8: VISTA materials.v_lots_traceability
-- Responde la pregunta de auditoría IATF/VDA 6.3:
-- "¿Bajo qué material (colada, grado, HRC, espectrometría) se mecanizó esta pieza?"
-- Si las columnas material_lot_id no existen en production_orders /
-- manufacturing_orders (pre-requisito no ejecutado), la vista usa solo
-- materials.material_lot_consumption para la trazabilidad de consumo,
-- sin JOIN directo a las órdenes.
-- Columna estado: po.status y mo.status (NO production_status — verificado).
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 8: Creando vista materials.v_lots_traceability...';

IF OBJECT_ID('materials.v_lots_traceability', 'V') IS NOT NULL
    DROP VIEW materials.v_lots_traceability;
GO

-- La vista se adapta según si el pre-requisito se ejecutó o no.
-- Condición verificada en tiempo de ejecución via sp_executesql.
BEGIN TRY
    DECLARE @col_po  BIT = CASE WHEN COL_LENGTH('production.production_orders',       'material_lot_id') IS NOT NULL THEN 1 ELSE 0 END;
    DECLARE @col_mo  BIT = CASE WHEN COL_LENGTH('maintenance.manufacturing_orders',   'material_lot_id') IS NOT NULL THEN 1 ELSE 0 END;

    IF @col_po = 1 AND @col_mo = 1
    BEGIN
        -- Vista completa con JOIN a production_orders y manufacturing_orders
        EXEC sp_executesql N'
CREATE VIEW materials.v_lots_traceability
AS
SELECT
    ml.id                                   AS lot_id,
    ml.lot_code                             AS colada_proveedor,
    ml.internal_lot_code                    AS codigo_interno_paver,
    ml.material_type                        AS tipo_material,
    ml.material_grade                       AS grado_material,
    ml.supplier_id,
    ml.reception_date                       AS fecha_recepcion,
    ml.reception_inspection_id              AS id_inspeccion_entrada,
    ml.hardness_hrc                         AS dureza_hrc_medida,
    ml.spectrometry_test_date               AS fecha_espectrometria,
    ml.spectrometry_passed                  AS espectrometria_aprobada,
    ml.spectrometry_certificate_path        AS ruta_cert_espectrometria,
    ml.heat_treatment_certificate_path      AS ruta_cert_tratamiento_termico,
    ml.chemical_composition_json            AS composicion_quimica_json,
    ml.dimensions_specification             AS especificacion_dimensiones,
    ml.weight_kg                            AS peso_kg,
    ml.status                               AS estado_lote,
    ml.quantity_received                    AS cantidad_recibida,
    ml.quantity_remaining                   AS cantidad_restante,
    ml.approved_at                          AS fecha_aprobacion,
    ml.blocked_reason                       AS motivo_bloqueo,
    ml.company_id,
    mlc.id                                  AS id_consumo,
    mlc.consumed_in_entity_type             AS tipo_entidad_consumidora,
    mlc.consumed_in_entity_id               AS id_entidad_consumidora,
    mlc.quantity_consumed                   AS cantidad_consumida,
    mlc.consumed_at                         AS fecha_consumo,
    mlc.operation_phase                     AS fase_operacion,
    mlc.reverted                            AS consumo_revertido,
    mlc.revert_reason                       AS motivo_reversion,
    po.id                                   AS of_produccion_id,
    po.status                               AS of_estado,
    mo.id                                   AS om_mantenimiento_id,
    mo.status                               AS om_estado
FROM materials.material_lots AS ml
LEFT JOIN materials.material_lot_consumption AS mlc
    ON mlc.material_lot_id = ml.id
LEFT JOIN production.production_orders AS po
    ON po.material_lot_id = ml.id
LEFT JOIN maintenance.manufacturing_orders AS mo
    ON mo.material_lot_id = ml.id;
';
        PRINT '  [OK] Vista materials.v_lots_traceability creada (versión completa con JOIN a órdenes).';
    END
    ELSE
    BEGIN
        -- Vista reducida: solo materials (pre-requisito no ejecutado)
        EXEC sp_executesql N'
CREATE VIEW materials.v_lots_traceability
AS
-- Vista reducida: pre-requisito no ejecutado, columna material_lot_id ausente en órdenes.
-- Para versión completa, ejecutar pre-requisito y recrear esta vista.
SELECT
    ml.id                                   AS lot_id,
    ml.lot_code                             AS colada_proveedor,
    ml.internal_lot_code                    AS codigo_interno_paver,
    ml.material_type                        AS tipo_material,
    ml.material_grade                       AS grado_material,
    ml.supplier_id,
    ml.reception_date                       AS fecha_recepcion,
    ml.reception_inspection_id              AS id_inspeccion_entrada,
    ml.hardness_hrc                         AS dureza_hrc_medida,
    ml.spectrometry_test_date               AS fecha_espectrometria,
    ml.spectrometry_passed                  AS espectrometria_aprobada,
    ml.spectrometry_certificate_path        AS ruta_cert_espectrometria,
    ml.heat_treatment_certificate_path      AS ruta_cert_tratamiento_termico,
    ml.chemical_composition_json            AS composicion_quimica_json,
    ml.dimensions_specification             AS especificacion_dimensiones,
    ml.weight_kg                            AS peso_kg,
    ml.status                               AS estado_lote,
    ml.quantity_received                    AS cantidad_recibida,
    ml.quantity_remaining                   AS cantidad_restante,
    ml.approved_at                          AS fecha_aprobacion,
    ml.blocked_reason                       AS motivo_bloqueo,
    ml.company_id,
    mlc.id                                  AS id_consumo,
    mlc.consumed_in_entity_type             AS tipo_entidad_consumidora,
    mlc.consumed_in_entity_id               AS id_entidad_consumidora,
    mlc.quantity_consumed                   AS cantidad_consumida,
    mlc.consumed_at                         AS fecha_consumo,
    mlc.operation_phase                     AS fase_operacion,
    mlc.reverted                            AS consumo_revertido,
    mlc.revert_reason                       AS motivo_reversion,
    NULL                                    AS of_produccion_id,
    NULL                                    AS of_estado,
    NULL                                    AS om_mantenimiento_id,
    NULL                                    AS om_estado
FROM materials.material_lots AS ml
LEFT JOIN materials.material_lot_consumption AS mlc
    ON mlc.material_lot_id = ml.id;
';
        PRINT '  [WARN] Vista materials.v_lots_traceability creada en versión REDUCIDA.';
        PRINT '         Pre-requisito no ejecutado: columnas de órdenes aparecen como NULL.';
        PRINT '         Ejecutar pre-req y recrear la vista para versión completa.';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando vista v_lots_traceability: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 9: AUDITORÍA DE CREACIÓN DEL SCHEMA
-- Registra el evento de creación del módulo materials en audit_ledger.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 9: Registrando creación del módulo materials en audit_ledger...';

BEGIN TRY
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    VALUES (
        'materials.material_lots',
        '00000000-0000-0000-0000-000000000000',
        'SCHEMA_CREATED',
        '{"migration":"V228","description":"Schema materials y tablas de trazabilidad creados"}',
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               '00000000-0000-0000-0000-000000000000'),
        SYSUTCDATETIME(),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'company_id') AS UNIQUEIDENTIFIER),
               '00000000-0000-0000-0000-000000000000'),
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    );
    PRINT '  [OK] Evento de creación registrado en maintenance.audit_ledger.';
END TRY
BEGIN CATCH
    -- No es bloqueante si falla el registro de auditoría de la migración en sí
    PRINT '  [WARN] No se pudo registrar evento en audit_ledger: ' + ERROR_MESSAGE();
END CATCH

GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V228 — RESUMEN (REGENERADA DESDE CERO, ESQUEMA 100% VERIFICADO):';
PRINT '  [ 1] SCHEMA   materials                                    — CREADO';
PRINT '  [ 2] TABLA    materials.material_lots                      — CREADA';
PRINT '       company_id UNIQUEIDENTIFIER FK → box00_adn.companies(id)';
PRINT '       CHECK ISJSON en chemical_composition_json';
PRINT '       lot_code UNIQUE, internal_lot_code nullable (sin UNIQUE en tabla)';
PRINT '  [ 3] ÍNDICES  materials.material_lots                      — CREADOS';
PRINT '       UX_material_lots_internal_lot_code (unique filtrado WHERE NOT NULL)';
PRINT '  [ 4] TABLA    materials.material_lot_consumption           — CREADA';
PRINT '  [ 5] TRIGGER  production.trg_prod_orders_material_gate     — CONDICIONAL';
PRINT '       Activo solo si pre-requisito ejecutado; usa i.status (no production_status)';
PRINT '  [ 6] TRIGGER  maintenance.trg_mfg_orders_material_gate     — CONDICIONAL';
PRINT '       Activo solo si pre-requisito ejecutado; usa i.status (no production_status)';
PRINT '  [ 7] TRIGGER  materials.trg_mlc_descuenta_stock            — CREADO';
PRINT '       UPDLOCK + HOLDLOCK anti-race-condition de stock negativo';
PRINT '  [ 8] VISTA    materials.v_lots_traceability                — CREADA';
PRINT '       Completa si pre-req ejecutado; reducida (NULLs en órdenes) si no';
PRINT '  [ 9] AUDITORÍA evento de creación en maintenance.audit_ledger';
PRINT '--------------------------------------------------------------------';
PRINT 'CORRECCIONES vs versión verified anterior:';
PRINT '  - Eliminado USE PaverBD';
PRINT '  - company_id UNIQUEIDENTIFIER (no TINYINT) — FK a companies(id) no companies(company_id)';
PRINT '  - Auditoría en maintenance.audit_ledger (no audit.audit_ledger)';
PRINT '  - INSERT audit con columnas correctas: table_name, record_id, action,';
PRINT '    new_values, performed_by, performed_at, company_id, is_active,';
PRINT '    created_at, modified_at';
PRINT '  - Triggers usan i.status = ''in_progress'' (no production_status ni ''machining'')';
PRINT '  - ALTER TABLE bloqueado por DDL trigger → documentado como pre-requisito';
PRINT '  - Triggers creados via sp_executesql (condicional a existencia de columna)';
PRINT '  - Vista adaptativa: completa o reducida según pre-requisito';
PRINT '  - DROP TRIGGER fuera de BEGIN TRY para evitar errores de lote';
PRINT '============================================================================';
PRINT 'V228 COMPLETADA — Trazabilidad de lotes de material operativa.';
PRINT 'IMPORTANTE: Sin el pre-requisito manual, gates de calidad no están activos.';
PRINT 'Biblia Mecanizados Ley 2 activa solo si pre-req ejecutado:';
PRINT '  HRC medido + espectrometría aprobada + status=approved antes del primer corte.';
PRINT '============================================================================';
