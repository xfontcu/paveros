# MC-32: Supplier Scorecard (Cuadro de Mando Proveedores)

**Motor de Calculo:** MC-32
**Tribunal:** 5 — Calidad y Normativa
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Cuadro de Mando de Proveedores |
| **Vista SQL** | `supply.v_supplier_scorecard` |
| **Schema** | `supply` |
| **Proposito** | Vista consolidada de cada proveedor con su score mas reciente, OTD (On-Time Delivery), PPM (calidad), riesgos activos, materiales single-source y scores ESG/geografico/financiero. Base para decisiones Kraljic y evaluacion de supply chain. |

---

## 2. TABLAS FUENTE

### 2.1 supply.suppliers

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| supplier_id | uniqueidentifier | NO | PK |
| supplier_code | varchar | NO | Codigo |
| name | nvarchar | NO | Nombre |
| tier_level | int | NO | Nivel Tier (1/2/3) |
| country_code | varchar | NO | Pais |
| geographic_risk | varchar | NO | Riesgo geografico |
| financial_risk | varchar | NO | Riesgo financiero |
| esg_score | decimal | SI | Score ESG |
| is_approved | bit | NO | Aprobado? |
| is_active | bit | NO | Filtro |

### 2.2 supply.supplier_performance (Rendimiento mensual)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| supplier_id | uniqueidentifier | NO | FK |
| period_year | int | NO | Ano |
| period_month | int | NO | Mes |
| overall_score | decimal | ? | Score global |
| on_time_delivery_pct | decimal | ? | OTD % |
| quality_ppm | decimal | ? | PPM calidad |

### 2.3 supply.supplier_materials

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| supplier_id | uniqueidentifier | NO | FK |
| criticality | varchar | NO | SINGLE_SOURCE / dual / multiple |
| is_active | bit | NO | Filtro |

### 2.4 supply.supply_risk_events

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| supplier_id | uniqueidentifier | NO | FK |
| status | varchar | NO | Filtro: 'ACTIVE' |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    s.supplier_id, s.supplier_code, s.name,
    s.tier_level, s.country_code,
    s.geographic_risk, s.financial_risk, s.esg_score, s.is_approved,

    -- Ultimo rendimiento (OUTER APPLY TOP 1 por fecha desc)
    p.overall_score   AS latest_score,
    p.on_time_delivery_pct AS latest_otd,
    p.quality_ppm     AS latest_ppm,

    -- Conteos via subconsultas correlacionadas
    (SELECT COUNT(*) FROM supply.supplier_materials sm
     WHERE sm.supplier_id = s.supplier_id AND sm.is_active = 1) AS active_materials,

    (SELECT COUNT(*) FROM supply.supply_risk_events re
     WHERE re.supplier_id = s.supplier_id AND re.status = 'ACTIVE') AS active_risks,

    (SELECT COUNT(*) FROM supply.supplier_materials sm
     WHERE sm.supplier_id = s.supplier_id
       AND sm.criticality = 'SINGLE_SOURCE') AS single_source_materials

FROM supply.suppliers s
OUTER APPLY (
    SELECT TOP 1 overall_score, on_time_delivery_pct, quality_ppm
    FROM supply.supplier_performance p
    WHERE p.supplier_id = s.supplier_id
    ORDER BY p.period_year DESC, p.period_month DESC
) p
WHERE s.is_active = 1;
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| supplier_id | uniqueidentifier | - | - | PK proveedor |
| supplier_code | varchar | - | - | Codigo |
| name | nvarchar | - | - | Nombre |
| tier_level | int | nivel | 1-3 | Tier (1=directo) |
| geographic_risk | varchar | enum | low/medium/high | Riesgo pais |
| financial_risk | varchar | enum | low/medium/high | Riesgo financiero |
| esg_score | decimal | puntos | 0-100 | Score ESG |
| is_approved | bit | bool | 0/1 | Homologado |
| **latest_score** | decimal | puntos | 0-100 | Score rendimiento actual |
| **latest_otd** | decimal | % | 0-100 | OTD actual |
| **latest_ppm** | decimal | ppm | 0-1M | Calidad PPM actual |
| **active_materials** | int | unidades | 0-N | Materiales activos |
| **active_risks** | int | unidades | 0-N | Riesgos activos |
| **single_source_materials** | int | unidades | 0-N | Materiales sin alternativa |

---

## 5. JOINS Y RELACIONES

```
supply.suppliers s (base, WHERE is_active = 1)
    |
    |-- OUTER APPLY (TOP 1 supplier_performance ORDER BY year DESC, month DESC)
    |
    |-- Subconsultas correlacionadas:
        |-- supply.supplier_materials (active_materials, single_source)
        |-- supply.supply_risk_events (active_risks)
```

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos sobre las tablas supply.

---

## 7. DEPENDENCIAS

```
MC-32 (Supplier Scorecard)
  |
  |-- depende de --> supply.suppliers (maestro proveedores)
  |-- depende de --> supply.supplier_performance (rendimiento mensual)
  |-- depende de --> supply.supplier_materials (materiales)
  |-- depende de --> supply.supply_risk_events (riesgos)
  |
  |-- alimenta a --> MC-33 (Supply Risk Dashboard)
  |-- alimenta a --> Procurement Dashboard
  |-- alimenta a --> Matriz Kraljic
```

---

## 8. EJEMPLO NUMERICO

| Proveedor | Score | OTD | PPM | Materiales | Risks | Single Source |
|---|---|---|---|---|---|---|
| ACEROS DEL NORTE | 85.2 | 96.5% | 120 | 5 | 0 | 1 |
| TRATAMIENTOS XYZ | 62.0 | 82.3% | 890 | 3 | 2 | 0 |
| COMPONENTES ABC | 91.8 | 99.1% | 45 | 8 | 0 | 3 |

**Alerta:** COMPONENTES ABC tiene 3 materiales single-source. Aunque su rendimiento es excelente (91.8, OTD 99.1%), la dependencia de fuente unica es un riesgo estrategico.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `PK__supplier__6EE594E8DE3E6D1B` | suppliers | CLUSTERED | Base |
| `UQ_supplier_perf_period` | supplier_performance | UNIQUE | OUTER APPLY unicidad |
| `IX_sm_supplier` | supplier_materials | NONCLUSTERED | Subconsulta materiales |
| `IX_sm_criticality` | supplier_materials | NONCLUSTERED | Filtro SINGLE_SOURCE |
| `IX_risk_events_supplier` | supply_risk_events | NONCLUSTERED | Subconsulta riesgos |
| `IX_risk_events_status` | supply_risk_events | NONCLUSTERED | Filtro ACTIVE |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Analista de Logistica y Cadena de Suministro** | **#9** | Propietario: gestion supply chain |
| Analista de Negocio | #16 | KPIs estrategicos |
| Experto en Sostenibilidad Industrial | #17 | Score ESG |

**Justificacion:** El Experto #9 integra el flujo fisico y digital de la cadena de suministro. Su obsesion: el carretillero nunca pierde un segundo buscando material. El scorecard es su herramienta para garantizar proveedores fiables.
