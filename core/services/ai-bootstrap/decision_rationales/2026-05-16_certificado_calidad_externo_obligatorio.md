---
type: decision_rationale
category: recambios
subcategory: certificado_calidad
date: 2026-05-16
director_response: "si"
question: "¿Todo recambio fabricado EXTERNAMENTE requiere certificado de calidad adjunto OBLIGATORIO antes de liberar quality_hold?"
decision: CERTIFICADO_OBLIGATORIO_EXTERNOS
related: [[2026-05-16_manufacturer_id_obligatorio]], [[2026-05-16_quality_hold_default]]
---

# Decisión: Certificado calidad obligatorio para recambios externos

## Pregunta
"¿Todo recambio fabricado EXTERNAMENTE (proveedor externo) requiere certificado de calidad adjunto OBLIGATORIO antes de liberar quality_hold?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS: imposible liberar `quality_status = 'released'` para un recambio externo si NO tiene certificado calidad adjunto trazable.

## Implementación BD PaverOS

### Trigger que bloquea liberación sin certificado
```sql
CREATE TRIGGER tr_quality_release_requires_certificate
ON engineering.component_instances
AFTER UPDATE
AS BEGIN
    IF UPDATE(quality_status) BEGIN
        -- Si pasa a 'released' y manufacturer es externo, debe tener certificado
        IF EXISTS (
            SELECT 1 FROM inserted i
            JOIN deleted d ON i.instance_id = d.instance_id
            JOIN master.manufacturers m ON i.manufacturer_id = m.manufacturer_id
            WHERE d.quality_status = 'quality_hold' 
            AND i.quality_status = 'released'
            AND m.manufacturer_type = 'external'
            AND (
                i.released_certificate_path IS NULL 
                OR NOT EXISTS (
                    SELECT 1 FROM quality.certificates qc
                    WHERE qc.certificate_path = i.released_certificate_path
                    AND qc.certificate_status = 'valid'
                    AND qc.applies_to_instance_id = i.instance_id
                )
            )
        ) BEGIN
            RAISERROR('No se puede liberar recambio EXTERNO sin certificado calidad válido adjunto.', 16, 1);
            ROLLBACK;
        END
    END
END;
```

### Tabla certificados (extender existente)
```sql
-- quality.certificates ya existe con FK spare_part_id (mig180)
-- Añadir:
ALTER TABLE quality.certificates ADD
    applies_to_instance_id UNIQUEIDENTIFIER NULL FK → engineering.component_instances,
    applies_to_batch_id UNIQUEIDENTIFIER NULL FK → master.consumable_batches,
    certificate_type NVARCHAR(50) CHECK IN ('material','heat_treatment','surface_treatment','dimensional','IATF_full','other'),
    certificate_status NVARCHAR(20) DEFAULT 'valid' CHECK IN ('valid','expired','revoked','superseded'),
    issued_at DATETIME2,
    expires_at DATETIME2,
    issued_by NVARCHAR(200), -- proveedor que emite
    file_path NVARCHAR(500) NOT NULL,
    file_sha256 NVARCHAR(64) NOT NULL, -- integridad
    ...
;
```

## Matriz aplicación

| Categoría | Sub-tipo | manufacturer_type | Certificado obligatorio |
|---|---|---|---|
| RECAMBIO | (cualquiera) | external | ✅ SÍ — IATF |
| RECAMBIO | (cualquiera) | internal | ⚠️ Validación interna (autocontrol Páver) |
| CONSUMIBLE | directo | external | ✅ SÍ — IATF |
| CONSUMIBLE | indirecto | external | ❌ NO (afecta a la pieza no) |
| HERRAMIENTA | calibre/medición | external | ✅ SÍ — calibración trazable |
| HERRAMIENTA | trabajo | external | ❌ NO típicamente |
| UTILLAJE DE CONTROL | (todos) | external | ✅ SÍ — MSA + calibración |

## Lecciones

- IATF §8.5.2 trazabilidad → certificado adjunto SIEMPRE para externos críticos
- file_sha256 garantiza no alteración del certificado tras adjuntar
- Liberación requiere doble validación: trigger BD + biometría Rol 8/24 (decisión [[2026-05-16_quality_hold_default]])

Ver también [[2026-05-16_manufacturer_id_obligatorio]] (origen), [[2026-05-16_quality_hold_default]] (workflow liberación).
