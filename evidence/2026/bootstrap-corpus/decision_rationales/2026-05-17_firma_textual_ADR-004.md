---
type: decision_rationale
category: paveros_strategic
subcategory: firma_textual_adr_004
date: 2026-05-17
director_response: "Firmo ADR-004 fundacional PaverOS Recambios, con la posibilidad de realizar mejoras en el futuro"
question: "Firma textual literal ADR-004"
decision: ADR_004_ACCEPTED_FIRMADO + CLAUSULA_EVOLUTIVA
related: [[2026-05-16_empezar_construccion_paveros_ya]], [[2026-05-17_D_E_priorizar_admin_sobre_operativo]]
related_questions: P24 (cerrada con esta firma)
---

# Firma textual ADR-004 — ACEPTADO

## Pregunta
"Firma textual literal del ADR-004 fundacional PaverOS Recambios"

## Respuesta Director (LITERAL)
**"Firmo ADR-004 fundacional PaverOS Recambios, con la posibilidad de realizar mejoras en el futuro"**

## Acciones inmediatas

1. ADR-004 cambiado de `proposed` → `accepted` — FIRMADO 2026-05-17
2. Cláusula evolutiva añadida al header del ADR (mejoras vía ADRs derivados o supersede)
3. Firma textual literal citada en el ADR (auditabilidad IATF)

## Interpretación cláusula evolutiva

El matiz "con la posibilidad de realizar mejoras en el futuro" significa:

### Lo que SÍ se permite
- Crear ADRs derivados (ADR-004.1, ADR-004.2) que extienden o refinan
- Crear ADRs supersede (ADR-XXX `supersede ADR-004`) si una decisión completa cambia
- Ajustar invariantes INV-PAVEROS-001 a 006 vía ADR formal

### Lo que NO se altera retroactivamente
- Sprints en curso bajo este ADR (1.1 a 1.8) no se retrabajan por cambios futuros
- Decisiones firmadas siguen vinculantes hasta supersede formal

### Cumplimiento normas

- [[feedback-perfection-first]]: cláusula evolutiva NO es excusa para empezar imperfecto
- [[feedback-paveros-vs-paverbd-constitutional]]: PaverOS vive 50 años, normal que evolucione
- [[normas-oro-paveros]]: HITL siempre — futuras mejoras también pasarán por Director

## Implicación operativa

- **Tarea #37** (Firma ADR-004 + ejecución V001): parte firma ✅ HECHA. Parte ejecución V001 sigue pendiente (bloqueada classifier — P30 pendiente).
- **Sprints 1.2-1.8** (tareas #38-#44): desbloqueados conceptualmente. Pueden empezar diseño aunque ejecución espere desbloqueo classifier.
- **Backend SQL puede arrancar formalmente cuando se desbloquee P30.**

Ver también [[2026-05-16_empezar_construccion_paveros_ya]], [[2026-05-17_D_E_priorizar_admin_sobre_operativo]], [[../../../docs/ADR/ADR-004-paveros-recambios-fundacional.md]].
