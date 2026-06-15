SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT '════════════════════════════════════════════════════════════'
PRINT 'VALIDACIÓN CRÍTICA - FASE 1-2 COMPLETITUD'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''

PRINT '[1] Vista v_all_inspections - ¿Existe y tiene columnas?'
IF OBJECT_ID('quality.v_all_inspections', 'V') IS NOT NULL
BEGIN
    SELECT 'VISTA EXISTE' as Status
    SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'v_all_inspections'
    ORDER BY ORDINAL_POSITION
END
ELSE
    SELECT 'VISTA NO EXISTE' as ERROR

PRINT ''
PRINT '[2] Vision inspections - ¿Tiene columna is_active?'
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
           WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'vision_inspections'
           AND COLUMN_NAME = 'is_active')
    SELECT 'COLUMNA EXISTE' as Status
ELSE
    SELECT 'COLUMNA NO EXISTE - ISSUE!' as ERROR

PRINT ''
PRINT '[3] CMM inspections - Filas y estructura'
SELECT COUNT(*) as cmm_record_count FROM quality.cmm_inspections
SELECT 'Columnas críticas CMM:' as Info
SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'cmm_inspections'
AND COLUMN_NAME IN ('component_instance_id', 'measured_mm', 'violation_flag', 'company_id')

PRINT ''
PRINT '[4] Triggers - ¿Activos?'
SELECT name, CASE WHEN is_disabled = 1 THEN 'DISABLED!' ELSE 'ACTIVE' END as Estado
FROM sys.triggers
WHERE name IN ('TR_spare_part_audit', 'TR_cmm_inspections_audit')

PRINT ''
PRINT '[5] Audit ledger - Registros'
SELECT COUNT(*) as total_audit_records FROM dome_audit.audit_ledger

PRINT ''
PRINT '[6] RLS - Políticas activas por tabla'
SELECT COUNT(*) as rls_policies_total FROM sys.security_policies

PRINT ''
PRINT '[7] Internal invoices - Departamentos añadidos?'
SELECT
    CASE WHEN EXISTS(SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                     WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='internal_invoices'
                     AND COLUMN_NAME='source_department_id')
         THEN 'SÍ' ELSE 'NO' END as source_dept_added,
    CASE WHEN EXISTS(SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                     WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='internal_invoices'
                     AND COLUMN_NAME='target_department_id')
         THEN 'SÍ' ELSE 'NO' END as target_dept_added

PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'FIN VALIDACIÓN'
PRINT '════════════════════════════════════════════════════════════'
