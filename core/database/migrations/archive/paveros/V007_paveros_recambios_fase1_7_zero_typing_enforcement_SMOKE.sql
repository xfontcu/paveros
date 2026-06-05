/*
================================================================================
  PaverOS — Migración V007 (Sprint 1.7) — SMOKE TEST (Post-deploy)
================================================================================
  Número:      V007 SMOKE
  Nombre:      paveros_recambios_fase1_7_zero_typing_enforcement_SMOKE
  Fecha:       2026-05-17
  Autores:     Opus (diseño casos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V001 SEED + V007 UP + V007 SEED ejecutados

  Batería de 8 tests:

    T01 — sp_request_master_data crea row en master_data_requests (status='pending')
    T02 — sp_resolve_master_data_request marca resolved + actualiza fecha
    T03 — sp_check_master_exists devuelve 1 si existe, 0 si no
    T04 — v_pending_master_requests muestra solo pendientes + calcula sla_breached
    T05 — sp_escalate_overdue_requests escala solicitud con SLA superado
    T06 — Workflow rejected: status='rejected' sin resolution_master_record_id
    T07 — 4 SPs existen en sys.procedures
    T08 — Vista v_pending_master_requests existe en sys.views

  Protocolo:
    - Cada test imprime PASS / FAIL en castellano
    - Al final: resumen total PASS/FAIL
    - Tests negativos usan BEGIN TRY/CATCH + ROLLBACK (no dejan datos sucios)
    - Tests de datos usan GUIDs de smoke test (prefijo 'dd00...')
    - Todos los datos de smoke se limpian al final (ROLLBACK o DELETE explícito)

  GUIDs fijos para smoke test V007:
    SMOKE_USER_ID:       'dd000001-dd00-dd00-dd00-dd0000000001'  (operario ficticio)
    SMOKE_RESOLVER_ID:   'dd000002-dd00-dd00-dd00-dd0000000002'  (responsable ficticio)
    SMOKE_RECORD_ID:     'dd000003-dd00-dd00-dd00-dd0000000003'  (registro maestro ficticio)
    SMOKE_OPERATION_ID:  'dd000004-dd00-dd00-dd00-dd0000000004'  (operación bloqueada ficticia)

  NORMA: Ejecutable múltiples veces sin efectos secundarios.
         Al finalizar, master_data_requests no debe tener filas de smoke.
================================================================================
*/

SET XACT_ABORT OFF;   -- OFF para que tests negativos no aborten el script
SET NOCOUNT ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS V007 SMOKE TEST — Sprint 1.7 — Zero-Typing Enforcement';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- Contadores globales
DECLARE @tests_total  INT = 0;
DECLARE @tests_pass   INT = 0;
DECLARE @tests_fail   INT = 0;

-- GUIDs fijos de smoke test
DECLARE @SMOKE_USER_ID      UNIQUEIDENTIFIER = 'dd000001-dd00-dd00-dd00-dd0000000001';
DECLARE @SMOKE_RESOLVER_ID  UNIQUEIDENTIFIER = 'dd000002-dd00-dd00-dd00-dd0000000002';
DECLARE @SMOKE_RECORD_ID    UNIQUEIDENTIFIER = 'dd000003-dd00-dd00-dd00-dd0000000003';
DECLARE @SMOKE_OPERATION_ID UNIQUEIDENTIFIER = 'dd000004-dd00-dd00-dd00-dd0000000004';

-- Limpieza previa (por si quedaron filas de una ejecución anterior fallida)
DELETE FROM master.master_data_requests
WHERE requested_by IN (
    'dd000001-dd00-dd00-dd00-dd0000000001',
    'dd000002-dd00-dd00-dd00-dd0000000002'
);
PRINT '[SMOKE] Limpieza previa de filas smoke completada.';
PRINT '';

-- ============================================================================
-- T07: 4 SPs existen en sys.procedures
-- (T07 y T08 antes de tests funcionales para fail rápido si UP no se ejecutó)
-- ============================================================================
PRINT '--- T07: 4 SPs de V007 existen en sys.procedures ---';

SET @tests_total += 1;

DECLARE @sps_encontrados INT = 0;

SELECT @sps_encontrados = COUNT(*)
FROM sys.procedures p
JOIN sys.schemas s ON p.schema_id = s.schema_id
WHERE s.name = 'master'
  AND p.name IN (
      'sp_request_master_data',
      'sp_resolve_master_data_request',
      'sp_check_master_exists',
      'sp_escalate_overdue_requests'
  );

IF @sps_encontrados = 4
BEGIN
    SET @tests_pass += 1;
    PRINT CONCAT('  [PASS] T07: ', @sps_encontrados, '/4 SPs de V007 encontrados en sys.procedures.');
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T07: Solo ', @sps_encontrados, '/4 SPs encontrados. Verificar V007 UP.');
END
PRINT '';

-- ============================================================================
-- T08: Vista v_pending_master_requests existe en sys.views
-- ============================================================================
PRINT '--- T08: Vista v_pending_master_requests existe en sys.views ---';

SET @tests_total += 1;

DECLARE @vista_existe INT = 0;

SELECT @vista_existe = COUNT(*)
FROM sys.views v
JOIN sys.schemas s ON v.schema_id = s.schema_id
WHERE s.name = 'master'
  AND v.name = 'v_pending_master_requests';

IF @vista_existe = 1
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T08: Vista master.v_pending_master_requests existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T08: Vista no encontrada. Verificar BLOQUE 4 de V007 UP.';
END
PRINT '';

-- ============================================================================
-- T01: sp_request_master_data crea row en master_data_requests con status='pending'
-- ============================================================================
PRINT '--- T01: sp_request_master_data crea solicitud pendiente ---';

SET @tests_total += 1;

DECLARE @t01_request_id  UNIQUEIDENTIFIER;
DECLARE @t01_row_count   INT = 0;
DECLARE @t01_status      NVARCHAR(20);

BEGIN TRY
    -- Ejecutar SP con tabla ficticia de smoke test
    EXEC master.sp_request_master_data
        @master_table_name    = 'master.manufacturers',
        @requested_value      = 'PROVEEDOR-SMOKE-TEST-V007',
        @requested_context    = N'{"test":"T01","sprint":"V007","motivo":"smoke_test_zero_typing"}',
        @requested_by         = @SMOKE_USER_ID,
        @blocked_operation_id = @SMOKE_OPERATION_ID;

    -- Verificar que se creó la fila con status='pending'
    SELECT
        @t01_row_count  = COUNT(*),
        @t01_status     = MAX(status)   -- MAX para extraer string de agregado
    FROM master.master_data_requests
    WHERE requested_by   = @SMOKE_USER_ID
      AND requested_value = 'PROVEEDOR-SMOKE-TEST-V007'
      AND status          = 'pending';

    IF @t01_row_count = 1 AND @t01_status = 'pending'
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T01: sp_request_master_data creo 1 fila con status=''pending''.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T01: Filas encontradas: ', @t01_row_count, ' | Status: ', ISNULL(@t01_status, 'NULL'));
    END
END TRY
BEGIN CATCH
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T01: Error al ejecutar SP — ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- T02: sp_resolve_master_data_request marca resolved + actualiza fecha
-- ============================================================================
PRINT '--- T02: sp_resolve_master_data_request marca solicitud como resolved ---';

SET @tests_total += 1;

DECLARE @t02_request_id      UNIQUEIDENTIFIER;
DECLARE @t02_resolved_count  INT = 0;
DECLARE @t02_resolved_at_ok  BIT = 0;

BEGIN TRY
    -- Crear una solicitud fresca para este test (diferente valor)
    EXEC master.sp_request_master_data
        @master_table_name = 'master.manufacturers',
        @requested_value   = 'PROVEEDOR-SMOKE-T02-RESOLVED',
        @requested_context = N'{"test":"T02"}',
        @requested_by      = @SMOKE_USER_ID;

    -- Obtener el request_id recién creado
    SELECT TOP 1
        @t02_request_id = request_id
    FROM master.master_data_requests
    WHERE requested_by   = @SMOKE_USER_ID
      AND requested_value = 'PROVEEDOR-SMOKE-T02-RESOLVED'
      AND status          = 'pending'
    ORDER BY requested_at DESC;

    IF @t02_request_id IS NULL
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] T02: No se pudo obtener request_id de la solicitud creada.';
    END
    ELSE
    BEGIN
        -- Resolver la solicitud
        EXEC master.sp_resolve_master_data_request
            @request_id                  = @t02_request_id,
            @resolved_by                 = @SMOKE_RESOLVER_ID,
            @resolution_master_record_id = @SMOKE_RECORD_ID,
            @status                      = 'resolved';

        -- Verificar que status='resolved' y resolved_at IS NOT NULL
        SELECT
            @t02_resolved_count = COUNT(*),
            @t02_resolved_at_ok = CASE WHEN MAX(resolved_at) IS NOT NULL THEN 1 ELSE 0 END
        FROM master.master_data_requests
        WHERE request_id = @t02_request_id
          AND status     = 'resolved'
          AND resolved_by = @SMOKE_RESOLVER_ID
          AND blocked_operation_resumed_at IS NOT NULL;   -- se debe rellenar en resolved

        IF @t02_resolved_count = 1 AND @t02_resolved_at_ok = 1
        BEGIN
            SET @tests_pass += 1;
            PRINT '  [PASS] T02: Solicitud marcada como resolved con resolved_at y resumed_at correctos.';
        END
        ELSE
        BEGIN
            SET @tests_fail += 1;
            PRINT CONCAT('  [FAIL] T02: resolved_count=', @t02_resolved_count, ' | resolved_at_ok=', @t02_resolved_at_ok);
        END
    END
END TRY
BEGIN CATCH
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T02: Error — ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- T03: sp_check_master_exists devuelve 1 si existe, 0 si no
-- ============================================================================
PRINT '--- T03: sp_check_master_exists retorna 1/0 correctamente ---';

SET @tests_total += 1;

DECLARE @t03_exists_should_be_1  BIT = NULL;
DECLARE @t03_exists_should_be_0  BIT = NULL;
DECLARE @t03_ok                  BIT = 0;

BEGIN TRY
    -- Caso A: valor que SÍ existe (tabla notification_routes tiene rutas cargadas)
    EXEC master.sp_check_master_exists
        @master_table_name = 'master.notification_routes',
        @lookup_column     = 'master_table_name',
        @lookup_value      = 'master.manufacturers',
        @exists            = @t03_exists_should_be_1 OUTPUT;

    -- Caso B: valor que NO existe
    EXEC master.sp_check_master_exists
        @master_table_name = 'master.notification_routes',
        @lookup_column     = 'master_table_name',
        @lookup_value      = 'tabla.que.no.existe.jamas',
        @exists            = @t03_exists_should_be_0 OUTPUT;

    IF @t03_exists_should_be_1 = 1 AND @t03_exists_should_be_0 = 0
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T03: sp_check_master_exists retorna 1 para valor existente y 0 para inexistente.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T03: existente=', ISNULL(CAST(@t03_exists_should_be_1 AS NVARCHAR), 'NULL'),
                     ' (esperado 1) | inexistente=', ISNULL(CAST(@t03_exists_should_be_0 AS NVARCHAR), 'NULL'),
                     ' (esperado 0)');
    END
END TRY
BEGIN CATCH
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T03: Error — ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- T04: v_pending_master_requests muestra solo pendientes + calcula sla_breached
-- ============================================================================
PRINT '--- T04: vista v_pending_master_requests muestra pendientes y calcula sla_breached ---';

SET @tests_total += 1;

DECLARE @t04_pending_count     INT = 0;
DECLARE @t04_sla_breached_null INT = 0;  -- filas con sla_breached IS NOT NULL (tiene ruta)

BEGIN TRY
    -- La solicitud de T01 debería estar pendiente aún
    -- Contar pendientes de smoke test
    SELECT @t04_pending_count = COUNT(*)
    FROM master.v_pending_master_requests
    WHERE requested_by = @SMOKE_USER_ID
      AND status = 'pending';

    -- Contar filas donde sla_breached NO es NULL (tienen ruta configurada)
    SELECT @t04_sla_breached_null = COUNT(*)
    FROM master.v_pending_master_requests
    WHERE requested_by    = @SMOKE_USER_ID
      AND status          = 'pending'
      AND sla_breached IS NOT NULL;   -- tienen ruta configurada (master.manufacturers sí tiene)

    IF @t04_pending_count >= 1 AND @t04_sla_breached_null >= 1
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T04: Vista muestra ', @t04_pending_count,
                     ' solicitudes pendientes del smoke. sla_breached calculado para ',
                     @t04_sla_breached_null, ' solicitudes con ruta.');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T04: pending_count=', @t04_pending_count,
                     ' (esperado >=1) | con_sla=', @t04_sla_breached_null,
                     ' (esperado >=1). Verificar T01 y rutas notification.');
    END
END TRY
BEGIN CATCH
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T04: Error consultando vista — ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- T05: sp_escalate_overdue_requests escala solicitud con SLA superado
-- Inserta una solicitud con requested_at en el pasado (1 hora atrás)
-- para simular SLA superado, luego ejecuta el SP y verifica escalado.
-- ============================================================================
PRINT '--- T05: sp_escalate_overdue_requests escala solicitudes con SLA superado ---';

SET @tests_total += 1;

DECLARE @t05_request_id       UNIQUEIDENTIFIER = NEWID();
DECLARE @t05_escaladas        INT = 0;
DECLARE @t05_status_after     NVARCHAR(20);

BEGIN TRY
    -- Insertar solicitud con requested_at = 1 hora atrás
    -- Usar una tabla con SLA 15 min (master.event_types) → garantizado como superado
    INSERT INTO master.master_data_requests (
        request_id,
        master_table_name,
        requested_value,
        requested_context,
        requested_by,
        requested_at,
        status,
        blocked_operation_id
    )
    VALUES (
        @t05_request_id,
        'master.event_types',                           -- tiene SLA 15 min en V001 SEED
        'EVENTO-SMOKE-T05-OVERDUE',
        N'{"test":"T05","smoke":"overdue_sla"}',
        @SMOKE_USER_ID,
        DATEADD(MINUTE, -70, SYSUTCDATETIME()),         -- 70 min atrás = SLA 15 min superado
        'pending',
        NULL
    );

    -- Ejecutar escalado
    EXEC master.sp_escalate_overdue_requests;

    -- Verificar que la solicitud fue escalada
    SELECT @t05_status_after = status
    FROM master.master_data_requests
    WHERE request_id = @t05_request_id;

    IF @t05_status_after = 'escalated'
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T05: Solicitud con SLA superado marcada como ''escalated'' correctamente.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T05: Status esperado ''escalated'', obtenido ''',
                     ISNULL(@t05_status_after, 'NULL'), '''. ',
                     'Verificar que master.event_types tiene ruta activa en notification_routes.');
    END
END TRY
BEGIN CATCH
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T05: Error — ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- T06: Workflow rejected — status='rejected' sin resolution_master_record_id
-- ============================================================================
PRINT '--- T06: Workflow rejected funciona sin resolution_master_record_id ---';

SET @tests_total += 1;

DECLARE @t06_request_id    UNIQUEIDENTIFIER;
DECLARE @t06_status_after  NVARCHAR(20);
DECLARE @t06_resumed_null  INT = 0;

BEGIN TRY
    -- Crear solicitud para rechazar
    EXEC master.sp_request_master_data
        @master_table_name = 'master.manufacturers',
        @requested_value   = 'PROVEEDOR-SMOKE-T06-REJECTED',
        @requested_context = N'{"test":"T06","motivo":"rechazado_por_duplicado"}',
        @requested_by      = @SMOKE_USER_ID;

    -- Obtener request_id
    SELECT TOP 1
        @t06_request_id = request_id
    FROM master.master_data_requests
    WHERE requested_by   = @SMOKE_USER_ID
      AND requested_value = 'PROVEEDOR-SMOKE-T06-REJECTED'
      AND status          = 'pending'
    ORDER BY requested_at DESC;

    IF @t06_request_id IS NULL
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] T06: No se pudo obtener request_id.';
    END
    ELSE
    BEGIN
        -- Rechazar sin resolution_master_record_id (NULL es el default)
        EXEC master.sp_resolve_master_data_request
            @request_id                  = @t06_request_id,
            @resolved_by                 = @SMOKE_RESOLVER_ID,
            @resolution_master_record_id = NULL,
            @status                      = 'rejected';

        -- Verificar status='rejected' y blocked_operation_resumed_at IS NULL
        SELECT
            @t06_status_after = status,
            @t06_resumed_null = CASE WHEN blocked_operation_resumed_at IS NULL THEN 1 ELSE 0 END
        FROM master.master_data_requests
        WHERE request_id = @t06_request_id;

        IF @t06_status_after = 'rejected' AND @t06_resumed_null = 1
        BEGIN
            SET @tests_pass += 1;
            PRINT '  [PASS] T06: Solicitud rechazada con status=''rejected'' y blocked_operation_resumed_at=NULL.';
        END
        ELSE
        BEGIN
            SET @tests_fail += 1;
            PRINT CONCAT('  [FAIL] T06: status=', ISNULL(@t06_status_after, 'NULL'),
                         ' | resumed_at_null=', @t06_resumed_null,
                         ' (esperados: rejected + 1)');
        END
    END
END TRY
BEGIN CATCH
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T06: Error — ', ERROR_MESSAGE());
END CATCH;
PRINT '';

-- ============================================================================
-- LIMPIEZA FINAL: Eliminar todas las filas de smoke test
-- ============================================================================
PRINT '--- Limpieza de datos smoke test ---';

DELETE FROM master.master_data_requests
WHERE requested_by IN (
    'dd000001-dd00-dd00-dd00-dd0000000001',
    'dd000002-dd00-dd00-dd00-dd0000000002'
)
   OR request_id = @t05_request_id;  -- la de T05 usa SMOKE_USER_ID pero por seguridad

PRINT CONCAT('[SMOKE] ', @@ROWCOUNT, ' filas de smoke eliminadas de master_data_requests.');
PRINT '';

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '================================================================================';
PRINT '  RESUMEN SMOKE TEST V007';
PRINT '================================================================================';
PRINT CONCAT('  Tests ejecutados: ', @tests_total);
PRINT CONCAT('  PASS:             ', @tests_pass);
PRINT CONCAT('  FAIL:             ', @tests_fail);

IF @tests_fail = 0
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: [PASS] — V007 Zero-Typing Enforcement VERIFICADO.';
    PRINT '  Listo para promover a PRODUCTION (con aprobacion Director / HITL).';
END
ELSE
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: [FAIL] — Revisar los tests fallidos antes de promover.';
    PRINT '  Si fallo critico: ejecutar V007 DOWN para revertir.';
END

PRINT '================================================================================';
GO
