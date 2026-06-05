---
type: decision_rationale
category: recambios
subcategory: regla_desecho_automatico
date: 2026-05-16
director_response: "si"
question: "¿La BD debe desechar automáticamente un recambio/herramienta cuando current_length < minimum_safe_length, sin intervención humana?"
decision: AUTO_SCRAP_TRIGGER_BD_POR_SEGURIDAD
related: [[2026-05-16_estados_ciclo_vida_recambio]], [[2026-05-16_herramientas_3_estados]]
---

# Decisión: Auto-scrap automático cuando se cruza límite seguridad

## Pregunta
"¿La BD debe desechar automáticamente un recambio/herramienta cuando current_length < minimum_safe_length, sin intervención humana?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS implementa **trigger BD automático**: cuando se actualiza `current_length_mm` de una instancia y queda por debajo de `minimum_safe_length_mm`, se marca como `scrapped` automáticamente.

### Razón
- Si current_length < minimum_safe → la prensa choca al instalarlo (riesgo crítico)
- Decisión humana introduce error → "se me olvidó marcarlo" → instalación riesgosa
- Norma de oro [[normas-oro-paveros]] "automatización máxima — humano no puede cometer error"

## Implementación BD PaverOS

```sql
CREATE TRIGGER tr_auto_scrap_below_safe_length
ON engineering.component_instances
AFTER UPDATE
AS BEGIN
    IF UPDATE(current_length_mm) BEGIN
        UPDATE ci
        SET ci.lifecycle_status = 'scrapped',
            ci.scrapped_at = SYSUTCDATETIME(),
            ci.scrapped_reason = CONCAT(
                'AUTO: current_length=', i.current_length_mm,
                'mm < minimum_safe=', i.minimum_safe_length_mm, 'mm'
            ),
            ci.scrapped_by = 'system_auto'
        FROM engineering.component_instances ci
        JOIN inserted i ON ci.instance_id = i.instance_id
        WHERE i.current_length_mm < i.minimum_safe_length_mm
        AND ci.lifecycle_status NOT IN ('scrapped', 'desechado');
        
        -- Evento append-only en lifecycle log
        INSERT INTO engineering.component_lifecycle_log 
            (instance_id, event_type, event_data, occurred_at, occurred_by)
        SELECT i.instance_id, 'scrapped', 
               JSON_OBJECT(
                   'reason', 'auto_safety',
                   'current_length', i.current_length_mm,
                   'minimum_safe', i.minimum_safe_length_mm
               ),
               SYSUTCDATETIME(), 'system_auto'
        FROM inserted i
        WHERE i.current_length_mm < i.minimum_safe_length_mm;
        
        -- Notificación inmediata
        EXEC sp_notify_mantenimiento_auto_scrap @instance_ids = ...;
    END
END
```

## Aplicación por categoría

| Categoría | Auto-scrap aplicable | Campo medido |
|---|---|---|
| **RECAMBIO** | ✅ SÍ | `current_length_mm < minimum_safe_length_mm` |
| **HERRAMIENTA** | ✅ SÍ | `grinding_count >= expected_max_grindings` (variante: por afilados) |
| **CONSUMIBLE** | ⚠️ Variante | trigger caducidad ([[2026-05-16_consumibles_4_estados]]) |
| **UTILLAJE DE CONTROL** | ⚠️ Variante | trigger pieza obsoleta ([[2026-05-16_utillaje_retirada_automatica]]) |

## Lecciones

- Auto-scrap por seguridad ≠ auto-scrap por economía
- Director NO acepta riesgo de instalación insegura por olvido humano
- BD = "Espejo de la Verdad" — debe forzar estado físico real (`TR_PreventUnsafeInstallation` ya bloqueaba INSTALL, ahora además auto-scrap proactivo)
- Coherente con BIBLIA_MECANIZADOS V26: 7 Leyes de Protección "Error Cero"

## Decisión derivada
- ¿Qué pasa con la pieza física tras auto-scrap? (¿guardar para análisis postmortem, scrap inmediato físico, etc.) → para próxima sesión Mantenimiento

Ver también [[2026-05-16_estados_ciclo_vida_recambio]] (estados base), [[2026-05-16_herramientas_3_estados]] (aplicación herramientas).
