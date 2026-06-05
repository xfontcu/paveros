---
name: feedback-frontend-lazy-chunks-manualchunks
description: "Frontend manualChunks NO tocar node_modules - solo /src/. Cualquier split fino de vendor (vendor-react, vendor-charts) revienta con race conditions de carga. Director 2026-06-01 PERMANENTE tras 2 incidentes en produccion."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# Frontend manualChunks - NO tocar node_modules (Director 2026-06-01 PERMANENTE)

**Regla**: `vite.config.ts.build.rollupOptions.output.manualChunks` solo debe dividir codigo `/src/` propio (layouts, contexts, hooks, api barrel). **NUNCA** dividir `node_modules` manualmente con `vendor-react`, `vendor-charts`, `vendor-icons`, `vendor-misc`, etc.

**Why** (Director 2026-06-01): tras 2 incidentes en produccion el mismo dia con el frontend caido:

1. **Incidente 1** (12:09): `vendor-misc-r-DyDxQxWX.js` intenta usar `useLayoutEffect` antes que `vendor-react` cargue. Causa: agrupar node_modules por primera letra con `vendor-misc-${letra}` rompia el orden de carga porque libs como `react-toastify`, `react-helmet-async` (letra `r`) dependen de React pero acaban en chunk separado.

2. **Incidente 2** (12:21): tras corregir el split de vendor-misc, `vendor-charts-amEixXBV.js` (recharts) revienta con `Cannot read properties of undefined (reading 'forwardRef')`. Misma raiz: recharts importa React, vendor-charts esta en chunk distinto a vendor-react, race condition de carga.

**Conclusion del Director**: cualquier intento de splitear `node_modules` manualmente requiere mapear TODAS las dependencias React-aware (recharts, lucide-react, @tanstack/react-query, react-i18next, antd entero, rc-*, @rc-component, @floating-ui, use-sync-external-store, scheduler, react-is, ...) al mismo chunk que `react` + `react-dom` + `react-router`. **No es escalable**: cada lib nueva que se anada al package.json puede romper produccion.

Vite/Rollup tiene un dependency graph analyzer que respeta el orden de carga automaticamente. Forzarlo manualmente genera deuda permanente.

**How to apply**:

1. **vite.config.ts** debe contener SOLO reglas para `/src/` (NUNCA para node_modules):
   ```ts
   manualChunks: (id) => {
     // i18n JSONs (~1MB) → app-i18n (evita que inflen app-layout)
     if (id.includes('/src/locales/') || id.includes('/src/i18n')) return 'app-i18n';
     // api.ts barrel (200+ endpoints, ~84KB) → app-data (post-login)
     if (id.includes('/src/services/api.ts') || id.includes('/src/services/api.js')) return 'app-data';
     // MainLayout → app-layout (post-login)
     if (id.includes('/src/layouts/')) return 'app-layout';
     return undefined; // node_modules: Vite decide
   }
   ```

2. **NO crear** reglas tipo `if (id.includes('node_modules/recharts')) return 'vendor-charts'`. NO crear `vendor-react`, `vendor-misc`, `vendor-icons`, `vendor-charts`, etc.

3. **PROHIBIDO** sub-dividir por primera letra (`vendor-misc-${primera_letra}`). Es la forma mas obvia de romper produccion.

4. **api.ts SIEMPRE dividido en tres capas** (2026-06-01 PERMANENTE):
   - `api/core.ts`: cliente axios base + interceptores + helpers `extractItems`/`getErrorMessage`. Pre-login. Va al chunk automatico de Vite.
   - `api/auth.ts`: endpoints auth (me/login/devLogin/logout). Pre-login. Va al chunk automatico de Vite.
   - `api.ts` (barrel): 200+ endpoints, lazy, chunk `app-data`. Ninguna pagina de login lo importa.
   - AuthContext, MainLayout y hooks del layout DEBEN importar de `api/core.ts` o `api/auth.ts`, NO del barrel.

5. **i18n JSONs** (locales/) deben estar en `app-i18n`, no en `app-layout`. Sin esta regla, los ~1MB de traducciones inflan el chunk app-layout porque MainLayout → i18n.ts → locales/*.json.

6. **Componentes header lazy**: NotificationBell, ThemeToggle, DeviceProfileSelector, NexusAiWidgetsBar deben ser lazy en MainLayout (wrapping con Suspense fallback={null}).

7. **Resultado esperado** tras aplicar todas las reglas:
   - app-layout: ~350 KB (antes 1133 KB) - reduccion 69%
   - app-data: ~87 KB
   - app-i18n: ~1097 KB (siempre fue este tamano, estaba oculto en app-layout)
   - entry index: ~80 KB

8. Si el chunk vendor automatico de Vite es >1MB y preocupa el TTI, la solucion correcta es:
   - **dynamic import()** para rutas pesadas (lazy routing).
   - Esa estrategia ya esta en App.tsx (rutas como SparePartsDashboard, DieDetail, etc. son lazy).

9. **MainLayout lazy**: la unica optimizacion segura del vendor inicial es lazy-loadear MainLayout (Login no necesita vendor completo). Esa optimizacion ya esta en App.tsx.

**Verificacion obligatoria post-edit**:
```powershell
cd F:\PaverOS\frontend
npx tsc --noEmit                           # 0 errores
npm run build                              # OK + sin errores
# Smoke test desde browser real (no curl): Ctrl+Shift+R
# Verificar consola sin "Cannot read properties of undefined"
```

**Histórico bugs cerrados** (2026-06-01 mismo dia):
- vendor-misc-r-DyDxQxWX.js useLayoutEffect undefined
- vendor-charts-amEixXBV.js forwardRef undefined

**Norma derivada**: si futuro Sonnet propone optimizar bundle splitting tocando node_modules, RECHAZAR + apuntar a esta memoria. La optimizacion bundle size se hace via lazy routing dynamic import(), no via manualChunks.

Ver también:
- [[feedback-cero-parches]] - solucion de raiz tras 2 race conditions
- [[feedback-arquitectura-serve-produccion-nginx-nssm]] - Nginx sirve dist/ estatico
- App.tsx - rutas lazy ya implementadas (mantener)
