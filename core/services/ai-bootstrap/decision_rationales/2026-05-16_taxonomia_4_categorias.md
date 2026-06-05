---
type: decision_rationale
category: recambios
subcategory: taxonomia
date: 2026-05-16
director_response: "si"
question: "¿PaverOS debe distinguir formalmente RECAMBIO de CONSUMIBLE de HERRAMIENTA de UTILLAJE DE CONTROL en BD?"
decision: APROBADO_4_CATEGORIAS_FORMALES
related: [[../knowledge_base/recambios/01_modelo_conceptual]], [[../knowledge_base/recambios/06_decisiones_pendientes]]
---

# Decisión: PaverOS clasifica formalmente en 4 categorías

## Pregunta
"¿PaverOS debe distinguir formalmente RECAMBIO de CONSUMIBLE de HERRAMIENTA de UTILLAJE DE CONTROL en BD?"

## Respuesta Director
**"si"**

## Decisión vinculante
PaverOS tendrá las **4 categorías formales** en BD:

| Categoría | Ejemplos | Característica clave |
|---|---|---|
| **RECAMBIO** | Punzón M6, sufridera 1.2379, columna guía Ø40, resorte de gas | Pieza del troquel, sustituible, puede afilarse/rectificarse |
| **CONSUMIBLE** | Aceite, juntas, tornillería estándar M8, lubricantes | Se gasta cada uso, no se rectifica, no tiene revisiones |
| **HERRAMIENTA** | Brocas CNC, llaves dinamométricas, pulidoras | Para mecanizar/montar, NO parte del troquel |
| **UTILLAJE DE CONTROL** | Jig medición pieza, fixture CMM, gauge go/no-go, cámara visual | Para medir piezas estampadas, requiere MSA + calibración periódica |

## Implicación PaverOS
- Tabla `master.item_categories` con 4 entradas canónicas (4 UNIQUEIDENTIFIER fijos)
- Tabla `master.items` (renombre de `spare_part_inventory`) con FK obligatorio `category_id`
- Triggers o constraints garantizan que la categoría correcta tiene los campos correctos:
  - RECAMBIO: requiere `die_id` (componente de un troquel)
  - CONSUMIBLE: requiere `consumption_unit` (ml, kg, ud)
  - HERRAMIENTA: requiere `tool_type` (CNC, manual, etc.)
  - UTILLAJE DE CONTROL: requiere `msa_status` + `next_calibration_due`

## Decisión derivada PENDIENTE
- ¿Las 4 categorías comparten el mismo ciclo vida MC-17 de 8 estados? Próxima pregunta SÍ/NO.

Ver también [[../knowledge_base/recambios/01_modelo_conceptual]] (modelo conceptual).
