# Consulta IA-interim 2026-05-20 — Cajas Nexus y Cúpulas Cuánticas

**Solicitante**: Director Xavier Fontcuberta
**Pregunta**: "¿La distribución de las cajas nexus y de las cúpulas cuánticas, cuál es en la base de datos?"
**Responde**: Opus (IA interim) consultando BD directa
**Destino**: corpus de entrenamiento para `paverbd-experts:7b` y futuras IAs locales

## Respuesta breve

- **38 Cajas Nexus** distribuidas en 4 entidades (Grupo Páver + 3 empresas)
- **2 Cúpulas Cuánticas** registradas — ambas de testing, no operativas
- **Inconsistencia detectada**: las 38 cajas referencian 38 `cupula_scope_id` distintos, pero solo 2 existen en `dome_core.cupula_scopes`. FK lógica rota.

## Datos consultados (sqlcmd PaverBD 2026-05-20 15:42)

### Cajas Nexus por entidad y scope

| Entidad | Total cajas | scope=company | scope=department | scope=group |
|---|---|---|---|---|
| Grupo Páver | 1 | — | — | 1 (BOX-GRO-10) |
| Páver (empresa 20) | 17 | 1 (BOX-COM-20) | 16 | — |
| Relem (empresa 30) | 10 | 1 (BOX-COM-30) | 9 | — |
| Fontime (empresa 40) | 10 | 1 (BOX-COM-40) | 9 | — |
| **TOTAL** | **38** | 3 | 34 | 1 |

### Departamentos por empresa (basado en `box_name`)

**Páver (16 cajas dept)**: General, RRHH, Logística, Producción, Comercial, Calidad, Compras, Mantenimiento, Ingeniería, IT/Seguridad, Sostenibilidad, Legal/Compliance, Financiero, Dirección General, I+D+i, Mecanizado.

**Relem (9 cajas dept)**: General, RRHH, Logística, Producción, Comercial, Calidad, Compras, Mantenimiento, Ingeniería.

**Fontime (9 cajas dept)**: General, RRHH, Logística, Producción, Comercial, Calidad, Compras, Mantenimiento, Ingeniería.

→ Coherente con `[[project-paveros-estructura-organizativa]]`: Ingeniería compartida entre las 3 empresas pero materializada como cajas separadas. Páver tiene 7 deptos extra (HQ, áreas estratégicas).

### Cúpulas Cuánticas (`dome_core.cupula_scopes`)

```
id                                       scope_type  scope_id                                 name
B8851F32-CE3C-495E-A9C3-63C1A18CB77E    COMPANY     4C2C8F69-C06A-4E37-B2D1-2660B1941FBB    FINAL_TEST
79C1C324-9D27-4B38-B2C1-FC8CE1A6FAD8    COMPANY     613E1AB5-78FC-4B8C-9840-8522C2221C24    TEST_B1_VALIDATE
```

Ambas creadas el 2026-05-08 (mismo día que assignment ROL24 del Director). Son **testing**, no operativas.

### Inconsistencia BD detectada

```sql
SELECT
  COUNT(DISTINCT b.cupula_scope_id) AS cupulas_referenciadas_en_cajas,  -- 38
  (SELECT COUNT(*) FROM dome_core.cupula_scopes) AS cupulas_en_tabla,    -- 2
  COUNT(CASE WHEN cs.id IS NOT NULL THEN 1 END) AS cajas_con_cupula_valida -- 0
FROM nexus.boxes b
LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id;
```

Resultado: `38 | 2 | 0`. **Las 38 cajas apuntan a UUIDs de cúpulas que no existen en la tabla.**

## Interpretación

- El concepto "Cúpula Cuántica" hoy vive **únicamente como semántica** en `nexus.boxes.box_name` ("Nexus Cúpula Dept X", "Nexus Cúpula Páver", etc.).
- La tabla `dome_core.cupula_scopes` debería ser la entidad formal pero está prácticamente vacía (2 test rows).
- El modelo conceptual define "cúpula → varias cajas" pero está sin implementar:
  - 0 boxes referencian las 2 cúpulas reales
  - 38 boxes referencian UUIDs huérfanos (probablemente generados por NEWID() en algún seed antiguo sin propagar a cupula_scopes)

## Recomendaciones (mini-dictamen Concilio)

- 🧠 **Arquitecto BD**: añadir invariante `INV-CUPULA-FK` que detecta cajas con `cupula_scope_id` sin match en `cupula_scopes`. Hoy daría 38 violations.
- 🔐 **CISO**: si `cupula_scope_id` se usa en RLS (memoria sugiere `cupula_scope_id` en JWT), la FK rota puede afectar políticas de seguridad. Auditar.
- 🧾 **CFO**: decidir con Director: ¿poblar las 38 cúpulas oficialmente, o aceptar el modelo "cúpula = box.name" actual y limpiar columna `cupula_scope_id` de boxes?
- 📚 **DPO/Director Técnico**: documentar la decisión en ADR si se elige uno de los dos caminos.

## Queries de referencia (para IAs locales)

```sql
-- Distribución de cajas Nexus por scope
SELECT scope_type, COUNT(*) FROM nexus.boxes WHERE is_active=1 GROUP BY scope_type;

-- Cajas por entidad (Grupo / Páver / Relem / Fontime)
SELECT
  CASE
    WHEN box_code LIKE 'BOX-GRO%' THEN 'Grupo Páver'
    WHEN box_code LIKE 'BOX-COM-20%' OR box_code LIKE 'BOX-DEP-20%' THEN 'Páver'
    WHEN box_code LIKE 'BOX-COM-30%' OR box_code LIKE 'BOX-DEP-30%' THEN 'Relem'
    WHEN box_code LIKE 'BOX-COM-40%' OR box_code LIKE 'BOX-DEP-40%' THEN 'Fontime'
  END AS entidad,
  COUNT(*) AS cajas
FROM nexus.boxes WHERE is_active=1
GROUP BY ...;

-- Cúpulas oficiales
SELECT name, scope_type, scope_id FROM dome_core.cupula_scopes ORDER BY name;

-- Detectar cajas con cúpula huérfana (FK lógica rota)
SELECT b.box_code, b.cupula_scope_id
FROM nexus.boxes b
LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id
WHERE b.cupula_scope_id IS NOT NULL AND cs.id IS NULL;
```

## Enlaces de corpus

- `[[project-paveros-estructura-organizativa]]` — 3 empresas + Ingeniería compartida
- `[[user-director-credenciales]]` — Director tiene `box_id=BOX-DEP-20-A8EE3DEA` (Ingeniería Páver), `cupula_scope_id=NULL`
- `[[feedback-paveros-vs-paverbd-constitutional]]` — PaverOS ≡ PaverBD
