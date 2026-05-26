# MC-27: ILUO Resumen por Empleado y Fase

**Motor de Calculo:** MC-27
**Tribunal:** 4 — RRHH y Factor Humano
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Resumen ILUO por Empleado y Fase de Fabricacion |
| **Vista SQL** | `rrhh.v_staff_iluo_phase_summary` |
| **Schema** | `rrhh` |
| **Proposito** | Mostrar la matriz de cualificaciones ILUO de cada empleado activo por tipo de fase de fabricacion. Calcula si el nivel actual es suficiente respecto al requerido y detecta certificaciones expiradas. Es la base del "gate" ILUO que impide asignar operarios no cualificados a fases criticas. |

**Sistema ILUO:**
- **I** = Instruction (en formacion, necesita supervision)
- **L** = Learner (aprendiz, puede trabajar con apoyo)
- **U** = User (usuario autonomo)
- **O** = Optimizer (experto, puede formar a otros)

---

## 2. TABLAS FUENTE

### 2.1 rrhh.iluo_qualifications

| Columna | Tipo | Nullable | Uso en MC-27 |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| staff_id | uniqueidentifier | NO | FK a staff |
| phase_type_id | uniqueidentifier | NO | FK a tipo de fase |
| level | char(1) | NO | **Nivel actual**: I/L/U/O |
| required_level | char(1) | SI | **Nivel requerido** |
| certified_at | date | NO | Fecha certificacion |
| expiry_date | date | SI | Fecha expiracion (puede ser NULL = sin expiracion) |
| is_active | bit | NO | Filtro |

### 2.2 box00_adn.staff

| Columna | Tipo | Nullable | Uso en MC-27 |
|---|---|---|---|
| id | uniqueidentifier | NO | JOIN |
| first_name, last_name | nvarchar(200) | NO | Nombre |
| company_id | tinyint | NO | Empresa |
| is_active | bit | NO | Filtro |

### 2.3 master.manufacturing_phase_types

| Columna | Tipo | Nullable | Uso en MC-27 |
|---|---|---|---|
| id | uniqueidentifier | NO | JOIN con phase_type_id |
| code | varchar(30) | NO | Codigo fase (ej: WIRE_EDM) |
| name | nvarchar(200) | NO | Nombre fase (ej: Electroerosion hilo) |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    iq.staff_id,
    s.first_name + ' ' + s.last_name AS staff_name,
    s.company_id,
    iq.phase_type_id,
    pt.name AS phase_name,
    pt.code AS phase_code,
    iq.level AS iluo_level,
    iq.required_level,

    -- CALCULO DE SUFICIENCIA
    CASE
        WHEN iq.required_level IS NULL THEN 1          -- Sin requisito = suficiente
        WHEN iq.level = 'O' THEN 1                     -- Optimizer siempre suficiente
        WHEN iq.level = 'U' AND iq.required_level IN ('I','L','U') THEN 1
        WHEN iq.level = 'L' AND iq.required_level IN ('I','L') THEN 1
        WHEN iq.level = 'I' AND iq.required_level = 'I' THEN 1
        ELSE 0                                          -- Insuficiente
    END AS is_sufficient,

    iq.certified_at,
    iq.expiry_date,

    -- DETECCION DE EXPIRACION
    CASE
        WHEN iq.expiry_date IS NOT NULL
         AND iq.expiry_date < CAST(SYSDATETIME() AS DATE)
        THEN 1 ELSE 0
    END AS is_expired,

    iq.created_at,
    iq.modified_at

FROM rrhh.iluo_qualifications iq
INNER JOIN box00_adn.staff s ON s.id = iq.staff_id
INNER JOIN master.manufacturing_phase_types pt ON pt.id = iq.phase_type_id
WHERE iq.is_active = 1 AND s.is_active = 1;
```

### Logica de suficiencia (jerarquia ILUO):

```
O > U > L > I

Orden de jerarquia: O (4) > U (3) > L (2) > I (1)

is_sufficient = 1 cuando nivel_actual >= nivel_requerido
```

| Nivel actual | Requerido I | Requerido L | Requerido U | Requerido O | Sin req. |
|---|---|---|---|---|---|
| I | OK | INSUF | INSUF | INSUF | OK |
| L | OK | OK | INSUF | INSUF | OK |
| U | OK | OK | OK | INSUF | OK |
| O | OK | OK | OK | OK | OK |

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| staff_id | uniqueidentifier | - | - | FK empleado |
| staff_name | nvarchar | - | - | Nombre completo |
| company_id | tinyint | - | 1-9 | Empresa |
| phase_type_id | uniqueidentifier | - | - | FK tipo fase |
| phase_name | nvarchar(200) | - | - | Nombre de la fase |
| phase_code | varchar(30) | - | - | Codigo fase |
| iluo_level | char(1) | nivel | I/L/U/O | Nivel actual |
| required_level | char(1) | nivel | I/L/U/O/NULL | Nivel requerido |
| **is_sufficient** | int | bool | 0/1 | **Cumple requisito** |
| certified_at | date | fecha | - | Fecha certificacion |
| expiry_date | date | fecha | - | Fecha expiracion |
| **is_expired** | int | bool | 0/1 | **Certificacion expirada** |

---

## 5. JOINS Y RELACIONES

```
rrhh.iluo_qualifications iq
    |
    |-- INNER JOIN box00_adn.staff s ON s.id = iq.staff_id
    |-- INNER JOIN master.manufacturing_phase_types pt ON pt.id = iq.phase_type_id
```

**Filtros:** `iq.is_active = 1 AND s.is_active = 1` — solo cualificaciones y personal activos.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto en MC-27 |
|---|---|---|
| `TR_iluo_qual_auto_badge` | rrhh.iluo_qualifications | Al alcanzar nivel 'O', se auto-asigna badge 'ILUO Master' |
| `TR_staff_assignments_validate` | rrhh.staff_assignments | Valida que la asignacion cumple requisito ILUO |

**Interaccion con quality_flags:** Cuando un operario intenta hacer checkout de una fase sin nivel ILUO suficiente, el sistema genera un quality_flag tipo `iluo_gate` de severidad `warning`.

---

## 7. DEPENDENCIAS

```
MC-27 (ILUO Resumen)
  |
  |-- depende de --> rrhh.iluo_qualifications (certificaciones)
  |-- depende de --> master.manufacturing_phase_types (tipos de fase)
  |-- depende de --> box00_adn.staff (personal activo)
  |
  |-- alimenta a --> MC-26 (PGO Ranking) — max_iluo_level en perfil companero
  |-- alimenta a --> Quality Gate ILUO en checkout de fases
  |-- alimenta a --> Dashboard RRHH (tab ILUO Matrix)
  |-- alimenta a --> Asignacion de operarios a fases
```

---

## 8. EJEMPLO NUMERICO

### Matriz ILUO de "Carlos Fernandez" (3 fases):

| Fase | Codigo | Nivel actual | Requerido | Suficiente? | Expirada? |
|---|---|---|---|---|---|
| Fresado CNC | CNC_MILLING | U | U | 1 (Si) | 0 (No) |
| Electroerosion hilo | WIRE_EDM | L | U | 0 (Insuf.) | 0 (No) |
| Rectificado | GRINDING | O | L | 1 (Si) | 0 (No) |

**Interpretacion:** Carlos no puede ser asignado a Wire EDM (necesita U, tiene L). Si lo intenta, el sistema genera quality_flag `iluo_gate`. Necesita formacion adicional (pasar de L a U) antes de operar autonomamente en esa fase.

### Caso de expiracion:

| Fase | Certificado | Expira | Hoy (2026-03-25) | is_expired |
|---|---|---|---|---|
| Ajuste de prensa | 2024-06-15 | 2026-03-01 | 2026-03-25 | **1 (Expirada)** |

**Accion:** Carlos debe recertificarse en ajuste de prensa antes de poder operar.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso en MC-27 |
|---|---|---|---|
| `UQ_iluo_qual_staff_phase` | iluo_qualifications | UNIQUE | Unicidad staff + fase |
| `IX_iluo_qual_staff_active` | iluo_qualifications | NONCLUSTERED | Filtro staff activo |
| `IX_iluo_qual_phase_type` | iluo_qualifications | NONCLUSTERED | JOIN con phase_types |
| `pk_staff` | staff | CLUSTERED | JOIN |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Facilitador de Formacion / L&D** | **#22** | Propietario: programas de capacitacion |
| Experto en RRHH | #31 | Gestion de certificaciones |
| Consultor de Calidad (IATF 16949) | #8 | Requisitos normativos de cualificacion |
| Experto Organizador Industrial | #30 | Definicion de niveles requeridos por fase |

**Justificacion:** El Experto #22 es responsable de que cada companero domine su herramienta. La matriz ILUO es su instrumento principal: detecta brechas de conocimiento y planifica formacion. Democratizar el saber (que el exito dependa de todos, no de unos pocos) es su obsesion PGO.
