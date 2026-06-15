-- ============================================================================
-- VERIFICACIÓN EN SSMS: todo lo implementado hoy 2026-06-14 está en la BD real
-- Read-only. Ejecutar en SSMS (F5). Cada fila = prueba de que existe de verdad.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON;

SELECT 'RLS reforzado (security policies dbo.sp_rls_*)' AS implementacion,
       CAST(COUNT(*) AS VARCHAR) + ' policies activas' AS evidencia
FROM sys.security_policies WHERE is_enabled = 1
UNION ALL
SELECT '  - de las cuales creadas HOY (log P1)',
       CAST((SELECT COUNT(*) FROM dbo.rls_hardening_p1_log) AS VARCHAR) + ' tablas endurecidas'
UNION ALL
SELECT 'Auditoría IATF (triggers trg_audit_*)',
       CAST((SELECT COUNT(*) FROM dbo.audit_triggers_p2_log) AS VARCHAR) + ' triggers creados hoy'
UNION ALL
SELECT 'Cúpula: jerarquía de cajas (nexus.boxes)',
       CAST((SELECT COUNT(*) FROM nexus.boxes WHERE is_hub = 1) AS VARCHAR) + ' hubs / '
       + CAST((SELECT COUNT(*) FROM nexus.boxes) AS VARCHAR) + ' cajas'
UNION ALL
SELECT 'Cúpula: snapshots offline (cupula_local_replica)',
       CAST((SELECT COUNT(*) FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%') AS VARCHAR) + ' departamentos'
UNION ALL
SELECT 'Cúpula: procedimientos (refresh/heartbeat/verify)',
       CAST((SELECT COUNT(*) FROM sys.objects WHERE name IN ('sp_refresh_local_replica','sp_record_box_heartbeat','sp_verify_local_replica') AND type='P') AS VARCHAR) + ' SPs'
UNION ALL
SELECT 'Recambios GAP1: cerebro 3-opciones (fn_die_press_gate)',
       CASE WHEN OBJECT_ID('engineering.fn_die_press_gate') IS NOT NULL THEN 'EXISTE (gate fail-closed)' ELSE 'NO' END
UNION ALL
SELECT 'Recambios GAP1: SPs decisión/validación',
       CAST((SELECT COUNT(*) FROM sys.objects WHERE name IN ('sp_register_wear_decision_group','sp_validate_wear_option') AND type='P') AS VARCHAR) + ' SPs'
UNION ALL
SELECT 'Recambios GAP2: semáforo (v_die_wear_semaphore)',
       CASE WHEN OBJECT_ID('maintenance.v_die_wear_semaphore') IS NOT NULL THEN 'EXISTE (vista nueva)' ELSE 'NO' END
UNION ALL
SELECT 'Recambios GAP3: enums (col motivo_intervencion)',
       CASE WHEN COL_LENGTH('maintenance.work_orders','motivo_intervencion') IS NOT NULL THEN 'EXISTE' ELSE 'NO' END
UNION ALL
SELECT 'Recambios GAP3: transfer_price_eur',
       CASE WHEN COL_LENGTH('commercial.internal_invoices','transfer_price_eur') IS NOT NULL THEN 'EXISTE' ELSE 'NO' END
UNION ALL
SELECT 'Recambios GAP4: SPs facturación fail-safe',
       CAST((SELECT COUNT(*) FROM sys.objects WHERE name IN ('sp_spare_reorder_check','sp_charge_nonquality_to_production','sp_impute_predictive_to_maintenance') AND type='P') AS VARCHAR) + ' SPs'
UNION ALL
SELECT 'Replicación: migración inbox (source_event_id)',
       CASE WHEN COL_LENGTH('nexus.inbox','source_event_id') IS NOT NULL THEN 'EXISTE' ELSE 'NO' END
UNION ALL
SELECT 'Limpieza: engineering_v2 retirado',
       CASE WHEN SCHEMA_ID('engineering_v2') IS NULL THEN 'SÍ (movido a obsoleto)' ELSE 'aún existe' END;
GO
