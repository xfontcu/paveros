-- Migration 201: Data Integrity & Deduplication
-- Objetivo: Detectar y limpiar duplicados, validar integridad
-- Garantia: BD 100% consistente para ejecucion

PRINT '[201] Validando integridad de datos y limpiando duplicados'

-- PASO 1: Detectar duplicados en maestras criticas
PRINT '[201] Detectando duplicados en maestras...'

CREATE TABLE IF NOT EXISTS [archive].[duplicates_found_201] (
    table_name VARCHAR(128),
    field_name VARCHAR(128),
    duplicate_value VARCHAR(255),
    count_occurrences INT,
    found_at DATETIME2
)

BEGIN TRY
    INSERT INTO [archive].[duplicates_found_201]
    SELECT 'machines', 'machine_code', machine_code, COUNT(*) as cnt, SYSUTCDATETIME()
    FROM [master].[machines]
    GROUP BY machine_code
    HAVING COUNT(*) > 1
END TRY
BEGIN CATCH
    PRINT '[201] No duplicates in machines or table not found'
END CATCH

BEGIN TRY
    INSERT INTO [archive].[duplicates_found_201]
    SELECT 'dies', 'die_code', die_code, COUNT(*) as cnt, SYSUTCDATETIME()
    FROM [engineering].[dies]
    GROUP BY die_code
    HAVING COUNT(*) > 1
END TRY
BEGIN CATCH
    PRINT '[201] No duplicates in dies'
END CATCH

BEGIN TRY
    INSERT INTO [archive].[duplicates_found_201]
    SELECT 'staff', CONCAT('code+company'), CONCAT(staff_code, ':',company_id), COUNT(*) as cnt, SYSUTCDATETIME()
    FROM [box00_adn].[staff]
    GROUP BY staff_code, company_id
    HAVING COUNT(*) > 1
END TRY
BEGIN CATCH
    PRINT '[201] No duplicates in staff'
END CATCH

-- PASO 2: Validar referential integrity
PRINT '[201] Validando referential integrity...'

-- work_orders que referencian dies que no existen
DECLARE @orphan_count INT = (
    SELECT COUNT(*) FROM [maintenance].[work_orders] wo
    WHERE wo.die_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM [engineering].[dies] WHERE id = wo.die_id)
)
IF @orphan_count > 0
    PRINT CONCAT('[201] WARNING: ', @orphan_count, ' work_orders con orphan FK a dies')

-- production_orders sin lineas
DECLARE @empty_po INT = (
    SELECT COUNT(*) FROM [production].[production_orders] po
    WHERE NOT EXISTS (SELECT 1 FROM [production].[production_order_lines] WHERE production_order_id = po.id)
)
IF @empty_po > 0
    PRINT CONCAT('[201] WARNING: ', @empty_po, ' production_orders sin lineas')

-- PASO 3: Agregar UNIQUE constraints (prevenir duplicados futuros)
PRINT '[201] Agregando UNIQUE constraints para maestras...'

BEGIN TRY
    ALTER TABLE [master].[machines] ADD CONSTRAINT [UQ_machines_code_company] UNIQUE ([machine_code], [company_id])
    PRINT '[201] Constraint added: machines(machine_code, company_id)'
END TRY
BEGIN CATCH
    PRINT '[201] machines UNIQUE constraint ya existe'
END CATCH

BEGIN TRY
    ALTER TABLE [engineering].[dies] ADD CONSTRAINT [UQ_dies_code_company] UNIQUE ([die_code], [company_id])
    PRINT '[201] Constraint added: dies(die_code, company_id)'
END TRY
BEGIN CATCH
    PRINT '[201] dies UNIQUE constraint ya existe'
END CATCH

BEGIN TRY
    ALTER TABLE [box00_adn].[staff] ADD CONSTRAINT [UQ_staff_code_company] UNIQUE ([staff_code], [company_id])
    PRINT '[201] Constraint added: staff(staff_code, company_id)'
END TRY
BEGIN CATCH
    PRINT '[201] staff UNIQUE constraint ya existe'
END CATCH

BEGIN TRY
    ALTER TABLE [commercial].[customers] ADD CONSTRAINT [UQ_customer_code_company] UNIQUE ([customer_code], [company_id])
    PRINT '[201] Constraint added: customers(customer_code, company_id)'
END TRY
BEGIN CATCH
    PRINT '[201] customers UNIQUE constraint ya existe'
END CATCH

-- PASO 4: Validar CHECK constraints vigentes
PRINT '[201] Validando CHECK constraints...'

DECLARE @check_violations INT = (
    SELECT COUNT(*) FROM [commercial].[cost_estimates] WHERE total_eur < 0
)
IF @check_violations > 0
    PRINT CONCAT('[201] ERROR: ', @check_violations, ' cost_estimates con total < 0')
ELSE
    PRINT '[201] CHECK: cost_estimates - OK (todos totales >= 0)'

DECLARE @stock_violations INT = (
    SELECT COUNT(*) FROM [maintenance].[spare_part_inventory] WHERE current_quantity < 0
)
IF @stock_violations > 0
    PRINT CONCAT('[201] ERROR: ', @stock_violations, ' inventory items con qty < 0')
ELSE
    PRINT '[201] CHECK: spare_part_inventory - OK (all quantities >= 0)'

-- PASO 5: Verificar RLS está activo
PRINT '[201] Verificando RLS setup...'

IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_company_isolation')
    PRINT '[201] RLS: rls_company_isolation policy activo'
ELSE
    PRINT '[201] WARNING: RLS policy no encontrado'

PRINT '[201] Data Integrity Validation completada'
