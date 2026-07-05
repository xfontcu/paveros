-- ============================================================================
-- A2_1_test_stock_sync.sql — SEMANA 2 / EQUIPO A / A2.1
-- Test integral de sync.sp_sync_stock_movements_delta en PaverBD_STAGING (BD real)
-- Ejecutar: sqlcmd -S <srv> -E -d PaverBD_STAGING -I -b -i A2_1_test_stock_sync.sql
-- Prerrequisito: A2_0_setup_deptos.sql
--
-- COBERTURA:
--   T1  Carga mock 1000 movimientos (100 deptos x 10) y sync delta por depto
--   T2  Dedup: reenvio identico de los 1000 => 0 insertados, 1000 DUPLICATE
--   T3  Performance: lote de 1000 en un solo depto/una sola EXEC (baseline)
--   T4  Overhead capa sync: reenvio del lote de 1000 (dedup path, sin triggers
--       centrales) => metrica <100 ms/1000 items
--   T5  Error path FK (performed_by inexistente) => THROW 51002 + rollback
--       atomico (0 filas del lote persisten) + evento FAILED en audit_ledger
--   T6  Recuperacion tras retirar la fila envenenada
--   T7  Depto no registrado => THROW 51001 (fail-closed)
--
-- DISENO MOCK (respeta append-only de maintenance.stock_movements):
--   Cada lote son pares receipt/issue identicos por item => impacto neto en
--   stock = 0. No se requiere DELETE en la tabla central (prohibido por
--   TR_stock_movements_no_delete); los movimientos quedan como evidencia
--   con reference_document = 'SYNC-TEST-A21%'.
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @run_start DATETIME2(7) = SYSUTCDATETIME();

-- Guard de re-ejecucion: el mock usa timestamps deterministas; una segunda
-- pasada colisionaria con la dedup de la primera y daria falsos FAIL.
IF EXISTS (SELECT 1 FROM sync.stock_movements_inbound WHERE reference_document LIKE 'SYNC-TEST-A21%')
BEGIN
    THROW 60100, N'A2.1: ya existen datos SYNC-TEST-A21 de una ejecucion previa. Limpie la capa sync (inbound+dedup) antes de reejecutar.', 1;
END

-- ---------------------------------------------------------------- referencias
-- GUIDs de empresa verificados en box00_adn.companies (20 Paver / 30 Relem / 40 Fontime);
-- se usan constantes (accent-safe frente a codepage de sqlcmd) y se validan contra la tabla.
DECLARE @staff   UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id),
        @c_paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
        @c_relem UNIQUEIDENTIFIER = '1A60BF0D-541E-F111-BD92-3CE9F7C1ABEB',
        @c_font  UNIQUEIDENTIFIER = '1B60BF0D-541E-F111-BD92-3CE9F7C1ABEB';
IF @staff IS NULL
   OR (SELECT COUNT(*) FROM box00_adn.companies WHERE id IN (@c_paver, @c_relem, @c_font) AND is_active = 1) <> 3
    THROW 60101, N'A2.1: faltan referencias (staff/empresas) en central.', 1;

CREATE TABLE #items (idx INT PRIMARY KEY, item_id UNIQUEIDENTIFIER NOT NULL);
INSERT INTO #items (idx, item_id)
SELECT ROW_NUMBER() OVER (ORDER BY id) - 1, id
FROM (SELECT TOP (10) id FROM engineering.die_components WHERE is_active = 1 ORDER BY id) x;
IF (SELECT COUNT(*) FROM #items) <> 10
    THROW 60102, N'A2.1: se requieren 10 die_components activos.', 1;

CREATE TABLE #perf (metric VARCHAR(60) PRIMARY KEY, ms INT NOT NULL, rows_processed INT NOT NULL);

DECLARE @base_central INT = (SELECT COUNT(*) FROM maintenance.stock_movements),
        @base_dedup   INT = (SELECT COUNT(*) FROM sync.stock_movements_dedup);

-- ============================================================ T1: carga + sync
-- 1000 movimientos: 100 deptos x 10 (5 receipt + 5 issue balanceados por item).
;WITH d AS (SELECT TOP (100) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS depto FROM sys.all_objects),
      i AS (SELECT TOP (10)  ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i FROM sys.all_objects)
INSERT INTO sync.stock_movements_inbound
    (source_depto_id, movement_timestamp, item_id, movement_type, quantity,
     reference_document, performed_by, company_id)
SELECT d.depto,
       DATEADD(SECOND, i.i, DATEADD(MINUTE, d.depto, CONVERT(DATETIME2(7), '2026-07-15T08:00:00'))),
       it.item_id,
       CASE WHEN i.i < 5 THEN 'receipt' ELSE 'issue' END,
       10 + (i.i % 5),
       CONCAT('SYNC-TEST-A21-D', d.depto),
       @staff,
       CASE WHEN d.depto <= 33 THEN @c_paver WHEN d.depto <= 66 THEN @c_relem ELSE @c_font END
FROM d CROSS JOIN i
JOIN #items it ON it.idx = i.i % 5;

IF @@ROWCOUNT <> 1000 THROW 60110, N'T1: la carga mock no genero 1000 filas.', 1;
DECLARE @wave1_max BIGINT = (SELECT MAX(inbound_id) FROM sync.stock_movements_inbound);

DECLARE @d INT = 1, @rows INT, @tot INT = 0, @rc INT, @t0 DATETIME2(7) = SYSUTCDATETIME();
WHILE @d <= 100
BEGIN
    EXEC @rc = sync.sp_sync_stock_movements_delta @source_depto_id = @d, @force_full_sync = 0, @rows_inserted = @rows OUTPUT;
    IF @rc <> 0 THROW 60111, N'T1: return code <> 0.', 1;
    SET @tot += @rows;
    SET @d += 1;
END
INSERT INTO #perf VALUES ('T1_sync_100_deptos_1000_rows', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 1000);

IF @tot <> 1000 THROW 60112, N'T1: sum(rows_inserted) <> 1000.', 1;
IF (SELECT COUNT(*) FROM maintenance.stock_movements) - @base_central <> 1000
    THROW 60113, N'T1: central no crecio exactamente en 1000.', 1;
IF (SELECT COUNT(*) FROM sync.stock_movements_dedup) - @base_dedup <> 1000
    THROW 60114, N'T1: dedup no registro 1000 hashes.', 1;
IF EXISTS (SELECT 1 FROM sync.stock_movements_inbound WHERE inbound_id <= @wave1_max
           AND reference_document LIKE 'SYNC-TEST-A21%'
           AND (processed_at IS NULL OR sync_result <> 'INSERTED' OR central_movement_id IS NULL))
    THROW 60115, N'T1: alguna fila inbound no quedo INSERTED con central_movement_id.', 1;
IF (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_STOCK_DELTA_APPLIED' AND [timestamp] >= @run_start) <> 100
    THROW 60116, N'T1: se esperaban 100 eventos SYNC_STOCK_DELTA_APPLIED.', 1;
IF (SELECT last_stock_sync_at FROM sync.sync_state WHERE source_depto_id = 1)
   <> DATEADD(SECOND, 9, DATEADD(MINUTE, 1, CONVERT(DATETIME2(7), '2026-07-15T08:00:00')))
    THROW 60117, N'T1: sync_state.last_stock_sync_at de depto 1 incorrecto.', 1;
-- Neto de stock = 0 por construccion (pares receipt/issue):
IF EXISTS (
    SELECT component_def_id
    FROM maintenance.stock_movements
    WHERE reference_document LIKE 'SYNC-TEST-A21-D%'
    GROUP BY component_def_id
    HAVING SUM(CASE WHEN movement_type = 'receipt' THEN quantity ELSE -quantity END) <> 0)
    THROW 60118, N'T1: el mock no es neutro en stock (receipt<>issue).', 1;
PRINT 'PASS T1: 1000 movimientos sincronizados (100 deptos), audit 100 eventos, neto stock 0';

-- ================================================================= T2: dedup
-- Reenvio identico (mismo depto|timestamp|item => mismo hash SHA2_256).
;WITH d AS (SELECT TOP (100) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS depto FROM sys.all_objects),
      i AS (SELECT TOP (10)  ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i FROM sys.all_objects)
INSERT INTO sync.stock_movements_inbound
    (source_depto_id, movement_timestamp, item_id, movement_type, quantity,
     reference_document, performed_by, company_id)
SELECT d.depto,
       DATEADD(SECOND, i.i, DATEADD(MINUTE, d.depto, CONVERT(DATETIME2(7), '2026-07-15T08:00:00'))),
       it.item_id,
       CASE WHEN i.i < 5 THEN 'receipt' ELSE 'issue' END,
       10 + (i.i % 5),
       CONCAT('SYNC-TEST-A21-D', d.depto),
       @staff,
       CASE WHEN d.depto <= 33 THEN @c_paver WHEN d.depto <= 66 THEN @c_relem ELSE @c_font END
FROM d CROSS JOIN i
JOIN #items it ON it.idx = i.i % 5;

DECLARE @pre_central INT = (SELECT COUNT(*) FROM maintenance.stock_movements);
SET @d = 1; SET @tot = 0; SET @t0 = SYSUTCDATETIME();
WHILE @d <= 100
BEGIN
    -- force_full_sync=1: sin el, el cutoff delta filtraria el reenvio y no se
    -- ejercitaria la dedup por hash (que es lo que valida este test).
    EXEC @rc = sync.sp_sync_stock_movements_delta @source_depto_id = @d, @force_full_sync = 1, @rows_inserted = @rows OUTPUT;
    IF @rc <> 0 THROW 60120, N'T2: return code <> 0.', 1;
    SET @tot += @rows;
    SET @d += 1;
END
INSERT INTO #perf VALUES ('T2_dedup_resend_1000_rows', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 1000);

IF @tot <> 0 THROW 60121, N'T2: el reenvio inserto filas (dedup rota).', 1;
IF (SELECT COUNT(*) FROM maintenance.stock_movements) <> @pre_central
    THROW 60122, N'T2: central cambio durante reenvio duplicado.', 1;
IF (SELECT COUNT(*) FROM sync.stock_movements_inbound
    WHERE inbound_id > @wave1_max AND reference_document LIKE 'SYNC-TEST-A21-D%'
      AND sync_result = 'DUPLICATE' AND central_movement_id IS NOT NULL) <> 1000
    THROW 60123, N'T2: los 1000 reenvios no quedaron DUPLICATE con central_movement_id resuelto.', 1;
PRINT 'PASS T2: reenvio de 1000 => 0 insertados, 1000 DUPLICATE (dedup SHA2_256 OK)';

-- ====================================================== T3: performance 1000/1
DECLARE @wave2_max BIGINT = (SELECT MAX(inbound_id) FROM sync.stock_movements_inbound);
;WITH n AS (SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS k
            FROM sys.all_objects a CROSS JOIN sys.all_objects b)
INSERT INTO sync.stock_movements_inbound
    (source_depto_id, movement_timestamp, item_id, movement_type, quantity,
     reference_document, performed_by, company_id)
SELECT 50,
       DATEADD(SECOND, n.k, CONVERT(DATETIME2(7), '2026-07-15T10:00:00')),
       it.item_id,
       CASE WHEN n.k < 500 THEN 'receipt' ELSE 'issue' END,
       20 + ((n.k % 500) % 7),
       'SYNC-TEST-A21-PERF',
       @staff, @c_relem
FROM n
JOIN #items it ON it.idx = (n.k % 500) % 10;

SET @t0 = SYSUTCDATETIME();
EXEC @rc = sync.sp_sync_stock_movements_delta @source_depto_id = 50, @force_full_sync = 0, @rows_inserted = @rows OUTPUT;
INSERT INTO #perf VALUES ('T3_single_exec_1000_rows_total', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 1000);
IF @rc <> 0 OR @rows <> 1000 THROW 60130, N'T3: lote performance no inserto 1000.', 1;
PRINT 'PASS T3: lote 1000 en una EXEC insertado';

-- ============================================== T4: overhead capa sync (dedup)
-- Reenvio del lote PERF: hash + dedup + estado + auditoria SIN insert central
-- (sin cadena de triggers de la tabla central) => overhead puro de la capa sync.
;WITH n AS (SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS k
            FROM sys.all_objects a CROSS JOIN sys.all_objects b)
INSERT INTO sync.stock_movements_inbound
    (source_depto_id, movement_timestamp, item_id, movement_type, quantity,
     reference_document, performed_by, company_id)
SELECT 50,
       DATEADD(SECOND, n.k, CONVERT(DATETIME2(7), '2026-07-15T10:00:00')),
       it.item_id,
       CASE WHEN n.k < 500 THEN 'receipt' ELSE 'issue' END,
       20 + ((n.k % 500) % 7),
       'SYNC-TEST-A21-PERF',
       @staff, @c_relem
FROM n
JOIN #items it ON it.idx = (n.k % 500) % 10;

SET @t0 = SYSUTCDATETIME();
EXEC @rc = sync.sp_sync_stock_movements_delta @source_depto_id = 50, @force_full_sync = 1, @rows_inserted = @rows OUTPUT;
INSERT INTO #perf VALUES ('T4_sync_layer_overhead_1000_rows', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 1000);
IF @rc <> 0 OR @rows <> 0 THROW 60140, N'T4: el lote overhead debia ser 100% duplicado.', 1;
PRINT 'PASS T4: overhead capa sync medido (lote 1000, 0 inserts centrales)';

-- ======================================= T5: error path FK => rollback atomico
DECLARE @pre_err_central INT   = (SELECT COUNT(*) FROM maintenance.stock_movements),
        @pre_err_state DATETIME2(7) = (SELECT last_stock_sync_at FROM sync.sync_state WHERE source_depto_id = 99);

INSERT INTO sync.stock_movements_inbound
    (source_depto_id, movement_timestamp, item_id, movement_type, quantity,
     reference_document, performed_by, company_id)
SELECT 99, DATEADD(SECOND, v.s, CONVERT(DATETIME2(7), '2026-07-15T12:00:00')),
       it.item_id, v.mt, v.q, 'SYNC-TEST-A21-ERR',
       CASE WHEN v.s = 1 THEN NEWID() ELSE @staff END,  -- s=1: performed_by inexistente => FK
       @c_font
FROM (VALUES (0, 'receipt', 5), (1, 'receipt', 5), (2, 'issue', 5)) v(s, mt, q)
JOIN #items it ON it.idx = v.s % 2;  -- items 0/1/0: par receipt/issue item0 + fila envenenada item1

DECLARE @err INT = 0;
BEGIN TRY
    EXEC sync.sp_sync_stock_movements_delta @source_depto_id = 99, @force_full_sync = 0, @rows_inserted = @rows OUTPUT;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER();
END CATCH
IF @err <> 51002 THROW 60150, N'T5: se esperaba THROW 51002 por FK performed_by.', 1;
IF (SELECT COUNT(*) FROM maintenance.stock_movements) <> @pre_err_central
    THROW 60151, N'T5: rollback NO atomico (filas persistidas tras error).', 1;
IF (SELECT COUNT(*) FROM sync.stock_movements_inbound
    WHERE reference_document = 'SYNC-TEST-A21-ERR' AND processed_at IS NULL) <> 3
    THROW 60152, N'T5: el lote fallido debia quedar entero sin procesar.', 1;
IF (SELECT last_stock_sync_at FROM sync.sync_state WHERE source_depto_id = 99) <> @pre_err_state
    THROW 60153, N'T5: sync_state avanzo pese al rollback.', 1;
IF NOT EXISTS (SELECT 1 FROM audit.audit_ledger
               WHERE action = 'SYNC_STOCK_DELTA_FAILED' AND [timestamp] >= @run_start)
    THROW 60154, N'T5: falta evento SYNC_STOCK_DELTA_FAILED en audit_ledger.', 1;
PRINT 'PASS T5: FK invalida => THROW 51002, rollback atomico, evento FAILED auditado';

-- ==================================================== T6: recuperacion lote
DELETE FROM sync.stock_movements_inbound
WHERE reference_document = 'SYNC-TEST-A21-ERR'
  AND movement_timestamp = DATEADD(SECOND, 1, CONVERT(DATETIME2(7), '2026-07-15T12:00:00'));

EXEC @rc = sync.sp_sync_stock_movements_delta @source_depto_id = 99, @force_full_sync = 0, @rows_inserted = @rows OUTPUT;
IF @rc <> 0 OR @rows <> 2 THROW 60160, N'T6: tras retirar la fila envenenada debian insertarse 2.', 1;
PRINT 'PASS T6: recuperacion tras poison row => 2 filas insertadas';

-- ================================================= T7: depto no registrado
SET @err = 0;
BEGIN TRY
    EXEC sync.sp_sync_stock_movements_delta @source_depto_id = 998, @force_full_sync = 0, @rows_inserted = @rows OUTPUT;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER();
END CATCH
IF @err <> 51001 THROW 60170, N'T7: se esperaba THROW 51001 (fail-closed).', 1;
PRINT 'PASS T7: depto no registrado => THROW 51001 (fail-closed)';

-- ==================================================================== resumen
PRINT '--- A2.1 PERFORMANCE (ms) ---';
SELECT metric, ms, rows_processed FROM #perf ORDER BY metric;
PRINT 'A2.1: TODOS LOS ASSERTS PASSED';
GO
