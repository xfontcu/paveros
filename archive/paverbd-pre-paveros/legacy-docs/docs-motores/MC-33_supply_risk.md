# MC-33: Supply Risk Dashboard

**Motor de Calculo:** MC-33
**Tribunal:** 5 — Calidad y Normativa
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Dashboard de Riesgos de Suministro |
| **Vista SQL** | `supply.v_risk_dashboard` |
| **Schema** | `supply` |
| **Proposito** | Vista de KPIs agregados de riesgo de suministro: riesgos activos totales y criticos, materiales single-source, proveedores no aprobados, y score medio actual. Formato metrica/valor para consumo directo por dashboards. |

---

## 2. TABLAS FUENTE

### 2.1 supply.supply_risk_events

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| status | varchar | NO | Filtro: 'ACTIVE' |
| severity | varchar | NO | Filtro: 'CRITICAL' |

### 2.2 supply.supplier_materials

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| criticality | varchar | NO | Filtro: 'SINGLE_SOURCE' |
| is_active | bit | NO | Filtro |

### 2.3 supply.suppliers

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| is_approved | bit | NO | Filtro: = 0 |
| is_active | bit | NO | Filtro |

### 2.4 supply.supplier_performance

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| period_year | int | NO | Filtro: ano actual |
| period_month | int | NO | Filtro: mes actual |
| overall_score | decimal | ? | AVG para media |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT 'Active Risks' AS metric,
    CAST(COUNT(*) AS NVARCHAR(20)) AS value
FROM supply.supply_risk_events WHERE status = 'ACTIVE'

UNION ALL
SELECT 'Critical Risks',
    CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supply_risk_events WHERE status = 'ACTIVE' AND severity = 'CRITICAL'

UNION ALL
SELECT 'Single Source Materials',
    CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supplier_materials WHERE criticality = 'SINGLE_SOURCE' AND is_active = 1

UNION ALL
SELECT 'Unapproved Suppliers',
    CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.suppliers WHERE is_approved = 0 AND is_active = 1

UNION ALL
SELECT 'Avg Supplier Score',
    CAST(ISNULL(AVG(overall_score), 0) AS NVARCHAR(20))
FROM supply.supplier_performance sp
WHERE sp.period_year = YEAR(GETUTCDATE())
  AND sp.period_month = MONTH(GETUTCDATE());
```

**Formato:** 5 filas fijas (metric, value) como NVARCHAR. Formato KPI puro para dashboards.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| metric | varchar | enum | 5 valores fijos | Nombre de la metrica |
| **value** | nvarchar(20) | variable | 0-N | Valor (como texto) |

### Metricas:

| Metrica | Formula | Significado |
|---|---|---|
| Active Risks | COUNT(risk_events WHERE ACTIVE) | Total riesgos activos |
| Critical Risks | COUNT(risk_events WHERE ACTIVE AND CRITICAL) | Riesgos criticos |
| Single Source Materials | COUNT(materials WHERE SINGLE_SOURCE) | Sin alternativa |
| Unapproved Suppliers | COUNT(suppliers WHERE NOT approved) | Sin homologar |
| Avg Supplier Score | AVG(overall_score) mes actual | Score medio planta |

---

## 5. JOINS Y RELACIONES

No hay JOINs. Cada fila es un COUNT/AVG independiente sobre su tabla. Arquitectura de dashboard KPI puro.

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos.

---

## 7. DEPENDENCIAS

```
MC-33 (Supply Risk)
  |
  |-- depende de --> supply.supply_risk_events
  |-- depende de --> supply.supplier_materials
  |-- depende de --> supply.suppliers
  |-- depende de --> supply.supplier_performance
  |
  |-- complementa --> MC-32 (Supplier Scorecard) — vision agregada
  |-- alimenta a --> Procurement Dashboard (semaforo riesgos)
  |-- alimenta a --> Dome Events (alertas criticas)
```

---

## 8. EJEMPLO NUMERICO

| Metrica | Valor | Semaforo |
|---|---|---|
| Active Risks | 5 | Amarillo |
| Critical Risks | 1 | Rojo |
| Single Source Materials | 4 | Amarillo |
| Unapproved Suppliers | 2 | Amarillo |
| Avg Supplier Score | 78.5 | Verde |

**Interpretacion:** 1 riesgo critico activo requiere accion inmediata. 4 materiales single-source son vulnerabilidad estrategica. Score medio 78.5 es aceptable pero debajo del objetivo 85.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `IX_risk_events_status` | supply_risk_events | NONCLUSTERED | COUNT por status |
| `IX_sm_criticality` | supplier_materials | NONCLUSTERED | COUNT SINGLE_SOURCE |
| `IX_suppliers_tier` | suppliers | NONCLUSTERED | Filtro proveedor |
| `UQ_supplier_perf_period` | supplier_performance | UNIQUE | AVG por periodo |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Analista de Logistica y Cadena de Suministro** | **#9** | Propietario |
| Analista de Negocio | #16 | Definicion KPIs |
| Experto en Ciberseguridad Industrial | #3 | Riesgo proveedor IT |

**Justificacion:** El Experto #9 necesita vision instantanea de los riesgos de suministro. Su obsesion: respeto al tiempo y espacio. Un riesgo no gestionado = linea de produccion parada.
