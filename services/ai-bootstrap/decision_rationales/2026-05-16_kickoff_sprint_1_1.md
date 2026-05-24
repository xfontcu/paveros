---
type: decision_rationale
category: paveros_implementation
subcategory: kickoff_sprint_1_1
date: 2026-05-16
director_response: "vamos a empezar a construir PaverOs"
question_context: "¿Lanzo a Sonnet a generar el SQL de Sprint 1.1?"
decision: KICKOFF_SPRINT_1_1_SONNET_GENERA_SQL
related: [[2026-05-16_empezar_construccion_paveros_ya.md]]
---

# Kickoff Sprint 1.1 — Sonnet genera SQL master schemas

## Pregunta
"¿Lanzo a Sonnet a generar el SQL completo de Sprint 1.1 (los 4 archivos: UP, DOWN, SEED, SMOKE) para que veas exactamente qué se crea, antes de firmar el ADR-004?"

## Respuesta Director
**"vamos a empezar a construir PaverOs"**

## Interpretación

Director da luz verde para arrancar implementación SQL. Sonnet genera archivos `.sql` (NO ejecuta en BD).

## Restricciones aplicadas

### Lo que Sonnet SÍ hace
- Genera 4 archivos SQL en `F:/PaverBD/production/database/migrations/`:
  - `V###_paveros_recambios_fase1_1_master_schemas.sql` (UP)
  - `V###_paveros_recambios_fase1_1_master_schemas_DOWN.sql` (rollback)
  - `V###_paveros_recambios_fase1_1_master_schemas_SEED.sql` (datos iniciales)
  - `V###_paveros_recambios_fase1_1_master_schemas_SMOKE.sql` (tests post-deploy)
- Patrón aditivo (norma ADR-002)
- Idempotente (`IF NOT EXISTS`)
- Castellano en mensajes RAISERROR
- Audit hook a `nexus.change_log` (ADR-003 lección)
- Coherente con 21 decisiones Director 2026-05-16

### Lo que Sonnet NO hace
- ❌ NO ejecuta SQL en BD
- ❌ NO modifica tablas existentes PaverBD
- ❌ NO modifica backend Python
- ❌ NO modifica frontend
- ❌ NO toca `F:/PaverBD/backups`, `Docker/`, `.env*`
- ❌ NO lee datos sensibles BD

## Próximo paso humano
1. Sonnet termina → reporte
2. Yo (Opus) reviso SQL generado
3. Te muestro archivos
4. Pregunta SÍ/NO: "¿Ejecuto migration V### en PROD?"
5. Si firmas → ejecuto sqlcmd contra BD
6. Verificación 8 SSMS + 4 Frontend checks

Ver también [[2026-05-16_empezar_construccion_paveros_ya.md]] (kickoff PaverOS).
