---
type: decision_rationale
category: recambios
subcategory: zero_typing_workflow
date: 2026-05-16
director_response: "bloquea la operación, y avisa al responsable para que lo solucione"
question: "¿El sistema BLOQUEA la operación si dato no existe en tabla maestra?"
decision: BLOQUEO_TOTAL + ESCALADO_AUTOMATICO_RESPONSABLE
related: [[../../memory/feedback_zero_typing_constitutional]]
---

# Decisión: Bloqueo total + escalado automático al responsable

## Pregunta
"Si un dato no existe en tabla maestra durante una operación de planta, ¿el sistema BLOQUEA la operación (no permite texto libre como fallback)?"

## Respuesta Director
**"bloquea la operación, y avisa al responsable para que lo solucione"**

## Decisión vinculante

PaverOS aplica **doble mecanismo**:
1. **Bloqueo total** de la operación (Zero-Typing inviolable)
2. **Escalado automático** al responsable correspondiente para resolución urgente

## Implementación BD PaverOS

### Tabla de rutas de notificación
```sql
CREATE TABLE master.notification_routes (
    route_id UNIQUEIDENTIFIER PK,
    master_table_name NVARCHAR(100) NOT NULL,  -- ej "master.event_types"
    responsible_role_code NVARCHAR(50) NOT NULL,  -- ej "MANTENIMIENTO_TROQUELES_RESPONSABLE"
    notification_channels NVARCHAR(200), -- "email,push,slack"
    sla_minutes INT NOT NULL,  -- tiempo máximo respuesta
    escalation_role_code NVARCHAR(50),  -- a quién escalar si SLA expira
    is_active BIT DEFAULT 1
);
```

### Tabla de solicitudes pendientes
```sql
CREATE TABLE master.master_data_requests (
    request_id UNIQUEIDENTIFIER PK,
    master_table_name NVARCHAR(100) NOT NULL,
    requested_value NVARCHAR(500),  -- descripción humana de lo que falta
    requested_context NVARCHAR(MAX),  -- JSON con contexto: troquel, OT, ubicación, foto, etc.
    
    requested_by UNIQUEIDENTIFIER NOT NULL FK → master.users, -- operario bloqueado
    requested_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    
    status NVARCHAR(20) DEFAULT 'pending' 
        CHECK IN ('pending','in_progress','resolved','rejected','escalated'),
    
    assigned_to UNIQUEIDENTIFIER FK → master.users, -- responsable según route
    
    resolved_at DATETIME2,
    resolved_by UNIQUEIDENTIFIER FK → master.users,
    resolution_master_record_id UNIQUEIDENTIFIER,  -- FK al nuevo registro maestro creado
    
    blocked_operation_id UNIQUEIDENTIFIER, -- referencia a la operación bloqueada
    blocked_operation_resumed_at DATETIME2
);
```

### Trigger genérico de bloqueo
```sql
-- Pattern aplicable a tablas operativas con FKs a maestros
CREATE TRIGGER tr_block_if_master_missing
ON production.events
INSTEAD OF INSERT
AS BEGIN
    -- Verificar que TODOS los FKs apuntan a registros existentes
    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE NOT EXISTS (SELECT 1 FROM master.event_types WHERE event_type_id = i.event_type_id)
    ) BEGIN
        -- Bloquear + crear solicitud automática
        INSERT INTO master.master_data_requests (
            master_table_name, requested_value, requested_context, 
            requested_by, status
        )
        VALUES (
            'master.event_types', 'unknown event detected', 
            (SELECT * FROM inserted FOR JSON AUTO),
            SUSER_SID(), 'pending'
        );
        
        -- Notificar al responsable según route
        EXEC sp_notify_responsible_via_route 
            @master_table = 'master.event_types';
        
        RAISERROR('Operación bloqueada: dato no existe en maestro. Responsable notificado.', 16, 1);
        ROLLBACK;
    END
    
    -- Si todo OK, insertar normalmente
    INSERT INTO production.events SELECT * FROM inserted;
END;
```

### Workflow operativo

```
1. Operario intenta operar (ej: registrar tipo nuevo de defecto en pieza)
       ↓
2. Sistema valida: ¿tipo existe en master.defect_types?
       ↓
3a. SÍ → operación procede normalmente
3b. NO → BLOQUEO:
    - Crea master.master_data_requests con contexto
    - Notifica al responsable (según master.notification_routes)
    - Mensaje operario: "Operación bloqueada. Responsable notificado. ETA respuesta: X min"
       ↓
4. Responsable recibe notificación (push + email):
   "Solicitud nueva: añadir tipo defecto 'X' al maestro. Operario Y bloqueado."
       ↓
5. Responsable en 1 click desde su bandeja:
   - Revisa contexto (foto, troquel, OT)
   - Decide: añadir al maestro / rechazar / pedir más info
   - Si añade → resuelve request + sistema desbloquea operario automáticamente
       ↓
6. Operario recibe push: "Resuelto, puedes continuar"
       ↓
7. Operario completa operación
```

### SLA y escalado

| Tipo dato maestro | Responsable | SLA | Escalado si pasa SLA |
|---|---|---|---|
| event_types operativos | Responsable Mantenimiento | 15 min | Director Operaciones |
| component_categories | Ingeniería | 30 min | Director Ingeniería |
| suppliers nuevos | Compras | 60 min | Director Compras |
| defect_types | Calidad | 15 min | Director Calidad |
| ... | ... | ... | ... |

## Cumplimiento Zero-Typing

- ✅ Operario NO escribe texto libre
- ✅ Operario NO bypassa el bloqueo
- ✅ Datos maestros se mantienen consistentes
- ✅ Sistema autodocumenta lo que falta (master_data_requests)
- ✅ Escalado automático evita "olvidados"

## Beneficios secundarios

- **Catálogo maestro se expande naturalmente** según necesidad real
- **Datos perfectos desde día 1** (no hay que limpiar después)
- **Trazabilidad de quién añadió qué cuando** (auditoría IATF)
- **Métricas**: cuántas solicitudes/día → indica madurez maestros

## Lecciones

- Zero-Typing requiere infraestructura DOBLE: bloqueo + escalado
- Sin escalado: operario espera indefinidamente → presión para bypasear
- Con escalado < 15 min: operario espera 1 vez, luego no le pasa más con ese tipo
- Convierte "fricción inicial" en "limpieza progresiva del catálogo"

## Decisión derivada PENDIENTE
- ¿Lista canónica de responsables por tipo dato maestro? (Para próxima sesión por departamento)
- ¿SLA específicos por tipo dato?
- ¿Mecanismo de "emergencia" si responsable no contesta SLA?

Ver también [[../../memory/feedback_zero_typing_constitutional]], [[../../memory/feedback_no_acumular_preguntas_abiertas]].
