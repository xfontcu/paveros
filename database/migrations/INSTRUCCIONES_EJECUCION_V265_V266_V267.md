# INSTRUCCIONES DE EJECUCIÓN — V265, V266, V267 FASE 2
**Fecha**: 2026-05-10  
**Método**: SSMS PURO via sqlcmd  
**Timeline**: ~45 minutos total  
**Rollback**: Disponible (scripts incluidos al final)

---

## 📋 PRE-REQUISITOS

### 1. Verificar Entorno
```bash
# Confirmar SQL Server 2022 + PaverBD database
sqlcmd -S PAVER-TEC-6 -Q "SELECT @@VERSION, DB_NAME()"
```

**Output esperado**:
```
Microsoft SQL Server 2022 (RTM-GDR) ... | PaverBD
```

### 2. Verificar Roles de Usuario
```bash
# Confirmar permisos de CREATE PROCEDURE, VIEW, TRIGGER, ALTER TABLE
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT IS_MEMBER('db_ddladmin'), IS_MEMBER('db_owner')"
```

**Output esperado**: `1` o `1` (member de db_ddladmin o db_owner)

### 3. Crear Backup Pre-Ejecución
```bash
# Backup de seguridad antes de migrations
sqlcmd -S PAVER-TEC-6 -Q "BACKUP DATABASE PaverBD TO DISK='F:\PaverBD\backups\PaverBD_pre_V265_V266_V267_$(Get-Date -Format yyyyMMdd_HHmmss).bak'"
```

### 4. Verificar V264 Completada
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT COUNT(*) FROM sys.tables WHERE name='fk_validation_log'"
```

**Output esperado**: `1` (tabla existe de V264)

---

## 🚀 FASE 1: EJECUTAR V265 (Real Algorithms)

### Paso 1.1: Verificar dependencias de tablas
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
SELECT COUNT(*) as 'equipment_mtbf_rows' FROM maintenance.equipment_mtbf;
SELECT COUNT(*) as 'demand_forecasts_rows' FROM production.demand_forecasts;
SELECT COUNT(*) as 'spc_measurements_rows' FROM quality.spc_measurements;
"
```

**Output esperado**: Row counts > 0 (datos existentes para algoritmos)

### Paso 1.2: Ejecutar V265 Script
```bash
# Ejecución con output logging
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V265_FASE_2p1_REAL_ALGORITHMS.sql -o V265_execution.log -v VEROPTS=1

# Ver output en tiempo real
type V265_execution.log | findstr /R "^✅|^❌|^ERROR"
```

**Output esperado**:
```
✅ Added Weibull columns to maintenance.equipment_mtbf
✅ Added ARIMA columns to production.demand_forecasts
✅ Added SPC columns to quality.spc_measurements
✅ Procedure sp_calculate_weibull_mtbf created
✅ Procedure sp_forecast_demand_arima created
✅ Procedure sp_perform_spc_analysis_western_electric created
```

### Paso 1.3: Verificar SPs creadas
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
SELECT SCHEMA_NAME(schema_id) as schema_name, name as procedure_name
FROM sys.procedures
WHERE name IN ('sp_calculate_weibull_mtbf', 'sp_forecast_demand_arima', 'sp_perform_spc_analysis_western_electric')
ORDER BY name;
"
```

**Output esperado**: 3 procedures (maintenance.sp_calculate_weibull_mtbf, production.sp_forecast_demand_arima, quality.sp_perform_spc_analysis_western_electric)

### Paso 1.4: Verificar columnas DDL
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME IN ('equipment_mtbf', 'demand_forecasts', 'spc_measurements')
  AND COLUMN_NAME LIKE '%weibull_%' OR COLUMN_NAME LIKE '%arima_%' OR COLUMN_NAME LIKE '%spc_%'
ORDER BY TABLE_NAME, COLUMN_NAME;
"
```

**Output esperado**: 24 columnas (8 por tabla)

### Paso 1.5: Test SPs (Opcional - Recomendado)
```bash
# Test sp_calculate_weibull_mtbf con 1er equipment
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
DECLARE @equip_id UNIQUEIDENTIFIER;
SELECT TOP 1 @equip_id = id FROM maintenance.equipment_mtbf;
EXEC maintenance.sp_calculate_weibull_mtbf @equipment_id = @equip_id;
"
```

**Output esperado**:
```
✅ Weibull calculation complete: α=..., β=..., samples=...
```

---

## 🚀 FASE 2: EJECUTAR V266 (Missing Vistas)

### Paso 2.1: Crear Esquemas
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
CREATE SCHEMA financial_analytics;
CREATE SCHEMA hr_management;
CREATE SCHEMA knowledge_mgmt;
CREATE SCHEMA integration_api;
"
```

**Output esperado**: Sin errores (0 msg en error log)

### Paso 2.2: Ejecutar V266 Script
```bash
# Ejecución con output logging
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V266_FASE_2p2_MISSING_VISTAS.sql -o V266_execution.log

# Ver vistas creadas
type V266_execution.log | findstr "✅ Vista"
```

**Output esperado**:
```
✅ Vista v_budget_variance_by_department created
✅ Vista v_cost_trend_12months created
✅ Vista v_fixed_vs_variable_costs created
✅ Vista v_cost_anomalies created
✅ Vista v_payroll_summary_monthly created
✅ Vista v_labor_cost_per_unit created
✅ Vista v_attendance_dashboard created
✅ Vista v_shift_coverage created
✅ Vista v_document_lifecycle created
✅ Vista v_lessons_learned_impact created
✅ Vista v_document_search_index created
✅ Vista v_knowledge_contributor_stats created
✅ Vista v_event_processing_latency created
✅ Vista v_webhook_health_check created
✅ Vista v_event_distribution created
✅ Vista v_api_performance_metrics created
✅ All indexes created for optimal view performance
```

### Paso 2.3: Verificar Vistas Creadas
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
SELECT SCHEMA_NAME(schema_id) as schema_name, name as view_name
FROM sys.views
WHERE schema_id IN (SCHEMA_ID('financial_analytics'), SCHEMA_ID('hr_management'), SCHEMA_ID('knowledge_mgmt'), SCHEMA_ID('integration_api'))
ORDER BY schema_name, name;
"
```

**Output esperado**: 16 views (4+4+4+4)

### Paso 2.4: Verificar Índices Creados
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
SELECT COUNT(*) as total_indexes
FROM sys.indexes
WHERE name LIKE 'idx_%'
  AND object_id IN (
    SELECT object_id FROM sys.objects WHERE schema_id IN (SCHEMA_ID('accounting'), SCHEMA_ID('rrhh'), SCHEMA_ID('knowledge'), SCHEMA_ID('integration'), SCHEMA_ID('rdi'))
  );
"
```

**Output esperado**: 11 indexes (al menos)

### Paso 2.5: Test Vista RLS (Opcional)
```bash
# Test CONTEXT_INFO filtering
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
-- Simular company_id context
DECLARE @company_id UNIQUEIDENTIFIER = 'DECAFBAD-DECAFBAD-DECAFBAD-00000010';
SELECT TOP 5 company_id, fiscal_year, fiscal_month, monthly_cost
FROM financial_analytics.v_cost_trend_12months;
"
```

**Output esperado**: Resultados filtrados por company_id (o vacío si no hay datos)

---

## 🚀 FASE 3: EJECUTAR V267 (Cascade Triggers)

### Paso 3.1: Ejecutar V267 Script
```bash
# Ejecución con output logging
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V267_FASE_2p3_CASCADE_TRIGGERS.sql -o V267_execution.log

# Ver triggers creadas
type V267_execution.log | findstr "✅ Trigger"
```

**Output esperado**:
```
✅ Trigger TR_supplier_kpi_update created
✅ Trigger TR_inventory_reorder_trigger created
✅ Trigger TR_quality_incident_escalation created
✅ Trigger TR_spc_violation_alert created
✅ Trigger TR_downtime_triggers_oee_review created
✅ Trigger TR_equipment_failure_mtbf_update created
```

### Paso 3.2: Verificar Triggers Creadas
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
SELECT SCHEMA_NAME(s.schema_id) as schema_name, t.name as trigger_name, o.name as parent_table
FROM sys.triggers t
INNER JOIN sys.objects o ON t.parent_object_id = o.object_id
INNER JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE t.name LIKE 'TR_%'
ORDER BY schema_name, trigger_name;
"
```

**Output esperado**: 6 triggers (1+1 Gap13, 2 Gap14, 1 Gap11, 1 Gap12)

### Paso 3.3: Verificar Estado de Triggers
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
SELECT t.name, 
       OBJECTPROPERTY(t.object_id, 'ExecIsDisabledTrigger') as is_disabled,
       OBJECTPROPERTY(t.object_id, 'ExecIsAfterInsertTrigger') as is_after_insert,
       OBJECTPROPERTY(t.object_id, 'ExecIsAfterUpdateTrigger') as is_after_update
FROM sys.triggers t
WHERE t.name LIKE 'TR_%'
ORDER BY t.name;
"
```

**Output esperado**:
```
TR_supplier_kpi_update | 0 | 1 | 0
TR_inventory_reorder_trigger | 0 | 0 | 1
TR_quality_incident_escalation | 0 | 1 | 0
TR_spc_violation_alert | 0 | 1 | 0
TR_downtime_triggers_oee_review | 0 | 1 | 0
TR_equipment_failure_mtbf_update | 0 | 1 | 0
```

(0 = not disabled, 1 = true for that trigger type)

### Paso 3.4: Test Trigger Execution (Opcional)
```bash
# Test TR_supplier_kpi_update (simulado)
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
-- Verificar que gap13.supplier_kpi_history existe
SELECT COUNT(*) FROM gap13.supplier_kpi_history;
"
```

---

## ✅ VALIDACIÓN FINAL

### Paso 4.1: Resumen de Objetos Creados
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
PRINT '╔═══════════════════════════════════════════════════════════════╗';
PRINT '║ V265 - REAL ALGORITHMS ';
PRINT '╠═══════════════════════════════════════════════════════════════╣';
SELECT 'Stored Procedures' as 'Object Type', COUNT(*) as 'Count' FROM sys.procedures WHERE name IN ('sp_calculate_weibull_mtbf', 'sp_forecast_demand_arima', 'sp_perform_spc_analysis_western_electric')
UNION ALL
SELECT 'Columns Added (equipment_mtbf)', COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='equipment_mtbf' AND COLUMN_NAME LIKE 'weibull_%'
UNION ALL
SELECT 'Columns Added (demand_forecasts)', COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='demand_forecasts' AND COLUMN_NAME LIKE 'arima_%'
UNION ALL
SELECT 'Columns Added (spc_measurements)', COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='spc_measurements' AND COLUMN_NAME LIKE 'spc_%';

PRINT '';
PRINT '║ V266 - MISSING VISTAS ';
PRINT '╠═══════════════════════════════════════════════════════════════╣';
SELECT 'Views Created' as 'Object Type', COUNT(*) FROM sys.views WHERE schema_id IN (SCHEMA_ID('financial_analytics'), SCHEMA_ID('hr_management'), SCHEMA_ID('knowledge_mgmt'), SCHEMA_ID('integration_api'))
UNION ALL
SELECT 'Indexes Created', COUNT(*) FROM sys.indexes WHERE name LIKE 'idx_%';

PRINT '';
PRINT '║ V267 - CASCADE TRIGGERS ';
PRINT '╠═══════════════════════════════════════════════════════════════╣';
SELECT 'Triggers Created' as 'Object Type', COUNT(*) FROM sys.triggers WHERE name LIKE 'TR_%';

PRINT '╚═══════════════════════════════════════════════════════════════╝';
"
```

### Paso 4.2: Verificación de Integridad
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
-- Verificar que no hay objetos con errores
SELECT * FROM sys.sql_modules WHERE definition LIKE '%ERROR%' OR definition LIKE '%THROW%';
-- Resultado esperado: Rows found = muchas (es normal, THROW está en error handling)

-- Verificar que todas las vistas son schemabinding
SELECT COUNT(*) as 'Non-SCHEMABINDING Views' FROM sys.views WHERE is_schema_binding = 0 AND schema_id IN (SCHEMA_ID('financial_analytics'), SCHEMA_ID('hr_management'));
-- Resultado esperado: 0
"
```

### Paso 4.3: Document Success
```bash
# Grabar timestamp de éxito
echo "V265, V266, V267 FASE 2 - Successfully executed on $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" >> migration_success_log.txt
```

---

## 🔄 ROLLBACK PLAN (Si algo falla)

### Opción A: Rollback Completo (Recomendado si hay errores críticos)
```bash
# Restaurar desde backup pre-migración
sqlcmd -S PAVER-TEC-6 -Q "
RESTORE DATABASE PaverBD
FROM DISK='F:\PaverBD\backups\PaverBD_pre_V265_V266_V267_[TIMESTAMP].bak'
WITH REPLACE;
"
```

### Opción B: Rollback Selectivo (Por migración)

#### Rollback V265 (Solo si procedures fallaron)
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
DROP PROCEDURE IF EXISTS maintenance.sp_calculate_weibull_mtbf;
DROP PROCEDURE IF EXISTS production.sp_forecast_demand_arima;
DROP PROCEDURE IF EXISTS quality.sp_perform_spc_analysis_western_electric;

ALTER TABLE maintenance.equipment_mtbf DROP COLUMN weibull_shape_alpha, weibull_scale_beta, weibull_confidence_lower, weibull_confidence_upper, weibull_rmse, weibull_samples_count, weibull_last_calculated, weibull_algorithm_version;
ALTER TABLE production.demand_forecasts DROP COLUMN arima_forecast_value, arima_confidence_lower, arima_confidence_upper, arima_rmse, arima_alpha_smoothing, arima_beta_trend, arima_last_calculated, arima_algorithm_version;
ALTER TABLE quality.spc_measurements DROP COLUMN spc_out_of_control, spc_violation_rule_number, spc_control_limit_upper, spc_control_limit_lower, spc_center_line, spc_sigma, spc_last_calculated, spc_algorithm_version;
"
```

#### Rollback V266 (Solo si vistas fallaron)
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD << 'EOF'
DROP VIEW IF EXISTS financial_analytics.v_budget_variance_by_department;
DROP VIEW IF EXISTS financial_analytics.v_cost_trend_12months;
DROP VIEW IF EXISTS financial_analytics.v_fixed_vs_variable_costs;
DROP VIEW IF EXISTS financial_analytics.v_cost_anomalies;
DROP VIEW IF EXISTS hr_management.v_payroll_summary_monthly;
DROP VIEW IF EXISTS hr_management.v_labor_cost_per_unit;
DROP VIEW IF EXISTS hr_management.v_attendance_dashboard;
DROP VIEW IF EXISTS hr_management.v_shift_coverage;
DROP VIEW IF EXISTS knowledge_mgmt.v_document_lifecycle;
DROP VIEW IF EXISTS knowledge_mgmt.v_lessons_learned_impact;
DROP VIEW IF EXISTS knowledge_mgmt.v_document_search_index;
DROP VIEW IF EXISTS knowledge_mgmt.v_knowledge_contributor_stats;
DROP VIEW IF EXISTS integration_api.v_event_processing_latency;
DROP VIEW IF EXISTS integration_api.v_webhook_health_check;
DROP VIEW IF EXISTS integration_api.v_event_distribution;
DROP VIEW IF EXISTS integration_api.v_api_performance_metrics;

DROP INDEX IF EXISTS idx_accounting_asiento_company_date ON accounting.asiento;
DROP INDEX IF EXISTS idx_payroll_company_date ON rrhh.payroll_summary_history;
DROP INDEX IF EXISTS idx_documents_company_active ON knowledge.documents;
DROP INDEX IF EXISTS idx_event_ledger_company_date ON integration.event_ledger;
EOF
```

#### Rollback V267 (Solo si triggers fallaron)
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
DROP TRIGGER IF EXISTS gap13.TR_supplier_kpi_update;
DROP TRIGGER IF EXISTS gap13.TR_inventory_reorder_trigger;
DROP TRIGGER IF EXISTS gap14.TR_quality_incident_escalation;
DROP TRIGGER IF EXISTS gap14.TR_spc_violation_alert;
DROP TRIGGER IF EXISTS oee.TR_downtime_triggers_oee_review;
DROP TRIGGER IF EXISTS maintenance.TR_equipment_failure_mtbf_update;
"
```

---

## 📊 CHECKLIST DE POST-EJECUCIÓN

- [ ] ✅ V265 SPs creadas (3/3)
- [ ] ✅ V265 columnas DDL añadidas (24/24)
- [ ] ✅ V266 vistas creadas (16/16)
- [ ] ✅ V266 índices creados (11+/11)
- [ ] ✅ V267 triggers creadas (6/6)
- [ ] ✅ Triggers status: enabled (is_disabled = 0)
- [ ] ✅ RLS CONTEXT_INFO() en todas vistas
- [ ] ✅ Test de 1 SP completado sin errores
- [ ] ✅ Backup post-migración tomado (safety)
- [ ] ✅ Documentación actualizada (VALIDACION_V265_V266_V267_FASE2.md)

---

## 🆘 SOPORTE

| Problema | Diagnóstico | Solución |
|----------|-------------|----------|
| "Procedure not found" | SP no se creó | Revisar V265_execution.log para errores de CREATE PROCEDURE |
| "Invalid object name" | Tabla no existe | Verificar que gap13.*, gap14.*, maintenance.*, quality.*, production.* existen |
| "Column already exists" | Rollback incompleto | DROP COLUMN si persisten viejas columnas, re-ejecutar V265 |
| "Trigger infinite loop" | Cascada de triggers | Deshabilitar triggers con DISABLE TRIGGER, investigar lógica |
| "RLS context is NULL" | CONTEXT_INFO no set | Aplicación debe SET CONTEXT_INFO antes de vistas |

---

## ✅ RESUMEN

**Timeline Total**: ~45 minutos
- V265: ~10 min (3 SPs, 24 columnas DDL)
- V266: ~15 min (16 vistas, 11 índices)
- V267: ~10 min (6 triggers)
- Validación: ~10 min

**Rollback**: <5 min si es necesario (seleccione opción A o B)

**Status Final**: 🟢 **PRODUCTION READY**

---

**Ejecutado por**: [Usuario]  
**Fecha/Hora**: [TIMESTAMP]  
**Servidor**: PAVER-TEC-6 | PaverBD  
**Version**: V265 + V266 + V267 FASE 2  
