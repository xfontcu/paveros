---
type: decision_rationale
category: recambios
subcategory: quality_hold
date: 2026-05-16
director_response: "si"
question: "¿Todo recambio nuevo entra automáticamente en estado QUALITY_HOLD hasta que Calidad lo libere?"
decision: QUALITY_HOLD_DEFAULT + FLAG_INDEPENDIENTE_DEL_LIFECYCLE
related: [[2026-05-16_estados_ciclo_vida_recambio]], [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]]
---

# Decisión: Quality_Hold por defecto en todo recambio nuevo

## Pregunta
"¿Todo recambio nuevo (recibido externo o fabricado interno) entra automáticamente en estado QUALITY_HOLD hasta que Calidad lo libere expresamente?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS: **`quality_status = 'quality_hold'` es DEFAULT al INSERT** de cualquier recambio nuevo. Liberación requiere acción explícita de Rol 8/24 (Calidad IATF).

### Cierra grieta IATF Análisis Destructivo Feb 2026
> Rol 24: *"Si un componente se instala sin el check de calidad previo, la trazabilidad está rota desde el nacimiento."*

## Diseño BD PaverOS: 2 dimensiones independientes

**Importante**: `quality_status` NO es estado del ciclo vida MC-17 (los 8 estados validados ya cubren la realidad). Es un **FLAG SEPARADO** en columna independiente.

```sql
CREATE TABLE engineering.component_instances (
    instance_id UNIQUEIDENTIFIER PK,
    barcode_id NVARCHAR(50) UNIQUE,
    
    -- Dimensión 1: Ciclo vida (MC-17, 8 estados validados)
    lifecycle_status NVARCHAR(20) NOT NULL DEFAULT 'manufactured'
        CHECK IN ('manufactured','installed','removed','regrind','replaced','inspected','repaired','scrapped'),
    
    -- Dimensión 2: Estado calidad (FLAG IATF)
    quality_status NVARCHAR(20) NOT NULL DEFAULT 'quality_hold'
        CHECK IN ('quality_hold','released','rejected'),
    
    released_by_user_id UNIQUEIDENTIFIER NULL FK → master.users,
    released_at DATETIME2 NULL,
    released_certificate_path NVARCHAR(500) NULL,
    rejected_by_user_id UNIQUEIDENTIFIER NULL FK,
    rejected_at DATETIME2 NULL,
    rejected_reason NVARCHAR(500) NULL,
    
    -- Constraint: si released, debe tener usuario + fecha + certificado
    CONSTRAINT chk_quality_released CHECK (
        quality_status != 'released' OR 
        (released_by_user_id IS NOT NULL AND released_at IS NOT NULL AND released_certificate_path IS NOT NULL)
    ),
    ...
);
```

### Matriz de combinaciones

| lifecycle_status | quality_status | Significado |
|---|---|---|
| manufactured | quality_hold | Recién creado, esperando inspección |
| manufactured | released | Recién creado, aprobado, listo para instalar |
| manufactured | rejected | Recién creado, NO conforme, no puede instalarse |
| installed | released | Funcionando en troquel |
| removed | released | Retirado del troquel, vida útil restante |
| scrapped | released | Desechado (la liberación previa queda en histórico) |

## Triggers de blindaje

### TR_PreventInstallation_QualityHold (CRÍTICO)
```sql
CREATE TRIGGER tr_prevent_install_quality_hold
ON engineering.component_lifecycle_log
INSTEAD OF INSERT
AS BEGIN
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN engineering.component_instances ci ON i.instance_id = ci.instance_id
        WHERE i.event_type = 'installed' AND ci.quality_status != 'released'
    ) BEGIN
        RAISERROR('No se puede instalar componente sin quality_status=released. Liberar primero por Rol 8/24.', 16, 1);
        ROLLBACK;
    END
    INSERT INTO engineering.component_lifecycle_log SELECT * FROM inserted;
END
```

### TR_QualityRelease_RequiresRole (autorización)
```sql
CREATE TRIGGER tr_quality_release_requires_role
ON engineering.component_instances
AFTER UPDATE
AS BEGIN
    IF UPDATE(quality_status) BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted i JOIN deleted d ON i.instance_id = d.instance_id
            WHERE d.quality_status = 'quality_hold' AND i.quality_status = 'released'
            AND NOT EXISTS (
                SELECT 1 FROM master.users u
                JOIN master.user_roles ur ON u.user_id = ur.user_id
                WHERE u.user_id = i.released_by_user_id
                AND ur.role_id IN (8, 24)  -- Calidad + Calidad Automotriz IATF
            )
        ) BEGIN
            RAISERROR('Solo Rol 8 o 24 puede liberar quality_hold. Biometría obligatoria.', 16, 1);
            ROLLBACK;
        END
    END
END
```

## Workflow operativo

```
1. Recambio entra (lifecycle=manufactured, quality=quality_hold) — AUTO
       ↓
2. Calidad recibe notificación: "Inspeccionar instance_id X"
       ↓
3. Calidad inspecciona dimensionalmente + verifica certificado
       ↓
4. Decisión:
   ├── OK → quality_status = released + adjunta certificado + biometría Rol 8/24
   └── KO → quality_status = rejected + razón + non-conformance
       ↓
5. Si released → disponible para instalación
   Si rejected → bloqueado, no puede instalarse, gestión proveedor/scrap
```

## Lecciones

- **Quality y lifecycle son ortogonales** — error común mezclarlos en una columna
- **Default seguro** > default permisivo (norma "humano no puede errar")
- Cierra grieta IATF crítica detectada Feb 2026
- Coherente con BIBLIA_MECANIZADOS Ley 3: "Vínculo de Calibración"

## Decisión derivada PENDIENTE
- ¿Quality_Hold por defecto aplica también a CONSUMIBLES DIRECTOS y HERRAMIENTAS de calibre?
- (Próxima pregunta SÍ/NO)

Ver también [[2026-05-16_estados_ciclo_vida_recambio]], [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]] (grieta IATF #7 Rol 24).
