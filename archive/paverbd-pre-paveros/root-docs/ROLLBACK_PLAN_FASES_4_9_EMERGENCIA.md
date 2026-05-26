# 🚨 ROLLBACK PLAN — Si algo sale mal durante FASES 4-9

**Objetivo**: Procedimiento de emergencia para revertir FASES 4-9 si falla  
**Tiempo de recuperación**: ~30 minutos (restore from backup)  
**Status**: PLAN DOCUMENTADO — NO DEBERÍA SER NECESARIO

---

## ⚠️ ESCENARIOS DE ROLLBACK

### Escenario 1: Script falla a mitad de ejecución

**Síntomas**:
- PowerShell script sale con exit code ≠ 0
- Log file muestra error en V{NNN}_*.log
- DBCC CHECKDB falla post-ejecución

**Acción inmediata (5 minutos)**:

```sql
-- En SSMS, verificar estado actual
USE PaverBD;
GO

-- ¿Existe observability schema?
SELECT SCHEMA_ID('observability') AS schema_exists;
-- Si NULL → Schema no creado, OK para reintentar
-- Si número → Schema creado, algunos objetos pueden existir

-- Ver qué tablas existen en observability
SELECT COUNT(*) AS tabla_count FROM sys.tables 
WHERE schema_id = SCHEMA_ID('observability');

-- Si < 39 → Ejecución incompleta
-- Si = 39 → Ejecución completó, pero errores post-validación
```

**Opción A: Reintentar (si error temprano)**

```powershell
# Si error en V251-V256 (FASE 4)
# Y observability schema tiene < 12 tablas

# Solución:
# 1. Encontrar último script que falló (ver log)
# 2. Leer el error específico
# 3. Ejecutar solo ese script:

sqlcmd -S PAVER-TEC-6 -d PaverBD -i V{NNN}_*.sql -b

# Si ahora PASS, continuar con siguiente script
# Si aún FAIL, usar Opción B (Rollback completo)
```

**Opción B: Rollback completo (si error crítico)**

```sql
-- Ejecutar en SSMS como admin

USE PaverBD;
GO

-- STEP 1: Verificar observability schema estado
DECLARE @schema_id INT = SCHEMA_ID('observability');
IF @schema_id IS NOT NULL
BEGIN
    PRINT '⚠️ Dropping observability schema (ROLLBACK)...';
    
    -- Drop schema y todos sus objetos
    DROP SCHEMA observability CASCADE;
    
    PRINT '✅ observability schema dropped successfully';
END
ELSE
BEGIN
    PRINT '✅ observability schema does not exist (already rolled back)';
END

-- STEP 2: Verificar BD integridad
PRINT 'Running DBCC CHECKDB...';
DBCC CHECKDB ('PaverBD');
PRINT '✅ Database integrity verified';

GO
```

**Opción C: Restore from backup PRE_FASES_4_9 (última opción)**

```sql
-- SI observability schema drop falla o BD corrompida
-- Use backup creado antes de FASES 4-9

-- En SQL Server Management Studio:
-- 1. Right-click Databases
-- 2. Restore Database
-- 3. Select Device → Choose backup file:
--    D:\SQLSERVER\Backups\PaverBD_PRE_FASES_4_9_2026_04_22.bak
-- 4. Click OK (estima ~30-45 minutos)

-- O en T-SQL:
RESTORE DATABASE [PaverBD]
FROM DISK = 'D:\SQLSERVER\Backups\PaverBD_PRE_FASES_4_9_2026_04_22.bak'
WITH REPLACE;

-- WAIT para completar (puede tomar 30+ minutos)
```

---

### Escenario 2: DBCC CHECKDB falla

**Síntomas**:
- DBCC CHECKDB retorna errores
- Inconsistencias detectadas en observability schema

**Acción (10 minutos)**:

```sql
-- Ejecutar en SSMS

USE PaverBD;
GO

-- Ver detalles del error
DBCC CHECKDB ('PaverBD', REPAIR_REBUILD);

-- Si REPAIR_REBUILD no funciona:
-- → Usar REPAIR_ALLOW_DATA_LOSS (cuidado: puede perder datos)
-- DBCC CHECKDB ('PaverBD', REPAIR_ALLOW_DATA_LOSS);

-- Si aún hay errores:
-- → Rollback completo (ver Escenario 1 Opción C)
```

---

### Escenario 3: Disco lleno durante ejecución

**Síntomas**:
- PowerShell script se detiene
- Error: "Disk full" o "No space available"
- Tablas creadas parcialmente

**Acción inmediata (15 minutos)**:

```powershell
# 1. Verificar espacio disponible
Get-Volume D: | Select-Object Size, SizeRemaining

# 2. Si < 5GB disponible:
#    - Mover backups antiguos a external drive
#    - Eliminar temp logs innecesarios
#    - Expandir D:\ volume (si posible)

# 3. Una vez espacio disponible:
#    - Ejecutar Opción A de Escenario 1 (reintentar)
```

---

### Escenario 4: Network timeout / Connection lost

**Síntomas**:
- PowerShell: "Connection to PAVER-TEC-6 failed"
- sqlcmd: "SQL Server not available"

**Acción inmediata (10 minutos)**:

```powershell
# 1. Verificar conectividad
ping PAVER-TEC-6
# Debe responder (no timeout)

# 2. Test SQL Server port
telnet PAVER-TEC-6 1433
# Debe conectar

# 3. Test sqlcmd
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT @@VERSION"
# Debe retornar SQL Server version

# 4. Si todo funciona:
#    - Reintentar script (Opción A Escenario 1)

# 5. Si network aún down:
#    - Esperar restauración de red
#    - Luego reintentar
```

---

### Escenario 5: Backup file corrupted / not found

**Síntomas**:
- Necesitas rollback pero PRE_FASES_4_9 backup inaccesible
- Disco donde guardó backup falló

**Acción (CRÍTICA - 30+ minutos)**:

```powershell
# 1. Verificar backup existe
Test-Path "D:\SQLSERVER\Backups\PaverBD_PRE_FASES_4_9_2026_04_22.bak"

# 2. Si NOT encontrado:
#    - Buscar en otros discos / network locations
#    - Comprobar si no fue sobrescrito

# 3. Si realmente no existe:
#    → Opción: Drop observability schema manually
#      (Ver Escenario 1 Opción B)
#    → Luego reintentar FASES 4-9 desde cero
```

---

## 📋 ROLLBACK DECISION TREE

```
¿FALLA DURANTE EJECUCIÓN?
│
├─ SÍ, error en script V{NNN}
│  │
│  ├─ ¿Fase temprana (V251-V256)?
│  │  └─ Usar OPCIÓN A: Reintentar ese script solo
│  │
│  └─ ¿Error repetido después reintentar?
│     └─ Usar OPCIÓN B: Drop schema + rollback
│
├─ SÍ, DBCC CHECKDB falla
│  └─ Usar OPCIÓN B: Drop schema + rollback
│
├─ SÍ, disco lleno
│  └─ Liberar espacio, reintentar
│
├─ SÍ, network lost
│  └─ Esperar red, reintentar
│
└─ CRÍTICO: No puedes rollback
   └─ Usar OPCIÓN C: Restore from backup PRE_FASES_4_9
```

---

## ✅ ROLLBACK VERIFICATION (después de rollback)

Una vez rollback completado, verificar estado:

```sql
-- En SSMS

USE PaverBD;
GO

-- 1. Verificar schema no existe
SELECT SCHEMA_ID('observability') AS schema_id;
-- Esperado: NULL

-- 2. Verificar otras schemas intactas (32 existing)
SELECT COUNT(DISTINCT schema_id) AS schema_count FROM sys.tables;
-- Esperado: 32 (no 33)

-- 3. DBCC CHECKDB
DBCC CHECKDB ('PaverBD');
-- Esperado: 0 errors

-- 4. Contar tablas (should match PRE-FASES-4-9 baseline)
SELECT COUNT(*) AS total_table_count FROM sys.tables;
-- Esperado: mismo que antes de FASES 4-9
```

**Si todo verifica**: Rollback exitoso ✅

---

## 🔄 REINTENTAR FASES 4-9 DESPUÉS ROLLBACK

Una vez rollback completado exitosamente:

```powershell
# 1. Esperar 5 minutos (permitir BD estabilizarse)

# 2. Verificar issue fue resuelto (ej: disk space, network)

# 3. Crear NUEVO backup PRE (por si acaso)
sqlcmd -S PAVER-TEC-6 -d master -Q @"
BACKUP DATABASE [PaverBD] 
TO DISK = 'D:\SQLSERVER\Backups\PaverBD_PRE_FASES_4_9_RETRY_$(Get-Date -Format 'yyyyMMdd_HHmmss').bak'
WITH COMPRESSION;
"@

# 4. Reintentar FASES 4-9
cd "F:\PaverBD\production"
.\EXECUTE_FASES_4_9_MAESTRO_COMPLETA.ps1

# Monitorea hasta completion
```

---

## 📞 ESCALATION (si rollback falla)

**Si no puedes rollback**:

1. **Contacta SONNET** (implementador)
   - Email: sonnet@paverbd.com
   - Slack: @sonnet-impl
   - Trae: Error logs, DBCC output, backup file status

2. **Contacta OPUS** (arquitecto seguridad)
   - Email: opus@paverbd.com
   - Slack: @opus-architect
   - Si: Datos comprometidos, integridad en duda

3. **Contacta DBA on-call**
   - Email: dba-oncall@paverbd.com
   - Slack: #paverbd-oncall
   - Si: Database recovery needed, restore support

---

## ⏱️ ROLLBACK TIMING

| Escenario | Tiempo Rollback | Complejidad |
|-----------|-----------------|-------------|
| Script falla temprano (V251-V253) | 5 min | Bajo |
| Script falla mid (V260-V270) | 15 min | Medio |
| Drop schema + rollback | 10 min | Medio |
| Restore from backup | 30-45 min | Alto |
| Critical failure + escalation | 1-2 horas | Muy alto |

---

## 🎯 BEST PRACTICES

```
1. NUNCA ejecutes sin backup PRE_FASES_4_9
2. SIEMPRE tengas disk space verificado (>50GB libre)
3. SIEMPRE verifiques network conectividad ANTES
4. SIEMPRE monitorea execution en vivo (no walkaways)
5. SIEMPRE tengas rollback plan memorizador
6. SIEMPRE testes rollback procedures en dev ANTES
```

---

**Preparado**: 2026-04-22  
**Status**: Plan documentado, listo si necesario  
**Esperanza**: No sea necesario ✅

---

🚨 **Esperemos NO necesitarlo, pero aquí está si lo necesitas**
