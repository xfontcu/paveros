---
type: decision_rationale
category: recambios
subcategory: utillaje_control_lifecycle
date: 2026-05-16
director_response: "si"
question: "¿El utillaje de control se retira AUTOMÁTICAMENTE cuando el cliente da de baja la pieza, sin acción humana?"
decision: RETIRADA_AUTOMATICA_TRIGGER_BD
related: [[2026-05-16_ciclos_vida_por_categoria]]
---

# Decisión: Retirada automática utillaje cuando pieza obsoleta

## Pregunta
"¿El utillaje de control se retira AUTOMÁTICAMENTE cuando el cliente da de baja (discontinua) la pieza, sin que un humano tenga que hacerlo manualmente?"

## Respuesta Director
**"si"**

## Decisión vinculante
PaverOS implementa **trigger BD automático** que retira utillaje cuando pieza se da de baja:

```sql
CREATE TRIGGER tr_products_eop_retires_fixtures
ON engineering.products
AFTER UPDATE
AS
BEGIN
    IF UPDATE(lifecycle_status)
    BEGIN
        UPDATE cf
        SET cf.lifecycle_status = 'retired_by_part_discontinuation',
            cf.retired_at = SYSUTCDATETIME(),
            cf.retired_reason = CONCAT('Pieza ', i.product_code, ' dada de baja (EOP)')
        FROM engineering.control_fixtures cf
        JOIN inserted i ON cf.linked_part_id = i.product_id
        JOIN deleted d ON d.product_id = i.product_id
        WHERE i.lifecycle_status = 'discontinued'  -- EOP
        AND d.lifecycle_status != 'discontinued'
        AND cf.lifecycle_status NOT IN ('retired_by_part_discontinuation', 'scrapped');
        
        -- Evento append-only en lifecycle log
        INSERT INTO engineering.fixture_lifecycle_log (fixture_id, event_type, event_data, occurred_at)
        SELECT cf.fixture_id, 'retired_auto_eop', JSON_OBJECT('reason', cf.retired_reason), SYSUTCDATETIME()
        FROM engineering.control_fixtures cf
        JOIN inserted i ON cf.linked_part_id = i.product_id
        WHERE i.lifecycle_status = 'discontinued';
        
        -- Notificación a Calidad de las 3 empresas
        EXEC sp_notify_quality_fixture_retired @fixture_ids = ...;
    END
END
```

## Implicaciones

### Norma cumplida
- [[normas-oro-paveros]] "automatización máxima — humano no puede cometer error" ✅
- Imposible olvidar retirar utillaje obsoleto

### Workflow
1. Comercial / Calidad marca `products.lifecycle_status = 'discontinued'` (EOP del cliente OEM)
2. Trigger BD se dispara automáticamente
3. Utillajes vinculados → lifecycle_status = `retired_by_part_discontinuation`
4. Evento append-only registrado en fixture_lifecycle_log
5. Notificación push a Calidad de las 3 empresas (Páver/Relem/Fontime)
6. Utillaje físico: queda registrado como retirado en BD (decisión separada si se conserva físico para histórico o se desecha)

### Decisión pendiente derivada
- ¿Quién físicamente decide qué hacer con utillaje retirado (guardar archivo histórico vs scrap físico)?
- ¿Hay obligación IATF de conservar utillajes durante X años post-EOP?
- (Para próxima sesión Calidad)

Ver también [[2026-05-16_ciclos_vida_por_categoria]] (decisión madre).
