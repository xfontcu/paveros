# Diccionario de Esquema - GMAO PaverBD (Caja 16 / Mantenimiento)

**Actualizado:** 2026-02-23
**Versión:** 1.0 - Módulo GMAO Completo

---

## RESUMEN EJECUTIVO

El **GMAO (Gestión de Mantenimiento Asistida por Ordenador)** es el sistema central de mantenimiento de PaverBD. Gestiona activos industriales (prensas, puentes grúa, troqueles), órdenes de trabajo, planes de mantenimiento preventivo/predictivo, sensores IoT y KPIs de rendimiento.

**Arquitectura:** Esquema principal `dbo` + esquema de componentes `box16_maintenance`
**Componentes:** 48 tablas en dbo, 35 tablas en box16_maintenance, 6 vistas maestras

---

## TABLAS PRINCIPALES DEL GMAO (Esquema dbo)

### Tabla: assets

**Descripción:** Registro maestro de todos los activos físicos de la planta (prensas, grúas, compresores, troqueles)

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID del activo |
| parent_id | UNIQUEIDENTIFIER FK | Activo padre (jerarquía) |
| category_id | UNIQUEIDENTIFIER FK | Categoría (→ asset_categories) |
| department_id | UNIQUEIDENTIFIER | Departamento responsable |
| cost_center_id | UNIQUEIDENTIFIER | Centro de coste |
| code | NVARCHAR | Código interno del activo (ej: P01, G05) |
| serial_number | NVARCHAR | Número de serie del fabricante |
| name | NVARCHAR | Nombre descriptivo |
| criticality | SMALLINT | Nivel de criticidad (1=baja, 5=crítica) |
| location_building | NVARCHAR | Nave donde está ubicado |
| location_line | NVARCHAR | Línea de producción |
| location_position | NVARCHAR | Posición en la línea |
| asset_state | NVARCHAR | Estado actual: OPERATIVO / MANTENIMIENTO / AVERIADO / BAJA |
| manufacturer | NVARCHAR | Fabricante original |
| model | NVARCHAR | Modelo del equipo |
| manufacture_year | SMALLINT | Año de fabricación |
| installation_date | DATE | Fecha de instalación en planta |
| expected_eol_date | DATE | Fecha estimada de fin de vida |
| operating_hours | DECIMAL | Horas de operación acumuladas |
| cycle_count | BIGINT | Contador de ciclos (golpes de prensa) |
| qr_code | NVARCHAR | Código QR para identificación rápida |
| troquel_id | UNIQUEIDENTIFIER | Troquel actualmente montado (si aplica) |
| created_by | UNIQUEIDENTIFIER | Usuario que registró el activo |

**Relaciones clave:**

- `parent_id` → `assets.id` (jerarquía: Planta → Nave → Línea → Máquina → Subcomponente)
- `category_id` → `asset_categories.id`
- `troquel_id` → `Troqueles.troquel_id` (enlace con ingeniería)

---

### Tabla: asset_categories

**Descripción:** Clasificación jerárquica de tipos de activos

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID categoría |
| parent_id | UNIQUEIDENTIFIER FK | Categoría padre |
| code | NVARCHAR | Código (ej: PRENSA, GRUA, TROQUEL) |
| name | NVARCHAR | Nombre descriptivo |
| depth | SMALLINT | Nivel de profundidad en el árbol |
| is_leaf | BIT | TRUE si no tiene subcategorías |
| description | NVARCHAR | Descripción detallada |

---

### Tabla: work_orders

**Descripción:** Órdenes de trabajo de mantenimiento (correctivas, preventivas, predictivas)

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID de la orden |
| code | NVARCHAR | Código secuencial (OT-2026-0001) |
| asset_id | UNIQUEIDENTIFIER FK | Activo afectado (→ assets) |
| maintenance_type_id | UNIQUEIDENTIFIER FK | Tipo de mantenimiento (→ maintenance_types) |
| plan_id | UNIQUEIDENTIFIER FK | Plan que la generó (si es preventiva) |
| parent_wo_id | UNIQUEIDENTIFIER FK | OT padre (si es sub-tarea) |
| cost_center_id | UNIQUEIDENTIFIER | Centro de coste |
| priority | SMALLINT | Prioridad: 1=BAJA, 2=MEDIA, 3=ALTA, 4=URGENTE, 5=CRÍTICA |
| status | NVARCHAR | Estado: ABIERTA / EN_CURSO / ESPERANDO_MATERIAL / COMPLETADA / CERRADA / CANCELADA |
| requested_by | UNIQUEIDENTIFIER | Quien solicitó la OT |
| assigned_to | UNIQUEIDENTIFIER | Técnico asignado |
| external_provider_id | UNIQUEIDENTIFIER | Proveedor externo (si aplica) |
| description | NVARCHAR | Descripción del trabajo |
| failure_mode | NVARCHAR | Modo de fallo (si correctiva) |
| root_cause | NVARCHAR | Causa raíz identificada |
| planned_start | DATETIME2 | Inicio planificado |
| planned_end | DATETIME2 | Fin planificado |
| actual_start | DATETIME2 | Inicio real |
| actual_end | DATETIME2 | Fin real |
| resolution_time_minutes | INT | Tiempo de resolución en minutos |
| total_cost_materials | DECIMAL | Coste total de materiales |
| total_cost_labor_internal | DECIMAL | Coste mano de obra interna |
| total_cost_labor_external | DECIMAL | Coste mano de obra externa |
| total_cost | DECIMAL | Coste total (materiales + mano de obra) |
| timeout_escalated_at | DATETIME2 | Fecha de escalado automático |
| reopened_reason | NVARCHAR | Motivo de reapertura (si aplica) |
| closed_by | UNIQUEIDENTIFIER | Quién cerró la OT |

**Estados del ciclo de vida:**

```
ABIERTA → EN_CURSO → COMPLETADA → CERRADA
                  ↘ ESPERANDO_MATERIAL → EN_CURSO
CERRADA → ABIERTA (reapertura con motivo)
```

---

### Tabla: maintenance_types

**Descripción:** Catálogo de tipos de mantenimiento

| Nombre | Descripción |
|--------|-------------|
| CORRECTIVO | Reparación tras avería |
| PREVENTIVO | Mantenimiento programado por calendario |
| PREDICTIVO | Basado en datos de sensores/IA |
| CONDICIONAL | Basado en inspección visual |
| MEJORA | Modificación para optimizar rendimiento |
| CAMPAÑA | Intervención masiva programada |

---

### Tabla: maintenance_plans

**Descripción:** Planes de mantenimiento preventivo y predictivo

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID del plan |
| asset_id | UNIQUEIDENTIFIER FK | Activo asociado |
| maintenance_type_id | UNIQUEIDENTIFIER FK | Tipo de mantenimiento |
| name | NVARCHAR | Nombre del plan |
| frequency_type | NVARCHAR | CALENDAR / HOURS / CYCLES / CONDITION |
| frequency_value | DECIMAL | Valor de frecuencia (ej: 500 horas, 30 días) |
| tolerance_pct | DECIMAL | Tolerancia de desviación (%) |
| last_execution_date | DATETIME2 | Última ejecución |
| next_due_date | DATETIME2 | Próxima fecha planificada |
| is_active | BIT | Plan activo |
| ai_model_id | UNIQUEIDENTIFIER | Modelo de IA asociado (predicción) |

**Tipos de frecuencia:**

- **CALENDAR:** Cada X días (ej: cada 30 días)
- **HOURS:** Cada X horas de operación (ej: cada 500h)
- **CYCLES:** Cada X ciclos/golpes (ej: cada 100.000 golpes)
- **CONDITION:** Basado en lecturas de sensores (umbral)

---

### Tabla: sensor_registry

**Descripción:** Registro de sensores IoT instalados en activos

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID del sensor |
| asset_id | UNIQUEIDENTIFIER FK | Activo donde está instalado |
| sensor_code | NVARCHAR | Código del sensor (ej: VIB-P01-001) |
| variable | NVARCHAR | Variable medida: VIBRATION / TEMPERATURE / PRESSURE / CURRENT |
| unit | NVARCHAR | Unidad: mm/s, °C, bar, A |
| max_events_per_second | SMALLINT | Frecuencia máxima de lectura |
| is_active | BIT | Sensor operativo |
| last_seen_at | DATETIME2 | Último dato recibido |

---

### Tabla: sensor_readings

**Descripción:** Lecturas de sensores en tiempo real

| Campo | Tipo | Descripción |
|-------|------|-------------|
| sensor_id | UNIQUEIDENTIFIER FK | Sensor que generó la lectura |
| asset_id | UNIQUEIDENTIFIER FK | Activo asociado |
| metric_type | NVARCHAR | Tipo de métrica (VIBRATION, TEMP, etc.) |
| value | DECIMAL | Valor de la lectura |
| unit | NVARCHAR | Unidad de medida |
| anomaly_flag | BIT | TRUE si la IA detectó anomalía |
| reading_ts | DATETIME2 | Timestamp de la lectura |

---

### Tabla: alert_rules

**Descripción:** Reglas de alerta para monitorización automática

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID regla |
| asset_id | UNIQUEIDENTIFIER FK | Activo específico (NULL = global por categoría) |
| category_id | UNIQUEIDENTIFIER FK | Categoría de activos |
| variable | NVARCHAR | Variable a monitorizar |
| operator | NVARCHAR | Operador: GT / LT / BETWEEN / RATE_OF_CHANGE |
| threshold_value | DECIMAL | Umbral simple |
| threshold_low/high | DECIMAL | Rango (para BETWEEN) |
| severity | NVARCHAR | INFO / WARNING / CRITICAL / EMERGENCY |
| auto_create_wo | BIT | TRUE = crea OT automáticamente al dispararse |
| ai_model_id | UNIQUEIDENTIFIER | Modelo IA para predicción |

---

### Tabla: alert_events

**Descripción:** Eventos de alerta generados por las reglas

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID evento |
| rule_id | UNIQUEIDENTIFIER FK | Regla que lo disparó |
| asset_id | UNIQUEIDENTIFIER FK | Activo afectado |
| status | NVARCHAR | TRIGGERED / ACKNOWLEDGED / RESOLVED |
| trigger_value | DECIMAL | Valor que disparó la alerta |
| ai_confidence | DECIMAL | Confianza de la IA (0-100%) |
| work_order_id | UNIQUEIDENTIFIER FK | OT generada automáticamente |

---

### Tabla: kpi_snapshots

**Descripción:** Instantáneas periódicas de KPIs de mantenimiento

| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | UNIQUEIDENTIFIER PK | UUID snapshot |
| asset_id | UNIQUEIDENTIFIER FK | Activo |
| period_type | NVARCHAR | DAILY / WEEKLY / MONTHLY |
| mttr_minutes | DECIMAL | Mean Time To Repair (minutos) |
| mtbf_hours | DECIMAL | Mean Time Between Failures (horas) |
| availability_pct | DECIMAL | Disponibilidad (%) |
| oee_pct | DECIMAL | Overall Equipment Effectiveness (%) |
| total_downtime_minutes | INT | Tiempo total de parada |
| total_corrective_wo | INT | OTs correctivas en el período |
| total_preventive_wo | INT | OTs preventivas en el período |
| total_cost_period | DECIMAL | Coste total de mantenimiento |

---

### Tabla: work_order_parts

**Descripción:** Materiales y recambios utilizados en cada OT

| Campo | Tipo | Descripción |
|-------|------|-------------|
| work_order_id | UNIQUEIDENTIFIER FK | Orden de trabajo |
| physical_instance_id | UNIQUEIDENTIFIER FK | Instancia física del componente |
| part_code | NVARCHAR | Código del recambio |
| quantity_planned | DECIMAL | Cantidad planificada |
| quantity_used | DECIMAL | Cantidad realmente utilizada |
| unit_cost | DECIMAL | Coste unitario |
| line_cost | DECIMAL | Coste de línea (qty × unit_cost) |
| albaran_number | NVARCHAR | Número de albarán del proveedor |

---

### Tabla: work_order_labor

**Descripción:** Mano de obra asignada a cada OT

| Campo | Tipo | Descripción |
|-------|------|-------------|
| work_order_id | UNIQUEIDENTIFIER FK | Orden de trabajo |
| worker_type | NVARCHAR | INTERNAL / EXTERNAL |
| user_id | UNIQUEIDENTIFIER | Técnico interno (→ dome_master.identity_anchors) |
| external_provider_id | UNIQUEIDENTIFIER | Proveedor externo |
| technician_name | NVARCHAR | Nombre del técnico |
| start_time | DATETIME2 | Hora inicio trabajo |
| end_time | DATETIME2 | Hora fin trabajo |
| hours | NUMERIC | Horas trabajadas |
| hourly_rate | DECIMAL | Tarifa horaria (€/h) |
| line_cost | NUMERIC | Coste de línea |

---

## VISTAS MAESTRAS DEL GMAO

### v_gmao_open_work_orders

**Propósito:** Listado de todas las OTs abiertas con contexto completo

```sql
SELECT wo.*, a.name AS asset_name, mt.name AS maintenance_type_name
FROM dbo.work_orders wo
JOIN dbo.assets a ON wo.asset_id = a.id
LEFT JOIN dbo.maintenance_types mt ON wo.maintenance_type_id = mt.id
WHERE wo.status NOT IN ('CERRADA', 'CANCELADA')
```

### v_gmao_kpi_dashboard

**Propósito:** KPIs consolidados para el dashboard principal

### v_gmao_upcoming_maintenance

**Propósito:** Mantenimientos próximos (7 días)

### v_gmao_active_alerts

**Propósito:** Alertas activas no resueltas

### v_gmao_sensor_health

**Propósito:** Estado de salud de sensores (último ping)

### v_gmao_provider_expiry

**Propósito:** Contratos de proveedores próximos a vencer

---

## ESQUEMA box16_maintenance (Componentes de Troqueles)

### Tablas principales

| Tabla | Descripción |
|-------|-------------|
| die_components | Catálogo maestro de componentes de troqueles |
| component_instances | Instancias físicas de componentes |
| die_bom | Bill of Materials de cada troquel |
| inventory_stock | Stock actual de recambios |
| inventory_movements | Movimientos de inventario (entrada/salida) |
| component_supplier_alternatives | Proveedores alternativos por componente |
| purchase_orders | Órdenes de compra de recambios |
| po_line_items | Líneas de detalle de cada OC |
| wear_analytics | Análisis de desgaste por componente |
| predictive_alerts | Alertas predictivas de desgaste |
| work_orders | OTs específicas de troqueles |
| work_order_parts | Materiales usados en OTs de troqueles |
| component_cost | Costes acumulados por componente |

### Vistas clave

| Vista | Descripción |
|-------|-------------|
| v_Low_Stock_Alert | Componentes por debajo del stock mínimo |
| v_Die_BOM_Active | BOM activos con estado de stock |
| v_Component_Lifecycle | Ciclo de vida completo de componentes |
| v_Work_Order_Cost | Costes desglosados por OT |
| v_Supplier_Price_Compare | Comparativa de precios entre proveedores |

---

## CONSULTAS FRECUENTES PARA LA IA

### ¿Cuántas OTs hay abiertas?

```sql
SELECT COUNT(*) AS ots_abiertas FROM dbo.work_orders WHERE status NOT IN ('CERRADA', 'CANCELADA');
```

### ¿Qué activos están en mantenimiento?

```sql
SELECT name, code, location_building FROM dbo.assets WHERE asset_state = 'MANTENIMIENTO';
```

### KPIs del último mes por activo

```sql
SELECT a.name, k.mtbf_hours, k.mttr_minutes, k.oee_pct, k.availability_pct
FROM dbo.kpi_snapshots k
JOIN dbo.assets a ON k.asset_id = a.id
WHERE k.period_type = 'MONTHLY' AND k.period_start >= DATEADD(MONTH, -1, GETDATE());
```

### Alertas críticas activas

```sql
SELECT ae.triggered_at, ae.trigger_value, ar.severity, a.name AS asset_name, ar.variable
FROM dbo.alert_events ae
JOIN dbo.alert_rules ar ON ae.rule_id = ar.id
JOIN dbo.assets a ON ae.asset_id = a.id
WHERE ae.status = 'TRIGGERED' AND ar.severity IN ('CRITICAL', 'EMERGENCY');
```

### Costes de mantenimiento por activo (último trimestre)

```sql
SELECT a.name, SUM(wo.total_cost) AS coste_total, COUNT(*) AS num_ots
FROM dbo.work_orders wo
JOIN dbo.assets a ON wo.asset_id = a.id
WHERE wo.created_at >= DATEADD(QUARTER, -1, GETDATE())
GROUP BY a.name ORDER BY coste_total DESC;
```

### Stock bajo de componentes críticos

```sql
SELECT dc.name, ist.quantity_on_hand, dc.min_stock_level
FROM box16_maintenance.die_components dc
JOIN box16_maintenance.inventory_stock ist ON dc.id = ist.component_id
WHERE ist.quantity_on_hand < dc.min_stock_level;
```

---

## GLOSARIO DE TÉRMINOS

| Término | Significado |
|---------|-------------|
| OT | Orden de Trabajo |
| MTBF | Mean Time Between Failures (Tiempo medio entre fallos) |
| MTTR | Mean Time To Repair (Tiempo medio de reparación) |
| OEE | Overall Equipment Effectiveness (Eficiencia global del equipo) |
| BOM | Bill of Materials (Lista de materiales) |
| LOTO | Lock-Out / Tag-Out (Procedimiento de bloqueo de seguridad) |
| IoT | Internet of Things (sensores conectados) |
| RCA | Root Cause Analysis (Análisis de causa raíz) |

---

**Fin del diccionario GMAO**
