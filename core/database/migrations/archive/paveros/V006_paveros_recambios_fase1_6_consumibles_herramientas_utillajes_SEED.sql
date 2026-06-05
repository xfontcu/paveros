/*
================================================================================
  PaverOS — Migración V006 (Sprint 1.6) — SEED (Datos demo / staging)
================================================================================
  Número:      V006 SEED
  Nombre:      paveros_recambios_fase1_6_consumibles_herramientas_utillajes_SEED
  Fecha:       2026-05-17
  Autores:     Opus (definición datos demo) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V002 UP + V003 UP + V004 UP + V005 UP + V006 UP ejecutados

  Datos demo mínimos para verificar los 3 dominios en STAGING:

    DOMINIO A — CONSUMIBLES (2 lotes)
      1. Consumible DIRECTO: Aceite de corte Shell Dromus BX (status=abierto)
         manufacturer_batch_code: 'MFR-2025-BCH-0042'
         company: Páver (11111111...)
         Verifica: Decisión 5 (directo/lote fabricante) + Decisión 8 (4 estados)

      2. Consumible INDIRECTO: Grasa lubricante Klüber Microlube (status=recibido)
         purchase_order_id: GUID fijo de OC interna Páver
         company: Páver (11111111...)
         Verifica: Decisión 5 (indirecto/lote compra) + Decisión 8

    DOMINIO B — HERRAMIENTAS (2 herramientas)
      1. Broca CNC Ø12mm HSS-Co (stock=10, tracking_mode=aggregate, status=comprado)
      2. Fresa de punta radio R3mm (stock=5, tracking_mode=aggregate, status=afilado)
         Verifica: Decisión 6 (3 estados) + Decisión 7 (stock agregado)

    DOMINIO C — UTILLAJES DE CONTROL (1 utillaje)
      1. Calibre go/no-go para punzón Ø12mm (status=liberado_a_calidad)
         linked_part_id: GUID fijo demo pieza Páver
         Verifica: Decisión 3 (ciclo vida) + Decisión 4 (vinculado a pieza)

  NORMAS:
    - IDEMPOTENTE: INSERT WHERE NOT EXISTS (detectado por GUID fijo o código único)
    - Todos los campos NOT NULL con valor real (lección V003 crítica)
    - GUIDs fijos reutilizando conocidos de V004/V005 SEED + nuevos V006
    - No modifica datos de producción
    - Prefijo 'DEMO-V006' en campos descriptivos para identificar fácilmente

  GUIDs fijos de demo:
    EMPRESA_PAVER_ID:        '11111111-1111-1111-1111-111111111111' (heredado)
    USER_RESP_MANT_ID:       '44444444-4444-4444-4444-444444444444' (heredado)
    BATCH_ACEITE_DIRECTO:    'cc000001-cc00-cc00-cc00-cc0000000001' (NUEVO V006)
    BATCH_GRASA_INDIRECTO:   'cc000002-cc00-cc00-cc00-cc0000000002' (NUEVO V006)
    OC_INTERNA_GRASA:        'cc000003-cc00-cc00-cc00-cc0000000003' (NUEVO V006)
    TOOL_BROCA_CNC:          'cc000004-cc00-cc00-cc00-cc0000000004' (NUEVO V006)
    TOOL_FRESA_RADIO:        'cc000005-cc00-cc00-cc00-cc0000000005' (NUEVO V006)
    FIXTURE_GONOGO_PUNZON:   'cc000006-cc00-cc00-cc00-cc0000000006' (NUEVO V006)
    PART_PUNZON_DEMO:        'cc000007-cc00-cc00-cc00-cc0000000007' (NUEVO V006)
    CATEGORY_HERRAMIENTA:    buscar en master.item_categories por name='HERRAMIENTA'

  (Reemplazar por GUIDs reales cuando se despliegue con datos maestros)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V006 SEED — Inicio carga datos demo Consumibles + Herramientas + Utillajes ===';

    -- =========================================================================
    -- Constantes de demo (GUIDs fijos)
    -- =========================================================================
    DECLARE @empresa_paver_id      UNIQUEIDENTIFIER = '11111111-1111-1111-1111-111111111111';
    DECLARE @user_resp_mant_id     UNIQUEIDENTIFIER = '44444444-4444-4444-4444-444444444444';
    DECLARE @batch_aceite_id       UNIQUEIDENTIFIER = 'cc000001-cc00-cc00-cc00-cc0000000001';
    DECLARE @batch_grasa_id        UNIQUEIDENTIFIER = 'cc000002-cc00-cc00-cc00-cc0000000002';
    DECLARE @oc_interna_grasa_id   UNIQUEIDENTIFIER = 'cc000003-cc00-cc00-cc00-cc0000000003';
    DECLARE @tool_broca_id         UNIQUEIDENTIFIER = 'cc000004-cc00-cc00-cc00-cc0000000004';
    DECLARE @tool_fresa_id         UNIQUEIDENTIFIER = 'cc000005-cc00-cc00-cc00-cc0000000005';
    DECLARE @fixture_gonogo_id     UNIQUEIDENTIFIER = 'cc000006-cc00-cc00-cc00-cc0000000006';
    DECLARE @part_punzon_demo_id   UNIQUEIDENTIFIER = 'cc000007-cc00-cc00-cc00-cc0000000007';

    DECLARE @ahora DATETIME2 = SYSUTCDATETIME();

    -- Buscar category_id de HERRAMIENTA en item_categories (V001 la crea)
    DECLARE @category_herramienta UNIQUEIDENTIFIER = NULL;
    SELECT @category_herramienta = category_id
    FROM master.item_categories
    WHERE category_name = 'HERRAMIENTA';

    IF @category_herramienta IS NULL
        PRINT '[SEED V006] AVISO: Categoría HERRAMIENTA no encontrada en item_categories — category_id será NULL en tools_inventory.';
    ELSE
        PRINT CONCAT('[SEED V006] Categoría HERRAMIENTA encontrada: ', CAST(@category_herramienta AS NVARCHAR(40)));

    -- =========================================================================
    -- DOMINIO A: CONSUMIBLES
    -- =========================================================================

    -- ---- Consumible 1: Aceite de corte Shell Dromus BX (DIRECTO) ----
    PRINT '[SEED V006] Creando consumible directo: Aceite de corte Shell Dromus BX...';

    IF NOT EXISTS (
        SELECT 1 FROM master.consumable_batches WHERE batch_id = @batch_aceite_id
    )
    BEGIN
        INSERT INTO master.consumable_batches (
            batch_id,
            consumable_code,
            sub_type,
            manufacturer_batch_code,
            purchase_order_id,
            received_at,
            received_quantity,
            consumption_unit,
            current_stock,
            lifecycle_status,
            opened_at,
            exhausted_at,
            expires_at,
            shelf_life_after_open_days,
            company_id,
            created_at,
            created_by
        )
        VALUES (
            @batch_aceite_id,
            'ACEITE-DROMUS-BX-001',          -- código catálogo
            'directo',                        -- sub_type: directo → lote fabricante obligatorio
            'MFR-2025-BCH-0042',              -- manufacturer_batch_code (Decisión 5)
            NULL,                             -- purchase_order_id: NULL para directo
            DATEADD(DAY, -7, @ahora),         -- received_at: hace 7 días (demo)
            200.0000,                         -- received_quantity: 200 litros
            'l',                              -- consumption_unit: litros
            185.5000,                         -- current_stock: 185.5 L (se consumieron 14.5 L)
            'abierto',                        -- lifecycle_status: ya abierto (demo)
            DATEADD(DAY, -3, @ahora),         -- opened_at: hace 3 días
            NULL,                             -- exhausted_at: no agotado
            DATEADD(MONTH, 12, @ahora),       -- expires_at: caduca en 12 meses
            365,                              -- shelf_life_after_open_days: 365 días tras apertura
            @empresa_paver_id,
            DATEADD(DAY, -7, @ahora),
            @user_resp_mant_id
        );
        PRINT '[SEED V006] Consumible directo creado (Aceite Shell Dromus BX, 200L, status=abierto).';
    END
    ELSE
        PRINT '[SEED V006] Consumible directo (batch_id fijo) ya existía — omitido (idempotente).';

    -- ---- Consumible 2: Grasa lubricante Klüber Microlube (INDIRECTO) ----
    PRINT '[SEED V006] Creando consumible indirecto: Grasa Klüber Microlube GL 261...';

    IF NOT EXISTS (
        SELECT 1 FROM master.consumable_batches WHERE batch_id = @batch_grasa_id
    )
    BEGIN
        INSERT INTO master.consumable_batches (
            batch_id,
            consumable_code,
            sub_type,
            manufacturer_batch_code,
            purchase_order_id,
            received_at,
            received_quantity,
            consumption_unit,
            current_stock,
            lifecycle_status,
            opened_at,
            exhausted_at,
            expires_at,
            shelf_life_after_open_days,
            company_id,
            created_at,
            created_by
        )
        VALUES (
            @batch_grasa_id,
            'GRASA-KLUBER-GL261-001',         -- código catálogo
            'indirecto',                       -- sub_type: indirecto → purchase_order_id obligatorio
            NULL,                              -- manufacturer_batch_code: NULL para indirecto
            @oc_interna_grasa_id,              -- purchase_order_id: OC interna Páver (Decisión 5)
            @ahora,                            -- received_at: hoy (recién llegado)
            12.0000,                           -- received_quantity: 12 kg
            'kg',                              -- consumption_unit: kilogramos
            12.0000,                           -- current_stock: 12 kg (sin consumo)
            'recibido',                        -- lifecycle_status: recién recibido (Decisión 8)
            NULL,                              -- opened_at: no abierto aún
            NULL,                              -- exhausted_at: no agotado
            DATEADD(MONTH, 24, @ahora),        -- expires_at: 24 meses de vida
            180,                               -- shelf_life_after_open_days: 180 días tras apertura
            @empresa_paver_id,
            @ahora,
            @user_resp_mant_id
        );
        PRINT '[SEED V006] Consumible indirecto creado (Grasa Klüber 12kg, status=recibido).';
    END
    ELSE
        PRINT '[SEED V006] Consumible indirecto (batch_id fijo) ya existía — omitido (idempotente).';

    -- =========================================================================
    -- DOMINIO B: HERRAMIENTAS
    -- =========================================================================

    -- ---- Herramienta 1: Broca CNC Ø12mm HSS-Co ----
    PRINT '[SEED V006] Creando herramienta: Broca CNC Ø12mm HSS-Co...';

    IF NOT EXISTS (
        SELECT 1 FROM master.tools_inventory WHERE tool_id = @tool_broca_id
    )
    BEGIN
        INSERT INTO master.tools_inventory (
            tool_id,
            tool_code,
            description,
            tool_type,
            category_id,
            current_stock_qty,
            avg_grinding_count,
            tracking_mode,
            lifecycle_status,
            company_id,
            created_at,
            updated_at
        )
        VALUES (
            @tool_broca_id,
            'BROCA-CNC-D12-HSSCO',            -- código único catálogo
            N'DEMO-V006: Broca CNC Ø12mm HSS-Co 8% — uso en CNC Fanuc troquel Páver',
            'broca_cnc',
            @category_herramienta,             -- NULL si no existe en item_categories
            10,                                -- current_stock_qty: 10 brocas en stock
            5,                                 -- avg_grinding_count: se pueden afilar 5 veces
            'aggregate',                       -- tracking_mode: solo stock (Decisión 7)
            'comprado',                        -- lifecycle_status (Decisión 6)
            @empresa_paver_id,
            @ahora,
            @ahora
        );
        PRINT '[SEED V006] Herramienta creada (Broca CNC Ø12mm, stock=10, status=comprado).';
    END
    ELSE
        PRINT '[SEED V006] Broca CNC (tool_id fijo) ya existía — omitida (idempotente).';

    -- ---- Herramienta 2: Fresa de punta radio R3mm ----
    PRINT '[SEED V006] Creando herramienta: Fresa de punta radio R3mm...';

    IF NOT EXISTS (
        SELECT 1 FROM master.tools_inventory WHERE tool_id = @tool_fresa_id
    )
    BEGIN
        INSERT INTO master.tools_inventory (
            tool_id,
            tool_code,
            description,
            tool_type,
            category_id,
            current_stock_qty,
            avg_grinding_count,
            tracking_mode,
            lifecycle_status,
            company_id,
            created_at,
            updated_at
        )
        VALUES (
            @tool_fresa_id,
            'FRESA-RADIO-R3-CARBURO',
            N'DEMO-V006: Fresa de punta radio R3mm carburo micrograno — mecanizado acabado troqueles',
            'fresa',
            @category_herramienta,
            5,                                 -- current_stock_qty: 5 fresas en stock
            3,                                 -- avg_grinding_count: hasta 3 afilados
            'aggregate',
            'afilado',                         -- lifecycle_status: ya fue afilada (Decisión 6)
            @empresa_paver_id,
            DATEADD(DAY, -30, @ahora),
            @ahora
        );
        PRINT '[SEED V006] Herramienta creada (Fresa radio R3mm, stock=5, status=afilado).';
    END
    ELSE
        PRINT '[SEED V006] Fresa radio R3mm (tool_id fijo) ya existía — omitida (idempotente).';

    -- =========================================================================
    -- DOMINIO C: UTILLAJES DE CONTROL
    -- =========================================================================

    -- ---- Utillaje 1: Calibre Go/No-Go para punzón Ø12mm ----
    PRINT '[SEED V006] Creando utillaje de control: Calibre Go/No-Go punzón Ø12mm...';

    IF NOT EXISTS (
        SELECT 1 FROM engineering.control_fixtures WHERE fixture_id = @fixture_gonogo_id
    )
    BEGIN
        INSERT INTO engineering.control_fixtures (
            fixture_id,
            fixture_code,
            linked_part_id,
            fixture_type,
            msa_status,
            next_calibration_due,
            lifecycle_status,
            retired_at,
            retired_reason,
            company_id,
            created_at,
            created_by
        )
        VALUES (
            @fixture_gonogo_id,
            'UTIL-GONOGO-D12-PAV-001',        -- código único utillaje
            @part_punzon_demo_id,              -- pieza vinculada (demo GUID)
            'go_no_go',                        -- tipo utillaje IATF 7.1.5
            N'MSA R&R aprobado 2026-04-15 — R&R<10% aceptable IATF',
            DATEADD(MONTH, 6, CAST(@ahora AS DATE)),  -- próxima calibración: 6 meses
            'liberado_a_calidad',              -- lifecycle_status (Decisión 3)
            NULL,                              -- retired_at: no retirado
            NULL,                              -- retired_reason: no retirado
            @empresa_paver_id,
            DATEADD(DAY, -14, @ahora),
            @user_resp_mant_id
        );
        PRINT '[SEED V006] Utillaje creado (Go/No-Go Ø12mm, status=liberado_a_calidad).';

        -- Registrar evento inicial en fixture_lifecycle_log (append-only)
        INSERT INTO engineering.fixture_lifecycle_log (
            fixture_id,
            event_type,
            event_data,
            occurred_at,
            occurred_by
        )
        VALUES (
            @fixture_gonogo_id,
            'liberado_a_calidad',
            N'{"seed":"DEMO-V006","msa_r_r_pct":8.7,"calibration_cert":"CERT-2026-PAV-042","notes":"Calibración inicial completada. Utillaje liberado para uso en producción."}',
            DATEADD(DAY, -14, @ahora),
            @user_resp_mant_id
        );
        PRINT '[SEED V006] Evento inicial fixture_lifecycle_log registrado.';
    END
    ELSE
        PRINT '[SEED V006] Utillaje Go/No-Go (fixture_id fijo) ya existía — omitido (idempotente).';

    COMMIT TRANSACTION;

    PRINT '';
    PRINT '=== PaverOS V006 SEED completado (COMMIT) ===';
    PRINT 'Datos demo cargados:';
    PRINT '  - master.consumable_batches: 2 lotes (1 directo + 1 indirecto)';
    PRINT '    * ACEITE-DROMUS-BX-001: directo, lote MFR-2025-BCH-0042, 200L, status=abierto';
    PRINT '    * GRASA-KLUBER-GL261-001: indirecto, OC interna, 12kg, status=recibido';
    PRINT '  - master.tools_inventory: 2 herramientas';
    PRINT '    * BROCA-CNC-D12-HSSCO: stock=10, status=comprado';
    PRINT '    * FRESA-RADIO-R3-CARBURO: stock=5, status=afilado';
    PRINT '  - engineering.control_fixtures: 1 utillaje';
    PRINT '    * UTIL-GONOGO-D12-PAV-001: go_no_go, status=liberado_a_calidad';
    PRINT '  - engineering.fixture_lifecycle_log: 1 evento inicial';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V006 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- Verificación visual post-seed
PRINT '';
PRINT '--- Verificación post-seed V006 — CONSUMIBLES ---';

SELECT
    cb.batch_id,
    cb.consumable_code,
    cb.sub_type,
    cb.manufacturer_batch_code,
    CAST(cb.purchase_order_id AS NVARCHAR(40)) AS purchase_order_id,
    cb.received_quantity,
    cb.consumption_unit,
    cb.current_stock,
    cb.lifecycle_status,
    CAST(cb.opened_at AS DATE) AS opened_date,
    CAST(cb.expires_at AS DATE) AS expires_date
FROM master.consumable_batches cb
WHERE cb.consumable_code LIKE '%-001'
  AND cb.company_id = '11111111-1111-1111-1111-111111111111'
ORDER BY cb.received_at;
-- Esperado: 2 filas (aceite directo + grasa indirecta)

PRINT '';
PRINT '--- Verificación post-seed V006 — HERRAMIENTAS ---';

SELECT
    ti.tool_id,
    ti.tool_code,
    ti.tool_type,
    ti.current_stock_qty,
    ti.avg_grinding_count,
    ti.tracking_mode,
    ti.lifecycle_status
FROM master.tools_inventory ti
WHERE ti.description LIKE 'DEMO-V006%'
ORDER BY ti.created_at;
-- Esperado: 2 filas

PRINT '';
PRINT '--- Verificación post-seed V006 — UTILLAJES DE CONTROL ---';

SELECT
    cf.fixture_id,
    cf.fixture_code,
    CAST(cf.linked_part_id AS NVARCHAR(40)) AS linked_part_id,
    cf.fixture_type,
    cf.msa_status,
    cf.next_calibration_due,
    cf.lifecycle_status
FROM engineering.control_fixtures cf
WHERE cf.fixture_code LIKE 'UTIL-GONOGO%'
ORDER BY cf.created_at;
-- Esperado: 1 fila

PRINT '';
PRINT '--- Verificación post-seed V006 — FIXTURE LOG ---';

SELECT
    fll.log_id,
    fll.fixture_id,
    fll.event_type,
    LEFT(fll.event_data, 80) AS event_data_preview,
    fll.occurred_at
FROM engineering.fixture_lifecycle_log fll
WHERE fll.fixture_id = 'cc000006-cc00-cc00-cc00-cc0000000006'
ORDER BY fll.occurred_at;
-- Esperado: 1 fila (evento liberado_a_calidad)
GO
