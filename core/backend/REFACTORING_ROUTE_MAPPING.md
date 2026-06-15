# Route Mapping: 197 Files → 16 Modules

**Documento de referencia rápida:** Dónde va cada route file actual.

---

## 1. DOME_IAM (Master Identity)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/auth.py` | `modules/dome_iam/routes.py` | `/dome/auth/*` | Login, dev-login, logout, refresh |
| `api/routes/users.py` | `modules/dome_iam/routes.py` | `/dome/users/*` | CRUD usuarios |
| `api/routes/dome.py` | `modules/dome_iam/routes.py` | `/dome/*` | IAM general |
| `api/routes/rbac.py` | `modules/dome_iam/routes.py` | `/dome/roles/*` | Roles, permissions, segregation |
| `api/routes/security.py` | `modules/dome_iam/routes.py` | `/dome/security/*` | Audit, headers, validation |
| `api/routes/security_ai.py` | `modules/ai_lms/routes.py` | `/ai-lms/security/*` | (Cross-module, pero mostly AI) |

**Routes que se combinan en `/dome/`:**
- POST `/dome/auth/login`
- POST `/dome/auth/dev-login`
- GET `/dome/auth/me`
- POST `/dome/auth/logout`
- POST `/dome/auth/refresh`
- GET/POST `/dome/users`
- GET/PUT/DELETE `/dome/users/{id}`
- GET/POST `/dome/roles`
- PUT `/dome/roles/{id}`
- POST `/dome/roles/{role_id}/permissions`
- GET `/dome/permissions`
- GET `/dome/security/audit`

---

## 2. ENGINEERING (Ingeniería)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/dies.py` | `modules/engineering/routes.py` | `/engineering/dies/*` | Troqueles |
| `api/routes/components.py` | `modules/engineering/routes.py` | `/engineering/components/*` | Componentes |
| `api/routes/machines.py` | `modules/engineering/routes.py` | `/engineering/machines/*` | Máquinas |
| `api/routes/cnc_programs.py` | `modules/engineering/routes.py` | `/engineering/cnc-programs/*` | Programas CNC |
| `api/routes/engineering.py` | `modules/engineering/routes.py` | `/engineering/*` | General engineering |
| `api/routes/engineering_workflow.py` | `modules/engineering/routes.py` | `/engineering/workflows/*` | Flujos trabajo |
| `api/routes/geometry.py` | `modules/engineering/routes.py` | `/engineering/geometry/*` | STEP files, 3D |

**Routes que se combinan en `/engineering/`:**
- GET/POST `/engineering/dies`
- GET/PUT/DELETE `/engineering/dies/{id}`
- GET `/engineering/dies/{id}/components`
- GET/POST `/engineering/dies/{id}/components`
- GET/POST `/engineering/components`
- GET/PUT `/engineering/components/{id}`
- GET/POST `/engineering/machines`
- GET `/engineering/machines/{id}/status`
- GET/POST `/engineering/cnc-programs`
- GET `/engineering/geometry/{component_id}`

---

## 3. COMERCIAL (Comercial)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/commercial_v2.py` | `modules/comercial/routes.py` | `/comercial/*` | Comercial v2 (actual) |
| `api/routes/commercial_legacy.py` | DEPRECATED | — | Legacy, integrado en v2 |
| `api/routes/orders.py` | `modules/comercial/routes.py` | `/comercial/orders/*` | Órdenes |
| `api/routes/shipping.py` | `modules/comercial/routes.py` | `/comercial/shipping/*` | Envíos |
| `api/routes/invoices.py` | `modules/comercial/routes.py` | `/comercial/invoices/*` | Facturas |
| `api/routes/quotations.py` | `modules/comercial/routes.py` | `/comercial/quotations/*` | Cotizaciones |
| `api/routes/payment_tracking.py` | `modules/comercial/routes.py` | `/comercial/payments/*` | Pagos |

**Routes que se combinan en `/comercial/`:**
- GET/POST `/comercial/orders`
- GET/PUT `/comercial/orders/{id}`
- GET `/comercial/orders/{id}/shipping`
- GET/POST `/comercial/invoices`
- GET `/comercial/invoices/{id}/pdf`
- GET/POST `/comercial/quotations`
- GET `/comercial/quotations/{id}`
- POST `/comercial/quotations/{id}/to-order`
- GET/POST `/comercial/payments`
- GET `/comercial/payments/{id}/status`

---

## 4. QUALITY (Calidad)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/quality_module.py` | `modules/quality/routes.py` | `/quality/*` | General calidad |
| `api/routes/quality_advanced.py` | `modules/quality/routes.py` | `/quality/advanced/*` | Análisis avanzado |
| `api/routes/quality_reactive.py` | `modules/quality/routes.py` | `/quality/reactive/*` | Control reactivo |
| `api/routes/inspections.py` | `modules/quality/routes.py` | `/quality/inspections/*` | Inspecciones |
| `api/routes/incoming_quality.py` | `modules/quality/routes.py` | `/quality/incoming/*` | Recepción |
| `api/routes/quality_flags.py` | `modules/quality/routes.py` | `/quality/flags/*` | Banderas |

**Routes que se combinan en `/quality/`:**
- GET/POST `/quality/inspections`
- GET/PUT `/quality/inspections/{id}`
- GET `/quality/inspections/{id}/report`
- GET/POST `/quality/incoming`
- GET `/quality/incidents`
- POST `/quality/incidents/{id}/resolve`
- GET `/quality/flags`
- POST `/quality/flags/{id}/acknowledge`

---

## 5. PRODUCTION (Producción)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/work_orders.py` | `modules/production/routes.py` | `/production/work-orders/*` | Órdenes trabajo |
| `api/routes/work_order_operations.py` | `modules/production/routes.py` | `/production/work-orders/{id}/operations/*` | Operaciones WO |
| `api/routes/manufacturing_orders.py` | `modules/production/routes.py` | `/production/manufacturing-orders/*` | Órdenes fabricación |
| `api/routes/production_orders.py` | `modules/production/routes.py` | `/production/orders/*` | Órdenes producción |
| `api/routes/production_kiosk.py` | `modules/production/routes.py` | `/production/kiosk/*` | Kiosko piso |

**Routes que se combinan en `/production/`:**
- GET/POST `/production/work-orders`
- GET/PUT `/production/work-orders/{id}`
- GET `/production/work-orders/{id}/maintenance-sheet`
- POST `/production/work-orders/{id}/components`
- POST `/production/work-orders/{id}/operations`
- GET/POST `/production/manufacturing-orders`
- GET `/production/kiosk`
- POST `/production/kiosk/checkin`

---

## 6. SUPPLY_CHAIN (Cadena Suministro)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/stock.py` | `modules/supply_chain/routes.py` | `/supply-chain/stock/*` | Stock |
| `api/routes/spare_parts.py` | `modules/supply_chain/routes.py` | `/supply-chain/spare-parts/*` | Repuestos |
| `api/routes/spare_part_traceability.py` | `modules/supply_chain/routes.py` | `/supply-chain/spare-parts/traceability/*` | Trazabilidad |
| `api/routes/spare_part_approvals.py` | `modules/supply_chain/routes.py` | `/supply-chain/spare-parts/approvals/*` | Aprobaciones |
| `api/routes/procurement.py` | `modules/supply_chain/routes.py` | `/supply-chain/procurements/*` | Compras |
| `api/routes/suppliers.py` | `modules/supply_chain/routes.py` | `/supply-chain/suppliers/*` | Proveedores |
| `api/routes/supply_chain.py` | `modules/supply_chain/routes.py` | `/supply-chain/*` | General |
| `api/routes/raw_materials.py` | `modules/supply_chain/routes.py` | `/supply-chain/raw-materials/*` | Materias primas |
| `api/routes/normalized_components.py` | `modules/supply_chain/routes.py` | `/supply-chain/components/normalized/*` | Componentes |

**Routes que se combinan en `/supply-chain/`:**
- GET/POST `/supply-chain/stock`
- GET `/supply-chain/stock/{sku}/levels`
- POST `/supply-chain/stock/{sku}/adjust`
- GET/POST `/supply-chain/spare-parts`
- GET `/supply-chain/spare-parts/{id}/traceability`
- GET/POST `/supply-chain/procurements`
- GET/POST `/supply-chain/suppliers`
- GET `/supply-chain/suppliers/{id}/performance`
- GET `/supply-chain/raw-materials`

---

## 7. MAINTENANCE (Mantenimiento)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/maintenance.py` | `modules/maintenance/routes.py` | `/maintenance/*` | General |
| `api/routes/maintenance_bd.py` | `modules/maintenance/routes.py` | `/maintenance/schedules/*` | Planificación |
| `api/routes/maintenance_kanban.py` | `modules/maintenance/routes.py` | `/maintenance/kanban/*` | Vista kanban |
| `api/routes/maintenance_reports.py` | `modules/maintenance/routes.py` | `/maintenance/reports/*` | Reportes |

**Routes que se combinan en `/maintenance/`:**
- GET/POST `/maintenance/schedules`
- GET/PUT `/maintenance/schedules/{id}`
- GET `/maintenance/kanban`
- POST `/maintenance/kanban/{id}/move`
- GET `/maintenance/reports`
- GET `/maintenance/reports/equipment-health`
- POST `/maintenance/alerts`

---

## 8. HR (Recursos Humanos)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/rrhh.py` | `modules/hr/routes.py` | `/hr/*` | General HR |
| `api/routes/rrhh_empleados.py` | `modules/hr/routes.py` | `/hr/employees/*` | Empleados |
| `api/routes/rrhh_training.py` | `modules/hr/routes.py` | `/hr/training/*` | Capacitación |
| `api/routes/rrhh_wellbeing.py` | `modules/hr/routes.py` | `/hr/wellbeing/*` | Bienestar |
| `api/routes/rrhh_assignments.py` | `modules/hr/routes.py` | `/hr/assignments/*` | Asignaciones |
| `api/routes/rrhh_iluo.py` | `modules/hr/routes.py` | `/hr/iluo/*` | ILUO |
| `api/routes/staff_management.py` | `modules/hr/routes.py` | `/hr/staff/*` | Staff |
| `api/routes/convenio.py` | `modules/hr/routes.py` | `/hr/convenio/*` | Convenio |

**Routes que se combinan en `/hr/`:**
- GET/POST `/hr/employees`
- GET/PUT `/hr/employees/{id}`
- GET `/hr/employees/{id}/training`
- GET/POST `/hr/training`
- GET `/hr/training/{id}/progress`
- GET/POST `/hr/wellbeing`
- GET/POST `/hr/assignments`
- GET `/hr/staff/payroll`

---

## 9. FINANCE (Finanzas)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/accounting.py` | `modules/finance/routes.py` | `/finance/accounting/*` | Contabilidad |
| `api/routes/financial_module.py` | `modules/finance/routes.py` | `/finance/*` | General finanzas |
| `api/routes/financial_controller.py` | `modules/finance/routes.py` | `/finance/controller/*` | Contraloría |
| `api/routes/costing_module.py` | `modules/finance/routes.py` | `/finance/costing/*` | Costos |

**Routes que se combinan en `/finance/`:**
- GET/POST `/finance/accounting`
- GET `/finance/accounting/journals`
- POST `/finance/accounting/journal-entries`
- GET `/finance/costing`
- GET `/finance/reports`
- GET `/finance/reports/balance-sheet`

---

## 10. MASTER_DATA (Datos Maestros)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/masters.py` | `modules/master_data/routes.py` | `/master-data/*` | General |
| `api/routes/products.py` | `modules/master_data/routes.py` | `/master-data/products/*` | Productos |
| `api/routes/product_versions.py` | `modules/master_data/routes.py` | `/master-data/products/{id}/versions/*` | Versiones |
| `api/routes/component_creation.py` | `modules/master_data/routes.py` | `/master-data/components/*` | Creación componentes |
| `api/routes/master.py` | `modules/master_data/routes.py` | `/master-data/interchangeability/*` | Intercambiabilidad |
| `api/routes/normalized_components.py` | `modules/supply_chain/routes.py` | (ver supply_chain) | — |

**Routes que se combinan en `/master-data/`:**
- GET/POST `/master-data/products`
- GET/PUT `/master-data/products/{id}`
- GET `/master-data/products/{id}/versions`
- GET/POST `/master-data/components`
- GET `/master-data/machines`
- GET `/master-data/interchangeability/{component_id}`

---

## 11. COMPLIANCE (Auditoría + Cumplimiento)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/audit_portal.py` | `modules/compliance/routes.py` | `/compliance/audit-portal/*` | Portal auditoría |
| `api/routes/preaudit.py` | `modules/compliance/routes.py` | `/compliance/preaudit/*` | Pre-auditoría |
| `api/routes/compliance.py` | `modules/compliance/routes.py` | `/compliance/records/*` | Registros |
| `api/routes/gdpr.py` | `modules/compliance/routes.py` | `/compliance/gdpr/*` | GDPR |
| `api/routes/gap9_batches.py` | `modules/compliance/routes.py` | `/compliance/gap9/*` | GAP 9 |
| `api/routes/gap6_clustering.py` | `modules/compliance/routes.py` | `/compliance/gap6/*` | GAP 6 |
| `api/routes/gap7_compliance.py` | `modules/compliance/routes.py` | `/compliance/gap7/*` | GAP 7 |
| `api/routes/triple_check.py` | `modules/compliance/routes.py` | `/compliance/triple-check/*` | Triple check |
| `api/routes/sgc_records.py` | `modules/compliance/routes.py` | `/compliance/sgc/*` | SGC |
| `api/routes/legal_records.py` | `modules/compliance/routes.py` | `/compliance/legal/*` | Registros legales |
| `api/routes/governance_records.py` | `modules/compliance/routes.py` | `/compliance/governance/*` | Gobierno |

**Routes que se combinan en `/compliance/`:**
- GET `/compliance/audit-portal`
- GET `/compliance/preaudit`
- GET/POST `/compliance/records`
- GET `/compliance/gdpr/{user_id}/export`
- GET `/compliance/gap-analysis`
- POST `/compliance/triple-check`

---

## 12. ANALYTICS (Análisis + Reportes)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/analytics.py` | `modules/analytics/routes.py` | `/analytics/*` | General |
| `api/routes/reports.py` | `modules/analytics/routes.py` | `/analytics/reports/*` | Reportes |
| `api/routes/dashboards_v243.py` | `modules/analytics/routes.py` | `/analytics/dashboards/*` | Dashboards |
| `api/routes/dashboard.py` | (Legacy) | — | Legacy, integrado en v243 |
| `api/routes/dimensional_reports.py` | `modules/analytics/routes.py` | `/analytics/dimensional/*` | Reportes dimensionales |
| `api/routes/metrics_prometheus.py` | `modules/analytics/routes.py` | `/analytics/metrics/*` | Prometheus |

**Routes que se combinan en `/analytics/`:**
- GET `/analytics/dashboards`
- GET `/analytics/dashboards/{id}`
- GET `/analytics/reports`
- GET `/analytics/reports/{id}/download`
- GET `/analytics/dimensional`
- GET `/analytics/metrics`

---

## 13. AI_LMS (IA + LMS)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/ai_chat.py` | `modules/ai_lms/routes.py` | `/ai-lms/chat/*` | Chat IA |
| `api/routes/ai_vision.py` | `modules/ai_lms/routes.py` | `/ai-lms/vision/*` | Vision |
| `api/routes/concilio_v27.py` | `modules/ai_lms/routes.py` | `/ai-lms/concilio/*` | Concilio 9 expertos |
| `api/routes/ingenieria_chat.py` | `modules/ai_lms/routes.py` | `/ai-lms/ingenieria/*` | Chat ingeniería |
| `api/routes/ai_analysis.py` | `modules/ai_lms/routes.py` | `/ai-lms/analysis/*` | Análisis |
| `api/routes/ai_copilot.py` | `modules/ai_lms/routes.py` | `/ai-lms/copilot/*` | Copilot |
| `api/routes/ai_voice.py` | `modules/ai_lms/routes.py` | `/ai-lms/voice/*` | Voice I/O |
| `api/routes/ai_zero_typing.py` | `modules/ai_lms/routes.py` | `/ai-lms/zero-typing/*` | Zero typing |
| `api/routes/ai_*.py` (subset) | — | — | Otros AI routes → admin/conocimiento |

**Routes que se combinan en `/ai-lms/`:**
- POST `/ai-lms/chat`
- POST `/ai-lms/chat/{conversation_id}`
- POST `/ai-lms/vision/analyze`
- POST `/ai-lms/concilio`
- POST `/ai-lms/ingenieria/chat`
- POST `/ai-lms/voice/speak`

---

## 14. ADMIN_SYSTEM (Sistema + Admin)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/admin_database.py` | `modules/admin_system/routes.py` | `/admin/database/*` | Admin BD |
| `api/routes/health.py` | `modules/admin_system/routes.py` | `/admin/health/*` | Health |
| `api/routes/system_health_full.py` | `modules/admin_system/routes.py` | `/admin/health/full/*` | Health full |
| `api/routes/system_health_executive.py` | `modules/admin_system/routes.py` | `/admin/health/executive/*` | Health ejecutivo |
| `api/routes/backup.py` | `modules/admin_system/routes.py` | `/admin/backup/*` | Backups |
| `api/routes/cascade.py` | `modules/admin_system/routes.py` | `/admin/cascade/*` | Cascadas |
| `api/routes/maintenance_bd.py` | (ver maintenance) | — | — |

**Routes que se combinan en `/admin/`:**
- GET `/admin/health`
- GET `/admin/health/full`
- GET `/admin/health/executive`
- GET `/admin/database/status`
- POST `/admin/backup`
- GET `/admin/backup/list`
- GET `/admin/cascade`

---

## 15. KNOWLEDGE (Conocimiento + Documentación)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/rdi.py` | `modules/knowledge/routes.py` | `/knowledge/rdi/*` | RDI |
| `api/routes/documents.py` | `modules/knowledge/routes.py` | `/knowledge/documents/*` | Documentos |
| `api/routes/docvault.py` | `modules/knowledge/routes.py` | `/knowledge/vault/*` | Docvault |
| `api/routes/knowledge.py` | `modules/knowledge/routes.py` | `/knowledge/*` | General |
| `api/routes/him.py` | `modules/knowledge/routes.py` | `/knowledge/him/*` | HIM |
| `api/routes/document_chain.py` | `modules/knowledge/routes.py` | `/knowledge/documents/{id}/chain/*` | Cadena doc |

**Routes que se combinan en `/knowledge/`:**
- GET/POST `/knowledge/documents`
- GET `/knowledge/documents/{id}`
- GET `/knowledge/documents/{id}/chain`
- GET/POST `/knowledge/rdi`
- GET `/knowledge/lessons`
- GET `/knowledge/vault`

---

## 16. OPERATIONS (Operaciones + Integraciones)

| Archivo origen | Destino | Ruta API | Notas |
|---|---|---|---|
| `api/routes/iot.py` | `modules/operations/routes.py` | `/operations/iot/*` | IoT |
| `api/routes/andon_iot.py` | `modules/operations/routes.py` | `/operations/iot/andon/*` | Andon |
| `api/routes/visi_integration.py` | `modules/operations/routes.py` | `/operations/visi/*` | VISI |
| `api/routes/visi_import_v479.py` | `modules/operations/routes.py` | `/operations/visi/import/*` | Import VISI |
| `api/routes/notifications.py` | `modules/operations/routes.py` | `/operations/notifications/*` | Notificaciones |
| `api/routes/lifecycle.py` | `modules/operations/routes.py` | `/operations/lifecycle/*` | Lifecycle |
| `api/routes/external_projects.py` | `modules/operations/routes.py` | `/operations/projects/*` | Proyectos externos |
| `api/routes/nexus_queues.py` | `modules/operations/routes.py` | `/operations/queues/*` | Queues |

**Routes que se combinan en `/operations/`:**
- GET/POST `/operations/iot`
- POST `/operations/iot/sensors/{id}/data`
- GET/POST `/operations/visi`
- POST `/operations/visi/import`
- GET/POST `/operations/notifications`
- GET `/operations/lifecycle/{object_id}`
- GET/POST `/operations/projects`

---

## ARCHIVOS NO REFACTORIZADOS (Quedan donde están)

| Archivo | Ubicación | Razón |
|---|---|---|
| `api/auth.py` | Mantener en `api/` | Importado por main.py |
| `api/dependencies.py` | Mantener en `api/` | Base para re-export en common/ |
| `api/pagination.py` | Mantener en `api/` | Base para re-export en common/ |
| `api/error_handler*.py` | Mantener en `api/` | Importado por múltiples módulos |
| `api/routes/__init__.py` | Simplificar | Dejar vacío o deprecar |
| `schemas/*` | Mantener en `schemas/` | Importables desde cualquier módulo |
| `models/*` | Mantener en `models/` | ORM central |
| `services/*` | Mantener en `services/` | Servicios compartidos |
| `workers/*` | Mantener en `workers/` | Background workers |
| `middleware/*` | Mantener en `middleware/` | Middleware FastAPI |

---

## SUMMARY TABLE (Quick Reference)

```
Total de archivos routes: 197
Total de módulos: 16

Consolidados:
  - DOME_IAM: 5 files → 1 router
  - ENGINEERING: 7 files → 1 router
  - COMERCIAL: 7 files → 1 router
  - QUALITY: 6 files → 1 router
  - PRODUCTION: 5 files → 1 router
  - SUPPLY_CHAIN: 9 files → 1 router
  - MAINTENANCE: 4 files → 1 router
  - HR: 8 files → 1 router
  - FINANCE: 4 files → 1 router
  - MASTER_DATA: 6 files → 1 router
  - COMPLIANCE: 11 files → 1 router
  - ANALYTICS: 6 files → 1 router
  - AI_LMS: 8 files → 1 router
  - ADMIN_SYSTEM: 7 files → 1 router
  - KNOWLEDGE: 6 files → 1 router
  - OPERATIONS: 8 files → 1 router
  
  = 122 files consolidados

Pendiente (otros modules/features):
  - 75 files restantes (bulk, exports, crud_generic, db_explorer, i18n, sidebar, notifications, etc.)
    → Crear módulo MISC o integrar en módulos temáticos existentes
```

---

## DEPENDENCIAS ENTRE MÓDULOS

```
DOME_IAM (master)
  ├── Todos usan get_current_user
  ├── Todos usan RLS via rls_company_filter
  └── Todos validarán permisos via require_permission

ENGINEERING
  ├── → MASTER_DATA (máquinas, componentes base)
  └── → SUPPLY_CHAIN (stock componentes)

PRODUCTION
  ├── → ENGINEERING (dies, máquinas)
  ├── → QUALITY (inspecciones)
  └── → SUPPLY_CHAIN (stock)

COMERCIAL
  ├── → ENGINEERING (especificaciones)
  ├── → PRODUCTION (capacidad)
  └── → SUPPLY_CHAIN (costos)

SUPPLY_CHAIN
  ├── → MASTER_DATA (productos)
  └── → FINANCE (costos)

MAINTENANCE
  ├── → ENGINEERING (máquinas)
  └── → SUPPLY_CHAIN (repuestos)

HR
  ├── → PRODUCTION (asignaciones)
  └── → FINANCE (nómina)

AI_LMS
  ├── → ENGINEERING (análisis)
  ├── → PRODUCTION (optimización)
  └── → QUALITY (visión)

COMPLIANCE
  └── Todos (auditoría transversal)

ANALYTICS
  └── Todos (reportes transversales)
```

---

## NOTAS

1. **Archivos con "_legacy" o "_v27":** Son deprecados pero mantienen para backwards compatibility.
2. **Archivos con "_v2" o versión nueva:** Estos reemplazan versiones anteriores.
3. **Servicios compartidos:** `app/services/*` no se mueven — importables desde cualquier módulo.
4. **Schemas:** `app/schemas/*` no se mueven — importables desde cualquier módulo.
5. **Models ORM:** `app/models/*` no se mueven — importables desde cualquier módulo.

---

**Documento actualizado:** 2026-06-14  
**Estado:** Listo para ejecución  
**Validez:** Hasta Ola 4 (microservicios, si aplica)
