# MÓDULO GMAO — INTEGRACIÓN EN LA BIBLIA PAVER v8.0

## Sección añadida: 2026-02-19 | Versión: 1.0

---

> **Principio rector GMAO-PGO**: "Cero averías no planificadas. Todo lo que se puede predecir, se debe predecir. Todo lo que se puede medir, se debe medir. La herramienta sirve al compañero, no al revés."

---

## 1. Identidad del Módulo

- **Nombre canónico**: GMAO (Gestión de Mantenimiento Asistido por Ordenador)
- **Cluster en Arquitectura Paver**: Caja 16 — MAINT (Antes referenciada como 08 por error histórico documentado)
- **Stack**: SQL Server (T-SQL), UUID v4 (UNIQUEIDENTIFIER), snake_case, is_active (solo aditivo), The Chronicle (auditoría inmutable)
- **Arquetipo de integración**: tronco NEXUS (Caja 34) → GMAO → clusters subordinados
- **Versión Conceptual**: v2.0 — 2026-02-20 (Adaptación Cúpula)

---

## 2. Filosofía de No Redundancia

El módulo GMAO **no duplica** datos de otros clusters. Solo registra relaciones:

| Entidad | Origen real | En GMAO |
|---|---|---|
| Usuarios y roles | CORE cluster | FK `users.id` (sin FK física en tablas de alta frecuencia) |
| Departamentos | ORG cluster | FK `departments.id` como campo UUID |
| Skills de técnicos | RRHH cluster | FK `skills_matrix.id` en `work_order_labor` |
| Repuestos en stock | STOCK cluster | FK `physical_instances.id` en `work_order_parts` |
| Modelos IA | GOB-IA cluster | FK `ai_models.id` en `alert_rules` y `maintenance_plans` |
| Troqueles | TROQUEL cluster | Campo `troquel_id` en `assets` (FK deuda técnica v1.0) |
| Instrumentos calibración | METRO cluster | Campo `calibration_instrument_id` en `assets` (deuda técnica v1.0) |

---

## 3. Entidades Canónicas (22 tablas)

### Grupo A — Maestros

- `gmao_config` — parámetros configurables del módulo
- `asset_categories` — árbol jerárquico de tipos de activos (máx 5 niveles)
- `maintenance_types` — tipos de OT (CORRECTIVE, PREVENTIVE, PREDICTIVE, LOTO, INSPECTION, DECOMMISSION_AUDIT)
- `external_providers` — proveedores de mantenimiento externo
- `escalation_contacts` — destinatarios de alertas por turno y severidad

### Grupo B — Activos

- `assets` — registro central de activos físicos (prensas, troqueles, transportadores...)
- `asset_warranty_contracts` — contratos de garantía y servicio
- `sensor_registry` — sensores IoT asociados a activos

### Grupo C — Planificación

- `maintenance_plans` — frecuencias de mantenimiento preventivo
- `maintenance_plan_tasks` — checklist paso a paso por plan

### Grupo D — Operativa

- `work_orders` — órdenes de trabajo (OT) — entidad central del módulo (con FK opcional `target_component_uuid` a Caja 15)
- `wo_status_history` — historial de cambios de estado de OTs
- `wo_invoices` — facturas de proveedores externos por OT
- `work_order_parts` — materiales y repuestos consumidos
- `work_order_labor` — horas de mano de obra (interna/externa)
- `loto_permits` — permisos LOTO de bloqueo de activos
- `loto_signatures` — firmas de quórum para activar/desactivar LOTO

### Grupo G — Puentes de Subcontratación y Fabricación

- `maint_machining_requests` — solicitudes a Producción para mecanizar recambios internamente
- `maint_subcontract_requests` — solicitudes a Compras para subcontratar reparaciones/piezas externas

### Grupo E — Telemetría e Inteligencia

- `telemetry_raw` — lecturas crudas de sensores (tabla particionada por mes)
- `telemetry_aggregated` — agregados estadísticos (1min, 5min, 1h, 1día)
- `alert_rules` — reglas de umbral configurables por variable y activo
- `alert_events` — instancias de alertas disparadas, con escalado

### Grupo F — KPI

- `kpi_snapshots` — métricas históricas (MTTR, MTBF, disponibilidad, OEE) por período

---

## 4. Reglas de Negocio No Negociables

| Código | Descripción corta | Implementación |
|---|---|---|
| BN-GMAO-0035 | Sin ciclos en árbol de activos | Trigger `trg_asset_tree` |
| BN-GMAO-0036 | Máximo 5 niveles de profundidad | Trigger `trg_asset_tree` |
| BN-GMAO-0037 | Garantía activa bloquea OTs internas | Trigger `trg_warranty_block` |
| BN-GMAO-0038 | Transiciones de estado OT solo según SM-GMAO-02 | Trigger `trg_wo_transition` |
| BN-GMAO-0039 | LOTO requiere quórum de firmantes | Trigger `trg_loto_quorum` |
| BN-GMAO-0040 | Bloqueo LOTO cruzado padre-hijo | Trigger `trg_loto_cross_asset` |
| BN-GMAO-0041 | OT en espera > 72h → escalado automático | `pg_cron` + `fn_wo_timeout_escalation` |
| BN-GMAO-0042 | Rate limiting de sensores defectuosos | Trigger `trg_telemetry_rate` |
| BN-GMAO-0043 | Evaluación de umbrales de alerta post-agregación | `fn_evaluate_alert_rules` |
| BN-GMAO-0044 | MTTR calculado automáticamente al cierre de OT | Trigger `trg_wo_close_kpi` |
| BN-GMAO-0045 | OT de seguridad bloquea activo (`blocked_safety`) | Trigger `trg_asset_safety_block` |
| BN-GMAO-0046 | Costes OT consolidados en tiempo real | Trigger `trg_parts_cost_rollup` + `trg_labor_cost_rollup` |
| BN-GMAO-0047 | Código OT autogenerado `OT-YYYY-#####` | Trigger `trg_wo_code` |
| BN-GMAO-0048 | Solo un LOTO activo por activo | Índice parcial único `uidx_loto_active_per_asset` |

---

## 5. Máquinas de Estado

### SM-GMAO-01 — Estado del Activo

```
operational ↔ degraded ↔ stopped
operational → planned_shutdown → operational
operational → in_maintenance → operational
operational → blocked_warranty → operational (cuando vence garantía)
operational → blocked_safety → operational (cuando se cierra OT seguridad)
* → decommissioned (irreversible sin OT DECOMMISSION_AUDIT)
* → quarantine (inspección de calidad)
```

### SM-GMAO-02 — Estado de la OT

```
draft → approved → assigned → in_progress
in_progress → waiting_parts / waiting_loto / suspended / closed
waiting_* → in_progress
closed → draft (reapertura excepcional: requiere reopened_reason + rol gmao_manager)
* → cancelled
```

### SM-GMAO-03 — Estado del LOTO

```
pending → locked (con quórum lock) → unlocked (con quórum unlock)
pending/locked → cancelled
```

---

## 6. Principios de Arquitectura de Datos (Ley de la Cúpula)

1. **UUID v4 (UNIQUEIDENTIFIER)** como PK absoluta en todas las tablas de negocio.
2. **Aditividad Estricta**: Soft-delete reemplazado por `is_active BIT DEFAULT 1`. Las eliminaciones físicas están prohibidas (Regla PGO).
3. **Bloque Forense PGO ("The Chronicle")**: Todas las tablas operativas DEBEN contener:
   - `created_at DATETIME2(3) DEFAULT SYSDATETIME()`
   - `created_by UNIQUEIDENTIFIER` (FK Caja 00)
   - `modified_at DATETIME2(3) DEFAULT SYSDATETIME()`
   - `modified_by UNIQUEIDENTIFIER` (FK Caja 00)
4. **Frontera Multi-Inquilino (RLS)**: Todas las tablas operativas DEBEN contener `company_id INT` y `department_id UNIQUEIDENTIFIER`.
5. **Columnas generadas**: `total_cost`, `line_cost`, `hours` son `AS (...) PERSISTED` (o calculadas en vistas materializadas/triggers).
6. **SQL Server Agent Jobs**: Reemplaza a pg_cron para timeout de OTs y mantenimientos internos nocturnos a las 02:00.
7. **Configuración dinámica**: tabla `gmao_config` permite ajustar timeouts y retenciones sin tocar código duro.

---

## 7. Deudas Técnicas Documentadas (v1.0)

| Deuda | Descripción | Para versión |
|---|---|---|
| DT-GMAO-01 | FK real `assets.troquel_id` → `die_assets(id)` | v1.1 (tras implantación TROQUEL cluster) |
| DT-GMAO-02 | FK real `assets.calibration_instrument_id` → `instruments(id)` | v1.2 (tras implantación METRO cluster) |
| DT-GMAO-03 | Tabla `wo_cost_splits` para distribución de costes OT entre CC | v1.1 |
| DT-GMAO-04 | `kpi_snapshots.oee_pct` requiere datos del cluster PRODUCCIÓN | v2.0 |
| DT-GMAO-05 | `pg_cron` jobs pendientes de activar en el servidor de producción | Despliegue |

---

## 8. Scripts SQL de Despliegue

Los 3 scripts deben ejecutarse **en orden** sobre una BD PostgreSQL 16+ vacía:

1. `d:\PaverBD\SQL\GMAO\01_GMAO_Schema.sql` — Tablas, índices, datos semilla
2. `d:\PaverBD\SQL\GMAO\02_GMAO_Triggers.sql` — Funciones, triggers, pg_cron
3. `d:\PaverBD\SQL\GMAO\03_GMAO_Views.sql` — Vistas operativas y dashboard

**Prerequisito**: El cluster CORE debe existir con las tablas `users` y `departments`. Para testing, los stubs creados en el script de verificación son suficientes.

---

*Integrado en La Biblia Paver v8.0 por Antigravity — 2026-02-19*
