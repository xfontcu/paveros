# Hexagon VISI 2025.2 - Descubrimiento de Componentes Normalizados

**Fecha**: 2026-04-15  
**Contexto**: Búsqueda en C:\hexagon para informar diseño de tabla `engineering.normalized_components`

## Hallazgos Principales

### 1. Librería Parametrizados (PARAM-NG/Builders)
- **Ubicación**: C:\hexagon\VISI2025.2\Library\Common\PARAM-NG\Builders
- **Total de componentes**: 3,600+ builders parametrizados
- **Formato**: Directorio por componente + Python builder (shcs1_master.py, etc.)
- **Parámetros comunes**: POSITION, DIRECTION, MASTER_ELEM, BUILD_ELEM

### 2. Categorías de Componentes Identificadas

#### Tornillería (Fasteners)
- `FSHCS1` - Socket Head Cap Screw
- `FBMS` - Fastener Bolts
- `A_FSHCS1` - Variants
- Patrón: F* = Fastener

#### Guías (Guides)
- `FLATGUIDE`, `FLATGUIDE2`, `FLATGUIDE_1`, `FLATGUIDE_3`, `FLATGUIDE_31`
- `FLATGUIUNIT`, `FLATGUIUNIT2`, `FLATGUIUNIT2_D`
- `GL2`, `GL3`, `GL4`, `GL7`, `GL7_1`, `GL7_2`
- Patrón: GL* o FLATGUIDE* = Guide rails

#### Cojinetes (Bushings)
- `FWZBUSH1`, `FWZBUSH3`, `FWZBUSH4`, `FWZBUSH5`, `FWZBUSH5_1`, `FWZBUSH5_S`
- `FSGBUSH3` - Sealed bushing variant
- `FPRBUSH1`, `FPRBUSH2` - Press bushings
- Patrón: *BUSH* = Bushing

#### Adaptadores (Adapters)
- `ADAPT`, `ADAPT1`, `ADAPTN`, `ADAPT_1`, `ADAPTN_1`
- `APH1`, `APH2`, `APP`
- `AB1_S`, `ABPX_1`, `AF1`
- Patrón: AD*, AP*, A* = Adapter family

#### Brocas (Drills)
- `CBORE_DRILL`, `2CBORE_DRILL` - Counterbore
- `CBORE_TAPP`, `CBORE_TAPP_EX` - Threaded counterbore
- `CBORE_DRILL_DB_ALL` - Database variants
- Patrón: *DRILL* = Drill family

#### Abrazaderas (Clamps)
- `CLAMP`, `CLAMP1`, `CLAMP2`, `CLAMP6`, `CLAMP_A`, `CLAMP_Q`, `CLAMP_DISC`, `CLAMP_DISC_S`
- `AQMRISER_PLATE_CLAMP` - Plate clamp variant
- Patrón: CLAMP* = Clamping components

#### Troqueles/Punzones (Dies/Punches)
- `DS6`, `DS7` - Die structures (múltiples variantes: D, F, FF, FFF, FFFX, FFX, FX, F_F)
- `EB1`, `EB2`, `EB3`, `EB4`, `EB6` - Electrode bushings
- Patrón: DS*, EB* = Die/punch components

#### Electrodos EDM
- `DATE_KE`, `DATE_KN`, `DATE_KN_1`
- Patrón: DATE_* = EDM electrodes

#### Anti-Rotación
- `ANTI_ROTATION_HEADED`
- `ANTI_ROTATION_HEADLESS`
- `ANTI_ROTATION_TYPE`

### 3. Tablas de Datos Complementarias

#### Velocidades de Corte EDM (paver_edm_speeds.csv)
```
Grueso_mm | Fanuc_Desbaste | Fanuc_Desbaste_2Afin | Agie_Desbaste | Agie_Desbaste_2Afin
10        | 150            | 70                   | 100           | 50
20        | 200            | 90                   | 130           | 65
...
150       | 170            | 80                   | 115           | 45
```
- 16 espesores de cable (10-150mm)
- 4 máquinas: Fanuc Desbaste, Fanuc Afinado, Agie Desbaste, Agie Afinado

#### Materiales de Alambres (matls_*.csv)
```
VISI_ID | GF_ID | Comment
1       | 1     | Latón (Brass LS)
2       | 4     | Latón Suave (Soft Brass LR)
3       | 10    | Latón Duro (Hard Brass LT)
4       | 7     | Tungsteno (Tungsten TW)
5       | 8     | Molibdeno (Molybdenum MO)
```

#### Bases de Materiales Inyección
- FlowFavouriteMaterials.xml: PA66, PBT, ABS
- Códigos: PA66006, PBT0377, ABS0224, ABS0375
- Descripciones: DURETHAN AKV 30, VALOX 830, CYCOLAC CRT3370, etc.

### 4. Estructura Parametrizada

Patrón general: cada builder define 2 funciones Python:
```python
def CreateElement():
    # Crea el elemento parametrizado
    # Parámetros: position, direction, master_elem
    # Retorna tag o -1 si error

def CreateCavity(elem_tag):
    # Crea cavidad asociada (opcional)
    # Retorna tag o 0 si no hay cavidad
```

### 5. Implicaciones para engineering.normalized_components

#### Mapeo Recomendado
```sql
-- Hexagon builder → Paver Code
A_FSHCS1           → FASTENER-M6-001 (Socket Head Cap Screw M6)
A_FLATGUIDE_3      → SPRING-GUID-001 (Flat Guide variant 3)
FWZBUSH5           → BUSHING-GUIDE-001 (Sealed Bushing 5)
CBORE_DRILL        → TOOL-DRILL-001 (Counterbore Drill)
DS6_F              → DIE-STRUCTURE-001 (Die Structure DS6 variant F)
DATE_KE            → EDM-ELECTRODE-001 (EDM Electrode KE)
```

#### Campos Adicionales Sugeridos
- `hexagon_builder_name` NVARCHAR(100) — Nombre del builder (ej: A_FSHCS1)
- `builder_parameters` NVARCHAR(MAX) JSON — Parámetros disponibles (position, direction, etc.)
- `standard_family` VARCHAR(50) — Familia (FASTENER, GUIDE, BUSHING, DRILL, DIE, ELECTRODE)
- `is_parametric` BIT — True si tiene builder en Hexagon

## Recomendación de Arquitectura

### Opción A: Mapping Completo
1. Extraer 3,600 builders de Hexagon
2. Mapear manualmente a códigos Paver por familia (ej: 50 fasteners → 50 FASTENER-* codes)
3. Crear tabla puente: `engineering.hexagon_builder_mapping`
4. Alimentar `normalized_components` con union de mapped + custom components

### Opción B: Lazy Loading
1. Crear tabla `engineering.normalized_components` con `hexagon_builder_name` nullable
2. Cuando se necesita usar un builder, buscar en C:\hexagon
3. Compilar Python builder dinámicamente (vía VISI COM interface)

## Próximos Pasos

1. ✅ Descubierta librería 3,600 builders Hexagon
2. ⏳ **Alimentar IAs locales** con este knowledge (7B, 32B, Vision)
3. ⏳ Decidir Opción A vs B con usuario
4. ⏳ Implementar mapeo y seed de normalized_components
5. ⏳ Integrar endpoints de get-builder-params y validate-component

---

**Conclusión**: Hexagon proporciona infraestructura parametrizada robusta para 3,600+ componentes estandarizados. PaverBD puede aprovechar esto como source of truth para normalized_components, añadiendo:
- Mapeo Paver-specific (códigos cortos, grupos de productos)
- Metadatos de proveedores (supplier alternatives)
- Histórico de precios
- Auditoría (created_by, modified_by, created_at)
