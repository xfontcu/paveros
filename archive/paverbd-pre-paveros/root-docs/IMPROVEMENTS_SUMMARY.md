# Mejoras al Formulario Dinámico de Especificaciones de Máquinas

## Resumen Ejecutivo
Se implementó una mejora completa del formulario dinámico de especificaciones de máquinas (DynamicSpecsForm) para soportar:
- Agrupación visual de campos por grupo (Capacidad, Configuración, Recorridos, etc.)
- Unidades de medida integradas desde la BD
- Validación de rangos (min/max) para campos numéricos
- Mejor UX con indicadores visuales y mensajes de error

## Cambios de Base de Datos (Migración 169)

### Nuevas Columnas en `master.machine_category_fields`
- `group_name VARCHAR(100)` — Agrupa campos relacionados (ej: "Capacidad / Fuerza", "Recorridos / Dimensiones")
- `unit VARCHAR(50)` — Unidad de medida (ej: "t", "mm", "rpm", "kW", "kN")
- `min_value FLOAT` — Validación de rango mínimo
- `max_value FLOAT` — Validación de rango máximo

### Índice Creado
- `IX_machine_category_fields_group` en (machine_category, group_name, sort_order)

### Datos de Ejemplo (Migración 169b)
Se insertaron especificaciones de ejemplo para 6 categorías principales:
- **press_mechanical** (9 campos) — Tonelaje, golpes/min, embrague, dimensiones
- **cnc_mill** (10 campos) — Ejes, RPM, potencia, recorridos
- **grinder** (8 campos) — Tipo, RPM, diámetro muela, refrigeración
- **welder** (6 campos) — Tipo, capacidad, ciclo, refrigeración
- **cmm** (7 campos) — Tipo, rango medición, precisión, palpador
- **cnc_lathe** (5 campos) — RPM, potencia, plato, refrigeración

## Cambios de Backend (machines.py)

### Endpoint Actualizado: `GET /machines/specs/fields/{category}`
Ahora retorna los nuevos campos:
```python
SELECT id, field_name, field_label, field_type,
       is_required, default_value, sort_order,
       group_name, unit, min_value, max_value
FROM master.machine_category_fields
WHERE machine_category = ? AND is_active = 1
ORDER BY group_name, sort_order
```

## Cambios de Frontend (DynamicSpecsForm.tsx)

### 1. Tipos TypeScript Actualizados
```typescript
interface SpecField {
  // ... campos existentes ...
  group_name?: string | null
  unit?: string | null
  min_value?: number | null
  max_value?: number | null
}
```

### 2. Agrupación Mejorada (`groupFields`)
- Usa `group_name` de la BD si está disponible
- Fallback a heurística por prefijo para compatibilidad con datos sin agrupar
- Agrupa visualmente por nombre de grupo

### 3. Validación de Rangos
```typescript
const numValue = value ? parseFloat(value) : null
const hasMinError = isNumericField && numValue !== null && field.min_value != null && numValue < field.min_value
const hasMaxError = isNumericField && numValue !== null && field.max_value != null && numValue > field.max_value
```

### 4. UI Mejorada en `SpecFieldInput`
- **Unidades**: Muestra unidad desde `field.unit` (preferencia) o extrae del label (fallback)
- **Indicadores de rango**: Texto pequeño mostrando "min–max" o "≥min" o "≤max"
- **Validación visual**: Inputs con borde rojo si valor está fuera de rango
- **Mensajes de error**: Muestra qué límite se violó (mínimo/máximo)
- **Atributos HTML**: `min` y `max` en inputs numéricos para validación nativa

### 5. Estilos Visuales
- Campos numéricos con error: borde rojo + focus ring rojo
- Hint de rango en label: texto pequeño y monoespaciado
- Mensajes de validación: icono AlertCircle + texto en rojo
- Responsive: sigue grid existente (2-5 columnas según pantalla)

## Backward Compatibility
- Si `group_name` es NULL, usa heurística por prefijo
- Si `unit` es NULL, intenta extraer del label (formato antiguo)
- Si `min_value`/`max_value` son NULL, no aplica validación de rango
- Funciona con datos legacy sin los nuevos campos

## Compilación TypeScript
- ✅ DynamicSpecsForm.tsx: 0 errores
- ✅ MachineSpecsTab.tsx: 0 errores (sin cambios)
- ✅ Componentes dependientes: 0 errores

## Cómo Usar

### Para Agregar Especificaciones a Nuevas Categorías
```sql
INSERT INTO master.machine_category_fields 
  (id, machine_category, field_name, field_label, field_type, 
   is_required, default_value, sort_order, group_name, unit, min_value, max_value, is_active, created_at)
VALUES
  (NEWID(), 'mi_categoria', 'campo_1', 'Etiqueta (unidad)', 'number', 
   0, NULL, 10, 'Mi Grupo', 'unidad', 0, 100, 1, GETUTCDATE())
```

### Para Actualizar Especificaciones Existentes
```sql
UPDATE master.machine_category_fields
SET group_name = 'Capacidad / Fuerza',
    unit = 't',
    min_value = 1,
    max_value = 1000
WHERE machine_category = 'press_mechanical' AND field_name = 'tonnage_tn'
```

## Archivos Modificados
1. **F:\PaverBD\production\backend\migrations\169_machine_specs_enhanced.sql** — Nuevo
2. **F:\PaverBD\production\backend\migrations\169b_machine_specs_seeddata.sql** — Nuevo
3. **F:\PaverBD\production\backend\app\api\routes\machines.py** — Líneas 341-358 (endpoint actualizado)
4. **F:\PaverBD\production\frontend\src\components\machines\DynamicSpecsForm.tsx** — Refactorización completa

## Próximos Pasos Recomendados
1. Ejecutar las migraciones 169 y 169b en producción
2. Actualizar el script `fix_paverbd.ps1` para validar la migración
3. Rellenar los campos `group_name`, `unit`, `min_value`, `max_value` para todas las categorías de máquinas
4. Testing manual de validación de rangos en diferentes tipos de máquinas
5. Documentación de especificaciones por categoría para usuarios

## Validación Post-Migración
```sql
-- Verificar columnas creadas
SELECT COLUMN_NAME, DATA_TYPE 
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA='master' AND TABLE_NAME='machine_category_fields'
ORDER BY ORDINAL_POSITION

-- Verificar datos con agrupación
SELECT machine_category, group_name, COUNT(*) 
FROM master.machine_category_fields 
WHERE is_active = 1
GROUP BY machine_category, group_name
ORDER BY machine_category
```

## Estado: ✅ Completado
- Base de datos: Migración 169 ejecutada correctamente
- Seed data: Migración 169b ejecutada (6 categorías de ejemplo)
- Backend: Endpoint actualizado (retorna nuevos campos)
- Frontend: DynamicSpecsForm refactorizado (TypeScript 0 errores)
- Backward compatible: Funciona con datos legacy sin los nuevos campos
