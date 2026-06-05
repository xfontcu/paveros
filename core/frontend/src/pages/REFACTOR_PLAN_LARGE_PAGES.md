# Refactor plan — páginas >1000 líneas

> Estado: documento. Aplicar uno por uno con tests E2E que NO deben romperse.

| Página | Líneas | Plan |
|---|---:|---|
| WorkOrderDetail.tsx | 1644 | Split: `WorkOrderHeader`, `WorkOrderTabs`, `WorkOrderTaskList`, `WorkOrderTimeline`, `WorkOrderEvidences` |
| RrhhOperatorProfile.tsx | 1468 | Split: `OperatorBasicInfo`, `OperatorAssignments`, `OperatorILUOMatrix`, `OperatorPerformance`, `OperatorTrainingHistory` |
| BdMaintenanceDashboard.tsx | 1377 | Split: `BDHealthSection`, `BDIndexFragmentation`, `BDBackupStatus`, `BDInvariantsPanel` |
| GmaoDashboard.tsx | 1275 | Split: `GmaoKPIs`, `GmaoActiveTickets`, `GmaoScheduledMaintenance`, `GmaoSpareAlerts`, `GmaoHeatmap` |
| KioskProductionPanel.tsx | 1115 | Split: `KioskCheckin`, `KioskActiveOMS`, `KioskTripleCheck`, `KioskHeartbeat`, `KioskCheckout` |

## Patrón de extracción seguro

```tsx
// pages/WorkOrderDetail.tsx (1644 líneas)
//   ↓ Extract `WorkOrderHeader` (líneas 50-150)
// components/work-order/WorkOrderHeader.tsx
import { WorkOrder } from '@/types'
export function WorkOrderHeader({ order, onEdit }: Props) { ... }

// pages/WorkOrderDetail.tsx queda:
import { WorkOrderHeader } from '@/components/work-order/WorkOrderHeader'
...
<WorkOrderHeader order={data} onEdit={openEditModal} />
```

## Reglas
1. **Una extracción por commit.** Permite revert quirúrgico.
2. **Tests E2E Playwright deben seguir pasando** tras cada extracción.
3. **No crear props excesivamente acopladas**. Si extraer un componente requiere pasar >7 props, repensar el split.
4. **Hooks compartidos a `/hooks/` no a `useState` local en cada hijo.** Ej: `useWorkOrderData(id)` → React Query.
5. **CSS Tailwind utility-first** — no agregar styled-components.

## Cuándo aplicar
- En sprint dedicado de "developer experience", NO mezclado con features.
- Tras estabilizar tests E2E al 100% verde — la red de seguridad importa.
- Cada PR de extracción <300 líneas neto cambiado.
