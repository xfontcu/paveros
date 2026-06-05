---
name: Modelo de trabajo en equipo Opus/Sonnet/Haiku
description: El usuario prefiere que reparta tareas grandes entre los tres modelos según su especialidad
type: feedback
originSessionId: 95101fd5-71b3-4a4a-a565-194a22832567
---
Para tareas no triviales, repartir trabajo entre los tres modelos en lugar de hacerlo todo Opus:

- **Opus (yo)**: diseño, decisiones arquitectónicas, síntesis final, reparto de tareas
- **Sonnet**: implementación, refactors, escritura de código de volumen medio, análisis técnico de un dominio
- **Haiku**: tareas rápidas y acotadas — inventario, conteos, búsquedas estructurales, verificaciones de patrones

**Why:** El usuario lo pidió explícitamente al inicio del primer trabajo conjunto sobre PaverBD. Validó el reparto sin pushback durante la exploración y la auditoría — confirmación, no solo orden inicial.

**How to apply:** Al recibir tareas grandes (análisis profundo de código, refactors masivos, exploración multi-dominio), planificar primero qué subtarea va a qué modelo y lanzar varios `Agent` en paralelo en una sola tool call. Para tareas triviales o cortas, no hace falta delegar.
