# MC-26: PGO Ranking y Perfil Companero

**Motor de Calculo:** MC-26
**Tribunal:** 4 — RRHH y Factor Humano
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | PGO Ranking Global + Perfil Companero |
| **Vistas SQL** | `rrhh.v_pgo_ranking` (ranking TOP 100) + `rrhh.v_pgo_companero` (perfil individual) |
| **Schema** | `rrhh` |
| **Proposito** | Cuantificar la participacion de cada companero en la cultura PGO (Pasion, Generosidad, Obsesion) mediante un score total que combina reconocimientos recibidos, reconocimientos dados, propuestas Kaizen, ensenanza y badges. Dos vistas complementarias: ranking global y perfil individual con metricas de 90 dias. |

---

## 2. TABLAS FUENTE

### 2.1 rrhh.pgo_recognitions (Reconocimientos entre companeros)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| from_staff_id | uniqueidentifier | NO | Quien da el reconocimiento |
| to_staff_id | uniqueidentifier | NO | Quien lo recibe |
| pillar_id | tinyint | NO | Pilar PGO (1=Pasion, 2=Generosidad, 3=Obsesion) |
| points | int | NO | Puntos del reconocimiento |
| created_at | datetime2(8) | ? | Para filtro 90d en v_pgo_companero |

### 2.2 rrhh.pgo_improvement_proposals (Propuestas Kaizen)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| proposer_id | uniqueidentifier | SI | Quien propone |
| status | varchar(20) | NO | Filtro: 'completed' para ranking |
| points_awarded | int | NO | Puntos obtenidos |

### 2.3 rrhh.pgo_knowledge_shares (Sesiones de ensenanza)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| teacher_id | uniqueidentifier | NO | Quien ensena |
| duration_hours | decimal(5,?) | NO | Horas de ensenanza |

### 2.4 rrhh.staff_badges (Insignias)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| staff_id | uniqueidentifier | NO | Propietario del badge |
| is_active | bit | NO | Filtro: solo activas |

### 2.5 rrhh.iluo_qualifications (para v_pgo_companero)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| staff_id | uniqueidentifier | NO | FK |
| level | char(1) | NO | Nivel ILUO (I/L/U/O) |
| is_active | bit | NO | Filtro |

### 2.6 box00_adn.staff

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, JOIN |
| first_name, last_name | nvarchar(200) | NO | Nombre companero |
| company_id | tinyint | NO | Empresa |
| is_active | bit | NO | Filtro |

---

## 3. FORMULA MOLECULAR — Paso a paso

### Vista 1: `rrhh.v_pgo_ranking` (TOP 100 global)

```sql
SELECT TOP 100
    s.id AS staff_id,
    s.first_name + ' ' + s.last_name AS companero,
    s.company_id,

    -- Score total PGO (5 componentes)
    ISNULL((SELECT SUM(pr.points) FROM rrhh.pgo_recognitions pr
            WHERE pr.to_staff_id = s.id), 0)                           -- Puntos recibidos
  + ISNULL((SELECT COUNT(*) * 5 FROM rrhh.pgo_recognitions pr
            WHERE pr.from_staff_id = s.id), 0)                         -- Bonus por dar (5 pts/reconocimiento)
  + ISNULL((SELECT SUM(ip.points_awarded) FROM rrhh.pgo_improvement_proposals ip
            WHERE ip.proposer_id = s.id), 0)                           -- Puntos Kaizen
  + ISNULL((SELECT CAST(SUM(ks.duration_hours) * 10 AS INT)
            FROM rrhh.pgo_knowledge_shares ks
            WHERE ks.teacher_id = s.id), 0)                            -- 10 pts/hora ensenanza
  + ISNULL((SELECT COUNT(*) * 20 FROM rrhh.staff_badges sb
            WHERE sb.staff_id = s.id AND sb.is_active = 1), 0)        -- 20 pts/badge
    AS pgo_total_score,

    (SELECT COUNT(*) FROM rrhh.staff_badges sb
     WHERE sb.staff_id = s.id AND sb.is_active = 1) AS badges,

    ISNULL((SELECT SUM(ks.duration_hours) FROM rrhh.pgo_knowledge_shares ks
            WHERE ks.teacher_id = s.id), 0) AS hours_teaching,

    (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip
     WHERE ip.proposer_id = s.id AND ip.status = 'completed') AS kaizens_completed

FROM box00_adn.staff s
WHERE s.is_active = 1
ORDER BY pgo_total_score DESC;
```

### Descomposicion del score PGO:

| Componente | Formula | Filosofia |
|---|---|---|
| Puntos recibidos | SUM(points) de reconocimientos recibidos | El companero es valorado |
| Bonus por dar | COUNT(reconocimientos dados) x 5 | La generosidad de reconocer se premia |
| Puntos Kaizen | SUM(points_awarded) de propuestas | Mejora continua |
| Ensenanza | SUM(horas) x 10 | Transmitir conocimiento = maximo PGO |
| Badges | COUNT(badges) x 20 | Logros reconocidos formalmente |

### Vista 2: `rrhh.v_pgo_companero` (Perfil individual)

```sql
SELECT
    s.id AS staff_id,
    s.first_name + ' ' + s.last_name AS companero,
    s.company_id,
    -- Metricas 90 dias
    (SELECT COUNT(*) FROM rrhh.pgo_recognitions pr
     WHERE pr.to_staff_id = s.id
       AND pr.created_at >= DATEADD(DAY, -90, SYSDATETIME())) AS recognitions_received_90d,
    (SELECT COUNT(*) FROM rrhh.pgo_recognitions pr
     WHERE pr.from_staff_id = s.id
       AND pr.created_at >= DATEADD(DAY, -90, SYSDATETIME())) AS recognitions_given_90d,
    -- Metricas globales
    (SELECT ISNULL(SUM(pr.points), 0) FROM rrhh.pgo_recognitions pr
     WHERE pr.to_staff_id = s.id) AS total_points_received,
    (SELECT COUNT(*) FROM rrhh.staff_badges sb
     WHERE sb.staff_id = s.id AND sb.is_active = 1) AS badges_count,
    (SELECT ISNULL(SUM(ks.duration_hours), 0) FROM rrhh.pgo_knowledge_shares ks
     WHERE ks.teacher_id = s.id) AS teaching_hours,
    (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip
     WHERE ip.proposer_id = s.id) AS proposals_total,
    (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip
     WHERE ip.proposer_id = s.id AND ip.status = 'completed') AS proposals_completed,
    (SELECT MAX(iq.level) FROM rrhh.iluo_qualifications iq
     WHERE iq.staff_id = s.id AND iq.is_active = 1) AS max_iluo_level
FROM box00_adn.staff s
WHERE s.is_active = 1;
```

---

## 4. CAMPOS CALCULADOS

### v_pgo_ranking:

| Campo | Tipo | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| staff_id | uniqueidentifier | - | - | ID empleado |
| companero | nvarchar | - | - | Nombre completo |
| **pgo_total_score** | int | puntos | 0-N | **Score PGO total** |
| badges | int | unidades | 0-N | Badges activos |
| hours_teaching | decimal | horas | 0-N | Horas ensenando |
| kaizens_completed | int | unidades | 0-N | Kaizen completados |

### v_pgo_companero:

| Campo | Tipo | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| recognitions_received_90d | int | unidades | 0-N | Reconocimientos recibidos (90d) |
| recognitions_given_90d | int | unidades | 0-N | Reconocimientos dados (90d) |
| total_points_received | int | puntos | 0-N | Puntos totales recibidos |
| badges_count | int | unidades | 0-N | Badges activos |
| teaching_hours | decimal | horas | 0-N | Horas como profesor |
| proposals_total | int | unidades | 0-N | Total propuestas |
| proposals_completed | int | unidades | 0-N | Propuestas completadas |
| max_iluo_level | char(1) | nivel | I/L/U/O | Nivel ILUO maximo |

---

## 5. JOINS Y RELACIONES

```
box00_adn.staff s (base)
    |
    |-- Subconsultas correlacionadas a:
        |-- rrhh.pgo_recognitions (to_staff_id, from_staff_id)
        |-- rrhh.pgo_improvement_proposals (proposer_id)
        |-- rrhh.pgo_knowledge_shares (teacher_id)
        |-- rrhh.staff_badges (staff_id)
        |-- rrhh.iluo_qualifications (staff_id) [solo v_pgo_companero]
```

**Arquitectura:** Todas las metricas se obtienen via subconsultas correlacionadas (no JOINs), lo que permite sumar independientemente sin problemas de multiplicacion de filas.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto en MC-26 |
|---|---|---|
| `TR_pgo_recognition_badge` | rrhh.pgo_recognitions | Auto-asigna badges al alcanzar umbrales de reconocimientos |
| `TR_iluo_qual_auto_badge` | rrhh.iluo_qualifications | Auto-asigna badge al alcanzar nivel 'O' |
| `TR_staff_badges_no_delete` | rrhh.staff_badges | Impide borrar badges (inmutabilidad) |
| `TR_staff_badges_no_update` | rrhh.staff_badges | Impide modificar badges (inmutabilidad) |

---

## 7. DEPENDENCIAS

```
MC-26 (PGO Ranking)
  |
  |-- depende de --> rrhh.pgo_recognitions
  |-- depende de --> rrhh.pgo_improvement_proposals
  |-- depende de --> rrhh.pgo_knowledge_shares
  |-- depende de --> rrhh.staff_badges
  |-- depende de --> MC-27 (ILUO) — nivel maximo en perfil
  |
  |-- alimenta a --> Dashboard RRHH (ranking PGO)
  |-- alimenta a --> Kiosco (perfil companero)
```

---

## 8. EJEMPLO NUMERICO

**Companero "Ana Rodriguez" — 6 meses en el sistema:**

| Componente | Datos | Calculo | Puntos |
|---|---|---|---|
| Reconocimientos recibidos | 8 reconocimientos, SUM(points)=45 | 45 | **45** |
| Bonus por dar | 12 reconocimientos dados | 12 x 5 | **60** |
| Propuestas Kaizen | 3 propuestas, SUM(points_awarded)=35 | 35 | **35** |
| Horas ensenanza | 6.5 horas | 6.5 x 10 = 65 | **65** |
| Badges | 2 badges activos | 2 x 20 | **40** |
| **TOTAL** | | | **245** |

**Interpretacion:** Ana destaca especialmente en generosidad (60 pts por reconocer a otros) y transmision de conocimiento (65 pts por ensenianza). Esto refleja la filosofia PGO: dar es tan importante como recibir.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso en MC-26 |
|---|---|---|---|
| `ix_pgo_rec_to` | pgo_recognitions | NONCLUSTERED | Subconsulta puntos recibidos |
| `ix_pgo_rec_from` | pgo_recognitions | NONCLUSTERED | Subconsulta bonus por dar |
| `ix_pgo_ip_proposer` | pgo_improvement_proposals | NONCLUSTERED | Subconsulta Kaizen |
| `ix_staff_badges_staff` | staff_badges | NONCLUSTERED | Subconsulta badges |
| `pk_staff` | staff | CLUSTERED | Base de datos de personal |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Experto en Psicologia Positiva Industrial** | **#36** | Propietario: diseno de la formula PGO |
| Facilitador de Formacion (L&D) | #22 | Componente de ensenanza |
| Experto en Mejora Continua y MTM | #35 | Componente Kaizen |
| Experto en RRHH | #31 | Gestion de badges y reconocimientos |

**Justificacion:** El Experto #36 diseno el sistema de scoring PGO para que mida el "florecimiento humano" como KPI real. El bonus por dar reconocimientos (5 pts) es un diseno deliberado: la generosidad se premia tanto como el merito recibido.
