# Módulos de Base de Datos — PaverOS

Carpeta de módulos SQL modulares, listos para copy-paste, para agregar funcionalidad a la BD PaverBD.

## Estructura

```
modules/
├── spare_parts.sql                      # [NUEVO] Módulo Recambios v1.0
├── SPARE_PARTS_README.md                # Documentación técnica completa
├── SPARE_PARTS_MIGRATION_GUIDE.md       # Guía migración + troubleshooting
├── SPARE_PARTS_QUERIES.sql              # 15 queries operativas útiles
└── README.md                            # Este archivo
```

---

## Módulo: Recambios (spare_parts.sql)

**Versión:** 1.0  
**Fecha:** 2026-06-13  
**Responsable:** Xavier Fontcuberta (Director PaverOS)  
**Estado:** ✅ LISTO PARA PRODUCCIÓN

### Descripción

Módulo completo de gestión de repuestos (recambios, spare parts) para troqueles y máquinas. Incluye:

- **5 tablas maestras:** spare_parts, spare_inventory, spare_movements, spare_subcontract, + auditoría
- **4 triggers:** auto-actualización de inventario, auditoría INSERT/UPDATE/DELETE, trazabilidad
- **RLS integrado:** filtra automáticamente por company_id (fn_rls_filter_by_company_guid)
- **Índices optimizados:** búsqueda rápida (part_number, warehouse+available, timestamp)
- **IATF 16949:** columnas trazabilidad, lote material, quality agreement
- **Dual-modo:** soporta IMPLEMENTACION (demo) y REAL
- **10 datos ejemplo:** Bosch M-2395 con inventarios funcionales

### Características Clave

| Aspecto | Detalle |
|---|---|
| **Tablas** | spare_parts, spare_inventory, spare_movements, spare_subcontract |
| **Triggers** | 3 triggers (inventory update, audit, movement log) |
| **RLS** | Hereda filtro company_id automático |
| **Índices** | 7+ índices (clustered + filtered) |
| **FK** | Validadas con engineering.dies, master.suppliers, logistics.warehouses |
| **Auditoría** | Tablas dome_audit.spare_*_audit con timestamps |
| **IATF** | Trazabilidad lote material, drawing version, quality agreement |
| **Idempotencia** | 100% — rereejecutar sin efectos secundarios |

### Tabla de Contenidos

1. **sparse_parts.sql** — Ejecutar primero (crea tablas + triggers + RLS)
2. **SPARE_PARTS_README.md** — Documentación técnica (estructura, FK, RLS, ejemplos de uso)
3. **SPARE_PARTS_MIGRATION_GUIDE.md** — Cómo ejecutar, troubleshooting, rollback
4. **SPARE_PARTS_QUERIES.sql** — 15 queries operativas (dashboard, auditoría, análisis)

---

## Quick Start

### Paso 1: Verificar Pre-requisitos

```sql
-- En SSMS, verificar que existen estas tablas:
SELECT COUNT(*) FROM box00_adn.companies;          -- ≥ 1
SELECT COUNT(*) FROM engineering.dies;             -- ≥ 1
SELECT COUNT(*) FROM master.suppliers;             -- ≥ 1
SELECT COUNT(*) FROM logistics.warehouses;         -- ≥ 1
SELECT COUNT(*) FROM master.subcontractors;        -- ≥ 1
```

Si falta alguna, ver **SPARE_PARTS_MIGRATION_GUIDE.md § Pre-requisitos**.

### Paso 2: Ejecutar Módulo

```sql
-- En SSMS:
-- 1. File > Open
-- 2. Seleccionar: F:\PaverOS\GrupoPaver\core\database\modules\spare_parts.sql
-- 3. Presionar F5 (Execute)
-- 4. Esperar a que termine (1-2 min)
-- 5. Ver output: "✅ MÓDULO SPARE_PARTS V1.0 COMPLETADO EXITOSAMENTE"
```

### Paso 3: Validar Instalación

```sql
-- Copiar el bloque "VALIDACIONES POST-DEPLOY" de SPARE_PARTS_MIGRATION_GUIDE.md
-- Ejecutar para verificar tablas, triggers, índices
```

### Paso 4: Usar Queries Operativas

```sql
-- Abrir SPARE_PARTS_QUERIES.sql
-- Copiar query que necesites (ej. "QUERY 1: Dashboard Recambios")
-- Modificar @variables
-- Ejecutar (F5)
```

---

## Casos de Uso Típicos

### 1. Crear Nuevo Recambio

```sql
INSERT INTO maintenance.spare_parts (
    company_id, die_id, part_number, name, supplier_id, cost, lead_time_days, status
)
VALUES (
    '20000000-0000-0000-0000-000000000001',  -- Bosch
    (SELECT id FROM engineering.dies WHERE die_number='M-2395'),
    'BSH-NEW-001',
    'Nuevo componente',
    (SELECT id FROM master.suppliers WHERE name='Bosch Supplier'),
    45.50,
    14,
    'ACTIVE'
);
```

### 2. Registrar Movimiento de Stock

```sql
INSERT INTO maintenance.spare_movements (
    company_id, part_id, movement_type, quantity,
    from_warehouse, to_warehouse, reason, reference_type, reference_id
)
VALUES (
    '20000000-0000-0000-0000-000000000001',
    (SELECT id FROM maintenance.spare_parts WHERE part_number='BSH-SPRING-001'),
    'OUTBOUND',
    5,
    '60000000-0000-0000-0000-000000000001',  -- from almacén central
    NULL,                                     -- to: salida de almacén
    'Reemplazo en WO-2026-001',
    'WORK_ORDER',
    '<work_order_id>'
);
-- ↓ Trigger automático: spare_inventory.available -= 5
```

### 3. Ver Disponibilidad Actual

```sql
SELECT sp.part_number, sp.name, SUM(si.available) as stock_disponible
FROM maintenance.spare_parts sp
LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
WHERE sp.company_id = @user_company_id
  AND sp.status = 'ACTIVE'
GROUP BY sp.id, sp.part_number, sp.name
ORDER BY sp.part_number;
```

### 4. Auditoría: Ver Historial Completo

```sql
SELECT * FROM dome_audit.spare_parts_audit
WHERE part_number = 'BSH-SPRING-001'
ORDER BY audit_timestamp DESC;
```

---

## Integración Backend (FastAPI)

Esquemas Pydantic y rutas ejemplo en **SPARE_PARTS_README.md § Backend Integration**.

### Endpoints Sugeridos

```
GET    /spare-parts                          — Listar (con filtros)
POST   /spare-parts                          — Crear
GET    /spare-parts/{id}                     — Detalle
PUT    /spare-parts/{id}                     — Actualizar
DELETE /spare-parts/{id}                     — Eliminar (soft)

GET    /spare-parts/{id}/inventory           — Stock por warehouse
GET    /spare-parts/{id}/movements           — Historial movimientos
POST   /spare-parts/{id}/movements           — Registrar movimiento

GET    /spare-parts/supplier/{supplier_id}   — Recambios por proveedor
```

---

## Integración Frontend (React)

Componentes Pydantic y rutas ejemplo en **SPARE_PARTS_README.md § Frontend Integration**.

### Páginas Sugeridas

- `Pages/SpareParts/SparePartsList.tsx` — Tabla, búsqueda, filtros
- `Pages/SpareParts/SparePartDetail.tsx` — Detalle + inventario + movimientos
- `Pages/SpareParts/SparePartForm.tsx` — Crear/editar
- `Components/SparePartSearch.tsx` — Búsqueda autocomplete (part_number, name)

---

## Troubleshooting Rápido

| Problema | Solución |
|---|---|
| "Invalid object name 'box00_adn.companies'" | Ver SPARE_PARTS_MIGRATION_GUIDE.md § Problem 1 |
| RLS no filtra datos | Ver SPARE_PARTS_MIGRATION_GUIDE.md § Problem 4 |
| Trigger causa error | Ver SPARE_PARTS_MIGRATION_GUIDE.md § Problem 5 |
| FK constraint error | Ver SPARE_PARTS_MIGRATION_GUIDE.md § Problem 6 |

**Para más detalles:** Abrir **SPARE_PARTS_MIGRATION_GUIDE.md § Troubleshooting**

---

## Validaciones

### Pre-Deploy

- ✅ Tablas FK existen (box00_adn.companies, engineering.dies, etc.)
- ✅ Función RLS exists (dome_iam.fn_rls_filter_by_company_guid)
- ✅ No hay conflictos de nombres con tablas/triggers existentes

### Post-Deploy

Ver script completo en **SPARE_PARTS_MIGRATION_GUIDE.md § Validaciones Post-Deploy**

Checklist:
- ✅ 4 tablas creadas (spare_parts, spare_inventory, spare_movements, spare_subcontract)
- ✅ 3 triggers instalados (inventory update, audit, movement log)
- ✅ 7+ índices creados
- ✅ RLS configurado en 4 tablas
- ✅ 10 datos de ejemplo insertados (Bosch M-2395)
- ✅ Tablas de auditoría creadas (dome_audit.spare_*_audit)

---

## Performance

### Índices Criticos

| Tabla | Índice | Uso |
|---|---|---|
| spare_parts | IX_sp_company_part | RLS filtering rápido |
| spare_parts | IX_sp_part_number | Búsqueda por código |
| spare_inventory | IX_si_warehouse_available | Dashboard stock por almacén |
| spare_movements | IX_spm_timestamp | Auditoría historial |
| spare_movements | IX_spm_part_timestamp | Movimientos de parte específica |

### Monitoreo

```sql
-- Ver uso de índices
SELECT object_name(i.object_id) as tabla, i.name as indice,
       s.user_seeks, s.user_scans, s.user_lookups, s.user_updates
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats s ON i.object_id=s.object_id AND i.index_id=s.index_id
WHERE object_name(i.object_id) LIKE 'spare_%'
ORDER BY s.user_seeks DESC;
```

---

## IATF 16949 Compliance

### Requisitos Cubiertos

| IATF Req. | Implementación |
|---|---|
| 8.5.2 Trazabilidad | lot_id, lot_trace_id en spare_movements + spare_part_lot_traceability |
| 8.6.4 Inspecciones | quality_agreement_reference en spare_subcontract |
| 9.1.2 Satisfacción Cliente | spare_part_id linkeable desde quality.problem_reports_8d (V685) |
| 10.2 Acciones Correctivas | spare_movements audit trail + dome_audit |

### Tablas Auditoría

- `dome_audit.spare_parts_audit` — INSERT/UPDATE/DELETE de recambios
- `dome_audit.spare_movements_audit` — Cada movimiento registrado

Retención: sin límite (diseñado para compliance 10+ años)

---

## Roadmap

### v1.0 (Actual)
- ✅ 5 tablas + 4 triggers + RLS
- ✅ 10 datos ejemplo (Bosch)
- ✅ Documentación completa

### v1.1 (Próximo)
- Auto-reorden automático (si stock < reorder_level)
- Sincronización con API suppliers (SAP, EDI)
- Dashboard Grafana para KPIs
- API de trazabilidad para recalls IATF

### v2.0 (Futuro)
- Integración MRP (Material Requirements Planning)
- Forecasting de demand (ML)
- Optimización costo-tiempo entrega
- Multi-proveedor sourcing

---

## Soporte

**Responsable:** Xavier Fontcuberta (Director PaverOS)  
**Email:** xfontcuberta@paver.es  
**Slack:** #paveros-database  

### Reportar Issues

1. **Síntoma:** Describir qué pasó
2. **Contexto:** Tabla afectada, query ejecutada
3. **Logs:** Incluir error_message si aplica
4. **Pasos Reproducción:** Cómo hacer que falle

Ejemplo:
```
Síntoma: INSERT en spare_movements falla con FK error
Contexto: INSERT warehouse_id='xxx' pero warehouse no existe
Error: "The INSERT, UPDATE, or DELETE statement conflicted with a FOREIGN KEY constraint"
Pasos: 1. Obtener warehouse_id incorrecto 2. INSERT movement 3. Falla
```

---

## Licencia & Atribuciones

**Propietario:** Grupo Pàver (PaverOS)  
**Versión Base:** SQL Server 2019+  
**Autor:** Xavier Fontcuberta (Director)  
**Revisores:** Fable 5, Sonnet, Haiku (equipo IA)  

---

## Changelog

### v1.0 (2026-06-13)
- Creación inicial del módulo
- 5 tablas + 4 triggers + RLS
- 15 queries operativas
- Documentación técnica + migración + troubleshooting

---

**Última Actualización:** 2026-06-13  
**Siguiente Revisión:** 2026-07-13 (o bajo demanda)

