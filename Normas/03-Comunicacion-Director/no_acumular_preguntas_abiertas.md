---
name: feedback-no-acumular-preguntas-abiertas
description: "Director 2026-05-16: una pregunta abierta al Director bloquea cualquier otro tema hasta respuesta. No acumular cosas sin cerrar"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

**Declaración del Director 2026-05-16:**

> "cuando me haces una pregunta no tiene que permitir que empecemos otra cosa sin responder, si no vamos dejando cosas sin cerrar y no puede ser"

## Regla

**Una pregunta abierta al Director = NADA MÁS se hace hasta cerrarla.**

- Una sola pregunta SÍ/NO activa por turno (norma [[feedback-preguntas-si-no]])
- Hasta que el Director responde, no abrir otros temas
- No proponer "te pregunto X mientras hago Y por mi cuenta"
- Cerrar una decisión antes de plantear la siguiente

**Why**: si acumulamos preguntas, dejamos cosas sin cerrar → BD/PaverOS queda con decisiones ambiguas → no llegamos a perfección.

## How to apply

### Ciclo correcto

```
1. Opus hace pregunta SÍ/NO (única)
2. Opus ESPERA respuesta Director (no abre otros frentes)
3. Director responde
4. Opus persiste decisión + cierra
5. Opus hace siguiente pregunta SÍ/NO
6. Repetir
```

### Anti-patrón

```
1. Opus hace pregunta SÍ/NO
2. Opus simultáneamente abre 3 archivos, lanza 2 agentes, persiste 5 docs
3. Director llega con respuesta + nuevo tema
4. Opus mezcla todo → caos → preguntas sin cerrar
```

### Excepciones permitidas

- **Persistir la propia pregunta** en bootstrap antes de hacerla (rápido)
- **Mientras espero**: lecturas pequeñas/verificaciones SIN abrir nuevo tema
- **NUNCA**: lanzar otras preguntas adicionales al Director

### Coherencia con normas existentes

- [[feedback-perfection-first]]: perfección antes de avanzar (misma idea)
- [[feedback-preguntas-si-no]]: una pregunta SÍ/NO por vez
- [[normas-oro-paveros]]: HITL = humano decide, no IA acumula decisiones

Ver también [[feedback-perfection-first]], [[feedback-preguntas-si-no]].
