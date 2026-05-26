# MC-06: Coste Total Troquel

**Tribunal:** 1 - Costes y Rentabilidad
**Fecha:** 2026-03-25
**Migración origen:** V014 (014_costing_hermes.sql)

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Coste Total Troquel (Motor Hermes) |
| **Vista/SP** | `costing.v_die_total_cost` |
| **Schema** | `costing` |
| **Tipo objeto** | VIEW |
| **Propósito** | Calcular el coste total acumulado de fabricación de cada troquel activo, sumando 3 componentes: mano de obra interna (ISOs), costes externos (subcontratación) y componentes normalizados (BOM valorizado al mejor precio de proveedor). También contabiliza las NCR asociadas al troquel como indicador de calidad. Es la pieza central del Motor Hermes para conocer el coste real de cada troquel. |

---

## 2. TABLAS FUENTE

### 2.1 engineering.dies (tabla base -- troqueles)

| Columna | Tipo SQL | Descripción | Uso en MC-06 |
|---------|----------|-------------|--------------|
| `id` | UNIQUEIDENTIFIER | PK del troquel | JOIN maestro, expuesto como `die_id` |
| `die_number` | VARCHAR | Código del troquel | Expuesto directamente |
| `company_id` | TINYINT | Empresa propietaria | Expuesto directamente |
| `is_active` | BIT | Filtro | WHERE d.is_active = 1 |

### 2.2 nexus.internal_service_orders (ISOs -- órdenes de servicio internas)

| Columna | Tipo SQL | Descripción | Uso en subquery iso_agg |
|---------|----------|-------------|------------------------|
| `related_entity_id` | UNIQUEIDENTIFIER | FK polimórfica al troquel | JOIN con d.id |
| `related_entity_type` | VARCHAR | Tipo de entidad relacionada | WHERE = 'die' |
| `actual_hours` | DECIMAL | Horas reales trabajadas | Multiplicado por chr_rate; SUM total |
| `chr_rate` | DECIMAL | Tarifa hora del operario (CHR) | Multiplicador con actual_hours |
| `material_cost` | DECIMAL | Coste de material de la ISO | SUM directo |
| `total_cost` | DECIMAL | Coste total de la ISO | SUM para total_iso_cost |
| `is_active` | BIT | Filtro | WHERE iso.is_active = 1 |

### 2.3 engineering.external_projects (proyectos externos)

| Columna | Tipo SQL | Descripción | Uso en subquery ext_agg |
|---------|----------|-------------|------------------------|
| `id` | UNIQUEIDENTIFIER | PK del proyecto externo | JOIN con external_project_costs |
| `die_id` | UNIQUEIDENTIFIER | FK al troquel | GROUP BY + JOIN con d.id |
| `is_active` | BIT | Filtro | WHERE ep.is_active = 1 |

### 2.4 engineering.external_project_costs (costes de proyectos externos)

| Columna | Tipo SQL | Descripción | Uso en subquery ext_agg |
|---------|----------|-------------|------------------------|
| `project_id` | UNIQUEIDENTIFIER | FK al proyecto externo | JOIN con external_projects.id |
| `actual_eur` | DECIMAL | Coste real en euros | SUM para external_cost_eur |
| `is_active` | BIT | Filtro | WHERE epc.is_active = 1 |

### 2.5 engineering.die_bom (BOM -- lista de materiales del troquel)

| Columna | Tipo SQL | Descripción | Uso en subquery bom_agg |
|---------|----------|-------------|------------------------|
| `die_id` | UNIQUEIDENTIFIER | FK al troquel | GROUP BY + JOIN con d.id |
| `component_def_id` | UNIQUEIDENTIFIER | FK a la definición del componente | JOIN con component_suppliers |
| `quantity_required` | INT/DECIMAL | Cantidad necesaria del componente | Multiplicador con best_price |
| `is_active` | BIT | Filtro | WHERE bom.is_active = 1 |

### 2.6 master.component_suppliers (proveedores de componentes)

| Columna | Tipo SQL | Descripción | Uso en subquery bom_agg |
|---------|----------|-------------|------------------------|
| `normalized_component_id` | UNIQUEIDENTIFIER | FK al componente normalizado | JOIN con bom.component_def_id |
| `last_price_eur` | DECIMAL | Último precio conocido del proveedor | MIN para best_price_eur |
| `is_active` | BIT | Filtro | WHERE cs.is_active = 1 |

### 2.7 quality.non_conformances (no conformidades)

| Columna | Tipo SQL | Descripción | Uso en subquery ncr_agg |
|---------|----------|-------------|------------------------|
| `die_id` | UNIQUEIDENTIFIER | FK al troquel | GROUP BY + JOIN con d.id |
| (todas) | - | - | COUNT(*) para ncr_count |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: Subquery `iso_agg` -- Coste interno por ISOs

```sql
SELECT
    iso.related_entity_id,
    SUM(iso.actual_hours * iso.chr_rate)  AS total_labor_cost,
    SUM(iso.material_cost)                AS total_material_cost,
    SUM(iso.total_cost)                   AS total_iso_cost,
    SUM(iso.actual_hours)                 AS total_hours
FROM nexus.internal_service_orders iso
WHERE iso.related_entity_type = 'die'
  AND iso.is_active = 1
GROUP BY iso.related_entity_id
```

**Notación:**
```
CosteLabor_interno    = Σ (horas_reales_i × tarifa_CHR_i)
CosteMaterial_interno = Σ (material_cost_i)
CosteISO_total        = Σ (total_cost_i)     [incluye labor + material + overhead]
Horas_internas        = Σ (actual_hours_i)
```

**Nota:** `total_labor_cost` y `total_material_cost` son desglose informativo. El `total_iso_cost` es el campo que se usa en la fórmula final (puede incluir overhead adicional sobre labor+material).

### Paso 2: Subquery `ext_agg` -- Coste externo (subcontratación)

```sql
SELECT
    ep.die_id,
    SUM(epc.actual_eur) AS external_cost_eur
FROM engineering.external_projects ep
JOIN engineering.external_project_costs epc
    ON epc.project_id = ep.id AND epc.is_active = 1
WHERE ep.is_active = 1
GROUP BY ep.die_id
```

**Notación:**
```
CosteExterno = Σ (coste_real_EUR_j)  para cada línea de coste de cada proyecto externo asociado al troquel
```

### Paso 3: Subquery `bom_agg` -- Componentes normalizados (BOM valorizado)

```sql
SELECT
    bom.die_id,
    SUM(ISNULL(cs_best.best_price_eur, 0) * bom.quantity_required) AS normalized_cost_eur
FROM engineering.die_bom bom
LEFT JOIN (
    SELECT cs.normalized_component_id,
           MIN(cs.last_price_eur) AS best_price_eur
    FROM master.component_suppliers cs
    WHERE cs.is_active = 1 AND cs.last_price_eur > 0
    GROUP BY cs.normalized_component_id
) cs_best ON cs_best.normalized_component_id = bom.component_def_id
WHERE bom.is_active = 1
GROUP BY bom.die_id
```

**Notación:**
```
best_price_k = MIN(last_price_eur) entre todos los proveedores activos del componente k

CosteComponentes = Σ (best_price_k × cantidad_requerida_k)
```

**Regla:** Se usa el MEJOR precio (mínimo) entre todos los proveedores activos que tengan precio > 0. Si un componente no tiene proveedor con precio, se valora a 0 (ISNULL fallback).

### Paso 4: Subquery `ncr_agg` -- Conteo de no conformidades

```sql
SELECT
    ncr.die_id,
    COUNT(*) AS ncr_count
FROM quality.non_conformances ncr
WHERE ncr.die_id IS NOT NULL
GROUP BY ncr.die_id
```

### Paso 5: FÓRMULA FINAL -- Coste total troquel

```
die_total_cost_eur = internal_total_cost_eur + external_cost_eur + normalized_components_eur
```

**Notación matemática:**
```
C_troquel = C_ISO + C_externo + C_BOM

         = Σ(total_cost_ISO) + Σ(actual_eur_ext) + Σ(best_price × qty)
```

**Protección de NULLs:** Cada componente usa `ISNULL(..., 0)` para que un troquel sin ISOs, sin proyectos externos o sin BOM tenga coste 0 en ese componente (no NULL).

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado | Descripción |
|-------|----------|--------|----------------|-------------|
| `die_id` | UNIQUEIDENTIFIER | - | - | PK del troquel |
| `die_number` | VARCHAR | - | T-XXXX | Código del troquel |
| `company_id` | TINYINT | - | 10, 20, 30 | Empresa propietaria |
| `internal_labor_cost_eur` | DECIMAL | EUR | 0-50.000 | Σ(horas × CHR) de las ISOs |
| `internal_material_cost_eur` | DECIMAL | EUR | 0-20.000 | Σ(material) de las ISOs |
| `internal_total_cost_eur` | DECIMAL | EUR | 0-70.000 | Σ(total_cost) de las ISOs |
| `internal_hours` | DECIMAL | Horas | 0-2.000 | Horas totales invertidas internamente |
| `external_cost_eur` | DECIMAL | EUR | 0-100.000 | Coste total de subcontratación |
| `normalized_components_eur` | DECIMAL | EUR | 0-30.000 | BOM valorizado a mejor precio |
| `ncr_count` | INT | Unidades | 0-50 | No conformidades asociadas al troquel |
| `die_total_cost_eur` | DECIMAL | EUR | 500-200.000 | **Coste total acumulado del troquel** |

---

## 5. JOINS Y RELACIONES

```sql
FROM engineering.dies d                                      -- TABLA DRIVER (1 fila por troquel)

LEFT JOIN iso_agg                                            -- Subquery correlacionada
    ON iso_agg.related_entity_id = d.id                      -- FK polimórfica (entity_type='die')

LEFT JOIN ext_agg                                            -- Subquery correlacionada
    ON ext_agg.die_id = d.id                                 -- FK directa vía external_projects.die_id

LEFT JOIN bom_agg                                            -- Subquery correlacionada
    ON bom_agg.die_id = d.id                                 -- FK directa vía die_bom.die_id
    -- Internamente: LEFT JOIN cs_best ON normalized_component_id = component_def_id

LEFT JOIN ncr_agg                                            -- Subquery correlacionada
    ON ncr_agg.die_id = d.id                                 -- FK directa

WHERE d.is_active = 1                                        -- Solo troqueles activos
```

**Todos los JOINs son LEFT** porque un troquel puede no tener ISOs, ni proyectos externos, ni BOM, ni NCRs. En esos casos, los ISNULL devuelven 0.

**Relación interna del BOM:**
```
die_bom.component_def_id  →  component_suppliers.normalized_component_id (mejor precio)
```
Esta es una relación lógica (no FK explícita) que busca el proveedor más barato por componente.

---

## 6. TRIGGERS ASOCIADOS

### Triggers que alimentan este motor:

| Trigger | Tabla | Efecto |
|---------|-------|--------|
| Triggers de ISO (completion) | `nexus.internal_service_orders` | Al cerrar una ISO, el total_cost se actualiza y afecta al coste interno del troquel |
| Triggers de quality_flags | `maintenance.quality_flags` | Puede generar NCRs que incrementan ncr_count |

### Triggers que consumen este motor:

| Motor/Vista | Uso del die_total_cost_eur |
|-------------|---------------------------|
| MC-08 (`costing.v_project_profitability`) | Usa `die_total_cost_eur` como coste del proyecto para calcular margen |

---

## 7. DEPENDENCIAS

```
MC-06 (v_die_total_cost)
  ├── engineering.dies                    (maestro de troqueles)
  ├── nexus.internal_service_orders       (ISOs con horas × CHR)
  ├── engineering.external_projects       (proyectos externos)
  │   └── engineering.external_project_costs (costes reales)
  ├── engineering.die_bom                 (lista de materiales)
  │   └── master.component_suppliers      (mejor precio proveedor)
  └── quality.non_conformances            (conteo NCRs)
```

**Dependencias externas:**
- **CHR (Coste Hora Real):** El campo `chr_rate` en las ISOs proviene del sistema RRHH (MC-25). Si la CHR no se actualiza, el coste de labor será incorrecto.
- **Precios proveedores:** El campo `last_price_eur` de `component_suppliers` debe mantenerse actualizado por el módulo de compras.

**Es consumido por:**
- MC-08 (`v_project_profitability`) -- margen = precio_venta - die_total_cost

---

## 8. EJEMPLO NUMERICO

### Escenario: Troquel T-0247, empresa Paver (10)

**ISOs internas (3 órdenes de servicio):**

| ISO | actual_hours | chr_rate | labor_cost | material_cost | total_cost |
|-----|-------------:|---------:|-----------:|--------------:|-----------:|
| ISO-001 | 120.0 | 38.50 | 4.620,00 | 850,00 | 5.470,00 |
| ISO-002 | 85.5 | 38.50 | 3.291,75 | 420,00 | 3.711,75 |
| ISO-003 | 45.0 | 42.00 | 1.890,00 | 180,00 | 2.070,00 |

```
internal_labor_cost_eur    = 4.620 + 3.291,75 + 1.890    = 9.801,75
internal_material_cost_eur = 850 + 420 + 180               = 1.450,00
internal_total_cost_eur    = 5.470 + 3.711,75 + 2.070     = 11.251,75
internal_hours             = 120 + 85,5 + 45               = 250,5
```

**Proyectos externos (1 subcontratación):**

| Proyecto | Línea coste | actual_eur |
|----------|------------|----------:|
| EXT-Tratamiento térmico | Nitruración | 3.200,00 |
| EXT-Tratamiento térmico | Transporte | 180,00 |

```
external_cost_eur = 3.200 + 180 = 3.380,00
```

**BOM valorizado (4 componentes):**

| Componente | qty_required | best_price_eur | subtotal |
|------------|------------:|---------------:|---------:|
| Punzón DIN 9861-A | 4 | 85,00 | 340,00 |
| Matriz rectificada | 2 | 420,00 | 840,00 |
| Muelle DIN 10243 | 8 | 12,50 | 100,00 |
| Casquillo guía | 4 | 35,00 | 140,00 |

```
normalized_components_eur = 340 + 840 + 100 + 140 = 1.420,00
```

**NCRs:**
```
ncr_count = 2
```

**Cálculo final:**

```
die_total_cost_eur = 11.251,75 + 3.380,00 + 1.420,00 = 16.051,75 EUR
```

---

## 9. INDICES CRITICOS

| Índice | Tabla | Columnas | Tipo | Impacto |
|--------|-------|----------|------|---------|
| PK `engineering.dies` | `engineering.dies` | `(id)` | PK Clustered | Tabla driver |
| `ix_iso_entity` (implícito) | `nexus.internal_service_orders` | `(related_entity_type, related_entity_id)` | Compuesto | **Crítico para iso_agg** -- filtra por type='die' |
| `ix_iso_active` (implícito) | `nexus.internal_service_orders` | `(is_active)` | Filtrado | Rendimiento del WHERE |
| PK `engineering.external_projects` | `engineering.external_projects` | `(id)` | PK Clustered | JOIN con costs |
| `ix_extproj_die` (implícito) | `engineering.external_projects` | `(die_id)` | FK | Busca proyectos por troquel |
| `ix_extcost_project` (implícito) | `engineering.external_project_costs` | `(project_id)` | FK | JOIN con projects |
| `ix_bom_die` (implícito) | `engineering.die_bom` | `(die_id)` | FK | Busca BOM por troquel |
| `ix_cs_component` (implícito) | `master.component_suppliers` | `(normalized_component_id)` | FK | Busca proveedores por componente |
| `ix_ncr_die` (implícito) | `quality.non_conformances` | `(die_id)` | FK | Conteo NCRs por troquel |

**Índice más crítico:** El compuesto sobre `internal_service_orders (related_entity_type, related_entity_id)` porque la subquery iso_agg puede manejar miles de ISOs.

---

## 10. EXPERTO RESPONSABLE

| Campo | Valor |
|-------|-------|
| **Experto principal** | #21 Director Financiero |
| **Misión** | "Saber donde esta cada euro" -- necesita conocer el coste real de cada troquel para evaluar la rentabilidad del proyecto |
| **Experto secundario** | #04 Jefe de Taller / Ingeniería |
| **Validación secundaria** | Confirma que las horas reales de las ISOs reflejan el trabajo real invertido en el troquel |
| **Experto terciario** | #11 Compras |
| **Validación terciaria** | Confirma que los precios de component_suppliers están actualizados y que el mejor precio es fiable |
