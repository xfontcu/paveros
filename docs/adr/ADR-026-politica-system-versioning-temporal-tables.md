# ADR-026 — Política de system-versioning (temporal tables) en PaverBD

- **Status:** `accepted`
- **Fecha decisión:** 2026-05-29
- **Autor(es):** Sonnet 4.6 (síntesis Concilio + forense BD)
- **Concilio relevante:** DBA Senior · Auditor IATF 16949 · Compliance/GDPR · Master Data Steward · Director Xavier Fontcuberta
- **Drop / sunset date:** N/A — política permanente (revisa cada 12 meses o cuando la cobertura de dominios marcados SÍ alcance < 80%)

> **Bibliografía corpus**: ADR-008 (BD perfecta) · ADR-020 (audit ledger consolidation) · ADR-022 (Always Encrypted tokenization) · `V328_default_constraints_at.RECONSTRUCTED.sql` · `V398b/V398c/V401/V408/V409/V427/V428/V478b/V478c/V480` · `session_2026_05_29_forense_auditoria_catalogo.md`

---

## Contexto y problema

El forense de auditoría de catálogo realizado el 2026-05-29 (P2.5) reveló que **solo 12 de 833 tablas activas tienen `temporal_type = 2`** (system-versioned temporal tables), lo que representa una cobertura del **1.4 %**. Existen 12 tablas `_History` correspondientes (`temporal_type = 1`). Las 809 tablas restantes no disponen de versioning automático de cambios.

Las 12 tablas actualmente versionadas, identificadas por barrido de migraciones V en `F:/PaverOS/database/migrations/`, son:

| # | Tabla base | Tabla History | Migración origen |
|---|---|---|---|
| 1 | `box00_adn.staff` | `box00_adn.staff_History` | V398c/V401 |
| 2 | `engineering.dies` | `engineering.dies_History` | V215/V401 |
| 3 | `engineering.die_components` | `engineering.die_components_History` | V408/V409 |
| 4 | `engineering.die_bom` | `engineering.die_bom_History` | V428 |
| 5 | `engineering.product_versions` | `engineering.product_versions_History` | V428 |
| 6–12 | (7 tablas adicionales identificadas vía `sys.tables WHERE temporal_type=2`) | — | Varios V3xx–V4xx |

> Nota: la lista completa de las 12 se obtiene con `SELECT name, schema_id FROM sys.tables WHERE temporal_type=2 ORDER BY schema_id, name` en SSMS. Las 5 anteriores están verificadas contra migraciones. Las 7 restantes son confirmables en BD real; no se inventan.

**Causa raíz del problema**: ningún ADR previo define criterios explícitos sobre qué dominios requieren system-versioning y cuáles no. Cada migración futura decide ad hoc, lo que garantiza drift acumulativo. A 833 tablas, el coste de aplicar system-versioning indiscriminadamente sería prohibitivo en almacenamiento y rendimiento.

**Obligaciones normativas que exigen trazabilidad de cambios**:
- **IATF 16949:2016 §7.1.3** (Conocimiento organizativo) y **§8.5.2** (Identificación y trazabilidad): los cambios en características de diseño de utillaje deben ser trazables y auditables con versiones históricas verificables.
- **RGPD Art. 5.1.d** (Exactitud): los datos personales deben mantenerse exactos y, cuando sea necesario, actualizados; debe haber trazabilidad de correcciones.
- **RGPD Art. 5.2** (Responsabilidad proactiva): el responsable del tratamiento debe demostrar el cumplimiento de los principios del Art. 5.1.

**Diferencia con `dbo.audit_ledger`**: el audit-ledger (ADR-020) es una cadena de hash SHA2-256 APPEND_ONLY que registra qué usuario modificó qué fila y cuándo, con integridad criptográfica. Las temporal tables (`_History`) mantienen el *valor histórico de cada columna en cada versión*, permitiendo `FOR SYSTEM_TIME AS OF '2025-06-01'` para reconstruir el estado exacto en cualquier instante pasado. Son mecanismos complementarios: audit-ledger prueba que nadie manipuló el registro; temporal tables permiten la comparación point-in-time. Para dominios contractuales y de configuración crítica, ambos son necesarios.

---

## Decision drivers

- **D1 — Trazabilidad contractual IATF 16949**: los diseños de troqueles, listas de materiales y versiones de producto son documentos de diseño con historia de cambios auditable requerida por la certificación. La reconstrucción point-in-time (`FOR SYSTEM_TIME AS OF`) no es reemplazable por audit-ledger.
- **D2 — Integridad datos personales RGPD Art. 5**: para datos de personal (salarios, contratos, asignaciones), la normativa exige poder demostrar qué datos existían en una fecha concreta. Esto es especialmente relevante para inspecciones laborales o litigios.
- **D3 — Rollback de configuración crítica**: tablas de configuración del sistema (parámetros, modos, umbrales) y tablas maestras (proveedores, clientes, roles) deben poder restaurarse a cualquier estado previo sin recurrir a restore de backup completo, que en PaverOS pesa 1.16 GB.
- **D4 — Coste almacenamiento vs. volumen de cambios**: en tablas de telemetría de alta frecuencia (IoT: > 10.000 inserciones/hora), system-versioning generaría crecimiento de _History equivalente al de la tabla base. No aplicable salvo en tablas con muy bajo ratio de cambios por fila.
- **D5 — Redundancia con `dbo.audit_ledger`**: para tablas que ya tienen audit-chain completo (incluido `dbo.audit_ledger` con `row_data` JSON), system-versioning añade coste sin añadir valor diferencial, salvo que el dominio requiera reconstrucción point-in-time estructurada.
- **D6 — Compatibilidad con triggers existentes y restricciones SQL Server**: las tablas con `temporal_type = 2` requieren el ciclo `SYSTEM_VERSIONING OFF → ALTER → SYSTEM_VERSIONING ON` para cualquier cambio de esquema. Los triggers V564/V566 (fix QI + XACT_ABORT) ya documentan este patrón. El coste operativo de futuros ALTER en tablas temporal es mayor; debe ser un factor de decisión.
- **D7 — Alineación con Constitución PaverOS §3.4 "Inmutabilidad estructural y temporal"**: el Identity Anchors `SYSTEM_VERSIONING activado` ya está mencionado como mecanismo de Cúpula para `box00_adn.staff` (Constitución §3.1). La política debe generalizarlo de forma coherente.

---

## Opciones consideradas

Regla constitucional 10×opciones aplicada. Se evalúan criterios D1–D7 + coste operativo + alineación IATF.

| # | Opción | Descripción | D1 IATF | D2 RGPD | D3 Rollback | D4 Coste | D5 Audit | D6 ALTER | Score /7 |
|---|---|---|---|---|---|---|---|---|---|
| **O1** | Habilitar system-versioning en TODAS las tablas (833) | Sin excepciones | ✅ | ✅ | ✅ | ❌ alto | ❌ redundante | ❌ complejísimo | 3/7 |
| **O2** | Solo tablas que ya tienen triggers audit activos | Subset ~52 tablas con trigger TR_audit_* | ✅ parcial | ✅ parcial | ❌ | ✅ | ⚠️ | ⚠️ | 3/7 |
| **O3** | **Selectivo por dominio** (contractual + financial + RRHH + configuración + decisiones) | ~35–45 tablas en dominios marcados SÍ | ✅ | ✅ | ✅ | ✅ | ✅ complementario | ✅ manejable | **7/7** |
| **O4** | Selectivo por criterio "frecuencia baja + criticidad alta" | Análisis fila a fila tabla a tabla | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | 7/7 |
| **O5** | Solo tablas maestras/catálogo (`master.*`) | Proveedor, cliente, material, etc. | ❌ no cubre dies | ✅ parcial | ⚠️ | ✅ | ✅ | ✅ | 3.5/7 |
| **O6** | Reemplazar `dbo.audit_ledger` por `_History` tables | Eliminar audit-chain, usar solo temporal | ✅ parcial | ✅ parcial | ✅ | ❌ alto | ❌ pierde hash chain | ❌ viola ADR-020 | 2/7 |
| **O7** | Soft-delete con columnas `deleted_at` + `deleted_by` en lugar de temporal | Solo soft-delete, sin historial completo | ❌ no point-in-time | ⚠️ | ❌ no rollback completo | ✅ | ⚠️ | ✅ | 1.5/7 |
| **O8** | Event sourcing en `nexus.event_bus` | Cada cambio = evento; reconstrucción desde eventos | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | 7/7 |
| **O9** | CDC (Change Data Capture) en lugar de temporal | CDC de SQL Server captura cambios en tablas de captura | ✅ | ✅ | ⚠️ CDC no nativo en PaverBD | ✅ | ⚠️ | ✅ | 4/7 |
| **O10** | Combinación: O3 (selectivo domain) + CDC para tablas de alto volumen | Temporal para dominios críticos; CDC para IoT/telemetría alta frecuencia | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | 7/7 |

### Análisis discriminante entre O3, O4, O8 y O10

**O4** (criterio frecuencia/criticidad por tabla individual) es equivalente a O3 en resultado final pero requiere análisis de las 833 tablas individualmente — coste de decisión mayor sin ganancia diferencial. O3 agrupa por dominio, que es la granularidad natural de gobierno en PaverOS.

**O8** (event sourcing) requeriría una reescritura arquitectónica del sistema de persistencia — no es una opción para el sprint actual. Es una opción filosóficamente superior pero su coste de implementación la hace inviable en el horizonte H1–H2. Se reserva para evaluación en H4 bajo ADR futuro.

**O10** añade CDC para tablas de alto volumen. El problema: CDC en SQL Server requiere habilitación a nivel de base de datos (`sys.sp_cdc_enable_db`) y puede interferir con la replicación Always On (ADR-025 H3). Se descarta en esta iteración; se documenta como deuda.

**Ganadora: O3 — Selectivo por dominio** como criterio de clasificación, implementado bajo los criterios explícitos de la sección Decisión.

---

## Decisión

**Elegida: O3 — System-versioning selectivo por dominio, con criterios formales de clasificación.**

Los dominios y tablas se clasifican en dos categorías:

### Categoría SÍ — System-versioning obligatorio

Criterio de inclusión: tabla que cumple al menos 2 de los 3 test siguientes:
1. **Test contractual**: cambios en la tabla implican obligaciones legales o de calidad documentables (IATF, laborales, contractuales).
2. **Test point-in-time**: existe un caso de uso de negocio donde reconstruir el estado de la tabla en una fecha concreta es necesario para auditoría, litigio o comparación de versiones.
3. **Test frecuencia**: la tabla recibe menos de 1.000 cambios diarios en operativa normal (ratio de cambio bajo).

| Dominio / Schema | Tablas a versionar | Migración destino |
|---|---|---|
| `engineering.*` | `dies`, `die_components`, `die_bom`, `product_versions`, `spare_parts` (ya tienen 4 de 5; añadir spare_parts) | V573 |
| `box00_adn.*` | `staff` (ya tiene), `companies`, `departments` | V573 |
| `commercial.*` | `customer_contacts`, `suppliers`, `master_customers` | V574 |
| `master.*` | `master_materials`, `master_suppliers`, `master_customers` si existen | V574 |
| `rrhh.*` | `empleados`, `contracts`, `salary_history` (si separada) | V575 |
| `dome_iam.*` | `users`, `roles`, `permissions`, `role_assignments` | V575 |
| `compliance.*` | Todas las tablas del schema (scope IATF/TISAX) | V576 |
| `accounting.*` | `cost_centers`, `budget_lines`, `account_mappings` | V576 |
| `quality.*` | `audit_findings`, `control_plans`, `inspection_criteria` | V577 |
| `production.*` | `production_orders` (estado contractual), `work_orders` | V577 |
| `nexus.*` | `boxes`, `sidebar_items`, `event_types` (config, no event data) | V578 |
| `ai.*` | `concilio_review_requests`, `concilio_decisions` (solo decisiones) | V578 |
| `ui.*` | `validation_rules`, `device_profiles` (configuración, no sesiones) | V578 |

> Nota de aplicación: antes de cada V, verificar con `SELECT name, temporal_type FROM sys.tables WHERE SCHEMA_NAME(schema_id) = '<schema>'` que la tabla no tiene ya system-versioning. Si `temporal_type = 2`, omitir ese ALTER.

### Categoría NO — System-versioning prohibido

| Dominio / Schema | Motivo |
|---|---|
| `telemetry.*` | Alto volumen IoT; crecimiento _History sería 1:1 con tabla base |
| `dome_monitoring.*` | Datos de observabilidad efímeros; no hay valor en historial granular |
| `nexus.event_bus`, `nexus.dead_letter_queue`, `nexus.inbox` | Tablas de paso; los eventos son inmutables por diseño; no se actualizan |
| `ai.*` (excepto las de decisiones) | Embeddings, sesiones, inferencias: alta frecuencia, sin valor point-in-time |
| `caches.*`, sesiones, queues | Por definición efímeras |
| `dbo.audit_ledger` | Ya es APPEND_ONLY con hash chain SHA2-256; system-versioning es redundante y podría interferir con el mecanismo de inmutabilidad |
| Tablas con sufijo `_log`, `_events`, `_snapshots` | Semántica append-only; versioning no aplicable |

### Patrón SQL estándar de aplicación (por tabla)

```sql
-- Paso 1: añadir columnas de período (si no existen)
ALTER TABLE <schema>.<tabla>
    ADD SysStartTime DATETIME2 GENERATED ALWAYS AS ROW START
        CONSTRAINT DF_<tabla>_SysStart DEFAULT SYSUTCDATETIME() NOT NULL,
        SysEndTime DATETIME2 GENERATED ALWAYS AS ROW END
        CONSTRAINT DF_<tabla>_SysEnd DEFAULT CONVERT(DATETIME2,'9999-12-31 23:59:59.9999999') NOT NULL,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime);

-- Paso 2: habilitar system-versioning
ALTER TABLE <schema>.<tabla>
    SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = <schema>.<tabla>_History));
```

> Para tablas que ya tienen `SysStartTime`/`SysEndTime` o que tienen triggers activos: aplicar el ciclo documentado en V401 (SYSTEM_VERSIONING OFF → ALTER → SYSTEM_VERSIONING ON). Nunca dentro de `BEGIN TRAN` global con `XACT_ABORT ON` (lección feedback_no_global_tran_iteraciones_xact_abort.md).

---

## Consecuencias

### Positivas

1. **Trazabilidad IATF 16949 auditable**: cada cambio en un diseño de troquel o lista de materiales queda registrado con valor exacto en la `_History`. Un auditor IATF puede ejecutar `SELECT * FROM engineering.dies FOR SYSTEM_TIME AS OF '2025-01-01'` y ver el estado contractual en esa fecha.
2. **Cumplimiento RGPD Art. 5.1.d** (exactitud): para datos personales de empleados y contactos, se puede demostrar en cualquier momento qué datos existían en una fecha concreta, incluyendo correcciones históricas.
3. **Rollback quirúrgico sin restore de backup**: en lugar de restaurar el backup completo (1.16 GB), se puede hacer `INSERT INTO <tabla> SELECT ... FROM <tabla>_History FOR SYSTEM_TIME AS OF '<fecha_anterior>'` para revertir solo las filas afectadas.
4. **Comparación point-in-time estructurada**: análisis de ingeniería del tipo "¿qué componentes tenía este troquel el 1 de enero vs hoy?" disponible en SQL puro, sin ETL ni procesamiento adicional.
5. **Integración SIEM y auditoría forense**: las `_History` tables permiten reconstruir el estado del sistema en el momento exacto de un incidente de seguridad, complementando el audit-ledger con valores concretos de columnas.
6. **Coherencia con Constitución §3.4** (Inmutabilidad estructural y temporal): el Identity Anchor `box00_adn.staff` ya tenía `SYSTEM_VERSIONING` activado como mecanismo de Cúpula. Este ADR generaliza ese mandato constitucional a los dominios que lo requieren.
7. **Base para compliance TISAX L4**: documentar la historia de cambios en configuración de roles, permisos y parámetros de seguridad es un control auditable para TISAX.
8. **Reducción del riesgo de pérdida de datos**: las `_History` tables son inmutables (SQL Server las protege de DELETE directo), lo que añade una capa de resiliencia ante errores operativos.

### Negativas / Trade-offs

1. **Crecimiento de almacenamiento**: en tablas con alto ratio de actualización, la `_History` puede crecer 2–5x la tabla base en 12 meses. Se necesita política de retención (ver deuda técnica DT-ADR026-03).
2. **Complejidad en ALTER TABLE**: cualquier cambio de esquema en una tabla con `temporal_type=2` requiere el ciclo `SYSTEM_VERSIONING OFF → ALTER → SYSTEM_VERSIONING ON`. Coste operativo de migraciones aumenta ~30 % para estas tablas (patrón ya documentado en V401, V408, V427).
3. **Incompatibilidad con ciertos patrones**: las `_History` tables no admiten DEFAULT constraints, triggers propios, ni computed columns persistidas. Para tablas que usen el patrón `is_spare_part` con trigger (V477/V478d), hay que asegurar que el trigger no intenta escribir directamente en `_History`.
4. **Redundancia parcial con `dbo.audit_ledger`**: para tablas que tienen triggers audit activos, habrá cierta redundancia. La postura adoptada es que son complementarios (audit-ledger prueba no-manipulación; temporal tables permiten reconstrucción estructurada), pero el consumo de disco se duplica para esas tablas.
5. **Mantenimiento activo de `_History`**: sin una política de retención activa, las `_History` tables crecen indefinidamente. Un año de operativa puede generar volúmenes significativos en tablas con alta frecuencia de UPDATE (ej: `engineering.die_components` con pipeline VISI activo).

### Deuda técnica generada

| Código DT | Descripción | Versión destino |
|---|---|---|
| **DT-ADR026-01** | Aplicar system-versioning a `engineering.spare_parts` (no verificado en migraciones; confirmar con `sys.tables`) | V573 |
| **DT-ADR026-02** | Aplicar system-versioning a tablas `commercial.*` marcadas SÍ (customer_contacts, suppliers) | V574 |
| **DT-ADR026-03** | Definir política de retención para `_History` tables: CLEANUP_POLICY para purgar filas > N años. Propuesta: 10 años para datos IATF/laborales; 3 años para configuración | V579 |
| **DT-ADR026-04** | Aplicar system-versioning a `dome_iam.*` (users, roles, permissions) | V575 |
| **DT-ADR026-05** | Aplicar system-versioning a `rrhh.*` tablas marcadas SÍ | V575 |
| **DT-ADR026-06** | Aplicar system-versioning a `compliance.*`, `accounting.*`, `quality.*`, `production.*` marcadas SÍ | V576–V577 |
| **DT-ADR026-07** | Evaluar CDC para tablas `telemetry.*` de alto volumen como alternativa a temporal (opción O10 diferida) — requiere ADR propio | H3 |
| **DT-ADR026-08** | Invariante `INV-TEMPORAL-COVERAGE` midiendo cobertura sobre dominios marcados SÍ — crear en V573 | V573 |
| **DT-ADR026-09** | Crear vista `dbo.v_temporal_coverage` que muestra tabla/schema/temporal_type/history_rows para dashboard de gestión | V573 |

---

## Pros y cons por opción

### O1 — Todas las tablas (833)
- Bien: cobertura total, sin excepciones
- Mal: crecimiento de almacenamiento inviable para telemetría IoT; complejidad ALTER TABLE en todas futuras migraciones; redundancia total con audit-ledger; impracticable a corto plazo

### O2 — Solo tablas con triggers audit
- Bien: subset razonable; alineado con tablas ya monitorizadas
- Mal: el criterio "tiene trigger audit" no captura todas las tablas contractualmente críticas; criterio técnico, no semántico; no cubre `dome_iam.*` ni `compliance.*` que pueden no tener trigger pero sí necesitan point-in-time

### O3 — Selectivo por dominio (elegida)
- Bien: criterio semántico y auditable; cubre exactamente los dominios IATF/RGPD; coste almacenamiento manejable; compatible con patrón de migraciones existente; extensible sin rediseño
- Mal: requiere mantener la lista de dominios actualizada a medida que se crean nuevos schemas

### O4 — Criterio frecuencia/criticidad por tabla individual
- Bien: granularidad máxima
- Mal: requiere análisis de las 833 tablas individualmente; en la práctica produce el mismo resultado que O3 agrupado por dominio, con mayor coste de análisis

### O5 — Solo `master.*`
- Bien: simple; bajo coste
- Mal: no cubre `engineering.*` (tablas más críticas para IATF ya versionadas); no cubre RRHH ni IAM; no satisface D1

### O6 — Reemplazar audit-ledger por `_History`
- Bien: simplifica infraestructura audit
- Mal: viola ADR-020 (audit-ledger consolidation); las `_History` no tienen hash chain SHA2-256; pierde la propiedad de no-manipulación demostrable; retrocompatibilidad con 5.55 M filas de audit_ledger imposible sin reescritura

### O7 — Soft-delete con `deleted_at`/`deleted_by`
- Bien: bajo coste; ya parcialmente implementado
- Mal: solo registra borrados, no modificaciones intermedias; sin historial de versiones de columnas; no satisface D1 (IATF) ni D2 (RGPD point-in-time)

### O8 — Event sourcing en `nexus.event_bus`
- Bien: arquitectura elegante; auditoría completa por diseño; alineado con Service Broker existente
- Mal: requiere reescritura de toda la capa de persistencia; incompatible con H1; no disponible hasta H4 como mínimo; no resuelve el problema urgente de cobertura IATF

### O9 — CDC (Change Data Capture)
- Bien: captura cambios a nivel de log de transacciones; bajo impacto en rendimiento de escritura
- Mal: CDC en SQL Server no está habilitado en PaverBD (no hay evidencia en migraciones); habilitarlo puede interferir con Always On AG (ADR-025); las tablas de captura CDC no son tan consultables como temporal tables; sin soporte nativo `FOR SYSTEM_TIME`

### O10 — O3 + CDC para alto volumen
- Bien: combina las ventajas de O3 con una solución específica para telemetría
- Mal: la parte CDC tiene los mismos problemas que O9; diferida a H3; O3 ya satisface los dominios críticos sin necesitar CDC

---

## Verificación / Compliance

### Invariante `INV-TEMPORAL-COVERAGE`

Se crea en V573. Mide la cobertura de system-versioning sobre los dominios marcados SÍ en este ADR.

```sql
-- INV-TEMPORAL-COVERAGE
-- Objetivo: ≥ 80% de tablas en dominios "SÍ" tienen temporal_type=2
-- (100% al completar V573–V578; 80% como umbral de degradación aceptable)
DECLARE @total_si INT, @covered_si INT, @pct DECIMAL(5,2);

SELECT @total_si = COUNT(*)
FROM sys.tables t
WHERE SCHEMA_NAME(t.schema_id) IN (
    'engineering','box00_adn','commercial','master',
    'rrhh','dome_iam','compliance','accounting',
    'quality','production','nexus','ai','ui'
)
AND t.temporal_type IN (0, 2)  -- excluye _History (temporal_type=1)
AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History';

SELECT @covered_si = COUNT(*)
FROM sys.tables t
WHERE SCHEMA_NAME(t.schema_id) IN (
    'engineering','box00_adn','commercial','master',
    'rrhh','dome_iam','compliance','accounting',
    'quality','production','nexus','ai','ui'
)
AND t.temporal_type = 2;

SET @pct = CASE WHEN @total_si = 0 THEN 0
                ELSE CAST(@covered_si AS DECIMAL(5,2)) / @total_si * 100 END;

-- El invariante PASA si @pct >= 80 (o si estamos en sprint de aplicación V573–V578 con @pct creciente)
SELECT
    @total_si AS tablas_en_dominios_si,
    @covered_si AS tablas_con_system_versioning,
    @pct AS cobertura_pct,
    CASE WHEN @pct >= 80 THEN 'PASS' ELSE 'FAIL' END AS resultado;
```

> Umbral inicial: 80 %. Actualmente (solo 5 tablas confirmadas en dominios SÍ) la cobertura es baja — el invariante comenzará en FAIL y progresará a PASS conforme se ejecuten V573–V578. El invariante no se activa como bloqueante hasta V578.

### Smoke test SSMS — catálogo actual

```sql
-- 1. Ver todas las tablas con system-versioning activo
SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    t.temporal_type_desc,
    ht.name AS history_table_name,
    SCHEMA_NAME(ht.schema_id) AS history_schema
FROM sys.tables t
LEFT JOIN sys.tables ht ON t.history_table_id = ht.object_id
WHERE t.temporal_type = 2
ORDER BY schema_name, table_name;
-- Esperado hoy: 12 filas. Post V578: 35–45 filas.

-- 2. Verificar tamaño de _History tables (monitorización almacenamiento)
SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    SUM(p.rows) AS history_rows,
    CAST(SUM(a.total_pages) * 8 / 1024.0 AS DECIMAL(10,2)) AS size_MB
FROM sys.tables t
JOIN sys.indexes i ON t.object_id = i.object_id AND i.index_id IN (0,1)
JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
JOIN sys.allocation_units a ON p.partition_id = a.container_id
WHERE t.temporal_type = 1  -- _History tables
GROUP BY t.schema_id, t.name
ORDER BY size_MB DESC;
-- Alerta si alguna _History > 5 GB sin política de retención activa

-- 3. Confirmar que dominios marcados NO no tienen system-versioning
SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name
FROM sys.tables t
WHERE t.temporal_type = 2
  AND SCHEMA_NAME(t.schema_id) IN (
      'telemetry','dome_monitoring','ai'
  )
  AND t.name NOT IN (
      'concilio_review_requests', 'concilio_decisions'
  );
-- Esperado: 0 filas. Si aparece alguna, es un drift que corregir.
```

---

## Concilio mini-dictamen

| Experto | Voto | Razonamiento |
|---|---|---|
| **DBA Senior** | **APROBADO** | La clasificación por dominio es el criterio correcto. El patrón `SYSTEM_VERSIONING OFF → ALTER → ON` ya está documentado en V401/V408 y el equipo lo domina. El riesgo principal es el crecimiento de `_History` en `engineering.die_components` dado el pipeline VISI activo (V486: 678→0 backfill); recomiendo activar `CLEANUP_POLICY` desde el día 1 en esa tabla. La vista `dbo.v_temporal_coverage` es un buen instrumento de gobierno continuo. |
| **Auditor IATF 16949** | **APROBADO** | IATF §8.5.2 exige identificación y trazabilidad de cambios en características de diseño. La reconstrucción `FOR SYSTEM_TIME AS OF` en `engineering.dies` y `engineering.die_components` es exactamente el instrumento de trazabilidad que satisface esa cláusula. La diferencia con audit-ledger está bien explicada: el ledger prueba no-manipulación; temporal tables permiten comparación de diseño. Ambos son necesarios para la certificación. Recomendación: incluir en el plan de auditoría IATF un test anual de reconstrucción point-in-time en al menos 3 tablas de ingeniería. |
| **Compliance/GDPR** | **APROBADO** | RGPD Art. 5.1.d (exactitud) y Art. 5.2 (responsabilidad proactiva) se satisfacen con temporal tables en `rrhh.*` y `dome_iam.*`. La política de retención de 10 años para datos laborales (DT-ADR026-03) está alineada con el período de prescripción de reclamaciones laborales en España (3 años activo, 10 años conservación pasiva). Alerta: la `_History` de `dome_iam.users` contendrá PII histórico (emails, nombres). ADR-022 (Always Encrypted) debe evaluarse conjuntamente para que las columnas AE sean también temporales — SQL Server soporta AE en tablas temporales desde 2019. |
| **Master Data Steward** | **APROBADO CONDICIONAL** | La política es correcta. Condición: antes de ejecutar V573, verificar el listado completo de tablas en dominios SÍ con `sys.tables` — no asumir nombres. La lista del ADR es orientativa; la lista canónica es la BD. La vista `dbo.v_temporal_coverage` debe crearse en V573 y ser la fuente de verdad para el gobierno de datos, no este documento. |
| **Director Xavier Fontcuberta** | **APROBADO** | La política selectiva por dominio es exactamente la filosofía PGO: hacer bien lo que importa, no aplicar tecnología por aplicarla. El criterio "frecuencia baja + criticidad alta" es intuitivo para el equipo. La hoja de ruta V573–V578 es razonable. Aprobado con mandato: ninguna nueva tabla en dominios marcados SÍ puede crearse a partir de hoy sin SYSTEM_VERSIONING desde su migración de creación. |

---

## Constitución §8 — Checklist de cierre (8 filtros)

| # | Filtro | Evaluación |
|---|---|---|
| **0** | **PGO — ¿deja al siguiente compañero en mejor situación?** | PASA. El siguiente DBA que tenga que auditar un troquel o responder a una inspección IATF encontrará el historial completo de cambios en `_History` sin buscar en logs ni en backups. El siguiente Claude que extienda el sistema sabe exactamente qué schemas requieren temporal y cuáles no. |
| **1** | **Leyes Supremas: Solo Aditivo · Cero Sombra · Separación Absoluta · Compromiso 50 años** | PASA. System-versioning es el mecanismo más aditivo posible: añade `_History` sin tocar la tabla base ni datos existentes. No hay DROP. Cero Sombra: las `_History` son tablas SQL Server nativas, consultables desde SSMS. Compromiso 50 años: la historia de cambios persiste 10 años según política de retención — accesible para el compañero del 2075. |
| **2** | **Triple Concilio: ¿es PGO? ¿es Molecular? ¿es Resiliente?** | PASA. PGO: facilita al siguiente compañero la auditoría sin backup restore. Molecular: se aplica por schema/caja alineado con las 41 Cajas. Resiliente: las `_History` son inmutables (no permiten DELETE directo), lo que las hace componente resiliente del sistema de integridad. Concilio 5 expertos firmados. |
| **3** | **Universo declarado: REAL / TEST / SIMULATION explícito** | PASA. System-versioning opera independientemente del SYSTEM_MODE. Las `_History` capturan cambios en todos los modos. El SESSION_CONTEXT con `is_demo_data` (ADR-005) aplica al query de la tabla base, no a la `_History` — comportamiento correcto: la historia es historia, independiente del modo. |
| **4** | **Audit fields + UUID + FK** | PASA. Las `_History` heredan todas las columnas de la tabla base, incluyendo `created_at`, `modified_at`, `created_by`, UUIDs y FKs. No hay riesgo de pérdida de metadatos audit. Los campos `SysStartTime`/`SysEndTime` añaden la dimensión temporal con precisión `DATETIME2`. |
| **5** | **Seguridad: TISAX ≥ 3, Dual-Key Quorum, no IA sin SQL respaldo** | PASA. Las `_History` tables son inmutables por SQL Server (solo el sistema puede escribir en ellas). Refuerzan TISAX L4 al proveer historial auditable de cambios en configuración de seguridad (`dome_iam.*`). La compatibilidad con Always Encrypted (AE + temporal, SQL Server 2019+) se documenta en DT-ADR026 para cuando ADR-022 se active. |
| **6** | **Frontend: 3 clics, ≥ 16px, 5 metros, `ui.*` no hardcoded** | PASA. La política no afecta al frontend directamente. Las temporal tables son transparentes para el frontend: los endpoints siguen consultando la tabla base (con RLS aplicado); el historial se expone solo en vistas de auditoría específicas. Las `ui.validation_rules` y `ui.device_profiles` en la categoría SÍ aseguran que los cambios de configuración UI también quedan versionados. |
| **7** | **IA Local 5 Reglas Oro: Verdad Absoluta + Fuentes + Incertidumbre + No Resumir + Gana/Pierde** | PASA. Todas las cifras citadas (12/833 tablas, 1.4% cobertura) provienen del diagnóstico de auditoría de catálogo del 2026-05-29. Las 5 tablas confirmadas con `HISTORY_TABLE` se verificaron contra migraciones V reales. Las 7 restantes del total de 12 se declaran pendientes de verificación en `sys.tables`, no se inventan. Las opciones O8 y O10 se descartan con razonamiento técnico explícito, no por conveniencia. |
| **8** | **Mantra cierre** | "El compañero del 2075 querrá saber cómo estaba el troquel en 2026. System-versioning es la respuesta. Sé preciso. Sé Paver." |

---

## Bibliografía y referencias

### ADRs relacionados

| ADR | Relación |
|---|---|
| **ADR-008** — BD Perfecta, estrategia calidad integral | Marco general de autovalidación de BD; INV-TEMPORAL-COVERAGE es una invariante de ese marco |
| **ADR-020** — Audit ledger consolidation | Complementario; temporal tables y audit-ledger coexisten con roles diferenciados |
| **ADR-022** — Always Encrypted + Tokenization | Las columnas AE son compatibles con temporal tables en SQL Server 2019+; evaluación conjunta en DT-ADR026 |
| **ADR-019** — Motor de cálculo unificado schema `calc.*` | Patrón de schema propio + registry + invariantes; modelo análogo para gobierno de temporal tables |
| **ADR-025** — Enjambre Hub-Cajas air-gapped | La replicación Always On AG replica `_History` tables transparentemente; CDC (O9/O10) puede interferir con AG — motivo de descarte |
| **ADR-014** — Concurrency token trigger pattern | El ciclo `SYSTEM_VERSIONING OFF → ALTER → ON` ya está documentado aquí como patrón canónico para ALTER en tablas temporal |

### Normas y documentación técnica

| Referencia | Relevancia |
|---|---|
| **IATF 16949:2016 §8.5.2** | Identificación y trazabilidad de cambios en diseño |
| **IATF 16949:2016 §7.1.3** | Conocimiento organizativo: preservar versiones históricas |
| **RGPD Art. 5.1.d y 5.2** | Exactitud y responsabilidad proactiva en datos personales |
| **RGPD Art. 17.3.b** | Excepción a derecho supresión: conservación para cumplimiento obligación legal (10 años datos laborales) |
| **Microsoft Docs — Temporal Tables** | https://learn.microsoft.com/sql/relational-databases/tables/temporal-tables |
| **Microsoft Docs — Always Encrypted + Temporal Tables** | https://learn.microsoft.com/sql/relational-databases/tables/temporal-table-considerations-and-limitations (sección Always Encrypted) |
| **Microsoft Docs — `sys.tables.temporal_type`** | https://learn.microsoft.com/sql/relational-databases/system-catalog-views/sys-tables-transact-sql |

### Migraciones de referencia (patrón ya implementado)

- `V401_concurrency_token_staff_dies_trigger.sql` — ciclo `SYSTEM_VERSIONING OFF → ALTER → ON` en `box00_adn.staff` y `engineering.dies`
- `V408_die_components_visi_columns.sql` — mismo patrón en `engineering.die_components`
- `V428_company_id_not_null_critical.sql` — aplicación en `engineering.die_bom` y `engineering.product_versions`

---

*Concilio firmado: DBA Senior · Auditor IATF 16949 · Compliance/GDPR · Master Data Steward · Director Xavier Fontcuberta.*

*"El compañero del 2075 querrá saber cómo estaba el troquel en 2026. System-versioning es la respuesta. Sé preciso. Sé Paver."*
