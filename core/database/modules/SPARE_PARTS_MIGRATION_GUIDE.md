# Guía de Migración y Troubleshooting — Módulo SPARE_PARTS

## Tabla de Contenidos
1. [Pre-requisitos](#pre-requisitos)
2. [Ejecución del Módulo](#ejecución-del-módulo)
3. [Troubleshooting](#troubleshooting)
4. [Validaciones Post-Deploy](#validaciones-post-deploy)
5. [Rollback](#rollback)
6. [Preguntas Frecuentes](#preguntas-frecuentes)

---

## Pre-requisitos

Antes de ejecutar `spare_parts.sql`, asegúrate de que existen:

### 1. Schemas Requeridos
```sql
-- Verificar que existen los schemas
SELECT name FROM sys.schemas
WHERE name IN ('dome_iam', 'dome_audit', 'box00_adn', 'engineering', 'logistics', 'master', 'maintenance');
```

**Si falta alguno, crearlos:**
```sql
CREATE SCHEMA dome_iam;
CREATE SCHEMA dome_audit;
CREATE SCHEMA box00_adn;
CREATE SCHEMA engineering;
CREATE SCHEMA logistics;
CREATE SCHEMA master;
CREATE SCHEMA maintenance;
```

### 2. Tablas Requeridas (FK)
```sql
-- Verificar que existen
SELECT COUNT(*) as count_companies FROM box00_adn.companies;
SELECT COUNT(*) as count_dies FROM engineering.dies;
SELECT COUNT(*) as count_suppliers FROM master.suppliers;
SELECT COUNT(*) as count_warehouses FROM logistics.warehouses;
SELECT COUNT(*) as count_subcontractors FROM master.subcontractors;
```

**Si alguna tabla no existe:**

#### box00_adn.companies (Grupo empresarial)
```sql
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('box00_adn.companies'))
BEGIN
    CREATE TABLE box00_adn.companies (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        name NVARCHAR(255) NOT NULL UNIQUE,
        code NVARCHAR(50) NOT NULL UNIQUE,
        is_active BIT NOT NULL DEFAULT 1
    );
    
    -- Insertar empresas de ejemplo
    INSERT INTO box00_adn.companies (id, name, code) VALUES
        ('20000000-0000-0000-0000-000000000001', 'Bosch', 'BSH'),
        ('30000000-0000-0000-0000-000000000001', 'Relem', 'REL'),
        ('40000000-0000-0000-0000-000000000001', 'Fontime', 'FON');
END
```

#### engineering.dies (Troqueles)
```sql
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('engineering.dies'))
BEGIN
    CREATE TABLE engineering.dies (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        company_id UNIQUEIDENTIFIER NOT NULL,
        die_number NVARCHAR(50) NOT NULL,
        name NVARCHAR(255) NOT NULL,
        is_active BIT NOT NULL DEFAULT 1,
        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_dies_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
    );
END
```

#### master.suppliers (Proveedores)
```sql
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('master.suppliers'))
BEGIN
    CREATE TABLE master.suppliers (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        company_id UNIQUEIDENTIFIER NOT NULL,
        name NVARCHAR(255) NOT NULL,
        email NVARCHAR(255),
        phone NVARCHAR(20),
        country NVARCHAR(100),
        is_active BIT NOT NULL DEFAULT 1,
        CONSTRAINT FK_suppliers_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
    );
END
```

#### logistics.warehouses (Almacenes)
```sql
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('logistics.warehouses'))
BEGIN
    CREATE TABLE logistics.warehouses (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        company_id UNIQUEIDENTIFIER NOT NULL,
        name NVARCHAR(255) NOT NULL,
        location NVARCHAR(255),
        capacity_units INT,
        is_active BIT NOT NULL DEFAULT 1,
        CONSTRAINT FK_warehouses_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
    );
    
    -- Insertar almacén de ejemplo
    INSERT INTO logistics.warehouses (id, company_id, name, location) VALUES
        ('60000000-0000-0000-0000-000000000001', 
         '20000000-0000-0000-0000-000000000001', 
         'Almacén Central Bosch', 
         'Pabellón A, Estantería 1-5');
END
```

#### master.subcontractors (Subcontratistas)
```sql
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('master.subcontractors'))
BEGIN
    CREATE TABLE master.subcontractors (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        company_id UNIQUEIDENTIFIER NOT NULL,
        name NVARCHAR(255) NOT NULL,
        specialization NVARCHAR(255),
        is_active BIT NOT NULL DEFAULT 1,
        CONSTRAINT FK_subcontractors_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
    );
END
```

### 3. Función RLS (si aplica)
```sql
-- Verificar que la función RLS existe
IF OBJECT_ID('dome_iam.fn_rls_filter_by_company_guid', 'IF') IS NOT NULL
    PRINT '✓ Función RLS exists';
ELSE
    PRINT '! Función RLS NO EXISTE — RLS no se aplicará';
```

**Si falta la función RLS:**
```sql
-- Crear función placeholder (tu BD debe tener la real)
CREATE FUNCTION dome_iam.fn_rls_filter_by_company_guid(@company_id UNIQUEIDENTIFIER)
    RETURNS TABLE
    AS
    RETURN (
        SELECT 1 WHERE @company_id IS NOT NULL
    );
GO
```

---

## Ejecución del Módulo

### Opción 1: SSMS (Recomendado)

```sql
-- 1. Abrir SSMS
-- 2. Conectarse a servidor PAVER-TEC-6, BD PaverBD
-- 3. Menu: File > Open > Select File
--    Ruta: F:\PaverOS\GrupoPaver\core\database\modules\spare_parts.sql
-- 4. Presionar F5 (Execute) o Ctrl+Shift+E
```

**Output esperado:**
```
╔═══════════════════════════════════════════════════════════════════════════╗
║ MÓDULO SPARE_PARTS v1.0 — Creación tablas + triggers + RLS + índices     ║
╚═══════════════════════════════════════════════════════════════════════════╝

PASO 1: Crear schema maintenance si no existe...
  ✓ Schema maintenance ya existe

PASO 2: Crear tabla spare_parts...
  ✓ Tabla spare_parts creada

[...más pasos...]

✅ MÓDULO SPARE_PARTS V1.0 COMPLETADO EXITOSAMENTE
═════════════════════════════════════════════════════════════════════════════
ESTADO TABLAS:
  spare_parts:         10 filas
  spare_inventory:     10 filas
  spare_movements:     0 filas
  spare_subcontract:   0 filas

TRIGGERS INSTALADOS:   3
```

### Opción 2: PowerShell + sqlcmd

```powershell
# PowerShell
$sqlCmd = "sqlcmd.exe"
$server = "PAVER-TEC-6"
$db = "PaverBD"
$file = "F:\PaverOS\GrupoPaver\core\database\modules\spare_parts.sql"

& $sqlCmd -S $server -d $db -i $file -o "C:\temp\spare_parts_execution.log"

# Ver resultado
Get-Content "C:\temp\spare_parts_execution.log" | Select-Object -Last 50
```

### Opción 3: Backend Script (Python)

```python
# core/backend/scripts/migrate_spare_parts.py

import pyodbc
import sys

def execute_spare_parts_migration():
    server = 'PAVER-TEC-6'
    db = 'PaverBD'
    
    conn = pyodbc.connect(
        f'Driver={{ODBC Driver 18 for SQL Server}};Server={server};Database={db};Trusted_Connection=yes;'
    )
    cursor = conn.cursor()
    
    with open(r'F:\PaverOS\GrupoPaver\core\database\modules\spare_parts.sql', 'r') as f:
        sql = f.read()
    
    try:
        cursor.execute(sql)
        conn.commit()
        print("✓ Migración ejecutada exitosamente")
    except Exception as e:
        print(f"✗ Error: {e}")
        conn.rollback()
    finally:
        conn.close()

if __name__ == '__main__':
    execute_spare_parts_migration()
```

---

## Troubleshooting

### Problema 1: "Invalid object name 'box00_adn.companies'"

**Causa:** Schema o tabla no existe.

**Solución:**
```sql
-- Verificar schema
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'box00_adn')
    CREATE SCHEMA box00_adn;

-- Crear tabla
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('box00_adn.companies'))
BEGIN
    CREATE TABLE box00_adn.companies (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        name NVARCHAR(255) NOT NULL,
        code NVARCHAR(50) NOT NULL
    );
END

-- Reejecutar spare_parts.sql
```

### Problema 2: "Operand type clash: uniqueidentifier is incompatible with nvarchar"

**Causa:** GUIDs insertados como strings en datos de ejemplo.

**Solución:**
Editar línea en `spare_parts.sql`:
```sql
-- ANTES (incorrecto)
SET @company_id = '20';

-- DESPUÉS (correcto)
SET @company_id = CAST('20000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
```

### Problema 3: "The trigger name 'tr_spare_inventory_update' already exists"

**Causa:** Trigger ya existe (reejecutar script).

**Solución:**
```sql
-- DROP trigger existente
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_spare_inventory_update')
    DROP TRIGGER maintenance.tr_spare_inventory_update;

-- Reejecutar spare_parts.sql
```

### Problema 4: RLS no filtra (SELECT devuelve todas las filas)

**Causa:** 
1. Función `dome_iam.fn_rls_filter_by_company_guid` no existe
2. RLS no está habilitado
3. Usuario es db_owner (bypasa RLS)

**Solución:**
```sql
-- 1. Verificar que la función RLS existe
SELECT OBJECT_ID('dome_iam.fn_rls_filter_by_company_guid', 'IF');

-- 2. Verificar que RLS está habilitado
SELECT * FROM sys.security_policies WHERE name LIKE 'sp_rls_spare%';

-- 3. Si falta habilitar manualmente:
CREATE SECURITY POLICY sp_rls_spare_parts
    ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
    ON maintenance.spare_parts;

-- 4. Si estás en db_owner, el RLS no aplica. 
--    Para testear, crear usuario nuevo sin rol elevado:
CREATE LOGIN test_user WITH PASSWORD = 'TempPass123!';
CREATE USER test_user FROM LOGIN test_user;
GRANT SELECT ON maintenance.spare_parts TO test_user;

-- Conectar como test_user y probar
```

### Problema 5: Trigger causa infinito loop o performance lenta

**Causa:** `tr_spare_inventory_update` genera demasiadas actualizaciones en cascada.

**Solución:**
```sql
-- Deshabilitar trigger temporalmente
DISABLE TRIGGER maintenance.tr_spare_inventory_update ON maintenance.spare_movements;

-- Diagnosticar
SELECT COUNT(*) as movement_count FROM maintenance.spare_movements;
SELECT COUNT(*) as inventory_count FROM maintenance.spare_inventory;

-- Habilitar de nuevo
ENABLE TRIGGER maintenance.tr_spare_inventory_update ON maintenance.spare_movements;
```

### Problema 6: "INSERT violates UNIQUE constraint UQ_sp_partnumber_company"

**Causa:** Ya existe un recambio con mismo part_number en la misma empresa.

**Solución:**
```sql
-- Ver duplicados
SELECT part_number, company_id, COUNT(*)
FROM maintenance.spare_parts
GROUP BY part_number, company_id
HAVING COUNT(*) > 1;

-- Si es demo data, eliminar antigua y reinsertar
DELETE FROM maintenance.spare_parts
WHERE part_number = 'BSH-SPRING-001' AND is_demo_data = 1;

-- Reejecutar el bloque de inserción de datos
```

---

## Validaciones Post-Deploy

Ejecutar después de completar la migración:

```sql
-- 1. Contar tablas creadas
DECLARE @table_count INT;
SELECT @table_count = COUNT(*) FROM sys.tables
WHERE SCHEMA_NAME(schema_id) = 'maintenance'
  AND name IN ('spare_parts', 'spare_inventory', 'spare_movements', 'spare_subcontract');

PRINT '✓ Tablas creadas: ' + CAST(@table_count AS VARCHAR) + '/4';
IF @table_count <> 4
    RAISERROR('ERROR: No todas las tablas fueron creadas', 16, 1);

-- 2. Contar triggers
DECLARE @trigger_count INT;
SELECT @trigger_count = COUNT(*) FROM sys.triggers
WHERE parent_class_desc = 'OBJECT_OR_COLUMN'
  AND OBJECT_SCHEMA_NAME(parent_id) = 'maintenance'
  AND OBJECT_NAME(parent_id) IN ('spare_parts', 'spare_inventory', 'spare_movements');

PRINT '✓ Triggers instalados: ' + CAST(@trigger_count AS VARCHAR) + '/3';

-- 3. Contar índices
DECLARE @index_count INT;
SELECT @index_count = COUNT(*) FROM sys.indexes
WHERE object_id IN (
    OBJECT_ID('maintenance.spare_parts'),
    OBJECT_ID('maintenance.spare_inventory'),
    OBJECT_ID('maintenance.spare_movements'),
    OBJECT_ID('maintenance.spare_subcontract')
)
  AND name NOT LIKE 'pk_%' AND index_id > 0;

PRINT '✓ Índices creados: ' + CAST(@index_count AS VARCHAR) + ' (mínimo 7 esperados)';

-- 4. Verificar datos de ejemplo
DECLARE @demo_data_count INT;
SELECT @demo_data_count = COUNT(*) FROM maintenance.spare_parts WHERE is_demo_data = 1;

PRINT '✓ Datos de ejemplo (demo): ' + CAST(@demo_data_count AS VARCHAR);
IF @demo_data_count <> 10
    PRINT '  ⚠ WARNING: Se esperaban 10 filas de demo, encontradas ' + CAST(@demo_data_count AS VARCHAR);

-- 5. Verificar FK integridad
DECLARE @fk_count INT;
SELECT @fk_count = COUNT(*) FROM sys.foreign_keys
WHERE parent_object_id IN (
    OBJECT_ID('maintenance.spare_parts'),
    OBJECT_ID('maintenance.spare_inventory'),
    OBJECT_ID('maintenance.spare_movements'),
    OBJECT_ID('maintenance.spare_subcontract')
);

PRINT '✓ Foreign Keys configuradas: ' + CAST(@fk_count AS VARCHAR);

-- 6. Verificar RLS (si aplica)
DECLARE @rls_count INT;
SELECT @rls_count = COUNT(*) FROM sys.security_policies
WHERE name LIKE 'sp_rls_spare%';

IF @rls_count > 0
    PRINT '✓ RLS configurado en ' + CAST(@rls_count AS VARCHAR) + ' tablas'
ELSE
    PRINT '⚠ RLS NO configurado (función dome_iam.fn_rls_filter_by_company_guid ausente)';

-- 7. Audit tables
IF OBJECT_ID('dome_audit.spare_parts_audit') IS NOT NULL
    PRINT '✓ Tabla de auditoría dome_audit.spare_parts_audit creada'
ELSE
    PRINT '⚠ Tabla de auditoría NO creada';

IF OBJECT_ID('dome_audit.spare_movements_audit') IS NOT NULL
    PRINT '✓ Tabla de auditoría dome_audit.spare_movements_audit creada'
ELSE
    PRINT '⚠ Tabla de auditoría NO creada';

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN COMPLETA';
PRINT '═════════════════════════════════════════════════════════════════';
```

### Test Trigger: Movimiento de Inventario

```sql
-- Verificar que trigger actualiza inventory automáticamente
DECLARE @part_id UNIQUEIDENTIFIER;
DECLARE @warehouse_id UNIQUEIDENTIFIER;
DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

-- Obtener un recambio y almacén de ejemplo
SELECT TOP 1 @part_id = id FROM maintenance.spare_parts WHERE company_id = @company_id;
SELECT TOP 1 @warehouse_id = id FROM logistics.warehouses WHERE company_id = @company_id;

IF @part_id IS NOT NULL AND @warehouse_id IS NOT NULL
BEGIN
    -- Ver cantidad antes
    DECLARE @qty_before INT;
    SELECT @qty_before = available FROM maintenance.spare_inventory
    WHERE part_id = @part_id AND warehouse_id = @warehouse_id;
    
    PRINT 'ANTES: cantidad disponible = ' + CAST(@qty_before AS VARCHAR);
    
    -- Insertar movimiento INBOUND
    INSERT INTO maintenance.spare_movements (
        company_id, part_id, movement_type, quantity,
        from_warehouse, to_warehouse, reason, created_by
    )
    VALUES (
        @company_id, @part_id, 'INBOUND', 10,
        NULL, @warehouse_id, 'Test trigger', 'SYSTEM'
    );
    
    -- Ver cantidad después
    DECLARE @qty_after INT;
    SELECT @qty_after = available FROM maintenance.spare_inventory
    WHERE part_id = @part_id AND warehouse_id = @warehouse_id;
    
    PRINT 'DESPUÉS: cantidad disponible = ' + CAST(@qty_after AS VARCHAR);
    
    IF @qty_after = @qty_before + 10
        PRINT '✓ TRIGGER FUNCIONA CORRECTAMENTE';
    ELSE
        PRINT '✗ TRIGGER ERROR: incremento esperado ' + CAST(10 AS VARCHAR) 
            + ' pero fue ' + CAST(@qty_after - @qty_before AS VARCHAR);
END
ELSE
    PRINT '! No hay datos de ejemplo. Insertar datos primero (ver PASO 10).';
```

---

## Rollback

Si necesitas deshacer la migración:

```sql
-- ⚠ PELIGRO: Esta operación elimina tablas y triggers
-- Asegúrese de tener backup antes de ejecutar

BEGIN TRY
    -- Deshabilitar RLS
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_spare_parts')
        DROP SECURITY POLICY sp_rls_spare_parts;
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_spare_inventory')
        DROP SECURITY POLICY sp_rls_spare_inventory;
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_spare_movements')
        DROP SECURITY POLICY sp_rls_spare_movements;
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_spare_subcontract')
        DROP SECURITY POLICY sp_rls_spare_subcontract;

    -- Eliminar triggers
    IF OBJECT_ID('maintenance.tr_spare_inventory_update', 'TR') IS NOT NULL
        DROP TRIGGER maintenance.tr_spare_inventory_update;
    IF OBJECT_ID('maintenance.tr_spare_audit', 'TR') IS NOT NULL
        DROP TRIGGER maintenance.tr_spare_audit;
    IF OBJECT_ID('maintenance.tr_spare_movement_audit', 'TR') IS NOT NULL
        DROP TRIGGER maintenance.tr_spare_movement_audit;

    -- Eliminar tablas (en orden de FK)
    IF OBJECT_ID('maintenance.spare_subcontract', 'U') IS NOT NULL
        DROP TABLE maintenance.spare_subcontract;
    IF OBJECT_ID('maintenance.spare_movements', 'U') IS NOT NULL
        DROP TABLE maintenance.spare_movements;
    IF OBJECT_ID('maintenance.spare_inventory', 'U') IS NOT NULL
        DROP TABLE maintenance.spare_inventory;
    IF OBJECT_ID('maintenance.spare_parts', 'U') IS NOT NULL
        DROP TABLE maintenance.spare_parts;

    -- Eliminar tablas de auditoría
    IF OBJECT_ID('dome_audit.spare_parts_audit', 'U') IS NOT NULL
        DROP TABLE dome_audit.spare_parts_audit;
    IF OBJECT_ID('dome_audit.spare_movements_audit', 'U') IS NOT NULL
        DROP TABLE dome_audit.spare_movements_audit;

    PRINT '✓ Rollback completado. Schema maintenance limpio.';

END TRY
BEGIN CATCH
    PRINT 'Error durante rollback: ' + ERROR_MESSAGE();
END CATCH
```

---

## Preguntas Frecuentes

### P: ¿Debo ejecutar la migración antes que otros módulos?

**R:** No hay dependencias críticas con otros módulos actuales. Sin embargo, si planeas usar:
- **Work Orders** → spare_parts debe existir primero (para linking en reemplazos)
- **IATF Recambios** → spare_parts debe existir (trazabilidad)
- **Quality Inspections** → spare_part_lot_traceability debe existir

### P: ¿Cómo hago backup de los datos antes de migrar?

**R:**
```sql
-- Backup completo de BD
BACKUP DATABASE PaverBD
TO DISK = 'F:\Backups\PaverBD_pre_spare_parts_' + 
          CONVERT(VARCHAR, SYSUTCDATETIME(), 112) + '.bak'
WITH FORMAT, INIT, NAME = 'Full Backup';

-- O solo tablas relacionadas
BACKUP DATABASE PaverBD
TO DISK = 'F:\Backups\PaverBD_partial.bak'
WITH FORMAT;
```

### P: ¿Qué sucede si el script falla a mitad?

**R:** El script está diseñado para ser **idempotente**:
- Todos los CREATE TABLE tienen `IF NOT EXISTS`
- Los triggers verifican antes de crear
- Los índices usan `IF NOT EXISTS`

Si falla, puedes reejecutar sin problemas. Si hay error de data (duplicado), elimina los datos:
```sql
DELETE FROM maintenance.spare_parts WHERE is_demo_data = 1;
DELETE FROM maintenance.spare_inventory WHERE is_demo_data = 1;
```

### P: ¿Cómo cambio los datos de ejemplo?

**R:** El script inserta GUIDs ficticios. Para usar data real:

```sql
-- Ver empresas reales
SELECT id, name, code FROM box00_adn.companies;

-- Editar la sección PASO 10 con GUIDs reales:
DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE code='BSH');
DECLARE @die_m2395 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM engineering.dies WHERE die_number='M-2395');
...
```

### P: ¿Puedo usar este módulo en producción?

**R:** **Sí**, pero:
1. Ejecutar primero en **STAGING**
2. Validar con el **protocolo triple verificación** (3 formas diferentes de verificar)
3. Hacer **backup completo** antes de aplicar
4. Revisar **FK constraints** — asegurar que todas las tablas requeridas existen
5. Configurar **monitoring** de triggers (performance)
6. Definir **política de retención de datos** en dome_audit.spare_*_audit

---

## Soporte y Contacto

**Responsable:** Xavier Fontcuberta (Director)  
**Slack:** #paveros-database  
**Email:** xfontcuberta@paver.es  

Cualquier problema o pregunta, abrir issue en `#paveros-database` o contactar directamente.

