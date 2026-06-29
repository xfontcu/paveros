-- =============================================================================
-- SPARE_PARTS — Queries Operativas Útiles
-- =============================================================================
-- Colección de queries de uso frecuente para análisis, reportes y debugging
-- del módulo de recambios (spare parts) en PaverOS.
--
-- Autor: Xavier Fontcuberta (Director)
-- Fecha: 2026-06-13
-- Versión: 1.0
--
-- CÓMO USAR:
--   1. Copiar query completa (incluida DECLARE si aplica)
--   2. Pegar en SSMS
--   3. Modificar @variables según necesidad
--   4. Ejecutar (F5)
--
-- =============================================================================

USE PaverBD;
GO

-- ============================================================================
-- DASHBOARD: Estado general de recambios por empresa
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 1: Dashboard Recambios por Empresa';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';  -- Bosch

SELECT
    c.name AS empresa,
    COUNT(DISTINCT sp.id) AS num_recambios,
    COUNT(DISTINCT si.id) AS num_registros_inventario,
    SUM(si.quantity) AS stock_total_unidades,
    SUM(si.available) AS stock_disponible_unidades,
    SUM(si.reserved) AS stock_reservado_unidades,
    SUM(sp.cost * si.quantity) AS valor_inventario_EUR,
    COUNT(DISTINCT spm.id) AS num_movimientos_total,
    MAX(spm.created_at) AS ultimo_movimiento
FROM box00_adn.companies c
LEFT JOIN maintenance.spare_parts sp ON c.id = sp.company_id
LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
WHERE c.id = @company_id
GROUP BY c.id, c.name;

GO

-- ============================================================================
-- STOCK BAJO: Recambios por debajo del nivel de reorden
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 2: Recambios con Stock Bajo (Reorden)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT
    sp.part_number,
    sp.name,
    sp.cost,
    sp.reorder_level,
    sp.reorder_quantity,
    COALESCE(SUM(si.available), 0) AS stock_actual,
    COALESCE(SUM(si.available), 0) - sp.reorder_level AS diferencia,
    CASE
        WHEN COALESCE(SUM(si.available), 0) = 0 THEN 'AGOTADO'
        WHEN COALESCE(SUM(si.available), 0) < sp.reorder_level / 2 THEN 'CRÍTICO'
        ELSE 'BAJO'
    END AS nivel_criticidad,
    COALESCE(SUM(si.available), 0) * sp.cost AS valor_stock_EUR,
    sp.lead_time_days,
    MAX(spm.created_at) AS ultimo_movimiento
FROM maintenance.spare_parts sp
LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
WHERE sp.company_id = @company_id
  AND sp.status = 'ACTIVE'
GROUP BY sp.id, sp.part_number, sp.name, sp.cost, sp.reorder_level, sp.reorder_quantity, sp.lead_time_days
HAVING COALESCE(SUM(si.available), 0) <= sp.reorder_level
ORDER BY diferencia ASC;

GO

-- ============================================================================
-- INVENTARIO POR ALMACÉN: Distribución de stock
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 3: Inventario por Almacén (Distribución)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT
    lw.name AS almacen,
    COUNT(DISTINCT sp.id) AS num_recambios,
    SUM(si.quantity) AS cantidad_total,
    SUM(si.reserved) AS cantidad_reservada,
    SUM(si.available) AS cantidad_disponible,
    ROUND(SUM(sp.cost * si.quantity), 2) AS valor_EUR,
    ROUND(CAST(SUM(si.available) AS FLOAT) / NULLIF(SUM(si.quantity), 0) * 100, 1) AS disponibilidad_pct,
    MAX(si.last_movement) AS ultimo_movimiento
FROM maintenance.spare_inventory si
JOIN maintenance.spare_parts sp ON si.part_id = sp.id
JOIN logistics.warehouses lw ON si.warehouse_id = lw.id
WHERE sp.company_id = @company_id
  AND si.company_id = @company_id
GROUP BY lw.id, lw.name
ORDER BY SUM(si.available) DESC;

GO

-- ============================================================================
-- TOP RECAMBIOS: Por valor, rotación, costo
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 4: Top 10 Recambios por Valor de Inventario';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT TOP 10
    sp.part_number,
    sp.name,
    sp.cost,
    SUM(si.quantity) AS stock_total,
    SUM(si.available) AS stock_disponible,
    ROUND(SUM(si.quantity) * sp.cost, 2) AS valor_inventario_EUR,
    COUNT(DISTINCT spm.id) AS movimientos_ultimo_año,
    DATEDIFF(DAY, MAX(spm.created_at), SYSUTCDATETIME()) AS dias_sin_movimiento,
    sp.status
FROM maintenance.spare_parts sp
LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
    AND spm.created_at >= DATEADD(YEAR, -1, SYSUTCDATETIME())
WHERE sp.company_id = @company_id
GROUP BY sp.id, sp.part_number, sp.name, sp.cost, sp.status
ORDER BY SUM(si.quantity * sp.cost) DESC;

GO

-- ============================================================================
-- ROTACIÓN: Recambios con movimiento frecuente
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 5: Top Recambios por Rotación (Mayor Movimiento)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT TOP 10
    sp.part_number,
    sp.name,
    COUNT(DISTINCT spm.id) AS total_movimientos,
    SUM(spm.quantity) AS cantidad_movida_total,
    DATEDIFF(DAY, MIN(spm.created_at), MAX(spm.created_at)) AS rango_dias,
    ROUND(CAST(COUNT(DISTINCT spm.id) AS FLOAT) /
          NULLIF(DATEDIFF(DAY, MIN(spm.created_at), SYSUTCDATETIME()), 0) * 30, 2) AS movimientos_por_mes,
    MAX(spm.created_at) AS ultimo_movimiento,
    COALESCE(SUM(si.available), 0) AS stock_actual
FROM maintenance.spare_parts sp
LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
WHERE sp.company_id = @company_id
  AND sp.status = 'ACTIVE'
GROUP BY sp.id, sp.part_number, sp.name
HAVING COUNT(DISTINCT spm.id) > 0
ORDER BY COUNT(DISTINCT spm.id) DESC;

GO

-- ============================================================================
-- AUDITORÍA: Historial completo de movimientos de un recambio
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 6: Auditoría de Movimientos (Historial Completo)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @part_number NVARCHAR(100) = 'BSH-SPRING-001';
DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT
    sp.part_number,
    sp.name,
    spm.id AS movement_id,
    spm.movement_type,
    spm.quantity,
    lw_from.name AS desde_almacen,
    lw_to.name AS hacia_almacen,
    spm.reason,
    spm.reference_type,
    spm.reference_id,
    spm.created_at,
    spm.created_by,
    LEAD(spm.created_at) OVER (PARTITION BY spm.part_id ORDER BY spm.created_at DESC)
        AS siguiente_movimiento,
    DATEDIFF(DAY, spm.created_at, SYSUTCDATETIME()) AS dias_atras
FROM maintenance.spare_movements spm
JOIN maintenance.spare_parts sp ON spm.part_id = sp.id
LEFT JOIN logistics.warehouses lw_from ON spm.from_warehouse = lw_from.id
LEFT JOIN logistics.warehouses lw_to ON spm.to_warehouse = lw_to.id
WHERE sp.part_number = @part_number
  AND sp.company_id = @company_id
ORDER BY spm.created_at DESC;

GO

-- ============================================================================
-- AUDITORÍA TABLA: Cambios en definición de recambios
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 7: Auditoría de Cambios (spare_parts_audit)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @part_number NVARCHAR(100) = 'BSH-SPRING-001';

SELECT
    spa.audit_id,
    spa.operation,
    spa.part_number,
    spa.name,
    spa.cost,
    spa.status,
    spa.audit_timestamp,
    spa.audit_user
FROM dome_audit.spare_parts_audit spa
WHERE spa.part_number = @part_number
ORDER BY spa.audit_timestamp DESC;

GO

-- ============================================================================
-- ANÁLISIS COSTO: Gasto total en recambios por periodo
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 8: Análisis de Costo Mensual (Movimientos)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
DECLARE @months_back INT = 12;

SELECT
    YEAR(spm.created_at) AS año,
    MONTH(spm.created_at) AS mes,
    DATEFROMPARTS(YEAR(spm.created_at), MONTH(spm.created_at), 1) AS periodo,
    spm.movement_type,
    COUNT(DISTINCT spm.id) AS num_movimientos,
    SUM(spm.quantity) AS cantidad_movida,
    ROUND(SUM(spm.quantity * sp.cost), 2) AS valor_EUR,
    COUNT(DISTINCT spm.part_id) AS num_recambios_distintos
FROM maintenance.spare_movements spm
JOIN maintenance.spare_parts sp ON spm.part_id = sp.id
WHERE spm.company_id = @company_id
  AND spm.created_at >= DATEADD(MONTH, -@months_back, SYSUTCDATETIME())
GROUP BY YEAR(spm.created_at), MONTH(spm.created_at), spm.movement_type
ORDER BY año DESC, mes DESC;

GO

-- ============================================================================
-- ANÁLISIS SUPPLIER: Performance de proveedores
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 9: Performance de Proveedores';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT
    COALESCE(ms.name, 'Sin Proveedor') AS proveedor,
    COUNT(DISTINCT sp.id) AS num_recambios,
    AVG(sp.cost) AS costo_promedio_EUR,
    MIN(sp.cost) AS costo_minimo_EUR,
    MAX(sp.cost) AS costo_maximo_EUR,
    AVG(sp.lead_time_days) AS lead_time_promedio_dias,
    COUNT(DISTINCT spm.id) AS total_movimientos,
    SUM(spm.quantity) AS cantidad_total_movida,
    ROUND(SUM(spm.quantity * sp.cost), 2) AS gasto_total_EUR
FROM maintenance.spare_parts sp
LEFT JOIN master.suppliers ms ON sp.supplier_id = ms.id
LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
WHERE sp.company_id = @company_id
  AND sp.status = 'ACTIVE'
GROUP BY sp.supplier_id, ms.name
ORDER BY COUNT(DISTINCT sp.id) DESC;

GO

-- ============================================================================
-- OBSOLETOS Y DISCONTINUADOS: Auditoría de ciclo de vida
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 10: Recambios Obsoletos/Discontinuados';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT
    sp.part_number,
    sp.name,
    sp.status,
    sp.cost,
    COALESCE(SUM(si.available), 0) AS stock_restante,
    CASE
        WHEN COALESCE(SUM(si.available), 0) > 0 THEN 'STOCK ACTIVO'
        ELSE 'AGOTADO'
    END AS estado_stock,
    DATEDIFF(DAY, sp.modified_at, SYSUTCDATETIME()) AS dias_cambio_status,
    sp.modified_by,
    MAX(spm.created_at) AS ultimo_movimiento,
    COUNT(DISTINCT spm.id) AS movimientos_posdiscontinuacion
FROM maintenance.spare_parts sp
LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
    AND spm.created_at >= sp.modified_at
WHERE sp.company_id = @company_id
  AND sp.status IN ('OBSOLETE', 'DISCONTINUED', 'SUSPENDED')
GROUP BY sp.id, sp.part_number, sp.name, sp.status, sp.cost, sp.modified_at, sp.modified_by
ORDER BY sp.modified_at DESC;

GO

-- ============================================================================
-- SUBCONTRATOS: Status y próximas entregas
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 11: Subcontratos - Próximas Entregas';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
DECLARE @dias_adelante INT = 30;

SELECT
    ss.id,
    sp.part_number,
    sp.name,
    ms.name AS subcontratista,
    ss.status,
    ss.quantity_ordered,
    ss.unit_cost,
    ROUND(ss.quantity_ordered * ss.unit_cost, 2) AS valor_total_EUR,
    ss.start_date,
    ss.delivery_date,
    ss.actual_delivery_date,
    DATEDIFF(DAY, SYSUTCDATETIME(), ss.delivery_date) AS dias_hasta_entrega,
    CASE
        WHEN ss.actual_delivery_date IS NOT NULL THEN 'ENTREGADO'
        WHEN SYSUTCDATETIME() > ss.delivery_date THEN 'ATRASADO'
        WHEN DATEDIFF(DAY, SYSUTCDATETIME(), ss.delivery_date) <= 7 THEN 'PRÓXIMO'
        ELSE 'NORMAL'
    END AS criticidad,
    ss.quality_agreement_reference
FROM maintenance.spare_subcontract ss
JOIN maintenance.spare_parts sp ON ss.part_id = sp.id
LEFT JOIN master.subcontractors ms ON ss.subcontractor_id = ms.id
WHERE ss.company_id = @company_id
  AND ss.status NOT IN ('DELIVERED', 'CANCELLED')
  AND ss.delivery_date <= DATEADD(DAY, @dias_adelante, SYSUTCDATETIME())
ORDER BY ss.delivery_date ASC;

GO

-- ============================================================================
-- DISPONIBILIDAD: Recambios con 100% stock en todos los almacenes
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 12: Recambios 100% Disponibles';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT
    sp.part_number,
    sp.name,
    COUNT(DISTINCT si.warehouse_id) AS num_almacenes,
    SUM(si.available) AS stock_disponible_total,
    SUM(si.quantity) AS stock_total,
    SUM(si.reserved) AS stock_reservado,
    ROUND(CAST(SUM(si.available) AS FLOAT) / NULLIF(SUM(si.quantity), 0) * 100, 1) AS disponibilidad_pct,
    ROUND(SUM(si.available * sp.cost), 2) AS valor_disponible_EUR
FROM maintenance.spare_parts sp
JOIN maintenance.spare_inventory si ON sp.id = si.part_id
WHERE sp.company_id = @company_id
  AND sp.status = 'ACTIVE'
GROUP BY sp.id, sp.part_number, sp.name
HAVING CAST(SUM(si.available) AS FLOAT) / NULLIF(SUM(si.quantity), 0) = 1.0
ORDER BY sp.part_number;

GO

-- ============================================================================
-- CONTROL CALIDAD: Recambios con lote material trazable (IATF)
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 13: Recambios con Trazabilidad Lote (IATF)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

SELECT
    sp.part_number,
    sp.name,
    COUNT(DISTINCT spm.lot_id) AS num_lotes_distintos,
    COUNT(DISTINCT spm.id) AS num_movimientos_trazables,
    MIN(spm.created_at) AS primer_movimiento_con_lote,
    MAX(spm.created_at) AS ultimo_movimiento_con_lote,
    COUNT(DISTINCT spm.lot_trace_id) AS referencias_trazabilidad
FROM maintenance.spare_parts sp
LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
    AND (spm.lot_id IS NOT NULL OR spm.lot_trace_id IS NOT NULL)
WHERE sp.company_id = @company_id
GROUP BY sp.id, sp.part_number, sp.name
HAVING COUNT(DISTINCT spm.lot_id) > 0 OR COUNT(DISTINCT spm.lot_trace_id) > 0
ORDER BY sp.part_number;

GO

-- ============================================================================
-- VALIDACIÓN INTEGRIDAD: FKs huérfanas y datos inconsistentes
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 14: Validación de Integridad (Huérfanos)';
PRINT '═════════════════════════════════════════════════════════════════';
GO

DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';

-- Inventory sin parte asociada
SELECT 'HUÉRFANO: inventory sin spare_part' AS validacion_issue, COUNT(*) as count
FROM maintenance.spare_inventory si
LEFT JOIN maintenance.spare_parts sp ON si.part_id = sp.id
WHERE sp.id IS NULL;

-- Movimientos sin parte asociada
SELECT 'HUÉRFANO: movement sin spare_part' AS validacion_issue, COUNT(*) as count
FROM maintenance.spare_movements spm
LEFT JOIN maintenance.spare_parts sp ON spm.part_id = sp.id
WHERE sp.id IS NULL;

-- Partes sin almacén pero con inventory
SELECT 'ADVERTENCIA: part con inventory pero warehouse inactivo' AS validacion_issue, COUNT(*) as count
FROM maintenance.spare_inventory si
LEFT JOIN logistics.warehouses lw ON si.warehouse_id = lw.id
WHERE si.company_id = @company_id
  AND lw.id IS NULL;

-- Inconsistencia de quantities
SELECT
    'INCONSISTENCIA: quantity < reserved' AS validacion_issue,
    COUNT(*) as count
FROM maintenance.spare_inventory
WHERE quantity < reserved;

GO

-- ============================================================================
-- PERFORMANCE: Índices y fragmentación
-- ============================================================================
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'QUERY 15: Performance - Uso de Índices';
PRINT '═════════════════════════════════════════════════════════════════';
GO

SELECT
    OBJECT_NAME(i.object_id) AS tabla,
    i.name AS indice,
    s.user_updates AS actualizaciones,
    s.user_seeks AS busquedas,
    s.user_scans AS scans,
    s.user_lookups AS lookups,
    CASE
        WHEN s.user_seeks + s.user_scans + s.user_lookups = 0 THEN 'NO USADO'
        ELSE 'USADO'
    END AS uso
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats s
    ON i.object_id = s.object_id
    AND i.index_id = s.index_id
    AND s.database_id = DB_ID()
WHERE OBJECT_NAME(i.object_id) LIKE 'spare_%'
  AND i.index_id > 0  -- Saltar clustered
ORDER BY i.name;

GO

-- ============================================================================
-- FIN DE QUERIES
-- ============================================================================
PRINT '';
PRINT '═════════════════════════════════════════════════════════════════';
PRINT 'Fin del script de Queries Operativas';
PRINT '═════════════════════════════════════════════════════════════════';
