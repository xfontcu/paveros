# MC-43: Predictive Reorder (Reaprovisionamiento Predictivo)

**Motor de Cálculo:** MC-43
**Tribunal:** 3 — Troqueles y Mantenimiento
**Versión:** V27 (2026-05-12)
**Engine code:** `PREDICTIVE_REORDER`

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Reaprovisionamiento Predictivo de Recambios |
| **Objeto SQL** | `maintenance.sp_predictive_reorder` (Stored Procedure) |
| **Schema** | `maintenance` |
| **Engine type** | `stored_procedure` |
| **Refresh mode** | `scheduled` (default: diario 04:00 UTC) |
| **IATF clause** | 7.1.3.1 |
| **Propósito** | Genera órdenes de compra (`procurement.purchase_orders`) automáticamente para recambios cuya vida útil prevista por `NONLINEAR_WEAR` (MC-42) caerá por debajo del stock de seguridad en los próximos N días. Anticipa la rotura sin esperar al límite manual. |

---

## 2. ENTRADAS

| Fuente | Uso |
|---|---|
| `engineering.v_nonlinear_wear_prediction` (MC-42) | Predicción de vida útil restante |
| `maintenance.spare_part_inventory.current_quantity` | Stock actual |
| `maintenance.spare_part_inventory.minimum_safe_length_mm` | Umbral mínimo de seguridad |
| `procurement.suppliers.lead_time_days` | Tiempo de aprovisionamiento del proveedor preferido |
| `engineering.die_components.sharpen_limit_strokes` | Cuándo llega al límite de afilado |

---

## 3. ALGORITMO (resumen)

1. Para cada componente con `life_remaining_strokes < (lead_time_days * strokes_per_day_avg)`:
   - Calcular `days_until_eol`.
   - Si `current_quantity < minimum_safe + reorder_buffer`: generar `purchase_order_draft`.
2. Insertar en `procurement.purchase_order_drafts` con `status='auto_proposed'`.
3. Notificar al rol responsable (`Rol 25 Diseñador Troqueles`) vía `nexus.global_priority_queue`.
4. NO crear PO definitiva — siempre requiere validación humana (HITL).

---

## 4. SALIDAS

- `procurement.purchase_order_drafts` (filas nuevas con status `auto_proposed`).
- `dome_core.engine_execution_log` (registro de ejecución).
- `nexus.global_priority_queue` (eventos para humano).

---

## 5. DEPENDENCIAS

- **Consume:** `MC-42` (NONLINEAR_WEAR), `MC-04` (tarifa horaria para cálculo de impacto financiero).
- **Alimenta a:** workflow `procurement.sp_review_draft_po` (HITL).

---

## 6. INVARIANTES IMPLICADOS

- INV-004 (Recambios críticos disponibles) — este motor enforce proactivamente la disponibilidad.
- INV-AUDIT-TRIG — toda inserción en draft genera audit ledger.

---

## 7. EXPERTO RESPONSABLE

**Rol 9 (Analista Logística)** + **Rol 25 (Diseñador Troqueles)** + **Rol 27 (Mantenimiento Troqueles)**.

---

## 8. NOTAS

- Verificado existente en log de validación `maintenance` (`sp_predictive_reorder EXISTS`).
- Documentado en V27 (V375 detectó la ausencia de ficha MC).
- HITL obligatorio: el SP propone PO pero nunca la confirma — la validación humana es requisito del Concilio (Rol 9).
