# PHASE 2 — API Contract Design (RESUMEN EJECUTIVO)

**Fase:** 2 (Diseño del contrato API)  
**Arquitecto:** OPUS  
**Fecha:** 2026-07-02  
**Status:** ✅ COMPLETO — LISTO PARA FASE 3 (Implementación Sonnet)  

---

## 📦 ENTREGABLES (4 Documentos)

### 1. **PHASE_2_API_CONTRACT_DIES_ENDPOINTS.md** (Principal)

Especificación **OpenAPI-style** de los 6 endpoints nuevos:

- **Endpoint 1:** `GET /api/v1/dies/stats` — KPIs agregados
- **Endpoint 2:** `GET /api/v1/dies/{id}/wear-status` — Desgaste proyectado
- **Endpoint 3:** `GET /api/v1/dies/{id}/cost-summary` — Desglose de costo
- **Endpoint 4:** `POST /api/v1/dies/{id}/clone` — Clonar troquel
- **Endpoint 5:** `POST /api/v1/dies/{id}/status-transition` — Máquina de estados (11 válidas, 9 prohibidas)
- **Endpoint 6:** `PUT /api/v1/dies/{id}/maintenance-plan` — Actualizar schedule

**Incluye:**
- Request/response schemas JSON
- Path/query parameters
- HTTP status codes (200, 403, 404, 422, 429, 500)
- Rate limiting (user vs admin)
- RLS matrix (fail-closed)
- State machine diagram (design → manufacturing → active → maintenance → retired → scrapped)
- Decoradores requeridos
- Error handling
- Plan de pruebas (unit + integration)

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/PHASE_2_API_CONTRACT_DIES_ENDPOINTS.md`

---

### 2. **PHASE_2_PYDANTIC_SCHEMAS_DIES.py** (Pseudocode)

Esquemas Pydantic **100% completos** listos para copy-paste a `app/schemas/dies.py`:

```python
# Enumeraciones
- DieStatusEnum (6 valores)
- MaintenanceTypeEnum (5 tipos)
- AlertLevelEnum (4 niveles)
- VALID_DIE_TRANSITIONS (matriz de estados)

# Endpoint 1 (Stats)
- DieStatsResponse

# Endpoint 2 (Wear)
- DieWearStatusResponse

# Endpoint 3 (Cost)
- DieCostBreakdown
- DieCostSummaryResponse

# Endpoint 4 (Clone)
- DieCloneRequest (con @field_validator smart_code)
- DieClonedComponent
- DieCloneResponse

# Endpoint 5 (Status Transition)
- DieStatusTransitionRequest (con validators)
- DieStatusTransitionResponse

# Endpoint 6 (Maintenance Plan)
- DieMaintenancePlanRequest (con @field_validator fecha futura)
- DieMaintenancePlanPrevious
- DieMaintenancePlanUpdated
- DieMaintenancePlanResponse

# Helpers
- validate_rls_company_id()
- validate_state_transition()
```

**Incluye:**
- Docstrings detallados
- Field validators (smart_code format, fecha futura, status válido, etc.)
- ConfigDict (JSON encoders)
- Type hints completos
- Ejemplos JSON en docstrings

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/PHASE_2_PYDANTIC_SCHEMAS_DIES.py`

---

### 3. **PHASE_2_BUG_ANALYSIS_DIE_NUMBER_GENERATOR.md** (CRÍTICO)

Análisis exhaustivo del **BUG CRÍTICO IDENTIFICADO**:

**Problema:** `generate_die_number()` NO filtra por `company_id` → **colisiones entre companies**

**Impacto:**
- 🔴 RLS fail-open (usuario A ve troqueles de Company B vía die_number collision)
- 🔴 Data leak (M-0042 en Company 1 = M-0042 en Company 2 → mismo número)
- 🔴 Business logic roto (reportes de troqueles "únicos" no lo son)
- 🔴 Auditoría imposible (dome_audit.audit_log mezcla companies)

**Solución:**
```python
# ❌ ANTES
def generate_die_number(db: Database, prefix: str = "M") -> str:

# ✅ DESPUÉS
def generate_die_number(db: Database, company_id: UUID, prefix: str = "M") -> str:
    # SQL: WHERE company_id = ? AND die_number LIKE ...
```

**Validación post-fix:**
```sql
SELECT die_number, COUNT(DISTINCT company_id)
FROM engineering.dies
GROUP BY die_number
HAVING COUNT(DISTINCT company_id) > 1;
-- Esperado: 0 filas
```

**Status:** BLOQUEANTE → Fix REQUERIDO antes de Endpoint 4 (clone)

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/PHASE_2_BUG_ANALYSIS_DIE_NUMBER_GENERATOR.md`

---

### 4. **PHASE_2_DECORATORS_REQUIRED.md** (Middleware)

Especificación **COMPLETA** de decoradores requeridos:

#### Existentes (reutilizar):
- `@catch_api_errors` — Manejo uniforme de excepciones (400, 403, 404, 422, 500, 503)
- `@require_permission("gmao.read" | "gmao.write")` — Validación de permisos
- `@require_security_level(N)` — L1-L6 (Lectura, Técnico, Supervisor, Manager, Soberano, DEITY)

#### Nuevos (implementar):
- `@rate_limit(user=X, admin=Y)` — Dinámico por security_level
  * Lectura (L < 4): 1-5 req/min
  * Admin (L >= 4): 10-20 req/min
  * Respuesta: `429 Too Many Requests` + `Retry-After` header

- `@log_action(action, action_type, entity_type, entity_id_param)` — Auditoría automática
  * Loguea a: `/logs/backend-service.log` + `dome_audit.audit_log` (BD)
  * Campos: timestamp, staff_id, email, company_id, action, entity_id, ip_address, http_method, http_path, http_status, duration_ms

#### Stack correcto (orden importa):
```python
@router.METHOD("/path")
@catch_api_errors                              # 1. Inner (captura ALL)
@require_permission("...")                     # 2. Validar permiso
@require_security_level(N)                     # 3. Validar nivel
@rate_limit(user=X, admin=Y)                  # 4. Rate limit
@log_action("ACTION", ...)                     # 5. Auditoría (logged último)
async def endpoint(...):                       # 6. Lógica (ejecuta último)
```

**Incluye:**
- Pseudocode completo (@rate_limit y @log_action)
- HTTP status codes (429 rate limit, auditoría en errores)
- Tabla decoradores por endpoint
- Tests para cada decorador
- Redis/in-memory cache strategy

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/PHASE_2_DECORATORS_REQUIRED.md`

---

## 🎯 TABLA RESUMEN: 6 ENDPOINTS

| # | Endpoint | Method | Permiso | Level | RLS | Rate Limit | Status Machine |
|---|----------|--------|---------|-------|-----|-----------|------------------|
| 1 | `/dies/stats` | GET | gmao.read | 1+ | ✅ | 1/10 | - |
| 2 | `/dies/{id}/wear-status` | GET | gmao.read | 1+ | ✅ | 5/20 | - |
| 3 | `/dies/{id}/cost-summary` | GET | gmao.read | 1+ | ✅ | 5/20 | - |
| 4 | `/dies/{id}/clone` | POST | gmao.write | 2+ | ✅ | 2/10 | - |
| 5 | `/dies/{id}/status-transition` | POST | gmao.write | 2+ | ✅ | 3/15 | ✅ (11/9) |
| 6 | `/dies/{id}/maintenance-plan` | PUT | gmao.write | 2+ | ✅ | 3/15 | - |

**Leyenda:**
- **Permiso:** gmao.read (lectura) | gmao.write (escritura)
- **Level:** 1=lectura, 2=técnico, 3=supervisor, 4=manager, 5=soberano, 6=DEITY
- **RLS:** ✅ = fail-closed (usuario solo ve su company_id)
- **Rate Limit:** user/admin (requests por minuto)
- **Status Machine:** ✅ = máquina de estados validada

---

## 🔧 ESTADO MÁQUINA DE ESTADOS (Endpoint 5)

**11 Transiciones Válidas:**
```
design       → manufacturing, abandoned
manufacturing → design, active, failed
active       → maintenance, retired, scrapped
maintenance  → active, retired, scrapped
retired      → scrapped
scrapped     → (terminal)
```

**9 Transiciones Prohibidas (422 Unprocessable Entity):**
```
active       → design ✗
active       → manufacturing ✗
active       → abandoned ✗
active       → failed ✗
retired      → active ✗
retired      → manufacturing ✗
retired      → maintenance ✗
scrapped     → * ✗
manufacturing → maintenance ✗
```

**Validación en endpoint:**
```python
if (current_status, new_status) not in VALID_DIE_TRANSITIONS[current_status]:
    raise WorkflowStateError(
        status_code=422,
        detail=f"Invalid transition: {current_status} → {new_status}",
        valid_transitions=list(VALID_DIE_TRANSITIONS[current_status])
    )
```

---

## 🔐 RLS MATRIX (Fail-Closed)

| Endpoint | Usuario A (Company 1) | Usuario B (Company 2) | Resultado |
|----------|------------------------|------------------------|-----------|
| `/dies/stats` | VE stats Company 1 | VE stats Company 2 | ✅ Aislado |
| `/dies/550e8400-...` (Company 2) | `403 Forbidden` | `200 OK` | ✅ Fail-closed |

**Implementación:**
```python
# En cada endpoint GET/POST/PUT
from app.schemas.dies import validate_rls_company_id
validate_rls_company_id(die.company_id, current_user)
# Raise RLSViolation si die.company_id != current_user["company_id"]
# Exception @catch_api_errors → 403 Forbidden
```

**Exception:** security_level >= 6 (DEITY) bypassa RLS.

---

## ✅ CHECKLIST FASE 2 COMPLETADO

- [x] **6 Endpoints especificados** — OpenAPI-style, request/response completos
- [x] **Bug crítico identificado y analizado** — die_number_generator + RLS
- [x] **State machine definida** — 11 válidas, 9 prohibidas, matriz VALID_TRANSITIONS
- [x] **Pydantic schemas** — 100% pseudocode, listo copy-paste
- [x] **Field validators** — smart_code format, fecha futura, status, RLS
- [x] **Decoradores especificados** — @catch_api_errors, @require_permission, @require_security_level, @rate_limit, @log_action
- [x] **RLS fail-closed matrix** — Especificado por endpoint
- [x] **Error handling** — HTTP codes, custom exceptions, response format
- [x] **Test plan** — Unit tests + integration tests
- [x] **Rate limiting** — Dinámico por security_level (user vs admin)
- [x] **Auditoría automática** — Logs + BD (dome_audit.audit_log)

---

## 📚 PRÓXIMAS FASES

### **FASE 3: Implementación (Sonnet — 3-5 días)**

**Tareas:**
1. Crear archivo `/F/PaverOS/GrupoPaver/core/backend/app/api/routes/dies_phase2.py`
   - Implementar 6 endpoints según spec
   - Usar schemas de PHASE_2_PYDANTIC_SCHEMAS_DIES.py
2. Agregar `@rate_limit` y `@log_action` decorators a `app/middleware/`
3. FIX CRÍTICO: Actualizar `die_number_generator.py` + todas las calls
4. Tests: `tests/test_dies_phase2.py` (unit + integration)
5. Validación en staging

### **FASE 4: Validación (Haiku — 1-2 días)**

**Validar:**
1. Code review (OPUS vs Sonnet implementation)
2. Unit tests 100% pass
3. SSMS validation: die_number_generator no genera colisiones
4. RLS tests: usuario A NOT ve Company B
5. Rate limit tests: 429 cuando excede
6. Auditoría test: dome_audit.audit_log registra acciones

### **FASE 5: Deployment**

1. Merge a `main`
2. Deploy a STAGING
3. Smoke test (todos endpoints responden)
4. Deploy a PRODUCCIÓN

---

## 📊 MÉTRICAS FASE 2

| Métrica | Valor |
|---------|-------|
| Documentos entregados | 4 |
| Endpoints diseñados | 6 |
| Schemas Pydantic | 13 |
| Validadores field | 6+ |
| Decoradores nuevos | 2 |
| Transiciones válidas | 11 |
| Transiciones prohibidas | 9 |
| Test cases especificados | 15+ |
| Bugs críticos identificados | 1 (die_number_generator) |
| RLS validaciones | 6 |
| Rate limit tiers | 2 (user/admin) |

---

## 📝 DOCUMENTACIÓN DE REFERENCIA

### Archivos de Entrada (Explorados)

- `/F/PaverOS/GrupoPaver/core/backend/app/services/die_number_generator.py` — Bug origen
- `/F/PaverOS/GrupoPaver/core/backend/app/api/routes/dies.py` — Endpoints existentes
- `/F/PaverOS/GrupoPaver/core/backend/app/schemas/dies.py` — Schemas base
- `/F/PaverOS/GrupoPaver/core/backend/app/api/dependencies.py` — @require_permission, @require_security_level
- `/F/PaverOS/GrupoPaver/core/backend/app/api/error_handler_fixed.py` — @catch_api_errors

### Archivos de Salida (Generados FASE 2)

1. `PHASE_2_API_CONTRACT_DIES_ENDPOINTS.md` — Spec principal
2. `PHASE_2_PYDANTIC_SCHEMAS_DIES.py` — Schemas pseudocode
3. `PHASE_2_BUG_ANALYSIS_DIE_NUMBER_GENERATOR.md` — Bug + fix + validación
4. `PHASE_2_DECORATORS_REQUIRED.md` — Decoradores + pseudocode

---

## 🎓 NOTAS ARQUITECTÓNICAS

### Principios Aplicados

1. **RLS Fail-Closed:** 403 Forbidden (no 404) si usuario intenta acceder recurso de otra company
2. **State Machine Strict:** Validación explícita (11 válidas, 9 prohibidas) + error claro (422)
3. **Rate Limiting Inteligente:** User < 5 req/min, Admin >= 10 req/min
4. **Auditoría Completa:** Logs + BD, incluyendo errores, IP, duration
5. **Security by Default:** Todos endpoints requieren JWT + permiso + level
6. **Pydantic Validation:** Field validators para smart_code, fecha, status, etc.

### Trade-offs

| Decisión | Pro | Con | Mitigación |
|----------|-----|-----|-----------|
| **company_id en die_number_generator** | RLS seguro | Breaking change | Grep exhaustivo |
| **Rate limit en-memory** | Rápido, simple | No distribuido | Upgrade a Redis FASE 4 |
| **Auditoría síncrona** | Completa | Latencia +10ms | Async queue FASE 4 |
| **11 transiciones explícitas** | Claro, validable | Mantenimiento | Documentado en BD schema |

---

## 🚀 COMANDO PARA SONNET (FASE 3)

```
PHASE 3 — Implementación de 6 Endpoints Dies

Entrada:
- PHASE_2_API_CONTRACT_DIES_ENDPOINTS.md (OpenAPI spec)
- PHASE_2_PYDANTIC_SCHEMAS_DIES.py (schemas pseudocode)
- PHASE_2_DECORATORS_REQUIRED.md (decoradores)

Tareas:
1. Crear app/api/routes/dies_phase2.py con 6 endpoints
2. Copiar schemas de PHASE_2_PYDANTIC_SCHEMAS_DIES.py a app/schemas/dies.py
3. Implementar @rate_limit y @log_action decorators
4. FIX: Actualizar die_number_generator.py + todas las calls
5. Tests: 100% pass (unit + integration)
6. SSMS validation: No colisiones de die_number entre companies
7. Validación RLS: Usuario A not puede acceder Company B

Entregables:
- app/api/routes/dies_phase2.py (6 endpoints, 100% spec)
- app/middleware/rate_limit.py (rate limiting)
- app/middleware/audit_log.py (auditoría)
- tests/test_dies_phase2.py (unit + integration)
- PHASE_3_IMPLEMENTATION_REPORT.md (resultados)

Timeline: 3-5 días
```

---

**Status:** ✅ FASE 2 COMPLETA  
**Aprobado para:** FASE 3 (Sonnet Implementation)  
**Validado por:** OPUS  
**Fecha:** 2026-07-02
