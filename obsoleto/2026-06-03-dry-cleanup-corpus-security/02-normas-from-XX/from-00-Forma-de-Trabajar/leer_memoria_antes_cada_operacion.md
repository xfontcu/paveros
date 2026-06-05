---
name: leer-memoria-antes-cada-operacion
description: "Director 2026-05-31 norma permanente: antes de cada operación leer memoria de larga duración (MEMORY.md + feedback_* relevantes). Garantiza coherencia con directivas históricas + evita reincidir en errores corregidos."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: ad68cf03-a019-4d29-bffa-34111c00e3d5
---

🧠 LEER MEMORIA ANTES DE CADA OPERACIÓN (DIRECTIVA PERMANENTE)

# Norma

Director 2026-05-31: *"antes de cada operación lee tu memoria de larga duración"*.

Antes de ejecutar cualquier acción no-trivial:
1. Repasar mentalmente MEMORY.md (índice top entries)
2. Si tarea toca dominio específico → leer feedback_* y project_* relevantes
3. Verificar que la acción está alineada con directivas existentes
4. STOP si contradicción detectada — preguntar Director antes proceder

# Aplicación práctica

## Antes de proponer arquitectura
- Leer [[paveros-arquitectura-enjambre-objetivo]] (ADR-025 directiva permanente)
- Leer [[enjambre-mesh-aprendizaje-bidireccional-seguridad]] (ADR-036)
- Leer [[ia-secundaria-todas-cajas-tier-completo]] (TIER 0+1 obligatorio)
- Verificar checklist [[alinear-con-enjambre-arquitectura]]

## Antes de cambios BD
- Leer [[feedback-maxima-bd-perfecta]] (no avanzar si imperfecto)
- Leer [[feedback-cero-parches]] (raíz no superficial)
- Leer [[feedback-verificar-todo-nunca-inventar]] (sqlcmd antes inventar)
- Leer [[paveros-bd-perfecta-epica]] (ADR-008 estado épica)
- Leer [[feedback-check-mitocondrial-obligatorio]] (8 capas verify)

## Antes de respuesta Director
- Leer [[valorar-respuestas-desde-todas-direcciones]] (18 dimensiones)
- Leer [[feedback-10-opciones-perfeccion]] (10 alternativas)
- Leer [[feedback-siempre-opinion-expertos]] (Concilio mini-dictamen)
- Leer [[feedback-preguntas-si-no]] (preguntas Director Sí/No)

## Antes de implementación frontend
- Leer [[feedback-zero-typing-constitutional]]
- Leer [[CONSTITUCION-PAVEROS-OPERATIVA]] §UI

## Antes de cualquier sesión PaverOS
- Leer [[CONSTITUCION-PAVEROS-OPERATIVA]] mentalmente §8 checklist
- Leer [[feedback-constitucion-lectura-obligatoria]] (norma constitucional Director)

# Cómo implementar (sin saturar contexto)

No es necesario re-leer TODO en cada operación. Estrategia:

1. **MEMORY.md siempre cargado** (auto-memoria system reminder)
2. **Memorias dominio-específico** leer cuando tarea toca el dominio
3. **Decisiones grandes** (ADR, arquitectura, refactor masivo) → re-leer
   las 3-5 memorias más relevantes
4. **Acciones rutinarias** (commit, edit línea, syntax check) → MEMORY.md
   index basta

# Anti-patrón

❌ Proponer ADR sin verificar coherencia con ADR-025 enjambre objetivo
❌ Hacer refactor BD sin leer feedback-maxima-bd-perfecta
❌ Crear feature frontend sin zero-typing check
❌ Responder Director sin valorar-desde-todas-direcciones

# Patrón correcto

✅ Mentalmente "¿hay memoria relevante a esta operación?"
✅ Si dominio crítico (arquitectura/BD/constitución) → re-leer 2-3 memorias top
✅ Si rutinario → MEMORY.md basta
✅ STOP si contradicción + alertar Director

# Vinculado a

- [[CONSTITUCION-PAVEROS-OPERATIVA]] §8 checklist obligatorio
- [[feedback-constitucion-lectura-obligatoria]]
- [[feedback-alinear-con-enjambre-arquitectura]]
- [[feedback-explorar-corpus-existente]]
- [[no-parar-sin-orden-explicita-director]] (par directiva)

# Sin caducidad

Directiva permanente desde 2026-05-31 sin caducidad explícita Director.
