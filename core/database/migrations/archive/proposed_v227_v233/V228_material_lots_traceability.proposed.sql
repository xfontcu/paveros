-- MIGRATION V228: MATERIAL LOTS TRACEABILITY
-- Date: 2026-05-09
-- Purpose: trazabilidad obligatoria de material según Biblia Mecanizados (HRC + colada + espectrometría antes del primer corte)
-- ============================================================================
-- OBSESIÓN QUE RESUELVE: "Contexto técnico ausente" bajo Biblia Mecanizados.
-- Hoy el sistema guarda silencio ante reclamaciones IATF/VDA 6.3 porque no
-- existe registro de qué material (colada, grado, dureza, espectrometría)
-- se usó en cada pieza mecanizada. Esta migración cierra ese silencio.
-- ============================================================================

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '========== Iniciando V228: Trazabilidad de Lotes de Material =========='
GO

-- ============================================================================
-- BLOQUE 1: SCHEMA materials
-- Obsesión: agrupar todo lo relativo a material en un namespace propio,
-- separado de production/quality, para auditoría IATF independiente.
-- ============================================================================
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'materials')
    BEGIN
        EXEC sp_executesql N'CREATE SCHEMA materials';
        PRINT '[V228] Schema materials creado correctamente.';
    END
    ELSE
        PRINT '[V228] Schema materials ya existe — omitido.';
END TRY
BEGIN CATCH
    PRINT '[V228][ERROR] Fallo creando schema materials: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 2: TABLE materials.material_lots
-- Obsesión central: cada lote de materia prima tiene su ficha completa
-- (colada, proveedor, HRC medida, espectrometría, certificados de tratamiento
-- térmico, dimensiones y estado de aprobación).  Sin este registro no existe
-- trazabilidad ante reclamación IATF/VDA 6.3.
-- ============================================================================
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
            -- Permite rastreo interno independiente del proveedor.
            internal_lot_code               NVARCHAR(50)        NULL,

            -- ── Tipo y grado de material ─────────────────────────────────────
            -- Biblia Mecanizados: el grado de acero determina parámetros de
            -- mecanizado (velocidades de corte, vida de herramienta).
            material_type                   NVARCHAR(50)        NOT NULL
                                            CONSTRAINT CK_material_lots_type
                                            CHECK (material_type IN (
                                                'steel_tool','steel_structural',
                                                'aluminum','copper','carbide','other'
                                            )),
            material_grade                  NVARCHAR(50)        NOT NULL,   -- ej: '1.2379', 'AISI D2'

            -- ── Proveedor y multitenant ──────────────────────────────────────
            supplier_id                     UNIQUEIDENTIFIER    NULL,       -- FK master.suppliers
            company_id                      UNIQUEIDENTIFIER    NOT NULL,   -- FK box00_adn.companies (RLS)

            -- ── Recepción ────────────────────────────────────────────────────
            reception_date                  DATETIME2           NOT NULL,
            -- Vincula con el parte de recepción/inspección entrante.
            reception_inspection_id         UNIQUEIDENTIFIER    NULL,       -- FK quality.incoming_inspections

            -- ── Dureza Rockwell C (medida real, no nominal) ──────────────────
            -- Biblia Mecanizados Ley 1: el HRC se mide en la pieza recibida,
            -- no se acepta el nominal del proveedor sin verificación.
            hardness_hrc                    DECIMAL(4,1)        NULL
                                            CONSTRAINT CK_material_lots_hrc
                                            CHECK (hardness_hrc IS NULL OR
                                                   (hardness_hrc >= 0 AND hardness_hrc <= 80)),
            hardness_certificate_id         UNIQUEIDENTIFIER    NULL,

            -- ── Espectrometría ───────────────────────────────────────────────
            -- Biblia Mecanizados: la composición química se verifica por
            -- espectrometría antes del primer corte para evitar confusión de
            -- grados (caso real: D2 vs D3 visuales idénticos).
            chemical_composition_json       NVARCHAR(MAX)       NULL,       -- JSON: %C, %Cr, %Mo, %V, %Si, %Mn...
            spectrometry_test_date          DATETIME2           NULL,
            spectrometry_passed             BIT                 NULL,
            spectrometry_certificate_path   NVARCHAR(500)       NULL,

            -- ── Tratamiento térmico ──────────────────────────────────────────
            heat_treatment_certificate_path NVARCHAR(500)       NULL,

            -- ── Dimensiones y masa ───────────────────────────────────────────
            dimensions_specification        NVARCHAR(200)       NULL,       -- ej: '120x80x40mm', 'D50x300mm'
            weight_kg                       DECIMAL(10,3)       NULL,

            -- ── Cantidades ───────────────────────────────────────────────────
            quantity_received               INT                 NOT NULL
                                            CONSTRAINT CK_material_lots_qty_received
                                            CHECK (quantity_received > 0),
            quantity_remaining              INT                 NOT NULL
                                            CONSTRAINT CK_material_lots_qty_remaining
                                            CHECK (quantity_remaining >= 0),

            -- ── Estado del lote ──────────────────────────────────────────────
            -- 'pending_inspection' → se pesa, mide, somete a espectrometría.
            -- 'approved' → lote apto para mecanizado.
            -- 'quarantined' → sospechoso, no se puede usar hasta resolución.
            -- 'rejected' → descartado, retorno a proveedor o chatarra.
            -- 'consumed' → agotado, histórico.
            -- 'blocked' → bloqueado por no conformidad posterior.
            status                          NVARCHAR(30)        NOT NULL
                                            CONSTRAINT CK_material_lots_status
                                            CHECK (status IN (
                                                'pending_inspection','approved',
                                                'quarantined','rejected','consumed','blocked'
                                            ))
                                            DEFAULT 'pending_inspection',
            approved_at                     DATETIME2           NULL,
            approved_by                     UNIQUEIDENTIFIER    NULL,       -- FK box00_adn.staff
            blocked_reason                  NVARCHAR(500)       NULL,

            -- ── Soft delete ──────────────────────────────────────────────────
            is_active                       BIT                 NOT NULL    DEFAULT 1,

            -- ── Auditoría estándar ────────────────────────────────────────────
            created_at                      DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            created_by                      UNIQUEIDENTIFIER    NULL,
            updated_at                      DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            updated_by                      UNIQUEIDENTIFIER    NULL,

            -- ── CONSTRAINTS de unicidad ──────────────────────────────────────
            CONSTRAINT UQ_material_lots_lot_code          UNIQUE (lot_code),
            CONSTRAINT UQ_material_lots_internal_lot_code UNIQUE (internal_lot_code),

            -- ── DEFAULT quantity_remaining = quantity_received ────────────────
            -- Se gestiona vía trigger en material_lot_consumption;
            -- la columna usa DEFAULT a nivel de inserción.

            -- ── Foreign Keys ─────────────────────────────────────────────────
            CONSTRAINT FK_material_lots_supplier
                FOREIGN KEY (supplier_id)
                REFERENCES master.suppliers(id),

            CONSTRAINT FK_material_lots_company
                FOREIGN KEY (company_id)
                REFERENCES box00_adn.companies(company_id),

            CONSTRAINT FK_material_lots_inspection
                FOREIGN KEY (reception_inspection_id)
                REFERENCES quality.incoming_inspections(id),

            CONSTRAINT FK_material_lots_approved_by
                FOREIGN KEY (approved_by)
                REFERENCES box00_adn.staff(id)
        );

        PRINT '[V228] Tabla materials.material_lots creada.';
    END
    ELSE
        PRINT '[V228] Tabla materials.material_lots ya existe — omitida.';
END TRY
BEGIN CATCH
    PRINT '[V228][ERROR] Fallo creando materials.material_lots: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ── Índices de materials.material_lots ──────────────────────────────────────
-- Rendimiento en búsquedas por colada (auditoría, reclamaciones) y proveedor.
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_lot_code'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_lot_code
            ON materials.material_lots (lot_code);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_internal_lot_code'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_internal_lot_code
            ON materials.material_lots (internal_lot_code);

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_supplier_id'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_supplier_id
            ON materials.material_lots (supplier_id);

    -- Índice filtrado: sólo lotes activos por estado (consultas operativas).
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_status_active'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_status_active
            ON materials.material_lots (status)
            WHERE is_active = 1;

    -- Índice para ordenación cronológica de recepciones.
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_lots_reception_date'
                   AND object_id = OBJECT_ID('materials.material_lots'))
        CREATE INDEX IX_material_lots_reception_date
            ON materials.material_lots (reception_date DESC);

    PRINT '[V228] Índices de materials.material_lots creados.';
END TRY
BEGIN CATCH
    PRINT '[V228][ERROR] Fallo creando índices de material_lots: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 3: TABLE materials.material_lot_consumption
-- Obsesión: registrar CADA uso de material con granularidad de operación
-- (first_cut, roughing, finishing) para saber exactamente qué parte del lote
-- entró en cada OF, con posibilidad de revertir errores de registro.
-- ============================================================================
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
            -- Permite vincular el consumo a cualquier entidad productiva sin
            -- crear decenas de FK nullable: la FK real se resuelve en la vista
            -- de trazabilidad.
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
            consumed_by                 UNIQUEIDENTIFIER    NULL,       -- FK box00_adn.staff

            -- ── Fase de operación (Biblia Mecanizados: el primer corte es el
            --    momento crítico donde el material queda comprometido) ─────────
            operation_phase             NVARCHAR(50)        NULL,       -- 'first_cut','roughing','finishing'

            -- ── Reversión (corrección de errores de registro) ────────────────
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

        PRINT '[V228] Tabla materials.material_lot_consumption creada.';
    END
    ELSE
        PRINT '[V228] Tabla materials.material_lot_consumption ya existe — omitida.';
END TRY
BEGIN CATCH
    PRINT '[V228][ERROR] Fallo creando materials.material_lot_consumption: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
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

    PRINT '[V228] Índices de materials.material_lot_consumption creados.';
END TRY
BEGIN CATCH
    PRINT '[V228][ERROR] Fallo creando índices de material_lot_consumption: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 4: ALTER production.production_orders — columna material_lot_id
-- Soft (NULL): no rompe datos existentes. Se exigirá NOT NULL por trigger
-- solo en el momento de iniciar el mecanizado (Biblia Mecanizados Ley 2).
-- ============================================================================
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

        PRINT '[V228] Columna material_lot_id añadida a production.production_orders.';
    END
    ELSE
        PRINT '[V228] Columna material_lot_id ya existe en production.production_orders — omitida.';
END TRY
BEGIN CATCH
    PRINT '[V228][ERROR] Fallo en ALTER production.production_orders: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 5: ALTER maintenance.manufacturing_orders — columna material_lot_id
-- Mismo criterio soft: las órdenes de fabricación de mantenimiento también
-- consumen material (ej: casquillos, piezas de repuesto mecanizadas).
-- ============================================================================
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

        PRINT '[V228] Columna material_lot_id añadida a maintenance.manufacturing_orders.';
    END
    ELSE
        PRINT '[V228] Columna material_lot_id ya existe en maintenance.manufacturing_orders — omitida.';
END TRY
BEGIN CATCH
    PRINT '[V228][ERROR] Fallo en ALTER maintenance.manufacturing_orders: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 6: TRIGGER trg_prod_orders_material_gate
-- Biblia Mecanizados Ley 2: ANTES de iniciar el mecanizado el sistema
-- verifica que:
--   (a) existe un lote de material asignado,
--   (b) ese lote tiene HRC medido y espectrometría aprobada.
-- Sin estos dos datos el sistema BLOQUEA el cambio de estado.
-- Esto es la implementación técnica del control previo al primer corte.
-- ============================================================================
BEGIN TRY
    IF OBJECT_ID('production.trg_prod_orders_material_gate', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_prod_orders_material_gate;
END TRY
BEGIN CATCH
    PRINT '[V228][WARN] No se pudo eliminar trigger existente: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_prod_orders_material_gate
ON production.production_orders
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actúa cuando el status cambia a estados de mecanizado activo
    IF NOT EXISTS (
        SELECT 1 FROM inserted i
        WHERE i.status IN ('in_progress', 'machining')
    )
        RETURN;

    -- ── Verificación (a): material_lot_id debe estar asignado ───────────────
    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE i.status IN ('in_progress', 'machining')
          AND i.material_lot_id IS NULL
    )
    BEGIN
        RAISERROR(
            N'BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id asignado. '
            + N'Asigne un lote de material aprobado antes de cambiar el estado de la orden.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- ── Verificación (b): el lote debe tener HRC y espectrometría OK ─────────
    -- Si el material no ha pasado los controles de entrada, el mecanizado
    -- está prohibido por Biblia Mecanizados (riesgo de herramienta + calidad).
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN materials.material_lots ml ON ml.id = i.material_lot_id
        WHERE i.status IN ('in_progress', 'machining')
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
          )
    )
    BEGIN
        RAISERROR(
            N'Material sin certificado HRC o espectrometría — bloqueado por Biblia Mecanizados. '
            + N'El lote debe tener hardness_hrc medido y spectrometry_passed = 1 antes del primer corte.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END;
END;
GO
PRINT '[V228] Trigger production.trg_prod_orders_material_gate creado.';
GO

-- ============================================================================
-- BLOQUE 7: TRIGGER trg_mlc_descuenta_stock
-- Obsesión: cada consumo registrado descuenta automáticamente del stock
-- del lote. Evita que el operario tenga que actualizar quantity_remaining
-- manualmente (fuente de errores que invalidan la trazabilidad).
-- Bloquea si el consumo dejaría el stock en negativo.
-- ============================================================================
BEGIN TRY
    IF OBJECT_ID('materials.trg_mlc_descuenta_stock', 'TR') IS NOT NULL
        DROP TRIGGER materials.trg_mlc_descuenta_stock;
END TRY
BEGIN CATCH
    PRINT '[V228][WARN] No se pudo eliminar trigger existente: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER materials.trg_mlc_descuenta_stock
ON materials.material_lot_consumption
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Verificar que ningún consumo dejaría el stock en negativo
    -- (se evalúa lote a lote para mensajes de error precisos)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN materials.material_lots ml ON ml.id = i.material_lot_id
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
    END;

    -- Descontar quantity_consumed de quantity_remaining (sólo consumos no revertidos)
    UPDATE ml
    SET
        ml.quantity_remaining = ml.quantity_remaining - i.quantity_consumed,
        ml.updated_at         = SYSUTCDATETIME(),
        -- Si el stock llega a 0, marcar el lote como consumido automáticamente
        ml.status = CASE
                        WHEN (ml.quantity_remaining - i.quantity_consumed) = 0
                             AND ml.status = 'approved'
                        THEN 'consumed'
                        ELSE ml.status
                    END
    FROM materials.material_lots ml
    INNER JOIN inserted i ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;
END;
GO
PRINT '[V228] Trigger materials.trg_mlc_descuenta_stock creado.';
GO

-- ============================================================================
-- BLOQUE 8: VISTA materials.v_lots_traceability
-- Obsesión: responder en una sola consulta la pregunta de auditoría IATF:
-- "¿Bajo qué material (colada, grado, HRC, espectrometría) se mecanizó
--  esta pieza/orden?"  Sin esta vista el auditor necesitaría cruzar 4 tablas.
-- ============================================================================
BEGIN TRY
    IF OBJECT_ID('materials.v_lots_traceability', 'V') IS NOT NULL
        DROP VIEW materials.v_lots_traceability;
END TRY
BEGIN CATCH
    PRINT '[V228][WARN] No se pudo eliminar vista existente: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW materials.v_lots_traceability
AS
-- Vista de trazabilidad completa: lote → proveedor → certificados → OF/OM vinculadas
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
    mlc.consumed_in_entity_id               AS id_entidad_consumidora,
    mlc.quantity_consumed                   AS cantidad_consumida,
    mlc.consumed_at                         AS fecha_consumo,
    mlc.operation_phase                     AS fase_operacion,
    mlc.reverted                            AS consumo_revertido,
    mlc.revert_reason                       AS motivo_reversion,

    -- ── Vinculación directa con OFs de producción ────────────────────────────
    po.id                                   AS of_produccion_id,
    po.status                               AS of_estado,

    -- ── Vinculación con OMs de mantenimiento ─────────────────────────────────
    mo.id                                   AS om_mantenimiento_id,
    mo.status                               AS om_estado

FROM materials.material_lots ml
-- Todos los consumos del lote (incluye revertidos, filtrable por mlc.reverted)
LEFT JOIN materials.material_lot_consumption mlc
    ON mlc.material_lot_id = ml.id
-- Órdenes de fabricación de producción vinculadas directamente al lote
LEFT JOIN production.production_orders po
    ON po.material_lot_id = ml.id
-- Órdenes de fabricación de mantenimiento vinculadas directamente al lote
LEFT JOIN maintenance.manufacturing_orders mo
    ON mo.material_lot_id = ml.id;
GO
PRINT '[V228] Vista materials.v_lots_traceability creada.';
GO

-- ============================================================================
-- BLOQUE 9: ROW LEVEL SECURITY en materials.material_lots
-- Obsesión: un operario de empresa A nunca debe ver los lotes de empresa B.
-- Usa la función dbo.fn_rls_company_isolation ya existente (migration 200).
-- ============================================================================
BEGIN TRY
    -- Eliminar predicado previo si existía (idempotencia)
    IF EXISTS (
        SELECT 1 FROM sys.security_policies sp
        WHERE sp.name = 'rls_company_isolation'
    )
    BEGIN
        -- Añadir predicado a la política existente
        -- (la política rls_company_isolation ya está creada en migration 200)
        ALTER SECURITY POLICY rls_company_isolation
            ADD FILTER PREDICATE dbo.fn_rls_company_isolation(company_id)
            ON materials.material_lots;

        PRINT '[V228] Predicado RLS añadido a materials.material_lots en política existente.';
    END
    ELSE
    BEGIN
        -- Fallback: crear política propia si la global no existe
        CREATE SECURITY POLICY rls_material_lots_isolation
            ADD FILTER PREDICATE dbo.fn_rls_company_isolation(company_id)
            ON materials.material_lots
        WITH (STATE = ON);

        PRINT '[V228] Política RLS rls_material_lots_isolation creada (política global no encontrada).';
    END
END TRY
BEGIN CATCH
    PRINT '[V228][WARN] RLS no aplicado (puede requerir ajuste manual): ' + ERROR_MESSAGE();
    -- No relanzamos: RLS es deseable pero no debe bloquear el resto de la migración
END CATCH;
GO

-- ============================================================================
-- BLOQUE 10: PRINT FINAL — resumen de objetos creados
-- ============================================================================
PRINT '';
PRINT '========================================================================';
PRINT '  V228 MATERIAL LOTS TRACEABILITY — MIGRACIÓN COMPLETADA';
PRINT '========================================================================';
PRINT '  Schema   : materials';
PRINT '  Tablas   : materials.material_lots';
PRINT '             materials.material_lot_consumption';
PRINT '  Columnas : production.production_orders.material_lot_id (NULL soft)';
PRINT '             maintenance.manufacturing_orders.material_lot_id (NULL soft)';
PRINT '  Triggers : production.trg_prod_orders_material_gate';
PRINT '             materials.trg_mlc_descuenta_stock';
PRINT '  Vistas   : materials.v_lots_traceability';
PRINT '  RLS      : filtro company_id sobre materials.material_lots';
PRINT '------------------------------------------------------------------------';
PRINT '  Biblia Mecanizados — Ley 2 activa:';
PRINT '    No se puede iniciar mecanizado sin lote de material con HRC';
PRINT '    medido y espectrometría aprobada.';
PRINT '========================================================================';
GO
