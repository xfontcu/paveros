-- ============================================================================
-- MIGRATION V228: TRAZABILIDAD DE LOTES DE MATERIAL
-- Date: 2026-05-09
-- Purpose: Trazabilidad obligatoria de material según Biblia Mecanizados
--          (HRC + colada + espectrometría antes del primer corte).
--          Sin este registro no existe trazabilidad ante reclamación IATF/VDA 6.3.
-- ============================================================================
-- FIXES APLICADOS vs versión proposed:
--   FIX 1:  company_id en material_lots es UNIQUEIDENTIFIER NOT NULL, FK a companies(id).
--   FIX 2:  internal_lot_code no tiene UNIQUE constraint; usa unique index filtrado
--           UX_material_lots_internal_lot_code WHERE internal_lot_code IS NOT NULL.
--   FIX 3:  Trigger filtra por status (no production_status) y 'in_progress' (no 'machining').
--   FIX 4:  Trigger también en INSERT (no solo UPDATE) en production_orders
--           y maintenance.manufacturing_orders.
--   FIX 5:  Trigger verifica también material_lots.status = 'approved'.
--   FIX 6:  RLS dedicada para materials.material_lots con funciones predicate propias.
--           Si falla, RAISE error (no warn-only).
--   FIX 7:  Trigger equivalente en maintenance.manufacturing_orders.
--   FIX 8:  CHECK ISJSON en chemical_composition_json.
--   FIX 9:  Trigger de consumo usa WITH (UPDLOCK, HOLDLOCK) en SELECT de stock.
--   FIX 10: Toda auditoría va a audit.audit_ledger con esquema correcto.
-- FIXED (v227→v233):
--   FIXED A: Eliminado USE PaverBD; (BD destino determinada por la conexión).
--   FIXED B: company_id UNIQUEIDENTIFIER NOT NULL (no TINYINT), FK a companies(id).
--   FIXED C: columna de estado en production_orders y manufacturing_orders = status (no production_status).
--   FIXED D: RLS predicate usa UNIQUEIDENTIFIER (no TINYINT).
-- ============================================================================

-- USE PaverBD; -- FIXED A: eliminado; la BD destino la determina la conexión
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V228: TRAZABILIDAD DE LOTES DE MATERIAL';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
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
-- FIXED B: company_id es UNIQUEIDENTIFIER NOT NULL con FK a box00_adn.companies(id).
-- FIX 2: Se elimina UNIQUE constraint en internal_lot_code de la definición
--        de tabla; se aplica como unique index filtrado en bloque posterior.
-- FIX 8: CHECK ISJSON en chemical_composition_json.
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
            -- ── Clave primaria ──────────────────────────────────────────────
            id                              UNIQUEIDENTIFIER    NOT NULL
                                            CONSTRAINT PK_material_lots PRIMARY KEY
                                            DEFAULT NEWSEQUENTIALID(),

            -- ── Identificación del lote ──────────────────────────────────────
            -- lot_code: código de colada/lote tal cual viene del proveedor.
            -- Clave para cruzar con certificado 3.1 EN10204.
            lot_code                        NVARCHAR(50)        NOT NULL,
            -- internal_lot_code: código interno Paver (ej: LOT-2026-00001).
            -- Nullable: se aplica unicidad mediante unique index filtrado (FIX 2).
            internal_lot_code               NVARCHAR(50)        NULL,

            -- ── Tipo y grado de material ─────────────────────────────────────
            material_type                   NVARCHAR(50)        NOT NULL
                                            CONSTRAINT CK_material_lots_type
                                            CHECK (material_type IN (
                                                'steel_tool','steel_structural',
                                                'aluminum','copper','carbide','other'
                                            )),
            material_grade                  NVARCHAR(50)        NOT NULL,

            -- ── Proveedor ────────────────────────────────────────────────────
            supplier_id                     UNIQUEIDENTIFIER    NULL,

            -- ── Multitenant: UNIQUEIDENTIFIER para coincidir con el estándar (FIXED B) ──
            -- FK a box00_adn.companies(id) que es UNIQUEIDENTIFIER (verificado en BD real).
            company_id                      UNIQUEIDENTIFIER    NOT NULL,

            -- ── Recepción ────────────────────────────────────────────────────
            reception_date                  DATETIME2           NOT NULL,
            reception_inspection_id         UNIQUEIDENTIFIER    NULL,

            -- ── Dureza Rockwell C (medida real, no nominal) ──────────────────
            hardness_hrc                    DECIMAL(4,1)        NULL
                                            CONSTRAINT CK_material_lots_hrc
                                            CHECK (hardness_hrc IS NULL OR
                                                   (hardness_hrc >= 0 AND hardness_hrc <= 80)),
            hardness_certificate_id         UNIQUEIDENTIFIER    NULL,

            -- ── Espectrometría ───────────────────────────────────────────────
            -- FIX 8: CHECK ISJSON — impide insertar texto libre en columna JSON.
            chemical_composition_json       NVARCHAR(MAX)       NULL
                                            CONSTRAINT CK_material_lots_json
                                            CHECK (chemical_composition_json IS NULL
                                                   OR ISJSON(chemical_composition_json) = 1),
            spectrometry_test_date          DATETIME2           NULL,
            spectrometry_passed             BIT                 NULL,
            spectrometry_certificate_path   NVARCHAR(500)       NULL,

            -- ── Tratamiento térmico ──────────────────────────────────────────
            heat_treatment_certificate_path NVARCHAR(500)       NULL,

            -- ── Dimensiones y masa ───────────────────────────────────────────
            dimensions_specification        NVARCHAR(200)       NULL,
            weight_kg                       DECIMAL(10,3)       NULL,

            -- ── Cantidades ───────────────────────────────────────────────────
            quantity_received               INT                 NOT NULL
                                            CONSTRAINT CK_material_lots_qty_received
                                            CHECK (quantity_received > 0),
            quantity_remaining              INT                 NOT NULL
                                            CONSTRAINT CK_material_lots_qty_remaining
                                            CHECK (quantity_remaining >= 0),

            -- ── Estado del lote ──────────────────────────────────────────────
            -- FIX 5: el gate trigger verifica status = 'approved' antes de permitir mecanizado.
            status                          NVARCHAR(30)        NOT NULL
                                            CONSTRAINT CK_material_lots_status
                                            CHECK (status IN (
                                                'pending_inspection','approved',
                                                'quarantined','rejected','consumed','blocked'
                                            ))
                                            DEFAULT 'pending_inspection',
            approved_at                     DATETIME2           NULL,
            approved_by                     UNIQUEIDENTIFIER    NULL,
            blocked_reason                  NVARCHAR(500)       NULL,

            -- ── Soft delete ──────────────────────────────────────────────────
            is_active                       BIT                 NOT NULL    DEFAULT 1,

            -- ── Auditoría estándar ────────────────────────────────────────────
            created_at                      DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            created_by                      UNIQUEIDENTIFIER    NULL,
            updated_at                      DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            updated_by                      UNIQUEIDENTIFIER    NULL,

            -- ── UNIQUE en lot_code (el código de proveedor sí es único) ──────
            -- internal_lot_code se gestiona mediante índice filtrado (FIX 2).
            CONSTRAINT UQ_material_lots_lot_code UNIQUE (lot_code),

            -- ── Foreign Keys ─────────────────────────────────────────────────
            CONSTRAINT FK_material_lots_supplier
                FOREIGN KEY (supplier_id)
                REFERENCES master.suppliers(id),

            -- FIXED B: FK a companies(id) UNIQUEIDENTIFIER (columna PK real de la tabla)
            CONSTRAINT FK_material_lots_company
                FOREIGN KEY (company_id)
                REFERENCES box00_adn.companies(id),

            CONSTRAINT FK_material_lots_inspection
                FOREIGN KEY (reception_inspection_id)
                REFERENCES quality.incoming_inspections(id),

            CONSTRAINT FK_material_lots_approved_by
                FOREIGN KEY (approved_by)
                REFERENCES box00_adn.staff(id)
        );

        PRINT '  [OK] Tabla materials.material_lots creada.';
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
-- FIX 2: unique index filtrado para internal_lot_code (soporta múltiples NULLs
--         pero prohíbe duplicados entre valores no nulos).
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 3: Creando índices de materials.material_lots...';

BEGIN TRY
    -- Índice de búsqueda rápida por código de proveedor
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_lot_code'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_lot_code
            ON materials.material_lots (lot_code);

    -- FIX 2: Unique index filtrado — permite NULLs múltiples, prohíbe valores duplicados
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_material_lots_internal_lot_code'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE UNIQUE NONCLUSTERED INDEX UX_material_lots_internal_lot_code
            ON materials.material_lots (internal_lot_code)
            WHERE internal_lot_code IS NOT NULL;

    -- Índice por proveedor (reclamaciones cruzadas)
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_supplier_id'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_supplier_id
            ON materials.material_lots (supplier_id);

    -- Índice filtrado: solo lotes activos por estado (consultas operativas)
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_status_active'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_status_active
            ON materials.material_lots (status)
            WHERE is_active = 1;

    -- Índice para ordenación cronológica de recepciones
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_reception_date'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_reception_date
            ON materials.material_lots (reception_date DESC);

    PRINT '  [OK] Índices de materials.material_lots creados.';
    PRINT '       FIX 2: UX_material_lots_internal_lot_code (unique filtrado, soporta NULLs múltiples)';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando índices de material_lots: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 4: TABLA materials.material_lot_consumption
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
            -- ── Clave primaria ──────────────────────────────────────────────
            id                          UNIQUEIDENTIFIER    NOT NULL
                                        CONSTRAINT PK_material_lot_consumption PRIMARY KEY
                                        DEFAULT NEWSEQUENTIALID(),

            -- ── Lote consumido ───────────────────────────────────────────────
            material_lot_id             UNIQUEIDENTIFIER    NOT NULL,

            -- ── Entidad que consume (polimorfismo controlado) ─────────────────
            consumed_in_entity_type     NVARCHAR(50)        NOT NULL
                                        CONSTRAINT CK_mlc_entity_type
                                        CHECK (consumed_in_entity_type IN (
                                            'production_order','manufacturing_order',
                                            'work_order','die_component'
                                        )),
            consumed_in_entity_id       UNIQUEIDENTIFIER    NOT NULL,

            -- ── Cantidad consumida ───────────────────────────────────────────
            quantity_consumed           INT                 NOT NULL
                                        CONSTRAINT CK_mlc_qty_consumed
                                        CHECK (quantity_consumed > 0),

            -- ── Cuándo y quién ───────────────────────────────────────────────
            consumed_at                 DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            consumed_by                 UNIQUEIDENTIFIER    NULL,

            -- ── Fase de operación ────────────────────────────────────────────
            operation_phase             NVARCHAR(50)        NULL,

            -- ── Reversión ────────────────────────────────────────────────────
            reverted                    BIT                 NOT NULL    DEFAULT 0,
            revert_reason               NVARCHAR(500)       NULL,

            -- ── Notas libres ─────────────────────────────────────────────────
            notes                       NVARCHAR(500)       NULL,

            -- ── Foreign Keys ─────────────────────────────────────────────────
            CONSTRAINT FK_mlc_material_lot
                FOREIGN KEY (material_lot_id)
                REFERENCES materials.material_lots(id),

            CONSTRAINT FK_mlc_consumed_by
                FOREIGN KEY (consumed_by)
                REFERENCES box00_adn.staff(id)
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

-- ── Índices de materials.material_lot_consumption ────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_mlc_material_lot_id'
                   AND object_id = OBJECT_ID('materials.material_lot_consumption'))
        CREATE INDEX IX_mlc_material_lot_id
            ON materials.material_lot_consumption (material_lot_id);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_mlc_entity_type_id'
                   AND object_id = OBJECT_ID('materials.material_lot_consumption'))
        CREATE INDEX IX_mlc_entity_type_id
            ON materials.material_lot_consumption (consumed_in_entity_type, consumed_in_entity_id);

    PRINT '  [OK] Índices de materials.material_lot_consumption creados.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo creando índices de material_lot_consumption: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 5: ALTER production.production_orders — columna material_lot_id
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 5: Añadiendo material_lot_id a production.production_orders...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('production.production_orders')
          AND name = 'material_lot_id'
    )
    BEGIN
        ALTER TABLE production.production_orders
            ADD material_lot_id UNIQUEIDENTIFIER NULL;

        ALTER TABLE production.production_orders
            ADD CONSTRAINT FK_prod_orders_material_lot
                FOREIGN KEY (material_lot_id)
                REFERENCES materials.material_lots(id);

        PRINT '  [OK] Columna material_lot_id añadida a production.production_orders.';
    END
    ELSE
        PRINT '  [SKIP] material_lot_id ya existe en production.production_orders.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo en ALTER production.production_orders: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 6: ALTER maintenance.manufacturing_orders — columna material_lot_id
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 6: Añadiendo material_lot_id a maintenance.manufacturing_orders...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders')
          AND name = 'material_lot_id'
    )
    BEGIN
        ALTER TABLE maintenance.manufacturing_orders
            ADD material_lot_id UNIQUEIDENTIFIER NULL;

        ALTER TABLE maintenance.manufacturing_orders
            ADD CONSTRAINT FK_mfg_orders_material_lot
                FOREIGN KEY (material_lot_id)
                REFERENCES materials.material_lots(id);

        PRINT '  [OK] Columna material_lot_id añadida a maintenance.manufacturing_orders.';
    END
    ELSE
        PRINT '  [SKIP] material_lot_id ya existe en maintenance.manufacturing_orders.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo en ALTER maintenance.manufacturing_orders: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 7: TRIGGER trg_prod_orders_material_gate
-- FIX 3: Filtra por status (no production_status) y valor 'in_progress'.
-- FIX 4: AFTER INSERT + AFTER UPDATE (no solo UPDATE).
-- FIX 5: Verifica también material_lots.status = 'approved'.
-- FIX 10: Auditoría en audit.audit_ledger con columnas correctas.
-- FIXED C: columna de estado en production.production_orders = status (no production_status).
--
-- Biblia Mecanizados Ley 2: antes de iniciar el mecanizado el sistema
-- verifica que:
--   (a) existe un lote de material asignado,
--   (b) ese lote tiene HRC medido y espectrometría aprobada,
--   (c) ese lote está en estado 'approved' (no quarantined, rejected, etc.).
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 7: Creando trigger trg_prod_orders_material_gate en production.production_orders...';

BEGIN TRY
    IF OBJECT_ID('production.trg_prod_orders_material_gate', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_prod_orders_material_gate;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger existente trg_prod_orders_material_gate: ' + ERROR_MESSAGE();
END CATCH

GO

-- FIX 4: AFTER INSERT, UPDATE — cubre la inserción directa en estado in_progress
-- FIXED C: columna de estado = status (verificado en BD real: production.production_orders.status)
CREATE TRIGGER production.trg_prod_orders_material_gate
ON production.production_orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- FIXED C: Filtrar por status = 'in_progress' (columna real de production_orders)
    -- FIX 4: Para INSERT, actuar si se inserta directamente con status = 'in_progress'
    IF NOT EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = 'in_progress'
          AND (
              -- Caso INSERT: DELETED no tiene filas → status anterior era NULL
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR
              -- Caso UPDATE: status cambió a 'in_progress'
              EXISTS (
                  SELECT 1 FROM deleted AS d
                  WHERE d.id = i.id
                    AND (d.status IS NULL OR d.status <> 'in_progress')
              )
          )
    )
        RETURN;

    -- ── Verificación (a): material_lot_id debe estar asignado ───────────────
    IF EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = 'in_progress'
          AND i.material_lot_id IS NULL
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> 'in_progress'))
          )
    )
    BEGIN
        RAISERROR(
            N'BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id '
            + N'asignado en production.production_orders. '
            + N'Asigne un lote de material aprobado antes de cambiar status a in_progress.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ── Verificación (b) + (c): HRC, espectrometría Y estado 'approved' ──────
    -- FIX 5: se añade la verificación de ml.status = 'approved'
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
        WHERE i.status = 'in_progress'
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> 'in_progress'))
          )
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
              OR ml.status <> 'approved'          -- FIX 5: lote debe estar aprobado
          )
    )
    BEGIN
        RAISERROR(
            N'BIBLIA MECANIZADOS Ley 2: el lote de material no cumple los requisitos de entrada. '
            + N'El lote debe tener: hardness_hrc medido, spectrometry_passed = 1 '
            + N'y status = ''approved'' antes del primer corte.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- FIX 10: Registrar el inicio de mecanizado en auditoría
    INSERT INTO audit.audit_ledger
        (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
    SELECT
        N'production.production_orders',
        i.id,
        N'MACHINING_GATE_PASSED',
        TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
        SYSUTCDATETIME(),
        N'Orden de producción pasó el gate de material. material_lot_id: '
            + CAST(i.material_lot_id AS NVARCHAR(36)),
        i.company_id
    FROM inserted AS i
    WHERE i.status = 'in_progress'
      AND i.material_lot_id IS NOT NULL;
END;

GO

PRINT '  [OK] Trigger production.trg_prod_orders_material_gate creado (AFTER INSERT, UPDATE).';
PRINT '       FIXED C: filtra por status = ''in_progress'' (columna real de production_orders)';
PRINT '       FIX 4: actúa en INSERT y UPDATE';
PRINT '       FIX 5: verifica también material_lots.status = ''approved''';

GO

-- ============================================================================
-- BLOQUE 8: TRIGGER trg_mfg_orders_material_gate
-- FIX 7: Trigger equivalente en maintenance.manufacturing_orders.
--        Misma lógica que el de production_orders.
-- FIXED C: columna de estado en manufacturing_orders = status (no production_status).
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 8: Creando trigger trg_mfg_orders_material_gate en maintenance.manufacturing_orders...';

BEGIN TRY
    IF OBJECT_ID('maintenance.trg_mfg_orders_material_gate', 'TR') IS NOT NULL
        DROP TRIGGER maintenance.trg_mfg_orders_material_gate;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger existente trg_mfg_orders_material_gate: ' + ERROR_MESSAGE();
END CATCH

GO

-- FIX 7: Trigger equivalente para maintenance.manufacturing_orders.
-- FIXED C: columna de estado = status (verificado en BD real: maintenance.manufacturing_orders.status)
CREATE TRIGGER maintenance.trg_mfg_orders_material_gate
ON maintenance.manufacturing_orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- FIXED C: Solo actuar cuando status cambia a 'in_progress'
    IF NOT EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = 'in_progress'
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (
                  SELECT 1 FROM deleted AS d
                  WHERE d.id = i.id
                    AND (d.status IS NULL OR d.status <> 'in_progress')
              )
          )
    )
        RETURN;

    -- ── Verificación (a): material_lot_id debe estar asignado ───────────────
    IF EXISTS (
        SELECT 1 FROM inserted AS i
        WHERE i.status = 'in_progress'
          AND i.material_lot_id IS NULL
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> 'in_progress'))
          )
    )
    BEGIN
        RAISERROR(
            N'BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id '
            + N'asignado en maintenance.manufacturing_orders. '
            + N'Asigne un lote de material aprobado antes de cambiar status a in_progress.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ── Verificación (b) + (c): HRC, espectrometría Y estado 'approved' ──────
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
        WHERE i.status = 'in_progress'
          AND (
              NOT EXISTS (SELECT 1 FROM deleted WHERE id = i.id)
              OR EXISTS (SELECT 1 FROM deleted AS d WHERE d.id = i.id
                         AND (d.status IS NULL OR d.status <> 'in_progress'))
          )
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
              OR ml.status <> 'approved'
          )
    )
    BEGIN
        RAISERROR(
            N'BIBLIA MECANIZADOS Ley 2: el lote de material no cumple los requisitos de entrada '
            + N'en maintenance.manufacturing_orders. '
            + N'El lote debe tener: hardness_hrc medido, spectrometry_passed = 1 '
            + N'y status = ''approved'' antes del primer corte.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- FIX 10: Auditoría del gate aprobado
    INSERT INTO audit.audit_ledger
        (entity_type, entity_id, action, changed_by, timestamp, details)
    SELECT
        N'maintenance.manufacturing_orders',
        i.id,
        N'MACHINING_GATE_PASSED',
        TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
        SYSUTCDATETIME(),
        N'Orden de fabricación pasó el gate de material. material_lot_id: '
            + CAST(i.material_lot_id AS NVARCHAR(36))
    FROM inserted AS i
    WHERE i.status = 'in_progress'
      AND i.material_lot_id IS NOT NULL;
END;

GO

PRINT '  [OK] Trigger maintenance.trg_mfg_orders_material_gate creado (AFTER INSERT, UPDATE).';

GO

-- ============================================================================
-- BLOQUE 9: TRIGGER trg_mlc_descuenta_stock
-- FIX 9: usa WITH (UPDLOCK, HOLDLOCK) en la verificación de stock para
--        evitar overconsumo concurrente (race condition).
-- FIX 10: Auditoría en audit.audit_ledger.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 9: Creando trigger materials.trg_mlc_descuenta_stock...';

BEGIN TRY
    IF OBJECT_ID('materials.trg_mlc_descuenta_stock', 'TR') IS NOT NULL
        DROP TRIGGER materials.trg_mlc_descuenta_stock;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger existente trg_mlc_descuenta_stock: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE TRIGGER materials.trg_mlc_descuenta_stock
ON materials.material_lot_consumption
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- FIX 9: UPDLOCK + HOLDLOCK en la verificación de stock para serializar
    -- consumos concurrentes sobre el mismo lote y evitar stock negativo
    -- por dos transacciones que verifican simultáneamente con el mismo saldo.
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
            N'Stock insuficiente en el lote de material: quantity_remaining quedaría en negativo. '
            + N'Verifique la cantidad disponible antes de registrar el consumo.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Descontar quantity_consumed de quantity_remaining (solo consumos no revertidos)
    UPDATE ml
    SET
        ml.quantity_remaining = ml.quantity_remaining - i.quantity_consumed,
        ml.updated_at         = SYSUTCDATETIME(),
        -- Si el stock llega a 0 y el lote estaba aprobado, marcarlo como consumido
        ml.status = CASE
                        WHEN (ml.quantity_remaining - i.quantity_consumed) = 0
                             AND ml.status = 'approved'
                        THEN 'consumed'
                        ELSE ml.status
                    END
    FROM materials.material_lots AS ml
    INNER JOIN inserted AS i ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;

    -- FIX 10: Auditoría del consumo en audit.audit_ledger
    INSERT INTO audit.audit_ledger
        (entity_type, entity_id, action, changed_by, timestamp, details)
    SELECT
        N'materials.material_lots',
        i.material_lot_id,
        N'STOCK_CONSUMED',
        TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
        SYSUTCDATETIME(),
        N'Consumo registrado. quantity_consumed: ' + CAST(i.quantity_consumed AS NVARCHAR(10))
        + N'. Entidad: ' + i.consumed_in_entity_type
        + N' id=' + CAST(i.consumed_in_entity_id AS NVARCHAR(36))
    FROM inserted AS i
    WHERE i.reverted = 0;
END;

GO

PRINT '  [OK] Trigger materials.trg_mlc_descuenta_stock creado.';
PRINT '       FIX 9: UPDLOCK + HOLDLOCK para serializar consumos concurrentes.';

GO

-- ============================================================================
-- BLOQUE 10: VISTA materials.v_lots_traceability
-- FIXED C: columna de estado en production_orders y manufacturing_orders = status
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 10: Creando vista materials.v_lots_traceability...';

BEGIN TRY
    IF OBJECT_ID('materials.v_lots_traceability', 'V') IS NOT NULL
        DROP VIEW materials.v_lots_traceability;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar vista existente v_lots_traceability: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE VIEW materials.v_lots_traceability
AS
-- Vista de trazabilidad completa: lote → proveedor → certificados → OF/OM vinculadas.
-- Responde la pregunta de auditoría IATF: "¿Bajo qué material (colada, grado, HRC,
-- espectrometría) se mecanizó esta pieza/orden?"
SELECT
    -- ── Identificación del lote ─────────────────────────────────────────────
    ml.id                                   AS lot_id,
    ml.lot_code                             AS colada_proveedor,
    ml.internal_lot_code                    AS codigo_interno_paver,
    ml.material_type                        AS tipo_material,
    ml.material_grade                       AS grado_material,

    -- ── Proveedor ───────────────────────────────────────────────────────────
    ml.supplier_id,

    -- ── Recepción ───────────────────────────────────────────────────────────
    ml.reception_date                       AS fecha_recepcion,
    ml.reception_inspection_id              AS id_inspeccion_entrada,

    -- ── Certificados de entrada (Biblia Mecanizados) ─────────────────────────
    ml.hardness_hrc                         AS dureza_hrc_medida,
    ml.hardness_certificate_id              AS id_certificado_dureza,
    ml.spectrometry_test_date               AS fecha_espectrometria,
    ml.spectrometry_passed                  AS espectrometria_aprobada,
    ml.spectrometry_certificate_path        AS ruta_cert_espectrometria,
    ml.heat_treatment_certificate_path      AS ruta_cert_tratamiento_termico,
    ml.chemical_composition_json            AS composicion_quimica_json,

    -- ── Dimensiones y masa ───────────────────────────────────────────────────
    ml.dimensions_specification             AS especificacion_dimensiones,
    ml.weight_kg                            AS peso_kg,

    -- ── Estado actual del lote ───────────────────────────────────────────────
    ml.status                               AS estado_lote,
    ml.quantity_received                    AS cantidad_recibida,
    ml.quantity_remaining                   AS cantidad_restante,
    ml.approved_at                          AS fecha_aprobacion,
    ml.blocked_reason                       AS motivo_bloqueo,

    -- ── Multitenant ─────────────────────────────────────────────────────────
    ml.company_id,

    -- ── Consumo: dónde se usó el material ────────────────────────────────────
    mlc.id                                  AS id_consumo,
    mlc.consumed_in_entity_type             AS tipo_entidad_consumidora,
    mlc.consumed_in_entity_id              AS id_entidad_consumidora,
    mlc.quantity_consumed                   AS cantidad_consumida,
    mlc.consumed_at                         AS fecha_consumo,
    mlc.operation_phase                     AS fase_operacion,
    mlc.reverted                            AS consumo_revertido,
    mlc.revert_reason                       AS motivo_reversion,

    -- ── Vinculación directa con OFs de producción ────────────────────────────
    -- FIXED C: usa status (columna real de production_orders)
    po.id                                   AS of_produccion_id,
    po.status                               AS of_estado,

    -- ── Vinculación con OMs de mantenimiento ─────────────────────────────────
    -- FIXED C: usa status (columna real de manufacturing_orders)
    mo.id                                   AS om_mantenimiento_id,
    mo.status                               AS om_estado

FROM materials.material_lots AS ml
LEFT JOIN materials.material_lot_consumption AS mlc
    ON mlc.material_lot_id = ml.id
LEFT JOIN production.production_orders AS po
    ON po.material_lot_id = ml.id
LEFT JOIN maintenance.manufacturing_orders AS mo
    ON mo.material_lot_id = ml.id;

GO

PRINT '  [OK] Vista materials.v_lots_traceability creada.';

GO

-- ============================================================================
-- BLOQUE 11: ROW LEVEL SECURITY — política DEDICADA para materials.material_lots
-- FIX 6: Crear función predicate y política RLS propias para material_lots.
--        NO usar la política global rls_company_isolation (evita acoplamiento).
--        Si falla, RAISE error (no warn-only).
--
-- FIXED B+D: La función filtra por company_id UNIQUEIDENTIFIER (verificado en BD real).
-- company_id en SESSION_CONTEXT se espera como UNIQUEIDENTIFIER o convertible.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 11: Creando función predicate RLS dedicada para materials.material_lots...';

BEGIN TRY
    -- Crear la función predicate dedicada para materials
    IF OBJECT_ID('materials.fn_rls_material_lots_company', 'IF') IS NOT NULL
        DROP FUNCTION materials.fn_rls_material_lots_company;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar función RLS anterior: ' + ERROR_MESSAGE();
END CATCH

GO

-- Función predicate: devuelve 1 (visible) si company_id de la fila coincide
-- con el company_id del contexto de sesión, o si el contexto no está definido
-- (modo admin/sistema — las aplicaciones deben siempre establecer el contexto).
-- FIXED D: parámetro y cast a UNIQUEIDENTIFIER (no TINYINT).
CREATE FUNCTION materials.fn_rls_material_lots_company
(
    @company_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS fn_result
    WHERE
        -- La fila es visible si el company_id coincide con el de la sesión
        @company_id = TRY_CAST(SESSION_CONTEXT(N'company_id') AS UNIQUEIDENTIFIER)
        -- O si no hay contexto de sesión (acceso de administrador/sistema)
        OR SESSION_CONTEXT(N'company_id') IS NULL;

GO

PRINT '  [OK] Función materials.fn_rls_material_lots_company creada.';

GO

-- Crear la política de seguridad dedicada para materials.material_lots
-- FIX 6: política propia (no depende de rls_company_isolation global).
-- Si falla: RAISE error (la migración no puede completarse sin RLS en una tabla
-- con datos de múltiples empresas — sería una vulnerabilidad de datos).
PRINT 'BLOQUE 11b: Creando política RLS rls_material_lots_company...';

BEGIN TRY
    -- Eliminar predicado de la política global si existía (evitar doble filtro)
    IF EXISTS (
        SELECT 1 FROM sys.security_predicates sp
        INNER JOIN sys.security_policies p ON sp.object_id = p.object_id
        WHERE OBJECT_NAME(sp.target_object_id) = 'material_lots'
          AND SCHEMA_NAME(OBJECTPROPERTY(sp.target_object_id, 'SchemaId')) = 'materials'
    )
    BEGIN
        -- No podemos eliminar solo el predicado sin conocer el nombre exacto de la política;
        -- si existe en la política global, se advertirá pero no se bloquea el resto.
        PRINT '  [WARN] Ya existe un predicado RLS sobre materials.material_lots. Revisar manualmente.';
    END

    -- Crear la política dedicada si no existe
    IF NOT EXISTS (
        SELECT 1 FROM sys.security_policies
        WHERE name = 'rls_material_lots_company'
    )
    BEGIN
        CREATE SECURITY POLICY materials.rls_material_lots_company
            ADD FILTER PREDICATE materials.fn_rls_material_lots_company(company_id)
            ON materials.material_lots
            WITH (STATE = ON);

        PRINT '  [OK] Política RLS rls_material_lots_company creada y activa.';
    END
    ELSE
        PRINT '  [SKIP] Política rls_material_lots_company ya existe.';
END TRY
BEGIN CATCH
    -- FIX 6: RAISE error — RLS no es opcional en tabla multitenant
    PRINT '  [ERROR] Fallo al crear política RLS para materials.material_lots: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V228 — RESUMEN DE CAMBIOS APLICADOS (VERSIÓN FIXED):';
PRINT '  [ 1] SCHEMA   materials                                    — CREADO';
PRINT '  [ 2] TABLA    materials.material_lots                      — CREADA';
PRINT '       FIXED B: company_id UNIQUEIDENTIFIER NOT NULL → companies(id)';
PRINT '       FIX 8:   CHECK ISJSON en chemical_composition_json';
PRINT '  [ 3] ÍNDICES  materials.material_lots                      — CREADOS';
PRINT '       FIX 2:   UX_material_lots_internal_lot_code (unique filtrado)';
PRINT '  [ 4] TABLA    materials.material_lot_consumption           — CREADA';
PRINT '  [ 5] COLUMNA  production.production_orders.material_lot_id — AÑADIDA';
PRINT '  [ 6] COLUMNA  maintenance.manufacturing_orders.material_lot_id — AÑADIDA';
PRINT '  [ 7] TRIGGER  production.trg_prod_orders_material_gate     — CREADO';
PRINT '       FIXED C: status = ''in_progress'' (columna real, no production_status)';
PRINT '       FIX 4:   AFTER INSERT, UPDATE';
PRINT '       FIX 5:   verifica material_lots.status = ''approved''';
PRINT '  [ 8] TRIGGER  maintenance.trg_mfg_orders_material_gate     — CREADO (FIX 7)';
PRINT '       FIXED C: status = ''in_progress'' (columna real, no production_status)';
PRINT '  [ 9] TRIGGER  materials.trg_mlc_descuenta_stock            — CREADO';
PRINT '       FIX 9:   UPDLOCK + HOLDLOCK anti-race-condition';
PRINT '  [10] VISTA    materials.v_lots_traceability                — CREADA';
PRINT '       FIXED C: po.status y mo.status (no production_status)';
PRINT '  [11] RLS      materials.rls_material_lots_company          — CREADA (FIX 6)';
PRINT '       FIX 6:   política dedicada, falla con RAISE (no warn-only)';
PRINT '       FIXED D: predicate UNIQUEIDENTIFIER (no TINYINT)';
PRINT '  [*]  FIX 10:  toda auditoría en audit.audit_ledger con esquema correcto';
PRINT '  [*]  FIXED A: USE PaverBD eliminado (BD por conexión)';
PRINT '============================================================================';
PRINT 'V228 COMPLETADA — Trazabilidad de lotes de material operativa.';
PRINT 'Biblia Mecanizados Ley 2 activa: no se puede iniciar mecanizado sin lote';
PRINT 'con HRC medido, espectrometría aprobada y status = approved.';
PRINT '============================================================================';
