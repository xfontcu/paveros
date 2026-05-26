# MC-29: FMEA / AMFE Risk (Analisis Modal de Fallos y Efectos)

**Motor de Calculo:** MC-29
**Tribunal:** 5 — Calidad y Normativa
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Resumen de Riesgo FMEA + Matriz de Riesgo AMFE |
| **Vistas SQL** | `quality.v_fmea_risk_summary` + `quality.v_amfe_risk_matrix` |
| **Schema** | `quality` |
| **Proposito** | Doble vista para gestion de riesgos: (1) Resumen por documento FMEA con conteos de prioridad y estado de acciones. (2) Matriz de riesgo AMFE detallada linea a linea con RPN, niveles de riesgo y acciones correctivas. Formula central: RPN = Severidad x Ocurrencia x Deteccion. |

---

## 2. TABLAS FUENTE

### 2.1 quality.fmea_headers (Cabecera FMEA — sistema legacy)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| fmea_id | int | NO | PK |
| fmea_code | nvarchar(60) | NO | Codigo FMEA |
| title | nvarchar(600) | NO | Titulo |
| fmea_type | nvarchar(40) | NO | Tipo (PFMEA/DFMEA) |
| status | nvarchar(40) | NO | Estado documento |

### 2.2 quality.fmea_items (Lineas FMEA)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| item_id | int | NO | PK |
| fmea_id | int | NO | FK a header |
| severity | tinyint | NO | **S**: 1-10 |
| occurrence | tinyint | NO | **O**: 1-10 |
| detection | tinyint | NO | **D**: 1-10 |
| rpn | int | SI | **RPN** = S x O x D (calculado) |
| ap_level | nvarchar(20) | NO | Prioridad: H/M/L |
| recommended_action | nvarchar(1000) | SI | Accion recomendada |
| action_completed_at | datetime2(8) | SI | Fecha completada |

### 2.3 quality.amfe_documents (Cabecera AMFE — sistema actual)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| amfe_code | varchar(30) | NO | Codigo AMFE |
| title | nvarchar(600) | NO | Titulo |
| amfe_type | varchar(20) | NO | Tipo |
| die_id | uniqueidentifier | SI | Troquel asociado |
| product_id | uniqueidentifier | SI | Producto asociado |
| is_active | bit | NO | Filtro |

### 2.4 quality.amfe_lines (Lineas AMFE)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| amfe_id | uniqueidentifier | NO | FK a documento |
| line_number | int | NO | Numero de linea |
| process_step | nvarchar(400) | NO | Paso del proceso |
| potential_failure_mode | nvarchar(1000) | NO | Modo de fallo |
| potential_effect | nvarchar(1000) | NO | Efecto |
| potential_cause | nvarchar(1000) | NO | Causa |
| severity | int | NO | **S**: 1-10 |
| occurrence | int | NO | **O**: 1-10 |
| detection | int | NO | **D**: 1-10 |
| rpn | int | SI | **RPN** (calculado) |
| new_severity | int | SI | S post-accion |
| new_occurrence | int | SI | O post-accion |
| new_detection | int | SI | D post-accion |
| new_rpn | int | SI | RPN post-accion |
| action_responsible_id | uniqueidentifier | SI | FK a staff |
| action_status | varchar(20) | NO | Estado accion |
| is_active | bit | NO | Filtro |

### 2.5 engineering.dies, engineering.products, box00_adn.staff (para v_amfe_risk_matrix)

Usados via LEFT JOIN para contexto (die_number, product_code, nombre responsable).

---

## 3. FORMULA MOLECULAR — Paso a paso

### Vista 1: `quality.v_fmea_risk_summary`

```sql
SELECT
    h.fmea_id, h.fmea_code, h.title, h.fmea_type, h.status,
    COUNT(i.item_id)                                    AS total_items,
    SUM(CASE WHEN i.ap_level = 'H' THEN 1 ELSE 0 END) AS high_priority,
    SUM(CASE WHEN i.ap_level = 'M' THEN 1 ELSE 0 END) AS medium_priority,
    SUM(CASE WHEN i.ap_level = 'L' THEN 1 ELSE 0 END) AS low_priority,
    AVG(CAST(i.rpn AS FLOAT))                           AS avg_rpn,
    MAX(i.rpn)                                          AS max_rpn,
    SUM(CASE WHEN i.action_completed_at IS NOT NULL THEN 1 ELSE 0 END) AS actions_completed,
    SUM(CASE WHEN i.recommended_action IS NOT NULL
              AND i.action_completed_at IS NULL THEN 1 ELSE 0 END) AS actions_pending
FROM quality.fmea_headers h
LEFT JOIN quality.fmea_items i ON h.fmea_id = i.fmea_id
GROUP BY h.fmea_id, h.fmea_code, h.title, h.fmea_type, h.status;
```

### Vista 2: `quality.v_amfe_risk_matrix`

```sql
SELECT
    ad.amfe_code, ad.title AS amfe_title, ad.amfe_type,
    al.line_number, al.process_step,
    al.potential_failure_mode, al.potential_effect, al.potential_cause,
    al.severity, al.occurrence, al.detection, al.rpn,
    al.new_severity, al.new_occurrence, al.new_detection, al.new_rpn,
    al.recommended_action, al.action_status,
    d.die_number, p.internal_code AS product_code,
    CONCAT(r.first_name, ' ', r.last_name) AS accion_responsable,

    -- CLASIFICACION DE RIESGO POR RPN
    CASE
        WHEN al.rpn >= 200 THEN 'critico'
        WHEN al.rpn >= 100 THEN 'alto'
        WHEN al.rpn >= 50  THEN 'medio'
        ELSE 'bajo'
    END AS risk_level

FROM quality.amfe_lines al
JOIN quality.amfe_documents ad ON ad.id = al.amfe_id
LEFT JOIN engineering.dies d ON d.id = ad.die_id
LEFT JOIN engineering.products p ON p.id = ad.product_id
LEFT JOIN box00_adn.staff r ON r.id = al.action_responsible_id
WHERE al.is_active = 1 AND ad.is_active = 1;
```

### Formula RPN:

```
RPN = Severity (1-10) x Occurrence (1-10) x Detection (1-10)

Rango: 1 a 1000

Tabla de niveles:
  >= 200 : CRITICO (accion inmediata)
  >= 100 : ALTO (plan de accion requerido)
  >=  50 : MEDIO (monitorizar)
  <   50 : BAJO (aceptable)
```

---

## 4. CAMPOS CALCULADOS

### v_fmea_risk_summary:

| Campo | Tipo | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| total_items | int | unidades | 0-N | Lineas en el FMEA |
| high_priority | int | unidades | 0-N | Items con AP = H |
| medium_priority | int | unidades | 0-N | Items con AP = M |
| low_priority | int | unidades | 0-N | Items con AP = L |
| **avg_rpn** | float | indice | 1-1000 | RPN medio |
| **max_rpn** | int | indice | 1-1000 | RPN maximo |
| actions_completed | int | unidades | 0-N | Acciones completadas |
| actions_pending | int | unidades | 0-N | Acciones pendientes |

### v_amfe_risk_matrix:

| Campo | Tipo | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| severity | int | escala | 1-10 | Gravedad del efecto |
| occurrence | int | escala | 1-10 | Probabilidad de causa |
| detection | int | escala | 1-10 | Dificultad de deteccion |
| **rpn** | int | indice | 1-1000 | S x O x D original |
| new_rpn | int | indice | 1-1000 | S x O x D post-accion |
| **risk_level** | varchar | enum | critico/alto/medio/bajo | Nivel de riesgo |

---

## 5. JOINS Y RELACIONES

### v_fmea_risk_summary:
```
quality.fmea_headers h
    |-- LEFT JOIN quality.fmea_items i ON h.fmea_id = i.fmea_id
    GROUP BY h.fmea_id, ...
```

### v_amfe_risk_matrix:
```
quality.amfe_lines al
    |-- JOIN quality.amfe_documents ad ON ad.id = al.amfe_id
    |-- LEFT JOIN engineering.dies d ON d.id = ad.die_id
    |-- LEFT JOIN engineering.products p ON p.id = ad.product_id
    |-- LEFT JOIN box00_adn.staff r ON r.id = al.action_responsible_id
```

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos. Los RPN se calculan como columnas computadas o se insertan via API.

---

## 7. DEPENDENCIAS

```
MC-29 (FMEA Risk)
  |
  |-- depende de --> quality.fmea_headers + fmea_items (legacy)
  |-- depende de --> quality.amfe_documents + amfe_lines (actual)
  |-- depende de --> engineering.dies, engineering.products (contexto)
  |
  |-- alimenta a --> MC-30 (Automotive Readiness) — DFMEA/PFMEA status
  |-- alimenta a --> PPAP elements e04 (DFMEA) y e06 (PFMEA)
  |-- alimenta a --> 8D Reports (causa raiz)
```

---

## 8. EJEMPLO NUMERICO

### Linea AMFE para estampacion pieza A:

| Campo | Valor |
|---|---|
| Proceso | Corte progresivo, estacion 3 |
| Modo de fallo | Rebaba excesiva en borde |
| Efecto | Rechazo cliente, riesgo de corte |
| Causa | Desgaste punzon > limite |
| Severity | 8 (efecto grave) |
| Occurrence | 4 (moderada) |
| Detection | 6 (inspeccion visual) |

**RPN = 8 x 4 x 6 = 192** -> risk_level = 'alto' (< 200 pero >= 100)

**Post-accion (sensor de desgaste + inspeccion automatica):**
- new_severity = 8, new_occurrence = 2, new_detection = 3
- **new_RPN = 8 x 2 x 3 = 48** -> 'bajo'

**Reduccion RPN: 75%** (de 192 a 48)

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `PK__fmea_hea__E8E2958FDA7C1193` | fmea_headers | CLUSTERED | Base summary |
| `IX_fmea_items_fmea` | fmea_items | NONCLUSTERED | JOIN header->items |
| `IX_fmea_items_rpn` | fmea_items | NONCLUSTERED | Filtro/orden por RPN |
| `pk_amfe_docs` | amfe_documents | CLUSTERED | Base matrix |
| `ix_al_amfe` | amfe_lines | NONCLUSTERED | JOIN doc->lines |
| `ix_al_rpn` | amfe_lines | NONCLUSTERED | Filtro/orden por RPN |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Consultor de Calidad (IATF 16949)** | **#8** | Propietario: metodologia FMEA |
| Experto en Gestion de Calidad Automotriz | #24 | Requisitos cliente |
| Ingeniero de Procesos de Estampacion | #13 | Modos de fallo especificos |
| Experto VDA 6.3 | #43 | Auditorias de proceso |

**Justificacion:** El Experto #8 asegura que cada AMFE sea evidencia irrefutable de gestion de riesgos. Su obsesion: "un dato incompleto es una pieza defectuosa".
