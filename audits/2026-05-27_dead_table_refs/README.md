# Forense — Backend SQL refs a tablas inexistentes (2026-05-27)

## Contexto

Tras fix `/fido2/login` (V503 dropeó `dome_sec.fido2_credentials` que nunca existió),
generé forense automatizado para detectar más casos del mismo patrón.

Script: `tooling/ops/find_dead_table_refs.py`. Cruza queries SQL (`FROM/JOIN/INTO/UPDATE`)
en `backend/app/**/*.py` contra `sys.tables ∪ sys.views ∪ sys.procedures ∪ funcs`.

## Resultado bruto

- 862 tablas vivas en `PaverBD`
- 140 fqnames referenciados que no son tablas
- 711 vistas/SPs/funcs adicionales registrados
- **62 referencias 100% muertas** (ni tabla, ni vista, ni SP, ni función)

Tras fix `/fido2/{login,register,verify}` (auth.py:1300+) → de 63 a 62.

## Categorías de deuda (62 fqnames)

### A) Tablas que NUNCA existieron — endpoints rotos sin uso real
Mismo patrón `/fido2/login`. Endpoint en main.py pero query siempre falla 500.

- `accounting.linea_asiento` (2 refs) — accounting.py
- `banking.movimiento_bancario` (1 ref) — accounting.py
- `commercial.customers` (1 ref) — cascade.py
- `costing.staff_cost_items` (4 refs) — staff_management.py
- `engineering.cam_tool_libraries` (6 refs) — cam_integration.py
- `engineering.normalized_components` (4 refs) — normalized_components.py
- `engineering.geometry_features` (2 refs) — geometry.py
- `engineering.geometry_analyses` (2 refs) — geometry.py
- `engineering.component_definitions` (2 refs) — machining_templates.py, file_naming_service.py
- `it.ticket_comments` (1 ref) — it_tickets.py
- `it.v_ticket_dashboard` (4 refs) — it_tickets.py
- `logistics.picking_lines` (3 refs) — finished_goods.py
- `logistics.v_shipping_dashboard` (4 refs) — shipping.py
- `maintenance.him_tasks` (2 refs) — him.py
- `maintenance.component_instances` (1 ref) — simulations.py
- `maintenance.component_types` (2 refs) — simulations.py
- `maintenance.v_spare_fill_rate` (1 ref) — spare_parts/analytics.py
- `master.dies` (8 refs) — cannibalism.py
- `master.equipment_assignments` (4 refs) — staff_management.py
- `master.machine_specs` (2 refs) — dome.py, simulations.py
- `master.quality_indicators` (1 ref) — gap4_service.py
- `nexus.v_dashboard_auditor_iatf` (1 ref) — dashboards_v243.py
- `nexus.v_dashboard_operator` (1 ref) — dashboards_v243.py
- `notary.chain_verifications` (1 ref) — notary_timestamps.py
- `notary.notary_validations` (1 ref) — notary_timestamps.py
- `production.andon_events` (2 refs) — andon_iot.py
- `production.manufacturing_orders` (1 ref) — production_kiosk.py
- `production.operator_actions` (1 ref) — gap3_service.py
- `production.v_operator_current_assignments` (2 refs) — operator_machines.py
- `products.products` (1 ref) — engineering.py
- `quality.incidents` (1 ref) — notary_timestamps.py
- `quality.production_runs` (8 refs) — production_kiosk.py
- `quality.production_stops` (2 refs) — production_kiosk.py
- `quality.v_incoming_quality_dashboard` (4 refs) — incoming_quality.py
- `quality.v_production_run_status` (1 ref) — production_kiosk.py
- `quality.v_shift_report` (2 refs) — production_kiosk.py
- `quality.vda_audit_summary` (1 ref) — isa95_vda.py
- `commercial.v_payment_aging` (1 ref) — payment_tracking.py
- `communication.alert_subscriptions` (1 ref) — gap2_service.py
- `communication.notification_delivery` (1 ref) — gap2_service.py
- `communication.notifications` (1 ref) — gap2_service.py
- `compliance.gdpr_erasure_requests` (1 ref) — gdpr.py
- `audit.supplier_score_history` (1 ref) — gap4_service.py
- `dbo.supplier_alert_thresholds` (1 ref) — gap4_service.py
- `ai.document_analysis_tasks` (1 ref) — documents.py
- `ai.m365_tokens` (2 refs) — m365_service.py

### B) Falsos positivos (comentarios o archivos ejemplo)

- `myschema.items` — pagination.py (template comentario)
- `dbo.employee_salary` — endpoints_example_integration.py (archivo demo)
- `commercial.py`, `bulk.py`, `backup.py` — comentarios "Extracted from..."

## Próxima acción

Tarea sesión dedicada Director: por cada endpoint clase A:
1. Buscar tabla viva con nombre similar (rename histórico)
2. Si existe → refactor query
3. Si NO existe → 410 Gone (patrón /fido2/login) + frontend hook deshabilitar
4. Decidir DROP endpoint+router si feature no usada

Estimación: ~25 endpoints, 1 día Sonnet asistido.

## Quick wins ya aplicados

- ✅ `/auth/fido2/login` → 410 Gone
- ✅ `/auth/fido2/register` → 410 Gone
- ✅ `/auth/fido2/verify` → 410 Gone
- ✅ frontend `useBiometricAPI.ts` register/login → stub claro
- ✅ `commercial.py`, `bulk.py`, `backup.py` comentarios = falsos positivos (no tocar)

## Comando para re-correr

```powershell
python F:\PaverOS\tooling\ops\find_dead_table_refs.py > F:\PaverOS\logs\dead_refs.txt
```

Ver [[session-2026-05-27-cierre-temas-v504-v505]] · [[feedback-cero-parches]] · [[feedback-maxima-bd-perfecta]]
