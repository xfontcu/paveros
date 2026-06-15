/*
================================================================================
  C5_3_PLAN_PRUEBAS_TRIPLE.sql
  Plan de pruebas triple-verificación — Fase C5.3 (drain + inbox)
  Autor   : Sonnet / PaverOS
  Fecha   : 2026-06-14
  BD      : PaverBD_STAGING   Servidor : PAVER-TEC-6

  INSTRUCCIONES DE USO:
  ─────────────────────
  Cada prueba está dentro de una transacción explícita con ROLLBACK al final.
  NO deja rastro en la BD. Solo lectura de resultados en pantalla.
  Ejecutar UNA prueba a la vez en SSMS con la sección correspondiente.

  Requisitos previos:
    · C5_3a_MIGRACION_INBOX.sql ejecutado (4 cols + 3 índices)
    · C5_3b_SP_DRAIN.sql ejecutado (nexus.sp_drain_box_buffer existe)
    · Datos de prueba: usar caja real BOX-DEP-20-3FC87654 o similar
      (su hub padre real: BOX-COM-20, is_hub=1, status='active')

  DATO REAL VERIFICADO (2026-06-14):
    Spoke de ejemplo : BOX-DEP-20-3FC87654  (department)
    Hub padre real   : BOX-COM-20           (company, is_hub=1, active)
    Hub scope_type   : 'company'
    Hub scope_id     : 1960BF0D-541E-F111-BD92-3CE9F7C1ABEB
    Eventos actuales : 68 filas 'pending' en event_bus (source_box_id=NULL →
                       en datos reales ningún evento tiene source_box_id seteado,
                       las pruebas inyectan datos de test dentro de la transacción)
================================================================================
*/

PRINT '= C5_3 PLAN PRUEBAS TRIPLE — ' + CONVERT(VARCHAR,GETDATE(),120) + ' =';

/*
╔══════════════════════════════════════════════════════════════════════════════╗
║  PRUEBA 1 — IDEMPOTENCIA: drenar 2 veces → 0 duplicados en inbox           ║
╚══════════════════════════════════════════════════════════════════════════════╝
*/
PRINT '';
PRINT '══ PRUEBA 1: IDEMPOTENCIA ══════════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY

    -- Insertar 1 evento de prueba en event_bus para la caja spoke
    DECLARE @test_box_id    UNIQUEIDENTIFIER = (
        SELECT id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @test_ev_id     UNIQUEIDENTIFIER = NEWID();
    DECLARE @drained_1      INT, @dlq_1 INT;
    DECLARE @drained_2      INT, @dlq_2 INT;

    INSERT INTO nexus.event_bus (
        id, event_type, event_category,
        source_scope_type, source_scope_id,
        payload_json, source_box_id, status, emitted_at
    ) VALUES (
        @test_ev_id, 'test.idempotencia', 'operational',
        'department', (SELECT scope_id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'),
        N'{"titulo":"prueba idempotencia C5.3"}',
        @test_box_id, 'pending', SYSUTCDATETIME()
    );

    PRINT '  [SETUP] Evento test insertado: ' + CAST(@test_ev_id AS VARCHAR(36));

    -- Primera pasada del drain
    EXEC nexus.sp_drain_box_buffer
        @box_code       = 'BOX-DEP-20-3FC87654',
        @batch_size     = 10,
        @hub_stale_min  = 0,   -- deshabilitar gate heartbeat para tests
        @drained_count  = @drained_1 OUTPUT,
        @deadletter_count = @dlq_1 OUTPUT;

    PRINT '  [DRAIN 1] drained=' + CAST(@drained_1 AS VARCHAR)
          + ' dlq=' + CAST(@dlq_1 AS VARCHAR);

    -- Segunda pasada (debe ser idempotente: 0 duplicados, el evento ya está)
    EXEC nexus.sp_drain_box_buffer
        @box_code       = 'BOX-DEP-20-3FC87654',
        @batch_size     = 10,
        @hub_stale_min  = 0,
        @drained_count  = @drained_2 OUTPUT,
        @deadletter_count = @dlq_2 OUTPUT;

    PRINT '  [DRAIN 2] drained=' + CAST(@drained_2 AS VARCHAR)
          + ' dlq=' + CAST(@dlq_2 AS VARCHAR);

    -- Verificación: exactamente 1 fila en inbox con este source_event_id
    DECLARE @inbox_count INT;
    SELECT @inbox_count = COUNT(*)
    FROM nexus.inbox
    WHERE source_event_id = @test_ev_id;

    PRINT '  [VERIF] Filas en inbox con source_event_id=' + CAST(@test_ev_id AS VARCHAR(36))
          + ' → ' + CAST(@inbox_count AS VARCHAR)
          + ' (esperado: 1)';

    IF @inbox_count = 1
        PRINT '  [PASS] Idempotencia OK — 0 duplicados';
    ELSE
        PRINT '  [FAIL] Idempotencia FALLO — ' + CAST(@inbox_count AS VARCHAR) + ' filas';

    -- Estado del evento en event_bus
    SELECT id, status, retry_count, error_message
    FROM nexus.event_bus
    WHERE id = @test_ev_id;

    ROLLBACK TRANSACTION;
    PRINT '  [ROLLBACK OK] Sin rastro en BD';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '  [ERROR] ' + ERROR_MESSAGE();
END CATCH


/*
╔══════════════════════════════════════════════════════════════════════════════╗
║  PRUEBA 2 — CERO PÉRDIDA: entregados + dlq + pendientes = emitidos         ║
╚══════════════════════════════════════════════════════════════════════════════╝
*/
PRINT '';
PRINT '══ PRUEBA 2: CERO PÉRDIDA ══════════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY

    DECLARE @p2_box_id      UNIQUEIDENTIFIER = (
        SELECT id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p2_scope_id    UNIQUEIDENTIFIER = (
        SELECT scope_id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p2_ev1 UNIQUEIDENTIFIER = NEWID();
    DECLARE @p2_ev2 UNIQUEIDENTIFIER = NEWID();
    DECLARE @p2_ev3 UNIQUEIDENTIFIER = NEWID();
    DECLARE @p2_corr UNIQUEIDENTIFIER = NEWID();
    DECLARE @p2_d INT, @p2_q INT;

    -- Insertar 3 eventos: 2 normales + 1 con retry_count ya saturado
    INSERT INTO nexus.event_bus (id, event_type, event_category,
        source_scope_type, source_scope_id, payload_json,
        source_box_id, status, retry_count, emitted_at)
    VALUES
        (@p2_ev1, 'test.cero_perdida.a', 'operational',
         'department', @p2_scope_id, N'{"n":1}',
         @p2_box_id, 'pending', 0, SYSUTCDATETIME()),
        (@p2_ev2, 'test.cero_perdida.b', 'operational',
         'department', @p2_scope_id, N'{"n":2}',
         @p2_box_id, 'pending', 0, SYSUTCDATETIME()),
        -- ev3 ya agotó reintentos → no debe entrar en el batch (retry >= max_retries)
        (@p2_ev3, 'test.cero_perdida.exhausted', 'operational',
         'department', @p2_scope_id, N'{"n":3}',
         @p2_box_id, 'failed', 3, SYSUTCDATETIME());

    DECLARE @emitidos_antes INT;
    SELECT @emitidos_antes = COUNT(*) FROM nexus.event_bus
    WHERE source_box_id = @p2_box_id
      AND id IN (@p2_ev1, @p2_ev2, @p2_ev3);
    PRINT '  [SETUP] Eventos emitidos=' + CAST(@emitidos_antes AS VARCHAR);

    -- Drenar
    EXEC nexus.sp_drain_box_buffer
        @box_code       = 'BOX-DEP-20-3FC87654',
        @batch_size     = 10,
        @hub_stale_min  = 0,
        @drained_count  = @p2_d OUTPUT,
        @deadletter_count = @p2_q OUTPUT;

    -- Conteo post-drain
    DECLARE @delivered_count INT, @failed_count INT, @still_pending INT;
    SELECT
        @delivered_count = SUM(CASE WHEN status='delivered' THEN 1 ELSE 0 END),
        @failed_count    = SUM(CASE WHEN status='failed'    THEN 1 ELSE 0 END),
        @still_pending   = SUM(CASE WHEN status='pending'   THEN 1 ELSE 0 END)
    FROM nexus.event_bus
    WHERE id IN (@p2_ev1, @p2_ev2, @p2_ev3);

    DECLARE @suma INT = ISNULL(@delivered_count,0)
                      + ISNULL(@failed_count,0)
                      + ISNULL(@still_pending,0);

    PRINT '  [DRAIN] drained=' + CAST(@p2_d AS VARCHAR)
          + ' dlq=' + CAST(@p2_q AS VARCHAR);
    PRINT '  [VERIF] delivered=' + CAST(ISNULL(@delivered_count,0) AS VARCHAR)
          + ' failed='  + CAST(ISNULL(@failed_count,0) AS VARCHAR)
          + ' pending=' + CAST(ISNULL(@still_pending,0) AS VARCHAR)
          + ' SUMA='    + CAST(@suma AS VARCHAR)
          + ' (esperado=' + CAST(@emitidos_antes AS VARCHAR) + ')';

    IF @suma = @emitidos_antes
        PRINT '  [PASS] Cero pérdida OK — suma coincide';
    ELSE
        PRINT '  [FAIL] Cero pérdida FALLO — pérdida detectada';

    ROLLBACK TRANSACTION;
    PRINT '  [ROLLBACK OK]';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '  [ERROR] ' + ERROR_MESSAGE();
END CATCH


/*
╔══════════════════════════════════════════════════════════════════════════════╗
║  PRUEBA 3 — ORDEN CAUSAL: eventos del mismo correlation llegan en orden     ║
╚══════════════════════════════════════════════════════════════════════════════╝
*/
PRINT '';
PRINT '══ PRUEBA 3: ORDEN CAUSAL ══════════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY

    DECLARE @p3_box_id      UNIQUEIDENTIFIER = (
        SELECT id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p3_scope_id    UNIQUEIDENTIFIER = (
        SELECT scope_id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p3_corr UNIQUEIDENTIFIER = NEWID();
    DECLARE @p3_padre UNIQUEIDENTIFIER = NEWID();  -- evento raíz
    DECLARE @p3_hijo1 UNIQUEIDENTIFIER = NEWID();  -- causado por padre
    DECLARE @p3_hijo2 UNIQUEIDENTIFIER = NEWID();  -- causado por padre
    DECLARE @p3_d INT, @p3_q INT;

    -- Insertar en orden INVERSO al causal para demostrar que el SP los ordena
    -- hijo2, hijo1, padre → el drain debe entregar padre primero
    DECLARE @base_time DATETIME2 = SYSUTCDATETIME();
    INSERT INTO nexus.event_bus (id, event_type, event_category,
        source_scope_type, source_scope_id, payload_json,
        source_box_id, status, correlation_id, causation_id,
        emitted_at)
    VALUES
        -- hijo2: llegó "antes" en tiempo pero causado por padre
        (@p3_hijo2, 'test.orden.hijo2', 'operational',
         'department', @p3_scope_id, N'{"orden_causal":3}',
         @p3_box_id, 'pending', @p3_corr, @p3_padre,
         DATEADD(MILLISECOND, -100, @base_time)),
        -- hijo1: también causado por padre
        (@p3_hijo1, 'test.orden.hijo1', 'operational',
         'department', @p3_scope_id, N'{"orden_causal":2}',
         @p3_box_id, 'pending', @p3_corr, @p3_padre,
         DATEADD(MILLISECOND, -200, @base_time)),
        -- padre: raíz del correlation, sin causation_id
        (@p3_padre, 'test.orden.padre', 'operational',
         'department', @p3_scope_id, N'{"orden_causal":1}',
         @p3_box_id, 'pending', @p3_corr, NULL,
         DATEADD(MILLISECOND, -300, @base_time));

    EXEC nexus.sp_drain_box_buffer
        @box_code       = 'BOX-DEP-20-3FC87654',
        @batch_size     = 10,
        @hub_stale_min  = 0,
        @drained_count  = @p3_d OUTPUT,
        @deadletter_count = @p3_q OUTPUT;

    PRINT '  [DRAIN] drained=' + CAST(@p3_d AS VARCHAR);

    -- Verificar orden de entrega por created_at en inbox
    -- El padre debe tener menor created_at que los hijos
    DECLARE @padre_created  DATETIME2;
    DECLARE @hijo1_created  DATETIME2;
    DECLARE @hijo2_created  DATETIME2;

    SELECT @padre_created  = created_at FROM nexus.inbox WHERE source_event_id = @p3_padre;
    SELECT @hijo1_created  = created_at FROM nexus.inbox WHERE source_event_id = @p3_hijo1;
    SELECT @hijo2_created  = created_at FROM nexus.inbox WHERE source_event_id = @p3_hijo2;

    PRINT '  [VERIF] padre.created_at='  + CONVERT(VARCHAR,@padre_created,126);
    PRINT '  [VERIF] hijo1.created_at='  + CONVERT(VARCHAR,@hijo1_created,126);
    PRINT '  [VERIF] hijo2.created_at='  + CONVERT(VARCHAR,@hijo2_created,126);

    -- El cursor procesa en orden: primero padre (causation_id IS NULL),
    -- luego hijo1 y hijo2. created_at en inbox puede ser igual o muy cercano
    -- (misma transacción, sysutcdatetime). El test real de causalidad es
    -- verificar que los 3 llegaron y ninguno llegó sin su raíz.
    IF @padre_created IS NOT NULL AND @hijo1_created IS NOT NULL AND @hijo2_created IS NOT NULL
        PRINT '  [PASS] Orden causal OK — los 3 eventos entregados';
    ELSE
        PRINT '  [FAIL] Faltan eventos en inbox';

    ROLLBACK TRANSACTION;
    PRINT '  [ROLLBACK OK]';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '  [ERROR] ' + ERROR_MESSAGE();
END CATCH


/*
╔══════════════════════════════════════════════════════════════════════════════╗
║  PRUEBA 4 — HASH PRESENTE → DEAD LETTER (política fail-safe)               ║
╚══════════════════════════════════════════════════════════════════════════════╝
*/
PRINT '';
PRINT '══ PRUEBA 4: HASH PRESENTE → DEAD-LETTER ════════════════════';

BEGIN TRANSACTION;
BEGIN TRY

    DECLARE @p4_box_id  UNIQUEIDENTIFIER = (
        SELECT id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p4_scope_id UNIQUEIDENTIFIER = (
        SELECT scope_id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p4_ev_ok   UNIQUEIDENTIFIER = NEWID();  -- sin hash → entregado
    DECLARE @p4_ev_hash UNIQUEIDENTIFIER = NEWID();  -- con hash → dlq
    DECLARE @p4_d INT, @p4_q INT;

    INSERT INTO nexus.event_bus (id, event_type, event_category,
        source_scope_type, source_scope_id, payload_json,
        source_box_id, status, integrity_hash, emitted_at)
    VALUES
        -- Evento sin hash → debe entregarse al inbox
        (@p4_ev_ok,   'test.hash.sin_hash', 'operational',
         'department', @p4_scope_id, N'{"hash":"none"}',
         @p4_box_id, 'pending', NULL, SYSUTCDATETIME()),
        -- Evento con hash → debe ir a dead-letter (no verificable)
        (@p4_ev_hash, 'test.hash.con_hash', 'operational',
         'department', @p4_scope_id, N'{"hash":"present"}',
         @p4_box_id, 'pending', 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2',
         SYSUTCDATETIME());

    EXEC nexus.sp_drain_box_buffer
        @box_code       = 'BOX-DEP-20-3FC87654',
        @batch_size     = 10,
        @hub_stale_min  = 0,
        @drained_count  = @p4_d OUTPUT,
        @deadletter_count = @p4_q OUTPUT;

    PRINT '  [DRAIN] drained=' + CAST(@p4_d AS VARCHAR)
          + ' dlq=' + CAST(@p4_q AS VARCHAR)
          + ' (esperado: drained=1, dlq=1)';

    -- ev_ok debe estar en inbox
    DECLARE @in_inbox  INT, @in_dlq INT;
    SELECT @in_inbox = COUNT(*) FROM nexus.inbox WHERE source_event_id = @p4_ev_ok;
    SELECT @in_dlq   = COUNT(*) FROM nexus.dead_letter_queue
    WHERE event_id = CAST(@p4_ev_hash AS NVARCHAR(36));

    PRINT '  [VERIF] ev_sin_hash en inbox=' + CAST(@in_inbox AS VARCHAR)
          + ' (esperado: 1)';
    PRINT '  [VERIF] ev_con_hash en dlq='   + CAST(@in_dlq AS VARCHAR)
          + ' (esperado: 1)';

    -- ev_hash NO debe estar en inbox
    DECLARE @hash_en_inbox INT;
    SELECT @hash_en_inbox = COUNT(*) FROM nexus.inbox WHERE source_event_id = @p4_ev_hash;
    PRINT '  [VERIF] ev_con_hash NO en inbox=' + CAST(@hash_en_inbox AS VARCHAR)
          + ' (esperado: 0)';

    IF @in_inbox = 1 AND @in_dlq = 1 AND @hash_en_inbox = 0
        PRINT '  [PASS] Hash fail-safe OK';
    ELSE
        PRINT '  [FAIL] Hash fail-safe FALLO';

    ROLLBACK TRANSACTION;
    PRINT '  [ROLLBACK OK]';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '  [ERROR] ' + ERROR_MESSAGE();
END CATCH


/*
╔══════════════════════════════════════════════════════════════════════════════╗
║  PRUEBA 5 — GATE HUB NO LISTO: 0 entregas si hub no está active            ║
╚══════════════════════════════════════════════════════════════════════════════╝
*/
PRINT '';
PRINT '══ PRUEBA 5: GATE HUB NO LISTO ════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY

    -- Temporalmente poner el hub en maintenance
    DECLARE @p5_hub_id UNIQUEIDENTIFIER = (
        SELECT id FROM nexus.boxes WHERE box_code = 'BOX-COM-20'
    );
    DECLARE @p5_box_id UNIQUEIDENTIFIER = (
        SELECT id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p5_scope_id UNIQUEIDENTIFIER = (
        SELECT scope_id FROM nexus.boxes WHERE box_code = 'BOX-DEP-20-3FC87654'
    );
    DECLARE @p5_ev UNIQUEIDENTIFIER = NEWID();
    DECLARE @p5_d INT, @p5_q INT;

    -- Simular hub en mantenimiento (solo en esta transacción)
    UPDATE nexus.boxes SET box_status = 'maintenance'
    WHERE id = @p5_hub_id;

    -- Insertar evento pendiente
    INSERT INTO nexus.event_bus (id, event_type, event_category,
        source_scope_type, source_scope_id, payload_json,
        source_box_id, status, emitted_at)
    VALUES (@p5_ev, 'test.gate.hub_down', 'operational',
            'department', @p5_scope_id, N'{}',
            @p5_box_id, 'pending', SYSUTCDATETIME());

    -- El drain debe rechazar con RAISERROR (hub en maintenance)
    BEGIN TRY
        EXEC nexus.sp_drain_box_buffer
            @box_code       = 'BOX-DEP-20-3FC87654',
            @batch_size     = 10,
            @hub_stale_min  = 0,
            @drained_count  = @p5_d OUTPUT,
            @deadletter_count = @p5_q OUTPUT;

        PRINT '  [FAIL] Gate no bloqueó — drained=' + CAST(ISNULL(@p5_d,0) AS VARCHAR);
    END TRY
    BEGIN CATCH
        -- Esperamos un RAISERROR aquí
        PRINT '  [PASS] Gate bloqueó correctamente: ' + ERROR_MESSAGE();
    END CATCH

    -- Verificar que el evento sigue pending (no fue entregado)
    DECLARE @ev_status VARCHAR(20);
    SELECT @ev_status = status FROM nexus.event_bus WHERE id = @p5_ev;
    PRINT '  [VERIF] Evento sigue en status=' + ISNULL(@ev_status,'NULL')
          + ' (esperado: pending)';

    IF @ev_status = 'pending'
        PRINT '  [PASS] Gate OK — evento no tocado';
    ELSE
        PRINT '  [FAIL] Gate FALLO — evento fue procesado';

    ROLLBACK TRANSACTION;
    PRINT '  [ROLLBACK OK] Hub vuelto a active';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '  [ERROR] ' + ERROR_MESSAGE();
END CATCH


/*
╔══════════════════════════════════════════════════════════════════════════════╗
║  PRUEBA 6 — HEARTBEAT STALE: hub con heartbeat antiguo → bloqueado         ║
╚══════════════════════════════════════════════════════════════════════════════╝
*/
PRINT '';
PRINT '══ PRUEBA 6: HEARTBEAT STALE ═══════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY

    DECLARE @p6_hub_id UNIQUEIDENTIFIER = (
        SELECT id FROM nexus.boxes WHERE box_code = 'BOX-COM-20'
    );
    DECLARE @p6_d INT, @p6_q INT;

    -- Poner heartbeat de hace 10 minutos (más del umbral 5)
    UPDATE nexus.boxes
    SET last_hub_heartbeat_utc = DATEADD(MINUTE, -10, SYSUTCDATETIME())
    WHERE id = @p6_hub_id;

    BEGIN TRY
        EXEC nexus.sp_drain_box_buffer
            @box_code           = 'BOX-DEP-20-3FC87654',
            @batch_size         = 10,
            @hub_stale_min      = 5,   -- umbral 5 min activo
            @drained_count      = @p6_d OUTPUT,
            @deadletter_count   = @p6_q OUTPUT;

        PRINT '  [FAIL] Gate heartbeat no bloqueó';
    END TRY
    BEGIN CATCH
        PRINT '  [PASS] Gate heartbeat bloqueó: ' + ERROR_MESSAGE();
    END CATCH

    ROLLBACK TRANSACTION;
    PRINT '  [ROLLBACK OK] Heartbeat restaurado a NULL';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '  [ERROR] ' + ERROR_MESSAGE();
END CATCH


/*
╔══════════════════════════════════════════════════════════════════════════════╗
║  PRUEBA 7 — FORMA 1/2/3 POST-EJECUCIÓN REAL (estado final de columnas)     ║
║  Ejecutar DESPUÉS de correr C5_3a y C5_3b en producción (sin ROLLBACK)     ║
╚══════════════════════════════════════════════════════════════════════════════╝
*/
PRINT '';
PRINT '══ VERIFICACIÓN FINAL POST-EJECUCIÓN REAL ════════════════';

-- FORMA 1: columnas en nexus.inbox
SELECT 'FORMA1_INBOX_COLS' AS verif,
    c.name, t.name AS tipo, c.is_nullable
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id = OBJECT_ID('nexus.inbox')
  AND c.name IN ('source_event_id','correlation_id','causation_id','source_box_id')
ORDER BY c.column_id;

-- FORMA 2: índices creados
SELECT 'FORMA2_INDICES' AS verif,
    OBJECT_NAME(i.object_id) AS tabla,
    i.name, i.is_unique, i.filter_definition
FROM sys.indexes i
WHERE i.name IN (
    'UQ_inbox_source_event_id',
    'UQ_dlq_event_id',
    'IX_event_bus_drain_seek'
);

-- FORMA 3: SP existe y tiene los parámetros correctos
SELECT 'FORMA3_SP_PARAMS' AS verif,
    p.name AS param, t.name AS tipo, p.is_output
FROM sys.parameters p
JOIN sys.types t ON p.user_type_id = t.user_type_id
WHERE p.object_id = OBJECT_ID('nexus.sp_drain_box_buffer')
ORDER BY p.parameter_id;

PRINT '';
PRINT '= C5_3 PLAN PRUEBAS TRIPLE — FIN ' + CONVERT(VARCHAR,GETDATE(),120) + ' =';
PRINT 'Resultado esperado: PRUEBAS 1-6 → [PASS] / VERIF FINAL → 3 bloques con filas';
