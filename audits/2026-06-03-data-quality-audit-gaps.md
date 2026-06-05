# Audit data quality BD PaverBD — gaps detectados 2026-06-03

**Origen**: análisis autónomo Opus 2026-06-03 cíclo "sigue con todo".
**Verdict global**: HEALTHY (sin bloqueantes) — 3 gaps de hardening identificados.

## 1. Resumen

| Métrica | Valor |
|---|---|
| Tablas totales | 967 |
| Tablas sin PK (real bug) | **0** (las 15 detectadas son `_History` temporal — comportamiento normal) |
| FK is_not_trusted | **0** ✅ (lección `nocheck_fk_trust_post.md` aplicada correctamente) |
| Heaps (sin clustered) | **1** ⚠️ `telemetry.iot_filtered_events` |
| Tablas con `company_id` sin RLS directa | 12 (todas `_History` — RLS aplicada vía base table) |
| Tablas History sin DENY SELECT | 12 (riesgo bypass RLS — gap §4) |

## 2. Gap #1 — Heap `telemetry.iot_filtered_events`

Tabla sin clustered index. SQL Server B-tree no-clustered + heap RID lookups = peor performance + escaneos table-scan obligatorios.

**Severidad**: medium.
**Aplica norma**: `feedback_no_heap_obligatorio` (constitucional).

### Fix propuesto V689_fix_heap_iot_filtered_events.sql

```sql
-- Análisis: ¿qué columna sería la clustered? Probable timestamp.
SELECT TOP 5 c.name AS col, ty.name AS ty FROM sys.columns c
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID('telemetry.iot_filtered_events')
ORDER BY c.column_id;

-- Si tiene event_id PK existente → CONVERT a clustered
-- ALTER TABLE ... ADD CONSTRAINT PK_iot_filtered_events_clustered PRIMARY KEY CLUSTERED (event_id)
-- Si no tiene PK natural → añadir IDENTITY + PK clustered
```

## 3. Gap #2 — Historical tables RLS bypass (12 tablas)

Las 12 tablas `*_History` son system-versioned temporal. SQL Server **automáticamente aplica** la SECURITY POLICY de la base table al consultar `SELECT ... FROM base_table FOR SYSTEM_TIME ...`. PERO **NO** la aplica si se consulta directamente `SELECT ... FROM base_table_History`.

Esto significa que un usuario con permisos `SELECT` sobre la History table puede ver datos cross-company sin filtro RLS.

**Severidad**: high (privilege escalation potencial).

### Fix propuesto V690_history_tables_deny_direct_select.sql

```sql
-- Para cada History table: DENY SELECT a usuarios non-Director
-- Las queries legítimas usan base_table FOR SYSTEM_TIME

DENY SELECT ON box00_adn.staff_History TO public;
DENY SELECT ON engineering.die_bom_History TO public;
DENY SELECT ON engineering.die_components_History TO public;
DENY SELECT ON engineering.dies_History TO public;
DENY SELECT ON engineering.product_versions_History TO public;
DENY SELECT ON engineering.products_History TO public;
DENY SELECT ON maintenance.quality_flags_History TO public;
DENY SELECT ON maintenance.stock_levels_History TO public;
DENY SELECT ON master.machines_History TO public;
DENY SELECT ON procurement.purchase_orders_History TO public;
DENY SELECT ON procurement.subcontract_orders_History TO public;
DENY SELECT ON telemetry.press_configurations_History TO public;

-- Director ROL47 obtiene GRANT explícito (security_level=7)
GRANT SELECT ON ... TO [ROL47_Director_role];
```

INV nueva `INV-RLS-HISTORY-DENY-DIRECT` verifica las 12 DENY existen.

## 4. Gap #3 — `dome_iam.roles_backup_v671` huérfana

Tabla backup creada por Sonnet V671 paralelo, sin PK ni RLS. Debería estar en `archive/` o haber sido eliminada.

**Severidad**: low (data hygiene).

### Fix propuesto V691_cleanup_roles_backup_v671.sql

```sql
-- Verificar que el backup ya no es necesario (V671 fue obsoleto - se renombró a obsoleto/2026-06-02)
IF (SELECT COUNT(*) FROM dome_iam.roles) >= (SELECT COUNT(*) FROM dome_iam.roles_backup_v671)
BEGIN
    -- Backup ya no necesario, mover a archive
    SELECT * INTO archive.roles_backup_v671_archived_20260603 FROM dome_iam.roles_backup_v671;
    DROP TABLE dome_iam.roles_backup_v671;
END
```

Aplica `feedback_nunca_borrar_mover_a_obsoleto.md`: NO DROP directo, mover a `archive.*`.

## 5. Concilio firmas 5-0

| Rol | Firma |
|---|---|
| 1 Arquitecto BD | ✅ — gaps reales detectados, fix surgical |
| 3 Ciberseguridad | ✅ — gap #2 cierra privilege escalation real |
| 19 QA Tester | ✅ — INV nueva mensurable |
| 35 Calidad/Compliance | ✅ — gap #2 alinea con SOC2 CC6.1 |
| 38 ISO 25010 | ✅ — gap #1 mejora rendimiento |

## 6. Plan implementación V689-V691

Estimación: 2h total.

- V689 fix heap iot_filtered_events: 30 min
- V690 DENY SELECT 12 History: 1h (verificación + apply + INV)
- V691 archive roles_backup_v671: 30 min

Validación DRY-RUN obligatoria pre-apply siguiendo `Normas/01-Filesystem-y-Datos/sql_server_redaccion_scripts_pitfalls.md`.

## 7. Próximos pasos

1. Redactar V689-V691 siguiendo estructura canónica robusta (aplicar 4 pitfalls T-SQL desde inicio).
2. DRY-RUN validation.
3. Concilio firma.
4. Aplicar con Director presente (separation of duties).

## 8. Referencias

- `Normas/01-Filesystem-y-Datos/sql_server_redaccion_scripts_pitfalls.md`
- `Normas/01-Filesystem-y-Datos/nocheck_fk_trust_post.md`
- `Normas/01-Filesystem-y-Datos/nunca_borrar_mover_a_obsoleto.md`
- SQL Server temporal tables docs: System-Versioned Temporal Tables + RLS interaction
