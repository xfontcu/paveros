# MC-41: Budget Reconciliation

**Motor de Cálculo:** MC-41
**Tribunal:** 1 — Costes y Rentabilidad
**Versión:** V27 (2026-05-12)
**Engine code:** `BUDGET_RECONCILIATION`

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Conciliación Presupuesto vs Real |
| **Objeto SQL** | `costing.v_budget_reconciliation` (Vista) |
| **Schema** | `costing` |
| **Engine type** | `view` |
| **Refresh mode** | `realtime` |
| **IATF clause** | 7.1.5.2 |
| **Propósito** | Compara presupuesto aprobado vs gasto real consumido por proyecto/OF/troquel, devolviendo desviación absoluta, porcentual y semáforo de alerta. Permite a Controllers identificar inmediatamente proyectos en sobrecoste antes de cierre. |

---

## 2. ENTRADAS

| Fuente | Uso |
|---|---|
| `rdi.research_projects.budget_total_eur` + `actual_cost_eur` | Presupuesto vs ejecutado |
| `commercial.die_cost_breakdown.total_cost_eur` | Coste por troquel |
| `maintenance.of_component_phases.total_cost_eur` | Coste real acumulado por fase |
| `maintenance.of_component_phases.estimated_cost_eur` | Presupuesto fase |
| `rdi.project_budget` | Detalle multi-partida del presupuesto |

---

## 3. CAMPOS CALCULADOS

- `variance_eur = actual_cost_eur - budget_total_eur`
- `variance_pct = 100.0 * variance_eur / NULLIF(budget_total_eur, 0)`
- `status`:
  - `'ON_BUDGET'` si |variance_pct| < 5
  - `'WARNING'` si 5 ≤ |variance_pct| < 15
  - `'ALERT'` si |variance_pct| ≥ 15
  - `'OVERRUN'` si actual > budget

---

## 4. DEPENDENCIAS

- **Alimenta a:** dashboards `MC-37` (margen proyecto) y `MC-38` (controller summary).
- **Consume:** `MC-06` (coste total troquel), `MC-15` (coste fase).

---

## 5. INVARIANTES IMPLICADOS

- INV-021 (quantities sin negativos) — `actual_cost_eur` y `budget_total_eur` son DECIMAL >= 0 por CHECK.
- INV-037 (coste calculado en BD) — la vista lee `total_cost_eur` que es poblado por el trigger autocalc.

---

## 6. EXPERTO RESPONSABLE

**Rol 16 (Analista de Negocio KPIs)** + **Rol 21 (Analista Financiero ROI)**.

---

## 7. NOTAS

- Creado en migración `152_calculation_engines.sql` línea 324.
- Documentado en V27 (V375 detectó la ausencia y propuso esta ficha).
