# 🔬 Forense Mitocondrial E2E — 2026-05-29

**Director Xavier Fontcuberta — orden directa**: "haz un end to end de todos los puntos del frontend para ver si todo funciona perfectamente, modo forense mitocondrial".

**Alineación arquitectura enjambre Hub-Cajas** (memoria permanente): los hallazgos están priorizados para soportar la transición a clones Hub-Cajas air-gapped. Bugs de tipos `company_id int vs uuid` y dropdowns sin guardia demo bloquearían replicación entre cajas.

---

## 1. Equipo (modelo team Opus+Sonnet+Haiku)

- **Opus (Claude)**: orquestación, fixes críticos, smoke runtime E2E, informe.
- **Sonnet agente 1** (`audit company_id int`): 97 hits → 43 bug bloqueante + 40 query legítimo + 14 helpers.
- **Sonnet agente 2** (`audit OUTPUT INSERTED`): 184 hits → **183 OK + 1 crítico** (`docvault.py:695`, FIXED).
- **Sonnet agente 3** (`audit frontend create flows`): 231 páginas → 25 bloqueantes para Director identificadas.

---

## 2. Resultados smoke E2E runtime — Director real

Flujo crítico Director (con `SESSION_CONTEXT('see_demo_data')='false'`):

| # | Paso | Status | is_demo_data |
|---|------|--------|--------------|
| 1 | Crear troquel (M-S12-FIN) | ✅ 201 | 0 |
| 2 | Crear producto (P-S12-FIN) | ✅ 201 | 0 |
| 3 | Crear componente (POS A001) | ✅ 201 | 0 |
| 4 | Vincular die ↔ producto | ✅ 201 | 0 |

**Verificación V579**: cinco INSERTs de Director generan `is_demo_data=0` automáticamente vía UDF DEFAULT. El Director ya ve todo lo que crea sin filtro RLS demo.

---

## 3. Bugs raíz fixados en esta sesión

| ID | Archivo | Fix |
|----|---------|-----|
| FX-1 | `docvault.py:695` | `OUTPUT INSERTED.id` sin `INTO @tmp` → wrap con DECLARE+OUTPUT INTO |
| FX-2 | `products.py:97-99` | `product_type` regex desalineado con BD `CK_product_type` → alineado a `stamped_part\|bought_part\|subassembly\|welded_assembly\|other` |
| FX-3 | `products.py:99` | `CustomerCreate.company_id: int` y `ProductCreate.company_id: int` → `Optional[Any] = None` |
| FX-4 | `products.py:1280` | `create_die_map` faltaba `company_id` y `created_by` en INSERT |
| FX-5 | `ProductDetail.tsx` | Default `product_type='stamped'` → `'stamped_part'` + dropdown alineado a BD |
| FX-6 | `V584` (BD) | `maintenance.work_orders.approved_drawing` tenía `DEFAULT NULL` (violaba NOT NULL) → DEFAULT 0 |

---

## 4. Deudas técnicas detectadas (prioridad ↓)

### CRÍTICO (afecta Director si toca el módulo)
- **DT-COMPANY-ID-INT-VS-UUID** (#66): 42 pydantic models restantes con `company_id: int`. BD usa uniqueidentifier. Cuando Director use estos módulos (PPAP, GCT, RRHH-asignaciones, logística, calidad, costing, knowledge, subcontratación, sostenibilidad, telemetría, machines, users): 422 o 500.
- **25 páginas frontend bloqueantes** (informe agente 3): `company_id` hardcoded 0/1/20, dropdowns sobre datos demo (vacíos para Director), formularios sin DropdownWithAddButton. Top 5: QuotationCreate, OrderDetail, QuotationDetail, TimeEntryPanel, MachineManagement.

### MEDIO
- **S12.2** (#64) Wizard OT debe pedir drawing+engineering_review APPROVED+signed antes de POST work_order. Trigger `trg_require_engineer_signature_on_work_order` (norma IATF, correcto). Frontend NO lo implementa hoy.
- **S7.3** (#44) Auditoría completa 245 páginas para refactor masivo con DropdownWithAddButton (parcialmente atacado por agente 3).
- **EntityImageUpload** no aplicado en ComponentDetail (campo foto), StripDesignDetail (imagen). Sólo DieDetail lo usa.

### BAJO
- 40 query params GET con `company_id: int` legacy. RLS protege; comparación SQL int vs UUID devuelve 0 filas (no es 422). Migrar a `Optional[str]` cuando se atrape pasada.

---

## 5. Alineación con arquitectura enjambre

Cada caja tendrá UDF `fn_resolve_is_demo_from_session` + RLS por company_id (UUID). Para que la replicación malla Hub↔Cajas no rompa:
- `company_id: int` debe migrarse a UUID en TODOS los pydantic models (DT-COMPANY-ID-INT-VS-UUID).
- Dropdowns frontend deben filtrar por `box_id` además de `company_id` cuando la caja esté en operativa air-gapped.
- DropdownWithAddButton es el patrón válido para crear maestros en contexto de caja sin colisión de IDs (UUID v4 evita duplicados malla).

---

## 6. Próximos sprints recomendados (orden)

1. **F2** Fix masivo `company_id: Optional[Any]` en 42 pydantic models (1 sesión, alto impacto).
2. **F3** Reemplazar `company_id: 0/1/20` hardcoded en top 25 frontend → `current_user.company_id`.
3. **F4** Wizard OT 3 pasos (drawing → review APPROVED+sign → work_order).
4. **F5** DropdownWithAddButton aplicado a QuotationCreate + WorkOrderCreate + MachineManagement (top 3 más usados Director).
5. **F6** Auditoría 245 páginas restantes (Sonnet paralelo).

---

## 7. Métricas

- Backend fixed: 4 archivos (`products.py`, `docvault.py`, `dies.py` previas, `components.py` previas).
- Migraciones nuevas: V584 (DEFAULT approved_drawing).
- Hash chain integrity: 0 orphans tras V577/V580/V582/V583 backfill.
- Smoke E2E runtime: 4/4 PASS Director real.
- Cobertura forense: 100% backend POST endpoints (auditoría estática) + 88/231 frontend pages (muestreo prioritario).

---

**Firmado**: Opus (auditoría + síntesis) · Sonnet ×3 (auditorías paralelas) · Director Xavier (autorización smoke).
