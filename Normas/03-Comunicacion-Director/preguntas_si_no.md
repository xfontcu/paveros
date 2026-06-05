---
name: feedback-preguntas-si-no
description: "Director 2026-05-16: las preguntas deben ser SÍ/NO simples, no expositivas con múltiples sub-preguntas"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

**Declaración del Director 2026-05-16:**

> "o si o no"
> "no posible"

(Tras pregunta de Opus con taxonomía + cobertura 8 estados + sub-listas — imposible responder con "sí o no")

## Regla

**Cada pregunta al Director debe ser SÍ/NO simple.** Nada de:
- Múltiples sub-preguntas A/B en una sola
- Listas con "corrige/añade/elimina"
- Preguntas abiertas tipo "cómo distingues X de Y de Z"
- Frases que requieren respuesta expositiva del Director

**Why**: el Director responde rápido y operativamente. Preguntas complejas → no las responde → flujo se atasca. Preguntas SÍ/NO → respuesta inmediata → progreso continuo.

## How to apply

### Antes de preguntar al Director, autocheck:
1. ¿Mi pregunta tiene UN solo verbo principal? Si tiene más → fragmentar
2. ¿Se puede responder con "sí" o "no" sin matices? Si no → reformular
3. ¿Doy contexto MÍNIMO suficiente para que entienda? Si no → añadir bullet
4. ¿Estoy proponiendo opciones A/B/C/D? Si sí → reformular como "¿X? (sí o no)"

### Patrón correcto

```
[Contexto mínimo: 1-3 bullets]

**¿X? (sí o no)**
```

### Anti-patrón

```
**A. ¿Cómo distingues X de Y de Z?**
- Sub-pregunta 1
- Sub-pregunta 2
- Posibles ejemplos
- Corrige/añade/elimina

**B. ¿Y qué tal Q?**
- Más sub-preguntas
```

### Excepciones permitidas

- **AskUserQuestion tool** con opciones discretas (eso es UI ≠ texto)
- Preguntas donde el Director explícitamente pide "explícame" o "qué opinas"

### Iteración natural

Si necesito 5 datos del Director:
- ❌ MAL: una pregunta con 5 sub-preguntas
- ✅ BIEN: 5 preguntas SÍ/NO seguidas, una por turno

El Director marca el ritmo, no Opus.

## Integración

Compatible con [[feedback-perfection-first]] (perfección antes de avanzar): cada pregunta SÍ/NO se cierra antes de la siguiente.

Compatible con [[feedback-siempre-opinion-expertos]]: mini-dictamen Concilio se puede incluir como contexto ANTES de la pregunta SÍ/NO, no después.

Ver también [[normas-oro-paveros]] y [[feedback-perfection-first]].
