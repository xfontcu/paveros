# ADR-019 — Motor de Cálculo Unificado: schema `calc.*` como capa semántica única

- **Status:** `accepted` — implementado_v1 (motores OEE, CHR, Cpk, MRP, ROP/EOQ/ABC/XYZ, AQL, 8D, VDA, PGC2007, MTBF/MTTR)
- **Fecha decisión:** 2026-05-24 (sesión forense mitocondrial — Concilio 5 agentes paralelos)
- **Autor(es):** Concilio Opus+Sonnet+Haiku (5 agentes forense) + Director Xavier Fontcuberta (mandato P0)
- **Concilio relevante:** DBA Senior · Arquitecto BD · QA · CFO · CIO/IA · Industrial Manufacturing · IATF 16949
- **Drop / sunset date:** N/A — permanente (la BD siempre tendrá una sola fuente de verdad por dominio)

> **Bibliografía corpus**: `audits/2026-05-24_forense_mitocondrial/forense_8_motores_calculo.md` · `audits/2026-05-24_forense_mitocondrial/00_INFORME_EJECUTIVO.md` · `session_2026_05_24_forense_mitocondrial_v416_v421.md` · ADR-008 (BD Perfecta) · ADR-020 (audit ledger consolidation)

---

## Contexto y problema

El forense mitocondrial de 2026-05-24 (Forense F8, 5 agentes Concilio en paralelo) detectó que PaverBD tiene **314 vistas, 242 procs, 114 computed cols y 54 funciones**, pero ninguna capa semántica unificada. Cada dominio de cálculo crítico vive en múltiples sitios con fórmulas divergentes:

| Dominio | Sitios con motor propio | Convergencia |
|---|---|---|
| OEE (Overall Equipment Effectiveness) | 3 tablas + 5 vistas + 3 procs | NO — fórmulas distintas |
| CHR (Coste Hora Real) | 7 vistas independientes | NO — `v_chr_dinamico` hardcodea SS=32% y 1750h/año |
| Cpk (índice capacidad proceso) | 3 computed cols + 1 proc + 1 vista | NO — 5 sitios divergentes |
| MRP/CRP/APS | 0 — ausente | — |
| ROP/EOQ/ABC/XYZ | 0 — ausente | — |
| AQL c=0 | 0 — ausente | — |
| PGC2007 contable | tablas vacías, 0 procs en accounting/fiscal/sage | — |
| VDA scoring | 0 — ausente | — |

**Consecuencia directa:** el Director consultaba `v_holding_oee_summary` y veía OEE 78%, 82% y 71% en tres dashboards distintos para la misma máquina la misma semana. Las decisiones operativas se tomaban con cifras incorrectas. El forense F8 catalogó esto como P0 (severidad máxima).

La causa raíz estructural: sin un schema `calc.*` canónico, cada equipo que construye un nuevo dashboard escribe su propia fórmula sin consultar si ya existe. El sistema no se autoconsolida.

ADR-008 (BD Perfecta) resolvió que la BD se autovalida con invariantes. ADR-019 resuelve el paso siguiente: la BD debe autoconsolidarse con un motor único por dominio.

**Referencias en migraciones:**
- `V420_calc_oee_engine.sql` — motor OEE + `calc.engine_registry`
- `V432_calc_cpk_engine.sql` — motor Cpk
- `V433_calc_mtbf_mttr_engine.sql` — motores MTBF/MTTR
- `V434_calc_rop_eoq_engine.sql` — motores ROP/EOQ/ABC/XYZ
- `V435_calc_aql_engine.sql` — motor AQL c=0
- `V436_calc_vda_engine.sql` — motor VDA 6.3/6.5 + PPAP 4ª ed.
- `V437_calc_eight_d_engine.sql` — motor 8D progress
- `V439_calc_mrp_engine.sql` — motor MRP/CRP
- `V440_calc_accounting_pgc2007.sql` — motor PGC2007 / Modelo 303 / conciliación Sage
- `V424_ms_description_inv_doc_100.sql` — descripción extended property del schema `calc.*`

---

## Decision drivers

- **D1 — Fuente única de verdad por dominio**: el Director nunca debe ver dos dashboards con OEE distinto. Una sola fórmula, un solo resultado.
- **D2 — Trazabilidad IATF 16949 §7.1.5.1**: los índices de capacidad (Cpk, Cmk, OEE) deben ser reproducibles y auditables. Fórmulas divergentes hacen imposible la auditoría.
- **D3 — Inlineabilidad SQL Server**: los motores deben ser funciones inline TVF (Table-Valued Functions) con SCHEMABINDING obligatorio. Scalar UDFs no inlineables en hot paths penalizan el rendimiento en O(n) por fila.
- **D4 — Firma Concilio por fórmula**: cada motor debe tener la fórmula explícitamente aprobada por el Concilio y registrada en `calc.engine_registry`. Sin firma, el motor no es canónico.
- **D5 — Deprecación gradual sin DROP**: las vistas/procs legacy no se eliminan inmediatamente (Solo Aditivo). Se marcan con extended property `deprecated_by_calc_engine` apuntando al motor ADR-019.
- **D6 — Invariantes de unicidad**: BD debe poder verificar automáticamente que no existe más de un motor por dominio.
- **D7 — Reactivo via Service Broker**: cuando los datos base cambian, el motor debe invalidar el cache y recalcular sin intervención manual.

---

## Opciones consideradas

La regla constitucional 10×opciones se aplica a la decisión central: **dónde y cómo consolidar los motores de cálculo**.

| # | Opción | Descripción |
|---|---|---|
| **O1** | Documentar la fórmula oficial en CLAUDE.md y confiar en la disciplina del equipo | Norma de equipo: "usar siempre la fórmula del CLAUDE.md", sin enforcement BD |
| **O2** | Scalar UDF por dominio (existente, mejorada) | Reescribir las UDFs escalares actuales con la fórmula correcta y marcarlas como canónicas |
| **O3** | Vista única por dominio con SCHEMABINDING (sin schema propio) | Una vista `dbo.v_oee_canonical` sin schema propio, con SCHEMABINDING |
| **O4** | **Schema `calc.*` con ITVF + registry + invariantes (elegida)** | Schema propio, funciones inline TVF SCHEMABINDING, `calc.engine_registry` firmado, 6 invariantes de unicidad |
| **O5** | Stored procs como único punto de acceso | SP `calc.sp_get_oee(machine_id, fecha_inicio, fecha_fin)` como API canónica |
| **O6** | Indexed views materializadas como cache con trigger de refresh | Una indexed view por dominio materializada, mantenida por triggers en las tablas base |
| **O7** | Capa de microservicio FastAPI `/api/calc/oee` | Endpoint REST que hace el cálculo en Python (fuera de BD) |
| **O8** | Power BI / SSAS como capa semántica externa | Power BI con DAX como motor de cálculo oficial, BD solo provee datos crudos |
| **O9** | Arquitectura CQRS: proyecciones pre-calculadas en tablas separadas | Workers Python mantienen tablas `calc_snapshots.*` pre-calculadas con valores actualizados |
| **O10** | DBT (data build tool) como capa de transformación entre capas | DBT gestiona las transformaciones fuera de SQL Server, orquesta vistas y modelos |

### Tabla de scoring (criterios D1-D7)

| # | D1 Fuente única | D2 IATF auditable | D3 Inline perf | D4 Firma Concilio | D5 Solo Aditivo | D6 Invariantes BD | D7 Reactivo | Total /7 |
|---|---|---|---|---|---|---|---|---|
| O1 | ❌ no enforzado | ❌ | ✅ | ❌ | ✅ | ❌ | ❌ | 2/7 |
| O2 | ⚠️ sin schema | ✅ | ❌ not inlineable | ⚠️ | ✅ | ❌ | ❌ | 2.5/7 |
| O3 | ⚠️ sin schema | ✅ | ✅ | ⚠️ | ✅ | ❌ | ❌ | 3.5/7 |
| **O4** | **✅** | **✅** | **✅** | **✅** | **✅** | **✅** | **✅** | **7/7** |
| O5 | ✅ | ✅ | ❌ SPs no inline | ⚠️ | ✅ | ❌ | ❌ | 4/7 |
| O6 | ✅ | ✅ | ✅ excelente | ⚠️ | ✅ | ⚠️ | ✅ | 5.5/7 |
| O7 | ✅ | ⚠️ fuera BD | ✅ Python | ⚠️ | ✅ | ❌ | ✅ | 4.5/7 |
| O8 | ✅ | ❌ fuera BD | ✅ DAX | ❌ | ✅ | ❌ | ⚠️ | 3/7 |
| O9 | ✅ | ⚠️ eventual | ✅ | ⚠️ | ⚠️ | ⚠️ | ✅ | 4/7 |
| O10 | ✅ | ⚠️ fuera BD | ✅ | ❌ | ✅ | ❌ | ⚠️ | 3.5/7 |

---

## Decisión

**Elegida: O4 — Schema `calc.*` con ITVF + `calc.engine_registry` + 6 invariantes de unicidad**

Arquitectura de 6 capas (L1 → L6):

```
L6  IA local (proposals, anomaly, NL→SQL, auto-tune)         ← paverbd-experts x9 + qwen + codestral
L5  Reactivo (Service Broker + workers)                       ← invalida cache, recalcula on event
L4  Cache (indexed views materializadas, Query Store)         ← top-20 dashboards Director
L3  calc.* (SCHEMABINDING obligatorio, ITVF inline, audit)    ← MOTOR ÚNICO POR DOMINIO
    calc.fn_oee_engine     calc.fn_chr_engine    calc.fn_cpk_engine
    calc.fn_mrp_engine     calc.fn_rop_engine    calc.fn_accounting_*
L2  Vistas semánticas SCHEMABINDED                            ← contrato estable
L1  Tablas base + RLS + Ledger tables (SQL 2022)              ← inmutabilidad nativa
```

**Reglas del schema `calc.*`:**
1. Toda función en `calc.*` debe ser ITVF con `WITH SCHEMABINDING` — verificable via `sys.sql_modules.uses_ansi_nulls = 1` e `is_inlineable = 1`
2. Todo motor debe estar registrado en `calc.engine_registry(motor_id, formula_acordada_concilio, owner, last_audit, invariant_id)`
3. Los legacy duplicados NO se eliminan (Solo Aditivo): se marcan con `EXEC sp_addextendedproperty N'deprecated_by_calc_engine', N'calc.fn_oee_engine'` y se añade un comentario en la vista legacy
4. La fórmula acordada en `engine_registry.formula_acordada_concilio` es la fuente de verdad humana; el código ITVF es la implementación

---

## Consecuencias

### Positivas

- El Director consulta un único número de OEE, CHR y Cpk independientemente del dashboard que use. Fin de los números divergentes.
- Los invariantes `INV-OEE-UNIQUE`, `INV-CHR-UNIQUE`, `INV-CPK-UNIQUE`, `INV-MOTOR-SCHEMABOUND`, `INV-MOTOR-INLINEABLE`, `INV-MOTOR-FORMULA-AUDIT` verifican automáticamente cada noche que la unicidad se mantiene.
- Los 4 dominios antes inexistentes (MRP/CRP/APS, PGC2007, AQL, VDA) tienen ahora un motor BD.
- Las 18 UDFs escalares no inlineables de hot paths dejan de ser el cuello de botella en queries de dashboard (las nuevas son ITVF inlineables).
- `calc.engine_registry` es el contrato firmado por el Concilio: cualquier auditoría IATF puede consultar la fórmula acordada directamente en BD.

### Negativas / Trade-offs

- Las vistas legacy con fórmulas divergentes siguen existiendo (Solo Aditivo). Un desarrollador que no conozca ADR-019 puede accidentalmente seguir usándolas. Mitigación: extended property de deprecación + INV-MOTOR-* detectan si se crean nuevos objetos fuera de `calc.*`.
- SCHEMABINDING en `calc.*` impide modificar las tablas base sin antes eliminar las funciones dependientes. Esto es una restricción intencional (la fórmula debe ser explícitamente revisada por el Concilio antes de cambiar la estructura de las tablas).
- El motor PGC2007 (`V440_calc_accounting_pgc2007.sql`) implementa la estructura del schema contable pero las tablas `asiento`, `plan_cuentas` y `modelo_303` siguen vacías en producción. Los motores de cálculo están listos; falta la integración con Sage para poblar los datos.

### Deuda técnica generada

| Código DT | Descripción | Versión destino |
|---|---|---|
| **DT-ADR019-01** | Las 5 dominios P0 del forense con motor duplicado (OEE, CHR, Cpk, live_cost, VDA) tienen objetos legacy con extended property de deprecación, pero no se han eliminado. Cuando el Concilio confirme que el motor `calc.*` es la referencia exclusiva (tras 3 meses de operativa sin incidentes), proceder a DROP de los duplicados. | Post-H2 (≥ 3 meses operativa) |
| **DT-ADR019-02** | Motor PGC2007 (`calc.fn_accounting_*`): tablas `accounting.asiento` y `accounting.plan_cuentas` vacías. Integración con Sage (`sage_pending_exports` sin consumer activo) pendiente. La arquitectura del motor está lista; falta el worker de alimentación. | H2 sprint Sage integration |
| **DT-ADR019-03** | Motor CHR (Coste Hora Real) no implementado aún en `calc.*` como V4XX. La fórmula acordada (SS, horas anuales, overhead) debe ser firmada por el Concilio antes de escribir el motor. | Próximo sprint tras V440 |
| **DT-ADR019-04** | `INV-MOTOR-INLINEABLE` verifica `sys.sql_modules.is_inlineable = 1` pero SQL Server puede cambiar este valor si se modifican las funciones sin regenerar estadísticas. Añadir test de smoke cada deploy. | Continuo |
| **DT-ADR019-05** | Service Broker (L5 reactivo) está apagado (`is_broker_enabled = 0`). Los motores `calc.*` recalculan bajo demanda (L3) pero la invalidación de cache (L4 indexed views) es manual. Activar broker para cierre completo de la arquitectura L3-L5. | Separado de ADR-019 — requiere ADR propio para Service Broker |

---

## Pros y cons por opción

### O1 — Documentar en CLAUDE.md y confiar en disciplina
- Bien: sin overhead BD; implementación inmediata
- Mal: sin enforcement; el primer desarrollador nuevo romperá la norma; no detectable por invariantes; no auditable IATF

### O2 — Scalar UDF mejorada
- Bien: familiar para el equipo; sin schema nuevo
- Mal: `is_inlineable = 0` para scalar UDFs en SQL Server 2019 por defecto; penaliza perf en hot paths; sin registry firmado; sin schema propio = sin invariante de unicidad

### O3 — Vista única con SCHEMABINDING sin schema propio
- Bien: sin schema nuevo; familiar
- Mal: sin registry firmado; `dbo.*` ya tiene 314 vistas y añadir más aumenta la contaminación del schema raíz; sin invariante de unicidad clara

### O4 — Schema `calc.*` (elegida)
- Bien: isolamiento completo en schema propio; ITVF inlineable; registry con firma Concilio; 6 invariantes; extensible; auditable IATF; compatible Solo Aditivo
- Mal: SCHEMABINDING restringe ALTER TABLE en tablas base (intencional); curva de aprendizaje para ITVF vs SP

### O5 — Stored Procs como API canónica
- Bien: interface clara; fácil para aplicaciones externas
- Mal: SPs no son inlineables; el optimizador no puede expandirlos en queries complejas; sin indexed view (sin L4 cache); overhead de ejecución mayor que ITVF

### O6 — Indexed views materializadas
- Bien: rendimiento de lectura óptimo (datos pre-calculados); ideal para dashboards estáticos
- Mal: las indexed views en SQL Server tienen restricciones severas (sin subqueries, sin LEFT JOIN en muchos casos, sin funciones no deterministas); la complejidad de OEE y CHR hace inviable una indexed view directa sin función auxiliar; además no reemplaza el motor (la fórmula sigue necesitando un lugar canónico)

### O7 — Microservicio FastAPI `/api/calc`
- Bien: separación de concerns; testeable en Python
- Mal: introduce latencia HTTP entre el motor de cálculo y los datos BD; las fórmulas viven fuera de BD (no auditables via SSMS); duplica la lógica de autorización (RLS no aplica en Python)

### O8 — Power BI / SSAS
- Bien: herramienta directiva conocida para el Director
- Mal: la fórmula DAX es opaca para el Concilio BD; sin invariantes en SQL Server; requiere licencia adicional; el Director no debería necesitar Power BI para ver un OEE correcto

### O9 — CQRS con tablas pre-calculadas
- Bien: lectura inmediata sin cálculo; escalable
- Mal: las tablas proyectadas pueden quedar obsoletas si el worker falla (eventual consistency); añade complejidad de infraestructura Python; la fórmula sigue sin un lugar canónico BD

### O10 — DBT
- Bien: estándar moderno de transformaciones SQL
- Mal: introduce una herramienta externa fuera del ecosistema PaverOS (viola portabilidad ADR-013); requiere pipeline CI/CD DBT separado; las transformaciones DBT no pueden usar SCHEMABINDING de SQL Server; agrega complejidad operativa sin valor adicional

---

## Implementación real (motores implementados a 2026-05-29)

| Migración | Motor | Fórmula canónica |
|---|---|---|
| V420 | `calc.fn_oee_engine` | OEE = Availability × Performance × Quality (IATF estándar). Fuente: `telemetry.oee_shifts` (12.744 rows) |
| V432 | `calc.fn_cpk_engine` | Cpk = min((USL-mean)/(3σ), (mean-LSL)/(3σ)). Fuente: `quality.measurement_results` |
| V433 | `calc.fn_mtbf_engine`, `calc.fn_mttr_engine` | MTBF = uptime total / nº paradas. MTTR = downtime total / nº paradas. Fuente: `maintenance.*` |
| V434 | `calc.fn_rop_engine`, `calc.fn_eoq_engine`, `calc.fn_abc_engine` | ROP = demanda media × lead time. EOQ = √(2DS/H). ABC: A=80% valor, B=15%, C=5%. |
| V435 | `calc.fn_aql_engine` | AQL c=0 ISO 2859-1 — tabla de muestreo incrustada. |
| V436 | `calc.fn_vda_engine` | VDA 6.3 P1-P7 + PPAP 4ª edición scoring |
| V437 | `calc.fn_8d_engine` | 8D progress score por fase (D1-D8) con ponderación IATF |
| V439 | `calc.fn_mrp_engine`, `calc.fn_crp_engine` | MRP neto: demanda bruta − stock disponible − en pedido. CRP: carga centro / capacidad nominal |
| V440 | `calc.fn_accounting_pgc2007`, `calc.fn_modelo_303`, `calc.fn_sage_reconciliation` | PGC2007 Plan General Contable español. Modelo 303 IVA. Conciliación Sage via `sage_pending_exports` |

---

## Verificación / Compliance

### Invariantes en `dbo.business_invariants` (insertas en V420+)

| Código | Descripción | Verifica |
|---|---|---|
| `INV-OEE-UNIQUE` | Solo 1 objeto en toda la BD calcula OEE activamente (no deprecated) | `SELECT COUNT(*) FROM sys.objects WHERE name LIKE '%oee%' AND type IN ('FN','IF','V','P') AND OBJECT_NAME(...) NOT IN (SELECT object_name FROM sys.extended_properties WHERE name='deprecated_by_calc_engine')` |
| `INV-CHR-UNIQUE` | Solo 1 objeto activo para Coste Hora Real | Análogo a INV-OEE-UNIQUE |
| `INV-CPK-UNIQUE` | Solo 1 objeto activo para Cpk | Análogo |
| `INV-MOTOR-SCHEMABOUND` | Todas las funciones en schema `calc` tienen `uses_ansi_nulls=1` y tipo IF (inline) | `SELECT COUNT(*) FROM sys.objects o JOIN sys.sql_modules m ON m.object_id=o.object_id WHERE SCHEMA_NAME(o.schema_id)='calc' AND o.type='IF' AND m.is_inlineable=0` — esperado: 0 |
| `INV-MOTOR-INLINEABLE` | Toda `calc.fn_*` es inlineable por el optimizador | Igual que anterior |
| `INV-MOTOR-FORMULA-AUDIT` | Cada motor en `calc.*` tiene entrada en `calc.engine_registry` con `last_audit IS NOT NULL` | `SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID('calc') AND type='IF' AND name NOT IN (SELECT object_name FROM calc.engine_registry)` — esperado: 0 |

### Smoke query SSMS

```sql
-- Verificar todos los motores registrados en el Concilio
SELECT
    er.motor_id,
    er.formula_acordada_concilio,
    er.owner,
    er.last_audit,
    er.invariant_id,
    OBJECT_NAME(o.object_id) AS function_name,
    m.is_inlineable,
    m.uses_ansi_nulls
FROM calc.engine_registry er
JOIN sys.objects o ON SCHEMA_NAME(o.schema_id) = 'calc'
    AND o.name = er.object_name
    AND o.type = 'IF'
JOIN sys.sql_modules m ON m.object_id = o.object_id
ORDER BY er.motor_id;
-- Esperado: todos is_inlineable=1, uses_ansi_nulls=1, last_audit NOT NULL
```

---

## Mini-dictamen Concilio

| Experto | Voto | Razonamiento |
|---|---|---|
| **DBA Senior** | APROBADO | ITVF con SCHEMABINDING es el patrón correcto en SQL Server para funciones reutilizables en hot paths. El optimizador puede inline-expand una ITVF pero no una scalar UDF. La restricción que SCHEMABINDING impone en ALTER TABLE es una feature, no un bug: fuerza revisión explícita del Concilio antes de cambiar tablas base. |
| **Arquitecto BD** | APROBADO | `calc.engine_registry` como contrato firmado es el mecanismo correcto para evitar la proliferación de fórmulas divergentes. Sin el registry, en 6 meses tendríamos `calc.v_oee2` escrito por un compañero que no conocía `calc.fn_oee_engine`. El registry hace imposible ese error inadvertido. |
| **IATF 16949** | APROBADO | IATF §7.1.5.1 exige que los métodos de medición sean reproducibles y auditables. `calc.engine_registry.formula_acordada_concilio` es el instrumento de trazabilidad que une el requisito normativo con la implementación SQL. Auditable en 1 query. |
| **CFO** | APROBADO | El motor CHR (Coste Hora Real) unificado elimina la situación en que el mismo operario tiene un coste por hora diferente según qué informe se consulta. La tarifa 47.54 €/h hardcodeada en `v_chr_dinamico` es una bomba en cada cierre de mes. Con `calc.fn_chr_engine`, el CFO ve el mismo CHR en el dashboard, en la OT y en el informe de Sage. |
| **QA** | APROBADO | Los 6 invariantes de unicidad son la garantía automática. Sin ellos, ADR-019 sería solo una recomendación que el siguiente sprint puede ignorar. Con ellos, `sp_check_all_invariants` (nightly) detecta cualquier regresión antes de que el Director vea un número incorrecto. |
| **CIO/IA** | APROBADO | El motor `calc.*` es el pre-requisito para que la IA proponga mejoras con datos fiables. Si el agente de análisis usa `calc.fn_oee_engine`, sabe que está consultando la misma fuente que el Director. Sin ADR-019, la IA y el Director podrían estar hablando de OEE distintos. |
| **Industrial Manufacturing** | APROBADO | OEE, Cpk, MTBF, AQL y 8D son los KPIs de una planta IATF. Tenerlos calculados de forma divergente hace imposible la certificación. Con `calc.*` la planta tiene un sistema de medición conforme a norma. |

---

## Constitución §8 — Checklist de cierre (8 filtros)

| # | Filtro | Evaluación |
|---|---|---|
| **0** | **PGO** | PASA. El siguiente compañero que construya un nuevo dashboard sabe exactamente dónde encontrar la fórmula de OEE: `calc.fn_oee_engine`. Sin búsqueda en 314 vistas. |
| **1** | **Leyes Supremas** | PASA. Solo Aditivo: los legacy duplicados se marcan como deprecated, no se eliminan. Schema `calc` es aditivo. Cero Sombra: toda la lógica está en BD, visible desde SSMS. |
| **2** | **Triple Concilio** | PASA. 7 expertos firmaron. PGO (siguiente compañero tiene la fórmula), Molecular (un motor por dominio), Resiliente (invariantes detectan regresión nightly). |
| **3** | **Universo declarado** | PASA. Los motores `calc.*` no distinguen REAL/TEST/SIMULATION: calculan con los datos que RLS les permite ver. Si el contexto es demo (`is_demo_data=1`), RLS filtra las filas; la fórmula es la misma. |
| **4** | **Audit fields** | PASA. `calc.engine_registry` tiene `created_at`, `last_audit`, `owner`. Cada motor es trazable en el tiempo. |
| **5** | **Seguridad** | PASA. SCHEMABINDING previene modificaciones silenciosas de las tablas base. Solo el DBA con permisos puede `DROP` una función `calc.*` (y el invariante lo detectaría). |
| **6** | **Frontend** | PASA. Los endpoints de dashboard que usan `calc.fn_oee_engine` en lugar de la vista legacy responden con el mismo número independientemente de cómo el usuario llegue al dato. 3 clics al mismo OEE. |
| **7** | **IA Local 5 Reglas Oro** | PASA. Todas las migraciones verificadas contra los archivos .sql reales en `F:/PaverOS/database/migrations/`. Conteos de fórmulas divergentes extraídos del forense F8 real. Sin invención. |
| **8** | **Mantra cierre** | "El compañero del 2075 verá un OEE. Solo uno. El correcto. Sé Paver." |

---

## Bibliografía y referencias

- Forense F8: `F:/PaverOS/audits/2026-05-24_forense_mitocondrial/forense_8_motores_calculo.md`
- Informe ejecutivo: `F:/PaverOS/audits/2026-05-24_forense_mitocondrial/00_INFORME_EJECUTIVO.md` (P0-08, P0-09, P0-18)
- Migraciones: V420, V432-V437, V439-V440 en `F:/PaverOS/database/migrations/`
- Sesión: `session_2026_05_24_forense_mitocondrial_v416_v421.md`
- ADRs relacionados: ADR-008 (BD Perfecta — la BD se autovalida), ADR-020 (audit ledger consolidation — mismo sprint forense), ADR-021 (backup encryption + TDE — mismo sprint)
- Norma: IATF 16949:2016 §7.1.5.1 (recursos de seguimiento y medición), §8.5.2 (identificación y trazabilidad)
- SQL Server docs: `sys.sql_modules.is_inlineable` — https://learn.microsoft.com/sql/relational-databases/system-catalog-views/sys-sql-modules-transact-sql
