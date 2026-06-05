---
name: feedback-10-opciones-perfeccion
description: "Regla constitucional — para cada decisión proponer 10 opciones y elegir la que garantice 100% perfección BD. Si no la garantiza, generar 10 opciones diferentes hasta encontrarla"
metadata:
  node_type: memory
  type: feedback
  originSessionId: f5780807-ccce-49d3-b713-196ecc10b206
---

# Regla constitucional — 10 opciones / 100% perfección

Director Xavier Fontcuberta — 2026-05-27.

## Regla

Para **cada decisión** (técnica, arquitectónica, de ejecución, refactor, migración, scope, orden, herramienta):

1. **Generar 10 opciones DIFERENTES** (no variantes triviales de la misma idea — opciones realmente distintas en enfoque, scope o filosofía).
2. **Evaluar cada una** contra el criterio **"¿garantiza 100% perfección BD?"**.
3. **Elegir la opción que garantice 100%** perfección.
4. Si **NINGUNA** de las 10 garantiza 100%: **generar otras 10 opciones diferentes** y repetir hasta encontrar una.
5. Si tras múltiples rondas no aparece ninguna opción 100% perfecta, **escalar al Director** explicando por qué cada ronda falla.

## Why

- **100% perfección, no 95%**: cualquier solución que deje grieta (parche temporal, "lo arreglo después", deuda implícita) viola Doctrina Director.
- **Generar 10 obliga divergencia**: la primera opción que viene a la cabeza casi nunca es la mejor. 10 opciones distintas fuerzan explorar enfoques radicalmente diferentes (no solo variantes de 1 idea).
- **Compatible con [[feedback-maxima-bd-perfecta]] + [[feedback-cero-parches]] + [[feedback-perfection-first]]**: refuerza esos 3 a la vez con un mecanismo operativo claro.
- **Anti-prisa estructural**: 10 opciones por decisión obliga a pensar antes de actuar, evita "ejecutar la primera idea" cuando hay tiempo de hacerlo bien.

## How to apply

**Aplicar en TODAS las decisiones**:
- Pequeñas (qué index drop, qué col cambiar, qué archivo refactorizar)
- Medianas (qué SP modificar, qué migración aplicar, qué orden de ejecución)
- Grandes (qué arquitectura adoptar, qué ADR firmar, qué feature priorizar)

**Forma de presentación**:
- Cuando la decisión es trivial (ej: nombre de un archivo) puede ser compacta: lista de 10 con 1 línea c/u + razón elección.
- Cuando es no-trivial: tabla con columnas Opción / Enfoque / Riesgo / 100%-perfección / ¿Elegida?
- Si la elegida sale tras varias rondas, mencionar cuántas rondas hicieron falta + por qué las anteriores fallaban.

**Pre-flight obligatorio**:
- Antes de aplicar la opción elegida: verificar contra SSMS (consulta `sys.*`) que la asunción del análisis es real.
- Después de aplicar: post-flight verifica que el resultado coincide con la opción elegida.

## Criterios de "100% perfección BD"

Una opción garantiza 100% perfección si:
1. **Sin parche temporal** — la solución es de raíz, no workaround.
2. **Sin deuda implícita** — no deja "lo arreglo después" o "lo verá Director más tarde".
3. **Sin riesgo de regresión** — la verificación pre+post-flight la confirma idempotente.
4. **Coherente con doctrinas memorizadas** — [[feedback-cero-parches]], [[feedback-maxima-bd-perfecta]], [[feedback-zero-typing-constitutional]], [[feedback-explorar-corpus-existente]], [[feedback-protocolo-barrido-obligatorio]], etc.
5. **Verificable contra SSMS** — `sqlcmd` puede confirmar pre+post.
6. **Reversible o atómica** — rollback claro si falla algún paso.
7. **Documentada** — el porqué queda registrado en migración/memoria/audit.
8. **Sin acumular preguntas abiertas** — [[feedback-no-acumular-preguntas-abiertas]].
9. **Director-friendly** — si requiere autorización Director, se pregunta SÍ/NO claro, no expositivo.
10. **Mejora la BD**, no la deja igual ni peor.

## Excepciones

- **Decisión trivial sin riesgo** (ej: import sort, formato comentario): basta con elegir conscientemente sin las 10 opciones formales.
- **Urgencia operativa** (Director necesita servicio arrancado AHORA): aplicar la opción más segura conocida + retroactivamente generar las 10 y revisar si hay alternativa mejor para próxima ejecución.

Ver [[feedback-maxima-bd-perfecta]] · [[feedback-cero-parches]] · [[feedback-perfection-first]] · [[feedback-check-mitocondrial-obligatorio]]
