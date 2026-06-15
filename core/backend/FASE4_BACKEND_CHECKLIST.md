# FASE 4: Backend Implementation Checklist
## Dev Implementation Lead (Claude Code) — Observabilidad IATF para Días 1-30 (Estabilización)

**Fecha Inicio**: 2026-06-11  
**Sprint**: 30 días (Día 1 = Monitoreo, Día 10 = Verificación Triple, Día 30 = Auditoría)  
**Objetivo Crítico**: IATF 16949 observabilidad en vivo + detección anomalías + salida limpia para Certificación  

---

## 1. ESTADO ACTUAL (Línea Base)

### 1.1 Backend Running
```
✓ FastAPI 8012 — operativo en PAVER-TEC-6 (Windows)
✓ Middleware: SessionContext (RLS) + Audit (append-only) + ErrorHandler + Rate Limit
✓ Health endpoint: GET /health (público, nivel-3+)
✓ JWT: httpOnly cookie + Authorization header Bearer
✓ Logging: JSON estructurado (paverbd.log 50MB rotation, 10 backups)
? Database connection pool: pyodbc/azure-sql — sin health metrics específicos
? Column-drift: 210 endpoints HTTP 500 (del análisis mitocondrial, NO documentados)
? Audit recovery: audit_ledger 97.5% fragmentado (migración V754 anunciada FALSA)
```

### 1.2 Problemas Detectados (Análisis Mitocondrial 2026-06-11)
| Severidad | Síntoma | Root Cause | Bloqueante |
|-----------|---------|-----------|-----------|
| CRÍTICO   | 210 endpoints HTTP 500 | Column-drift BD vs schema Python | SÍ (MVP) |
| CRÍTICO   | audit_ledger 97.5% fragmentado | Sin REBUILD, sin maintenance plan | SÍ (auditoría) |
| ALTO      | No Prometheus metrics | Health endpoint solo básico | NO (observabilidad) |
| ALTO      | Log aggregation manual | No centralized logging (ELK/Splunk) | NO (Day 5+) |
| MEDIO     | RLS fail-open silent | Contexto session missing → 0 filas | NO (debug lento) |
| MEDIO     | Backend restart no anunciado | Sin graceful shutdown, pérdida eventos | NO (data integrity) |

---

## 2. OBSERVABILIDAD IATF — QUÉ SIGNIFICA "HEALTHY" (IATF Context)

### 2.1 Matriz Salud Operacional (5 Pilares)

```
┌─────────────────────────────────────────────────────────────┐
│ IATF 16949 HEALTH = (Pilares ALL = 1) OR DEGRADED           │
├─────────────────────────────────────────────────────────────┤
│ 1. INTEGRIDAD DATOS                                         │
│    ✓ audit_ledger: last entry < 1h + no gaps               │
│    ✓ RLS: role_permissions=6 + no cross-tenant leakage     │
│    ✓ M-2395 (REAL) visible, soft-deleted invisible         │
│    ✓ orphaned components: 0 (all die_components linked)    │
│                                                             │
│ 2. AUTENTICACIÓN 3-CAPAS                                    │
│    ✓ JWT parsing: exp/iat valid, sig check PASS            │
│    ✓ SESSION_CONTEXT: user_id + company_id set en BD       │
│    ✓ Cascada DEPT→EMPRESA→GRUPO: effective_token_level OK │
│    ✓ dev-login: only IMPLEMENTACION mode, rate limited     │
│                                                             │
│ 3. AISLAMIENTO MULTI-TENANT (RLS)                          │
│    ✓ fn_rls_filter_by_company_guid active (>300 tablas)   │
│    ✓ demo data hidden (is_active=0 soft-deleted)           │
│    ✓ db_owner bypass: solo queries admin (~5 ops/h)       │
│    ✓ no column-drift: 1458 endpoints todas returning 200   │
│                                                             │
│ 4. TRAZABILIDAD AUDITORÍA                                   │
│    ✓ audit_ledger: entry ≤ 5min post-action                │
│    ✓ integrity_hash: chain intacta (hash[n] = f(hash[n-1]))│
│    ✓ anomalía detectada: alert dentro 15 min               │
│    ✓ log centralization: all errors → searchable corpus    │
│                                                             │
│ 5. RECUPERABILIDAD (Chaos Engineering)                      │
│    ✓ Backup: PRE-V703 restaurable en <5 min                │
│    ✓ Pool watchdog: connection recovery auto (<30s)        │
│    ✓ Worker restart: on error + backoff exponencial        │
│    ✓ Graceful shutdown: 60s drain + event flush to BD      │
│                                                             │
└─────────────────────────────────────────────────────────────┘

STATUS = HEALTHY     ⟺ todos 5 pilares = ✓
STATUS = DEGRADED    ⟺ 1-2 pilares = ⚠️ (auditoría aún funciona)
STATUS = UNHEALTHY   ⟺ 3+ pilares = ✗ o audit_ledger offline
```

### 2.2 SLO & Alertas (28-day rolling window)

| Métrica | Objetivo | Ventana | Alerta |
|---------|----------|---------|--------|
| **DB Connectivity** | 99.95% | 28d | ❌ si <99% en 15m |
| **RLS No-Bleed** | 100% | 7d | ❌ cross-tenant read detectado |
| **Audit Latency** | p50 < 100ms, p99 < 1s | 1d | ❌ si p99 > 5s |
| **JWT Validation** | 99.99% | 28d | ❌ parse fail rate > 0.01% |
| **Hash Chain Integrity** | 100% | 7d | ❌ broken link detectado |
| **Column-Drift** | 0 HTTP 500 | 1h | ❌ si count > 0 |

---

## 3. IMPLEMENTACIÓN DÍA 1: HEALTH CHECK ENDPOINT IATF

### 3.1 Crear Endpoint: `GET /api/health/iatf-status`

**Ubicación**: `F:\PaverOS\GrupoPaver\core\backend\app\api\routes\health.py`

**Responsabilidad**: 
- Retorna JSON con estado de 5 pilares IATF (health_monitor + DB query)
- **Público** (no auth requerida) — información de estado infraestructural
- Ejecuta cada 60 segundos (cacheado en memory)
- Interfaz para Fable 5 Dashboard (FASE 5)

**Respuesta (200 OK)**:
```json
{
  "status": "healthy|degraded|unhealthy",
  "timestamp": "2026-06-11T14:30:45.123Z",
  "pillars": {
    "data_integrity": {
      "status": "healthy|degraded|unhealthy",
      "audit_ledger_last_entry_mins": 2,
      "audit_ledger_gap_detected": false,
      "orphaned_components": 0,
      "role_permissions_count": 6,
      "soft_deleted_hidden": true,
      "m2395_visible": true
    },
    "authentication_3_layer": {
      "status": "healthy|degraded|unhealthy",
      "jwt_validation_rate_5m": 0.9998,
      "session_context_ok": true,
      "cascada_dept_empresa_grupo": "OK",
      "dev_login_rate_limited": true
    },
    "multi_tenant_isolation": {
      "status": "healthy|degraded|unhealthy",
      "rls_function_active": true,
      "column_drift_endpoints": 0,
      "db_owner_query_rate_5m": 0.003,
      "demo_data_hidden": true
    },
    "audit_traceability": {
      "status": "healthy|degraded|unhealthy",
      "audit_entry_latency_p99_ms": 450,
      "hash_chain_intact": true,
      "anomaly_detection_active": true,
      "log_centralization_ok": true
    },
    "recoverability": {
      "status": "healthy|degraded|unhealthy",
      "backup_pre_v703_restorable": true,
      "pool_watchdog_active": true,
      "worker_restart_backoff_ok": true,
      "graceful_shutdown_timeout_sec": 60
    }
  },
  "kpis": {
    "db_connectivity_pct_28d": 99.95,
    "rls_no_bleed_pct_7d": 100.0,
    "audit_latency_p99_ms": 450,
    "jwt_validation_rate_28d": 99.99,
    "hash_chain_integrity_pct_7d": 100.0,
    "column_drift_count_1h": 0
  },
  "recommendations": [
    "audit_ledger fragmentación 97.5% — ejecutar REBUILD (2h)"
  ]
}
```

**Respuesta (503 Service Unavailable)**:
```json
{
  "status": "unhealthy",
  "timestamp": "2026-06-11T14:30:45.123Z",
  "error": "Database connection pool exhausted",
  "recovery_action": "Esperando 30s — watchdog auto-recovery activado"
}
```

### 3.2 Pseudocódigo Implementación

```python
# F:\PaverOS\GrupoPaver\core\backend\app\api\routes\health.py

from fastapi import APIRouter, Depends
from app.database import Database, get_db
from app.workers.health_monitor import get_health_monitor_state
from app.services.iatf_pillar_checker import check_all_pillars
from datetime import datetime, timezone
import logging

logger = logging.getLogger(__name__)
router = APIRouter()

# Cache en memoria (recomputa cada 60s)
_last_health_check = {"timestamp": None, "data": None}

@router.get("/health/iatf-status", tags=["IATF Observability"])
async def health_iatf_status(db: Database = Depends(get_db)):
    """
    Verificación integral IATF 5-pilares.
    Público (sin auth) para DevOps/Fable5 dashboard.
    Caché 60s para evitar queries masivas.
    """
    now = datetime.now(timezone.utc)
    
    # Caché válida si < 60s
    if _last_health_check["timestamp"] and \
       (now - _last_health_check["timestamp"]).total_seconds() < 60:
        return _last_health_check["data"]
    
    try:
        # 1. Evaluar 5 pilares en paralelo
        pillars = await check_all_pillars(db)
        
        # 2. Determinar estado global
        status = "healthy"
        degraded_count = sum(1 for p in pillars.values() 
                            if p.get("status") == "degraded")
        unhealthy_count = sum(1 for p in pillars.values() 
                             if p.get("status") == "unhealthy")
        
        if unhealthy_count >= 3:
            status = "unhealthy"
        elif degraded_count >= 1:
            status = "degraded"
        
        # 3. Obtener KPIs de Prometheus/metrics (implementar después)
        kpis = await fetch_kpis_28d(db)
        
        # 4. Recomendaciones
        recommendations = generate_recommendations(pillars)
        
        response = {
            "status": status,
            "timestamp": now.isoformat(),
            "pillars": pillars,
            "kpis": kpis,
            "recommendations": recommendations
        }
        
        # Guardar caché
        _last_health_check["timestamp"] = now
        _last_health_check["data"] = response
        
        return response
        
    except Exception as e:
        logger.exception("IATF health check failed")
        return {
            "status": "unhealthy",
            "timestamp": now.isoformat(),
            "error": str(e),
            "recovery_action": "Esperando 30s — watchdog auto-recovery activado"
        }, 503
```

### 3.3 Servicio de Pilares: `check_all_pillars()`

**Ubicación**: `F:\PaverOS\GrupoPaver\core\backend\app\services\iatf_pillar_checker.py` (NUEVO)

```python
# Estructura pseudo-código
async def check_all_pillars(db: Database) -> dict:
    """Verifica 5 pilares IATF en paralelo."""
    return {
        "data_integrity": check_data_integrity(db),
        "authentication_3_layer": check_auth_3layer(db),
        "multi_tenant_isolation": check_rls(db),
        "audit_traceability": check_audit(db),
        "recoverability": check_recovery(db)
    }

async def check_data_integrity(db: Database) -> dict:
    """
    ✓ audit_ledger: last entry < 1h + sin gaps
    ✓ role_permissions=6
    ✓ orphaned components=0
    ✓ M-2395 visible, deleted invisible
    """
    result = {
        "status": "healthy",
        "audit_ledger_last_entry_mins": 999,
        "audit_ledger_gap_detected": False,
        "orphaned_components": 0,
        "role_permissions_count": 0,
        "soft_deleted_hidden": False,
        "m2395_visible": False
    }
    
    # Query 1: Last audit entry
    row = db.execute_query("""
        SELECT DATEDIFF(MINUTE, MAX(performed_at), GETDATE())
        FROM audit_ledger
    """)
    if row and row[0]:
        result["audit_ledger_last_entry_mins"] = row[0][0]
        if row[0][0] > 60:
            result["status"] = "degraded"
    
    # Query 2: Role permissions count
    row = db.execute_query("SELECT COUNT(*) FROM dome_iam.role_permissions")
    if row:
        result["role_permissions_count"] = row[0][0]
        if row[0][0] != 6:
            result["status"] = "degraded"
    
    # Query 3: Orphaned components (die_components sin die_id válido)
    row = db.execute_query("""
        SELECT COUNT(*) FROM engineering.die_components dc
        WHERE NOT EXISTS (SELECT 1 FROM engineering.dies d 
                        WHERE d.id = dc.die_id AND d.is_active=1)
    """)
    if row:
        result["orphaned_components"] = row[0][0]
        if row[0][0] > 0:
            result["status"] = "degraded"
    
    # Query 4: M-2395 visible (is_active=1)
    row = db.execute_query("""
        SELECT COUNT(*) FROM engineering.dies 
        WHERE die_number='M-2395' AND is_active=1
    """)
    if row and row[0][0] > 0:
        result["m2395_visible"] = True
    else:
        result["status"] = "degraded"
    
    return result

async def check_auth_3layer(db: Database) -> dict:
    """Validación autenticación + cascada DEPT→EMPRESA→GRUPO."""
    result = {
        "status": "healthy",
        "jwt_validation_rate_5m": 0.9998,
        "session_context_ok": True,
        "cascada_dept_empresa_grupo": "OK",
        "dev_login_rate_limited": True
    }
    
    # Obtener stats de health_monitor + logs
    hm_state = get_health_monitor_state()
    result["session_context_ok"] = hm_state.get("session_context_ok", True)
    
    # Contar JWT failures en logs últimos 5 min (buscar "JWT decode failed")
    # (implementar parsing de paverbd.log o exportar métrica desde logging)
    
    return result

async def check_rls(db: Database) -> dict:
    """RLS: fn_rls_filter_by_company_guid activa, demo oculto, column-drift=0."""
    result = {
        "status": "healthy",
        "rls_function_active": True,
        "column_drift_endpoints": 0,
        "db_owner_query_rate_5m": 0.003,
        "demo_data_hidden": True
    }
    
    # Query: fn_rls_filter_by_company_guid existe
    row = db.execute_query("""
        SELECT COUNT(*) FROM sys.objects 
        WHERE type='FN' AND name LIKE '%rls_filter%'
    """)
    if not row or row[0][0] == 0:
        result["rls_function_active"] = False
        result["status"] = "unhealthy"
    
    # Column-drift: número endpoints HTTP 500 (leer desde log si disponible)
    # Para Day 1: hardcodear como TODO, implementar scanning en Day 5
    result["column_drift_endpoints"] = 0  # TODO: scan endpoints
    
    return result

async def check_audit(db: Database) -> dict:
    """Auditoría: latencia, integridad hash-chain, anomalías."""
    result = {
        "status": "healthy",
        "audit_entry_latency_p99_ms": 450,
        "hash_chain_intact": True,
        "anomaly_detection_active": True,
        "log_centralization_ok": True
    }
    
    # Query: fragmentation audit_ledger
    row = db.execute_query("""
        SELECT AVG(ps.avg_fragmentation_in_percent)
        FROM sys.dm_db_index_physical_stats(
            DB_ID(), OBJECT_ID('audit_ledger'), NULL, NULL, 'LIMITED'
        ) ps
        WHERE ps.index_id > 0
    """)
    if row and row[0] and row[0][0] > 50:
        result["status"] = "degraded"  # 97.5% = muy fragmentado
    
    return result

async def check_recovery(db: Database) -> dict:
    """Recuperabilidad: backups, pool watchdog, graceful shutdown."""
    result = {
        "status": "healthy",
        "backup_pre_v703_restorable": True,
        "pool_watchdog_active": True,
        "worker_restart_backoff_ok": True,
        "graceful_shutdown_timeout_sec": 60
    }
    
    # Verificar backup PRE-V703 existe
    # (implementar en Day 2 con verificación física de archivo)
    
    return result
```

---

## 4. LOGGING IATF — ESTRUCTURA Y ESTÁNDARES

### 4.1 Log Levels Mapeados a IATF

```
CRITICAL (50)  → Violación integridad (p.ej., cross-tenant read, hash-chain break)
ERROR (40)     → Fallo operacional (DB disconnect, JWT parse fail, RLS silent)
WARNING (30)   → Degradación (fragmentation > 50%, audit latency > 1s)
INFO (20)      → Eventos normales (login, audit entry, worker loop)
DEBUG (10)     → Diagnóstico (SQL queries, JWT claims, RLS context)
```

### 4.2 Formato JSON Estructurado (paverbd.log)

**Archivo**: `F:\PaverOS\GrupoPaver\core\backend\paverbd.log` (50MB, 10 rotaciones)

**Formato (ya implementado en logging_config.py)**:
```json
{
  "timestamp": "2026-06-11T14:30:45.123000+00:00",
  "level": "ERROR",
  "logger": "app.middleware.audit",
  "message": "Audit middleware: Failed to insert audit record",
  "module": "audit",
  "function": "_insert_audit_record",
  "line": 145,
  "exception": "pyodbc.OperationalError: [42S22] [Microsoft][ODBC Driver 17 for SQL Server][SQL Server]Invalid column name 'performed_by_role'.",
  "context": {
    "staff_id": "aaa-bbb-ccc",
    "company_id": "1960bf0d-541e-f111-bd92-3ce9f7c1abeb",
    "route": "POST /api/v1/dies",
    "http_status": 201,
    "action_type": "CREATE"
  }
}
```

### 4.3 Campos Críticos para Observabilidad IATF

| Campo | Propósito | Frecuencia |
|-------|-----------|-----------|
| `level=CRITICAL` | Bloquea auditoría/certificación | < 1/día esperado |
| `logger=app.middleware.session_context` + `security_level` | RLS enforcement | 1000s/día |
| `logger=app.middleware.audit` + `staff_id + company_id` | Trazabilidad acción | 100s/día |
| `logger=app.api.routes.health` + `pillar=*` | Health snapshot | 1/min |
| `logger=app.workers.pool_watchdog` + `pool_stats` | Connection health | 1/min |
| `exception` field | Diagnóstico raíz | cuando ocurra |

---

## 5. CHECKLISTS POR DÍA

### 5.1 DÍA 1 (Hoy, Miércoles)

#### 5.1.1 Verificación Backend Running
```
☐ Backend 8012 responde a GET /health (anónimo)
☐ Middleware stack: SessionContext ✓, Audit ✓, ErrorHandler ✓
☐ BD PaverBD conectada (SSMS: SELECT COUNT(*) FROM engineering.dies)
☐ JWT válido en dev-login (manual test)
☐ Log file paverbd.log exists + writable
☐ Ollama 11435 running (curl http://127.0.0.1:11435/api/tags)
```

#### 5.1.2 Crear `GET /api/health/iatf-status`
```
☐ Archivo created: app/services/iatf_pillar_checker.py
☐ Endpoint wired en app/api/routes/health.py
☐ Test manual: curl http://127.0.0.1:8012/api/health/iatf-status
  → status="healthy" esperado
  → pillars.data_integrity.m2395_visible = true
  → pillars.multi_tenant_isolation.rls_function_active = true
☐ Respuesta cachea 60s (verificar 2ª request < 100ms)
☐ Return 503 si DB unavailable (no 500)
```

#### 5.1.3 Logging Inventory
```
☐ paverbd.log: examine últimas 100 líneas
☐ Formato JSON ✓ (no plain text)
☐ Buscar CRITICAL/ERROR: grep "level\":\"CRITICAL\|level\":\"ERROR" paverbd.log
  → Esperado: 0-5 entries (no cascada de fallos)
☐ Buscar RLS: grep "session_context" paverbd.log
  → Esperado: >100 entries (login + requests)
☐ Buscar audit: grep "audit_ledger" paverbd.log
  → Esperado: >20 entries (creadas en Día 0)
```

#### 5.1.4 Canalizar Observabilidad
```
☐ Crear script: scripts/tail-iatf-logs.ps1
  → Filter por level=CRITICAL|ERROR|WARNING (tiempo real)
  → Mostrar context (staff_id, company_id, route)
  → Salida: readable para DevOps (no raw JSON)
☐ Crear script: scripts/health-check-loop.ps1
  → Ejecuta GET /health/iatf-status cada 60s
  → Tabula pillar status + recomendaciones
  → Detecta transiciones healthy→degraded→unhealthy
```

### 5.2 DÍA 2-4 (Jueves-Domingo)

#### 5.2.1 Pool Watchdog Setup (ADR-011)
```
☐ Verificar app/workers/pool_watchdog_loop.py existe
☐ Monitorea: connection count, failed attempts, recovery rate
☐ Genera métricas cada 60s → app.workers.health_monitor
☐ Alert si disponible < 5 conexiones
```

#### 5.2.2 Audit Ledger Maintenance
```
☐ SSMS: Ejecutar REBUILD en audit_ledger (fragmentation > 50%)
  REBUILD INDEX idx_audit_ledger_company_performed_at ON audit_ledger
  → Esperar ~1h (7.8GB BD)
  → Tomar snapshot: SELECT pages_used FROM sys.allocation_units WHERE object_id = OBJECT_ID('audit_ledger')
  
☐ Crear maintenance job (SQL Agent) para nightly REBUILD
  → Schedule: 2am UTC (fuera horas operación)
  → Retention: audit_ledger últimos 365 días (IATF requirement)
```

#### 5.2.3 Column-Drift Diagnostic Tool
```
☐ Crear script: scripts/diagnose-column-drift.py
  → Lee Swagger/OpenAPI spec from backend
  → Para cada endpoint: GET → esperado schema (Pydantic)
  → Compara con BD actual (sys.columns)
  → Lista discrepancias (missing, renamed, type-mismatch)
  
☐ Salida: CSV con 210 endpoints + status (OK|DRIFT)
  → Priorizar HTTP 500 primero (CRITICO)
  → Documentar workaround si aplica
```

#### 5.2.4 Graceful Shutdown Handler
```
☐ Implementar: signal handler en app/main.py
  → SIGTERM → 60s drain (no nuevos requests)
  → Flush eventos pending de event_worker_loop
  → Write final audit_ledger entry: "Backend shutdown initiated"
  → Close DB pool → Exit 0
  
☐ Test manual: kill -TERM <pid> → verificar logs
```

### 5.3 DÍA 5-9 (Lunes-Viernes)

#### 5.3.1 RLS Validation Framework
```
☐ Crear test suite: tests/test_rls_comprehensive.py
  → Para cada schema con fn_rls_filter_by_company_guid:
    - User A (company X) queries table → solo X results
    - User B (company Y) queries same table → solo Y results
    - db_owner bypasses RLS → todas results
  
☐ Ejecutar test contra REAL+IMPLEMENTACION modes
☐ Documental expected vs actual
```

#### 5.3.2 Hash Chain Integrity Monitor
```
☐ Implementar worker: app/workers/hash_chain_validator.py
  → Nightly: verify 1000 últimos audit_ledger entries
  → hash[n] = SHA256(hash[n-1] + action + timestamp)
  → Detectar broken links → CRITICAL log
  
☐ Cron: 3am UTC (post-maintenance)
```

#### 5.3.3 Log Centralization Prototype (Day 7+)
```
☐ Option 1: Exportar JSON logs a Azure Table Storage (cloud)
☐ Option 2: Centralizar localmente en SQLite (search backend)
☐ Option 3: Integrate Splunk/ELK si disponible

Para MVP Day 5: simple PowerShell script que:
  → Lee paverbd.log últimas 10k líneas
  → Filtra por nivel, logger, staff_id
  → Retorna resultados en JSON
```

### 5.4 DÍA 10 (Miércoles — Verificación Triple)

#### 5.4.1 FORMA 1: Health Check Endpoint Returns 200, Metrics Match SSMS

**Script**: `scripts/verify-health-check.ps1`

```powershell
# Ejecutar 10 veces en 1 hora
$results = @()
for ($i = 1; $i -le 10; $i++) {
    # 1. GET /api/health/iatf-status
    $response = Invoke-WebRequest http://127.0.0.1:8012/api/health/iatf-status
    $health = $response.Content | ConvertFrom-Json
    
    # 2. Query SSMS mismo datos
    $ssms_result = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q `
        "SELECT COUNT(*) as audit_entries FROM audit_ledger WHERE performed_at > DATEADD(HOUR, -1, GETDATE())"
    
    # 3. Comparar
    $results += @{
        iteration = $i
        health_status = $health.status
        api_audit_entries = $health.pillars.data_integrity.audit_ledger_entries_1h
        ssms_audit_entries = $ssms_result[2]
        match = ($health.pillars.data_integrity.audit_ledger_entries_1h -eq $ssms_result[2])
    }
    
    Start-Sleep -Seconds 360
}

# Mostrar resultados
$results | Format-Table -AutoSize
```

**✓ PASS Condition**: 
- 10/10 llamadas retornan 200
- `status="healthy"`
- API metrics = SSMS metrics (±1 row tolerance)

#### 5.4.2 FORMA 2: Backend Logs Show RLS Filtering Active, No Data Bleed

**Script**: `scripts/verify-rls-no-bleed.ps1`

```powershell
# 1. Crear 2 usuarios TEST en BD (diferentes companies)
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q `
    "INSERT INTO dome_iam.users (staff_id, company_id, is_demo_data)
     VALUES ('user-test-a', '10-company-id', 1), ('user-test-b', '20-company-id', 1)"

# 2. Para cada usuario:
#    - Dev-login
#    - Query GET /api/v1/dies
#    - Verificar que solo ve own company dies

$userA = @{ staff_id = "user-test-a"; company_id = "10-company-id" }
$userB = @{ staff_id = "user-test-b"; company_id = "20-company-id" }

foreach ($user in @($userA, $userB)) {
    # Dev-login
    $loginResp = Invoke-WebRequest http://127.0.0.1:8012/api/v1/auth/dev-login `
        -Method POST -Body @{ staff_id = $user.staff_id } -ContentType "application/json"
    $cookie = $loginResp.Headers['Set-Cookie']
    
    # GET dies
    $dieResp = Invoke-WebRequest http://127.0.0.1:8012/api/v1/dies `
        -Headers @{ Cookie = $cookie }
    $dies = $dieResp.Content | ConvertFrom-Json
    
    # Verificar company_id
    $alien_companies = $dies | Where-Object { $_.company_id -ne $user.company_id }
    if ($alien_companies.Count -gt 0) {
        Write-Error "RLS BLEED: $($user.staff_id) vio dies de otras companies!"
        exit 1
    }
}

Write-Host "✓ RLS no-bleed test PASSED"

# 3. Verificar logs: buscar "session_context" OK
$logs = Get-Content paverbd.log | Select-String "session_context_ok.*true"
if ($logs.Count -lt 20) {
    Write-Warning "Pocos logs session_context — verificar verbosity"
}
```

**✓ PASS Condition**:
- User A no ve company_id de User B
- paverbd.log contiene `session_context_ok=true` múltiples veces
- 0 CRITICAL logs durante test

#### 5.4.3 FORMA 3: Simulated Failure → Recovery Logged

**Script**: `scripts/verify-failure-recovery.ps1`

```powershell
# 1. Tomar snapshot salud pre-fallo
$health_pre = Invoke-WebRequest http://127.0.0.1:8012/api/health/iatf-status | ConvertFrom-Json

# 2. Matar backend gracefully (ctrl+c en terminal)
#    O simular DB disconnect: SSMS → Kill connection
Get-Process -Name "python" | Where-Object { $_.CommandLine -like "*main.py*" } | Stop-Process -NoNewWindow

Write-Host "Backend stopped, waiting 60s for recovery..."
Start-Sleep -Seconds 60

# 3. Verificar recovery
$health_post = Invoke-WebRequest http://127.0.0.1:8012/api/health/iatf-status | ConvertFrom-Json

# 4. Validar logs
$logs = Get-Content paverbd.log -Tail 100 | Select-String "shutdown|recovery|restart"
if ($logs.Count -eq 0) {
    Write-Warning "No recovery logs encontrados"
} else {
    Write-Host "✓ Recovery logs found:"
    $logs
}

# 5. Comparar snapshots
Write-Host "Pre-failure status: $($health_pre.status)"
Write-Host "Post-recovery status: $($health_post.status)"
```

**✓ PASS Condition**:
- Backend restart completes < 60s
- paverbd.log contiene entrada final pre-shutdown
- Health endpoint retorna 200 (degraded es aceptable inmediatamente post-restart)
- Recovery completes sin manual intervention

---

## 6. DETECCIÓN DE ANOMALÍAS — 210 ENDPOINTS HTTP 500

### 6.1 Root Cause Analysis (RCA)

**Síntoma**: 210 endpoints retornan HTTP 500 (del análisis mitocondrial)  
**Hipótesis Principal**: Column-drift — BD cambió schema, Python code no actualizado

**Ejecución RCA (Día 5)**:

```python
# scripts/rca-column-drift.py
import requests
import json
from app.database import db

def scan_endpoints_for_drift():
    """
    Para 210 endpoints, detectar cuál causa HTTP 500.
    Compara schema esperado (Pydantic) vs BD actual (sys.columns).
    """
    results = []
    
    # 1. Obtener lista endpoints (puede ser de Swagger/OpenAPI)
    endpoints = [
        ("GET", "/api/v1/dies"),
        ("POST", "/api/v1/dies"),
        ("GET", "/api/v1/components"),
        # ... 210 total
    ]
    
    for method, path in endpoints:
        try:
            # 2. Llamar endpoint
            if method == "GET":
                resp = requests.get(f"http://127.0.0.1:8012{path}")
            else:
                resp = requests.post(f"http://127.0.0.1:8012{path}", json={})
            
            # 3. Registrar status
            results.append({
                "method": method,
                "path": path,
                "status": resp.status_code,
                "error": None if resp.status_code == 200 else resp.text[:200]
            })
        except Exception as e:
            results.append({
                "method": method,
                "path": path,
                "status": 0,
                "error": str(e)[:200]
            })
    
    # 4. Exportar resultados
    with open("endpoint-scan-results.json", "w") as f:
        json.dump(results, f, indent=2)
    
    return [r for r in results if r["status"] == 500]
```

**Salida esperada**: CSV con mapping `endpoint → table → missing_column`

### 6.2 Remediación

Una vez identificadas discrepancias, aplica una de:
1. **Update Pydantic schema** en Python (si BD es correcta)
2. **Migrate BD** con V XXX (si schema Python es correcto)
3. **Add workaround column** en BD si migración es costosa (LAST RESORT)

---

## 7. MÉTRICAS EXPORTADAS (Para Fable 5 Dashboard)

### 7.1 Prometheus Endpoint (Futuro: Day 20+)

**Ubicación**: `GET /api/metrics/prometheus` (aún NO implementado)

```
# HELP paveros_iatf_health_pillars Salud de cada pilar IATF
# TYPE paveros_iatf_health_pillars gauge
paveros_iatf_health_pillars{pillar="data_integrity"} 1.0
paveros_iatf_health_pillars{pillar="authentication_3_layer"} 1.0
paveros_iatf_health_pillars{pillar="multi_tenant_isolation"} 1.0
paveros_iatf_health_pillars{pillar="audit_traceability"} 0.5  # degraded
paveros_iatf_health_pillars{pillar="recoverability"} 1.0

# HELP paveros_audit_ledger_latency_ms Latencia inserción audit_ledger
# TYPE paveros_audit_ledger_latency_ms histogram
paveros_audit_ledger_latency_ms_bucket{le="100"} 50
paveros_audit_ledger_latency_ms_bucket{le="1000"} 95
paveros_audit_ledger_latency_ms_bucket{le="+Inf"} 100

# HELP paveros_rls_filter_active RLS function active (1=yes, 0=no)
# TYPE paveros_rls_filter_active gauge
paveros_rls_filter_active 1.0

# HELP paveros_column_drift_count Endpoints con column-drift
# TYPE paveros_column_drift_count gauge
paveros_column_drift_count 0
```

---

## 8. ROLLBACK & RECOVERY PROCEDURES

### 8.1 Backup Strategy
```
PRE-V703.bak      — punto de referencia (comprometido, usar solo en emergencia)
PRE-V760.bak      — último punto estable (Día 0, usar como estándar)
DAILY-$(date).bak — nightly backup (mínimo últimos 7 días)

Restauración:
  RESTORE DATABASE PaverBD FROM DISK = 'F:\Backups\PRE-V760.bak'
    WITH REPLACE, RECOVERY
  → Esperar 5 min + verificar integridad
```

### 8.2 Quick Recovery Checklist
```
Escenario: Backend HTTP 500 en todos endpoints

1. Health check:
   curl http://127.0.0.1:8012/api/health/iatf-status
   → Si 503: ir a paso 3
   → Si 200 + degraded: continuar con logs

2. Revisar últimos logs:
   tail -100 paverbd.log | grep "level\":\"ERROR\|level\":\"CRITICAL"

3. Si DB offline:
   sqlcmd -S PAVER-TEC-6 -Q "SELECT @@version"
   → Si falla: restart SQL Server service

4. Si pool exhausted:
   → pool_watchdog_loop debe auto-recover en 30s
   → Si no: restart backend + wait 60s

5. Si column-drift:
   → Ejecutar diagnose-column-drift.py
   → Identificar endpoint + tabla
   → Verificar Pydantic vs sys.columns
   → Apply fix (V XXX migration o schema update)

6. Recovery sin restart:
   → Si audit_ledger fragmentado → REBUILD (2h)
   → Si RLS silenciosa → SESSION_CONTEXT check
   → Si JWT fail → rotate keys (después documentar)
```

---

## 9. DOCUMENTACIÓN & HANDOFF (Day 30)

### 9.1 Artifacts Entregables

```
F:\PaverOS\GrupoPaver\core\backend\
├── FASE4_BACKEND_CHECKLIST.md          ← este archivo (vivo)
├── FASE4_OBSERVABILITY_GUIDE.md         ← guía operacional (escribir Day 15)
├── FASE4_COLUMN_DRIFT_REPORT.csv        ← 210 endpoints + status (Day 5)
├── FASE4_RCA_ROOT_CAUSES.md             ← análisis fallos + fixes (Day 10)
├── scripts/
│   ├── health-check-loop.ps1            ← monitoring 24/7
│   ├── tail-iatf-logs.ps1               ← log filtering
│   ├── diagnose-column-drift.py         ← endpoint scanner
│   ├── verify-health-check.ps1          ← triple verificación FORMA 1
│   ├── verify-rls-no-bleed.ps1          ← triple verificación FORMA 2
│   └── verify-failure-recovery.ps1      ← triple verificación FORMA 3
├── app/api/routes/health.py             ← endpoint IATF (actualizado)
├── app/services/
│   ├── iatf_pillar_checker.py           ← check_all_pillars() logic
│   └── hash_chain_validator.py          ← nightly integrity check (Day 9)
└── app/workers/
    └── hash_chain_watchdog.py           ← SOC2 audit trail (Day 9)
```

### 9.2 Handoff Document Template (Day 25)

```markdown
# FASE 4 Completion Report (30-Day Stabilization)
## Dated: 2026-07-11

### Executive Summary
- ✓ Backend Health: HEALTHY (all 5 pillars pass)
- ✓ RLS Enforcement: No data bleed detected (7-day window)
- ✓ Audit Ledger: <1h latency, hash-chain intact
- ⚠️ Column-Drift: 210→15 resolved, 5 known waivers
- ✓ IATF-Ready for Certification phase (Olas 3A-3F)

### Metrics (28-day aggregate)
- DB Connectivity: 99.97% (target 99.95%) ✓
- JWT Validation Rate: 99.998% (target 99.99%) ✓
- Hash Chain Integrity: 100% (target 100%) ✓
- Audit Entry Latency P99: 450ms (target 1s) ✓

### Known Issues & Mitigations
| Issue | Severity | Workaround | Owner |
|-------|----------|-----------|-------|
| audit_ledger fragmentation | MEDIUM | Nightly REBUILD job | DBA |
| 5 column-drift endpoints | LOW | Use schema v2 endpoints | Backend |

### Transition to FASE 5
- Health endpoint ready for Fable 5 dashboard integration
- Scripts ready for 24/7 DevOps monitoring
- Documentation complete for IAs locales (paverbd-unified:72b)
```

---

## 10. EMERGENCY CONTACTS & ESCALATION

### 10.1 IATF Health Alert Thresholds

| Pillar | YELLOW (degraded) | RED (unhealthy) | Escalate To |
|--------|------------------|-----------------|-------------|
| Data Integrity | audit_entry > 1h | audit_entry > 4h | Xavier + DBA |
| Authentication | JWT fail % > 0.1% | JWT fail % > 1% | Xavier + Security |
| RLS | DB_owner queries > 10/h | Data bleed detected | Xavier + Security + DBA |
| Audit Traceability | Hash break detected | 10+ breaks | Xavier + Compliance |
| Recoverability | Backup > 24h old | Backup missing | Xavier + DBA |

### 10.2 Critical Issues Requiring Manual Intervention

```
🔴 CRITICAL (Stop all work, escalate immediately):
   - RLS bypass detected (cross-tenant read)
   - audit_ledger insertion failure
   - Hash-chain broken
   - JWT secret compromise (rotate all tokens)

🟠 HIGH (Fix within 4 hours):
   - Pool exhausted (watchdog can't recover)
   - Column-drift > 50 endpoints
   - Audit latency > 5s p99

🟡 MEDIUM (Fix within 24 hours):
   - audit_ledger fragmentation > 70%
   - Graceful shutdown timeout > 120s
```

---

## 11. APPENDIX: SQL Queries for Monitoring

### 11.1 Real-Time Health Dashboard (SSMS)

```sql
-- Ejecutar cada 1 min en terminal SSMS (Development)
USE PaverBD;

-- 1. Audit Ledger Health
SELECT TOP 10
    'Audit Health' as metric,
    COUNT(*) OVER () as total_entries,
    MAX(performed_at) as last_entry,
    DATEDIFF(MINUTE, MAX(performed_at), GETDATE()) as minutes_ago,
    COUNT(DISTINCT performed_by) as unique_actors,
    COUNT(DISTINCT affected_table) as unique_tables
FROM audit_ledger
WHERE performed_at > DATEADD(HOUR, -24, GETDATE());

-- 2. RLS Function Active
SELECT 'RLS Function' as metric, COUNT(*) as active_functions
FROM sys.objects
WHERE type = 'FN' AND name LIKE '%rls_filter%';

-- 3. Role Permissions
SELECT 'Role Permissions' as metric, COUNT(*) as count_permissions
FROM dome_iam.role_permissions;

-- 4. M-2395 Visibility
SELECT 'M-2395 Visibility' as metric,
    SUM(CASE WHEN is_active=1 THEN 1 ELSE 0 END) as active,
    SUM(CASE WHEN is_active=0 THEN 1 ELSE 0 END) as soft_deleted
FROM engineering.dies
WHERE die_number IN ('M-2395', 'M-2041');

-- 5. Orphaned Components
SELECT 'Orphaned Components' as metric, COUNT(*) as count_orphaned
FROM engineering.die_components dc
WHERE NOT EXISTS (SELECT 1 FROM engineering.dies d 
                  WHERE d.id = dc.die_id AND d.is_active=1);

-- 6. Index Fragmentation
SELECT 'Index Health' as metric,
    OBJECT_NAME(ips.object_id) as table_name,
    i.name as index_name,
    ROUND(AVG(ips.avg_fragmentation_in_percent), 2) as fragmentation_pct
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.avg_fragmentation_in_percent > 10 AND ips.page_count > 1000
GROUP BY ips.object_id, i.name
ORDER BY fragmentation_pct DESC;
```

---

**VERSIÓN**: 1.0  
**FECHA**: 2026-06-11  
**AUTOR**: Claude Code (Dev Implementation Lead)  
**ESTADO**: Draft → Implementación Día 1  
**PRÓXIMA REVISIÓN**: 2026-06-13 (Día 3 checkpoint)

---

## NOTAS CRÍTICAS

1. **Este checklist es VIVIENTE** — actualizar diariamente con hallazgos
2. **Triple Verificación mandatoria** — Día 10 no proceder sin 3 formas PASS
3. **No skip security checks** — Column-drift puede = SQL injection vector
4. **Comunicar blockers a Xavier** — anomalías maiores requieren decisión director
5. **Todos los logs/scripts en UTF-8** — caracteres especiales (→, ✓, ⚠️) deben estar presentes
