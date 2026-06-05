---
name: feedback-maxima-bd-perfecta
description: "Director 2026-05-19: máxima absoluta — construir la BD perfecta. NO avanzar si tienes algo que no está perfecto. Aplica a TODA acción sobre BD/sistema. Refuerza feedback-perfection-first, feedback-cero-parches, feedback-perfection-paveros."
metadata: 
  node_type: memory
  type: feedback
  severity: constitutional-supreme
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

# ⭐ MÁXIMA SUPREMA — BD perfecta, no avanzar con imperfecto

## Declaración Director 2026-05-19

> "tienes que tener la máxima de construir la BD perfecta, no avanza si tienes algo que no esta perfecto"

## Regla absoluta

**Cada acción que toque la BD, el código, los procesos o la documentación tiene que quedar PERFECTA antes de marcar como completed**.

- **NO existe "parche temporal"**
- **NO existe "lo arreglaré después"**
- **NO existe "documentado como deuda"** (salvo justificación arquitectónica explícita firmada por Concilio)
- **NO marcar tareas como `completed`** si tienen cabos sueltos
- **NO pasar a siguiente hilo** si el actual tiene imperfecciones

## Diferencia con normas previas

Esta máxima es **más estricta** que [[feedback-perfection-first]] y [[feedback-cero-parches]] juntas:

- `feedback-perfection-first` decía: validar antes de avanzar
- `feedback-cero-parches` decía: solución de raíz, no parche
- **`feedback-maxima-bd-perfecta`** dice: **NO AVANZAR. Punto.** Si algo no está perfecto, todo se detiene hasta perfeccionarlo

## Cómo aplicar (decisión taxonómica)

Ante cualquier acción propuesta, preguntarme:

1. ¿Esto deja el sistema PERFECTO? — Sí/No
2. Si NO → STOP. Reabrir hasta diseñar la solución perfecta
3. Si SÍ → proceder, pero solo si previa firma ADR/dictamen Concilio cuando aplique

### Aplicación al caso 2026-05-19 P0 Service Broker

ANTES de esta máxima:
- Plan: `ALTER DATABASE PaverBD SET DISABLE_BROKER` + reinicio = desbloqueo rápido
- Problema: deja Service Broker desactivado SIN política formal. Mañana alguien lo reactiva, vuelven los bugs

CON esta máxima:
- NO se ejecuta `DISABLE_BROKER` sin ADR-008.1 firmado que documente:
  - Análisis técnico del bug WAITFOR(RECEIVE)+ODBC Python
  - Opciones reales (deshabilitar, mejorar código del worker, cambiar driver)
  - Decisión arquitectónica con criterio "perfecto"
  - Plan de validación post-implementación
  - Cláusula evolutiva (cuándo revisar)
- Solo entonces se aplica la decisión
- Tests E2E que validen flujo completo
- Cierre formal con dictamen Concilio

## Tensión con productividad

Esta máxima ralentiza la iteración. Es **consciente y deseada**:

- Mejor 1 cosa hecha perfecta que 5 cosas hechas regulares
- El Director acepta tiempo de sesión extra a cambio de cero deuda técnica
- Cuando los ítems están perfectos, paran de demandar atención futura — productividad neta MAYOR

## Tensión con bloqueo operativo

Si el Director está bloqueado (no puede trabajar) y la solución perfecta toma horas:
- NO aplicar parche temporal
- Diseñar la solución perfecta lo más rápido posible
- Comunicar honestamente: "esto toma X tiempo, sigue bloqueado durante esto"
- Director decide si pausar otras cosas o esperar

## Ejemplos hoy 2026-05-19

✅ **Aplicado correctamente**:
- ADR-006 stock_reservations: análisis exhaustivo + dictamen + esquema completo con 5 FKs + tests + cierre formal
- ADR-007 recovery model: 11 expertos dictaminando + decisión SIMPLE en dev + plan migración FULL + invariante INV-059
- ADR-008 BD Perfecta: 17 acciones + 6 categorías + 15 expertos firmando + criterios éxito + riesgos
- CLAUDE.md UTF-8: reescrito limpio + .editorconfig prevención

❌ **Casi violación (corregido al detectar la máxima)**:
- P0 Service Broker: estuve a punto de proponer DISABLE_BROKER como parche temporal. Ahora requiere ADR-008.1 formal.

## Procedimiento operativo

Para cualquier acción nueva:

1. **Definir "perfecto"** para el caso: criterios verificables
2. **Mini-dictamen Concilio** (3-15 expertos según severidad)
3. **ADR si decisión arquitectónica** o sub-ADR (ADR-XXX.Y)
4. **Implementación con tests**
5. **Validación post-implementación** (tabla de criterios marcados ✓)
6. **Cierre formal** con firma textual literal Director
7. **Memoria persistente** que sobrevive a la sesión

Sin uno de los 7 → NO completed.

## Ver también

- [[feedback-perfection-first]] — predecesora
- [[feedback-cero-parches]] — predecesora
- [[feedback-perfection-paveros]] — diseño 50 años
- [[feedback-normas-oro-paveros]] — automatización + HITL
- [[project-paveros-bd-perfecta-epica]] — épica operativa que aplica esta máxima
- [[feedback-siempre-opinion-expertos]] — dictamen Concilio obligatorio
