# ADR-020 — Consolidación de 5 audit_ledger en 1 canónico (`dbo.audit_ledger`)

- **Status:** `proposed` — Fase 1 ejecutada en V430 (inventario + plan + soft-locks). Fases 2/3 pendientes autorización Director.
- **Fecha propuesta:** 2026-05-24
- **Autor:** OPUS-V430
- **Concilio relevante (mini-dictamen):**
  - Exp. 23 Continuidad Digital: 5 ledgers = pista forense fragmentada. UN ledger canónico facilita auditorías IATF / GDPR / VDA 6.3.
  - Exp. 4 DevOps: single-point-of-failure si no se mantienen sinónimos hacia legacy.
  - Exp. 31 RRHH: mantener `maintenance.audit_ledger` como contexto operacional (IP+session) o reflejarlo en columnas adicionales del canónico.
  - Exp. 37 ISA-95: el canónico debe seguir aceptando esquema ISA-95 (production_event_type, work_request_id, segment_response_id). Pendiente ADR-020.1.
- **Supersede:** N/A — primer ADR pragmático tras ARCHIVED-ADR-003 revocado (2026-05-15). Esta versión NO crea tabla nueva — consolida sobre la existente operativa.

---

## Contexto y problema

PaverBD tiene **5 tablas tipo audit_ledger** en schemas distintos. Forense F3+F4 (2026-05-24) confirmó:

| Tabla | Rows live | Callers reales (INSERT INTO ...) | Hash chain | Tipo |
|-------|-----------|----------------------------------|-----------|------|
| `dbo.audit_ledger` | **5,550,702** | 614 (triggers `tr_xxx_audit`) | **prev_hash + cur_hash REAL** | Particionado PS_monthly_archive en FG_ARCHIVE, 9 índices |
| `dome_audit.audit_log` | **64,684** | 684 (triggers `trg_audit_xxx`) | NO (sin hash columns) | No particionado |
| `maintenance.audit_ledger` | **335** | 14 procs/triggers operativos | parcial (integrity_hash sin prev) | Append-only por triggers (TR_audit_no_delete + TR_audit_append_only_update) |
| `audit.audit_ledger` | **2** | 2 (sp_set_context, sp_approve_and_sign_drawing) | NO | Polimórfico (entity_type+entity_id) |
| `compliance.audit_ledger` | **0** | **0 callers** | NO | Huérfana |

Adicionales relacionadas: `maintenance.audit_ledger_archive` (0 rows), `dome_audit.audit_log_archive` (0 rows).

### Sintomas

1. Auditorías cross-domain (IATF) requieren UNION ALL 5 tablas → query lenta + posible perdida de eventos.
2. Cada vez que se añade tabla nueva, el dev "escoge" un ledger casi arbitrariamente → drift creciente.
3. RLS: las 5 tienen FILTER+BLOCK (V423) — coste de mantenimiento ×5.
4. Triggers de modified_at + auto-audit (`tr_xxx_audit`, `trg_audit_xxx_audit_ledger`) duplicados en las 5 → 6,500+ triggers cuando podrían ser 1,300.
5. `audit.audit_ledger` está muerta hace 1 mes; `compliance.audit_ledger` nunca recibió 1 fila; ambas mantienen RLS, FK e índices = puro overhead.

## Decision drivers

1. **Cero parches** (memoria `feedback_cero_parches.md`). Eliminar la dispersión no aplazar con vista UNION.
2. **MÁXIMA BD perfecta** (memoria `feedback_maxima_bd_perfecta.md`). Cualquier consolidación incompleta sigue siendo dispersión.
3. **Hash chain real solo en dbo.audit_ledger** → es la única candidata viable a canónico sin recrearla.
4. **5.55M filas + particionado FG_ARCHIVE ya operativo** en dbo → migración a otra tabla = riesgo perdida.
5. **Estado live**: dbo (21 ins/h) y dome_audit (166 ins/h) son los únicos vivos. Mover 684 triggers `trg_audit_xxx` de dome_audit a dbo es la tarea de fondo.
6. **SQL 2022 LEDGER tables (TEMPORAL+LEDGER)** disponible (compat_level 160), pero conversión requiere DROP+RECREATE: con 5.5M rows + particionado + 9 índices, el coste es alto y NO resuelve la dispersión. Se deja para ADR posterior (ADR-020.2).

## Decisión

### Canónica única: `dbo.audit_ledger`

Se mantiene como canónica por:
- Hash-chain real (`previous_hash` + `current_hash`) ya operativa con `tr_audit_ledger_hash_chain`.
- Particionada por created_at mensual en FG_ARCHIVE.
- 614 callers ya apuntando ahí.
- 9 índices alineados con queries hot (table_name, schema, operation, record_id, hash, company_id).

### Estrategia en fases

#### Fase 1 (ejecutada en V430) — Inventario + soft-locks + invariantes

1. Inventario forense persistido (este ADR).
2. **Marcar las 4 tablas no-canónicas con extended property `audit_ledger_deprecated_by_v430 = 'dbo.audit_ledger'`** — bandera para audits y para que devs nuevos lo vean.
3. **Soft-lock de las 2 tablas huérfanas (`audit.audit_ledger`, `compliance.audit_ledger`)** vía CHECK constraint `CK_<tabla>_v430_softlock` que rechaza nuevas filas (ambas tienen 0-2 rows existentes, sin tráfico vivo).
4. Crear invariantes:
   - `INV-AUDIT-CANONICAL`: 0 nuevas filas en las 4 no-canónicas tras fecha V430.
   - `INV-AUDIT-HASH-CHAIN`: 0 filas en dbo.audit_ledger con `current_hash` NULL/LEN=0 (la chain debe estar intacta).
   - `INV-AUDIT-DEPRECATED-MARKED`: las 4 no-canónicas tienen extended_property `audit_ledger_deprecated_by_v430`.

#### Fase 2 (V430b, requiere autorización Director) — Migración datos + sinónimos

1. **`audit.audit_ledger` (2 rows)**: migrar a `dbo.audit_ledger` con mapping (`action`→`operation`, `entity_type`→`table_name`, `entity_id`→`record_id`, etc.), recalcular hash chain continuando desde último hash de dbo, verificar count, dejar tabla origen vacía.
2. **`compliance.audit_ledger` (0 rows)**: no migrar (ya vacía).
3. **`maintenance.audit_ledger` (335 rows)**: migrar conservando columnas extra (`ip_address`, `session_context`) en `dbo.audit_ledger.new_values` JSON. Recalcular chain.
4. **`dome_audit.audit_log` (64,684 rows)**: caso grande. Migración batched (10k rows/batch). Recalcular chain. Mapping `operation_timestamp`→`operation_date`, `audit_user`→`user_name`, etc.
5. **Sinónimos** sobre los 4 nombres origen → `dbo.audit_ledger` para que código legacy funcione transparentemente. Sin embargo, los **triggers** no pueden hacer INSERT a un sinónimo apuntando a tabla con esquema distinto sin refactor; por lo tanto los 684 triggers `trg_audit_xxx` (dome_audit) y 14 triggers (maintenance) deben **ALTERarse para insertar directamente a `dbo.audit_ledger` con mapping**.
6. DROP tabla origen solo tras 7 días de éxito de invariantes Fase 2.

#### Fase 3 (V430c, opcional, requiere autorización Director) — SQL 2022 LEDGER TABLE

Convertir `dbo.audit_ledger` en LEDGER TABLE (UPDATABLE_LEDGER + APPEND_ONLY semantics + crypto signing nativo).

Requiere DROP+RECREATE (no se puede ALTER existing table a Ledger).

Procedimiento propuesto:
1. Crear `dbo.audit_ledger_v2` con `WITH (LEDGER = ON (APPEND_ONLY = ON))` + partition scheme PS_monthly_archive existente.
2. Migrar 5.55M rows en batches de 100k con INSERT...SELECT, manteniendo audit_id (IDENTITY_INSERT ON).
3. ALTER ... RENAME via DROP + sp_rename (atomic).
4. Recrear índices + RLS + triggers + FKs.
5. El trigger `tr_audit_ledger_hash_chain` se puede DROPear porque LEDGER lo hace nativo.

**Coste estimado Fase 3**: 30-60 min de downtime auditoría (no afecta operación BD, solo se pierden audits durante migración). Beneficio: elimina trigger custom de chain, garantía criptográfica nativa.

**Decisión Fase 3**: PENDIENTE — solo proceder si Director firma. ADR-020.2 a redactar con análisis coste/beneficio detallado.

## Consecuencias

### Positivas

- Una sola tabla canónica → fin de la dispersión.
- Migration path documentado y reversible (Fases 2/3 son independientes).
- Soft-locks (Fase 1) evitan que tráfico nuevo vaya a tablas zombi sin perder código legacy.
- Compatibilidad con SQL 2022 LEDGER en ruta de upgrade (Fase 3).

### Negativas / Trade-offs

- `dome_audit.audit_log` tiene 684 triggers `trg_audit_xxx` con definición distinta a los 614 triggers `tr_xxx_audit` de dbo. Fase 2 requiere refactor masivo (CREATE OR ALTER) de 684 triggers — ~2 horas de trabajo continuo.
- Si la migración Fase 2 falla parcialmente (algunas rows no migran), las invariantes deben detectarlo (count antes/después).
- LEDGER Fase 3 introduce dependencia SQL Server 2022 — si futura BD usa versión menor, no portable.

### Riesgos

- **R1 — Trigger drift**: si entre V430 Fase 1 y Fase 2 alguien añade trigger nuevo apuntando a `dome_audit.audit_log`, la migración Fase 2 puede dejarlo huérfano. Mitigación: invariante `INV-AUDIT-CANONICAL` + revisión PR.
- **R2 — Chain rebuild**: recalcular hash chain en 64k rows de dome_audit puede tardar 5-10 min. Mitigación: tx batched + commit cada 10k filas.
- **R3 — Datos perdidos**: si rows no se migran 1:1, perdemos audit trail histórico. Mitigación: verificar count_pre == count_post EN CADA TABLA antes de DROP.

## Pendiente de Director (acciones explícitas requeridas)

1. ¿Aprobar Fase 2 (migración datos + sinónimos + refactor 698 triggers) como V430b?
2. ¿Aprobar Fase 3 (conversión a SQL 2022 LEDGER) como V430c?
3. ¿Mantener `maintenance.audit_ledger` como tabla **auxiliar** (no canónica) por su valor (IP + session_context) en lugar de migrarla?
4. Si decisión 3 = sí, considerar añadir columnas `ip_address` + `session_context` a `dbo.audit_ledger` y migrar maintenance.

## Referencias

- ARCHIVED-ADR-003 (revocado 2026-05-15)
- V414 (particionado audit_ledger en FG_ARCHIVE)
- V416 (broker + RCSI + snap_iso)
- V423 (RLS BLOCK predicates)
- INV-AUDIT-TRIG (invariante pre-existente)
- Forense F3+F4 2026-05-24 P0-04
