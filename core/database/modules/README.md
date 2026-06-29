# Módulos de Base de Datos — PaverOS (enjambre mitocondrial)

**Convención (Director 2026-06-21):** 1 `.sql` autónomo e idempotente **por módulo**.
El archivo de módulo es el **estado CANÓNICO** (generado FIEL desde la BD vía SMO, la BD
es la fuente de verdad — no a mano). Las migraciones numeradas (`dbo.migration_history`)
son el **histórico**. Detalle: memoria `feedback_modulo_sql_mitocondrial`.

## Motor genérico

`F:\Implementation\gen_module.ps1 -Schema <esquema> [-ExcludeTables ..] [-ExcludeProcs ..] [-ExcludePolicies ..]`
(Win PowerShell 5.1) genera el `.sql` canónico idempotente de **cualquier** esquema desde la BD:
tablas/vistas/funcs/triggers `IF NOT EXISTS`, procs `CREATE OR ALTER`, RLS `IF NOT EXISTS+EXEC`, UTF-8 BOM.
Aplicación selectiva con `F:\Implementation\apply_module.ps1 -Schema <esquema>` (rollback + apply `-f 65001` + verify + rebaseline dome_sentry).

## Módulos (catálogo, 2026-06-21)

**28 módulos canónicos** en esta carpeta (26 esquemas de dominio + `recambios_troqueles.sql` + `maintenance.sql`), todos PARSEONLY-validados, UTF-8 BOM.
Dominios: engineering, master, quality, production, commercial, procurement, rrhh, compliance, costing, logistics, sustainability, rdi, financial, accounting, safety, materials, supply, manufacturing, oee, isa95, digital_thread, fiscal, banking, hr_management, knowledge, docvault.
**Aplicados a vivo + verificados:** `recambios_troqueles`, `maintenance`, `costing`, `production`. El resto = generado + validado, aplicar selectivo (cadencia Director).
**Infra DIFERIDA** (transversal/delicada): dbo, dome_*, nexus, ai, security, telemetry, integration.

| Archivo | Módulo | Estado | Objetos |
|---|---|---|---|
| `recambios_troqueles.sql` | Recambios de troqueles (slice de maintenance) | ✅ desplegado | 14 tablas + 7 procs + 46 triggers + 10 RLS |
| `maintenance.sql` | Resto del esquema maintenance | ✅ desplegado | 68 tablas + 25 procs + 61 vistas + 192 triggers + 38 RLS |

### recambios_troqueles.sql
- **Esquema VIVO/desplegado** que usa el backend: `maintenance.spare_part_*`,
  `sharpening_records`, `stock_*`. Consolida el endurecimiento V788/V790–V795.
- **Idempotente:** tablas `IF NOT EXISTS`, triggers `IF NOT EXISTS(...) EXEC`, procs
  `CREATE OR ALTER`, RLS `IF NOT EXISTS(...) EXEC('CREATE SECURITY POLICY...')`.
  Verificado punto fijo (re-aplicar = solo cambia `modify_date`).
- **Apéndice de referencia** (al final, todo comentado, NO ejecutable): absorbe el
  **diseño-objetivo** (to-be, `spare_parts.sql`) + las **queries operativas** — "lo mejor
  de los dos" en un único archivo.
- **APLICAR:** `sqlcmd -S localhost -E -d PaverBD_STAGING -I -f 65001 -b -i recambios_troqueles.sql`
  (`-f 65001` = UTF-8; el archivo tiene BOM, así que también lee bien sin el flag).
  Tras re-aplicar: re-baselinear `dome_sentry.object_registry` de los procs cambiados.
- **REGENERAR desde la BD:** `F:\Implementation\regen_recambios_module.ps1`
  (Windows PowerShell 5.1 — SMO no carga en pwsh7).

### maintenance.sql (descomposición del esquema maintenance)
`maintenance` se reparte en DOS módulos, **sin solape y sin pérdida** (juntos = el esquema completo: 82 tablas / 32 procs / 61 vistas / 238 triggers):
- `recambios_troqueles.sql` = el slice de recambios (14 tablas spare_part_*/sharpening/stock_* + 7 procs + 46 triggers + sus RLS).
- `maintenance.sql` = **todo lo demás** (work orders, OFs, calibraciones, OEE, RCA, predictivo, etc.).

**REGENERAR `maintenance.sql`** (con las exclusiones del slice recambios + procs rotos):
```
gen_module.ps1 -Schema maintenance `
  -ExcludeTables  "spare_part_inventory,sharpening_records,spare_part_movements,spare_part_reorder_drafts,approval_proposals,spare_part_attachments,spare_part_cost_entries,spare_part_locations,spare_part_lot_traceability,spare_part_minimum_stock,spare_obsolescence_reviews,stock_levels,stock_movements,stock_reservations" `
  -ExcludeProcs   "sp_register_sharpening,sp_generate_reorder_drafts,sp_move_spare_part,sp_predictive_reorder,sp_recalc_spare_costs,sp_check_spare_stock,sp_register_incident" `
  -ExcludePolicies "sp_rls_maintenance_spare_part_inventory,sp_rls_maintenance_spare_part_lot_traceability,sp_rls_maintenance_spare_part_movements,sp_rls_maintenance_spare_part_reorder_drafts,sp_rls_maintenance_work_order_spare_parts,sp_rls_spare_part_approvals,sp_rls_maintenance_approval_proposals,sp_rls_maintenance_stock_levels,sp_rls_maintenance_stock_movements,sp_rls_maintenance_stock_reservations"
```

**✅ HALLAZGOS RESUELTOS (2026-06-21):**
- **4 procs DBA arreglados** (estaban rotos, error 207): `sp_extend_partitions`, `sp_generate_alerts`, `sp_monthly_report`, `sp_rebuild_indexes` usaban el esquema VIEJO de `maintenance.maintenance_log` (`operation_type/started_at/completed_at/errors_found/notes`); se **re-mapearon al esquema ACTUAL** (`task_name/task_type/start_time/end_time/result/errors_count/details/tables_processed`) con valores válidos del CHECK (`task_type ∈ {INDEX_MAINTENANCE, INTEGRITY_CHECK}`, `result ∈ {SUCCESS, PENDING}`) + acentos limpios. Verificado: compilan + dry-run INSERT (transacción/rollback) OK. **Re-incluidos en `maintenance.sql` (25 procs).**
- **RLS recambios completada:** `recambios_troqueles.sql` ahora tiene las **10 políticas** (8 sobre sus tablas + work_order_spare_parts + engineering.spare_part_approvals); `maintenance.sql` las excluye (38 RLS). **0 solape, 0 pérdida**, 8/8 RLS de tablas recambios enabled (multi-tenancy intacta).

## obsoleto/
Norma PaverOS: nunca borrar → mover a `obsoleto/`. Contiene el **diseño-objetivo**
(`spare_parts.sql`, sus docs y queries). NO está desplegado; es el "to-be" más normalizado
a migrar POST-IATF (no big-bang antes del 2026-07-28 = Biblia 1). Su valor está folded en
el apéndice de `recambios_troqueles.sql`.