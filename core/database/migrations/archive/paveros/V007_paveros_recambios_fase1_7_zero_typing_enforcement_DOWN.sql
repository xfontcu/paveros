/*
================================================================================
  PaverOS — Migración V007 (Sprint 1.7) — ROLLBACK (DOWN)
================================================================================
  Número:      V007 DOWN
  Nombre:      paveros_recambios_fase1_7_zero_typing_enforcement_DOWN
  Fecha:       2026-05-17
  Autores:     Opus (diseño) + Sonnet (implementación)
  ADR:         ADR-004-paveros-recambios-fundacional

  Propósito:   Revertir completamente V007 UP en orden inverso seguro.

  Objetos a eliminar (orden inverso al UP):
    PASO 1:  Vista master.v_pending_master_requests
    PASO 2:  SP master.sp_escalate_overdue_requests
    PASO 3:  SP master.sp_resolve_master_data_request
    PASO 4:  SP master.sp_request_master_data
    PASO 5:  SP master.sp_check_master_exists
    PASO 6:  SEED V007 — eliminar las 6 rutas de notificación operativas añadidas

  NORMAS:
    - IDEMPOTENTE: IF EXISTS antes de cada DROP
    - ATÓMICO: transacciones por bloque
    - MENSAJES en castellano
    - NUNCA toca tablas (master_data_requests, notification_routes son de V001)
    - NO elimina schemas
    - NO elimina las 12 rutas de V001 SEED — solo las 6 de V007 SEED

  ADVERTENCIA: ejecutar solo en entorno de desarrollo/staging.
  En producción, consultar con Director antes de rollback (norma HITL).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS V007 DOWN — Rollback Sprint 1.7 — Zero-Typing Enforcement';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '  ATENCION: Elimina SPs + vista + rutas SEED de V007. NO toca tablas de V001.';
PRINT '================================================================================';
PRINT '';

-- =============================================================================
-- PASO 1: Eliminar vista master.v_pending_master_requests
-- Eliminar primero porque no tiene dependencias hacia abajo en este sprint.
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.views v
        JOIN sys.schemas s ON v.schema_id = s.schema_id
        WHERE s.name = 'master' AND v.name = 'v_pending_master_requests'
    )
    BEGIN
        DROP VIEW master.v_pending_master_requests;
        PRINT '[V007 DOWN] Vista master.v_pending_master_requests eliminada.';
    END
    ELSE
        PRINT '[V007 DOWN] Vista v_pending_master_requests no existia — omitida.';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PASO 1 V007 DOWN ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 2: Eliminar SP master.sp_escalate_overdue_requests
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.procedures p
        JOIN sys.schemas s ON p.schema_id = s.schema_id
        WHERE s.name = 'master' AND p.name = 'sp_escalate_overdue_requests'
    )
    BEGIN
        DROP PROCEDURE master.sp_escalate_overdue_requests;
        PRINT '[V007 DOWN] SP master.sp_escalate_overdue_requests eliminado.';
    END
    ELSE
        PRINT '[V007 DOWN] SP sp_escalate_overdue_requests no existia — omitido.';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PASO 2 V007 DOWN ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 3: Eliminar SP master.sp_resolve_master_data_request
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.procedures p
        JOIN sys.schemas s ON p.schema_id = s.schema_id
        WHERE s.name = 'master' AND p.name = 'sp_resolve_master_data_request'
    )
    BEGIN
        DROP PROCEDURE master.sp_resolve_master_data_request;
        PRINT '[V007 DOWN] SP master.sp_resolve_master_data_request eliminado.';
    END
    ELSE
        PRINT '[V007 DOWN] SP sp_resolve_master_data_request no existia — omitido.';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PASO 3 V007 DOWN ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 4: Eliminar SP master.sp_request_master_data
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.procedures p
        JOIN sys.schemas s ON p.schema_id = s.schema_id
        WHERE s.name = 'master' AND p.name = 'sp_request_master_data'
    )
    BEGIN
        DROP PROCEDURE master.sp_request_master_data;
        PRINT '[V007 DOWN] SP master.sp_request_master_data eliminado.';
    END
    ELSE
        PRINT '[V007 DOWN] SP sp_request_master_data no existia — omitido.';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PASO 4 V007 DOWN ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 5: Eliminar SP master.sp_check_master_exists
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.procedures p
        JOIN sys.schemas s ON p.schema_id = s.schema_id
        WHERE s.name = 'master' AND p.name = 'sp_check_master_exists'
    )
    BEGIN
        DROP PROCEDURE master.sp_check_master_exists;
        PRINT '[V007 DOWN] SP master.sp_check_master_exists eliminado.';
    END
    ELSE
        PRINT '[V007 DOWN] SP sp_check_master_exists no existia — omitido.';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PASO 5 V007 DOWN ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 6: Revertir SEED V007 — eliminar las 6 rutas de notificación operativas
-- Solo elimina las rutas añadidas por V007 SEED.
-- NO toca las 12 rutas de V001 SEED.
-- Identificadas por tabla + rol (combinación única en la lógica de inserción).
-- =============================================================================
PRINT '--- PASO 6: Revertir SEED V007 — 6 rutas notification operativas ---';

BEGIN TRY
    BEGIN TRANSACTION;

    -- Ruta 13: production.work_orders / SUPERVISOR_PRODUCCION
    DELETE FROM master.notification_routes
    WHERE master_table_name = 'production.work_orders'
      AND responsible_role_code = 'SUPERVISOR_PRODUCCION';
    IF @@ROWCOUNT > 0
        PRINT '[V007 DOWN SEED] Ruta production.work_orders eliminada.';
    ELSE
        PRINT '[V007 DOWN SEED] Ruta production.work_orders no existia — omitida.';

    -- Ruta 14: maintenance.spare_part_movements / MANTENIMIENTO_TROQUELES_RESPONSABLE
    DELETE FROM master.notification_routes
    WHERE master_table_name = 'maintenance.spare_part_movements'
      AND responsible_role_code = 'MANTENIMIENTO_TROQUELES_RESPONSABLE';
    IF @@ROWCOUNT > 0
        PRINT '[V007 DOWN SEED] Ruta maintenance.spare_part_movements eliminada.';
    ELSE
        PRINT '[V007 DOWN SEED] Ruta maintenance.spare_part_movements no existia — omitida.';

    -- Ruta 15: engineering.component_instances / INGENIERIA_RESPONSABLE
    DELETE FROM master.notification_routes
    WHERE master_table_name = 'engineering.component_instances'
      AND responsible_role_code = 'INGENIERIA_RESPONSABLE';
    IF @@ROWCOUNT > 0
        PRINT '[V007 DOWN SEED] Ruta engineering.component_instances eliminada.';
    ELSE
        PRINT '[V007 DOWN SEED] Ruta engineering.component_instances no existia — omitida.';

    -- Ruta 16: master.consumable_batches / LOGISTICA_RESPONSABLE
    DELETE FROM master.notification_routes
    WHERE master_table_name = 'master.consumable_batches'
      AND responsible_role_code = 'LOGISTICA_RESPONSABLE';
    IF @@ROWCOUNT > 0
        PRINT '[V007 DOWN SEED] Ruta master.consumable_batches eliminada.';
    ELSE
        PRINT '[V007 DOWN SEED] Ruta master.consumable_batches no existia — omitida.';

    -- Ruta 17: master.tools_inventory / MANTENIMIENTO_TROQUELES_RESPONSABLE
    DELETE FROM master.notification_routes
    WHERE master_table_name = 'master.tools_inventory'
      AND responsible_role_code = 'MANTENIMIENTO_TROQUELES_RESPONSABLE';
    IF @@ROWCOUNT > 0
        PRINT '[V007 DOWN SEED] Ruta master.tools_inventory eliminada.';
    ELSE
        PRINT '[V007 DOWN SEED] Ruta master.tools_inventory no existia — omitida.';

    -- Ruta 18: engineering.control_fixtures / CALIDAD_RESPONSABLE
    DELETE FROM master.notification_routes
    WHERE master_table_name = 'engineering.control_fixtures'
      AND responsible_role_code = 'CALIDAD_RESPONSABLE';
    IF @@ROWCOUNT > 0
        PRINT '[V007 DOWN SEED] Ruta engineering.control_fixtures eliminada.';
    ELSE
        PRINT '[V007 DOWN SEED] Ruta engineering.control_fixtures no existia — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V007 DOWN SEED] 6 rutas operativas procesadas (COMMIT).';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PASO 6 V007 DOWN SEED ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- VERIFICACIÓN FINAL DOWN
-- =============================================================================
PRINT '';
PRINT '--- Verificacion post-rollback V007 ---';

-- Verificar que los 4 SPs han sido eliminados
SELECT COUNT(*) AS sps_v007_restantes
FROM sys.procedures p
JOIN sys.schemas s ON p.schema_id = s.schema_id
WHERE s.name = 'master'
  AND p.name IN (
      'sp_request_master_data',
      'sp_resolve_master_data_request',
      'sp_check_master_exists',
      'sp_escalate_overdue_requests'
  );
-- Esperado: 0

-- Verificar que la vista ha sido eliminada
SELECT COUNT(*) AS vistas_v007_restantes
FROM sys.views v
JOIN sys.schemas s ON v.schema_id = s.schema_id
WHERE s.name = 'master'
  AND v.name = 'v_pending_master_requests';
-- Esperado: 0

-- Verificar que las rutas V001 siguen intactas
SELECT COUNT(*) AS rutas_v001_restantes
FROM master.notification_routes
WHERE is_active = 1;
-- Esperado: 12 (las de V001 SEED)
GO

PRINT '================================================================================';
PRINT '  PaverOS V007 DOWN completado.';
PRINT '  Eliminados: 4 SPs + 1 vista + 6 rutas SEED. Tablas V001 intactas.';
PRINT '================================================================================';
GO
