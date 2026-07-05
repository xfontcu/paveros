-- ============================================================================
-- A2_2_concurrent_session.sql — SEMANA 2 / EQUIPO A / A2.2 (sesion concurrente)
-- Invocado por A2_2_concurrent_run.sh con:
--   sqlcmd -I -b -v DEPTO=<id> STAGMS=<millis> -i A2_2_concurrent_session.sql
-- STAGMS se pasa como entero (sqlcmd ODBC no admite ':' en valores -v);
-- el WAITFOR DELAY se construye aqui. Cada sesion mergea SU depto
-- (aislamiento SERIALIZABLE dentro del proc).
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @m INT, @l INT, @rc INT, @t0 DATETIME2(7);
DECLARE @delay CHAR(12) = CONCAT('00:00:00.', RIGHT('000' + CONVERT(VARCHAR(3), $(STAGMS)), 3));
WAITFOR DELAY @delay;
SET @t0 = SYSUTCDATETIME();
EXEC @rc = sync.sp_merge_production_orders
     @source_depto_id = $(DEPTO), @force_central_override = 1,
     @orders_merged = @m OUTPUT, @orders_lost_to_central = @l OUTPUT;
PRINT CONCAT('SESSION depto=$(DEPTO) rc=', @rc, ' merged=', @m, ' lost=', @l,
             ' ms=', DATEDIFF(MILLISECOND, @t0, SYSUTCDATETIME()));
IF @rc <> 0 OR @m <> 8 OR @l <> 0
    THROW 60290, N'Sesion concurrente: resultado inesperado (se esperaba merged=8, lost=0).', 1;
