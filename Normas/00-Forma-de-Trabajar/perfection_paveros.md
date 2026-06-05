---
name: perfeccion-paveros-2026-05-13
description: "Tres principios operativos para PaverOS - SSMS puro, dual check BD+Frontend, 47 expertos firman"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: a5126596-d1a7-4d19-9813-3491a61a0547
---

**Regla:** Para el proyecto PaverOS (rebranded de PaverBD), aplicar siempre tres principios operativos sin excepción:

1. **SSMS puro para toda operación BD.** Cero ORM en operaciones administrativas. Toda verificación, migración o auditoría se hace por `sqlcmd` o SSMS GUI. El backend FastAPI usa pyodbc para servir endpoints pero eso es runtime, no operación administrativa.

2. **Dual check obligatorio.** Cada cambio se valida por dos vías independientes: (a) consulta SSMS contra catálogo del sistema o datos reales, (b) flujo funcional contra Frontend (navegación manual o Playwright). Si solo una de las dos pasa, el cambio NO está completado.

3. **Conformidad de los 47 expertos.** Cada ADR y cada decisión arquitectónica lleva firma explícita de los 47 (45 canónicos del Concilio + BD especialista + SecOps añadidos en fase de validación). Si uno discrepa con razón, el artefacto se reabre y se itera; no se cierra hasta unanimidad.

**Why:** El 2026-05-13 el usuario pidió "BD perfecta en todos los sentidos", "cero parches", "100% perfección", "no tenemos prisa", "47 expertos conformes con todo", "todo por SSMS puro", "comprobaciones contra SSMS y funcionalidad perfecta del Frontend". Estos tres principios consolidan la regla de oro para todo el ciclo del proyecto: nada se da por terminado sin doble validación y firma del Concilio.

**How to apply:** Antes de cerrar cualquier tarea técnica (migración, refactor, ADR, mover archivo, etc.) ejecutar mentalmente checklist:
- ¿He verificado via SSMS si afecta BD? Si no aplica, skip; si aplica y no lo hice → no completado.
- ¿He verificado el flujo correspondiente en el Frontend? Si no aplica, skip; si aplica y no lo hice → no completado.
- ¿Tengo firma/conformidad de los 47 expertos relevantes para esta decisión? Si no → consultar antes de cerrar.

Ver también [[paveros-sesion-2026-05-13]] (sesión activa de rebrand PaverBD → PaverOS).
