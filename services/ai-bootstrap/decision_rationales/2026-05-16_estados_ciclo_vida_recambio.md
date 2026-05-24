---
type: decision_rationale
category: recambios
subcategory: ciclo_vida
date: 2026-05-16
director: Xavier Fontcuberta
director_response: "si"
question: "¿Los 8 estados MC-17 cubren toda la realidad operativa de un recambio en Páver?"
decision: APROBADO_HEREDAR
related: [[../knowledge_base/recambios/01_modelo_conceptual]], [[../knowledge_base/recambios/05_patrones_heredables]]
---

# Decisión: Heredar los 8 estados ciclo de vida MC-17 en PaverOS

## Pregunta planteada

> "Estos 8 estados [fabricado/recibido, instalado, retirado, afilado/rectificado, sustituido, inspeccionado, reparado, desechado] cubren toda la realidad operativa de un recambio en Páver? (sí o no)"

## Respuesta Director

> **"si"**

## Decisión vinculante

PaverOS hereda los **8 estados ciclo vida MC-17** sin modificaciones ni adiciones:

1. `manufactured` (fabricado interno) / recibido externo
2. `installed` (instalado en troquel)
3. `removed` (retirado del troquel)
4. `regrind` (afilado / rectificado en banco)
5. `replaced` (sustituido por otro)
6. `inspected` (inspeccionado calidad/dimensional)
7. `repaired` (reparación profunda)
8. `scrapped` (desecho final)

## Implicación PaverOS

- Tabla `lifecycle_log` hereda diseño MC-17 (immutable + append-only + hash chain SHA-256)
- Vista canónica `engineering.v_component_lifecycle` se mantiene
- Triggers INSTEAD OF UPDATE/DELETE se mantienen
- NO se añaden estados como `quality_hold`, `lent_between_companies`, `reserved`, etc.
- Estos casos especiales se modelarán con OTROS atributos (no como event_type del lifecycle)

## Lecciones

- Director confirma que los expertos del Concilio 45 (Feb 2026) acertaron con la taxonomía
- MC-17 es PATRÓN ESTABLE → reutilizable como TEMPLATE para otros dominios (máquinas, herramientas, utillajes control)

Ver también [[../knowledge_base/recambios/05_patrones_heredables]] (patrón #2).
