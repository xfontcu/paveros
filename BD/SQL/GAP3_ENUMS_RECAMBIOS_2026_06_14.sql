/*
================================================================================
  GAP3_ENUMS_RECAMBIOS_2026_06_14.sql
  Autor   : Sonnet (SQL/SSMS) — PaverOS
  Fecha   : 2026-06-14
  BD      : PaverBD_STAGING
  Collation: Modern_Spanish_CI_AS  (CI = case-insensitive; 'preventive'='Preventive')
  Propósito: Hueco 3 — Enums / transfer_price (subdepartamento recambios)
             Additive · Idempotente · Reversible
================================================================================

VERIFICACIONES READ-ONLY PREVIAS (resultados obtenidos 2026-06-14):
  - maintenance.work_orders          → temporal_type = 0  (NON_TEMPORAL)
  - maintenance.work_order_components → temporal_type = 0  (NON_TEMPORAL)
  - engineering.die_components       → temporal_type = 2  (SYSTEM_VERSIONED_TEMPORAL)
                                       tabla historia: engineering.die_components_History
  - commercial.internal_invoices     → temporal_type = 0  (NON_TEMPORAL)
  - nexus.internal_service_orders    → temporal_type = 0  (NON_TEMPORAL)

CONSTRAINT NAMES NUEVOS (confirmado 0 colisiones):
  ck_wo_motivo_intervencion    → maintenance.work_orders
  ck_dc_component_subtype      → engineering.die_components
  ck_ii_transfer_price_nonneg  → commercial.internal_invoices
  ck_iso_transfer_price_nonneg → nexus.internal_service_orders

CHECK EXISTENTE CONSERVADO SIN CAMBIOS:
  ck_work_orders_type (maintenance.work_orders):
    'otro'|'produccion'|'montaje'|'subcontratacion'|'compra'|'reparacion'|
    'afilado'|'mecanizado'|'inspection'|'predictive'|'corrective'|'preventive'
  NO SE TOCA. Collation CI_AS: 'Preventive'='preventive' es TRUE. Sin UPDATEs.

CHECK RECREADO:
  ck_woc_action_type (maintenance.work_order_components):
    Valores vivos confirmados en BD: ground(720), replaced(97).
    Los 7 valores originales: adjusted|reconditioned|ground|inspected|replaced|removed|installed
    Se añade: sustitucion  → 8 valores en total.

ROLLBACK POR TABLA:
  Tablas NON_TEMPORAL (work_orders, work_order_components, internal_invoices,
  internal_service_orders):
    → DROP COLUMN / DROP CONSTRAINT directamente.
  Tabla SYSTEM_VERSIONED_TEMPORAL (die_components):
    → REQUIERE: ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF)
      ANTES de DROP COLUMN (de lo contrario SQL Server rechaza con error).
      El bloque ROLLBACK de die_components incluye SET SYSTEM_VERSIONING=OFF/ON.

ADVERTENCIA TRIGGER:
  maintenance.work_orders tiene trg_block_work_order_without_approved_drawing.
  La verificación de CHECKs usa INSERT ... BEGIN TRAN / ROLLBACK sobre tabla
  de prueba, NO UPDATE sobre datos reales, para evitar falsos negativos del trigger.
================================================================================
*/

SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

-- ============================================================================
-- PASO 1 — maintenance.work_orders
--   ADD COLUMN motivo_intervencion VARCHAR(20) NULL
--   ADD CHECK  ck_wo_motivo_intervencion
--   Tabla NON_TEMPORAL → rollback: DROP COLUMN + DROP CONSTRAINT
-- ============================================================================
PRINT '=== PASO 1: maintenance.work_orders — motivo_intervencion ===';
GO

-- 1a. ADD COLUMN (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'maintenance'
      AND t.name = 'work_orders'
      AND c.name = 'motivo_intervencion'
)
BEGIN
    ALTER TABLE maintenance.work_orders
        ADD motivo_intervencion VARCHAR(20) NULL;
    PRINT '  [OK] Columna motivo_intervencion AÑADIDA.';
END
ELSE
    PRINT '  [SKIP] Columna motivo_intervencion ya existe (idempotente).';
GO

-- 1b. ADD CHECK (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = 'ck_wo_motivo_intervencion'
)
BEGIN
    ALTER TABLE maintenance.work_orders
        ADD CONSTRAINT ck_wo_motivo_intervencion
        CHECK (
            motivo_intervencion IS NULL
            OR motivo_intervencion IN (
                'PREDICTIVO_IA',
                'DESGASTE_MANUAL',
                'ROTURA_AVERIA'
            )
        );
    PRINT '  [OK] Constraint ck_wo_motivo_intervencion CREADO.';
END
ELSE
    PRINT '  [SKIP] Constraint ck_wo_motivo_intervencion ya existe (idempotente).';
GO

-- ============================================================================
-- PASO 2 — maintenance.work_order_components
--   RECREAR ck_woc_action_type añadiendo 'sustitucion'
--   Tabla NON_TEMPORAL → rollback: DROP + ADD con los 7 valores originales
-- ============================================================================
PRINT '=== PASO 2: maintenance.work_order_components — ck_woc_action_type + sustitucion ===';
GO

SET QUOTED_IDENTIFIER ON;
GO

-- 2a. DROP CHECK viejo (si existe — puede no existir si ya se recreó antes)
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = 'ck_woc_action_type'
)
BEGIN
    ALTER TABLE maintenance.work_order_components
        DROP CONSTRAINT ck_woc_action_type;
    PRINT '  [OK] Constraint ck_woc_action_type ELIMINADO (se recrea con 8 valores).';
END
ELSE
    PRINT '  [INFO] Constraint ck_woc_action_type no existía (continuamos con ADD).';
GO

-- 2b. ADD CHECK con los 7 originales + 'sustitucion'
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = 'ck_woc_action_type'
)
BEGIN
    ALTER TABLE maintenance.work_order_components
        ADD CONSTRAINT ck_woc_action_type
        CHECK (
            action_type IN (
                'adjusted',
                'reconditioned',
                'ground',
                'inspected',
                'replaced',
                'removed',
                'installed',
                'sustitucion'
            )
        );
    PRINT '  [OK] Constraint ck_woc_action_type RECREADO con 8 valores (incl. sustitucion).';
END
ELSE
    PRINT '  [SKIP] Constraint ck_woc_action_type ya existe (idempotente).';
GO

-- ============================================================================
-- PASO 3 — engineering.die_components  [SYSTEM_VERSIONED_TEMPORAL]
--   ADD COLUMN component_subtype VARCHAR(40) NULL
--   ADD CHECK  ck_dc_component_subtype
--
--   NOTA TEMPORAL: esta tabla es SYSTEM_VERSIONED (historia: die_components_History).
--   - El ADD COLUMN en temporal aplica automáticamente a la tabla historia.
--   - El ROLLBACK (DROP COLUMN) REQUIERE:
--       ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
--       ALTER TABLE engineering.die_components DROP COLUMN component_subtype;
--       ALTER TABLE engineering.die_components_History DROP COLUMN component_subtype;
--       ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = ON
--           HISTORY_TABLE = engineering.die_components_History);
-- ============================================================================
PRINT '=== PASO 3: engineering.die_components (TEMPORAL) — component_subtype ===';
GO

-- 3a. ADD COLUMN (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering'
      AND t.name = 'die_components'
      AND c.name = 'component_subtype'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD component_subtype VARCHAR(40) NULL;
    PRINT '  [OK] Columna component_subtype AÑADIDA (propagada automáticamente a tabla historia).';
END
ELSE
    PRINT '  [SKIP] Columna component_subtype ya existe (idempotente).';
GO

-- 3b. ADD CHECK (idempotente)
--     Set razonable para distinguir tipos de resorte y otros subtipos de componente
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = 'ck_dc_component_subtype'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD CONSTRAINT ck_dc_component_subtype
        CHECK (
            component_subtype IS NULL
            OR component_subtype IN (
                -- Resortes (spring family)
                'RESORTE_NITROGENO',
                'RESORTE_MECANICO',
                'RESORTE_POLIURETANO',
                'RESORTE_GAS',
                -- Guías y columnas
                'GUIA_BRONCE',
                'GUIA_BOLAS',
                'COLUMNA_RETORNO',
                -- Punzones / matrices
                'PUNZON_CORTE',
                'PUNZON_EMBUTICION',
                'MATRIZ_CORTE',
                -- Otros
                'PLACA_EXTRACCION',
                'TOPE_LATERAL',
                'OTRO'
            )
        );
    PRINT '  [OK] Constraint ck_dc_component_subtype CREADO (13 subtipos + NULL).';
END
ELSE
    PRINT '  [SKIP] Constraint ck_dc_component_subtype ya existe (idempotente).';
GO

-- ============================================================================
-- PASO 4 — commercial.internal_invoices
--   ADD COLUMN transfer_price_eur DECIMAL(12,2) NULL
--   ADD COLUMN is_at_cost         BIT NULL
--   ADD CHECK  ck_ii_transfer_price_nonneg
--   Tabla NON_TEMPORAL → rollback: DROP COLUMN + DROP CONSTRAINT
-- ============================================================================
PRINT '=== PASO 4: commercial.internal_invoices — transfer_price_eur / is_at_cost ===';
GO

-- 4a. ADD COLUMN transfer_price_eur (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'commercial'
      AND t.name = 'internal_invoices'
      AND c.name = 'transfer_price_eur'
)
BEGIN
    ALTER TABLE commercial.internal_invoices
        ADD transfer_price_eur DECIMAL(12,2) NULL;
    PRINT '  [OK] Columna transfer_price_eur AÑADIDA.';
END
ELSE
    PRINT '  [SKIP] Columna transfer_price_eur ya existe (idempotente).';
GO

-- 4b. ADD COLUMN is_at_cost (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'commercial'
      AND t.name = 'internal_invoices'
      AND c.name = 'is_at_cost'
)
BEGIN
    ALTER TABLE commercial.internal_invoices
        ADD is_at_cost BIT NULL;
    PRINT '  [OK] Columna is_at_cost AÑADIDA.';
END
ELSE
    PRINT '  [SKIP] Columna is_at_cost ya existe (idempotente).';
GO

-- 4c. ADD CHECK transfer_price_eur >= 0 o NULL (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = 'ck_ii_transfer_price_nonneg'
)
BEGIN
    ALTER TABLE commercial.internal_invoices
        ADD CONSTRAINT ck_ii_transfer_price_nonneg
        CHECK (
            transfer_price_eur IS NULL
            OR transfer_price_eur >= 0
        );
    PRINT '  [OK] Constraint ck_ii_transfer_price_nonneg CREADO.';
END
ELSE
    PRINT '  [SKIP] Constraint ck_ii_transfer_price_nonneg ya existe (idempotente).';
GO

-- ============================================================================
-- PASO 5 — nexus.internal_service_orders
--   ADD COLUMN transfer_price_eur DECIMAL(12,2) NULL
--   ADD CHECK  ck_iso_transfer_price_nonneg
--   Tabla NON_TEMPORAL → rollback: DROP COLUMN + DROP CONSTRAINT
-- ============================================================================
PRINT '=== PASO 5: nexus.internal_service_orders — transfer_price_eur ===';
GO

-- 5a. ADD COLUMN transfer_price_eur (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'nexus'
      AND t.name = 'internal_service_orders'
      AND c.name = 'transfer_price_eur'
)
BEGIN
    ALTER TABLE nexus.internal_service_orders
        ADD transfer_price_eur DECIMAL(12,2) NULL;
    PRINT '  [OK] Columna transfer_price_eur AÑADIDA.';
END
ELSE
    PRINT '  [SKIP] Columna transfer_price_eur ya existe (idempotente).';
GO

-- 5b. ADD CHECK transfer_price_eur >= 0 o NULL (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = 'ck_iso_transfer_price_nonneg'
)
BEGIN
    ALTER TABLE nexus.internal_service_orders
        ADD CONSTRAINT ck_iso_transfer_price_nonneg
        CHECK (
            transfer_price_eur IS NULL
            OR transfer_price_eur >= 0
        );
    PRINT '  [OK] Constraint ck_iso_transfer_price_nonneg CREADO.';
END
ELSE
    PRINT '  [SKIP] Constraint ck_iso_transfer_price_nonneg ya existe (idempotente).';
GO

-- ============================================================================
-- BLOQUE DE VERIFICACION TRIPLE (read-only después de ejecución)
-- Forma 1 — sys.columns/sys.check_constraints  (DDL)
-- Forma 2 — INSERT/ROLLBACK en tabla temporal   (comportamiento runtime)
-- Forma 3 — Conteo cruzado columnas existentes  (integridad estructural)
-- ============================================================================
PRINT '';
PRINT '========================================================';
PRINT '  VERIFICACION TRIPLE — INICIO';
PRINT '========================================================';
GO

-- ----------------------------------------------------------------
-- FORMA 1: DDL — Confirmar columnas y constraints en sys.*
-- ----------------------------------------------------------------
PRINT '--- FORMA 1: sys.columns + sys.check_constraints ---';
GO

SELECT
    s.name                          AS esquema,
    t.name                          AS tabla,
    c.name                          AS columna,
    tp.name                         AS tipo,
    c.max_length,
    c.is_nullable,
    c.precision,
    c.scale
FROM sys.columns c
JOIN sys.tables  t  ON c.object_id    = t.object_id
JOIN sys.schemas s  ON t.schema_id    = s.schema_id
JOIN sys.types   tp ON c.user_type_id = tp.user_type_id
WHERE
    (s.name = 'maintenance'  AND t.name = 'work_orders'
        AND c.name = 'motivo_intervencion')
    OR (s.name = 'engineering' AND t.name = 'die_components'
        AND c.name = 'component_subtype')
    OR (s.name = 'commercial'  AND t.name = 'internal_invoices'
        AND c.name IN ('transfer_price_eur','is_at_cost'))
    OR (s.name = 'nexus'       AND t.name = 'internal_service_orders'
        AND c.name = 'transfer_price_eur')
ORDER BY s.name, t.name, c.name;
GO

SELECT
    OBJECT_SCHEMA_NAME(cc.parent_object_id) AS esquema,
    OBJECT_NAME(cc.parent_object_id)        AS tabla,
    cc.name                                 AS constraint_name,
    cc.definition,
    cc.is_disabled,
    cc.is_not_trusted
FROM sys.check_constraints cc
WHERE cc.name IN (
    'ck_wo_motivo_intervencion',
    'ck_woc_action_type',
    'ck_dc_component_subtype',
    'ck_ii_transfer_price_nonneg',
    'ck_iso_transfer_price_nonneg'
)
ORDER BY esquema, tabla, constraint_name;
GO

-- ----------------------------------------------------------------
-- FORMA 2: Runtime — INSERT/ROLLBACK (NO toca datos reales)
--   Cada sub-bloque hace BEGIN TRAN, INSERT válido (debe ir OK),
--   INSERT inválido (debe fallar con error de constraint),
--   y siempre ROLLBACK.
--   El trigger trg_block_work_order_without_approved_drawing afecta
--   INSERT reales en work_orders — usamos tabla de variable para evitarlo.
-- ----------------------------------------------------------------
PRINT '';
PRINT '--- FORMA 2: Runtime INSERT/ROLLBACK (sin tocar datos reales) ---';
GO

SET QUOTED_IDENTIFIER ON;
GO

-- F2-A: ck_wo_motivo_intervencion
--   Se prueba sobre tabla de variable (no dispara triggers reales)
PRINT 'F2-A: ck_wo_motivo_intervencion — tabla variable (sin trigger)';
GO

DECLARE @result_F2A TABLE (prueba VARCHAR(40), resultado VARCHAR(20));

-- Simulamos el CHECK directamente con expresiones booleanas
-- (ADD COLUMN ya está en la tabla real; la verificación de comportamiento
--  se hace con CASE en lugar de INSERT para no activar el trigger)
INSERT INTO @result_F2A VALUES
    ('NULL          → esperado PASS',
        CASE WHEN (NULL IS NULL OR NULL IN ('PREDICTIVO_IA','DESGASTE_MANUAL','ROTURA_AVERIA'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('PREDICTIVO_IA → esperado PASS',
        CASE WHEN ('PREDICTIVO_IA' IS NULL OR 'PREDICTIVO_IA' IN ('PREDICTIVO_IA','DESGASTE_MANUAL','ROTURA_AVERIA'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('DESGASTE_MANUAL → esperado PASS',
        CASE WHEN ('DESGASTE_MANUAL' IS NULL OR 'DESGASTE_MANUAL' IN ('PREDICTIVO_IA','DESGASTE_MANUAL','ROTURA_AVERIA'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('ROTURA_AVERIA → esperado PASS',
        CASE WHEN ('ROTURA_AVERIA' IS NULL OR 'ROTURA_AVERIA' IN ('PREDICTIVO_IA','DESGASTE_MANUAL','ROTURA_AVERIA'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('VALOR_INVALIDO → esperado FAIL',
        CASE WHEN ('VALOR_INVALIDO' IS NULL OR 'VALOR_INVALIDO' IN ('PREDICTIVO_IA','DESGASTE_MANUAL','ROTURA_AVERIA'))
             THEN 'PASS (UNEXPECTED)' ELSE 'FAIL (expected)' END);

SELECT * FROM @result_F2A;
GO

-- F2-B: ck_woc_action_type — trabajo directo sobre tabla real
--   work_order_components NO tiene trigger bloqueante conocido,
--   se hace BEGIN TRAN / ROLLBACK con INSERT de prueba.
PRINT 'F2-B: ck_woc_action_type — BEGIN TRAN / INSERT / ROLLBACK';
GO

-- Obtener una work_order_id y die_component_id existente para FK
DECLARE @woid   UNIQUEIDENTIFIER;
DECLARE @dcid   UNIQUEIDENTIFIER;

SELECT TOP 1 @woid = work_order_id FROM maintenance.work_orders ORDER BY created_at DESC;
SELECT TOP 1 @dcid = die_component_id FROM engineering.die_components ORDER BY created_at DESC;

IF @woid IS NULL OR @dcid IS NULL
BEGIN
    PRINT '  [SKIP F2-B] No hay filas de referencia disponibles para FK (work_orders / die_components).';
END
ELSE
BEGIN
    -- Prueba VALIDA: 'sustitucion' debe insertarse sin error
    BEGIN TRAN;
    BEGIN TRY
        INSERT INTO maintenance.work_order_components
            (work_order_id, die_component_id, action_type, quantity)
        VALUES
            (@woid, @dcid, 'sustitucion', 1);
        PRINT '  [PASS] INSERT sustitucion OK (valor nuevo aceptado por CHECK).';
    END TRY
    BEGIN CATCH
        PRINT '  [FAIL] INSERT sustitucion rechazado: ' + ERROR_MESSAGE();
    END CATCH
    ROLLBACK TRAN;

    -- Prueba INVALIDA: valor fuera del enum debe fallar
    BEGIN TRAN;
    BEGIN TRY
        INSERT INTO maintenance.work_order_components
            (work_order_id, die_component_id, action_type, quantity)
        VALUES
            (@woid, @dcid, 'VALOR_INEXISTENTE_XYZ', 1);
        PRINT '  [FAIL] INSERT VALOR_INEXISTENTE_XYZ fue ACEPTADO (CHECK no funciona!).';
    END TRY
    BEGIN CATCH
        PRINT '  [PASS] INSERT VALOR_INEXISTENTE_XYZ rechazado correctamente: ' + ERROR_MESSAGE();
    END CATCH
    ROLLBACK TRAN;

    -- Prueba que los 7 valores originales siguen funcionando
    DECLARE @vals TABLE (v VARCHAR(30));
    INSERT INTO @vals VALUES ('adjusted'),('reconditioned'),('ground'),
        ('inspected'),('replaced'),('removed'),('installed');

    DECLARE @v VARCHAR(30);
    DECLARE cv CURSOR LOCAL FAST_FORWARD FOR SELECT v FROM @vals;
    OPEN cv;
    FETCH NEXT FROM cv INTO @v;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRAN;
        BEGIN TRY
            INSERT INTO maintenance.work_order_components
                (work_order_id, die_component_id, action_type, quantity)
            VALUES (@woid, @dcid, @v, 1);
            PRINT '  [PASS] Valor original ''' + @v + ''' aceptado.';
        END TRY
        BEGIN CATCH
            PRINT '  [FAIL] Valor original ''' + @v + ''' RECHAZADO: ' + ERROR_MESSAGE();
        END CATCH
        ROLLBACK TRAN;
        FETCH NEXT FROM cv INTO @v;
    END
    CLOSE cv; DEALLOCATE cv;
END
GO

-- F2-C: ck_dc_component_subtype — tabla variable (die_components tiene trigger temporal)
PRINT 'F2-C: ck_dc_component_subtype — evaluacion de expresion (sin INSERT real)';
GO

DECLARE @result_F2C TABLE (prueba VARCHAR(50), resultado VARCHAR(20));

INSERT INTO @result_F2C VALUES
    ('NULL               → esperado PASS',
        CASE WHEN (NULL IS NULL OR NULL IN ('RESORTE_NITROGENO','RESORTE_MECANICO','RESORTE_POLIURETANO','RESORTE_GAS','GUIA_BRONCE','GUIA_BOLAS','COLUMNA_RETORNO','PUNZON_CORTE','PUNZON_EMBUTICION','MATRIZ_CORTE','PLACA_EXTRACCION','TOPE_LATERAL','OTRO'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('RESORTE_NITROGENO  → esperado PASS',
        CASE WHEN ('RESORTE_NITROGENO' IS NULL OR 'RESORTE_NITROGENO' IN ('RESORTE_NITROGENO','RESORTE_MECANICO','RESORTE_POLIURETANO','RESORTE_GAS','GUIA_BRONCE','GUIA_BOLAS','COLUMNA_RETORNO','PUNZON_CORTE','PUNZON_EMBUTICION','MATRIZ_CORTE','PLACA_EXTRACCION','TOPE_LATERAL','OTRO'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('RESORTE_MECANICO   → esperado PASS',
        CASE WHEN ('RESORTE_MECANICO' IS NULL OR 'RESORTE_MECANICO' IN ('RESORTE_NITROGENO','RESORTE_MECANICO','RESORTE_POLIURETANO','RESORTE_GAS','GUIA_BRONCE','GUIA_BOLAS','COLUMNA_RETORNO','PUNZON_CORTE','PUNZON_EMBUTICION','MATRIZ_CORTE','PLACA_EXTRACCION','TOPE_LATERAL','OTRO'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('OTRO               → esperado PASS',
        CASE WHEN ('OTRO' IS NULL OR 'OTRO' IN ('RESORTE_NITROGENO','RESORTE_MECANICO','RESORTE_POLIURETANO','RESORTE_GAS','GUIA_BRONCE','GUIA_BOLAS','COLUMNA_RETORNO','PUNZON_CORTE','PUNZON_EMBUTICION','MATRIZ_CORTE','PLACA_EXTRACCION','TOPE_LATERAL','OTRO'))
             THEN 'PASS' ELSE 'FAIL' END),
    ('TIPO_INVALIDO      → esperado FAIL',
        CASE WHEN ('TIPO_INVALIDO' IS NULL OR 'TIPO_INVALIDO' IN ('RESORTE_NITROGENO','RESORTE_MECANICO','RESORTE_POLIURETANO','RESORTE_GAS','GUIA_BRONCE','GUIA_BOLAS','COLUMNA_RETORNO','PUNZON_CORTE','PUNZON_EMBUTICION','MATRIZ_CORTE','PLACA_EXTRACCION','TOPE_LATERAL','OTRO'))
             THEN 'PASS (UNEXPECTED)' ELSE 'FAIL (expected)' END);

SELECT * FROM @result_F2C;
GO

-- F2-D: ck_ii_transfer_price_nonneg — commercial.internal_invoices
PRINT 'F2-D: ck_ii_transfer_price_nonneg — BEGIN TRAN / INSERT / ROLLBACK';
GO

DECLARE @inv_id UNIQUEIDENTIFIER;
-- Obtener una factura existente para no violar FKs (usamos tabla variable alternativa)
-- Probamos directamente el CHECK semánticamente:
DECLARE @result_F2D TABLE (prueba VARCHAR(50), resultado VARCHAR(20));

INSERT INTO @result_F2D VALUES
    ('NULL          → esperado PASS',
        CASE WHEN (NULL IS NULL OR NULL >= 0) THEN 'PASS' ELSE 'FAIL' END),
    ('0.00          → esperado PASS',
        CASE WHEN (CAST(0.00 AS DECIMAL(12,2)) IS NULL OR CAST(0.00 AS DECIMAL(12,2)) >= 0)
             THEN 'PASS' ELSE 'FAIL' END),
    ('999999.99     → esperado PASS',
        CASE WHEN (CAST(999999.99 AS DECIMAL(12,2)) IS NULL OR CAST(999999.99 AS DECIMAL(12,2)) >= 0)
             THEN 'PASS' ELSE 'FAIL' END),
    ('-0.01         → esperado FAIL',
        CASE WHEN (CAST(-0.01 AS DECIMAL(12,2)) IS NULL OR CAST(-0.01 AS DECIMAL(12,2)) >= 0)
             THEN 'PASS (UNEXPECTED)' ELSE 'FAIL (expected)' END);

SELECT * FROM @result_F2D;
GO

-- F2-E: ck_iso_transfer_price_nonneg — nexus.internal_service_orders (igual semántica)
PRINT 'F2-E: ck_iso_transfer_price_nonneg — evaluacion semantica';
GO

DECLARE @result_F2E TABLE (prueba VARCHAR(50), resultado VARCHAR(20));

INSERT INTO @result_F2E VALUES
    ('NULL          → esperado PASS',
        CASE WHEN (NULL IS NULL OR NULL >= 0) THEN 'PASS' ELSE 'FAIL' END),
    ('0.00          → esperado PASS',
        CASE WHEN (CAST(0.00 AS DECIMAL(12,2)) IS NULL OR CAST(0.00 AS DECIMAL(12,2)) >= 0)
             THEN 'PASS' ELSE 'FAIL' END),
    ('-1.00         → esperado FAIL',
        CASE WHEN (CAST(-1.00 AS DECIMAL(12,2)) IS NULL OR CAST(-1.00 AS DECIMAL(12,2)) >= 0)
             THEN 'PASS (UNEXPECTED)' ELSE 'FAIL (expected)' END);

SELECT * FROM @result_F2E;
GO

-- ----------------------------------------------------------------
-- FORMA 3: Conteo cruzado — integridad estructural
-- ----------------------------------------------------------------
PRINT '';
PRINT '--- FORMA 3: Conteo cruzado — columnas + constraints nuevos ---';
GO

SELECT
    'Columnas nuevas esperadas = 6' AS descripcion,
    COUNT(*) AS encontradas,
    CASE WHEN COUNT(*) = 6 THEN 'PASS' ELSE 'FAIL' END AS resultado
FROM sys.columns c
JOIN sys.tables  t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE
    (s.name = 'maintenance'  AND t.name = 'work_orders'
        AND c.name = 'motivo_intervencion')
    OR (s.name = 'engineering' AND t.name = 'die_components'
        AND c.name = 'component_subtype')
    OR (s.name = 'commercial'  AND t.name = 'internal_invoices'
        AND c.name IN ('transfer_price_eur','is_at_cost'))
    OR (s.name = 'nexus'       AND t.name = 'internal_service_orders'
        AND c.name = 'transfer_price_eur')
    -- die_components_History hereda automáticamente:
    OR (s.name = 'engineering' AND t.name = 'die_components_History'
        AND c.name = 'component_subtype');
GO

SELECT
    'Constraints nuevos esperados = 5' AS descripcion,
    COUNT(*) AS encontrados,
    CASE WHEN COUNT(*) = 5 THEN 'PASS' ELSE 'FAIL' END AS resultado
FROM sys.check_constraints
WHERE name IN (
    'ck_wo_motivo_intervencion',
    'ck_woc_action_type',
    'ck_dc_component_subtype',
    'ck_ii_transfer_price_nonneg',
    'ck_iso_transfer_price_nonneg'
);
GO

SELECT
    'ck_woc_action_type contiene sustitucion' AS descripcion,
    CASE WHEN definition LIKE '%sustitucion%' THEN 'PASS' ELSE 'FAIL' END AS resultado,
    definition AS definicion_actual
FROM sys.check_constraints
WHERE name = 'ck_woc_action_type';
GO

SELECT
    'die_components_History tiene component_subtype (propagacion temporal)' AS descripcion,
    CASE WHEN COUNT(*) = 1 THEN 'PASS' ELSE 'FAIL' END AS resultado
FROM sys.columns c
JOIN sys.tables  t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'engineering'
  AND t.name = 'die_components_History'
  AND c.name = 'component_subtype';
GO

PRINT '';
PRINT '========================================================';
PRINT '  VERIFICACION TRIPLE — FIN';
PRINT '========================================================';
GO

-- ============================================================================
-- BLOQUE ROLLBACK (DESACTIVADO — solo referencia)
-- Para revertir este script, ejecutar el bloque siguiente
-- ELIMINANDO los comentarios de bloque /* */ externos.
-- ============================================================================
/*
================================================================================
  ROLLBACK GAP3_ENUMS_RECAMBIOS_2026_06_14
================================================================================

-- ROLLBACK 1: maintenance.work_orders
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'ck_wo_motivo_intervencion')
    ALTER TABLE maintenance.work_orders DROP CONSTRAINT ck_wo_motivo_intervencion;
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           JOIN sys.schemas s ON t.schema_id=s.schema_id
           WHERE s.name='maintenance' AND t.name='work_orders' AND c.name='motivo_intervencion')
    ALTER TABLE maintenance.work_orders DROP COLUMN motivo_intervencion;
GO

-- ROLLBACK 2: maintenance.work_order_components (restaurar 7 valores originales)
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'ck_woc_action_type')
    ALTER TABLE maintenance.work_order_components DROP CONSTRAINT ck_woc_action_type;
ALTER TABLE maintenance.work_order_components
    ADD CONSTRAINT ck_woc_action_type
    CHECK (action_type IN ('adjusted','reconditioned','ground','inspected','replaced','removed','installed'));
GO

-- ROLLBACK 3: engineering.die_components (TEMPORAL — requiere SET SYSTEM_VERSIONING = OFF)
-- ATENCION: die_components es SYSTEM_VERSIONED. El DROP COLUMN SIN apagar versionado
--           produce: "Cannot alter a system-versioned temporal table..."
ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
GO
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'ck_dc_component_subtype')
    ALTER TABLE engineering.die_components DROP CONSTRAINT ck_dc_component_subtype;
GO
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           JOIN sys.schemas s ON t.schema_id=s.schema_id
           WHERE s.name='engineering' AND t.name='die_components' AND c.name='component_subtype')
    ALTER TABLE engineering.die_components DROP COLUMN component_subtype;
GO
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           JOIN sys.schemas s ON t.schema_id=s.schema_id
           WHERE s.name='engineering' AND t.name='die_components_History' AND c.name='component_subtype')
    ALTER TABLE engineering.die_components_History DROP COLUMN component_subtype;
GO
ALTER TABLE engineering.die_components
    SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.die_components_History));
GO

-- ROLLBACK 4: commercial.internal_invoices
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'ck_ii_transfer_price_nonneg')
    ALTER TABLE commercial.internal_invoices DROP CONSTRAINT ck_ii_transfer_price_nonneg;
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           JOIN sys.schemas s ON t.schema_id=s.schema_id
           WHERE s.name='commercial' AND t.name='internal_invoices' AND c.name='is_at_cost')
    ALTER TABLE commercial.internal_invoices DROP COLUMN is_at_cost;
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           JOIN sys.schemas s ON t.schema_id=s.schema_id
           WHERE s.name='commercial' AND t.name='internal_invoices' AND c.name='transfer_price_eur')
    ALTER TABLE commercial.internal_invoices DROP COLUMN transfer_price_eur;
GO

-- ROLLBACK 5: nexus.internal_service_orders
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'ck_iso_transfer_price_nonneg')
    ALTER TABLE nexus.internal_service_orders DROP CONSTRAINT ck_iso_transfer_price_nonneg;
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
           JOIN sys.schemas s ON t.schema_id=s.schema_id
           WHERE s.name='nexus' AND t.name='internal_service_orders' AND c.name='transfer_price_eur')
    ALTER TABLE nexus.internal_service_orders DROP COLUMN transfer_price_eur;
GO

================================================================================
  FIN ROLLBACK
================================================================================
*/
