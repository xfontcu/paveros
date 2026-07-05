-- ============================================================================
-- A2_2_test_po_merge.sql — SEMANA 2 / EQUIPO A / A2.2
-- Test integral de sync.sp_merge_production_orders en PaverBD_STAGING (BD real)
-- Ejecutar: sqlcmd -S <srv> -E -d PaverBD_STAGING -I -b -i A2_2_test_po_merge.sql
-- Prerrequisito: A2_0_setup_deptos.sql
--
-- COBERTURA:
--   T1  Setup: 400 POs centrales mock (200 central-wins, 200 depto-wins)
--   T2  Merge 500 inbound (100 new + 200 conflicto central-wins + 200 depto-wins)
--       => @orders_merged=300, @orders_lost_to_central=200
--   T3  po_history: 200 CENTRAL_PRIOR (backup pre-overwrite) + 200 DEPTO_REJECTED
--   T4  Central: grupo depto-wins actualizado; grupo central-wins intacto
--   T5  audit_ledger: eventos CENTRAL_WINS/por-orden + MERGE_COMPLETED
--   T6  SKIPPED_SUPERSEDED: 2 versiones del mismo po en un lote => 1 aplicada
--   T7  Error identidad po_number duplicado => THROW 51022, lote PENDING
--   T8  Error FK die_id inexistente => THROW 51023, lote PENDING, evento FAILED
--
-- MOCK: po_number con prefijo 'SYNCT-' (limpieza posterior por soft-delete,
-- ver A2_9_cleanup_soft_delete.sql). Estados solo planificada/preparando
-- (el material gate central solo aplica a en_produccion/active).
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @run_start DATETIME2(7) = SYSUTCDATETIME();

IF EXISTS (SELECT 1 FROM production.production_orders WHERE po_number LIKE 'SYNCT-%')
    THROW 60200, N'A2.2: ya existen POs SYNCT- de una ejecucion previa. Ejecute A2_9_cleanup y elimine restos antes de reejecutar.', 1;

DECLARE @staff UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id),
        @c     UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',  -- Paver (empresa 20)
        @die   UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM engineering.dies WHERE is_active = 1 ORDER BY id);
IF @staff IS NULL OR @die IS NULL
   OR NOT EXISTS (SELECT 1 FROM box00_adn.companies WHERE id = @c AND is_active = 1)
    THROW 60201, N'A2.2: faltan referencias (staff/die/empresa) en central.', 1;

DECLARE @ts_central_new DATETIME2(7) = '2026-07-16T12:00:00',  -- central MAS reciente que depto
        @ts_central_old DATETIME2(7) = '2026-07-14T12:00:00',  -- central MAS antigua que depto
        @ts_depto       DATETIME2(7) = '2026-07-16T09:00:00';

CREATE TABLE #perf (metric VARCHAR(60) PRIMARY KEY, ms INT NOT NULL, rows_processed INT NOT NULL);
CREATE TABLE #central (n INT PRIMARY KEY, po_id UNIQUEIDENTIFIER NOT NULL, po_number VARCHAR(30) NOT NULL, grp CHAR(1) NOT NULL);

-- ================================================== T1: 400 POs centrales mock
;WITH n AS (SELECT TOP (400) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
            FROM sys.all_objects a CROSS JOIN sys.all_objects b)
INSERT INTO #central (n, po_id, po_number, grp)
SELECT n, NEWID(), CONCAT('SYNCT-C-', RIGHT('0000' + CONVERT(VARCHAR(4), n), 4)),
       CASE WHEN n <= 200 THEN 'C' ELSE 'D' END
FROM n;

DECLARE @t0 DATETIME2(7) = SYSUTCDATETIME();
INSERT INTO production.production_orders
    (id, po_number, product_id, die_id, customer_id, workcenter_id,
     quantity_ordered, quantity_produced, quantity_scrap, status,
     planned_start, planned_end, actual_start, actual_end, notes,
     created_at, created_by, modified_at, modified_by, is_active,
     company_id, department_id, is_demo_data)
SELECT po_id, po_number, NULL, @die, NULL, NULL,
       100, 0, 0, 'planificada',
       NULL, NULL, NULL, NULL, N'SYNC-TEST-A22 setup central',
       '2026-07-10T08:00:00', @staff,
       CASE grp WHEN 'C' THEN @ts_central_new ELSE @ts_central_old END, @staff, 1,
       @c, NULL, 1
FROM #central;
INSERT INTO #perf VALUES ('T1_setup_400_central_pos', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 400);
IF (SELECT COUNT(*) FROM production.production_orders WHERE po_number LIKE 'SYNCT-C-%') <> 400
    THROW 60210, N'T1: setup central no inserto 400 POs.', 1;
-- El trigger modified_at solo actua en UPDATE: verificar timestamps preservados.
IF EXISTS (SELECT 1 FROM production.production_orders po JOIN #central c ON c.po_id = po.id
           WHERE po.modified_at <> CASE c.grp WHEN 'C' THEN @ts_central_new ELSE @ts_central_old END)
    THROW 60211, N'T1: modified_at del setup no quedo con el valor explicito.', 1;
PRINT 'PASS T1: 400 POs centrales mock (gates+readiness triggers OK, timestamps controlados)';

-- ===================================== T2: merge 500 (100 new + 200 C + 200 D)
;WITH n AS (SELECT TOP (100) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n FROM sys.all_objects)
INSERT INTO sync.production_orders_inbound
    (source_depto_id, po_id, po_number, row_version, depto_modified_at, die_id,
     quantity_ordered, quantity_produced, quantity_scrap, status, notes, company_id, created_by)
SELECT 1, NEWID(), CONCAT('SYNCT-N-', RIGHT('0000' + CONVERT(VARCHAR(4), n), 4)),
       1, @ts_depto, @die, 50, 0, 0, 'planificada', N'SYNC-TEST-A22 new', @c, @staff
FROM n;

INSERT INTO sync.production_orders_inbound
    (source_depto_id, po_id, po_number, row_version, depto_modified_at, die_id,
     quantity_ordered, quantity_produced, quantity_scrap, status, notes, company_id, created_by)
SELECT 1, c.po_id, c.po_number, 2, @ts_depto, @die,
       100, CASE c.grp WHEN 'C' THEN 5 ELSE 7 END, 0, 'preparando',
       CASE c.grp WHEN 'C' THEN N'SYNC-TEST-A22 lost' ELSE N'SYNC-TEST-A22 win' END, @c, @staff
FROM #central c;

IF (SELECT COUNT(*) FROM sync.production_orders_inbound WHERE source_depto_id = 1 AND processed_at IS NULL) <> 500
    THROW 60220, N'T2: el lote inbound no tiene 500 filas pendientes.', 1;

DECLARE @merged INT, @lost INT, @rc INT;
SET @t0 = SYSUTCDATETIME();
EXEC @rc = sync.sp_merge_production_orders @source_depto_id = 1, @force_central_override = 1,
     @orders_merged = @merged OUTPUT, @orders_lost_to_central = @lost OUTPUT;
INSERT INTO #perf VALUES ('T2_merge_500_inbound', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 500);

IF @rc <> 0 THROW 60221, N'T2: return code <> 0.', 1;
IF @merged <> 300 THROW 60222, N'T2: @orders_merged debia ser 300 (100 new + 200 depto-wins).', 1;
IF @lost <> 200 THROW 60223, N'T2: @orders_lost_to_central debia ser 200.', 1;
IF (SELECT COUNT(*) FROM production.production_orders WHERE po_number LIKE 'SYNCT-N-%') <> 100
    THROW 60224, N'T2: no se insertaron las 100 POs nuevas.', 1;
IF EXISTS (SELECT 1 FROM sync.production_orders_inbound WHERE source_depto_id = 1 AND processed_at IS NULL)
    THROW 60225, N'T2: quedaron filas inbound sin procesar.', 1;
PRINT 'PASS T2: merge 500 => merged=300, lost_to_central=200, 100 POs nuevas en central';

-- =================================================== T3: po_history 200 + 200
IF (SELECT COUNT(*) FROM sync.po_history WHERE side = 'CENTRAL_PRIOR'  AND created_at >= @run_start) <> 200
    THROW 60230, N'T3: debian respaldarse 200 versiones centrales (CENTRAL_PRIOR).', 1;
IF (SELECT COUNT(*) FROM sync.po_history WHERE side = 'DEPTO_REJECTED' AND created_at >= @run_start) <> 200
    THROW 60231, N'T3: debian conservarse 200 versiones depto rechazadas (DEPTO_REJECTED).', 1;
IF EXISTS (SELECT 1 FROM sync.po_history WHERE created_at >= @run_start AND ISJSON(payload) <> 1)
    THROW 60232, N'T3: algun snapshot po_history no es JSON valido.', 1;
IF (SELECT COUNT(DISTINCT merge_run_id) FROM sync.po_history WHERE created_at >= @run_start) <> 1
    THROW 60233, N'T3: los 400 respaldos debian compartir merge_run_id.', 1;
PRINT 'PASS T3: po_history = 200 CENTRAL_PRIOR + 200 DEPTO_REJECTED (JSON, mismo merge_run)';

-- ====================== T4: aplicacion selectiva (depto-wins si / central-wins no)
IF EXISTS (SELECT 1 FROM production.production_orders po JOIN #central c ON c.po_id = po.id
           WHERE c.grp = 'D' AND (po.status <> 'preparando' OR po.quantity_produced <> 7
                                  OR po.modified_at <> @ts_depto OR po.notes <> N'SYNC-TEST-A22 win'))
    THROW 60240, N'T4: el grupo depto-wins no quedo con la version del depto.', 1;
IF EXISTS (SELECT 1 FROM production.production_orders po JOIN #central c ON c.po_id = po.id
           WHERE c.grp = 'C' AND (po.status <> 'planificada' OR po.quantity_produced <> 0
                                  OR po.modified_at <> @ts_central_new))
    THROW 60241, N'T4: el grupo central-wins fue modificado (debia quedar intacto).', 1;
IF (SELECT COUNT(*) FROM sync.production_orders_inbound
    WHERE source_depto_id = 1 AND merge_action = 'MERGED_DEPTO_WINS' AND processed_at >= @run_start) <> 200
   OR (SELECT COUNT(*) FROM sync.production_orders_inbound
       WHERE source_depto_id = 1 AND merge_action = 'LOST_TO_CENTRAL' AND processed_at >= @run_start) <> 200
   OR (SELECT COUNT(*) FROM sync.production_orders_inbound
       WHERE source_depto_id = 1 AND merge_action = 'INSERTED_NEW' AND processed_at >= @run_start) <> 100
    THROW 60242, N'T4: merge_action inbound no cuadra (100/200/200).', 1;
PRINT 'PASS T4: depto-wins aplicado, central-wins intacto, merge_action correcto';

-- ============================================= T5: eventos en audit_ledger
IF (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_PO_INSERTED_NEW'      AND [timestamp] >= @run_start) <> 100
   OR (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_PO_MERGED_DEPTO_WINS' AND [timestamp] >= @run_start) <> 200
   OR (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_PO_LOST_TO_CENTRAL'   AND [timestamp] >= @run_start) <> 200
    THROW 60250, N'T5: eventos por orden en audit_ledger no cuadran (100/200/200).', 1;
IF (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_PO_MERGE_COMPLETED' AND [timestamp] >= @run_start) <> 1
    THROW 60251, N'T5: falta el evento SYNC_PO_MERGE_COMPLETED.', 1;
-- Los eventos LOST_TO_CENTRAL registran winner=central (resolucion CENTRAL_WINS):
IF EXISTS (SELECT 1 FROM audit.audit_ledger
           WHERE action = 'SYNC_PO_LOST_TO_CENTRAL' AND [timestamp] >= @run_start
             AND JSON_VALUE(details, '$.winner') <> 'central')
    THROW 60252, N'T5: eventos LOST_TO_CENTRAL sin winner=central en details.', 1;
PRINT 'PASS T5: audit_ledger 100+200+200 eventos por orden (CENTRAL_WINS ok) + 1 MERGE_COMPLETED';

-- =============================== T6: SKIPPED_SUPERSEDED (2 versiones, 1 lote)
DECLARE @dup_po UNIQUEIDENTIFIER = NEWID();
INSERT INTO sync.production_orders_inbound
    (source_depto_id, po_id, po_number, row_version, depto_modified_at, die_id,
     quantity_ordered, quantity_produced, quantity_scrap, status, notes, company_id, created_by)
VALUES
    (1, @dup_po, 'SYNCT-N-0101', 1, DATEADD(HOUR, -1, @ts_depto), @die, 30, 0, 0, 'planificada', N'SYNC-TEST-A22 v1', @c, @staff),
    (1, @dup_po, 'SYNCT-N-0101', 2, @ts_depto,                    @die, 35, 0, 0, 'planificada', N'SYNC-TEST-A22 v2', @c, @staff);

EXEC @rc = sync.sp_merge_production_orders @source_depto_id = 1, @force_central_override = 1,
     @orders_merged = @merged OUTPUT, @orders_lost_to_central = @lost OUTPUT;
IF @rc <> 0 OR @merged <> 1 OR @lost <> 0
    THROW 60260, N'T6: lote con 2 versiones debia aplicar exactamente 1.', 1;
IF (SELECT COUNT(*) FROM production.production_orders WHERE po_number = 'SYNCT-N-0101') <> 1
    THROW 60261, N'T6: el po superseded duplico filas en central.', 1;
IF (SELECT quantity_ordered FROM production.production_orders WHERE po_number = 'SYNCT-N-0101') <> 35
    THROW 60262, N'T6: no se aplico la version mas reciente (v2).', 1;
IF (SELECT merge_action FROM sync.production_orders_inbound WHERE po_id = @dup_po AND row_version = 1) <> 'SKIPPED_SUPERSEDED'
    THROW 60263, N'T6: la version antigua no quedo SKIPPED_SUPERSEDED.', 1;
PRINT 'PASS T6: version antigua SKIPPED_SUPERSEDED, se aplica solo la mas reciente';

-- ======================= T7: conflicto de identidad po_number => THROW 51022
INSERT INTO sync.production_orders_inbound
    (source_depto_id, po_id, po_number, row_version, depto_modified_at, die_id,
     quantity_ordered, quantity_produced, quantity_scrap, status, notes, company_id, created_by)
VALUES (7, NEWID(), 'SYNCT-C-0001', 1, @ts_depto, @die, 10, 0, 0, 'planificada', N'SYNC-TEST-A22 conflicto', @c, @staff);

DECLARE @err INT = 0;
BEGIN TRY
    EXEC sync.sp_merge_production_orders @source_depto_id = 7, @force_central_override = 1,
         @orders_merged = @merged OUTPUT, @orders_lost_to_central = @lost OUTPUT;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER();
END CATCH
IF @err <> 51022 THROW 60270, N'T7: se esperaba THROW 51022 (identidad po_number).', 1;
IF EXISTS (SELECT 1 FROM sync.production_orders_inbound WHERE source_depto_id = 7 AND processed_at IS NOT NULL)
    THROW 60271, N'T7: el lote en conflicto debia quedar PENDING.', 1;
IF NOT EXISTS (SELECT 1 FROM audit.audit_ledger WHERE action = 'SYNC_PO_MERGE_FAILED' AND [timestamp] >= @run_start)
    THROW 60272, N'T7: falta evento SYNC_PO_MERGE_FAILED.', 1;
DELETE FROM sync.production_orders_inbound WHERE source_depto_id = 7;  -- retirar poison para siguientes fases
PRINT 'PASS T7: po_number duplicado => THROW 51022, lote PENDING, evento FAILED auditado';

-- ============================ T8: FK invalida (die_id) => THROW 51023 + rollback
DECLARE @pre_t8 INT = (SELECT COUNT(*) FROM production.production_orders WHERE po_number LIKE 'SYNCT-%');
INSERT INTO sync.production_orders_inbound
    (source_depto_id, po_id, po_number, row_version, depto_modified_at, die_id,
     quantity_ordered, quantity_produced, quantity_scrap, status, notes, company_id, created_by)
VALUES (8, NEWID(), 'SYNCT-X-0001', 1, @ts_depto, NEWID(), 10, 0, 0, 'planificada', N'SYNC-TEST-A22 fk', @c, @staff);

SET @err = 0;
BEGIN TRY
    EXEC sync.sp_merge_production_orders @source_depto_id = 8, @force_central_override = 1,
         @orders_merged = @merged OUTPUT, @orders_lost_to_central = @lost OUTPUT;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER();
END CATCH
IF @err <> 51023 THROW 60280, N'T8: se esperaba THROW 51023 (FK die_id).', 1;
IF (SELECT COUNT(*) FROM production.production_orders WHERE po_number LIKE 'SYNCT-%') <> @pre_t8
    THROW 60281, N'T8: rollback NO atomico (PO fantasma en central).', 1;
IF EXISTS (SELECT 1 FROM sync.production_orders_inbound WHERE source_depto_id = 8 AND processed_at IS NOT NULL)
    THROW 60282, N'T8: el lote FK debia quedar PENDING.', 1;
IF (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_PO_MERGE_FAILED' AND [timestamp] >= @run_start) < 2
    THROW 60283, N'T8: falta segundo evento SYNC_PO_MERGE_FAILED.', 1;
DELETE FROM sync.production_orders_inbound WHERE source_depto_id = 8;
PRINT 'PASS T8: FK invalida => THROW 51023, rollback atomico, lote PENDING, evento FAILED';

-- ==================================================================== resumen
PRINT '--- A2.2 PERFORMANCE (ms) ---';
SELECT metric, ms, rows_processed FROM #perf ORDER BY metric;
PRINT 'A2.2: TODOS LOS ASSERTS PASSED (test concurrente: ver A2_2_concurrent_run.sh)';
GO
