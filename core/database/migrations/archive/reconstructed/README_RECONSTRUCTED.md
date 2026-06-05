# Migraciones Reconstruidas por Ingeniería Inversa

**Fecha de reconstrucción:** 2026-05-12  
**Autor del reverse engineering:** Claude Sonnet 4.6 (agente automatizado)  
**BD de origen:** PaverBD en SQL Server PAVER-TEC-6  

---

## Por qué se reconstruye

Las migraciones V328, V329, V330 y V331 aparecen como aplicadas en
`PaverBD.dbo.migration_history` (timestamp `2026-05-11 22:59:26`) pero sus
archivos `.sql` originales no existen en ninguna carpeta del repositorio
`F:/PaverBD/`. La causa probable es una pérdida de archivos entre la
generación del lote de scripts y su aplicación (posiblemente se ejecutaron
desde un directorio temporal que luego fue limpiado).

Las versiones V332, V333, V334, V335, V337 y V338 **NO están en
`migration_history`** y por tanto **nunca se aplicaron** — no hay nada que
reconstruir para ellas. Esto se confirma con la query:

```sql
SELECT version FROM migration_history
WHERE TRY_CAST(version AS INT) BETWEEN 332 AND 338;
-- Resultado: 0 filas (solo V336 existe, que sí tiene archivo en disco)
```

---

## Método de reverse engineering aplicado

Para cada migración se siguió el proceso:

1. **Identificación por nombre**: el nombre del script da la pista del
   dominio (`default_constraints_at`, `select_star_legitimo`,
   `pii_email_login_legitimo`, `partitioning_test_adjusted`).

2. **Inspección de catálogos del sistema**: se consultaron:
   - `sys.default_constraints` + `sys.columns` + `sys.tables` (V328)
   - `dbo.sp_quality_audit` (tabla de auditoría de SPs creada en V319) (V329)
   - `dbo.pii_encryption_status` (tabla de estado PII creada en V289) (V330)
   - `sys.indexes` + `sys.index_columns` + `sys.data_spaces` + `sys.partition_schemes` (V331)

3. **Lectura de archivos adyacentes**: se leyeron V323, V319, V266, V273,
   V275, V327 y V336 para entender el estilo de codificación y el patrón
   de cada tipo de migración.

4. **Triangulación por evidencia directa**: los campos `recommendation` en
   `dbo.sp_quality_audit` contienen literalmente "V329:", y los campos
   `notes` en `dbo.pii_encryption_status` contienen "V330:", lo que
   confirma la autoría y el propósito de cada migración.

---

## Limitaciones

- **Estos NO son los scripts originales.** Son scripts que reproducen el
  *estado observable* resultante de aplicar cada migración. El SQL original
  puede haber tenido más pasos, comentarios, prints o lógica de rollback.
- Los DEFAULT constraints añadidos por V328 en tablas `*_History`
  (temporal system-period) **no se pueden reconstruir** porque SQL Server
  no permite DEFAULT en esas columnas. Si V328 intentó añadirlos, falló
  silenciosamente.
- El bloque de "test" de V331 era probablemente de solo lectura/diagnóstico
  y no dejó artefactos permanentes detectables. No se puede reconstruir.
- Los checksums registrados en `migration_history` corresponden al SQL
  original, **no a estos archivos reconstruidos**.

---

## Objetos afectados por cada migración

### V328 — `default_constraints_at.sql`

**Propósito:** Añadir DEFAULT SYSUTCDATETIME() a columnas `created_at` y
`modified_at` en tablas que carecían de constraint DEFAULT explícito.

**Tablas con `modified_at` sin DEFAULT (candidatas principales):**
- `costing.gct_assets`, `costing.gct_config`, `costing.gct_expenses`, `costing.gct_staff_costs`
- `dbo.audit_ledger`, `dbo.data_dictionary`
- `dms.storage_volumes`
- `dome_iam.biometric_credentials`
- `engineering.design_projects`, `engineering.machining_templates`, `engineering.press_setup_recipes`, `engineering.visi_color_standards`
- `financial.invoice_lines`, `financial.payments`
- `maintenance.phase_time_logs`, `maintenance.spare_part_inventory`
- `master.asset_lifecycle`
- `nexus.inbox`
- `quality.document_chain`
- `supply.supplier_materials`, `supply.supply_risk_events`

**Tablas excluidas (tablas `_History` de temporal system-period):** no admiten DEFAULT.

**Tabla dbo.default_constraints:** no creada (el cambio es DDL estructural en las tablas objetivo).

---

### V329 — `select_star_legitimo.sql`

**Propósito:** Reclasificar 13 stored procedures en `dbo.sp_quality_audit`
de `severity='MEDIUM'` a `severity='LOW'` porque su uso de `SELECT *`
está justificado (son SPs de introspección/diagnóstico).

**Tabla afectada:** `dbo.sp_quality_audit` (2 columnas actualizadas: `severity` y `recommendation`)

**SPs reclasificados (13 total):**
- `dbo.sp_daily_invariant_check`
- `dbo.sp_describe_schema`
- `dbo.sp_get_index_info`
- `dbo.sp_get_trigger_definitions`
- `dbo.sp_list_checks`
- `dbo.sp_list_relationships`
- `dbo.sp_os_status`
- `dbo.sp_schema_summary`
- `dbo.sp_verify_all_invariants`
- `nexus.sp_deep_health_check`
- `nexus.sp_get_next_task`
- `production.sp_kiosk_get_session_context`
- `quality.sp_cpk_rolling_evaluation`

---

### V330 — `pii_email_login_legitimo.sql`

**Propósito:** Documentar que las columnas `email` en `dome_iam.users` y
`dome_iam.login_attempts` son PII en plain **legítimo** porque son la
clave de lookup del flujo de autenticación.

**Tablas afectadas:**
- `dbo.pii_encryption_status` (UPDATE en 2 filas: `dome_iam/users/email` y `dome_iam/login_attempts/email`)
- Extended properties añadidas en `dome_iam.users` y `dome_iam.login_attempts`

**Justificación técnica documentada:** cifrar email con AES simétrico
rompería los índices de lookup en auth; Dynamic Data Masking tampoco es
viable para columnas usadas en predicados WHERE de autenticación.

---

### V331 — `partitioning_test_adjusted.sql`

**Propósito:** Verificar y corregir los índices de partición creados en
V266, V273 y V275 que habían saltado tablas por usar nombres de columna
incorrectos.

**Correcciones evidenciadas:**

| Tabla | Columna intentada por V266 | Columna real | Índice creado |
|-------|---------------------------|--------------|---------------|
| `production.operator_machine_sessions` | `checkin_at` (no existe) | `started_at` | `IX_production_operator_machine_sessions_started_at_part` |
| `telemetry.iot_filtered_events` | `event_time` (no existe) | `received_at` | `IX_telemetry_iot_filtered_events_received_at_part` |
| `production.session_heartbeats` | (saltada) | `heartbeat_at` | `IX_production_session_heartbeats_heartbeat_at_part` |
| `telemetry.oee_shifts` | (ajustada) | `recorded_at` | `IX_telemetry_oee_shifts_recorded_at_part` |

Todos los índices creados usan `PS_monthly_primary` (DATETIME2(7)).

---

## Versiones confirmadas que nunca existieron

Las siguientes versiones **NO están en `migration_history`** y por tanto
**nunca fueron aplicadas a PaverBD**. No hay nada que reconstruir:

| Versión | Confirmación |
|---------|-------------|
| V332 | Ausente en `migration_history`. Número no aplicado. |
| V333 | Ausente en `migration_history`. Número no aplicado. |
| V334 | Ausente en `migration_history`. Número no aplicado. |
| V335 | Ausente en `migration_history`. Número no aplicado. |
| V337 | Ausente en `migration_history`. Número no aplicado. |
| V338 | Ausente en `migration_history`. Número no aplicado. |

Nota: V336 (`V336_add_is_active_soft_delete.sql`) SÍ existe en disco y en
`migration_history` (`applied_at: 2026-05-11 23:04:24`).

---

## Trazabilidad — Hashes originales (migration_history)

| Versión | applied_at | checksum (SHA-256 del script original) |
|---------|-----------|----------------------------------------|
| V328 | 2026-05-11 22:59:26.482 | `767895F4D61309291BB4119CA0BEB2443D618D931CACD2554F1DB75750C57BEB` |
| V329 | 2026-05-11 22:59:26.482 | `3BFEC29942FBD13EA85AFAC67F1ABAD479634384B2EDB099D99573F1816BB776` |
| V330 | 2026-05-11 22:59:26.482 | `53D1FD50BDF1850E88B1CFAF6AE62BAFFC363D459DF36050488190160E49E84F` |
| V331 | 2026-05-11 22:59:26.482 | `1AFE9F68F03B24FA6DD62EC07F9AB63F538D72AFB0B82BCAED1654E1D90F181A` |

Los checksums anteriores corresponden a los scripts ORIGINALES (perdidos).
Los archivos `.RECONSTRUCTED.sql` de este directorio tendrán checksums
diferentes — **NO deben registrarse en `migration_history`**.
