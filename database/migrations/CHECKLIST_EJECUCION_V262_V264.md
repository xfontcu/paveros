# CHECKLIST EJECUCIÓN V262-V264

## PRE-MIGRACIÓN (24-48 horas antes)

### Verificaciones Iniciales
- [ ] Leer completamente: `MIGRACIONES_262_264_GUIA_EJECUCION.md`
- [ ] Leer completamente: `README_V262_V264.md`
- [ ] Leer resumen: `V262_V264_CONTENIDO_RESUMEN.txt`
- [ ] Revisar archivos SQL (al menos primeras 100 líneas de cada uno)

### Infraestructura
- [ ] Confirmar conectividad a `PAVER-TEC-6`
- [ ] Verificar permisos SQL Server (sysadmin necesario)
- [ ] Confirmar SSMS versión >= 2017
- [ ] Verificar espacio disco en D:\Backups (mínimo 100GB)
- [ ] Verificar espacio en log_tempdb (mínimo 50GB disponible)

### BD Status
- [ ] Ejecutar DBCC CHECKDB (debe estar CLEAN)
- [ ] Verificar no hay transacciones activas: `EXEC sp_who2`
- [ ] Confirmar última backup exitosa
- [ ] Confirmar BD en Simple recovery (recomendado) o Full recovery
- [ ] Nota: V260-V261 (DR migrations) completadas ✅

### Comunicación
- [ ] Notificar al equipo (PM, CTO, DBA)
- [ ] Agendar ventana de mantenimiento (30-45 minutos)
- [ ] Establecer horario de no-interrupciones
- [ ] Tener plan de escalación comunicado

### Testing Previo (Opcional pero recomendado)
- [ ] Ejecutar V262 en ambiente DEV/TEST
- [ ] Ejecutar V263 en ambiente DEV/TEST
- [ ] Ejecutar V264 en ambiente DEV/TEST
- [ ] Validar en DEV: `EXEC sp_validate_all_integrity`

---

## DÍA DE MIGRACIÓN

### Antes de Comenzar (T-30 min)
- [ ] Confirmar ventana de mantenimiento abierta
- [ ] Backup reciente de PaverBD:
  ```sql
  BACKUP DATABASE [PaverBD] 
  TO DISK = 'D:\Backups\PaverBD_PRE_V262_264_$(Get-Date -Format yyyyMMdd_HHmmss).bak'
  WITH COMPRESSION, COPY_ONLY;
  ```
- [ ] Desactivar jobs que acceden BD (no crítico, pero prudente)
- [ ] Verificar no hay usuarios conectados:
  ```sql
  SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE database_id = DB_ID('PaverBD');
  ```
- [ ] Crear carpeta de logs: `F:\PaverBD\migration_logs\$(Get-Date -Format yyyyMMdd_HHmmss)`

### Ejecución V262 (T+0 min)

**Paso 1: Validación Previa**
```sql
-- En SSMS antes de ejecutar script
USE PaverBD;
GO

-- Contar FKs actuales
SELECT
    SCHEMA_NAME(rc.UNIQUE_CONSTRAINT_SCHEMA) as schema,
    rc.UNIQUE_CONSTRAINT_TABLE_NAME as table,
    COUNT(*) as fk_count
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS rc
GROUP BY rc.UNIQUE_CONSTRAINT_SCHEMA, rc.UNIQUE_CONSTRAINT_TABLE_NAME;
```

**Paso 2: Ejecutar V262**
```powershell
$start = Get-Date
sqlcmd -S PAVER-TEC-6 -d PaverBD `
       -i "F:\PaverBD\production\database\migrations\V262_FASE_1p2_RLS_UNIFICATION.sql" `
       -o "migration_logs\V262_$(Get-Date -Format yyyyMMdd_HHmmss).log"
$duration = (Get-Date) - $start
Write-Host "V262 completed in $($duration.TotalSeconds) seconds"
```

**Paso 3: Validación V262**
```sql
-- En SSMS después de V262
USE PaverBD;
GO

-- Verificar FKs finales
SELECT
    SCHEMA_NAME(rc.UNIQUE_CONSTRAINT_SCHEMA) as schema,
    rc.UNIQUE_CONSTRAINT_TABLE_NAME as table,
    COUNT(*) as fk_count
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS rc
GROUP BY rc.UNIQUE_CONSTRAINT_SCHEMA, rc.UNIQUE_CONSTRAINT_TABLE_NAME;

-- Esperado:
--   box00_adn | companies | N (aumentó)
--   org | companies | 0 (ahora)
--   dome_management | companies | 0 (ahora)

-- Validar índices creados
SELECT COUNT(*) as new_indexes
FROM sys.indexes
WHERE name LIKE 'IX_%_company_id%'
  AND create_date >= DATEADD(MINUTE, -5, GETUTCDATE());

-- ✅ Si todo OK, continuar a V263
-- ❌ Si algo falla, ROLLBACK inmediatamente (restaurar backup)
```

**Paso 4: Decisión** 
- [ ] ¿FKs correctos en box00_adn.companies?
  - SÍ → Continuar a V263
  - NO → ROLLBACK (ejecutar: `RESTORE DATABASE...`)

---

### Ejecución V263 (T+15 min aprox)

**Paso 1: Ejecutar V263**
```powershell
$start = Get-Date
sqlcmd -S PAVER-TEC-6 -d PaverBD `
       -i "F:\PaverBD\production\database\migrations\V263_FASE_1p3_CONTEXT_INFO_CASTING.sql" `
       -o "migration_logs\V263_$(Get-Date -Format yyyyMMdd_HHmmss).log"
$duration = (Get-Date) - $start
Write-Host "V263 completed in $($duration.TotalSeconds) seconds"
```

**Paso 2: Validación V263**
```sql
-- En SSMS después de V263
USE PaverBD;
GO

-- Verificar funciones creadas
SELECT * FROM sys.objects
WHERE type = 'FN' AND name LIKE 'get_rls_company_id%'
  OR name LIKE 'diagnose_rls_context%';

-- Esperado: 2 funciones

-- Probar helper function
SELECT dbo.get_rls_company_id() as company_id_from_context;
-- Debería retornar GUID o NULL (sin error de sintaxis)

-- Probar diagnostic function
SELECT * FROM dbo.diagnose_rls_context();
-- Debería retornar 1 fila con context info

-- Verificar vistas fueron recreadas (sin errores)
-- Contar vistas en dbo schema
SELECT COUNT(*) as view_count FROM sys.views WHERE schema_id = SCHEMA_ID('dbo');

-- Probar vista crítica si existe
-- SELECT TOP 1 * FROM [box00_adn].[companies]; -- Si falla, revisar logs

-- ✅ Si todo OK, continuar a V264
-- ❌ Si algo falla, ROLLBACK (restaurar backup)
```

**Paso 3: Decisión**
- [ ] ¿Funciones creadas y probadas?
  - SÍ → Continuar a V264
  - NO → ROLLBACK

---

### Ejecución V264 (T+30 min aprox)

**Paso 1: Ejecutar V264**
```powershell
$start = Get-Date
sqlcmd -S PAVER-TEC-6 -d PaverBD `
       -i "F:\PaverBD\production\database\migrations\V264_FASE_1p4_FK_VALIDATION.sql" `
       -o "migration_logs\V264_$(Get-Date -Format yyyyMMdd_HHmmss).log"
$duration = (Get-Date) - $start
Write-Host "V264 completed in $($duration.TotalSeconds) seconds"
```

**Paso 2: Validación V264 — CRÍTICA**
```sql
-- En SSMS después de V264
USE PaverBD;
GO

-- Ejecutar validación master (esto está incluido en V264 pero ejecutar again por seguridad)
DECLARE @result INT;
EXEC @result = dbo.sp_validate_all_integrity
    @detailed_output = 1,
    @stop_on_error = 0;

PRINT '═════════════════════════════════════════════════';
PRINT 'Validation Result: ' + CAST(@result AS VARCHAR) + ' (0=SUCCESS)';
PRINT '═════════════════════════════════════════════════';

-- ✅ Si @result = 0, continuar
-- ❌ Si @result > 0, revisar issues (pero NO hacer rollback automáticamente)
```

**Paso 3: Revisar Issues (Si las hay)**
```sql
-- Ver resumen
SELECT * FROM dbo.v_validation_summary;

-- Ver pendientes
SELECT * FROM dbo.v_pending_validations
ORDER BY severity DESC, issue_count DESC;

-- Ver detalle completo
SELECT * FROM dbo.fk_validation_log
ORDER BY validation_timestamp DESC;

-- Si hay issues CRÍTICAS (severity = 'CRITICAL'):
--   → Investigar manualmente
--   → Ejecutar sp específico (ej: sp_validate_rls_integrity @detailed_output=1)
--   → Considerar ROLLBACK si bloqueante
-- Si hay issues WARNING/ERROR:
--   → Log para revisión post-migración
--   → No bloquean, pero requieren acción en 24h
```

**Paso 4: Decisión Final**
- [ ] ¿Validación pasó sin CRITICAL issues?
  - SÍ → Completado exitosamente ✅
  - NO (CRITICAL) → Investigar, posible ROLLBACK

---

## POST-MIGRACIÓN INMEDIATA (T+45 min)

### Cierre de Migración
- [ ] Archivar todos los logs en `migration_logs\$(date)`
- [ ] Documentar start time, end time, duration
- [ ] Documentar issues encontradas (si las hay)
- [ ] Crear backup POST-migración:
  ```sql
  BACKUP DATABASE [PaverBD] 
  TO DISK = 'D:\Backups\PaverBD_POST_V262_264_$(Get-Date -Format yyyyMMdd_HHmmss).bak'
  WITH COMPRESSION, COPY_ONLY;
  ```

### Testing Funcional (Primera Hora)
- [ ] Test 1: Vistas RLS funcionan
  ```sql
  -- Seleccionar una vista que use company_id
  SELECT TOP 5 * FROM [cualquier_vista_rls];
  -- No debería haber errores de sintaxis
  ```

- [ ] Test 2: Helper functions funcionan
  ```sql
  SELECT dbo.get_rls_company_id();
  SELECT * FROM dbo.diagnose_rls_context();
  ```

- [ ] Test 3: Datos intactos
  ```sql
  SELECT COUNT(*) FROM box00_adn.companies;
  SELECT COUNT(*) FROM audit.audit_ledger;
  SELECT COUNT(*) FROM production.production_orders; -- o tabla crítica
  -- Counts no deberían cambiar desde antes
  ```

- [ ] Test 4: Performance OK
  ```sql
  -- Ejecutar query que usa RLS filter
  -- Medir execution time (debería estar <100ms para queries simples)
  SET STATISTICS TIME ON;
  SELECT TOP 100 * FROM [vista_rls] WHERE 1=1;
  SET STATISTICS TIME OFF;
  ```

### Reactivar Operaciones
- [ ] Reactivar SQL Agent jobs (si fueron desactivados)
- [ ] Notificar al equipo: Migración completada ✅
- [ ] Actualizar runbooks con procedimientos nuevos

---

## POST-MIGRACIÓN (24-48 horas después)

### Validación Extendida
- [ ] Ejecutar validación completa nuevamente:
  ```sql
  EXEC dbo.sp_validate_all_integrity @detailed_output=1, @stop_on_error=0;
  SELECT * FROM dbo.v_pending_validations;
  ```

- [ ] Revisar logs de aplicación (backend/frontend) para RLS issues
  - Filtrar por errores de tipo "company_id", "FK constraint", "RLS"
  
- [ ] Performance baseline:
  ```sql
  -- Comparar query plans antes/después
  -- Verificar índices en company_id están siendo usados
  SELECT * FROM sys.dm_db_index_usage_stats
  WHERE database_id = DB_ID('PaverBD')
    AND index_id > 0
    AND DATEDIFF(HOUR, last_seek, GETUTCDATE()) < 24;
  ```

- [ ] Monitores de BD:
  - CPU usage normal
  - Memory pressure normal
  - Disk I/O normal
  - Connection pool OK

### Documentación
- [ ] Actualizar CLAUDE.md (project notes)
- [ ] Actualizar runbooks de BD
- [ ] Crear ticket de validación semanal en backlog
- [ ] Compartir logs exitosos con team

### Capacitación
- [ ] Notificar al team sobre nuevas vistas de reporte:
  - `v_validation_summary` — resumen semanal
  - `v_pending_validations` — issues pendientes
  
- [ ] Instruir sobre procedimiento semanal:
  ```sql
  -- Cada lunes, ejecutar:
  EXEC dbo.sp_validate_all_integrity @detailed_output=0;
  ```

---

## ROLLBACK (SI NECESARIO)

### Decidir Rollback
- [ ] ¿Hay CRITICAL errors que bloquean operación?
- [ ] ¿Validación final falló con @result > 10?
- [ ] ¿Aplicación no puede funcionar?

### Ejecutar Rollback
```sql
-- OPCIÓN 1: Restaurar backup completo (Recomendado)
RESTORE DATABASE [PaverBD] 
FROM DISK = 'D:\Backups\PaverBD_PRE_V262_264_*.bak'
WITH REPLACE;

-- Tomar tiempo estimado: 10-20 minutos según tamaño

-- OPCIÓN 2: Rollback parcial (V264 only) - más rápido
DROP VIEW dbo.v_pending_validations;
DROP VIEW dbo.v_validation_summary;
DROP PROCEDURE dbo.sp_validate_all_integrity;
DROP PROCEDURE dbo.sp_validate_foreign_keys;
DROP PROCEDURE dbo.sp_validate_company_id_consistency;
DROP PROCEDURE dbo.sp_validate_rls_integrity;
DROP TABLE dbo.fk_validation_log;
-- Vistas y FKs de V262-V263 quedarían (requeriría RESTORE)
```

### Post-Rollback
- [ ] Verificar BD está accesible
- [ ] Ejecutar DBCC CHECKDB
- [ ] Notificar al PM
- [ ] Agendar revisión de issues
- [ ] No re-intentar hasta haber identificado raíz de problema

---

## MONITOREO SEMANAL (Después de migración)

### Procedimiento Semanal (Cada Lunes 02:00 AM)
```sql
USE PaverBD;
GO

-- Ejecutar validación semanal
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'Weekly FK Validation - ' + CONVERT(VARCHAR, GETUTCDATE(), 121);
PRINT '═══════════════════════════════════════════════════════════════';

DECLARE @result INT;
EXEC @result = dbo.sp_validate_all_integrity
    @detailed_output = 0,
    @stop_on_error = 0;

IF @result = 0
    PRINT 'Status: ✅ SUCCESS (All validations passed)'
ELSE
    PRINT 'Status: ⚠️  ' + CAST(@result AS VARCHAR) + ' issues detected'

-- Mostrar pendientes
PRINT '';
PRINT 'Pending Issues:';
SELECT TOP 10 
    validation_type, 
    table_name, 
    issue_type, 
    issue_count,
    severity
FROM dbo.v_pending_validations
ORDER BY severity DESC;

-- Crear SQL Agent job para esto (opcional)
-- Se ejecuta automáticamente cada semana
```

---

## CONTACTS & ESCALATION

**Durante migración:**
- DBA: Xavier (xfontcuberta@paver.es)
- PM: Xavier
- Technical Lead: OPUS (for architecture issues)

**Post-migración:**
- Issues de aplicación: Frontend/Backend team
- Issues de BD: DBA
- Escalación: CTO

**Documentos de referencia:**
- Guía: `MIGRACIONES_262_264_GUIA_EJECUCION.md`
- README: `README_V262_V264.md`
- Resumen: `V262_V264_CONTENIDO_RESUMEN.txt`

---

## SIGN-OFF

| Role | Name | Date | Signature |
|------|------|------|-----------|
| **DB Admin** | Xavier | _____ | __________ |
| **PM** | Xavier | _____ | __________ |
| **Tech Lead** | OPUS | _____ | __________ |
| **Test Lead** | SONNET | _____ | __________ |

---

**CHECKLIST READY FOR EXECUTION** ✅

**Última actualización:** 2026-05-10
**Versión:** 1.0
