# PaverOS — Frontend

Aplicación React 18 + TypeScript 5.5 que sirve la interfaz de usuario para operarios, supervisores, auditores y administradores. Es el principal vehículo de **dual check funcional** definido en los principios operativos de PaverOS.

## Stack

- React 18
- TypeScript 5.5
- Vite (build + dev server)
- React Query v5 (cache y mutaciones)
- Tailwind CSS (estilos)
- Playwright (tests E2E)
- 180+ páginas organizadas por dominio

## Qué entra aquí

- `src/pages/` — pantallas completas por dominio (operario, supervisor, controller, auditor, director, admin)
- `src/components/` — componentes reutilizables (cards, tablas, formularios, charts)
- `src/hooks/` — custom hooks (data fetching, RLS context, autenticación)
- `src/services/api.ts` — cliente único contra el backend FastAPI
- `tests/e2e/` — Playwright para validar flujos end-to-end (golden path + edge cases)

## Qué NO entra aquí

- Lógica de negocio → debe vivir en backend, no duplicarse en cliente
- Acceso directo a BD → solo via API
- Configuración de despliegue → `infrastructure/`

## Principios

1. **Cero llamadas a BD desde el navegador.** Toda data viene del backend FastAPI.
2. **Dual check obligatorio.** Cada cambio funcional se prueba aquí (UI) + se verifica via SSMS contra la BD. Sin las dos vías, no se considera completado.
3. **Cero estado de negocio en cliente.** El cliente solo mantiene estado de UI (filtros, pestañas activas). El estado de negocio vive en BD y se cachea con React Query.
4. **Diseño industrial.** UI optimizada para tablets de planta + monitores de oficina. Tipografía generosa, contraste alto, áreas de toque grandes en flujos de fichaje.

## Cómo arrancar en desarrollo

```powershell
# Desde F:/PaverOS/frontend/
npm install        # primera vez
npm run dev        # arranca Vite en http://localhost:5173
```

Apunta automáticamente al backend en `http://127.0.0.1:9999` según `vite.config.ts` proxy.

## Tests E2E

```powershell
npx playwright test               # todos los tests
npx playwright test fichaje       # un dominio
npx playwright test --ui          # UI interactiva
```

Cada feature crítica del Concilio (fichaje corrido, triple check, ILUO, andon, dispute) debe tener al menos un test E2E que valide el golden path **navegando** la UI y verificando contra BD via SSMS.
