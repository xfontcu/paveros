# PaverBD - Proyecto Principal

## Carpeta de trabajo: F:\PaverBD\production
La carpeta de producciÃ³n es la versiÃ³n principal. NO usar F:\PaverBD\v27 (versiÃ³n legacy).

## Arquitectura
- **Backend**: FastAPI (Python 3.11) en puerto 8012 - F:\PaverBD\production\backend
- **Frontend**: React 18 + Vite + TypeScript en puerto 3001 - F:\PaverBD\production\frontend
- **BD**: SQL Server `PaverBD` en servidor `PAVER-TEC-6` (Windows Auth)
- **32 schemas**, ~538 tablas, 150+ vistas, 58 triggers, 34 stored procedures

## Credenciales
- Admin: admin@paver.com / [VER .env - NUNCA HARDCODEAR] (security_level 5, ROL24)
- Hamza: hhamdan@paver.es
- JWT httpOnly cookie (production) / localStorage (v27 legacy)

## Empresas
- 10: Grupo PÃ ver, 20: PÃ ver, 30: Relem, 40: Fontime

## TamaÃ±o del sistema
- Backend: 1,458 endpoints, 106 route files
- Frontend: 160 pÃ¡ginas, 600+ endpoints consumidos, 50+ services
- Database: 189 tablas, 3,583+ constraints

## Hallazgos CrÃ­ticos del AnÃ¡lisis Forense (28/03/2026)

### CRÃTICO - SQL Injection (15+ puntos)
- `concilio_v27.py` lÃ­neas 213, 235-247, 558, 584-586, 608-634: f-strings en SQL
- PatrÃ³n: `f"WHERE ms.machine_id = '{machine_id}'"` â†’ debe ser parametrizado

### ALTO - RLS Ausente (36+ endpoints)
- `concilio_v27.py`: format_registry, cutting_tools sin filtro RLS
- 54+ WHERE clause construidos con f-strings en ai.py, ai_chat.py, approvals.py

### ALTO - dev-login sin protecciÃ³n
- `auth.py:345`: endpoint POST /auth/dev-login sin rate limiting ni API key
- Solo protegido por check de system_mode = IMPLEMENTACION

### MEDIO - SELECT * con varbinary
- Tablas con integrity_hash (varbinary): audit_ledger, component_lifecycle_log, stock_movements
- ai.py, concilio_v27.py, commercial_v2.py usan SELECT * que incluye binarios

### MEDIO - Error handling inconsistente
- 40+ bare exception handlers con `return {"error": str(e)}`
- Falta Pydantic schemas en 100+ endpoints

## ConfiguraciÃ³n
- .env: F:\PaverBD\production\backend\.env
- DB_SERVER=PAVER-TEC-6, DB_NAME=PaverBD
- Vite proxy: /api â†’ http://127.0.0.1:8012
- Frontend port: 3001, Backend port: 8009

## Workers background
- event_worker_loop (nexus.event_bus, 30s)
- telemetry_aggregator_loop (daily/24h)
- visi_watcher_loop (.wkf/.step)
- geometry_watcher_loop (STEP/WKF)
- reminder_worker_loop (hourly)
- health_monitor_loop (60s)

## Notas importantes
- Windows IPv6 issue: Vite proxy falla si target usa "localhost" â†’ usar "127.0.0.1"
- El sistema usa httpOnly cookies para JWT (no localStorage como v27)
- Frontend llama GET /auth/me para validar sesiÃ³n (endpoint requerido)
- Production tiene migraciones 001-023 + 036-041
- DDL protection trigger: `trg_protect_critical_tables` protege 19 tablas crÃ­ticas contra ALTER/DROP
  - Para modificar tablas protegidas: DISABLE TRIGGER trg_protect_critical_tables ON DATABASE; ... ENABLE TRIGGER ...
- 3 tablas temporales (system-versioned): dome_iam.roles, engineering.dies, master.machines

## Migraciones ejecutadas (29/03/2026)

### MigraciÃ³n 038 + 038b: Spare Parts & Die Maintenance
- 3 CHECK constraints (stock_levels, stock_movements)
- Tabla maintenance.stock_reservations (5 FKs)
- 4 columnas trazabilidad en component_instances
- 3 columnas especificaciÃ³n en die_components
- 4 vistas operativas (v_stock_by_die, v_stock_coverage_days, v_dies_maintenance_due, v_component_wear_status)
- Trigger TR_dies_recalc_next_maintenance
- Tabla quality.incoming_inspections (IATF 8.6.4)
- 5 Ã­ndices rendimiento

### MigraciÃ³n 039: Restore hacked_table names
- 7 tablas core estaban renombradas como `hacked_table` con sinÃ³nimos
- Restauradas: box00_adn.companies, dome_core.cupula_scopes, dome_iam.roles, engineering.dies, maintenance.work_orders, master.machines, production.production_orders
- 3 tablas temporales re-habilitadas correctamente
- 0 sinÃ³nimos restantes

### MigraciÃ³n 040 (a-d): Consolidate duplicate tables
- 12 tablas secundarias eliminadas, datos consolidados en tablas maestras:
  - dome_sec.login_attempts â†’ dome_iam.login_attempts
  - dome_sec.intellectual_property â†’ rdi.intellectual_property
  - dbo.data_retention_policies â†’ compliance.data_retention_policies
  - rrhh.staff_assignments â†’ box00_adn.staff_assignments
  - nexus.department_relations â†’ box00_adn.department_relations
  - supply.suppliers â†’ master.suppliers (PK intâ†’UUID via name match)
  - logistics.delivery_notes â†’ commercial.delivery_notes
  - financial.invoices â†’ commercial.invoices
  - commercial.quotations_v2 â†’ commercial.quotations
  - docvault.documents â†’ maintenance.documents
  - ai.vision_inspections â†’ quality.vision_inspections
  - quality.lessons_learned â†’ rdi.lessons_learned
- 3 tablas _History huÃ©rfanas eliminadas
- 15 FKs re-apuntadas a tablas maestras
- ~130 columnas aÃ±adidas a tablas maestras desde secundarias
- Backend actualizado: 12 archivos Python con referencias corregidas

### MigraciÃ³n 041: Hoja de Mantenimiento de Troqueles (29/03/2026)
- Columna `stock_processed BIT DEFAULT 0` en `maintenance.work_order_components` (evita doble descuento)
- Columna `old_instance_destination VARCHAR(30)` con CHECK (sharpening/scrapped/rework/quality_hold)
- **Backend** (work_orders.py):
  - `GET /work-orders/{id}/maintenance-sheet` â€” componentes del troquel + instancias + stock + acciones OT
  - `GET /work-orders/{id}/available-replacements/{comp_def_id}` â€” instancias en stock para sustituciÃ³n
  - `POST /work-orders/{id}/components` mejorado â€” transacciÃ³n Ãºnica:
    - replaced/installed: instala nueva pieza, descuenta stock, genera movimiento + lifecycle log
    - removed: marca instancia retirada con destino (afilado/agotado/rework/quality_hold)
    - ground: incrementa regrind_count + lifecycle log
    - reconditioned/inspected/adjusted: solo registra acciÃ³n
- **Schemas** (schemas/work_orders.py): InstanceDestinationEnum, MaintenanceSheetComponent, MaintenanceSheetResponse, AvailableReplacement
- **Frontend** (WorkOrderDetail.tsx):
  - Tab "Hoja Mant." con TabMantenimiento + ActionFormInline
  - Lista componentes del troquel con posiciÃ³n, categorÃ­a, instancia instalada, stock disponible
  - Formulario inline: tipo acciÃ³n, picker pieza nueva del almacÃ©n, destino pieza retirada
- **API service** (api.ts): workOrders.maintenanceSheet, workOrders.availableReplacements
- **Hooks** (useApi.ts): useMaintenanceSheet, useAvailableReplacements, useAddWoComponentAction



