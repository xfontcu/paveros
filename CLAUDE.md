# PaverOS — Sistema Principal

> **Nota constitucional (2026-05-19)**: `PaverOS` ≡ `PaverBD`. Son el mismo sistema. La BD SQL Server sigue llamándose `PaverBD`; el monorepo vive en `F:\PaverOS\GrupoPaver\` (post Big Bang ADR-002 + ADR-043 reorganización 2026-06-02). Ver `~/.claude/projects/.../memory/feedback_paveros_vs_paverbd_constitutional.md` + ADR-043.

## Carpeta de trabajo: F:\PaverOS\GrupoPaver\
Monorepo único tras ADR-043 (2026-06-02). Estructura raíz:
- `PaverBD\` — BD SQL Server física (.mdf/.ldf, 8 filegroups, 17 GB)
- `llm-32b\` — LLM Hub `paverbd-unified:72b` + ollama-runtime + conocimiento-hub + federation
- `core\` — backend, frontend, database, infrastructure, tooling, services, bootstrap
- `Paver\` — Empresa 1 (caja Ingeniería piloto LLM + Calidad/Producción/Administración)
- `Relem\` — Empresa 2 (Adm/Cal/Mant/Prod)
- `Fontime\` — Empresa 3 (Adm/Cal/Mant/Prod)
- `docs\`, `audits\`, `Normas\`, `evidence\`, `ai\`, `storage\`, `logs\`, `security\`, `.secrets\`, `.git\`

Material legacy/histórico movido a `D:\PaverBD\PaverOS\historico\2026-06-02-pre-grupopaver-reorg\` (norma "nunca borrar - mover a obsoleto/").

## Arquitectura
- **Backend**: FastAPI (Python 3.11) en puerto 8012 — `F:\PaverOS\GrupoPaver\core\backend\`
- **Frontend**: React 18 + Vite + TypeScript en puerto 3001 — `F:\PaverOS\GrupoPaver\core\frontend\`
- **BD**: SQL Server `PaverBD` en servidor `PAVER-TEC-6` (Windows Auth), archivos físicos en `F:\PaverOS\GrupoPaver\PaverBD\data\` y `\logs\`
- **Ollama**: puerto **11435** (no 11434 — evita colisión wslrelay+docker), modelos en `F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models\` (12 modelos incl. paverbd-security:8b)
- **56 schemas**, 827 tablas — 189 invariantes activas (post-V660 2026-06-01)
- **Auth 3 capas cascade** (ADR-043): Dept → Empresa → Grupo, cada token cosign-signed TTL 8h

## Credenciales (2026-05-19)
- **Admin Director**: `xfontcuberta@paver.es` — único usuario operativo. ROL24 Administrador Sistema (security_level 5). Único con permiso para crear usuarios y asignar roles.
- Contraseña en `.env` del backend / gestor credenciales Director. **NUNCA hardcodear ni guardar en memoria persistente.**
- Otros 58 entries en `dome_iam.users` son seeds del 2026-03-22 + test users — sin uso real.
- JWT httpOnly cookie (production) / localStorage (v27 legacy).

## Empresas
- 10: Grupo Pàver, 20: Pàver, 30: Relem, 40: Fontime

## Tamaño del sistema (verificado 2026-05-19)
- Backend: 1.458+ endpoints, 106+ route files (cifra de marzo 2026, crece)
- Frontend: 160+ páginas, 600+ endpoints consumidos, 50+ services
- Database: **827 tablas**, 56 schemas, 60 invariantes activas, 131 migraciones tracked + 8 V001-V008 paveros sin tracking
- Migraciones registradas: hasta **V380** (2026-05-13) en `dbo.migration_history`

## Hallazgos críticos del Análisis Forense (28/03/2026)

### CRÍTICO — SQL Injection (15+ puntos)
- `concilio_v27.py` líneas 213, 235-247, 558, 584-586, 608-634: f-strings en SQL
- Patrón: `f"WHERE ms.machine_id = '{machine_id}'"` → debe ser parametrizado

### ALTO — RLS Ausente (36+ endpoints)
- `concilio_v27.py`: format_registry, cutting_tools sin filtro RLS
- 54+ WHERE clause construidos con f-strings en `ai.py`, `ai_chat.py`, `approvals.py`

### ALTO — dev-login sin protección
- `auth.py:345`: endpoint POST `/auth/dev-login` sin rate limiting ni API key
- Solo protegido por check de `system_mode = IMPLEMENTACION`

### MEDIO — SELECT * con varbinary
- Tablas con `integrity_hash` (varbinary): `audit_ledger`, `component_lifecycle_log`, `stock_movements`
- `ai.py`, `concilio_v27.py`, `commercial_v2.py` usan SELECT * que incluye binarios

### MEDIO — Error handling inconsistente
- 40+ bare exception handlers con `return {"error": str(e)}`
- Falta Pydantic schemas en 100+ endpoints

## Configuración
- `.env`: `F:\PaverOS\GrupoPaver\core\backend\.env`
- `DB_SERVER=PAVER-TEC-6`, `DB_NAME=PaverBD` (nombre catálogo SQL no cambia)
- Vite proxy: `/api` → `http://127.0.0.1:8012`
- Frontend port: 3001, Backend port: 8012
- Ollama: `OLLAMA_HOST=127.0.0.1:11435`, `OLLAMA_MODELS=F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models`
- Boot: `powershell -ExecutionPolicy Bypass -File F:\PaverOS\GrupoPaver\boot.ps1` (v4 ADR-043)

## Workers background
- `event_worker_loop` (nexus.event_bus, 30s)
- `telemetry_aggregator_loop` (daily/24h)
- `visi_watcher_loop` (.wkf/.step)
- `geometry_watcher_loop` (STEP/WKF)
- `reminder_worker_loop` (hourly)
- `health_monitor_loop` (60s)

## Notas importantes
- **Windows IPv6 issue**: Vite proxy falla si target usa "localhost" → usar "127.0.0.1"
- El sistema usa httpOnly cookies para JWT (no localStorage como v27)
- Frontend llama `GET /auth/me` para validar sesión (endpoint requerido)
- Production tiene migraciones 001-023 + 036-041
- **DDL protection trigger**: `trg_protect_critical_tables` protege 19 tablas críticas contra ALTER/DROP
  - Para modificar tablas protegidas: `DISABLE TRIGGER trg_protect_critical_tables ON DATABASE; ... ENABLE TRIGGER ...`
- 3 tablas temporales (system-versioned): `dome_iam.roles`, `engineering.dies`, `master.machines`

## Migraciones ejecutadas (29/03/2026)

### Migración 038 + 038b: Spare Parts & Die Maintenance
- 3 CHECK constraints (`stock_levels`, `stock_movements`)
- ~~Tabla `maintenance.stock_reservations` (5 FKs)~~ → **NUNCA SE CREÓ EN V038**. Bug detectado 2026-05-19. Recuperada por **V381 + ADR-006** (`F:/PaverOS/GrupoPaver/docs/adr/ADR-006-stock-reservations-recovery.md`).
- 4 columnas trazabilidad en `component_instances`
- 3 columnas especificación en `die_components`
- 4 vistas operativas (`v_stock_by_die`, `v_stock_coverage_days`, `v_dies_maintenance_due`, `v_component_wear_status`)
- Trigger `TR_dies_recalc_next_maintenance`
- Tabla `quality.incoming_inspections` (IATF 8.6.4)
- 5 índices rendimiento

### Migración 039: Restore hacked_table names
- 7 tablas core estaban renombradas como `hacked_table` con sinónimos
- Restauradas: `box00_adn.companies`, `dome_core.cupula_scopes`, `dome_iam.roles`, `engineering.dies`, `maintenance.work_orders`, `master.machines`, `production.production_orders`
- 3 tablas temporales re-habilitadas correctamente
- 0 sinónimos restantes

### Migración 040 (a–d): Consolidate duplicate tables
- 12 tablas secundarias eliminadas, datos consolidados en tablas maestras:
  - `dome_sec.login_attempts` → `dome_iam.login_attempts`
  - `dome_sec.intellectual_property` → `rdi.intellectual_property`
  - `dbo.data_retention_policies` → `compliance.data_retention_policies`
  - `rrhh.staff_assignments` → `box00_adn.staff_assignments`
  - `nexus.department_relations` → `box00_adn.department_relations`
  - `supply.suppliers` → `master.suppliers` (PK int→UUID via name match)
  - `logistics.delivery_notes` → `commercial.delivery_notes`
  - `financial.invoices` → `commercial.invoices`
  - `commercial.quotations_v2` → `commercial.quotations`
  - `docvault.documents` → `maintenance.documents`
  - `ai.vision_inspections` → `quality.vision_inspections`
  - `quality.lessons_learned` → `rdi.lessons_learned`
- 3 tablas `_History` huérfanas eliminadas
- 15 FKs re-apuntadas a tablas maestras
- ~130 columnas añadidas a tablas maestras desde secundarias
- Backend actualizado: 12 archivos Python con referencias corregidas

### Migración 041: Hoja de Mantenimiento de Troqueles (29/03/2026)
- Columna `stock_processed BIT DEFAULT 0` en `maintenance.work_order_components` (evita doble descuento)
- Columna `old_instance_destination VARCHAR(30)` con CHECK (sharpening / scrapped / rework / quality_hold)
- **Backend** (`work_orders.py`):
  - `GET /work-orders/{id}/maintenance-sheet` — componentes del troquel + instancias + stock + acciones OT
  - `GET /work-orders/{id}/available-replacements/{comp_def_id}` — instancias en stock para sustitución
  - `POST /work-orders/{id}/components` mejorado — transacción única:
    - replaced/installed: instala nueva pieza, descuenta stock, genera movimiento + lifecycle log
    - removed: marca instancia retirada con destino (afilado / agotado / rework / quality_hold)
    - ground: incrementa `regrind_count` + lifecycle log
    - reconditioned/inspected/adjusted: solo registra acción
- **Schemas** (`schemas/work_orders.py`): `InstanceDestinationEnum`, `MaintenanceSheetComponent`, `MaintenanceSheetResponse`, `AvailableReplacement`
- **Frontend** (`WorkOrderDetail.tsx`):
  - Tab "Hoja Mant." con `TabMantenimiento` + `ActionFormInline`
  - Lista componentes del troquel con posición, categoría, instancia instalada, stock disponible
  - Formulario inline: tipo acción, picker pieza nueva del almacén, destino pieza retirada
- **API service** (`api.ts`): `workOrders.maintenanceSheet`, `workOrders.availableReplacements`
- **Hooks** (`useApi.ts`): `useMaintenanceSheet`, `useAvailableReplacements`, `useAddWoComponentAction`
