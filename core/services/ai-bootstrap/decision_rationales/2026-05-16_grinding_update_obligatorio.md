---
type: decision_rationale
category: recambios
subcategory: regrind_grinding_update
date: 2026-05-16
director_response: "si"
question: "¿La actualización de current_length_mm es OBLIGATORIA en el momento del afilado (regrind), bloqueando el evento si no se mide?"
decision: REGRIND_BLOQUEA_SIN_MEDICION
related: [[2026-05-16_auto_scrap_por_seguridad]], [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]]
---

# Decisión: Update obligatorio de current_length_mm en cada afilado

## Pregunta
"¿La actualización de current_length_mm es OBLIGATORIA en el momento del afilado (regrind), bloqueando el evento si no se mide?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS: trigger BD BLOQUEA evento `regrind` si no se proporciona `new_current_length_mm`. Sin medición, no se puede registrar afilado.

### Cierra grieta Rol 26 (Análisis Destructivo Feb 2026)
> *"Si decrementamos la longitud de un punzón, el código original sigue siendo el mismo pero la pieza físicamente ha cambiado."*

## Implementación BD PaverOS

```sql
CREATE TRIGGER tr_regrind_requires_measurement
ON engineering.component_lifecycle_log
INSTEAD OF INSERT
AS BEGIN
    -- Validar que evento regrind incluye medición
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE event_type = 'regrind'
        AND (
            JSON_VALUE(event_data, '$.new_current_length_mm') IS NULL
            OR TRY_CAST(JSON_VALUE(event_data, '$.new_current_length_mm') AS DECIMAL(10,3)) IS NULL
            OR TRY_CAST(JSON_VALUE(event_data, '$.new_current_length_mm') AS DECIMAL(10,3)) <= 0
        )
    ) BEGIN
        RAISERROR('Regrind requiere medición: event_data.new_current_length_mm OBLIGATORIO y > 0', 16, 1);
        ROLLBACK;
        RETURN;
    END
    
    -- Validar que measurement_tool_id existe (medición trazable)
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE event_type = 'regrind'
        AND JSON_VALUE(event_data, '$.measured_with_tool_id') IS NULL
    ) BEGIN
        RAISERROR('Regrind requiere herramienta medición trazable (measured_with_tool_id)', 16, 1);
        ROLLBACK;
        RETURN;
    END
    
    -- Insert OK + actualizar instancia
    INSERT INTO engineering.component_lifecycle_log SELECT * FROM inserted;
    
    -- Sincronizar current_length_mm en la tabla maestra
    UPDATE ci
    SET ci.current_length_mm = CAST(JSON_VALUE(i.event_data, '$.new_current_length_mm') AS DECIMAL(10,3)),
        ci.grinding_count = ci.grinding_count + 1,
        ci.last_grinding_at = i.occurred_at
    FROM engineering.component_instances ci
    JOIN inserted i ON ci.instance_id = i.instance_id
    WHERE i.event_type = 'regrind';
    
    -- El trigger tr_auto_scrap_below_safe_length se dispara automáticamente
    -- si current_length quedó por debajo de minimum_safe_length
END;
```

## Cadena de seguridad COMPLETA cerrada

| Trigger | Función | Decisión |
|---|---|---|
| tr_regrind_requires_measurement | Bloquea afilado sin medición | [[2026-05-16_grinding_update_obligatorio]] (este) |
| tr_auto_scrap_below_safe_length | Auto-scrap si length < safe | [[2026-05-16_auto_scrap_por_seguridad]] |
| TR_PreventUnsafeInstallation | Bloquea install si length < safe | Heredado PaverBD |
| TR_PreventInstallation_QualityHold | Bloquea install si quality_hold | [[2026-05-16_quality_hold_default]] |

→ **Imposible** instalar recambio inseguro o sin liberación calidad.

## UX Frontend (implicación)

Pantalla "Registrar afilado" en kiosk planta debe FORZAR campo medición:
```
[QR Recambio] → muestra instancia
[Operador biometría] → identifica matricero
[Campo: nueva longitud mm] ← OBLIGATORIO, no se puede saltar
[Selector: herramienta medición] ← OBLIGATORIO (calibre liberado de quality_hold)
[Botón "Registrar afilado"] ← deshabilitado hasta tener todos campos
```

Si matricero intenta saltar medición → frontend bloquea + BD bloquea (doble salvaguarda).

## Lecciones

- "BD = Espejo de la Verdad" (BIBLIA_MECANIZADOS) → si BD tiene dato viejo, mentira
- Triggers + UX coordinados = imposible olvidar
- Cierra grieta Rol 26 (Smart-Code sin grinding_offset)

Ver también [[2026-05-16_auto_scrap_por_seguridad]], [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]] (grieta A).
