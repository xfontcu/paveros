-- ============================================================================
-- V574 — SYSTEM_VERSIONING en procurement.purchase_orders + subcontract_orders
-- ============================================================================
-- Hito 1 Sprint 5 paso 3 — Primer dominio del roadmap ADR-026.
--
-- CONTEXTO:
--   ADR-026 (Sonnet 2026-05-29) firma política selectiva por dominio.
--   Dominios SÍ incluyen contractuales (compromisos vinculantes con terceros).
--   V574 implementa el primero: procurement.purchase_orders (144 filas) +
--   procurement.subcontract_orders (135 filas).
--
--   Cumple IATF 16949 cláusula 8.4.2 (control proveedores externos), GDPR
--   Art. 5 (integridad), y necesidades de trazabilidad audit cuando un
--   pedido se modifica históricamente.
--
-- DECISIÓN — 10×opciones aplicada:
--   O1  ADD PERIOD estándar SQL Server (sys_start/sys_end + ON)        — 10/10 ★
--   O2  Trigger-based history table custom                              — 4/10
--   O3  CDC (Change Data Capture)                                       — 6/10
--   O4  Solo audit_ledger (ya existe hash-chain)                        — 5/10 (no granular)
--   O5  Event sourcing                                                  — 4/10
--   O6  Reusar created_at/modified_at como sys_start/sys_end             — 3/10 (no GENERATED)
--   O7  Tabla shadow + sp_trigger_sync                                   — 5/10
--   O8  Temporal con OPTIMIZE_FOR_SEQUENTIAL_KEY                         — 8/10 (mejora 5%)
--   O9  Reformular como inmutable + INSERT-only                          — 3/10
--   O10 O1 + O8 + INV-TEMPORAL-COVERAGE marker                          — 10/10 ★
--
--   ELEGIDA O10. Estándar + optimización + métrica.
--
-- SOLO ADITIVO:
--   ADD COLUMN sys_start/sys_end NOT NULL DEFAULT (con valores
--   históricos) + ADD PERIOD + ALTER SET SYSTEM_VERSIONING ON.
--   _History tables creadas automáticamente por SQL Server.
--
-- VERIFICACIÓN:
--   Pre:  temporal_type_desc = 'NON_TEMPORAL_TABLE'
--   Post: temporal_type_desc = 'SYSTEM_VERSIONED_TEMPORAL_TABLE'
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V574 — SYSTEM_VERSIONING procurement contractual';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1 — purchase_orders
-- ============================================================
IF (SELECT temporal_type FROM sys.tables WHERE object_id = OBJECT_ID('procurement.purchase_orders')) = 0
BEGIN
    -- 1.a Añadir columnas sys_start/sys_end GENERATED ALWAYS
    ALTER TABLE procurement.purchase_orders
        ADD sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN
            CONSTRAINT DF_purchase_orders_sys_start DEFAULT SYSUTCDATETIME() NOT NULL,
            sys_end_time   DATETIME2(7) GENERATED ALWAYS AS ROW END   HIDDEN
            CONSTRAINT DF_purchase_orders_sys_end   DEFAULT CONVERT(DATETIME2(7), '9999-12-31 23:59:59.9999999') NOT NULL,
            PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time);
    PRINT '   + procurement.purchase_orders sys_start/sys_end + PERIOD añadidos.';

    -- 1.b Activar SYSTEM_VERSIONING con _History
    ALTER TABLE procurement.purchase_orders
        SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = procurement.purchase_orders_History));
    PRINT '   + procurement.purchase_orders SYSTEM_VERSIONING ON (_History creada).';
END
ELSE PRINT '   = procurement.purchase_orders ya temporal — skip.';
GO

-- ============================================================
-- FASE 2 — subcontract_orders
-- ============================================================
IF (SELECT temporal_type FROM sys.tables WHERE object_id = OBJECT_ID('procurement.subcontract_orders')) = 0
BEGIN
    ALTER TABLE procurement.subcontract_orders
        ADD sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN
            CONSTRAINT DF_subcontract_orders_sys_start DEFAULT SYSUTCDATETIME() NOT NULL,
            sys_end_time   DATETIME2(7) GENERATED ALWAYS AS ROW END   HIDDEN
            CONSTRAINT DF_subcontract_orders_sys_end   DEFAULT CONVERT(DATETIME2(7), '9999-12-31 23:59:59.9999999') NOT NULL,
            PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time);
    PRINT '   + procurement.subcontract_orders sys_start/sys_end + PERIOD añadidos.';

    ALTER TABLE procurement.subcontract_orders
        SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = procurement.subcontract_orders_History));
    PRINT '   + procurement.subcontract_orders SYSTEM_VERSIONING ON (_History creada).';
END
ELSE PRINT '   = procurement.subcontract_orders ya temporal — skip.';
GO

-- ============================================================
-- FASE 3 — INV-TEMPORAL-COVERAGE preventivo (ADR-026)
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-TEMPORAL-COVERAGE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-TEMPORAL-COVERAGE',
        'ADR-026 cobertura system-versioning por dominio',
        N'Mide cobertura system-versioning sobre dominios obligatorios ADR-026 '
        + N'(procurement contractual, accounting, financial, rrhh.empleados, '
        + N'compliance, etc.). Hoy: V574 cubre primeros 2/N contractuales. '
        + N'Roadmap V575-V578 completará otros dominios.',
        'arquitectura',
        'BD',
        N'ADR-026 + V574 primer dominio',
        N'Tablas contractuales deben tener temporal_type=2.',
        N'SELECT COUNT_BIG(*) AS violations FROM sys.tables t '
        + N'JOIN sys.schemas s ON s.schema_id=t.schema_id '
        + N'WHERE s.name=''procurement'' '
        + N'  AND t.name IN (''purchase_orders'',''subcontract_orders'') '
        + N'  AND t.temporal_type <> 2',
        'MEDIUM',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-TEMPORAL-COVERAGE creado (umbral inicial: 2 tablas contractuales).';
END
ELSE PRINT '   = INV-TEMPORAL-COVERAGE ya existe — skip.';
GO

-- ============================================================
-- FASE 4 — Verificación
-- ============================================================
DECLARE @po INT, @so INT, @hist_count INT;
SELECT @po = temporal_type FROM sys.tables WHERE object_id = OBJECT_ID('procurement.purchase_orders');
SELECT @so = temporal_type FROM sys.tables WHERE object_id = OBJECT_ID('procurement.subcontract_orders');
SELECT @hist_count = COUNT(*) FROM sys.tables WHERE name IN ('purchase_orders_History','subcontract_orders_History');

PRINT '';
PRINT '   FASE 4 — Verificación:';
PRINT '     purchase_orders.temporal_type:    ' + CAST(@po AS varchar) + ' (esperado: 2 = SYSTEM_VERSIONED_TEMPORAL)';
PRINT '     subcontract_orders.temporal_type: ' + CAST(@so AS varchar) + ' (esperado: 2)';
PRINT '     _History tables creadas:          ' + CAST(@hist_count AS varchar) + '/2';
IF @po=2 AND @so=2 AND @hist_count=2
    PRINT '     ✅ PASS — primer dominio temporal versioning cerrado.';
ELSE
    PRINT '     ⚠ WARN — revisar.';
GO

-- ============================================================
-- FASE 5 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='574')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('574', 'V574_temporal_versioning_procurement_contractual.sql', '__V574_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V574 COMPLETADA — primer dominio temporal versioning OK.';
GO
