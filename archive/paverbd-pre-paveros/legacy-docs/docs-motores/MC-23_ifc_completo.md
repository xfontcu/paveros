# MC-23: Indice de Fatiga Cognitiva Completo (8 Variables)

**Motor de Calculo:** MC-23
**Tribunal:** 4 — RRHH y Factor Humano
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Indice de Fatiga Cognitiva Completo (IFC 8 variables) |
| **Vista SQL** | `rrhh.v_ifc_completo` |
| **Schema** | `rrhh` |
| **Proposito** | Calcular un score de fatiga ponderado 0-100 basado en 8 variables (4 obligatorias + 4 ambientales opcionales), usando registros manuales de fatiga (`fatigue_records`). Complementa MC-22 (automatico) con datos sensoriales y subjetivos. Formula ponderada disenada con input de Expertos #7 (Mto Predictivo) y #6 (PLC/SCADA). |

---

## 2. TABLAS FUENTE

### 2.1 rrhh.fatigue_records

| Columna | Tipo | Nullable | Uso en MC-23 |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, salida |
| staff_id | uniqueidentifier | NO | FK a staff, salida |
| record_date | date | NO | Salida: fecha del registro |
| shift | varchar(10) | SI | Salida: turno (morning/afternoon/night) |
| cognitive_load | int | NO | **Variable 1**: carga cognitiva (0-10) |
| physical_load | int | SI | **Variable 2**: carga fisica (0-10) |
| hours_worked | decimal(5,?) | SI | **Variable 3**: horas trabajadas ese dia |
| consecutive_days | int | SI | **Variable 4**: dias consecutivos |
| ambient_noise_db | decimal(5,?) | SI | **Variable 5**: ruido ambiental (dB) |
| ambient_temp_c | decimal(5,?) | SI | **Variable 6**: temperatura ambiental (C) |
| hydration_level | int | SI | **Variable 7**: nivel hidratacion (0-10) |
| commute_distance_km | decimal(5,?) | SI | **Variable 8**: distancia desplazamiento (km) |

### 2.2 box00_adn.staff

| Columna | Tipo | Nullable | Uso en MC-23 |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, JOIN con staff_id |
| employee_code | varchar(20) | NO | Salida |
| first_name | nvarchar(200) | NO | Salida: nombre completo |
| last_name | nvarchar(200) | NO | Salida: nombre completo |

---

## 3. FORMULA MOLECULAR — Paso a paso

### No usa CTEs. SELECT directo con formula ponderada.

```sql
SELECT
    fr.id, fr.staff_id, s.employee_code,
    s.first_name + N' ' + s.last_name AS nombre_completo,
    fr.record_date, fr.shift,

    -- 8 variables base
    fr.cognitive_load, fr.physical_load, fr.hours_worked,
    fr.consecutive_days, fr.ambient_noise_db, fr.ambient_temp_c,
    fr.hydration_level, fr.commute_distance_km,

    -- IFC Score ponderado 0-100
    CAST(
        (fr.cognitive_load * 2.5)                                    -- V1: 0-25 pts
      + (fr.physical_load * 2.0)                                     -- V2: 0-20 pts
      + (CASE WHEN fr.hours_worked > 8
              THEN LEAST((fr.hours_worked - 8) * 5, 15)
              ELSE 0 END)                                            -- V3: 0-15 pts
      + (CASE WHEN fr.consecutive_days > 5
              THEN LEAST((fr.consecutive_days - 5) * 3, 15)
              ELSE 0 END)                                            -- V4: 0-15 pts
      + ISNULL(CASE WHEN fr.ambient_noise_db > 80
                    THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8)
                    ELSE 0 END, 0)                                   -- V5: 0-8 pts
      + ISNULL(CASE WHEN fr.ambient_temp_c > 30
                    THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                    WHEN fr.ambient_temp_c < 10
                    THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7)
                    ELSE 0 END, 0)                                   -- V6: 0-7 pts
      + ISNULL(CASE WHEN fr.hydration_level < 5
                    THEN (5 - fr.hydration_level) * 1.0
                    ELSE 0 END, 0)                                   -- V7: 0-5 pts
      + ISNULL(CASE WHEN fr.commute_distance_km > 30
                    THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5)
                    ELSE 0 END, 0)                                   -- V8: 0-5 pts
    AS DECIMAL(5,2)) AS ifc_score,

    -- Risk level
    CASE
        WHEN ifc_score >= 70 THEN 'critical'
        WHEN ifc_score >= 50 THEN 'high'
        WHEN ifc_score >= 30 THEN 'elevated'
        ELSE 'normal'
    END AS ifc_risk_level,

    -- Sensores activos (de 8 posibles)
    4 + CASE WHEN fr.ambient_noise_db IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.ambient_temp_c IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.hydration_level IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.commute_distance_km IS NOT NULL THEN 1 ELSE 0 END
    AS sensors_active

FROM rrhh.fatigue_records fr
INNER JOIN box00_adn.staff s ON fr.staff_id = s.id;
```

### Tabla de pesos y umbrales (8 variables):

| # | Variable | Peso | Umbral inicio | Factor | Techo | Observaciones |
|---|---|---|---|---|---|---|
| V1 | cognitive_load | 25% | 0 (lineal) | x 2.5 | 25 pts | Escala 0-10, directa |
| V2 | physical_load | 20% | 0 (lineal) | x 2.0 | 20 pts | Escala 0-10, directa |
| V3 | hours_worked | 15% | > 8h | x 5.0 pts/h extra | 15 pts | Solo horas extra |
| V4 | consecutive_days | 15% | > 5 dias | x 3.0 pts/dia | 15 pts | Solo dias extra |
| V5 | ambient_noise_db | 8% | > 80 dB | x 0.2 pts/dB | 8 pts | Opcional (sensor) |
| V6 | ambient_temp_c | 7% | > 30C o < 10C | x 0.7 pts/C | 7 pts | Bidireccional (frio y calor) |
| V7 | hydration_level | 5% | < 5 | x 1.0 pts/nivel | 5 pts | Invertida (menos hidratacion = mas fatiga) |
| V8 | commute_distance_km | 5% | > 30 km | x 0.1 pts/km | 5 pts | Opcional |

**Score maximo teorico: 25 + 20 + 15 + 15 + 8 + 7 + 5 + 5 = 100 puntos.**

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| id | uniqueidentifier | - | - | PK del registro fatigue |
| staff_id | uniqueidentifier | - | - | FK empleado |
| employee_code | varchar(20) | - | - | Codigo empleado |
| nombre_completo | nvarchar(400) | - | - | Nombre + Apellido |
| record_date | date | fecha | - | Dia del registro |
| shift | varchar(10) | enum | morning/afternoon/night | Turno |
| cognitive_load | int | escala | 0-10 | Carga cognitiva declarada |
| physical_load | int | escala | 0-10 | Carga fisica declarada |
| hours_worked | decimal | horas | 0-24 | Horas trabajadas |
| consecutive_days | int | dias | 0-N | Dias consecutivos |
| ambient_noise_db | decimal | dB | 40-120 | Ruido ambiental (opcional) |
| ambient_temp_c | decimal | Celsius | -10 a 50 | Temperatura (opcional) |
| hydration_level | int | escala | 0-10 | Hidratacion (opcional) |
| commute_distance_km | decimal | km | 0-200 | Distancia domicilio (opcional) |
| **ifc_score** | decimal(5,2) | puntos | 0.00-100.00 | **Score IFC ponderado** |
| **ifc_risk_level** | varchar(10) | enum | normal/elevated/high/critical | **Nivel de riesgo** |
| **sensors_active** | int | unidades | 4-8 | Numero de variables con dato |

---

## 5. JOINS Y RELACIONES

```
rrhh.fatigue_records fr
    |
    |-- INNER JOIN box00_adn.staff s
            ON fr.staff_id = s.id
```

**Tipo:** INNER JOIN (solo registros con empleado valido). No hay LEFT JOINs — si no hay registro de fatiga, no aparece fila.

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directamente sobre `fatigue_records` ni sobre la vista.

Los registros se crean via:
- Registro manual por encargado de turno (formulario RRHH Dashboard)
- Importacion automatica desde sensores IoT (futuro)

---

## 7. DEPENDENCIAS

```
MC-23 (IFC Completo)
  |
  |-- depende de --> rrhh.fatigue_records (input manual/sensorial)
  |-- depende de --> box00_adn.staff (maestro personal)
  |
  |-- complementa --> MC-22 (Fatiga Automatica) — MC-22 es auto, MC-23 con datos manuales
  |-- alimenta a --> Dashboard RRHH (tab IFC)
  |-- alimenta a --> Kiosco (banner fatiga)
```

---

## 8. EJEMPLO NUMERICO

### Operario turno noche con todos los sensores activos:

**Datos:**
- cognitive_load = 8, physical_load = 7
- hours_worked = 11, consecutive_days = 7
- ambient_noise_db = 92, ambient_temp_c = 35
- hydration_level = 3, commute_distance_km = 45

| Variable | Calculo | Puntos |
|---|---|---|
| V1 Cognitiva | 8 * 2.5 | **20.00** |
| V2 Fisica | 7 * 2.0 | **14.00** |
| V3 Horas | LEAST((11-8)*5, 15) = LEAST(15, 15) | **15.00** |
| V4 Consecutivos | LEAST((7-5)*3, 15) = LEAST(6, 15) | **6.00** |
| V5 Ruido | LEAST((92-80)*0.2, 8) = LEAST(2.4, 8) | **2.40** |
| V6 Temperatura | LEAST((35-30)*0.7, 7) = LEAST(3.5, 7) | **3.50** |
| V7 Hidratacion | (5-3)*1.0 | **2.00** |
| V8 Desplazamiento | LEAST((45-30)*0.1, 5) = LEAST(1.5, 5) | **1.50** |
| **TOTAL** | | **64.40** |

**Resultado:** `ifc_score = 64.40`, `ifc_risk_level = 'high'`, `sensors_active = 8`

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso en MC-23 |
|---|---|---|---|
| `PK__fatigue___3213E83F79C88D26` | fatigue_records | CLUSTERED | Scan base |
| `UQ__fatigue___504E7C40EE98342C` | fatigue_records | UNIQUE | Unicidad staff_id + record_date |
| `IX_fatigue_records_registered_by` | fatigue_records | NONCLUSTERED | Filtro por quien registro |
| `pk_staff` | staff | CLUSTERED | JOIN por id |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Experto en Psicologia Positiva Industrial** | **#36** | Propietario principal — diseno de formula ponderada |
| Experto en RRHH | #31 | Co-propietario: gestion del dato humano |
| Ingeniero de Sistemas PLC/SCADA | #6 | Variables ambientales (ruido, temperatura) |
| Especialista en Mantenimiento Predictivo | #7 | Validacion de umbrales sensoriales |

**Justificacion:** El Experto #36 diseno la formula ponderada integrando variables de bienestar, motivacion y carga. Los pesos reflejan el impacto relativo en el "estado de flow" del operario.
