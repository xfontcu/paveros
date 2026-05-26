# MC-30: Automotive Readiness (Preparacion Automotriz)

**Motor de Calculo:** MC-30
**Tribunal:** 5 — Calidad y Normativa
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Indice de Preparacion Automotriz |
| **Vista SQL** | `quality.v_automotive_readiness` |
| **Schema** | `quality` |
| **Proposito** | Dashboard de semaforo para las 3 areas criticas de homologacion automotriz: PPAP, MSA y Capability. Muestra conteos de completed/in_progress/issues para cada area. Permite evaluar de un vistazo si la planta esta lista para auditorias de clientes OEM. |

---

## 2. TABLAS FUENTE

### 2.1 quality.ppap_submissions (Entregas PPAP)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| status | varchar(15) | NO | Filtro: 'approved', 'in_preparation', 'submitted', 'rejected' |
| is_active | bit | NO | Filtro |

### 2.2 quality.msa_studies (Estudios MSA)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| verdict | varchar(15) | NO | Filtro: 'acceptable', 'pending', 'unacceptable' |
| is_active | bit | NO | Filtro |

### 2.3 quality.capability_studies (Estudios de capacidad)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| verdict | varchar(15) | NO | Filtro: 'capable', 'pending', 'not_capable' |
| is_active | bit | NO | Filtro |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    'PPAP' AS area,
    (SELECT COUNT(*) FROM quality.ppap_submissions
     WHERE status = 'approved' AND is_active = 1)                    AS completed,
    (SELECT COUNT(*) FROM quality.ppap_submissions
     WHERE status IN ('in_preparation','submitted') AND is_active = 1) AS in_progress,
    (SELECT COUNT(*) FROM quality.ppap_submissions
     WHERE status = 'rejected' AND is_active = 1)                    AS issues

UNION ALL

SELECT 'MSA',
    (SELECT COUNT(*) FROM quality.msa_studies
     WHERE verdict = 'acceptable' AND is_active = 1),
    (SELECT COUNT(*) FROM quality.msa_studies
     WHERE verdict = 'pending' AND is_active = 1),
    (SELECT COUNT(*) FROM quality.msa_studies
     WHERE verdict = 'unacceptable' AND is_active = 1)

UNION ALL

SELECT 'Capability',
    (SELECT COUNT(*) FROM quality.capability_studies
     WHERE verdict = 'capable' AND is_active = 1),
    (SELECT COUNT(*) FROM quality.capability_studies
     WHERE verdict = 'pending' AND is_active = 1),
    (SELECT COUNT(*) FROM quality.capability_studies
     WHERE verdict = 'not_capable' AND is_active = 1);
```

**Estructura:** 3 filas fijas (PPAP, MSA, Capability) usando UNION ALL. Cada fila contiene 3 subconsultas COUNT independientes.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| area | varchar | enum | PPAP/MSA/Capability | Area automotriz |
| **completed** | int | unidades | 0-N | Elementos completados/aprobados |
| **in_progress** | int | unidades | 0-N | Elementos en progreso |
| **issues** | int | unidades | 0-N | Elementos con problemas |

---

## 5. JOINS Y RELACIONES

No hay JOINs. Cada columna es una subconsulta COUNT independiente sobre su tabla respectiva. Arquitectura de dashboard de conteo puro.

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos.

---

## 7. DEPENDENCIAS

```
MC-30 (Automotive Readiness)
  |
  |-- depende de --> quality.ppap_submissions
  |-- depende de --> quality.msa_studies
  |-- depende de --> quality.capability_studies
  |-- depende de (indirectamente) --> MC-28 (SPC) — capability studies
  |-- depende de (indirectamente) --> MC-29 (FMEA) — PPAP elements e04/e06
  |
  |-- alimenta a --> Quality Dashboard (semaforo automotriz)
  |-- alimenta a --> Preparacion pre-auditoria IATF/VDA
```

---

## 8. EJEMPLO NUMERICO

| Area | Completed | In Progress | Issues |
|---|---|---|---|
| PPAP | 12 | 3 | 1 |
| MSA | 8 | 2 | 0 |
| Capability | 15 | 4 | 2 |

**Interpretacion:** 1 PPAP rechazado (requiere accion inmediata), 2 estudios de capacidad no capaces (requieren ajuste de proceso). MSA limpia. La planta tiene 78% de PPAP aprobados, indicador bueno pero con margen de mejora.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `PK` | ppap_submissions | CLUSTERED | COUNT base |
| `PK` | msa_studies | CLUSTERED | COUNT base |
| `PK` | capability_studies | CLUSTERED | COUNT base |

**Nota:** Al ser conteos simples sin filtros complejos, los indices clustered son suficientes.

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Experto en Gestion de Calidad Automotriz** | **#24** | Propietario: satisfaccion cliente |
| Consultor de Calidad IATF 16949 | #8 | Requisitos normativos |
| Experto VDA 6.3 | #43 | Auditorias de proceso |

**Justificacion:** El Experto #24 eleva los estandares mas alla de la normativa. Su obsesion: nunca enviar una pieza con duda. El dashboard de readiness es su instrumento para garantizar que la planta esta siempre lista.
