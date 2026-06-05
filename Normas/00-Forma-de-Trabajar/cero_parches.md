---
name: feedback-cero-parches
description: "Director 2026-05-19: cuando se detecta un problema, solucionarlo de RAÍZ. Cero parches. Perfección al 100%. Aplica durante toda la sesión, no solo en hilos específicos."
metadata: 
  node_type: memory
  type: feedback
  severity: constitutional
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

# Cero parches — solución de raíz siempre

## Declaración Director 2026-05-19

> "si #3 y soluciona todos los problemas tenemos que seguir con todo al 100% perfecto, con cero parches"

## Regla absoluta

Cuando detecto un problema durante un hilo, **no aplicar parche superficial**. Identificar causa raíz, arreglar la causa, validar el fix.

## Why

Combinada con [[feedback-perfection-first]] y [[feedback-perfection-paveros]] (50 años): un parche hoy es deuda mañana. La doctrina "cero parches" busca que cuando una sesión cierre un hilo, ese hilo quede **terminado** sin tickets pendientes.

Ejemplo del 2026-05-19: el bug `start-backend.ps1` con em dash que rompía PowerShell 5.1. Parche = quitar solo el em dash que rompía. Raíz = quitar todos los caracteres especiales (em dash, tildes, ñ) del script para que sea compatible con cualquier PowerShell sin BOM.

## How to apply

1. **Cuando aparezca un problema secundario** durante un hilo (ejemplo: bug nuevo descubierto mientras arreglas otro):
   - **NO documentar como deuda y avanzar** — eso es parche encubierto
   - **SÍ arreglarlo en el mismo flujo** si está dentro del scope razonable del hilo
   - **SÍ abrir hilo nuevo explícito** si excede el scope, pero NO continuar al siguiente hilo planificado hasta cerrar el nuevo

2. **Validar que el fix es de raíz**:
   - ¿Por qué pasó? → causa raíz identificada
   - ¿Cómo evitar que vuelva a pasar? → fix preventivo aplicado
   - ¿Hay otras manifestaciones del mismo problema? → buscar y arreglar todas

3. **Cero workarounds documentados como "deuda aceptada" sin razón fuerte**. Si lo aceptas como deuda, debe haber justificación arquitectónica explícita, no "no me da tiempo".

## Tensión con otras normas

- [[feedback-no-acumular-preguntas-abiertas]]: una pregunta abierta = nada más se hace
- [[feedback-perfection-first]]: validar y dejar perfecto antes de avanzar

Las tres convergen: cierra completo y perfecto cada hilo antes del siguiente. Las preguntas y los parches son síntomas del mismo antipatrón (avanzar sin cerrar).

## Ejemplos en sesión 2026-05-19

- **Bug start-backend.ps1 em dash**: raíz = reescribir sin caracteres especiales (no solo quitar el em dash)
- **Backend leak CLOSE_WAIT descubierto durante #2**: NO documenté como deuda y avancé — reinicié el backend en el flujo del mismo hilo
- **Mojibake CLAUDE.md (#3)**: NO arreglar solo los visibles — reescribir archivo entero con encoding UTF-8 consistente

Ver también [[feedback-perfection-first]], [[feedback-perfection-paveros]], [[feedback-no-acumular-preguntas-abiertas]], [[feedback-normas-oro-paveros]].
