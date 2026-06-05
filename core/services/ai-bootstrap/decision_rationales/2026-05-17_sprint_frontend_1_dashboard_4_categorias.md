---
type: decision_rationale
category: paveros_frontend
subcategory: sprint_frontend_1
date: 2026-05-17
director_response: "si"
question: "¿Sprint frontend 1 = EXTENDER SparePartsDashboard.tsx existente para 4 categorías + KPIs + alertas + bandeja IA proposals?"
decision: SPRINT_FRONTEND_1_EXTIENDE_DASHBOARD
related: [[2026-05-16_taxonomia_4_categorias]], [[2026-05-16_ia_sugiere_intercambiabilidad]]
---

# Sprint frontend 1 — EXTENDER SparePartsDashboard con 4 categorías

## Pregunta
"¿Sprint frontend 1 = EXTENDER SparePartsDashboard.tsx existente para que muestre las 4 categorías formales con sus KPIs específicos + alertas + bandeja IA proposals?"

## Respuesta Director
**"si"**

## Decisión vinculante

Sprint frontend 1 NO crea pantalla nueva. **EXTIENDE `SparePartsDashboard.tsx` existente**.

### Cambios funcionales
1. **Tabs/Filtros por categoría** (4 categorías ADR-004 decisión 2):
   - RECAMBIO
   - CONSUMIBLE
   - HERRAMIENTA
   - UTILLAJE_CONTROL

2. **KPIs específicos por categoría**:
   - RECAMBIO: total instancias / en uso / quality_hold / scrapped últimos 30 días / vida útil restante promedio
   - CONSUMIBLE: lotes activos / próximos caducar / consumo mensual / sub-tipos DIRECTO vs INDIRECTO
   - HERRAMIENTA: stock total / afilados pendientes / desechadas mes / coste afilado promedio
   - UTILLAJE_CONTROL: total operativos / próximos calibración / EOP automáticos detectados

3. **Bandeja IA Proposals** (decisión 19 + esquema ai.action_proposals):
   - Lista propuestas IA pendientes aprobación (por categoría)
   - Tipos: wear_alert / reorder_recommendation / scrap_recommendation / min_max_adjustment / interchange_candidate
   - Actions per row: [Aprobar] [Rechazar] [Diferir] + evidencia detallada

4. **Alertas globales** (mantener StockAlerts existentes + añadir):
   - Quality_Hold pendientes liberación
   - Préstamos cross-empresa overdue
   - Calibraciones utillajes próximas a vencer
   - Consumibles caducados

## Implementación técnica

### Stack heredado (sin cambios)
- React 18 + TS 5.5 + Vite
- TanStack Query para data fetching
- Tailwind + Ant Design + Lucide
- i18next es-ES

### Componentes UI base reutilizados
- `Button`, `Tabs` (Ant Design), `Badge`, `Card`, `Table`, `Modal`, `Dropdown`

### APIs a invocar (mayoría existen, algunas pendientes backend)
- ✅ `/spare-parts/dashboard` (existente, extender response)
- ✅ `/stock/alerts` (existente)
- 🆕 `/ai/action-proposals?status=pending&category=:cat` (depende schema ai existente + endpoint pendiente)
- 🆕 `/items/categories/:cat/kpis` (depende Sprint 1.1 SQL backend + endpoint pendiente)

### Estrategia mientras backend pendiente
- Mocks JSON locales para 4 categorías + IA proposals
- Reemplazar mocks por endpoints reales tras desbloquear Sprint 1.1 SQL + Sprint backend endpoints

## Estructura archivos propuesta

```
frontend/src/
  pages/
    SparePartsDashboard.tsx (extender existente — NO crear nuevo)
  components/
    dashboard/
      CategoryTabs.tsx (nuevo — tabs 4 categorías)
      CategoryKPIs.tsx (nuevo — KPIs por categoría)
      AIProposalsInbox.tsx (nuevo — bandeja IA con actions)
      AlertsBanner.tsx (extender existente)
  api/
    aiProposals/
      aiProposalsApi.ts (nuevo — endpoints ai.action_proposals)
    items/
      categoriesApi.ts (nuevo — KPIs por categoría)
  hooks/
    useAIProposals.ts (nuevo)
    useCategoryKPIs.ts (nuevo)
  mocks/
    spareDashboardMocks.ts (temporal hasta backend listo)
```

## Plan implementación (3 fases)

### Fase A — Skeleton + tabs (Sonnet, ~200 líneas)
- Añadir tabs categorías a SparePartsDashboard
- Layout responsive mobile-first
- Mocks data temporal

### Fase B — KPIs por categoría (Sonnet, ~300 líneas)
- 4 componentes KPI específicos
- Iconos Lucide por categoría
- Animaciones números (count-up)

### Fase C — Bandeja IA Proposals (Sonnet, ~400 líneas)
- Lista propuestas con paginación
- Modal evidencia detallada
- Workflow Aprobar/Rechazar/Diferir
- Toast notificación tras acción

## Verificación post-implementación

1. **Dev server arrancando** (`npm run dev` desde `frontend/`)
2. **Compilación TypeScript** sin errores
3. **Página carga** en navegador
4. **Tabs funcionan** (cambio categoría sin recargar)
5. **KPIs renderizan** con datos mock
6. **Bandeja IA** muestra mock proposals + actions ejecutan callbacks
7. **Responsive** funciona en tablet (768px+)
8. **i18n es-ES** correcto en todos los textos

## Dependencias

- **NO depende de Sprint 1.1 SQL** (mientras está bloqueado por classifier)
- **Cuando SQL desbloquee** → reemplazar mocks por endpoints reales

## Cumplimiento normas

- ✅ NO crea desde cero (extiende existente — evita 6ª reincidencia)
- ✅ Zero-Typing (todos los controles son dropdowns/buttons/selects)
- ✅ Mobile-first (tablets planta)
- ✅ Castellano i18n
- ✅ HITL (IA propuestas requieren acción humana)
- ✅ Trazabilidad (cada acción registra en backend cuando esté listo)

Ver también [[2026-05-16_taxonomia_4_categorias]], [[2026-05-16_ia_sugiere_intercambiabilidad]], [[../knowledge_base/recambios/]].
