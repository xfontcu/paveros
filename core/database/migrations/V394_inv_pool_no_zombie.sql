/*
================================================================================
  PaverOS - Migracion V394 - INV-POOL-NO-ZOMBIE (observabilidad pool)
================================================================================
  Numero:      V394
  Nombre:      inv_pool_no_zombie
  Fecha:       2026-05-20
  Autores:     Opus + Concilio (CISO/QA) - hilo #15 autonomo
  ADR:         ADR-011 (pool watchdog + observabilidad event_worker)

  Contexto:
    Sesion 2026-05-20 detecto leak de conexiones BD por threads zombie de
    asyncio.to_thread() en event_worker.py. 206 errors acumulados, pool
    exhausto, todos los endpoints REST con timeout. Causa raiz: cur.execute
    se cuelga >45s, asyncio abandona el await, thread sigue vivo con conn
    abierta para siempre.

    Soluciones aplicadas (ADR-011):
    - Pool watchdog (worker asincrono) libera slots zombie cada 30s.
    - Diagnostico SQL (sys.dm_exec_requests) en timeout para entender causa.
    - Esta migracion: invariante BD que detecta el sintoma desde la BD.

  Que comprueba INV-POOL-NO-ZOMBIE:
    Numero de sesiones SQL Server activas que llevan >300s ejecutando una
    request (potencial leak desde un cliente que se cuelga).

    Umbral: 300s (5 minutos). Si una request lleva 5+ minutos activa
    significa o un thread zombie o un proceso humano muy lento. En ambos
    casos vale la pena alertar (lleno: HITL revisar).

  Verification query:
    SELECT COUNT(*) FROM sys.dm_exec_requests r
    JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id
    WHERE s.is_user_process = 1
      AND r.session_id <> @@SPID
      AND r.total_elapsed_time > 300000;  -- 5 min en ms

  Mini-dictamen Concilio:
    - CISO: alerta proactiva permite cortar el leak antes de exhaustar pool
    - QA: observabilidad imprescindible para diagnosticar futuros incidentes
    - Arquitecto BD: usa solo DMVs estandar, 0 impacto rendimiento
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V394 inicio';

    -- 1. INSERT invariante (idempotente)
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-POOL-NO-ZOMB')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity,
             is_active, created_at)
        VALUES
            ('INV-POOL-NO-ZOMB',
             N'Sin sesiones SQL bloqueadas mas de 5 minutos',
             N'ADR-011 (2026-05-20): observabilidad pool de conexiones. Detecta sesiones SQL Server activas >300s desde un cliente, sintoma tipico de thread zombie de asyncio.to_thread() en backend (event_worker leak). Si hay sesiones bloqueadas tanto tiempo, pool watchdog debio haber actuado o hay deadlock real. Violacion = alerta para investigar.',
             'arquitectura',
             N'§ADR-011',
             N'ADR-011 - Pool watchdog + observabilidad',
             N'app.workers.pool_watchdog (Python) + sp_check_all_invariants (BD)',
             N'SELECT COUNT(*) FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id WHERE s.is_user_process = 1 AND r.session_id <> @@SPID AND r.total_elapsed_time > 300000',
             'high',
             1,
             SYSDATETIME());
        PRINT '   [OK] INSERT business_invariants INV-POOL-NO-ZOMB';
    END
    ELSE PRINT '   [SKIP] INV-POOL-NO-ZOMB ya registrado';

    -- 2. Smoke conceptual: verificar count actual de sesiones bloqueadas >5 min
    DECLARE @bloqueadas INT;
    SELECT @bloqueadas = COUNT(*)
    FROM sys.dm_exec_requests r
    JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id
    WHERE s.is_user_process = 1
      AND r.session_id <> @@SPID
      AND r.total_elapsed_time > 300000;
    PRINT '   [INFO] Sesiones SQL bloqueadas >5min actualmente: ' + CAST(@bloqueadas AS VARCHAR(10));

    -- 3. Registrar V394
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V394%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('394',
             'V394_inv_pool_no_zombie.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V394_inv_pool_no_zombie_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V394 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V394 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V394 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
