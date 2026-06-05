---
type: decision_rationale
category: recambios
subcategory: consumibles_lifecycle
date: 2026-05-16
director_response: "no, recibido, abierto, agotado, caducado"
question: "¿Los consumibles tienen solo 2 estados (recibido → consumido)?"
decision: CONSUMIBLES_4_ESTADOS
related: [[2026-05-16_consumibles_directos_vs_indirectos]]
---

# Decisión: Consumibles tienen 4 estados ciclo de vida

## Pregunta
"¿Los consumibles tienen solo 2 estados (recibido → consumido)?"

## Respuesta Director
**"no, recibido, abierto, agotado, caducado"**

## Decisión vinculante

CONSUMIBLES en PaverOS tienen **4 estados**:

| # | Estado | Significado | Acción operativa |
|---|---|---|---|
| 1 | **recibido** | Llega al almacén, envase sin abrir | Stock disponible, calidad puede inspeccionar |
| 2 | **abierto** | Envase abierto, en uso | Empezar a contar tiempo desde apertura (caducidad acelerada típicamente) |
| 3 | **agotado** | Se consumió todo el contenido | Fin de vida útil normal — desechar envase vacío |
| 4 | **caducado** | Superó fecha caducidad antes de agotarse | NO CONFORMIDAD si se usa — pérdida + reclamación posible al proveedor |

## Implicaciones BD PaverOS

### Tabla `master.consumable_batches` (extender de doc previo)
```sql
ALTER TABLE master.consumable_batches ADD
    lifecycle_status NVARCHAR(20) NOT NULL DEFAULT 'recibido' 
        CHECK IN ('recibido','abierto','agotado','caducado'),
    received_at DATETIME2 NOT NULL,
    opened_at DATETIME2 NULL,
    exhausted_at DATETIME2 NULL,
    expires_at DATETIME2 NULL,            -- fecha caducidad lote (proveedor)
    shelf_life_after_open_days INT NULL,  -- días vida útil tras abrir (proveedor)
    effective_expiry AS (
        CASE 
            WHEN opened_at IS NOT NULL AND shelf_life_after_open_days IS NOT NULL THEN
                LEAST(expires_at, DATEADD(day, shelf_life_after_open_days, opened_at))
            ELSE expires_at
        END
    ) PERSISTED  -- caducidad efectiva: mínimo entre fecha lote y "abierto + shelf life"
;
```

### Triggers automáticos

```sql
-- Trigger 1: Cuando opened_at se actualiza → status = 'abierto'
CREATE TRIGGER tr_consumable_opened
ON master.consumable_batches
AFTER UPDATE
AS BEGIN
    IF UPDATE(opened_at) AND EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.batch_id = d.batch_id
        WHERE d.opened_at IS NULL AND i.opened_at IS NOT NULL
    ) BEGIN
        UPDATE master.consumable_batches
        SET lifecycle_status = 'abierto'
        FROM master.consumable_batches cb JOIN inserted i ON cb.batch_id = i.batch_id
        WHERE cb.lifecycle_status = 'recibido';
    END
END

-- Trigger 2: Job nocturno marca caducados (también disparable on-demand)
CREATE PROCEDURE sp_mark_expired_consumables AS
BEGIN
    UPDATE master.consumable_batches
    SET lifecycle_status = 'caducado'
    WHERE effective_expiry < CAST(SYSUTCDATETIME() AS DATE)
    AND lifecycle_status NOT IN ('agotado','caducado');
    
    -- Notificación a Calidad + Logística
    EXEC sp_notify_quality_consumable_expired @batches = ...;
END

-- Trigger 3: TR_PreventUseOfExpired (norma IATF)
CREATE TRIGGER tr_prevent_use_of_expired_consumable
ON master.consumable_movements
INSTEAD OF INSERT
AS BEGIN
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN master.consumable_batches cb ON i.batch_id = cb.batch_id
        WHERE cb.lifecycle_status = 'caducado' AND i.movement_type = 'out'
    ) BEGIN
        RAISERROR('No se puede consumir lote caducado. Generar non-conformance.', 16, 1);
        ROLLBACK;
    END
    INSERT INTO master.consumable_movements SELECT * FROM inserted;
END
```

## Diferencias clave por sub-tipo

| Sub-tipo | Caducidad típica | Crítico para |
|---|---|---|
| **CONSUMIBLE DIRECTO** | Sí (lubricantes/adhesivos caducan) | Calidad IATF (rechazo lote si usado caducado) |
| **CONSUMIBLE INDIRECTO** | Variable (aceite hidráulico años, grasa meses) | Mantenimiento (degradación máquina) |

## Mapa final 4 categorías × ciclos vida

| Categoría | Estados | Cantidad |
|---|---|---|
| **RECAMBIO** | manufactured / installed / removed / regrind / replaced / inspected / repaired / scrapped | 8 (MC-17) |
| **CONSUMIBLE** | **recibido / abierto / agotado / caducado** | **4** |
| **HERRAMIENTA** | comprado / afilado / desechado | 3 |
| **UTILLAJE DE CONTROL** | Vinculado a vida pieza (8 estados propuestos, retirada auto) | 8 |

✅ **LAS 4 CATEGORÍAS TIENEN CICLO VIDA DEFINIDO Y VALIDADO**.

Ver también [[2026-05-16_taxonomia_4_categorias]] (taxonomía madre), [[2026-05-16_consumibles_directos_vs_indirectos]] (sub-tipos).
