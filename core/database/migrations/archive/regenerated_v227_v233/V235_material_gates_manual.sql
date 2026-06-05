-- ============================================================================
-- MIGRATION V235: Triggers de gate de material — versión manual (sin sp_executesql)
-- Date: 2026-05-09
-- Purpose: Crear los 2 triggers de gate de Biblia Mecanizados Ley 2 que V228
--          no pudo crear porque las columnas material_lot_id no existían.
--          Ahora que se ejecutó el pre-requisito (DISABLE+ALTER+ENABLE), las
--          columnas existen y los triggers se crean directamente.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V235: GATES DE MATERIAL (Biblia Mecanizados Ley 2)';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: trg_prod_orders_material_gate (production.production_orders)
-- ============================================================================

IF OBJECT_ID('production.trg_prod_orders_material_gate', 'TR') IS NOT NULL
    DROP TRIGGER production.trg_prod_orders_material_gate;
GO

CREATE TRIGGER production.trg_prod_orders_material_gate
ON production.production_orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo procesar filas que pasan a in_progress (transición o INSERT directo)
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
        RETURN;

    -- Verificación (a): material_lot_id debe estar asignado
    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND i.material_lot_id IS NULL
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
    BEGIN
        DECLARE @msg_lot NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id asignado en production.production_orders. Asigne un lote de material aprobado antes de cambiar status a en_produccion.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_lot, 16, 1);
        RETURN;
    END

    -- Verificación (b): HRC, espectrometría Y status='approved' en el lote
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN materials.material_lots ml ON ml.id = i.material_lot_id
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
              OR ml.status <> 'approved'
          )
    )
    BEGIN
        DECLARE @msg_cert NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: el lote de material no cumple los requisitos de entrada. El lote debe tener hardness_hrc medido, spectrometry_passed=1 y status=approved antes del primer corte.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_cert, 16, 1);
        RETURN;
    END

    -- Auditoría del gate aprobado
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        'production.production_orders',
        i.id,
        'MACHINING_GATE_PASSED',
        CONCAT(N'{"material_lot_id":"', CAST(i.material_lot_id AS NVARCHAR(36)), N'"}'),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
        SYSUTCDATETIME(),
        i.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted i
    LEFT JOIN deleted d ON d.id = i.id
    WHERE i.status IN ('en_produccion','active')
      AND i.material_lot_id IS NOT NULL
      AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'));
END;
GO

PRINT '  [OK] Trigger production.trg_prod_orders_material_gate creado.';
GO

-- ============================================================================
-- BLOQUE 2: trg_mfg_orders_material_gate (maintenance.manufacturing_orders)
-- ============================================================================

IF OBJECT_ID('maintenance.trg_mfg_orders_material_gate', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.trg_mfg_orders_material_gate;
GO

CREATE TRIGGER maintenance.trg_mfg_orders_material_gate
ON maintenance.manufacturing_orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
        RETURN;

    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND i.material_lot_id IS NULL
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
    )
    BEGIN
        DECLARE @msg_lot_mo NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id asignado en maintenance.manufacturing_orders.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_lot_mo, 16, 1);
        RETURN;
    END

    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN materials.material_lots ml ON ml.id = i.material_lot_id
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('en_produccion','active')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'))
          AND (ml.hardness_hrc IS NULL
               OR ml.spectrometry_passed IS NULL
               OR ml.spectrometry_passed <> 1
               OR ml.status <> 'approved')
    )
    BEGIN
        DECLARE @msg_cert_mo NVARCHAR(1000) = N'BIBLIA MECANIZADOS Ley 2: el lote no cumple requisitos en maintenance.manufacturing_orders. Necesita HRC, spectrometry_passed=1 y status=approved.';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_cert_mo, 16, 1);
        RETURN;
    END

    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        'maintenance.manufacturing_orders',
        i.id,
        'MACHINING_GATE_PASSED',
        CONCAT(N'{"material_lot_id":"', CAST(i.material_lot_id AS NVARCHAR(36)), N'"}'),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
        SYSUTCDATETIME(),
        i.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted i
    LEFT JOIN deleted d ON d.id = i.id
    WHERE i.status IN ('en_produccion','active')
      AND i.material_lot_id IS NOT NULL
      AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN ('en_produccion','active'));
END;
GO

PRINT '  [OK] Trigger maintenance.trg_mfg_orders_material_gate creado.';
GO

PRINT '============================================================================';
PRINT 'V235 COMPLETADA — Gates de Biblia Mecanizados Ley 2 ACTIVOS';
PRINT '============================================================================';
GO
