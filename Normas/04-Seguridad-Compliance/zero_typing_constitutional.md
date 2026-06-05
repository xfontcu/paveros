---
name: feedback-zero-typing-constitutional
description: "NORMA CONSTITUCIONAL Director 2026-05-16: los empleados NUNCA escriben datos, solo seleccionan de tablas maestras"
metadata: 
  node_type: memory
  type: feedback
  severity: constitutional
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

# ⚠️ NORMA CONSTITUCIONAL — ZERO TYPING / INPUT ZERO

**Declaración del Director 2026-05-16:**

> "los empleados no escriben nada solo seleccionan datos de tablas maestras"

## Regla absoluta

**Los empleados NUNCA escriben texto libre en formularios operativos.** Solo seleccionan datos de **tablas maestras** pre-pobladas.

### Mecanismos permitidos para "introducir datos"
- ✅ **Dropdowns** desde tabla maestra
- ✅ **Autocompletado** con búsqueda en maestro
- ✅ **Escaneo QR / código de barras** (Hardware Edge)
- ✅ **Selección de lista** filtrada por contexto
- ✅ **Biometría** (huella, geolocalización)
- ✅ **Sensores IoT** (telemetría automática)

### Mecanismos PROHIBIDOS en operación normal
- ❌ Campos de texto libre tipo `<input type="text">`
- ❌ Textareas para notas operativas
- ❌ "Otro / Especificar" como escape de tablas maestras
- ❌ Permitir guardar con datos no normalizados

## Why

- **Calidad de datos garantizada**: imposible escribir mal un nombre, código o categoría
- **Trazabilidad consistente**: todos referencian las mismas entidades maestras
- **IA aprende mejor**: sin variantes de escritura humanas
- **IATF compliance**: trazabilidad cross-empresa sin ambigüedad
- **Operario eficiente**: 1 click vs teclear → más rápido + menos errores
- **Análisis posterior fiable**: queries sobre `category_id` no sobre strings inconsistentes

## How to apply en BD PaverOS

### Toda tabla operativa relevante debe tener FKs, NO strings
```sql
-- ❌ MAL
CREATE TABLE production.events (
    event_type NVARCHAR(50),  -- "rotura punzon", "Rotura del punzon", "ROTURA PUNZON" — caos
    location NVARCHAR(200),   -- texto libre → variantes infinitas
    ...
);

-- ✅ BIEN
CREATE TABLE production.events (
    event_type_id UNIQUEIDENTIFIER FK → master.event_types NOT NULL,
    location_id UNIQUEIDENTIFIER FK → master.locations NOT NULL,
    ...
);
```

### Constraint contra fallbacks de texto libre
```sql
-- Si por alguna razón se necesita campo "additional_notes", 
-- estructurarlo como JSON con keys de tabla maestra
ALTER TABLE production.events ADD
    additional_data JSONB,
    CONSTRAINT chk_additional_uses_master_keys CHECK (
        -- Validar que las keys del JSON son keys conocidas en master.event_metadata_schemas
        ...
    )
;
```

### Workflow para añadir item nuevo a maestro
- Operario NO puede añadir al vuelo desde formulario operativo
- **Workflow separado**: solicitud → aprobación supervisor/admin → maestro actualizado
- Mientras se aprueba: operario debe pausar registro o elegir "pendiente_clasificar" (estado especial)

## Excepciones limitadas (con justificación)

| Caso | Permite texto libre | Razón |
|---|---|---|
| Razón de no conformidad (NCR) | Limitado | Posibilidad de free-form pero **además** clasificación obligatoria por root_cause_category |
| Comentario libre operario | OPCIONAL | Solo si HAY también selector tipo maestro + comentario es ADICIONAL no obligatorio |
| Email cliente externo | Permitido | Datos externos no controlables por Páver |
| Búsqueda full-text | N/A | Solo input UI, no se persiste |

## Materialización física (Hardware Edge)

Zero-Typing requiere infraestructura:
- **QR readers** en tabletas planta (escaneo componente, troquel, OT)
- **Bluetooth** para periféricos (biometría, escaneo)
- **Edge caching** local en tabletas (offline → sincronización eventual)
- **Mobile-first UI** optimizada táctil + dropdowns grandes

Sin este hardware → Zero-Typing es aspiracional, no operativo.

## Decisión derivada
- Hardware Edge sigue siendo prerequisito → próxima pregunta SÍ/NO
- Toda tabla maestra debe ser pre-poblada antes del despliegue → workflow de "carga inicial" obligatorio
- UI design system PaverOS debe enforcing Zero-Typing en todos los formularios

## Integración con normas existentes

- Refuerza [[normas-oro-paveros]] "automatización máxima — humano no puede cometer error"
- Refuerza [[feedback-perfection-paveros]] (perfección datos)
- Coherente con BIBLIA_MECANIZADOS "Input Zero" sección 2 (VISI Core + Cortex_Bridge)
- Coherente con DEFINICION_DATOS_COMPONENTES "Estrategia INPUT ZERO" (CAD → SQL sin manos)

Esta norma estaba presente implícitamente en las Biblias PaverBD y los Concilios. El Director la formaliza como norma constitucional explícita 2026-05-16.

Ver también [[feedback-paveros-vs-paverbd-constitutional]], [[feedback-no-acumular-preguntas-abiertas]], [[normas-oro-paveros]].
