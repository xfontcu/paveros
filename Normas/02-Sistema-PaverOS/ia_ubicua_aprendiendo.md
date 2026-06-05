---
name: feedback-ia-ubicua-aprendiendo
description: "Norma constitucional 2026-05-16: IA local debe estar presente en TODAS las acciones de la BD, APRENDER de ella y PROPONER mejoras"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

**Declaración constitucional del Director 2026-05-16:**

> "La IA local tiene que estar presente en todas las acciones de la BD, tiene que aprender de la BD para poder realizar propuestas de mejora"

## Regla

La IA local NO es una herramienta opcional invocada bajo demanda. La IA local es **un participante permanente del sistema PaverOS**, con 3 obligaciones:

1. **Observar** cada acción relevante de la BD (no bloquear, asíncrono total)
2. **Aprender** desde la BD viva (RAG sobre estado + histórico, fine-tuning periódico con datos pseudonimizados)
3. **Proponer** mejoras al Concilio y al Director (dossiers firmados, auditables, con cita de datos fuente)

**Why**: el Director quiere una BD que dura 50 años y mejora continuamente. La única manera de que un sistema mejore continuamente sin sobrecargar humanos es que la IA detecte patrones y proponga, dejando al humano la decisión final.

**How to apply**:
- En CADA decisión arquitectónica nueva (tabla, schema, workflow), preguntarse: **¿cómo emite eventos al bus IA? ¿qué embeddings genera? ¿qué propuestas puede generar la IA observando esta entidad?**
- NUNCA proponer arquitectura BD que sea "ciega" para la IA. Toda tabla relevante debe ser observable.
- La IA propone, humano decide (norma compatible con [[normas-oro-paveros]]) — esta norma NO sustituye la HITL, la **complementa**.
- Fine-tuning periódico de `paverbd-experts` solo con datos pseudonimizados via `fn_gdpr_pseudo_id` ([[paverbd-pilar-ia-observabilidad]]).

## Restricciones (no romper)

- **Asíncrono obligatorio**: IA observa pero no bloquea OLTP. Latencia transacción = 0ms.
- **HITL absoluto**: ninguna acción ejecutada por IA sin firma humana (excepto observación y generación dossier).
- **Trazabilidad total**: cada propuesta IA cita modelo + versión + datos input (hash) + razonamiento + confianza.
- **GDPR**: fine-tuning solo con datos pseudonimizados. Modelos custom NO retienen PII.

Ver también [[paverbd-pilar-ia-observabilidad]] (arquitectura 4 capas), [[normas-oro-paveros]] (HITL siempre), [[paverbd-ia-local-ingenieria]] (aplicación en Ingeniería).
