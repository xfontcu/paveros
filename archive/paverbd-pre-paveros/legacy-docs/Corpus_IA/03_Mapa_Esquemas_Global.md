# Mapa Global de Esquemas - PaverBD

**Actualizado:** 2026-02-23
**Versión:** 1.0 - Inventario Completo

---

## RESUMEN

PaverBD contiene **176+ tablas** distribuidas en **16 esquemas** lógicos. Este documento es el índice maestro que permite a Paver Mind localizar cualquier dato del sistema.

---

## INVENTARIO POR ESQUEMA

### 1. dbo (Esquema Principal - GMAO + Maestros Legado)

**48 tablas** | Gestión de mantenimiento, activos industriales y maestros de datos

| Grupo | Tablas | Descripción |
|-------|--------|-------------|
| **Activos** | assets, asset_categories, asset_warranty_contracts | Inventario de equipos |
| **Órdenes de Trabajo** | work_orders, wo_status_history, work_order_parts, work_order_labor, wo_invoices | Ciclo de vida de OTs |
| **Mantenimiento** | maintenance_types, maintenance_plans, maintenance_plan_tasks | Planificación preventiva |
| **Sensores IoT** | sensor_registry, sensor_readings, telemetry_raw, telemetry_aggregated | Datos de planta |
| **Alertas** | alert_rules, alert_events, escalation_contacts | Sistema de alarmas |
| **KPIs** | kpi_snapshots, Activos_Salud_KPIs | Métricas de rendimiento |
| **LOTO** | loto_permits, loto_signatures | Seguridad operativa |
| **Config** | gmao_config, external_providers | Configuración general |
| **Maestros Legado** | Clientes, Piezas, Pieza_Revisiones, Pieza_Estados, Proveedores, Proveedor_Tipos, Troqueles, Troquel_Estados, Troquel_Piezas | Datos maestros originales |
| **Otros** | Contactos, Direcciones, Cargos, Comentarios, Evidencias_Visuales, Maestro_Estados, Componentes_Maestro, Componentes_Instancias | Soporte operativo |

**Vistas maestras (6):**

- `v_gmao_open_work_orders` - OTs abiertas con contexto
- `v_gmao_kpi_dashboard` - KPIs consolidados
- `v_gmao_upcoming_maintenance` - Mantenimientos próximos
- `v_gmao_active_alerts` - Alertas activas
- `v_gmao_sensor_health` - Estado de sensores
- `v_gmao_provider_expiry` - Contratos próximos a vencer
- `v_Master_Die_Context` - Contexto Troquel→Pieza→Cliente (SSoT)

---

### 2. box16_maintenance (Caja 16 - Componentes de Troqueles)

**35 tablas** | BOM de troqueles, inventario de recambios, costes y compras

| Grupo | Tablas |
|-------|--------|
| **Componentes** | die_components, component_instances, component_interchangeable, component_cost, component_history |
| **BOM** | die_bom |
| **Inventario** | inventory_stock, inventory_movements |
| **Compras** | purchase_orders, po_line_items, cost_price_history, manufacturing_cost_breakdown |
| **Desgaste** | wear_analytics, predictive_alerts |
| **OTs** | work_orders, work_order_parts, work_order_cost_summary |
| **Supplier** | component_supplier_alternatives |
| **Planner** | planner_tasks, planner_sync_log, task_attachments, task_buckets, task_checklist, task_comments, task_labels |

---

### 3. engineering (Ingeniería de Producto)

**9 tablas** | Productos, piezas, troqueles, materiales, packaging

| Tabla | Descripción |
|-------|-------------|
| products | Catálogo de productos |
| product_versions | Versiones de producto |
| parts | Piezas/componentes del producto |
| dies | Troqueles de ingeniería |
| die_products | Relación troquel-producto |
| die_product_map | Mapeo detallado |
| raw_materials | Materiales base |
| packaging_specs | Especificaciones de embalaje |
| digital_assets | Archivos CAD/técnicos |

---

### 4. commercial (Comercial)

**5 tablas** | Clientes, contactos, ofertas

| Tabla | Descripción |
|-------|-------------|
| customers | Clientes comerciales |
| contacts | Personas de contacto |
| contact_roles | Roles de contacto |
| customer_locations | Direcciones de envío |
| offers | Ofertas/presupuestos |

---

### 5. dome_master (Cúpula Cuántica - Centro)

**15 tablas** | Seguridad, identidades, roles, auditoría, telemetría conductual

Documentado en detalle en `01_Diccionario_Esquema_Cupula.md`

---

### 6. dome_paver / dome_relem / dome_fontime (Cúpula por Empresa)

**3 tablas cada una** | Réplica de identity_anchors + audit_ledger con RLS

---

### 7. dome_shadow (Sandbox Soberano)

**3 tablas** | Cola DDL para operaciones seguras

| Tabla | Descripción |
|-------|-------------|
| ddl_staging_queue | Cola de comandos DDL |
| dev_dml_undo_log | Log de rollback |
| v_pending_ddl | Vista de DDLs pendientes |

---

### 8. dome_sec / dome_audit / dome_mic / dome_trap

**Tablas de seguridad avanzada:**

- `dome_sec`: Roles, sesiones, niveles TISAX
- `dome_audit`: Logs DDL, snapshots cuánticos
- `dome_mic`: Sellos de integridad
- `dome_trap`: HoneyPots y trampas para intrusos

---

### 9. nexus / nexus_master / nexus_paver (Caja 34 - El Tronco)

**6 tablas** | Bus de eventos, índice global, proyectos

| Tabla | Descripción |
|-------|-------------|
| event_bus | Bus de eventos inter-cajas |
| global_object_index | Índice universal de objetos |
| projects | Gestión de proyectos |

---

### 10. recambios (Gestión Avanzada de Componentes)

**17 tablas** | Calidad, proveedores, inspecciones, sourcing

| Grupo | Tablas |
|-------|--------|
| **Core** | die_components, component_instances, inventory_stock |
| **Calidad** | quality_control_plans, quality_inspections, authorized_inspectors, scrap_reasons |
| **Supplier** | suppliers, supplier_items, price_history |
| **Coste** | component_cost, maintenance_history |
| **Config** | app_config, locations, sync_logs |

---

### 11. paver_master (Contexto de Ejecución)

**4 tablas** | Estado actual del sistema

| Tabla | Descripción |
|-------|-------------|
| execution_context | Modo actual (PRODUCTION/MAINTENANCE/EMERGENCY) |
| materials | Materiales maestros |
| coatings | Recubrimientos |
| v_current_mode | Vista del modo actual |

---

### 12. master (Materiales Globales)

**2 tablas** | Catálogo de materiales y recubrimientos

---

## REGLAS DE NAVEGACIÓN PARA PAVER MIND

1. **Siempre usa el esquema completo**: `dbo.assets`, NO solo `assets`
2. **Si hay ambigüedad en work_orders**: distinguir `dbo.work_orders` (GMAO general) de `box16_maintenance.work_orders` (específico troqueles)
3. **Para datos de seguridad**: siempre consultar `dome_master.*`
4. **Para contexto del sistema**: `paver_master.v_current_mode`
5. **Para trazabilidad troquel→pieza→cliente**: `dbo.v_Master_Die_Context`

---

**Fin del mapa global**
