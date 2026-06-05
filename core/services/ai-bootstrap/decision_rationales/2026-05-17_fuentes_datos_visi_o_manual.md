---
type: decision_rationale
category: paveros_strategic
subcategory: fuentes_datos
date: 2026-05-17
director_response: "los componentes entran desde VISI o entradas manuales"
question: "¿Añado sección 'Fuentes de datos PaverOS' al ADR-004?"
decision: SECCION_FUENTES_DATOS_MINIMA_2_CANALES
related: [[../../memory/feedback_zero_typing_constitutional]]
related_questions: P26 (cerrada)
---

# Sección fuentes datos añadida al ADR-004 — 2 canales únicos

## Regla canónica vinculante

**Los componentes de troqueles entran SOLO por 2 canales en PaverOS**:

1. **Canal A — VISI (automático)**: parser Cortex_Bridge + BOM CSV import → `source='visi_import'`
2. **Canal B — Manual (ingeniero)**: UI dropdowns Zero-Typing → `source='manual_entry'` + biometría obligatoria

Cualquier otro mecanismo de creación de componentes está PROHIBIDO.

## Implementación BD PaverOS

```sql
ALTER TABLE engineering.die_components ADD
    source NVARCHAR(20) NOT NULL CHECK IN ('visi_import', 'manual_entry'),
    entered_by_user_id UNIQUEIDENTIFIER NULL FK → master.users,
    entered_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME();

-- Constraint: si manual, biometría obligatoria
ALTER TABLE engineering.die_components ADD CONSTRAINT chk_manual_requires_user
CHECK (source != 'manual_entry' OR entered_by_user_id IS NOT NULL);
```

## Por qué solo 2 canales

- **Zero-Typing constitucional** ([[feedback-zero-typing-constitutional]]): operario no escribe, solo selecciona. VISI automatiza ingesta. Manual = ingeniero con dropdowns.
- **Trazabilidad IATF**: cada componente con `source` + `entered_by_user_id` = quién creó qué y cómo.
- **Sin canales fantasmas**: nadie puede insertar componentes "a saco" via script o consola SQL directa (trigger bloquea si `source` NULL).

## Aplicado al ADR-004

Sección "Fuentes de datos PaverOS" añadida al ADR formal entre "Plan implementación" y "Consecuencias".

Ver también [[../../memory/feedback_zero_typing_constitutional]], [[../knowledge_base/recambios/00_inventario_paverbd_actual]].
