---
name: normas-oro-paveros
description: Dos normas de oro constitucionales del proyecto PaverOS — automatización máxima (humano no puede cometer error) + IA propone humano decide
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

**Reglas constitucionales del Director (2026-05-15):**

## Norma de oro 1 — Automatización máxima

> *"Tiene que estar todo lo más automatizado posible, con el objetivo que al humano le sea imposible cometer un error."*

**Why:** El error humano es la causa raíz de la mayoría de fallos en sistemas industriales. La BD/MES debe absorber complejidad para que el operario solo pueda ejecutar acciones válidas. Si el humano puede equivocarse en algo, el sistema está mal diseñado — no el humano.

**How to apply:**

- **Validación exhaustiva en BD**: CHECK constraints, FKs, triggers que validan lógica de negocio. Si un INSERT/UPDATE puede violar invariante de negocio, el motor debe rechazarlo, NO esperar que el frontend lo cace
- **UI por defecto correcta**: campos obligatorios marcados, opciones limitadas a las válidas (selectores, no texto libre), valores pre-poblados con el caso más común
- **Workflows guiados**: el sistema lleva al usuario por la secuencia correcta (no permitir checkout sin checkin previo, no cerrar OF sin cerrar fases, etc.) — esto es exactamente lo que V354/V357 implementaron en `phase_time_logs`
- **Imposibilitar mezclar empresas**: RLS + `company_id` no opcional + sesión obliga contexto empresa
- **Auditoría defensiva**: si algo sale mal, debe quedar rastro para reconstruir y prevenir
- **Errores explicativos**: `RAISERROR` con mensaje claro de QUÉ se ha intentado y POR QUÉ se rechaza
- **Triple Check + Pantalla Fantasma + Tiempo Corrido (V244-V246)** son materializaciones de esta norma — replicar el patrón en cada nuevo dominio

## Norma de oro 2 — IA propone, humano decide (HITL)

> *"La IA propone y humano decide."*

**Why:** Las IA locales (Ollama según memoria, ai.suggestions desde V247) son **herramientas de apoyo** al humano, no sustitutos. Decisión final = humano con responsabilidad. La IA acelera y reduce carga cognitiva, pero **nunca decide sola** sobre datos de negocio, calidad, mantenimiento, seguridad o cualquier acción con consecuencia operacional.

**How to apply:**

- **Cualquier acción de IA en BD** debe registrarse con `actor_type='AI'` + `is_authenticated=2` (o equivalente "AI sujeta a HITL") + estado `'pending_human_review'`
- **Workflow obligatorio**: AI propone → humano revisa → humano aprueba/rechaza/edita → solo entonces se aplica (V247 implementó `ai.suggestions` + `ai.suggestion_reviews` con esta semántica — REPLICAR en futuros dominios)
- **NUNCA ejecución directa IA** sobre tablas de negocio críticas (no escribir directamente en `production.production_orders`, `accounting.asiento`, `quality.vision_inspections` resultados, etc.) sin paso de revisión humana
- **Excepciones legítimas** (no requieren HITL): IA en background read-only (recomendaciones, alertas, dashboards), análisis estadístico (no escribe), búsqueda semántica
- **Audit canónico** debe poder distinguir: "¿quién originó esta decisión, IA o humano?" — campo `originated_by_actor_type` además de `applied_by_actor_type` (humano que aprobó la sugerencia IA)
- **Modelo dual**: las IA pueden tener herramientas con permisos de escritura (ej. agentes con tool runner), pero esos tools solo crean PROPUESTAS, nunca acciones finales
- **Tests obligatorios**: cualquier nuevo endpoint que invoca IA debe demostrar que la salida es una propuesta, no una acción ejecutada

## Implicación arquitectónica para audit canónico (V381)

Estas dos normas exigen que `security.audit_ledger_canonical` tenga:

1. `actor_type` con enum incluyendo `'AI'` (preparado aunque no usado al inicio)
2. `is_authenticated` con valor distintivo para AI (ej. `2 = AI proposing under HITL`)
3. Workflow link a `ai.suggestions`/`ai.suggestion_reviews` cuando `actor_type='AI'` (FK opcional `ai_suggestion_id`)
4. CHECK constraint que prohíba `actor_type='AI'` con `evaluated_permission='auto_executed'` — toda acción IA pasa por HITL

Ver también [[perfeccion-paveros-2026-05-13]] (3 principios técnicos) y [[paverbd-genesis-alcance-estrategia]] (génesis y dominios).
