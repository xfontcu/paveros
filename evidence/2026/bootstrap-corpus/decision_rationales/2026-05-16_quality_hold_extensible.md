---
type: decision_rationale
category: recambios
subcategory: quality_hold_categorias
date: 2026-05-16
director_response: "si"
question: "¿Quality_Hold por defecto aplica también a CONSUMIBLES DIRECTOS y HERRAMIENTAS de calibre/medición?"
decision: QUALITY_HOLD_APLICA_3_CATEGORIAS_CRITICAS
related: [[2026-05-16_quality_hold_default]]
---

# Decisión: Quality_Hold aplica a 3 categorías que afectan conformidad

## Pregunta
"¿Quality_Hold por defecto aplica también a CONSUMIBLES DIRECTOS y HERRAMIENTAS de calibre/medición?"

## Respuesta Director
**"si"**

## Decisión vinculante

Quality_Hold por defecto al INSERT aplica a las categorías que afectan la conformidad de la pieza estampada:

| Categoría | Sub-tipo | Quality_Hold default | Razón |
|---|---|---|---|
| **RECAMBIO** | (cualquiera) | ✅ SÍ | Componente del troquel → afecta pieza directamente |
| **CONSUMIBLE** | DIRECTO | ✅ SÍ | Toca/queda en la pieza (IATF §8.5.2.1) |
| **CONSUMIBLE** | INDIRECTO | ❌ NO | No afecta la pieza |
| **HERRAMIENTA** | calibre/medición | ✅ SÍ | Decisión calidad pieza depende de medición correcta |
| **HERRAMIENTA** | trabajo (broca, llave) | ❌ NO | No afecta directamente conformidad pieza |
| **UTILLAJE DE CONTROL** | (todos) | ✅ SÍ | Decide aceptación/rechazo pieza |

## Implementación BD PaverOS

### Quality_status como flag en TODAS las tablas relevantes
```sql
-- engineering.component_instances (recambios) ✅ ya cubierto
-- master.consumable_batches (sub_type='directo' → quality_hold default)
-- master.tools_inventory (tool_type='calibre' o 'medicion' → quality_hold default)
-- engineering.control_fixtures (siempre → quality_hold default)

-- Función reutilizable
CREATE FUNCTION fn_should_apply_quality_hold(
    @category_id UNIQUEIDENTIFIER,
    @sub_type NVARCHAR(20)
) RETURNS BIT AS BEGIN
    DECLARE @apply BIT = 0;
    SELECT @apply = CASE
        WHEN @category_id = (SELECT id FROM master.item_categories WHERE code='RECAMBIO') THEN 1
        WHEN @category_id = (SELECT id FROM master.item_categories WHERE code='CONSUMIBLE') 
             AND @sub_type = 'directo' THEN 1
        WHEN @category_id = (SELECT id FROM master.item_categories WHERE code='HERRAMIENTA')
             AND @sub_type IN ('calibre','medicion') THEN 1
        WHEN @category_id = (SELECT id FROM master.item_categories WHERE code='UTILLAJE_CONTROL') THEN 1
        ELSE 0
    END;
    RETURN @apply;
END;
```

### Trigger genérico al INSERT (en cada tabla aplicable)
```sql
CREATE TRIGGER tr_set_quality_hold_default
ON master.consumable_batches
AFTER INSERT
AS BEGIN
    UPDATE cb SET quality_status = 'quality_hold'
    FROM master.consumable_batches cb
    JOIN inserted i ON cb.batch_id = i.batch_id
    WHERE i.sub_type = 'directo'
    AND cb.quality_status IS NULL;
END;
```

## Ahorro de notificación inteligente

NO bombardear Calidad con notificaciones por TODO movimiento:
- Notificar 1 vez por LOTE (no por instancia)
- Agrupar en bandeja diaria "pendiente liberar"
- Priorización: piezas críticas/seguridad primero

## Impacto en throughput operación

- Inicialmente: lentitud (Calidad debe revisar cada lote nuevo)
- Mitigación: pre-aprobación contractual con proveedores Tier1 confiables → liberación más rápida
- Long-term: predicción IA puede sugerir liberar automáticamente lotes de proveedores con historial 100% conformidad (HITL siempre, pero sugerencia acelera)

## Lecciones

- Aplicación amplia pero NO universal (las categorías que NO afectan pieza quedan exentas)
- Diseño con función reutilizable evita lógica duplicada en N triggers
- Coherente con IATF §8.5.2.1 + grieta Rol 24 cerrada

Ver también [[2026-05-16_quality_hold_default]], [[2026-05-16_consumibles_directos_vs_indirectos]].
