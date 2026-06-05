---
name: feedback-no-proponer-f12-devtools
description: "Director 2026-06-01 PERMANENTE - no proponer F12/DevTools como solucion a problemas. Buscar alternativas operativas (incognito, configuracion del browser, cambio de URL, etc)."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# No proponer F12 / DevTools como solucion (Director 2026-06-01 PERMANENTE)

**Regla**: cuando Claude necesite sugerir al Director una accion para resolver un problema (cache invalidation, debugging, inspeccion red, etc.), **NO** mencionar "F12", "abre DevTools", "pestaña Network", "Disable cache".

**Why** (Director 2026-06-01): tras dos incidentes de cache de chunks viejos (vendor-misc-r y vendor-charts), Claude propuso "F12 → Network → Disable cache → Recarga" como solucion. El Director respondio "Quiero que anules la opcion de F12".

Interpretacion: el Director no usa DevTools como flujo operativo. Las soluciones que se le pasen al Director deben ser:
- Una sola accion clara (ej: "pulsa Ctrl+Shift+R", "abre pestaña incognito").
- O un cambio del lado servidor que evite el problema sin que el Director toque el browser.

**How to apply**:

1. **Cache buster del browser**: si hay riesgo de cache vieja, las opciones validas son:
   - `Ctrl + Shift + R` (hard refresh estandar en Chrome/Edge/Firefox).
   - `Ctrl + Shift + Delete` para borrar cache del sitio (no del navegador entero).
   - **Pestaña incognito** (`Ctrl + Shift + N`).
   - **Cambio de URL con query string** (ej. `?v=2`) que invalida cache HTTP.

2. **Mejor aun: arreglar de raiz**. Sirve `index.html` con `Cache-Control: no-store` en Nginx para que NUNCA se cachee. Los assets con hash en el nombre (index-XXX.js) si pueden tener cache largo (son inmutables). Asi nunca hay desincronizacion entre index viejo y chunks viejos.

3. **No sugerir DevTools** para ninguna otra tarea operativa:
   - Inspeccionar Network: usar curl desde el lado servidor (lo hace Claude por el Director).
   - Inspeccionar errores consola: el frontend ya captura "ERROR: Uncaught TypeError..." y los muestra en una banner UI (visible). Pedir al Director que pegue ese banner.
   - Inspeccionar storage local: Claude verifica desde BD.

4. **Si una solucion realmente solo es posible via DevTools** (caso muy raro): preguntar al Director SI/NO si lo prefiere antes de proponerlo. NO asumir.

**Excepcion**: si el Director EXPRESAMENTE pide instrucciones DevTools, dárselas. Esta regla aplica solo a sugerencias proactivas de Claude.

Ver también:
- [[feedback-preguntas-si-no]] - preguntas SI/NO al Director, no expositivas
- [[feedback-arquitectura-serve-produccion-nginx-nssm]] - servir index.html con Cache-Control adecuado
