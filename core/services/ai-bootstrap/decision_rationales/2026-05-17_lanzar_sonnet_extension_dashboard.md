---
type: decision_rationale
category: paveros_frontend
subcategory: sprint_frontend_1_kickoff
date: 2026-05-17
director_response: "sí lanza Sonnet"
question: "¿Lanzo Sonnet a implementar extensión dashboard (~1300 líneas, mocks JSON locales)?"
decision: KICKOFF_SONNET_EXTENSION_DASHBOARD
related: [[2026-05-17_sprint_frontend_1_dashboard_4_categorias]]
---

# Kickoff Sonnet: extensión SparePartsDashboard

## Decisión vinculante
Sonnet implementa extensión SparePartsDashboard.tsx + componentes nuevos con mocks JSON. NO toca código existente. NO ejecuta nada en navegador (solo crea archivos).

## Brief enviado a Sonnet
- Stack: React 18 + TS 5.5 + TanStack Query + Tailwind + Ant Design + Lucide + i18next
- Patrón: wrapping (CategoryTabsRoot envuelve dashboard actual)
- 4 categorías: RECAMBIO/CONSUMIBLE/HERRAMIENTA/UTILLAJE_CONTROL
- KPIs específicos por categoría
- Bandeja IA Proposals con Aprobar/Rechazar/Diferir
- Tab préstamos cross-empresa (Páver/Relem/Fontime)
- Estética coherente: bg-gray-950, text-white, dark theme

## NO hacer
- NO modificar SparePartsDashboard.tsx existente (solo añadir wrapping mínimo)
- NO ejecutar npm run dev
- NO modificar otras páginas
- NO endpoints reales (solo mocks)

Ver también [[2026-05-17_sprint_frontend_1_dashboard_4_categorias]] (diseño detallado).
