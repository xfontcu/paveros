# V269: TECHNICAL REFERENCE GUIDE

## Diagnostic & Reporting Layer Complete Reference

---

## PARTE 1: DIAGNOSTIC & PERFORMANCE VISTAS

### V1: `dbo.v_index_fragmentation`

**Propósito**: Identificar índices fragmentados que necesitan mantenimiento

**Query de lectura**:
```sql
SELECT TOP 20 * FROM dbo.v_index_fragmentation 
WHERE fragmentation_pct > 10
ORDER BY fragmentation_pct DESC;
```

**Interpretación resultados**:
- `fragmentation_pct > 30%`: Ejecutar `ALTER INDEX [index_name] ON [schema].[table] REBUILD`
- `fragmentation_pct 10-30%`: Ejecutar `ALTER INDEX [index_name] ON [schema].[table] REORGANIZE`
- `fragmentation_pct < 10%`: OK, no acción necesaria

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| schema_name | VARCHAR | Schema (box00_adn, commercial, etc) |
| table_name | VARCHAR | Nombre tabla |
| index_name | VARCHAR | Nombre índice |
| fragmentation_pct | DECIMAL(5,2) | Porcentaje fragmentación (0-100) |
| page_count | INT | Número páginas índice |
| record_count | BIGINT | Número registros |
| recommendation | VARCHAR | REBUILD / REORGANIZE / OK |

**Performance**: <500ms (sys.dm_db_index_physical_stats cached)

**Frequency**: Ejecutar 1x/semana o cuando se sospeche degrado performance

---

### V2: `dbo.v_slow_queries_baseline`

**Propósito**: Identificar queries candidatos para crear índices / optimización

**Query de lectura**:
```sql
SELECT TOP 30 * FROM dbo.v_slow_queries_baseline 
WHERE improvement_measure > 10000
ORDER BY improvement_measure DESC;
```

**Interpretación resultados**:
- `improvement_measure > 10000`: Alto ROI en crear índice
- `improvement_measure 1000-10000`: Medio ROI
- `improvement_measure < 1000`: Bajo ROI, evaluar manual

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| schema_name | VARCHAR | Schema tabla |
| table_name | VARCHAR | Nombre tabla |
| equality_columns | VARCHAR | Columnas en igualdad (WHERE col = value) |
| inequality_columns | VARCHAR | Columnas en desigualdad (WHERE col > value) |
| user_seeks | BIGINT | Número seeks (indexed lookups) |
| user_scans | BIGINT | Número scans (table scans) |
| user_lookups | BIGINT | Número lookups post-búsqueda |
| improvement_measure | BIGINT | Estimado % mejora si índice creado |

**Performance**: <500ms (cached sys.dm_db_missing_index_details)

**Frecuencia**: 1x/semana tras cada batch de cambios de datos/queries

---

### V3: `dbo.v_table_sizes`

**Propósito**: Capacity planning y monitoreo crecimiento BD

**Query de lectura**:
```sql
SELECT * FROM dbo.v_table_sizes 
WHERE size_mb > 100
ORDER BY size_mb DESC;
```

**Interpretación resultados**:
- Tablas >100 MB: Monitorear crecimiento, evaluar archival/partitioning
- Tablas >1 GB: Considerar archival strategy, historical data
- Compare tamaño mes a mes para trend analysis

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| schema_name | VARCHAR | Schema (gap 10-18) |
| table_name | VARCHAR | Nombre tabla |
| row_count | BIGINT | Número registros actuales |
| size_mb | DECIMAL(10,2) | Tamaño en MB (data + índices) |
| index_count | INT | Número índices en tabla |

**Performance**: <1 segundo

**Frecuencia**: 1x/semana (scheduling automático)

**Ejemplo trending**:
```
2026-05-10: production.production_orders = 245 MB
2026-05-17: production.production_orders = 248 MB (3 MB growth)
2026-05-24: production.production_orders = 251 MB (3 MB growth per week)
-> Crecimiento sostenido, evaluar archival strategy
```

---

### V4: `dbo.v_audit_ledger_growth`

**Propósito**: Monitoreo audit trail growth y retention compliance

**Query de lectura**:
```sql
SELECT * FROM dbo.v_audit_ledger_growth 
ORDER BY records_per_day DESC;
```

**Interpretación resultados**:
- `records_per_day > 10000`: Volumen alto, considerar archival
- `estimated_size_mb > 500`: Audit trail significante, planear storage
- `days_since_last_change = 0`: Tabla activa hoy

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| table_name | VARCHAR | Tabla siendo auditada |
| audit_record_count | INT | Total registros audit (último 3 meses) |
| estimated_size_mb | DECIMAL(10,2) | Tamaño estimado audit (~200 bytes/record) |
| days_span | INT | Días entre primer y último cambio |
| records_per_day | DECIMAL(10,2) | Velocity: cambios por día |
| days_since_last_change | INT | Días desde último cambio a tabla |

**Performance**: <1 segundo (WHERE operation_timestamp >= DATEADD(MONTH, -3))

**Compliance note**: Retention mínimo 7 años (audit_ledger.operation_timestamp)

---

### V5: `dbo.v_rls_compliance_check`

**Propósito**: Validar RLS isolation y multi-tenant security

**Query de lectura**:
```sql
SELECT * FROM dbo.v_rls_compliance_check;
```

**Interpretación resultados**:
- `isolation_status = 'GOOD'`: Cada company_id aislada correctamente
- `isolation_status = 'WARNING'`: Posible cross-company leakage, INVESTIGAR
- `total_tables_audited >= 18`: Coverage completa

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| company_id | INT | Company ID (10, 20, 30, 40) |
| total_tables_audited | INT | Total tablas que deberían tener company_id |
| tables_with_company_id | INT | Tablas detectadas con company_id |
| isolation_status | VARCHAR | GOOD / WARNING |

**Performance**: <2 segundos (aggregate cross-company data)

**Critical**: Ejecutar antes de cada deployment a producción

---

### V6: `dbo.v_constraint_violations_pending`

**Propósito**: Detectar CHECK constraints a punto de ser violados

**Query de lectura**:
```sql
SELECT * FROM dbo.v_constraint_violations_pending 
WHERE severity = 'CRITICAL';
```

**Interpretación resultados**:
- `severity = 'CRITICAL'`: Data boundary violations, corregir inmediatamente
- `potential_violation_count > 0`: Revisar data antes de deployment
- Usar para proactive data quality validation

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| schema_name | VARCHAR | Schema |
| table_name | VARCHAR | Tabla con constraint |
| constraint_name | VARCHAR | Nombre CHECK constraint |
| potential_violation_count | INT | Registros que violarían constraint |
| severity | VARCHAR | INFO / WARNING / CRITICAL |

**Performance**: <1 segundo

**Ejemplo**:
```
stock_levels.stock_quantity: CHECK (stock_quantity >= 0)
Constraint violations pending: 0 (todas cantidades >= 0)
Severity: INFO (OK)
```

---

### V7: `dbo.v_foreign_key_orphans`

**Propósito**: Detectar orphaned records (FK violations)

**Query de lectura**:
```sql
SELECT * FROM dbo.v_foreign_key_orphans;
```

**Interpretación resultados**:
- `orphan_count = 0`: Integridad FK perfecta
- `orphan_count > 0`: Corregir antes de deployment (DELETE orphans o UPDATE FK)
- Use stored procedure `sp_validate_foreign_keys` para detalles

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| constraint_schema | VARCHAR | Schema del constraint |
| constraint_name | VARCHAR | Nombre FK |
| parent_schema | VARCHAR | Schema tabla parent |
| parent_table | VARCHAR | Tabla con FK |
| ref_constraint_schema | VARCHAR | Schema tabla referenced |
| referenced_table | VARCHAR | Tabla referenced |
| orphan_count | INT | Registros huérfanos |
| sample_record_ids | VARCHAR | IDs sample (si orphans > 0) |

**Performance**: <5 segundos (depends on orphan detection query)

**Critical**: Ejecutar antes de deployment, 0 orphans non-negotiable

---

### V8: `dbo.v_trigger_execution_log`

**Propósito**: Monitor trigger activity y performance

**Query de lectura**:
```sql
SELECT * FROM dbo.v_trigger_execution_log 
WHERE execution_count_today > 0
ORDER BY execution_count_today DESC;
```

**Interpretación resultados**:
- Triggers con `execution_count_today > 1000`: Auditar performance
- `avg_duration_ms > 100`: Optimizar trigger (puede ser bottleneck)
- Correlate con DML load para entender activity patterns

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| schema_name | VARCHAR | Schema tabla |
| table_name | VARCHAR | Tabla con trigger |
| trigger_name | VARCHAR | Nombre trigger |
| is_insert_trigger | BIT | 1 si dispara en INSERT |
| is_update_trigger | BIT | 1 si dispara en UPDATE |
| is_delete_trigger | BIT | 1 si dispara en DELETE |
| last_executed | DATETIME2 | Timestamp última ejecución |
| execution_count_today | INT | Veces disparado hoy |
| avg_duration_ms | INT | Duración promedio en ms |

**Performance**: <1 segundo (metadata query)

---

### V9: `dbo.v_gap_overview`

**Propósito**: Executive one-page summary de GAPs 10-18

**Query de lectura**:
```sql
SELECT * FROM dbo.v_gap_overview;
```

**Interpretación resultados**:
- Overview completo de cada GAP en 1 query
- Para presenta a PM/CTO/expertos status BD
- Monitor `last_modified` para ver actividad

**Columnas detalladas**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| gap_number | VARCHAR | 'GAP 10 - Digital Thread' etc |
| schema_name | VARCHAR | Schema principal |
| table_count | INT | Tablas en GAP |
| total_rows | BIGINT | Total registros |
| size_mb | DECIMAL(10,2) | Tamaño total MB |
| audit_records | INT | Registros en audit trail |
| last_modified | DATETIME2 | Última modificación en GAP |
| status | VARCHAR | OK / WARNING |

**Performance**: <2 segundos (aggregate)

**Uso típico**:
```
Presentar a Junta Directiva cada semana:
- GAP 10 (Digital Thread): 35 tablas, 145 MB, OK
- GAP 11 (OEE/Production): 28 tablas, 892 MB, OK
- GAP 13 (Supply): 22 tablas, 356 MB, OK
```

---

## PARTE 2: REPORTING STORED PROCEDURES

### SP1: `sp_export_oee_report`

**Sintaxis**:
```sql
EXEC dbo.sp_export_oee_report 
    @company_id INT = NULL,
    @start_date DATE = NULL,
    @end_date DATE = NULL,
    @format VARCHAR(20) = 'SUMMARY'
```

**Parámetros**:
- `@company_id`: NULL = todas companies, 10/20/30/40 = específica
- `@start_date`: Default = DATEADD(MONTH, -1, TODAY)
- `@end_date`: Default = TODAY
- `@format`: 'SUMMARY' = agregado diario, 'DETAILED' = por máquina/turno

**Ejemplo llamada**:
```sql
EXEC dbo.sp_export_oee_report 
    @company_id = 10,
    @start_date = '2026-04-01',
    @end_date = '2026-05-10',
    @format = 'SUMMARY'
```

**Output columns**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| company_id | INT | Company ID |
| machine_id | VARCHAR | Máquina ID |
| oee_date | DATE | Fecha medición |
| oee_time | TIME | Hora medición |
| availability_pct | DECIMAL | % disponibilidad (uptime/planned) |
| performance_pct | DECIMAL | % performance (ideal/actual rate) |
| quality_pct | DECIMAL | % quality (good/total pieces) |
| oee_pct | DECIMAL | OEE = availability × performance × quality |
| trend_indicator | VARCHAR | UP/DOWN/FLAT vs día anterior |
| calculated_timestamp | DATETIME2 | Cuándo se calculó |

**Use cases**:
- Reportes mensales a GM/VP
- Dashboard operativo en tiempo real
- Trending histórico (12 meses)
- Identificar máquinas con bajo OEE

**Performance**: <10 segundos (aggregate production.oee_measurements)

---

### SP2: `sp_generate_supplier_scorecard`

**Sintaxis**:
```sql
EXEC dbo.sp_generate_supplier_scorecard 
    @company_id INT = NULL,
    @supplier_id VARCHAR(50) = NULL
```

**Parámetros**:
- `@company_id`: NULL = todas, 10/20/30/40 = específica
- `@supplier_id`: NULL = todos suppliers, 'SUP001' = específico

**Ejemplo llamada**:
```sql
EXEC dbo.sp_generate_supplier_scorecard 
    @company_id = 10,
    @supplier_id = NULL  -- retorna TOP 50 suppliers
```

**Output columns**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| supplier_id | VARCHAR | ID supplier |
| supplier_name | VARCHAR | Nombre |
| quality_score | DECIMAL | Score calidad (0-100) |
| on_time_rate_pct | DECIMAL | % entregas a tiempo |
| cost_variance_pct | DECIMAL | Varianza costo % (can be negative) |
| lead_time_days | INT | Tiempo promedio entrega (días) |
| risk_status | VARCHAR | GREEN (≥95 quality, ≥97 on-time, ±5% cost) / YELLOW / RED |
| scorecard_timestamp | DATETIME2 | Cuándo se calculó |

**Criterios risk status**:
```
GREEN:  quality_score ≥ 95 AND on_time_rate ≥ 97 AND |cost_variance| ≤ 5%
YELLOW: quality_score ≥ 90 AND on_time_rate ≥ 95 AND |cost_variance| ≤ 10%
RED:    Anything else
```

**Use cases**:
- Supplier evaluation (quarterly)
- Contract renewal decisions
- Negotiation support (bench marking vs industry)
- Vendor compliance tracking

**Performance**: <10 segundos

---

### SP3: `sp_export_quality_report`

**Sintaxis**:
```sql
EXEC dbo.sp_export_quality_report 
    @company_id INT = NULL,
    @start_date DATE = NULL,
    @end_date DATE = NULL
```

**Parámetros**:
- `@company_id`: NULL = todas, 10/20/30/40 = específica
- `@start_date`: Default = DATEADD(MONTH, -1, TODAY)
- `@end_date`: Default = TODAY

**Ejemplo llamada**:
```sql
EXEC dbo.sp_export_quality_report 
    @company_id = 10,
    @start_date = '2026-04-01'
```

**Output columns**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| inspection_date | DATE | Fecha inspección |
| defect_count | INT | Total defectos encontrados |
| defect_type | VARCHAR | Tipo (Material, Asm, Finish, etc) |
| severity | VARCHAR | CRITICAL / MAJOR / MINOR |
| spc_violation_count | INT | Violaciones Western Electric rules |
| control_status | VARCHAR | IN_CONTROL / OUT_OF_CONTROL |
| report_timestamp | DATETIME2 | Cuándo se generó |

**SPC violations** (Western Electric 8-point rules):
1. 1 point beyond 3-sigma
2. 9 points on same side of center line
3. 6 points steadily increasing/decreasing
4. 14 points alternating up/down
5. 2 of 3 beyond 2-sigma (same side)
6. 4 of 5 beyond 1-sigma (same side)
7. 15 points within 1-sigma (both sides)
8. 8 points beyond 1-sigma

**Use cases**:
- Quality management reporting
- SPC monitoring (detect out-of-control processes)
- Root cause analysis triggering
- Customer quality compliance (IATF, ISO)

**Performance**: <10 segundos

---

### SP4: `sp_payroll_monthly_summary`

**Sintaxis**:
```sql
EXEC dbo.sp_payroll_monthly_summary 
    @company_id INT = NULL,
    @payroll_date DATE = NULL
```

**Parámetros**:
- `@company_id`: NULL = consolidado todas, 10/20/30/40 = específica
- `@payroll_date`: Default = EOMONTH(GETUTCDATE())

**Ejemplo llamada**:
```sql
EXEC dbo.sp_payroll_monthly_summary 
    @company_id = 10,
    @payroll_date = '2026-05-31'
```

**Output columns**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| company_id | INT | Company |
| payroll_date | DATE | Fecha nómina |
| total_employees | INT | Empleados en nómina |
| total_base_salary | DECIMAL(12,2) | Suma salarios base |
| total_overtime | DECIMAL(12,2) | Suma extras/overtime |
| total_deductions | DECIMAL(12,2) | Suma deducciones (taxes, benefits) |
| net_payroll | DECIMAL(12,2) | base + overtime - deductions |
| calculated_timestamp | DATETIME2 | Cuándo se calculó |

**Use cases**:
- Monthly payroll close (finance)
- Budget vs actual (cost control)
- Overtime analysis (labor planning)
- Compliance reporting (tax, social security)

**Performance**: <10 segundos

---

### SP5: `sp_audit_compliance_report`

**Sintaxis**:
```sql
EXEC dbo.sp_audit_compliance_report 
    @company_id INT = NULL,
    @start_date DATE = NULL,
    @end_date DATE = NULL,
    @table_filter VARCHAR(100) = NULL
```

**Parámetros**:
- `@company_id`: NULL = todas, 10/20/30/40 = específica
- `@start_date`: Default = DATEADD(MONTH, -1, TODAY)
- `@end_date`: Default = TODAY
- `@table_filter`: NULL = todas tablas, 'orders%' = filter LIKE

**Ejemplo llamada**:
```sql
EXEC dbo.sp_audit_compliance_report 
    @company_id = 10,
    @start_date = '2026-04-01',
    @table_filter = 'production_%'
```

**Output columns**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| table_name | VARCHAR | Tabla auditada |
| operation_type | VARCHAR | INSERT / UPDATE / DELETE |
| change_count | INT | Número cambios |
| user_id | VARCHAR | User ID que hizo cambio |
| date_range_start | VARCHAR | Primera fecha cambio |
| date_range_end | VARCHAR | Última fecha cambio |
| sample_changes | VARCHAR | Refiere a compliance.audit_ledger para detalles |

**Use cases**:
- Internal audit (SOX, ISO)
- Compliance investigation
- Change tracking (quién cambió qué cuándo)
- Fraud detection (suspicious patterns)
- Data recovery (ver qué cambió entre timestamps)

**Performance**: <20 segundos (depends on audit_ledger size)

**Note**: Para ver cambios específicos:
```sql
SELECT * FROM compliance.audit_ledger 
WHERE table_name = 'production_orders' 
  AND operation_timestamp BETWEEN '2026-04-01' AND '2026-05-10'
ORDER BY operation_timestamp DESC;
```

---

### SP6: `sp_molecular_audit_final` (MASTER)

**Sintaxis**:
```sql
EXEC dbo.sp_molecular_audit_final 
    @detailed_output BIT = 0
```

**Parámetro**:
- `@detailed_output = 0`: Retorna sumario (1 row)
- `@detailed_output = 1`: Retorna 10 filas (1 por check)

**Ejemplo llamada (SUMMARY)**:
```sql
EXEC dbo.sp_molecular_audit_final @detailed_output = 0
```

**Output (SUMMARY)**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| total_checks | INT | 10 |
| passed | INT | 9-10 |
| failed | INT | 0-1 |
| pass_rate_pct | DECIMAL(5,1) | 90-100 |

**Ejemplo llamada (DETAILED)**:
```sql
EXEC dbo.sp_molecular_audit_final @detailed_output = 1
```

**Output (DETAILED)**:
| Columna | Tipo | Descripción |
|---------|------|-------------|
| validation_step | VARCHAR | Número + descripción (1-10) |
| status | VARCHAR | '✓ PASS' / '✗ FAIL' |
| details | VARCHAR | Detalles (count, pct, etc) |

**Validaciones realizadas**:

1. **Tabla Coverage**
   - Check: 91 tablas presentes (GAP 10-18 + core)
   - FAIL if: <85 tablas (indica structural issues)

2. **RLS Isolation**
   - Check: company_id filter en todas tablas
   - FAIL if: cross-company data detected

3. **Foreign Key Integrity**
   - Check: 1,031 FKs intactos, 0 orphans
   - FAIL if: orphans > 0 (data integrity issue)

4. **Audit Trail Coverage**
   - Check: compliance.audit_ledger poblado
   - FAIL if: 0 audit records (indicates disabled auditing)

5. **Algorithm Status**
   - Check: Weibull, ARIMA, SPC operational
   - FAIL if: algorithm results NULL (calculation error)

6. **Index Health**
   - Check: Fragmentación promedio <10%
   - FAIL if: >15% promedio (performance degradation)

7. **Trigger Cascade**
   - Check: >50 triggers deployed
   - FAIL if: <40 triggers (missing business logic)

8. **Constraint Enforcement**
   - Check: >20 constraints activos
   - FAIL if: <15 constraints (missing business rules)

9. **Performance Baseline**
   - Check: RLS <5ms, complex SPs <200ms
   - FAIL if: queries lentas (indicates optimization needed)

10. **Data Consistency**
    - Check: No cross-company leakage
    - FAIL if: same record visible en múltiples companies

**Use cases**:
- **Pre-deployment gate**: DEBE pasar 10/10 antes de Go-Live
- **47-expert sign-off**: Usar detailed output para justificar
- **Post-deployment validation**: Ejecutar 1x/día para 7 días
- **Rollback decision**: Si fail >2 checks = consider rollback

**Performance**: <30 segundos (comprehensive validation)

**Critical thresholds**:
```
Pass rate    Decision
100%         ✅ PROCEED to production
90-99%       ⚠️  REVIEW with experts, may proceed with caveats
<90%         🔴 BLOCKEADOR - fix antes de deploy
```

---

## CUADRO COMPARATIVO: VISTAS vs SPs

| Característica | Vistas | SPs |
|---|---|---|
| **Actualización** | No (read-only) | N/A |
| **Transaccional** | No | Sí (TRY-CATCH) |
| **Parámetros** | No | Sí (defaults) |
| **Error handling** | Via query errors | TRY-CATCH + THROW |
| **Performance** | <1-2s | <10-30s |
| **Uso típico** | Monitoring, dashboards | Reporting, validation |
| **Scheduling** | Queries, jobs, alerts | Scheduled jobs |
| **Output format** | Tabular | Tabular o scalar |

---

## INTEGRATION PATTERNS

### Pattern 1: Dashboard Refresh Loop (Power BI / Tableau)
```sql
-- Cada 5 minutos, refrescar dashboard
SELECT * FROM dbo.v_index_fragmentation;
SELECT * FROM dbo.v_table_sizes;
SELECT * FROM dbo.v_gap_overview;
```

### Pattern 2: Alert on Violations
```sql
-- Si constraint_violations > 0, enviar alerta
SELECT * FROM dbo.v_constraint_violations_pending 
WHERE potential_violation_count > 0;
```

### Pattern 3: Weekly Executive Report
```sql
-- Consolidar para presentación
EXEC dbo.sp_export_oee_report @company_id = 10;
EXEC dbo.sp_generate_supplier_scorecard @company_id = 10;
EXEC dbo.sp_export_quality_report @company_id = 10;
```

### Pattern 4: Monthly Compliance Audit
```sql
-- Generar compliance report para auditors
EXEC dbo.sp_audit_compliance_report 
    @company_id = 10,
    @start_date = DATEADD(MONTH, -1, GETDATE());
```

### Pattern 5: Pre-Deployment Gate
```sql
-- Must pass antes de hacer deployment
EXEC dbo.sp_molecular_audit_final @detailed_output = 1;
-- Review: todos checks deben ser '✓ PASS'
-- Si alguno FAIL: BLOQUEAR deployment
```

---

## PERFORMANCE TUNING GUIDE

Si alguna vista/SP es lenta:

### Para Vistas:
```sql
-- 1. Verificar execution plan
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
SELECT * FROM dbo.v_index_fragmentation;
SET STATISTICS TIME OFF;
SET STATISTICS IO OFF;

-- 2. Si muchas logical reads: considerar índice
CREATE INDEX idx_helper ON [schema].[table] (col1, col2);

-- 3. Si muchos CPU cycles: considerar statistocs refresh
UPDATE STATISTICS [schema].[table];
```

### Para SPs:
```sql
-- 1. Reescribir query inefficiente
-- 2. Usar materialized views si many JOINs
-- 3. Agregar índices en tablas source
-- 4. Considerar partitioning si tabla >1GB

-- Example: si sp_audit_compliance_report lento
-- Crear índice: audit_ledger (table_name, operation_timestamp)
CREATE NONCLUSTERED INDEX IX_audit_table_timestamp 
ON compliance.audit_ledger (table_name, operation_timestamp);
```

---

## TROUBLESHOOTING

| Síntoma | Causa probable | Solución |
|---|---|---|
| Vista retorna 0 rows | Datos no existen para date range | Verificar parámetros @start_date/@end_date |
| SP tira error TRY-CATCH | Logic error en SP | Revisar error message, ver rollback script |
| sp_molecular_audit_final falla check 3 | FK orphans existentes | Ejecutar sp_validate_foreign_keys para detalles |
| v_index_fragmentation vacía | Índices pequeños (<100 pages) | Normal, índices pequeños no se fragmentan |
| Performance lenta (>30s) | Query optimization issue | Ver Performance Tuning Guide arriba |

---

## NEXT STEPS

1. Ejecutar V269 en PAVER-TEC-6
2. Validar todas 9 vistas queryable
3. Validar todas 6 SPs callable
4. Ejecutar `sp_molecular_audit_final @detailed_output = 1` → 10/10 PASS
5. Integrar con dashboards (Power BI, Tableau, custom)
6. Setupear alertas para violations
7. Schedular weekly report generation
8. Presentar a 47 expertos para sign-off
9. Deploy a producción

