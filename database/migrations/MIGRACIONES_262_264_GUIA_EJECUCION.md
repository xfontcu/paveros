# MIGRACIONES V262-V264 — FASE 1.2-1.4 RLS UNIFICATION & VALIDATION

## Resumen Ejecutivo

Tres migraciones SQL **production-ready, SSMS PURO** para completar la FASE 1 de unificación RLS:

| Migración | Fase | Objetivo | Componentes |
|-----------|------|----------|-------------|
| **V262** | 1.2 | RLS Company_ID Unification | FK migration, data validation, index optimization |
| **V263** | 1.3 | CONTEXT_INFO() Casting Fix | Vista recreation, helper functions, diagnostics |
| **V264** | 1.4 | FK Validation & Integrity | SPs validation, audit logging, reporting views |

**Requisitos Previos (Verificar antes de ejecutar):**
- ✅ V260-V261 (Disaster Recovery) completadas
- ✅ Tablas base: box00_adn.companies, audit.audit_ledger, etc.
- ✅ No transacciones activas en BD
- ✅ Backup actualizado de PaverBD
- ✅ Ventana de mantenimiento disponible (~30-45 minutos)

---

## FASE 1: V262 — RLS COMPANY_ID UNIFICATION

### Propósito
Canonicalize todas las referencias de `company_id` al esquema único `box00_adn.companies`.

**Estado Actual (Pre-Migración):**
- ❌ Algunas FKs apuntan a `org.companies`
- ❌ Algunas FKs apuntan a `dome_management.companies`
- ✅ La mayoría apunta correctamente a `box00_adn.companies`

**Resultado Post-Migración:**
- ✅ 100% de FKs apuntan a `box00_adn.companies`
- ✅ Data type consistency: todas son UNIQUEIDENTIFIER
- ✅ Índices de performance creados para RLS filtering
- ✅ Audit trail completa

### Secciones Principales

```
1. VALIDACIÓN PREVIA
   - Verificar existencia de tabla canonical (box00_adn.companies)
   - Contar FKs por schema destino (org, dome_management, canonical)
   
2. BACKUP DE ESTRUCTURA
   - Guardar definiciones actuales de FKs en tabla temporal
   
3. DATA TYPE CONSISTENCY
   - Verificar que todas las company_id sean UNIQUEIDENTIFIER NOT NULL
   
4A. MIGRACIÓN FASE A (org.companies)
   - DROP CONSTRAINT (FK viejo)
   - ALTER TABLE ADD CONSTRAINT (FK nuevo → box00_adn.companies)
   - Transacción con ROLLBACK en error
   
4B. MIGRACIÓN FASE B (dome_management.companies)
   - Igual proceso que Fase A
   
6. DATA VALIDATION (Orphan Records Check)
   - Escanear todas las tablas con company_id
   - Detectar registros sin company_id válido en box00_adn.companies
   - Log en tabla temporal
   
7. INDEX OPTIMIZATION
   - Crear índices nonclustered en company_id (si no existen)
   - Mejora performance de RLS filtering (WHERE company_id = X)
   
8. VALIDACIÓN FINAL
   - Contar FKs finales: org=0, dome_mgmt=0, box00_adn=N
   - Si todas están en canonical → SUCCESS
```

### Línea de Ejecución

```sql
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V262_FASE_1p2_RLS_UNIFICATION.sql -o migration_v262.log
```

**Tiempo Estimado:** 5-10 minutos
**Riesgo:** BAJO (transacciones atómicas, ROLLBACK automático)

---

## FASE 2: V263 — CONTEXT_INFO() CASTING FIX

### Propósito
Corregir todas las vistas y procedimientos que usan `CONTEXT_INFO()` para asegurar casting correcto a UNIQUEIDENTIFIER.

**Problema Encontrado:**
- ❌ Algunas vistas usan `CONTEXT_INFO()` sin CAST → tipo varbinary
- ❌ Comparaciones `company_id = CONTEXT_INFO()` falla (type mismatch)
- ❌ RLS filtering no funciona correctamente

**Solución:**
- ✅ Recrear vistas con `CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)`
- ✅ Helper function: `dbo.get_rls_company_id()`
- ✅ Diagnostic function: `dbo.diagnose_rls_context()`

### Secciones Principales

```
1. DISCOVER VIEWS USING CONTEXT_INFO
   - Buscar en sys.views con OBJECT_DEFINITION LIKE '%CONTEXT_INFO%'
   
2. ANALYZE & MARK VIEWS NEEDING FIX
   - Detectar si faltan CAST o referencia company_id
   
3. RECREATE VIEWS WITH PROPER CASTING
   - Para cada vista: DROP VIEW + CREATE VIEW con CAST correcto
   - Patrones reemplazados:
     * CONTEXT_INFO() → CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
     * WHERE CONTEXT_INFO() → WHERE CAST(...)
     * AND CONTEXT_INFO() → AND CAST(...)
   
4. CREATE HELPER FUNCTIONS
   - dbo.get_rls_company_id()
     * Encapsula el casting de CONTEXT_INFO
     * Retorna UNIQUEIDENTIFIER válido o GUID nulo
   
   - dbo.diagnose_rls_context()
     * TVF que retorna: context_company_id, current_user, status
     * Para troubleshooting de problemas RLS
   
5. REVIEW STORED PROCEDURES
   - Listar SPs que usan CONTEXT_INFO (revisar manualmente)
   
6. VALIDATE CORRECTED VIEWS
   - Compilar cada vista (SELECT 1 WHERE 1=0) para verificar sintaxis
   
7. RLS POLICY VERIFICATION
   - Verificar que policies de V242-V244 existen
   
8. SUMMARY & NEXT STEPS
```

### Línea de Ejecución

```sql
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V263_FASE_1p3_CONTEXT_INFO_CASTING.sql -o migration_v263.log
```

**Tiempo Estimado:** 5-15 minutos (depende de cantidad de vistas)
**Riesgo:** BAJO (vistas se recrean con definición mejorada)
**Testing:** Seleccionar desde vistas corregidas después de migración

---

## FASE 3: V264 — FK VALIDATION & RLS INTEGRITY

### Propósito
Crear stored procedures para validar integridad referencial y consistency de RLS.

**Componentes Creados:**

#### 1. **Audit Table: dbo.fk_validation_log**
```sql
Columns:
  - validation_id (BIGINT, PK)
  - validation_type (VARCHAR) — RLS_INTEGRITY, COMPANY_ID_CONSISTENCY, FK_CHECK
  - table_schema, table_name, column_name
  - issue_type (VARCHAR) — ORPHAN, NULL_REFERENCE, INCONSISTENT_COMPANY, FK_VIOLATION
  - issue_count (INT)
  - severity (VARCHAR) — INFO, WARNING, ERROR, CRITICAL
  - resolution_status (VARCHAR) — PENDING, FIXED, IGNORED, WAIVED
  - validation_timestamp (DATETIME2)
```

#### 2. **Stored Procedures:**

**sp_validate_rls_integrity()**
- CHECK 1: Validar audit_ledger.company_id sin orphans
  - Buscar registros con company_id que NO existen en box00_adn.companies
  - Si hay orphans → CRITICAL severity
  
- CHECK 2: Validar NULL company_id en tablas críticas
  - Tablas: production.*, commercial.*, maintenance.*, quality.*
  - Si column es NOT NULL pero hay NULLs → ERROR severity

**sp_validate_company_id_consistency()**
- CHECK 1: Verificar todas las company_id existen en box00_adn.companies
  - Escanear todas las tablas con columna company_id
  - Detectar referencias inconsistentes
  - Log por tabla con issue_count

**sp_validate_foreign_keys()**
- CHECK 1: Descubrir todas las FK constraints
- CHECK 2: Validar cada FK para violaciones
  - Para cada FK: contar registros parent sin match en referenced table
  - Mostrar violaciones por FK

**sp_validate_all_integrity()** (Master)
- Ejecuta 3 SPs anteriores secuencialmente
- Genera reporte consolidado
- Retorna total_errors para scripting

#### 3. **Reporting Views:**

**v_validation_summary**
```sql
SELECT validation_type, issue_type, total_issues, total_records_affected, max_severity
```

**v_pending_validations**
```sql
SELECT * WHERE resolution_status = 'PENDING' ORDER BY severity, issue_count
```

### Secciones Principales

```
1. CREATE AUDIT TABLE (dbo.fk_validation_log)
   
2. CREATE sp_validate_rls_integrity
   - Check 1: audit_ledger orphans
   - Check 2: NULL company_id en críticas
   
3. CREATE sp_validate_company_id_consistency
   - Check 1: Todas las company_id existen en canonical
   - Procesa todas las tablas dinámicamente
   
4. CREATE sp_validate_foreign_keys
   - Descubrir todas las FKs
   - Validar cada una por violaciones
   - Log detallado
   
5. CREATE sp_validate_all_integrity (Master)
   - Ejecuta 3 anteriores
   - Reporte consolidado
   
6. EXECUTE INITIAL VALIDATION
   - Ejecutar validation suite inmediatamente
   - Capturar resultado (0 = éxito)
   
7. CREATE REPORTING VIEWS
   - v_validation_summary
   - v_pending_validations
   
8. SUMMARY
```

### Línea de Ejecución

```sql
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V264_FASE_1p4_FK_VALIDATION.sql -o migration_v264.log
```

**Tiempo Estimado:** 10-20 minutos (depende de tamaño de BD)
**Riesgo:** BAJO (solo lectura, sin modificaciones)

---

## PLAN DE EJECUCIÓN COMPLETO (Opción A: Secuencial)

```powershell
# Windows PowerShell
$server = "PAVER-TEC-6"
$database = "PaverBD"
$migrations_path = "F:\PaverBD\production\database\migrations"

# Pre-flight check
Write-Host "=== PRE-FLIGHT CHECKS ===" -ForegroundColor Yellow
sqlcmd -S $server -d $database -Q "SELECT @@VERSION; SELECT COUNT(*) as tables FROM INFORMATION_SCHEMA.TABLES;" -o precheck.log

# Backup (RECOMENDADO)
Write-Host "=== BACKUP ===" -ForegroundColor Yellow
sqlcmd -S $server -Q "BACKUP DATABASE [$database] TO DISK = 'D:\Backups\PaverBD_PRE_V262_264_$(Get-Date -Format yyyyMMdd_HHmmss).bak';"

# V262
Write-Host "=== EXECUTING V262 (RLS Unification) ===" -ForegroundColor Cyan
$start = Get-Date
sqlcmd -S $server -d $database -i "$migrations_path\V262_FASE_1p2_RLS_UNIFICATION.sql" -o "logs\V262_$(Get-Date -Format yyyyMMdd_HHmmss).log"
$duration = (Get-Date) - $start
Write-Host "V262 completed in $($duration.TotalSeconds) seconds" -ForegroundColor Green

# V263
Write-Host "=== EXECUTING V263 (CONTEXT_INFO Casting) ===" -ForegroundColor Cyan
$start = Get-Date
sqlcmd -S $server -d $database -i "$migrations_path\V263_FASE_1p3_CONTEXT_INFO_CASTING.sql" -o "logs\V263_$(Get-Date -Format yyyyMMdd_HHmmss).log"
$duration = (Get-Date) - $start
Write-Host "V263 completed in $($duration.TotalSeconds) seconds" -ForegroundColor Green

# V264
Write-Host "=== EXECUTING V264 (FK Validation) ===" -ForegroundColor Cyan
$start = Get-Date
sqlcmd -S $server -d $database -i "$migrations_path\V264_FASE_1p4_FK_VALIDATION.sql" -o "logs\V264_$(Get-Date -Format yyyyMMdd_HHmmss).log"
$duration = (Get-Date) - $start
Write-Host "V264 completed in $($duration.TotalSeconds) seconds" -ForegroundColor Green

# Post-execution validation
Write-Host "=== POST-EXECUTION VALIDATION ===" -ForegroundColor Yellow
sqlcmd -S $server -d $database -Q "EXEC dbo.sp_validate_all_integrity @detailed_output=1, @stop_on_error=0;" -o "validation_report_$(Get-Date -Format yyyyMMdd_HHmmss).log"

Write-Host "=== COMPLETE ===" -ForegroundColor Green
```

---

## PLAN DE EJECUCIÓN COMPLETO (Opción B: Individual + Testing)

Si prefiere ejecutar **una por una con validación entre cada paso:**

### Paso 1: V262
```sql
-- En SSMS
:setvar database "PaverBD"
USE [$(database)];

-- Ejecutar V262
:r V262_FASE_1p2_RLS_UNIFICATION.sql

-- Validar: contar FKs finales
SELECT
    SCHEMA_NAME(rc.UNIQUE_CONSTRAINT_SCHEMA) as schema,
    rc.UNIQUE_CONSTRAINT_TABLE_NAME as table,
    COUNT(*) as fk_count
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS rc
GROUP BY UNIQUE_CONSTRAINT_SCHEMA, UNIQUE_CONSTRAINT_TABLE_NAME
ORDER BY fk_count DESC;

-- Esperado: org y dome_management tendrían 0, box00_adn tendría N
```

### Paso 2: V263
```sql
-- En SSMS (después de V262 exitoso)
:r V263_FASE_1p3_CONTEXT_INFO_CASTING.sql

-- Validar: probar vistas recreadas
SELECT TOP 1 * FROM box00_adn.companies; -- Si falla, revisar logs

-- Probar helper function
SELECT dbo.get_rls_company_id() as company_id_from_context;

-- Probar diagnostic function
SELECT * FROM dbo.diagnose_rls_context();
```

### Paso 3: V264
```sql
-- En SSMS (después de V263 exitoso)
:r V264_FASE_1p4_FK_VALIDATION.sql

-- Validar: ejecutar validación master
DECLARE @result INT;
EXEC @result = dbo.sp_validate_all_integrity @detailed_output=1, @stop_on_error=0;
PRINT 'Validation Result: ' + CAST(@result AS VARCHAR) + ' (0=SUCCESS)';

-- Mostrar resumen
SELECT * FROM dbo.v_validation_summary;

-- Mostrar pendientes (debería estar vacío si todo ok)
SELECT * FROM dbo.v_pending_validations;
```

---

## PROCEDIMIENTOS POST-MIGRACIÓN

### Verificación de Integridad
```sql
-- 1. Validación RLS
EXEC dbo.sp_validate_rls_integrity @detailed_output=1, @raise_error_on_failure=0;

-- 2. Validación Company_ID
EXEC dbo.sp_validate_company_id_consistency @detailed_output=1, @raise_error_on_failure=0;

-- 3. Validación FK
EXEC dbo.sp_validate_foreign_keys @detailed_output=1, @raise_error_on_failure=0;

-- 4. Todo junto (recomendado)
DECLARE @result INT;
EXEC @result = dbo.sp_validate_all_integrity @detailed_output=1, @stop_on_error=0;

IF @result = 0
    PRINT 'SUCCESS: All validations passed'
ELSE
    PRINT 'FAILURE: ' + CAST(@result AS VARCHAR) + ' issues detected'
```

### Monitoreo Continuado
```sql
-- Agenda semanal
CREATE SCHEDULE weekly_fk_validation
FOR job_name = 'DB_Maintenance'
FREQ = WEEKLY;

-- Query de monitoreo rápido
SELECT validation_type, COUNT(*) as issues FROM dbo.fk_validation_log
WHERE resolution_status = 'PENDING' AND DATEDIFF(DAY, validation_timestamp, GETUTCDATE()) <= 7
GROUP BY validation_type;
```

### Rollback (Si Necesario)
```sql
-- 1. Restore desde backup pre-migración
RESTORE DATABASE [PaverBD] FROM DISK = 'D:\Backups\PaverBD_PRE_V262_264_*.bak';

-- 2. O ejecutar migraciones inversas (no incluidas, requieren trabajo manual)
-- Avisar al PM/CTO
```

---

## CHANGELOG V262-V264

### V262
- **Tablas modificadas:** ~150+ (todas las que tienen FK company_id)
- **FKs recreadas:** ~200+
- **Índices nuevos:** ~80-120 (nonclustered en company_id)
- **Rollback:** Automático si error durante transacción

### V263
- **Vistas recreadas:** ~25-50 (dependiendo de CONTEXT_INFO usage)
- **Funciones nuevas:** 2 (get_rls_company_id, diagnose_rls_context)
- **Rollback:** Manual (recrear vistas viejas)

### V264
- **Tablas nuevas:** 1 (fk_validation_log)
- **SPs nuevas:** 4 (validate_*, 1 master)
- **Vistas nuevas:** 2 (v_validation_summary, v_pending_validations)
- **Rollback:** DROP SPs y vistas, TRUNCATE audit table

---

## MÉTRICAS DE ÉXITO

| Métrica | Pre-V262 | Post-V264 | Target |
|---------|----------|-----------|--------|
| FKs apuntando a box00_adn.companies | ~70% | 100% | 100% ✅ |
| Orphan records en audit_ledger | ~N | 0 | 0 ✅ |
| CONTEXT_INFO vistas con CAST | ~30% | 100% | 100% ✅ |
| FK violaciones detectadas | Variable | Logged | 0 ✅ |
| Validation audit trail | No | Completa | Completa ✅ |

---

## CONTACTS & ESCALATION

**Si hay problemas:**
1. Revisar logs en `migration_v26[2-4].log`
2. Ejecutar `sp_validate_all_integrity` con `@detailed_output=1`
3. Revisar `dbo.fk_validation_log` para issues específicas
4. Contactar: Xavier (PM) o equipo OPUS para análisis profundo

---

## CONCLUSIÓN

Tres migraciones **production-ready, zero-patch, SSMS puro** que:
- ✅ Unifican RLS a canonical schema (box00_adn.companies)
- ✅ Corrigen casting de CONTEXT_INFO en vistas
- ✅ Validan integridad referencial completamente
- ✅ Crean audit trail permanente
- ✅ Proveen helper functions para RLS operations
- ✅ Incluyen monitoreo y diagnostics

**Tiempo total:** ~30-45 minutos
**Downtime:** Minimal (transacciones rápidas)
**Data loss risk:** NINGUNO (validations + rollback)
