/*
================================================================================
  PaverOS — Migración V007 (Sprint 1.7) — SEED (Datos iniciales)
================================================================================
  Número:      V007 SEED
  Nombre:      paveros_recambios_fase1_7_zero_typing_enforcement_SEED
  Fecha:       2026-05-17
  Autores:     Opus (definición datos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V001 SEED + V007 UP ejecutados

  Descripción:
    V001 SEED ya cargó 12 rutas de notificación para tablas maestras.
    V007 UP incluye el BLOQUE 6 SEED con 6 rutas operativas adicionales.

    Este archivo SEED es complementario: consolida una verificación del estado
    completo de notification_routes para garantizar que el entorno de STAGING
    tiene la cobertura esperada (18 rutas = 12 V001 + 6 V007).

    Si por cualquier motivo el BLOQUE 6 del V007 UP no se ejecutó correctamente
    (ej: fallo en entorno concreto), este SEED puede re-aplicarlo de forma
    idempotente y segura.

  NORMAS:
    - IDEMPOTENTE: INSERT solo si NOT EXISTS
    - No altera datos existentes (no UPDATE sobre seeds previos)
    - Ejecutar múltiples veces no duplica datos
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
PRINT '  PaverOS V007 SEED — Sprint 1.7 — Rutas notification operativas';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '[V007 SEED] Verificando y cargando rutas de notificacion operativas...';

    -- =========================================================================
    -- Ruta 13: production.work_orders → SUPERVISOR_PRODUCCION
    -- SLA: 30 min — bloqueo en línea de producción es crítico
    -- Escalado a DIRECTOR_OPERACIONES si no se resuelve en tiempo
    -- =========================================================================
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
        PRINT '[V007 SEED] Ruta production.work_orders ya existia — omitida.';

    -- =========================================================================
    -- Ruta 14: maintenance.spare_part_movements → MANTENIMIENTO_TROQUELES_RESPONSABLE
    -- SLA: 15 min — movimiento de recambio bloqueado es emergencia GMAO
    -- ADR-004 Decisión 16: responsable de mantenimiento de troqueles
    -- =========================================================================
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
        PRINT '[V007 SEED] Ruta maintenance.spare_part_movements ya existia — omitida.';

    -- =========================================================================
    -- Ruta 15: engineering.component_instances → INGENIERIA_RESPONSABLE
    -- SLA: 60 min — nueva instancia de componente, no emergencia inmediata
    -- ADR-004 Decisión 13: manufacturer_id NOT NULL — Ingeniería valida fabricante
    -- =========================================================================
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
        PRINT '[V007 SEED] Ruta engineering.component_instances ya existia — omitida.';

    -- =========================================================================
    -- Ruta 16: master.consumable_batches → LOGISTICA_RESPONSABLE
    -- SLA: 30 min — recepción de lote consumible bloqueada, almacén espera
    -- ADR-004 Decisión 5+8: consumibles directos/indirectos con ciclo 4 estados
    -- =========================================================================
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
        PRINT '[V007 SEED] Ruta master.consumable_batches ya existia — omitida.';

    -- =========================================================================
    -- Ruta 17: master.tools_inventory → MANTENIMIENTO_TROQUELES_RESPONSABLE
    -- SLA: 60 min — alta de herramienta nueva, no emergencia
    -- ADR-004 Decisión 6+7: herramientas 3 estados, preparado para código individual
    -- =========================================================================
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
        PRINT '[V007 SEED] Ruta master.tools_inventory ya existia — omitida.';

    -- =========================================================================
    -- Ruta 18: engineering.control_fixtures → CALIDAD_RESPONSABLE
    -- SLA: 30 min — utillaje control requiere MSA + calibración (IATF 16949 §7.1.5)
    -- ADR-004 Decisión 4+11: utillaje se retira con EOP pieza; Quality_Hold obligatorio
    -- =========================================================================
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
        PRINT '[V007 SEED] Ruta engineering.control_fixtures ya existia — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V007 SEED] Todas las rutas operativas procesadas (COMMIT).';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V007 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- VERIFICACION FINAL
-- =============================================================================
PRINT '';
PRINT '--- Verificacion post-seed V007 ---';

SELECT 'notification_routes activas' AS tabla, COUNT(*) AS filas
FROM master.notification_routes
WHERE is_active = 1;
-- Esperado: 18 (12 V001 SEED + 6 V007 SEED)

-- Detalle de las 6 rutas operativas V007
SELECT
    master_table_name,
    responsible_role_code,
    sla_minutes,
    escalation_role_code
FROM master.notification_routes
WHERE master_table_name IN (
    'production.work_orders',
    'maintenance.spare_part_movements',
    'engineering.component_instances',
    'master.consumable_batches',
    'master.tools_inventory',
    'engineering.control_fixtures'
)
  AND is_active = 1
ORDER BY sla_minutes ASC;
-- Esperado: 6 filas ordenadas por SLA (15 → 30 → 30 → 30 → 60 → 60)
GO

PRINT '================================================================================';
PRINT '  PaverOS V007 SEED completado.';
PRINT '  Datos: 6 rutas notification operativas (si no existian).';
PRINT '================================================================================';
GO
