# Screenshots UI Recambios IATF - PENDIENTES

**Estado**: PENDIENTE implementacion frontend + endpoints REST
**Fecha de planificacion**: 2026-06-03
**Bloqueante**: pickup backend post-reset Claude

---

## Pantallas requeridas para el dossier final

### 1. Dept Calidad - Sign-off 3 firmas (V682 / Gap R9)
Workflow visual del flujo `DRAFT -> PENDING_ENG -> PENDING_QC -> PENDING_COMP -> APPROVED`:
- Lista de approvals pendientes (filtrada por department_id)
- Detalle approval con boton firma (engineering_lead / quality_lead / compliance)
- Vista hash-chain (previous_approval_id linkage)
- Bloqueo automatico DELETE (retention 5+ anios)

### 2. Dept Calidad - Run-at-Rate cards (V684 / Gap R14)
- Pantalla creacion RaR card (cycle_time, cavities, yield, cpk, ftr)
- Comparativa contra targets defaults (yield >= 95%, cpk >= 1.33, ftr >= 90%)
- Estado workflow `DRAFT -> RUNNING -> PASSED|FAILED|ABORTED`
- Gate visual auto-fabricacion masiva (sin RaR PASSED, no autorizar)

### 3. Dept Comercial - 8D dropdown spare_part_id + lot_trace_id (V685 / Gap R18)
- Formulario 8D `problem_reports_8d` con dropdowns:
  - `spare_part_id` (FK a `maintenance.spare_part_inventory`)
  - `lot_trace_id` (FK a `maintenance.spare_part_lot_traceability`, si V681 aplicada)
- Vista trazabilidad bidireccional: 8D -> spare_part -> lot -> cliente
- Workflow 8 disciplinas (D1-D8) con CA preventiva

### 4. Dept Calidad - PPAP retention overrides (V683 / Gap R13)
- Lista `quality.ppap_retention_overrides` (visible solo Director / security_level=7)
- Formulario creacion override (authorized_by + reason + expires_at)
- Alerta visual cuando intento DELETE bloqueado por trigger

### 5. Dept Logistica - Lot traceability FIFO (V681 / Gap R3)
- Listado `maintenance.spare_part_lot_traceability` ordenado por `fifo_position DESC`
- Filtros por `spare_part_id`, `customer_id`, `production_lot`
- Vista devolucion (rma_id + returned_at + returned_reason)
- Linkeo bidireccional con 8D (si aplica) y audit_ledger_id

---

## Dependencias bloqueantes

| Tarea | Estado | Tiempo estimado |
|---|---|---|
| **T46** Endpoints REST V681-V685 (~12 endpoints) | NOT_STARTED | 13h Sonnet |
| **T47** UI dept Calidad + Comercial (5 pantallas) | NOT_STARTED | 8h Sonnet |
| **T51** Login3Capas Auth (BD lista, falta backend) | IN_PROGRESS Sprint 1.A | 6h Sonnet |
| **T39** Chat dept dept-aware | IN_PROGRESS | 4h Sonnet |
| **T48** Worker iatf_compliance_audit nightly | NOT_STARTED | 6h Sonnet |

**Total**: ~37h Sonnet post-reset Claude.

---

## Plan de generacion screenshots (post-impl)

1. Sonnet implementa T46 + T47.
2. Director carga datos demo realistas (is_demo_data=1) en V681-V685 para visualizacion.
3. Sonnet abre app en navegador, navega cada pantalla, captura screenshot.
4. Screenshots se nombran:
   - `01-quality-signoff-list.png`
   - `02-quality-signoff-detail.png`
   - `03-quality-run-at-rate-create.png`
   - `04-commercial-8d-form-spare.png`
   - `05-quality-ppap-retention-overrides.png`
   - `06-logistics-lot-trace-list.png`
5. Director firma version final del dossier PDF integrando screenshots.

---

## Workaround intermedio (si auditor llega antes de T46/T47)

Mientras endpoints + UI no esten listos, el auditor puede verificar workflows directamente via SQL Server Management Studio (SSMS) con credenciales auditor read-only. Queries de ejemplo en `../01-README.md` seccion 3 paso 5.

Este workaround es **temporal** y debe sustituirse por screenshots UI antes de la auditoria oficial IATF.

---

## Contacto

Director Xavier Fontcuberta - xfontcuberta@paver.es
