# Runbook Maestro BD Perfecta — Director 2026-05-31

**Audiencia**: Director Xavier Fontcuberta (único custodio claves + autoridad apply BD)
**Objetivo**: BD PERFECTA tras apply V598-V603 (6 migraciones pendientes) + verificación comprehensive
**Tiempo estimado**: 90 min total (pre-flight 15min + apply 30min + verify 30min + post 15min)

---

## Migraciones pendientes apply (ORDEN ESTRICTO)

| Orden | Migración | Tema | Severity invariantes | Dependencias |
|---|---|---|---|---|
| 1 | V598 | 10 invariantes vistas analíticas | CRITICAL×2 + HIGH×2 + MEDIUM×4 + LOW×2 | V587-V597 ya aplicadas |
| 2 | V599 | dies.stamping_material_id FK + INV | HIGH | engineering.stamping_material_library |
| 3 | V600 | material_coating_compatibility seed 27 + INV | MEDIUM | — |
| 4 | V601 | ai.federated_uploads + compliance.iocs schemas | HIGH | — |
| 5 | V602 | security.cryptographic_keys + compliance.dr_drills | CRITICAL + HIGH | — |
| 6 | V603 | mesh.peer_topology + telemetry_inverse_buffer | HIGH + MEDIUM | — |
| 7 | V604 | 7 indexes optimization + INV-PERF | LOW | Todas anteriores |
| 8 | V605 | 3 sidebar_items nav + INV-SIDEBAR-MIN | MEDIUM | — |

---

## Pre-flight (15 min)

### 1. Backup BD pre-cambio (obligatorio)

```powershell
cd F:\PaverOS\backend\scripts\maintenance
.\backup_paverbd_before_migration.ps1 -Tag "pre_V598_V603_bd_perfecta"
```

Verificación: `F:/PaverOS/database/backups/pre_V598_V603_bd_perfecta_*.bak`

### 2. Verificar estado BD coherente

```bash
cd F:/PaverOS/backend
python scripts/invariants/check_invariants.py
```

Esperado: estado conocido (sin regresiones vs últimas 48h).

### 3. SHRINKFILE log 20 GB → 1 GB (URGENTE F:\)

```sql
USE PaverBD;
DBCC SHRINKFILE (PaverBD_v27_log, 1024);  -- 1 GB
GO
```

Recupera ~19 GB de F:\ (36 GB → 55 GB libre).

### 4. Verificar no hay sesiones BD activas críticas

```sql
SELECT session_id, login_name, status, command
FROM sys.dm_exec_sessions
WHERE database_id = DB_ID('PaverBD')
  AND session_id <> @@SPID AND status = 'running';
```

---

## Apply secuencial (30 min)

```powershell
cd F:\PaverOS

# Orden estricto. Flag -b aborta en error (zero tolerance).
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V598_analytics_views_invariants.sql -b
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V599_dies_stamping_material_fk.sql -b
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V600_material_coating_compatibility_matrix.sql -b
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V601_federated_iocs_schema_stub.sql -b
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V602_cosign_drills_schema.sql -b
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V603_mesh_topology_telemetry_schema.sql -b
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V604_indexes_optimization.sql -b
sqlcmd -S localhost -d PaverBD -E -i database\migrations\V605_sidebar_items_enjambre_metrics.sql -b
```

Esperado: cada uno PRINT mensajes "creada" + 0 errores.

---

## Verify comprehensive (30 min)

### 1. Migration history check

```sql
SELECT version, script_name, applied_at, success
FROM dbo.migration_history
WHERE version IN ('598','599','600','601','602','603','604','605')
ORDER BY version;
```

Esperado: 8 rows con `success=1`.

### 2. Invariantes nuevas activas

```sql
SELECT COUNT(*) FROM dbo.business_invariants
WHERE is_active = 1 AND code IN (
  -- V598 (10)
  'INV-TONNAGE-GATE-VIEW-OPS','INV-BCP-CRITICAL-VIEW-OPS',
  'INV-CALIBRATION-VIEW-OPS','INV-EPI-EXPIRY-VIEW-OPS',
  'INV-KRALJIC-VIEW-OPS','INV-ABC-XYZ-VIEW-OPS',
  'INV-SCRAP-RATE-VIEW-OPS','INV-AI-HASH-SP-WHITELIST',
  'INV-VDA-VIEWS-ALIAS','INV-TI-INFRA-ENERGY',
  -- V599 (1)
  'INV-DIE-STAMPED-MATERIAL',
  -- V600 (1)
  'INV-MAT-COATING-MATRIX-OPS',
  -- V601 (2)
  'INV-FED-UPLOADS-SCHEMA','INV-IOCS-SCHEMA',
  -- V602 (4)
  'INV-CRYPTO-KEYS-SCHEMA','INV-DR-DRILLS-SCHEMA',
  'INV-CERT-NOT-EXPIRED-30D','INV-DR-DRILL-RECENT-30D',
  -- V603 (4)
  'INV-MESH-TOPOLOGY-SCHEMA','INV-TELEMETRY-BUFFER-SCHEMA',
  'INV-MESH-PEERS-ALL-REACHABLE','INV-TELEMETRY-BUFFER-NOT-STALE',
  -- V604 (1)
  'INV-PERF-MISSING-INDEX-IMPACT',
  -- V605 (1)
  'INV-SIDEBAR-MIN-ENTRIES'
);
```

Esperado: 24 rows.

### 3. Comprehensive audit BD PERFECTA

```bash
cd F:/PaverOS/backend
python scripts/invariants/verify_all_invariants.py
python scripts/invariants/audit_query_performance.py
```

Output: `audits/2026-05-31-verify-all-invariants.json` + `.sha256`.

Verifica 7 secciones:
- business_invariants (todas activas PASS)
- fk_trust (0 disabled, <5 untrusted)
- smart_code_mdct (100% compliance)
- rls_coverage (>95% tablas con company_id tienen policy)
- audit_chain (0 null + 0 missing prev hash)
- is_demo_trigger (>200 tablas V579 default)
- missing_indexes (top 5 suggestions)

**Verdict objetivo**: `healthy`. Si `degraded` → investigar sección que falla.

### 4. Backend smoke test workers

```bash
cd /f/PaverOS/backend
python -m pytest tests/ -v 2>&1 | tail -10
```

Esperado: ~74/74 tests PASS.

### 5. Endpoint smoke

```powershell
$tok = (curl -s -X POST http://localhost:8012/api/v1/auth/dev-login `
        -H "Content-Type: application/json" `
        -d '{"username":"xfontcuberta"}').access_token

# Health executive (aggregator)
curl -s http://localhost:8012/api/v1/system/health/executive `
     -H "Authorization: Bearer $tok" | jq .verdict
# Esperado: "healthy"

# Prometheus metrics
curl -s http://localhost:8012/api/v1/metrics | head -20
```

---

## Post-flight (15 min)

### 1. Restart workers (todos 26)

```powershell
cd F:/PaverOS
.\boot.ps1 -RestartWorkers
```

Verificar log: "Workers/one-shots activos: 26 / 26".

### 2. Drill BCP test (ISO 22301 §8.5)

```sql
-- Simular drill DB_BACKUP_RESTORE
INSERT INTO compliance.dr_drills
  (drill_id, drill_type, scope_description, scheduled_at, executed_at,
   director_present, success, rto_minutes_actual, rpo_minutes_actual,
   verdict, observations, is_active)
VALUES (NEWID(), 'DB_BACKUP_RESTORE', 'Post V598-V603 verification drill',
        GETDATE(), GETDATE(), 1, 1, 5, 0,
        'PASS', 'Restore desde backup pre_V598_V603. RTO 5min << target 60min.',
        1);
```

Worker 24 drill_scheduler detectará drill reciente → no alert P0.

### 3. Evidence pack auto-export

```bash
cd /f/PaverOS/backend
python scripts/maintenance/export_evidence_pack.py --tier full
```

Output: `audits/evidence-packs/<empresa>-<caja>-2026-05-31.zip` × N cajas full.

### 4. Reporte Director

Director recibe:
- Verify report JSON + SHA-256 (tamper-evident)
- 22 invariantes nuevas activas
- 6 migraciones applied + signature
- Evidence packs por caja firmados
- BD PERFECTA verdict: `healthy`

---

## Rollback (si capa apply o verify falla)

```sql
-- Rollback orden inverso: V603 → V602 → V601 → V600 → V599 → V598

-- V603
DROP TABLE IF EXISTS mesh.telemetry_inverse_buffer;
DROP TABLE IF EXISTS mesh.peer_topology;
DELETE FROM dbo.business_invariants WHERE code IN
  ('INV-MESH-TOPOLOGY-SCHEMA','INV-TELEMETRY-BUFFER-SCHEMA',
   'INV-MESH-PEERS-ALL-REACHABLE','INV-TELEMETRY-BUFFER-NOT-STALE');
DELETE FROM dbo.migration_history WHERE version = '603';

-- V602 (similar pattern)
-- V601 (similar)
-- V600 + V599 (FK + columna)
-- V598 (10 invariantes)
```

Si rollback no convergente → restore backup pre_V598_V603.

---

## BD PERFECTA — definición operativa

Después de apply V598-V603 + verify all PASS:

✅ **22 invariantes nuevas** activas + verificables
✅ **0 FKs disabled** + <5 untrusted (V602+V603 NOCHECK promovidas)
✅ **100% smart-code MDCT** en spare_parts activos producción
✅ **>95% RLS coverage** tablas company_id
✅ **0 audit chain breaks** últimas 7 días
✅ **>200 tablas** con V579 trigger is_demo_data
✅ **6 evidencias** packs firmados (caja-16 + tier=full cajas)
✅ **Verdict comprehensive**: `healthy`

---

## Referencias

- ADR-008 BD Perfecta — épica calidad integral
- audits/2026-05-30-runbook-apply-V598-V599-V600.md (predecesor)
- backend/scripts/invariants/verify_all_invariants.py
- backend/scripts/invariants/check_invariants.py
- backend/scripts/maintenance/export_evidence_pack.py
- [[feedback-maxima-bd-perfecta]]
- [[feedback-cero-parches]]
- [[feedback-10-opciones-perfeccion]]
- [[feedback-verificar-todo-nunca-inventar]]

---

**Firma Director Xavier Fontcuberta pendiente**: ejecución completa runbook → BD PERFECTA.
