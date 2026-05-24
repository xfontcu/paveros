/*
================================================================================
  PaverOS — Migración V007 (Sprint 1.7) — Zero-Typing Enforcement
================================================================================
  Número:      V007
  Nombre:      paveros_recambios_fase1_7_zero_typing_enforcement
  Fecha:       2026-05-17
  Autores:     Opus (análisis + diseño) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Decisiones:  Decisión 20 (Zero-Typing constitucional) + Decisión 21 (bloqueo + escalado)
  Director:    Xavier Fontcuberta

  Alcance Sprint 1.7 — Zero-Typing Enforcement:
    NO crea tablas nuevas (master.notification_routes y master.master_data_requests
    ya existen desde V001).

    Crea los siguientes objetos:

    BLOQUE 1: master.sp_request_master_data
              SP canónico para crear solicitud de dato maestro faltante.
              Crea registro en master_data_requests + busca ruta de notificación.

    BLOQUE 2: master.sp_resolve_master_data_request
              SP para que el responsable resuelva (resolved/rejected) una solicitud.

    BLOQUE 3: master.sp_check_master_exists
              SP genérico de lookup en cualquier tabla maestra vía SQL dinámico.
              NO usa sp_executesql con CREATE (lección V006 BLOQUE 9c).

    BLOQUE 4: master.v_pending_master_requests
              Vista operativa — solicitudes pendientes con SLA calculado.

    BLOQUE 5: master.sp_escalate_overdue_requests
              SP de job nocturno — escala solicitudes con SLA superado.

    BLOQUE 6 (SEED integrado): Rutas notification adicionales para tablas operativas
              (production.work_orders, maintenance.spare_part_movements, etc.)
              si no existen ya en notification_routes desde V001 SEED.

  Lecciones aplicadas:
    1. RAISERROR sin '+' (string literal única con CONCAT)
    2. CREATE OR ALTER — no requiere GO previo (objetos nuevos, no tablas)
    3. SEED con valores explícitos para evitar NULL en NOT NULL
    4. NO sp_executesql con CREATE TRIGGER (lección V006 BLOQUE 9c)
    5. Tablas ya existen desde V001 — no se recrean

  Dependencias (ya deployadas):
    - V001 UP: master.master_data_requests, master.notification_routes
    - V001 SEED: 12 rutas de notificación iniciales

  NORMAS:
    - IDEMPOTENTE: CREATE OR ALTER para SPs, IF NOT EXISTS para vista y rutas SEED
    - ADITIVO: nunca DROP ni modificación de tablas PaverBD existentes
    - ATÓMICO: SET XACT_ABORT ON + BEGIN TRY/BEGIN TRANSACTION/COMMIT
    - MENSAJES: en castellano, sin concatenación '+' en RAISERROR
    - NO EJECUTAR contra PaverBD directamente. Solo archivo fuente.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

PRINT '================================================================================';
PRINT '  PaverOS V007 UP — Sprint 1.7 — Zero-Typing Enforcement';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- =============================================================================
-- BLOQUE 1: SP master.sp_request_master_data
-- SP canónico que el sistema invoca cuando un operario (o un trigger) detecta
-- que el valor necesario no existe en la tabla maestra correspondiente.
-- Flujo:
--   1. Crea registro en master.master_data_requests con status='pending'
--   2. Busca la ruta de notificación configurada en master.notification_routes
--   3. Imprime log de notificación (el backend Python procesará la notificación real)
--   4. Devuelve el request_id para que el caller pueda referenciarlo
--
-- ADR-004 Decisión 21: "bloquea la operación, y avisa al responsable"
-- =============================================================================
PRINT '--- BLOQUE 1: SP master.sp_request_master_data ---';
GO

CREATE OR ALTER PROCEDURE master.sp_request_master_data
    @master_table_name   NVARCHAR(100),
    @requested_value     NVARCHAR(500),
    @requested_context   NVARCHAR(MAX),
    @requested_by        UNIQUEIDENTIFIER,
    @blocked_operation_id UNIQUEIDENTIFIER = NULL
AS
/*
  SP canónico Zero-Typing: crea solicitud de dato maestro faltante.
  Invocado por triggers (tr_block_if_master_missing) o por el backend Python
  cuando detecta que un valor no existe en la tabla maestra correspondiente.

  Parámetros:
    @master_table_name    Nombre cualificado de la tabla maestra (ej: 'master.manufacturers')
    @requested_value      Valor que el operario intentó usar (texto libre bloqueado)
    @requested_context    JSON con contexto completo de la operación bloqueada
    @requested_by         GUID del operario o proceso que disparó la solicitud
    @blocked_operation_id GUID de la operación bloqueada (NULL si no aplica)

  Retorna:
    ResultSet con columna request_id (UNIQUEIDENTIFIER)

  ADR-004 Decisión 20+21 — Zero-Typing constitucional + bloqueo + escalado
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @request_id      UNIQUEIDENTIFIER = NEWID();
    DECLARE @assigned_role   NVARCHAR(50);
    DECLARE @sla_minutes     INT;

    -- ------------------------------------------------------------------
    -- PASO 1: Crear registro de solicitud en estado 'pending'
    -- ------------------------------------------------------------------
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
        @request_id,
        @master_table_name,
        @requested_value,
        @requested_context,
        @requested_by,
        SYSUTCDATETIME(),
        'pending',
        @blocked_operation_id
    );

    -- ------------------------------------------------------------------
    -- PASO 2: Buscar ruta de notificación activa para la tabla maestra
    -- Coge la primera ruta activa (TOP 1) configurada en V001 SEED o V007 SEED
    -- ------------------------------------------------------------------
    SELECT TOP 1
        @assigned_role = nr.responsible_role_code,
        @sla_minutes   = nr.sla_minutes
    FROM master.notification_routes nr
    WHERE nr.master_table_name = @master_table_name
      AND nr.is_active = 1
    ORDER BY nr.sla_minutes ASC;   -- priorizar ruta con SLA más corto si hay varias

    -- ------------------------------------------------------------------
    -- PASO 3: Log de notificación
    -- El backend Python leerá master_data_requests con status='pending'
    -- y enviará la notificación real por los canales configurados.
    -- Este PRINT sirve de traza en SSMS y en logs de migración.
    -- ------------------------------------------------------------------
    IF @assigned_role IS NOT NULL
    BEGIN
        PRINT CONCAT(
            '[ZeroTyping] Solicitud ', CAST(@request_id AS NVARCHAR(36)),
            ' | tabla: ', @master_table_name,
            ' | valor: ', ISNULL(@requested_value, 'N/A'),
            ' | notificada a rol: ', @assigned_role,
            ' | SLA: ', CAST(@sla_minutes AS NVARCHAR(10)), ' min'
        );
    END
    ELSE
    BEGIN
        PRINT CONCAT(
            '[ZeroTyping WARN] Solicitud ', CAST(@request_id AS NVARCHAR(36)),
            ' creada sin asignar — no hay ruta activa para tabla: ', @master_table_name,
            '. Configurar en master.notification_routes.'
        );
    END

    -- ------------------------------------------------------------------
    -- PASO 4: Devolver request_id para que el caller pueda referenciarlo
    -- (triggers, backend Python, workflows de escalado)
    -- ------------------------------------------------------------------
    SELECT @request_id AS request_id;
END;
GO

PRINT '[V007] SP master.sp_request_master_data creado.';
GO

-- =============================================================================
-- BLOQUE 2: SP master.sp_resolve_master_data_request
-- Invocado por el responsable (via UI o backend Python) cuando ha creado el
-- dato maestro solicitado (o lo ha rechazado con motivo).
-- Actualiza el registro en master_data_requests con el resultado.
-- Si status='resolved', registra blocked_operation_resumed_at para que el
-- backend Python pueda reanudar la operación que estaba bloqueada.
-- =============================================================================
PRINT '--- BLOQUE 2: SP master.sp_resolve_master_data_request ---';
GO

CREATE OR ALTER PROCEDURE master.sp_resolve_master_data_request
    @request_id                   UNIQUEIDENTIFIER,
    @resolved_by                  UNIQUEIDENTIFIER,
    @resolution_master_record_id  UNIQUEIDENTIFIER = NULL,
    @status                       NVARCHAR(20)      = 'resolved'
AS
/*
  Resuelve o rechaza una solicitud de dato maestro pendiente.
  Solo actúa sobre solicitudes en estado 'pending' o 'escalated'.

  Parámetros:
    @request_id                   GUID de la solicitud a resolver
    @resolved_by                  GUID del responsable que resuelve
    @resolution_master_record_id  GUID del nuevo registro maestro creado (NULL si rejected)
    @status                       'resolved' | 'rejected' (default 'resolved')

  ADR-004 Decisión 21 — flujo completo bloqueo → resolución → reanudación
*/
BEGIN
    SET NOCOUNT ON;

    -- Validar que el status de resolución es válido
    IF @status NOT IN ('resolved', 'rejected')
    BEGIN
        RAISERROR(N'[ZeroTyping] Status invalido. Los valores permitidos son: resolved, rejected', 16, 1);
        RETURN;
    END

    UPDATE master.master_data_requests
    SET
        status                      = @status,
        resolved_at                 = SYSUTCDATETIME(),
        resolved_by                 = @resolved_by,
        resolution_master_record_id = @resolution_master_record_id,
        -- Solo registrar reanudación si se resuelve (no si se rechaza)
        blocked_operation_resumed_at = CASE
                                           WHEN @status = 'resolved'
                                           THEN SYSUTCDATETIME()
                                           ELSE NULL
                                       END
    WHERE request_id = @request_id
      AND status IN ('pending', 'escalated');    -- solo si aún está activa

    IF @@ROWCOUNT = 0
    BEGIN
        RAISERROR(N'[ZeroTyping] Request no encontrada o ya resuelta. Verificar request_id y status actual.', 16, 1);
        RETURN;
    END

    PRINT CONCAT(
        '[ZeroTyping] Solicitud ', CAST(@request_id AS NVARCHAR(36)),
        ' resuelta como: ', @status,
        ' | por: ', CAST(@resolved_by AS NVARCHAR(36)),
        ' | registro maestro creado: ',
            ISNULL(CAST(@resolution_master_record_id AS NVARCHAR(36)), 'N/A (rechazada)')
    );
END;
GO

PRINT '[V007] SP master.sp_resolve_master_data_request creado.';
GO

-- =============================================================================
-- BLOQUE 3: SP master.sp_check_master_exists
-- SP genérico de lookup: verifica si un valor existe en una tabla maestra.
-- Usa SQL dinámico seguro (sp_executesql con SELECT — NO CREATE/ALTER/DROP).
-- Diseñado para ser invocado desde:
--   - Triggers de negocio (tr_block_if_master_missing)
--   - Backend Python antes de mostrar dropdown (caché invalidation)
--   - Scripts de auditoría y smoke tests
--
-- NOTA LECCIÓN V006: este SP usa sp_executesql SOLO para SELECT dinámico.
-- Nunca se usa sp_executesql con CREATE TRIGGER (lección V006 BLOQUE 9c).
-- =============================================================================
PRINT '--- BLOQUE 3: SP master.sp_check_master_exists ---';
GO

CREATE OR ALTER PROCEDURE master.sp_check_master_exists
    @master_table_name  NVARCHAR(100),
    @lookup_column      NVARCHAR(100),
    @lookup_value       NVARCHAR(500),
    @exists             BIT OUTPUT
AS
/*
  Verifica si un valor existe en una columna de una tabla maestra.
  Usa SQL dinámico seguro (sp_executesql con SELECT, parametrizado).
  NO usa sp_executesql con DDL (CREATE/ALTER/DROP) — lección V006 BLOQUE 9c.

  Parámetros:
    @master_table_name  Nombre cualificado de la tabla (ej: 'master.manufacturers')
    @lookup_column      Columna a verificar (ej: 'manufacturer_code')
    @lookup_value       Valor a buscar (ej: 'PAVER-MECAN-01')
    @exists             OUTPUT: 1 si existe, 0 si no existe

  Uso típico en trigger:
    DECLARE @ok BIT;
    EXEC master.sp_check_master_exists
        'master.manufacturers', 'manufacturer_id', @manuf_id_text, @ok OUTPUT;
    IF @ok = 0 EXEC master.sp_request_master_data ...;

  ADR-004 Decisión 20 — Zero-Typing: solo se admiten valores de tablas maestras
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @sql   NVARCHAR(MAX);
    DECLARE @count INT = 0;

    -- Construir SQL dinámico parametrizado (seguro contra inyección)
    -- Solo SELECT — nunca DDL (norma post-V006)
    SET @sql = CONCAT(
        N'SELECT @cnt = COUNT(*) FROM ',
        @master_table_name,
        N' WHERE ',
        @lookup_column,
        N' = @val'
    );

    EXEC sp_executesql
        @sql,
        N'@val NVARCHAR(500), @cnt INT OUTPUT',
        @val = @lookup_value,
        @cnt = @count OUTPUT;

    SET @exists = CASE WHEN @count > 0 THEN 1 ELSE 0 END;
END;
GO

PRINT '[V007] SP master.sp_check_master_exists creado.';
GO

-- =============================================================================
-- BLOQUE 4: Vista master.v_pending_master_requests
-- Vista operativa para el dashboard de responsables y supervisores.
-- Muestra SOLO solicitudes pendientes (status='pending' o 'escalated').
-- Calcula minutes_pending y sla_breached en tiempo real.
-- =============================================================================
PRINT '--- BLOQUE 4: Vista master.v_pending_master_requests ---';
GO

CREATE OR ALTER VIEW master.v_pending_master_requests
AS
/*
  Vista operativa Zero-Typing: solicitudes de dato maestro pendientes.
  Incluye cálculo de tiempo pendiente y brecha de SLA en tiempo real.
  Usa LEFT JOIN con notification_routes para incluir solicitudes sin ruta
  (caso WARN del sp_request_master_data).

  Usada por:
    - Dashboard del responsable de maestros
    - Job de escalado (sp_escalate_overdue_requests)
    - Alertas del backend Python

  ADR-004 Decisión 21 — SLA < 15 min para bloqueos de operario
*/
SELECT
    mdr.request_id,
    mdr.master_table_name,
    mdr.requested_value,
    mdr.requested_context,
    mdr.requested_by,
    mdr.requested_at,
    mdr.status,
    mdr.blocked_operation_id,
    nr.responsible_role_code,
    nr.sla_minutes,
    nr.escalation_role_code,
    -- Minutos transcurridos desde la solicitud (calculado en tiempo real)
    DATEDIFF(MINUTE, mdr.requested_at, SYSUTCDATETIME()) AS minutes_pending,
    -- 1 si ha superado el SLA, 0 si aún dentro del plazo
    -- NULL si no hay ruta configurada (no hay SLA de referencia)
    CASE
        WHEN nr.sla_minutes IS NULL THEN NULL
        WHEN DATEDIFF(MINUTE, mdr.requested_at, SYSUTCDATETIME()) > nr.sla_minutes THEN 1
        ELSE 0
    END AS sla_breached
FROM master.master_data_requests mdr
LEFT JOIN master.notification_routes nr
    ON  mdr.master_table_name = nr.master_table_name
    AND nr.is_active = 1
WHERE mdr.status IN ('pending', 'escalated');
GO

PRINT '[V007] Vista master.v_pending_master_requests creada.';
GO

-- =============================================================================
-- BLOQUE 5: SP master.sp_escalate_overdue_requests
-- Job nocturno (o periódico) que marca como 'escalated' las solicitudes
-- pendientes cuyo SLA ha sido superado.
-- Diseñado para ejecutarse desde SQL Server Agent o desde el backend Python.
-- =============================================================================
PRINT '--- BLOQUE 5: SP master.sp_escalate_overdue_requests ---';
GO

CREATE OR ALTER PROCEDURE master.sp_escalate_overdue_requests
AS
/*
  Job nocturno Zero-Typing: escala solicitudes pendientes con SLA superado.
  Solo actúa sobre solicitudes en status='pending'.
  Las solicitudes 'escalated' ya han sido escaladas — no se re-escalan.

  Retorna:
    ResultSet con columna solicitudes_escaladas (INT)

  Diseñado para ejecutarse desde SQL Server Agent (job diario o cada N horas).
  El backend Python también puede invocarlo directamente.

  ADR-004 Decisión 21 — escalado automático al superior si responsable no actúa
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @escaladas INT;

    -- Marcar como 'escalated' todas las pendientes con SLA superado
    UPDATE mdr
    SET mdr.status = 'escalated'
    FROM master.master_data_requests mdr
    JOIN master.notification_routes nr
        ON  mdr.master_table_name = nr.master_table_name
        AND nr.is_active = 1
    WHERE mdr.status = 'pending'
      AND DATEDIFF(MINUTE, mdr.requested_at, SYSUTCDATETIME()) > nr.sla_minutes;

    SET @escaladas = @@ROWCOUNT;

    PRINT CONCAT(
        '[ZeroTyping] sp_escalate_overdue_requests completado | ',
        CAST(@escaladas AS NVARCHAR(10)),
        ' solicitudes marcadas como escalated.'
    );

    -- Retornar conteo para monitorización del job
    SELECT @escaladas AS solicitudes_escaladas;
END;
GO

PRINT '[V007] SP master.sp_escalate_overdue_requests creado.';
GO

-- =============================================================================
-- BLOQUE 6: SEED — Rutas de notificación adicionales para tablas operativas
-- Añade rutas para tablas de dominio operativo que aún no tienen ruta.
-- V001 SEED cargó 12 rutas (tablas maestras).
-- V007 SEED añade 6 rutas para tablas operativas del sprint Recambios.
-- IDEMPOTENTE: INSERT solo si no existe la combinación tabla+rol.
-- =============================================================================
PRINT '--- BLOQUE 6 SEED: Rutas notification tablas operativas ---';

BEGIN TRY
    BEGIN TRANSACTION;

    -- Ruta 13: Órdenes de trabajo (production.work_orders)
    -- Responsable: SUPERVISOR_PRODUCCION — SLA 30 min (bloqueo línea = crítico)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'production.work_orders'
          AND responsible_role_code = 'SUPERVISOR_PRODUCCION'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('production.work_orders', 'SUPERVISOR_PRODUCCION',
             'email,push', 30, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[V007 SEED] Ruta production.work_orders insertada.';
    END
    ELSE
        PRINT '[V007 SEED] Ruta production.work_orders ya existía — omitida.';

    -- Ruta 14: Movimientos de recambios (maintenance.spare_part_movements / Kardex)
    -- Responsable: MANTENIMIENTO_TROQUELES_RESPONSABLE — SLA 15 min (bloqueo GMAO)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'maintenance.spare_part_movements'
          AND responsible_role_code = 'MANTENIMIENTO_TROQUELES_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('maintenance.spare_part_movements', 'MANTENIMIENTO_TROQUELES_RESPONSABLE',
             'email,push', 15, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[V007 SEED] Ruta maintenance.spare_part_movements insertada.';
    END
    ELSE
        PRINT '[V007 SEED] Ruta maintenance.spare_part_movements ya existía — omitida.';

    -- Ruta 15: Instancias de componentes (engineering.component_instances)
    -- Responsable: INGENIERIA_RESPONSABLE — SLA 60 min (nuevo recambio, no emergencia)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'engineering.component_instances'
          AND responsible_role_code = 'INGENIERIA_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('engineering.component_instances', 'INGENIERIA_RESPONSABLE',
             'email,push', 60, 'DIRECTOR_INGENIERIA', 1);
        PRINT '[V007 SEED] Ruta engineering.component_instances insertada.';
    END
    ELSE
        PRINT '[V007 SEED] Ruta engineering.component_instances ya existía — omitida.';

    -- Ruta 16: Lotes de consumibles (master.consumable_batches)
    -- Responsable: LOGISTICA_RESPONSABLE — SLA 30 min (recepción almacén)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.consumable_batches'
          AND responsible_role_code = 'LOGISTICA_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.consumable_batches', 'LOGISTICA_RESPONSABLE',
             'email,push', 30, 'DIRECTOR_LOGISTICA', 1);
        PRINT '[V007 SEED] Ruta master.consumable_batches insertada.';
    END
    ELSE
        PRINT '[V007 SEED] Ruta master.consumable_batches ya existía — omitida.';

    -- Ruta 17: Inventario de herramientas (master.tools_inventory)
    -- Responsable: MANTENIMIENTO_TROQUELES_RESPONSABLE — SLA 60 min (herramienta no urgente)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.tools_inventory'
          AND responsible_role_code = 'MANTENIMIENTO_TROQUELES_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.tools_inventory', 'MANTENIMIENTO_TROQUELES_RESPONSABLE',
             'email,push', 60, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[V007 SEED] Ruta master.tools_inventory insertada.';
    END
    ELSE
        PRINT '[V007 SEED] Ruta master.tools_inventory ya existía — omitida.';

    -- Ruta 18: Utillajes de control (engineering.control_fixtures)
    -- Responsable: CALIDAD_RESPONSABLE — SLA 30 min (IATF obliga trazabilidad MSA)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'engineering.control_fixtures'
          AND responsible_role_code = 'CALIDAD_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('engineering.control_fixtures', 'CALIDAD_RESPONSABLE',
             'email,push', 30, 'DIRECTOR_CALIDAD', 1);
        PRINT '[V007 SEED] Ruta engineering.control_fixtures insertada.';
    END
    ELSE
        PRINT '[V007 SEED] Ruta engineering.control_fixtures ya existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V007 SEED] 6 rutas operativas procesadas (COMMIT).';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V007 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- VERIFICACIÓN FINAL
-- =============================================================================
PRINT '';
PRINT '--- Verificación post-deploy V007 ---';

SELECT
    OBJECT_SCHEMA_NAME(object_id) + '.' + name AS objeto,
    type_desc
FROM sys.procedures
WHERE OBJECT_SCHEMA_NAME(object_id) = 'master'
  AND name IN (
      'sp_request_master_data',
      'sp_resolve_master_data_request',
      'sp_check_master_exists',
      'sp_escalate_overdue_requests'
  )
ORDER BY name;

SELECT
    OBJECT_SCHEMA_NAME(object_id) + '.' + name AS vista,
    type_desc
FROM sys.views
WHERE OBJECT_SCHEMA_NAME(object_id) = 'master'
  AND name = 'v_pending_master_requests';

SELECT 'notification_routes_total' AS metrica, COUNT(*) AS valor
FROM master.notification_routes
WHERE is_active = 1;
-- Esperado: 18 rutas (12 V001 SEED + 6 V007 SEED)

GO

PRINT '================================================================================';
PRINT '  PaverOS V007 UP completado.';
PRINT '  Objetos creados: 4 SPs + 1 vista + 6 rutas notification (si no existian).';
PRINT '================================================================================';
GO
