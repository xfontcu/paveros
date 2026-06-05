# Brief endpoints REST — V681-V685 IATF Recambios

**Origen**: cierre 5 gaps IATF + audit `2026-06-03-iatf-recambios-V681-V685-cierre-5-gaps.md`.
**Estado**: brief técnico, Sonnets implementan post-reset Anthropic.
**Pre-requisito**: V681-V685 aplicados en BD por Director.

## 1. Resumen endpoints a implementar

12 endpoints REST agrupados en 4 routers FastAPI:

| Router | Endpoint | Método | Auth | Rate-limit |
|---|---|---|---|---|
| `spare_part_traceability.py` | `/api/v1/spare-parts/lot-trace` | POST | `requires_role(['QC', 'Logistics'])` | 60/min |
| | `/api/v1/spare-parts/lot-trace/{lot_trace_id}` | GET | `requires_role(['QC', 'Logistics', 'Director'])` | 120/min |
| | `/api/v1/spare-parts/lot-trace/spare/{spare_part_id}` | GET | idem | 60/min |
| | `/api/v1/spare-parts/lot-trace/{lot_trace_id}/return` | POST | `requires_role(['QC', 'Logistics'])` | 30/min |
| `spare_part_approvals.py` | `/api/v1/spare-parts/approvals` | POST (DRAFT) | `requires_role(['Engineering'])` | 30/min |
| | `/api/v1/spare-parts/approvals/{approval_id}/sign-engineering` | POST | `requires_role(['Engineering Lead'])` | 20/min |
| | `/api/v1/spare-parts/approvals/{approval_id}/sign-quality` | POST | `requires_role(['Quality Lead'])` | 20/min |
| | `/api/v1/spare-parts/approvals/{approval_id}/sign-compliance` | POST | `requires_role(['Compliance'])` | 20/min |
| | `/api/v1/spare-parts/approvals/pending` | GET | `requires_role(['Engineering','Quality','Compliance'])` | 60/min |
| `ppap_retention.py` | `/api/v1/ppap/retention-overrides` | POST | `requires_role(['Director'])` | 5/min |
| `run_at_rate_cards.py` | `/api/v1/run-at-rate-cards` | POST | `requires_role(['Quality','Production'])` | 30/min |
| | `/api/v1/run-at-rate-cards/{rar_id}/approve` | POST | `requires_role(['Quality Lead'])` | 20/min |

## 2. Esqueleto Pydantic models (brief)

```python
# core/backend/app/schemas/spare_part_traceability.py
class SparePartLotTraceCreate(BaseModel):
    spare_part_id: UUID
    customer_id: Optional[UUID] = None
    production_lot: str = Field(min_length=1, max_length=80)
    customer_po_number: Optional[str] = Field(default=None, max_length=80)
    quantity_shipped: int = Field(gt=0)
    ship_address_country: Optional[str] = Field(default=None, max_length=2)
    ship_carrier: Optional[str] = Field(default=None, max_length=80)
    ship_tracking_ref: Optional[str] = Field(default=None, max_length=120)

class SparePartLotTraceReturn(BaseModel):
    returned_reason: str = Field(min_length=10, max_length=400)
    rma_id: Optional[UUID] = None

# core/backend/app/schemas/spare_part_approvals.py
class SparePartApprovalCreate(BaseModel):
    spare_part_id: UUID
    approval_type: Literal['NEW', 'REVISION', 'DEACTIVATION']
    revision: str = Field(min_length=1, max_length=20)
    previous_approval_id: Optional[UUID] = None
    ppap_submission_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    die_component_id: Optional[UUID] = None
    notes: Optional[str] = None

class SparePartApprovalSign(BaseModel):
    notes: Optional[str] = None
    # signed_by se inyecta desde JWT claims (NO request)

# core/backend/app/schemas/run_at_rate_cards.py
class RunAtRateCardCreate(BaseModel):
    rar_code: str = Field(min_length=3, max_length=30)
    spare_part_id: UUID
    die_id: Optional[UUID] = None
    machine_id: Optional[UUID] = None
    cavities: int = Field(gt=0)
    cycle_time_seconds: Decimal = Field(gt=0)
    parts_per_run: int = Field(gt=0)
    target_yield_pct: Decimal = Field(default=Decimal('95.00'), ge=0, le=100)
    target_cpk: Decimal = Field(default=Decimal('1.330'), ge=0)
    target_ftr_pct: Decimal = Field(default=Decimal('90.00'), ge=0, le=100)
    ppap_submission_id: Optional[UUID] = None

class RunAtRateCardApprove(BaseModel):
    good_parts: int = Field(ge=0)
    scrap_parts: int = Field(ge=0)
    # yield_pct, cpk, ftr_pct CALCULADOS server-side desde good/scrap + cpk separado
    cpk: Decimal = Field(ge=0)
    notes: Optional[str] = None
```

## 3. Reglas de negocio críticas (server-side)

### V681 — lot traceability

- `quantity_shipped` debe ser `<= spare_part_inventory.<stock_disponible>` (verificar antes INSERT).
- `production_lot` formato validado (regex `^[A-Z]{1,3}-\d{4,8}-[A-Z0-9]{2,6}$`).
- `fifo_position` auto-asignado por IDENTITY (no exponer al cliente).
- `hash_chain` opcional, calcula SHA-256(prev_row_hash || row_data) si está habilitado el modo audit-chain.

### V682 — sign-off

- Estado `DRAFT` → `PENDING_ENG` automático al POST inicial.
- POST `sign-engineering` requiere `current_step == 'PENDING_ENG'`. Cambia a `PENDING_QC`.
- POST `sign-quality` requiere `current_step == 'PENDING_QC'`. Cambia a `PENDING_COMP`.
- POST `sign-compliance` requiere `current_step == 'PENDING_COMP'`. Cambia a `APPROVED` + setea `approval_date` + calcula `current_hash = SHA256(previous_approval_hash || row_data)`.
- Cualquier rol con `security_level >= 7` (Director) puede REJECT en cualquier paso → pone `status=REJECTED` + `rejection_reason`.

### V683 — overrides retention PPAP

- Solo `security_level >= 7` puede POST.
- `reason` obligatorio min 50 chars.
- `expires_at` recomendado (auditoría externa pregunta cuándo se eliminará).
- Cada POST inserta también fila en `dome_audit.audit_log` con `event_type = 'ppap.retention.override'`.

### V684 — run-at-rate

- POST inicial estado `DRAFT`, `run_started_at` auto-set a `NOW()`.
- POST `approve` requiere estado `RUNNING` con `run_ended_at NOT NULL`.
- Cálculo server-side: `yield_pct = good_parts / (good_parts + scrap_parts) * 100`, `ftr_pct = (good_parts - rework_parts) / total * 100`.
- Si `yield_pct >= target_yield_pct AND cpk >= target_cpk AND ftr_pct >= target_ftr_pct` → status `PASSED`. Sino `FAILED` + `rejected_reason` con detalle.

### V685 — 8D link

- Endpoint reutiliza CRUD existente `quality.problem_reports_8d`. Solo añade 2 campos opcionales al schema 8D existente.

## 4. Middleware SESSION_CONTEXT (heredado Sprint 2.A)

Todos los endpoints deben usar `Depends(set_session_context_dept_aware)` para activar RLS 4-dim por request.

## 5. Tests obligatorios (gate PR)

```python
# core/backend/tests/test_v681_lot_traceability.py
async def test_create_lot_trace_filters_by_company(client_paver, client_relem):
    # Paver crea lot trace
    resp = await client_paver.post('/api/v1/spare-parts/lot-trace', json={...})
    assert resp.status_code == 200
    lot_id = resp.json()['lot_trace_id']

    # Relem NO debe ver el lot_trace de Paver
    resp = await client_relem.get(f'/api/v1/spare-parts/lot-trace/{lot_id}')
    assert resp.status_code == 404  # RLS filter

async def test_fifo_position_monotonic_increasing():
    # 100 inserts paralelos -> fifo_position sin gaps + ascendente
    ...

# core/backend/tests/test_v682_signoff_workflow.py
async def test_signoff_3_signatures_required():
    # POST approval -> DRAFT
    # POST sign-engineering -> PENDING_QC
    # Intentar POST sign-compliance directamente -> 409 (out of order)
    ...

async def test_director_can_reject_any_state():
    # POST approval -> DRAFT
    # Director POST reject -> REJECTED OK
    ...

# core/backend/tests/test_v683_ppap_retention.py
async def test_delete_ppap_under_60_months_fails():
    # Insert ppap_submission con created_at hace 30 meses
    # DELETE -> RAISERROR V683_PPAP_RETENTION_5Y_VIOLATION
    ...

async def test_delete_ppap_with_active_override_succeeds():
    # Insert override + DELETE -> OK
    ...

# core/backend/tests/test_v684_rar.py
async def test_rar_passed_only_if_all_targets_met():
    # yield=94% (< 95) + cpk=1.4 + ftr=92 -> FAILED por yield
    ...

# core/backend/tests/test_v685_8d_link.py
async def test_8d_with_spare_part_id_filters_correctly():
    ...
```

## 6. Estimación

| Tarea | Horas |
|---|---|
| 4 routers + 12 endpoints | 6h |
| Pydantic schemas + validación | 1.5h |
| Business logic server-side | 2h |
| Tests pytest (~10 tests) | 2.5h |
| i18n keys (~30) | 0.5h |
| Documentación OpenAPI | 0.5h |
| **Total** | **13h** |

## 7. Concilio firmas

7-0: Rol 1 (BD) + Rol 3 (Cyber) + Rol 10 (Backend) + Rol 18 (GDPR) + Rol 19 (QA) + Rol 35 (Calidad) + Rol 38 (ISO 25010).

Critical gate: test pool reset SESSION_CONTEXT + tests RLS filter cross-company.

## 8. Referencias

- `audits/2026-06-03-iatf-recambios-V681-V685-cierre-5-gaps.md`
- `audits/2026-06-02-sprint-2a-middleware-session-context-dept.md`
- IATF 16949 §7.5.3, §8.3.5, §8.5.2, §8.5.5, §9.1.2, §10.2
