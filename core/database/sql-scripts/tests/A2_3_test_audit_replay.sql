-- ============================================================================
-- A2_3_test_audit_replay.sql — SEMANA 2 / EQUIPO A / A2.3
-- Test integral de sync.sp_replay_audit_logs_to_central en PaverBD_STAGING
-- Ejecutar: sqlcmd -S <srv> -E -d PaverBD_STAGING -I -b -i A2_3_test_audit_replay.sql
-- Prerrequisito: A2_0_setup_deptos.sql
--
-- COBERTURA:
--   T1  Generacion de 2000 entradas con hash-chain valida (genesis 64 ceros;
--       current = SHA2_256(previous_hash + entry_data), formula identica al proc)
--   T2  Replay en 4 lotes de @batch_size=500 => 2000 REPLAYED, 0 fallos
--   T3  Continuidad de cadena verificada en central (LAG + genesis) y
--       sync_state.last_audit_hash = cabeza final
--   T4  Poison-pill: lote 2001..2200 con previous_hash corrupto en la entrada
--       #150 del lote (seq 2150) => RETURN 1, @integrity_failures=1, NADA
--       persistido (fail-closed), 2150 FAILED, resto PENDING_REPLAY
--   T5  Reparacion de la cadena en origen + re-replay => 200 REPLAYED
--   T6  @batch_size invalido => THROW 51033 | depto no registrado => THROW 51031
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @run_start DATETIME2(7) = SYSUTCDATETIME();

IF EXISTS (SELECT 1 FROM sync.audit_log_inbound WHERE source_depto_id = 3)
    THROW 60300, N'A2.3: ya existen entradas inbound del depto 3. Limpie antes de reejecutar.', 1;

CREATE TABLE #perf (metric VARCHAR(60) PRIMARY KEY, ms INT NOT NULL, rows_processed INT NOT NULL);

-- =================================== T1: generar 2000 entradas encadenadas
DECLARE @GENESIS CHAR(64) = REPLICATE('0', 64),
        @head    CHAR(64) = REPLICATE('0', 64),
        @s       INT = 1,
        @data    NVARCHAR(MAX);

WHILE @s <= 2000
BEGIN
    SET @data = (SELECT @s AS seq, 'maintenance.work_orders' AS [table], 'UPDATE' AS op,
                        3 AS depto, CONCAT('mock-A23-', @s) AS note
                 FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
    INSERT INTO sync.audit_log_inbound (source_depto_id, entry_seq, entry_data, previous_hash)
    VALUES (3, @s, @data, @head);
    -- Formula identica a la del procedimiento (hex mayusculas, estilo 2):
    SET @head = CONVERT(CHAR(64), HASHBYTES('SHA2_256', CONVERT(NVARCHAR(MAX), @head) + @data), 2);
    SET @s += 1;
END

IF (SELECT COUNT(*) FROM sync.audit_log_inbound WHERE source_depto_id = 3 AND status = 'PENDING_REPLAY') <> 2000
    THROW 60310, N'T1: no se generaron 2000 entradas PENDING_REPLAY.', 1;
PRINT 'PASS T1: 2000 entradas con hash-chain valida generadas (genesis 64 ceros)';

-- ============================================= T2: replay en 4 lotes de 500
DECLARE @replayed INT, @failures INT, @rc INT, @t0 DATETIME2(7), @lote INT = 1;
WHILE @lote <= 4
BEGIN
    SET @t0 = SYSUTCDATETIME();
    EXEC @rc = sync.sp_replay_audit_logs_to_central
         @source_depto_id = 3, @batch_size = 500,
         @entries_replayed = @replayed OUTPUT, @integrity_failures = @failures OUTPUT;
    INSERT INTO #perf VALUES (CONCAT('T2_replay_batch_', @lote, '_500'), DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 500);
    IF @rc <> 0 OR @replayed <> 500 OR @failures <> 0
        THROW 60320, N'T2: lote de replay no devolvio (rc=0, replayed=500, failures=0).', 1;
    SET @lote += 1;
END

IF (SELECT COUNT(*) FROM sync.audit_ledger_central WHERE source_depto_id = 3) <> 2000
    THROW 60321, N'T2: audit_ledger_central no tiene 2000 entradas.', 1;
IF (SELECT COUNT(*) FROM sync.audit_log_inbound WHERE source_depto_id = 3 AND status = 'REPLAYED') <> 2000
    THROW 60322, N'T2: inbound no quedo 2000 REPLAYED.', 1;
IF (SELECT COUNT(*) FROM audit.audit_ledger WHERE action = 'SYNC_AUDIT_REPLAY_COMPLETED' AND [timestamp] >= @run_start) <> 4
    THROW 60323, N'T2: se esperaban 4 eventos SYNC_AUDIT_REPLAY_COMPLETED.', 1;
PRINT 'PASS T2: 4 lotes x 500 => 2000 REPLAYED, 0 fallos, 4 eventos auditados';

-- ========================== T3: continuidad de cadena verificada en central
IF EXISTS (
    SELECT 1 FROM (
        SELECT previous_hash,
               LAG(current_hash) OVER (ORDER BY entry_seq) AS prev_chain
        FROM sync.audit_ledger_central
        WHERE source_depto_id = 3
    ) x
    WHERE x.previous_hash <> ISNULL(x.prev_chain, @GENESIS))
    THROW 60330, N'T3: discontinuidad en la cadena central (previous_hash <> hash anterior).', 1;
IF (SELECT last_audit_hash FROM sync.sync_state WHERE source_depto_id = 3)
   <> (SELECT current_hash FROM sync.audit_ledger_central WHERE source_depto_id = 3 AND entry_seq = 2000)
    THROW 60331, N'T3: sync_state.last_audit_hash no coincide con la cabeza de cadena.', 1;
IF (SELECT previous_hash FROM sync.audit_ledger_central WHERE source_depto_id = 3 AND entry_seq = 1) <> @GENESIS
    THROW 60332, N'T3: la primera entrada no arranca en genesis.', 1;
PRINT 'PASS T3: cadena continua (LAG verificado, 0 mismatches), last_audit_hash = cabeza';

-- ==================== T4: poison-pill en la entrada #150 del lote (seq 2150)
-- La cadena REAL continua correcta (los deptos calculan bien), pero la entrada
-- 2150 llega con previous_hash corrupto (poison-pill de transporte/origen).
DECLARE @true_prev_2150 CHAR(64);
SET @s = 2001;
WHILE @s <= 2200
BEGIN
    SET @data = (SELECT @s AS seq, 'maintenance.work_orders' AS [table], 'UPDATE' AS op,
                        3 AS depto, CONCAT('mock-A23-', @s) AS note
                 FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
    IF @s = 2150 SET @true_prev_2150 = @head;
    INSERT INTO sync.audit_log_inbound (source_depto_id, entry_seq, entry_data, previous_hash)
    VALUES (3, @s, @data, CASE WHEN @s = 2150 THEN REPLICATE('F', 64) ELSE @head END);
    SET @head = CONVERT(CHAR(64), HASHBYTES('SHA2_256', CONVERT(NVARCHAR(MAX), @head) + @data), 2);
    SET @s += 1;
END

SET @t0 = SYSUTCDATETIME();
EXEC @rc = sync.sp_replay_audit_logs_to_central
     @source_depto_id = 3, @batch_size = 500,
     @entries_replayed = @replayed OUTPUT, @integrity_failures = @failures OUTPUT;
INSERT INTO #perf VALUES ('T4_poison_pill_batch_200', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 200);

IF @rc <> 1 OR @failures <> 1 OR @replayed <> 0
    THROW 60340, N'T4: se esperaba (rc=1, integrity_failures=1, replayed=0).', 1;
IF (SELECT COUNT(*) FROM sync.audit_ledger_central WHERE source_depto_id = 3) <> 2000
    THROW 60341, N'T4: fail-closed roto — se persistieron entradas del lote envenenado.', 1;
IF (SELECT status FROM sync.audit_log_inbound WHERE source_depto_id = 3 AND entry_seq = 2150) <> 'FAILED'
   OR (SELECT failure_reason FROM sync.audit_log_inbound WHERE source_depto_id = 3 AND entry_seq = 2150)
      NOT LIKE 'HASH_CHAIN_MISMATCH%'
    THROW 60342, N'T4: la entrada 2150 no quedo FAILED con motivo HASH_CHAIN_MISMATCH.', 1;
IF (SELECT COUNT(*) FROM sync.audit_log_inbound
    WHERE source_depto_id = 3 AND entry_seq BETWEEN 2001 AND 2200 AND status = 'PENDING_REPLAY') <> 199
    THROW 60343, N'T4: las 199 entradas restantes debian permanecer PENDING_REPLAY.', 1;
IF NOT EXISTS (SELECT 1 FROM audit.audit_ledger
               WHERE action = 'SYNC_AUDIT_REPLAY_INTEGRITY_FAIL' AND [timestamp] >= @run_start)
    THROW 60344, N'T4: falta evento SYNC_AUDIT_REPLAY_INTEGRITY_FAIL.', 1;
IF (SELECT last_audit_hash FROM sync.sync_state WHERE source_depto_id = 3)
   <> (SELECT current_hash FROM sync.audit_ledger_central WHERE source_depto_id = 3 AND entry_seq = 2000)
    THROW 60345, N'T4: la cabeza de cadena cambio pese al fail-closed.', 1;
PRINT 'PASS T4: poison-pill seq 2150 => rc=1, lote entero descartado, 2150 FAILED, 199 PENDING';

-- ========================= T5: reparacion en origen + re-replay del lote
UPDATE sync.audit_log_inbound
SET previous_hash  = @true_prev_2150,
    status         = 'PENDING_REPLAY',
    failure_reason = NULL
WHERE source_depto_id = 3 AND entry_seq = 2150;

SET @t0 = SYSUTCDATETIME();
EXEC @rc = sync.sp_replay_audit_logs_to_central
     @source_depto_id = 3, @batch_size = 500,
     @entries_replayed = @replayed OUTPUT, @integrity_failures = @failures OUTPUT;
INSERT INTO #perf VALUES ('T5_replay_repaired_200', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()), 200);

IF @rc <> 0 OR @replayed <> 200 OR @failures <> 0
    THROW 60350, N'T5: el lote reparado debia reproducirse entero (200).', 1;
IF (SELECT COUNT(*) FROM sync.audit_ledger_central WHERE source_depto_id = 3) <> 2200
    THROW 60351, N'T5: central no quedo en 2200 entradas.', 1;
IF EXISTS (
    SELECT 1 FROM (
        SELECT previous_hash,
               LAG(current_hash) OVER (ORDER BY entry_seq) AS prev_chain
        FROM sync.audit_ledger_central
        WHERE source_depto_id = 3
    ) x
    WHERE x.previous_hash <> ISNULL(x.prev_chain, @GENESIS))
    THROW 60352, N'T5: la cadena 1..2200 no es continua tras la reparacion.', 1;
PRINT 'PASS T5: cadena reparada en origen => 200 REPLAYED, cadena 1..2200 continua';

-- ====================================== T6: validaciones de entrada del proc
DECLARE @err INT = 0;
BEGIN TRY
    EXEC sync.sp_replay_audit_logs_to_central @source_depto_id = 3, @batch_size = 0,
         @entries_replayed = @replayed OUTPUT, @integrity_failures = @failures OUTPUT;
END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
IF @err <> 51033 THROW 60360, N'T6: @batch_size=0 debia lanzar 51033.', 1;

SET @err = 0;
BEGIN TRY
    EXEC sync.sp_replay_audit_logs_to_central @source_depto_id = 998, @batch_size = 500,
         @entries_replayed = @replayed OUTPUT, @integrity_failures = @failures OUTPUT;
END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
IF @err <> 51031 THROW 60361, N'T6: depto no registrado debia lanzar 51031.', 1;
PRINT 'PASS T6: batch_size invalido => 51033; depto no registrado => 51031';

-- ==================================================================== resumen
PRINT '--- A2.3 PERFORMANCE (ms) ---';
SELECT metric, ms, rows_processed FROM #perf ORDER BY metric;
PRINT 'A2.3: TODOS LOS ASSERTS PASSED';
GO
