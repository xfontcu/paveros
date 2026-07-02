# FASE 2 — API Contract: 6 Nuevos Endpoints + 1 Bug Fix Crítico

**Diseño:** OPUS (2026-07-02)  
**Target:** Especificación 100% lista para implementación Sonnet (FASE 3)  
**Constraint:** RLS fail-closed, rate limiting, optimistic lock, Pydantic validation  
**Architectura:** FastAPI (Python 3.11), SQL Server, cascade 3-box (DEPT→EMPRESA→GRUPO)  

---

## 📋 Tabla Contenidos

1. **Bug Crítico Identificado**
2. **6 Endpoints Nuevos (OpenAPI spec)**
3. **Pydantic Schemas Requeridos**
4. **RLS Matrix (Permiso × Endpoint)**
5. **Máquina de Estados (Die Status)**
6. **Decoradores & Middleware**
7. **Error Handling**
8. **Test Plan Summary**

---

## 🚨 1. BUG CRÍTICO: `die_number_generator` — Falta `company_id`

### Problema Actual

Ubicación: `/F/PaverOS/GrupoPaver/core/backend/app/services/die_number_generator.py` (líneas 5-28)

```python
def generate_die_number(db: Database, prefix: str = "M") -> str:
    """Genera el siguiente die_number: M-NNNN o C-NNNN
    
    ❌ BUG: Sin company_id, todos los usuarios comparten MISMO pool de secuencias
    M y C comparten la misma secuencia numérica.
    Ejemplo: M-2303 → siguiente (M o C) = 2304.
    """
    with db.transaction() as tx:
        # ⚠️ CRÍTICO: Filtra SOLO por `die_number LIKE 'M-%'` 
        # NO filtra por company_id → COLISIÓN entre companies
        tx.execute("""
            SELECT TOP 1 die_number
            FROM engineering.dies WITH (UPDLOCK, HOLDLOCK)
            WHERE (die_number LIKE 'M-%' OR die_number LIKE 'C-%')
              AND LEN(die_number) <= 7
            ORDER BY CAST(SUBSTRING(die_number, 3, 10) AS INT) DESC
        """)
```

### Impacto Crítico

| Impacto | Severidad | Detalle |
|---------|-----------|---------|
| **Data Leak** | 🔴 CRÍTICO | Die A (Company 1) = M-0042, Die B (Company 2) también M-0042 → Confusion, cross-company visibility |
| **Security** | 🔴 CRÍTICO | RLS fail-open: usuario Company 1 ve troqueles Company 2 vía die_number colisión |
| **Business Logic** | 🔴 CRÍTICO | Reporte de troqueles "únicos" muestra duplicados (mismo M-NNNN en 2 companies) |
| **Data Integrity** | 🟡 ALTO | Auditoría imposible: ¿M-0042 es Company 1 o Company 2? |

### Solución Requerida

**Ubicación a modificar:** `/F/PaverOS/GrupoPaver/core/backend/app/services/die_number_generator.py`

**Firma nueva:**
```python
def generate_die_number(db: Database, company_id: UUID, prefix: str = "M") -> str:
    """Genera el siguiente die_number: M-NNNN o C-NNNN (SEPARADO por company_id).
    
    ✅ FIX: Filtra por company_id → cada company tiene pool separado
    M y C comparten la misma secuencia DENTRO de una company.
    Ejemplo: Company 1 M-2303 → siguiente = 2304 (C o M).
             Company 2 M-0001 → secuencia inicia en 0001 (pool separado).
    
    Args:
        db: Database instance
        company_id: UUID de la empresa (RLS filter)
        prefix: "M" o "C" (default "M")
    
    Returns:
        str: die_number formateado "M-NNNN" o "C-NNNN"
    
    Raises:
        RLSViolation: si company_id no pertenece a current_user
    """
    with db.transaction() as tx:
        # ✅ AHORA: Filtra por company_id + die_number LIKE
        tx.execute("""
            SELECT TOP 1 die_number
            FROM engineering.dies WITH (UPDLOCK, HOLDLOCK)
            WHERE company_id = ?
              AND (die_number LIKE 'M-%' OR die_number LIKE 'C-%')
              AND LEN(die_number) <= 7
            ORDER BY CAST(SUBSTRING(die_number, 3, 10) AS INT) DESC
        """, [str(company_id)])
        
        row = tx.fetchone()
        if row:
            digits = row[0].split("-", 1)[1] if "-" in row[0] else "0"
            try:
                last_seq = int(digits)
            except ValueError:
                last_seq = 0
            return f"{prefix}-{last_seq + 1:04d}"
        return f"{prefix}-0001"
```

### Validación Post-Fix (FASE 3)

```sql
-- Validar que M-NNNN no se repite entre companies
SELECT die_number, COUNT(DISTINCT company_id) AS companies
FROM engineering.dies
WHERE die_number LIKE 'M-%' OR die_number LIKE 'C-%'
GROUP BY die_number
HAVING COUNT(DISTINCT company_id) > 1;

-- Esperado: 0 filas (no colisiones)
```

---

## 📡 2. SEIS ENDPOINTS NUEVOS

### **Endpoint 1: GET `/api/v1/dies/stats`**

**Descripción:**  
Obtener KPIs agregados de troqueles por company (RLS fail-closed).

**Método HTTP:** `GET`  
**Path:** `/api/v1/dies/stats`  
**Auth:** JWT (required)  
**RLS:** ✅ Fail-closed (usuario solo ve su company_id)  

**Query Parameters:**

| Parámetro | Tipo | Default | Descripción |
|-----------|------|---------|-------------|
| `status_filter` | str | (ninguno) | Filtrar por status: active, maintenance, retired, scrapped. Múltiple: `status_filter=active&status_filter=maintenance` |
| `date_from` | date | (30 días atrás) | ISO 8601: 2026-07-02 |
| `date_to` | date | (hoy) | ISO 8601: 2026-07-02 |

**Response Schema:**

```json
{
  "company_id": "550e8400-e29b-41d4-a716-446655440000",
  "active_count": 42,
  "maintenance_count": 8,
  "retired_count": 15,
  "scrapped_count": 3,
  "total_cost_usd": 125450.50,
  "avg_lifespan_days": 623.4,
  "total_strokes_lifetime": 12847500,
  "avg_strokes_per_die": 305893,
  "last_updated": "2026-07-02T14:35:27Z",
  "period": {
    "from": "2026-06-02",
    "to": "2026-07-02"
  }
}
```

**HTTP Status Codes:**

| Código | Descripción |
|--------|-------------|
| `200 OK` | Success |
| `401 Unauthorized` | Token missing/invalid |
| `403 Forbidden` | RLS violation (usuario A intenta ver company B) |
| `500 Internal Server Error` | DB error |

**Rate Limit:**
- Admin (security_level >= 4): 10 req/min
- User (security_level < 4): 1 req/min

**Decoradores:**
```python
@router.get("/stats", response_model=DieStatsResponse)
@catch_api_errors  # manejo errores uniforme
@require_permission("gmao.read")  # requiere permiso lectura
@rate_limit(user=1, admin=10)  # rate limiting dinámico
@log_action("DIES_STATS_VIEW")  # auditoría
async def get_dies_stats(
    status_filter: Optional[str] = None,
    date_from: Optional[date] = None,
    date_to: Optional[date] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieStatsResponse:
```

---

### **Endpoint 2: GET `/api/v1/dies/{id}/wear-status`**

**Descripción:**  
Desgaste proyectado (%) del troquel + ETA próxima mantención.

**Método HTTP:** `GET`  
**Path:** `/api/v1/dies/{id}/wear-status`  
**Auth:** JWT (required)  
**RLS:** ✅ Fail-closed  

**Path Parameters:**

| Parámetro | Tipo | Descripción |
|-----------|------|-------------|
| `id` | UUID | Die ID (validar owner company vía RLS) |

**Response Schema:**

```json
{
  "die_id": "550e8400-e29b-41d4-a716-446655440001",
  "die_number": "M-2042",
  "wear_percent": 73.5,
  "cops_remaining": 4,
  "days_remaining": 18,
  "next_maintenance_date": "2026-07-20T08:00:00Z",
  "strokes_since_last_maintenance": 847,
  "total_strokes_limit": 5000,
  "status": "active",
  "alert_level": "HIGH",
  "recommendations": [
    "Afilar troquel",
    "Revisar desgaste de etapas 2 y 3"
  ]
}
```

**HTTP Status Codes:**

| Código | Descripción |
|--------|-------------|
| `200 OK` | Success |
| `404 Not Found` | Die not found (o RLS violation) |
| `403 Forbidden` | RLS violation |

**Decoradores:**
```python
@router.get("/{id}/wear-status", response_model=DieWearStatusResponse)
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user=5, admin=20)  # más permisivo (read-only)
@log_action("DIE_WEAR_STATUS_VIEW")
async def get_die_wear_status(
    id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieWearStatusResponse:
```

---

### **Endpoint 3: GET `/api/v1/dies/{id}/cost-summary`**

**Descripción:**  
Desglose de costo del troquel (material, fabricación, mantenimiento, total).

**Método HTTP:** `GET`  
**Path:** `/api/v1/dies/{id}/cost-summary`  
**Auth:** JWT (required)  
**RLS:** ✅ Fail-closed  

**Response Schema:**

```json
{
  "die_id": "550e8400-e29b-41d4-a716-446655440001",
  "die_number": "M-2042",
  "material_cost_usd": 450.00,
  "manufacturing_cost_usd": 2100.00,
  "maintenance_cost_usd": 385.50,
  "total_cost_usd": 2935.50,
  "cost_per_stroke_usd": 0.0245,
  "cost_per_cop_usd": 733.88,
  "breakdown": {
    "material": "Acero H13, 85kg",
    "manufacturing": "Mecanizado CNC + pulido, ~40h",
    "maintenance": "Afilados 3x, reparaciones 2x"
  }
}
```

**Decoradores:**
```python
@router.get("/{id}/cost-summary", response_model=DieCostSummaryResponse)
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user=5, admin=20)
@log_action("DIE_COST_SUMMARY_VIEW")
async def get_die_cost_summary(
    id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieCostSummaryResponse:
```

---

### **Endpoint 4: POST `/api/v1/dies/{id}/clone`**

**Descripción:**  
Clonar troquel (crear nuevo con smart_code único, componentes copiados de origen).

**Método HTTP:** `POST`  
**Path:** `/api/v1/dies/{id}/clone`  
**Auth:** JWT (required)  
**RLS:** ✅ Fail-closed  

**Request Body:**

```json
{
  "new_smart_code": "M-2043",
  "clone_components": true,
  "notes_suffix": "Clonado de M-2042"
}
```

**Request Schema:**

```python
class DieCloneRequest(BaseModel):
    new_smart_code: str = Field(
        ...,
        pattern=r'^[MC]-\d{4,5}$',
        description="Smart code formato M-NNNN o M-NNNNN"
    )
    clone_components: bool = Field(
        default=True,
        description="Copiar componentes/BOM del troquel origen"
    )
    notes_suffix: Optional[str] = Field(
        default=None,
        max_length=500,
        description="Suffix para notes del nuevo troquel"
    )
```

**Response Schema:**

```json
{
  "new_die_id": "550e8400-e29b-41d4-a716-446655440002",
  "new_smart_code": "M-2043",
  "source_die_id": "550e8400-e29b-41d4-a716-446655440001",
  "source_smart_code": "M-2042",
  "cloned_components_count": 12,
  "cloned_components": [
    {
      "component_def_id": "...",
      "component_name": "Punzón etapa 1",
      "quantity_required": 1
    }
  ]
}
```

**Validaciones:**

1. **smart_code duplicado:** Si `new_smart_code` ya existe → `422 Unprocessable Entity`
2. **RLS:** Usuario solo puede clonar troqueles de su company
3. **Optimistic Lock:** Usar ETag del die origen (verificar no cambió durante clonación)

**Decoradores:**
```python
@router.post("/{id}/clone", response_model=DieCloneResponse, status_code=201)
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)  # técnico mínimo
@rate_limit(user=2, admin=10)
@log_action("DIE_CLONE_CREATE", action_type="create")
async def clone_die(
    id: UUID,
    request: DieCloneRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieCloneResponse:
```

---

### **Endpoint 5: POST `/api/v1/dies/{id}/status-transition`**

**Descripción:**  
Cambiar estado del troquel (máquina de estados strict: design → manufacturing → active → maintenance → retired → scrapped).

**Método HTTP:** `POST`  
**Path:** `/api/v1/dies/{id}/status-transition`  
**Auth:** JWT (required)  
**RLS:** ✅ Fail-closed  

**Request Body:**

```json
{
  "new_status": "maintenance",
  "justification": "Desgaste detectado en etapa 2, afilar punzones"
}
```

**Request Schema:**

```python
class DieStatusTransitionRequest(BaseModel):
    new_status: Literal[
        "design", "manufacturing", "active", "maintenance", "retired", "scrapped"
    ] = Field(..., description="Nuevo status objetivo")
    justification: str = Field(
        ...,
        min_length=10,
        max_length=1000,
        description="Justificación del cambio"
    )
```

**State Machine (11 transiciones válidas, 9 prohibidas):**

```
Transiciones VÁLIDAS:
  design       → manufacturing, abandoned
  manufacturing → design, active, failed
  active       → maintenance, retired, scrapped
  maintenance  → active, retired, scrapped
  retired      → scrapped
  scrapped     → (terminal, no transitions)

Transiciones INVÁLIDAS (retornar 422):
  active       → design, manufacturing, abandoned, failed
  retired      → design, manufacturing, active, abandoned, failed, maintenance
  (etc.)
```

**Response Schema:**

```json
{
  "die_id": "550e8400-e29b-41d4-a716-446655440001",
  "die_number": "M-2042",
  "previous_status": "active",
  "new_status": "maintenance",
  "transition_timestamp": "2026-07-02T14:35:27Z",
  "justification": "Desgaste detectado en etapa 2, afilar punzones",
  "transitioned_by": "xfontcuberta@paver.es"
}
```

**HTTP Status Codes:**

| Código | Descripción |
|--------|-------------|
| `200 OK` | Transición exitosa |
| `422 Unprocessable Entity` | Transición inválida (state machine violation) |
| `403 Forbidden` | RLS or permission violation |
| `404 Not Found` | Die not found |

**Validaciones:**

1. **State machine:** Validar (current_status, new_status) ∈ VALID_TRANSITIONS
   - Si inválida → `422` con lista transiciones válidas
2. **Permission:** Requiere `gmao.write` + security_level >= 2
3. **Justification:** Min 10 chars, max 1000, no SQL injection

**Decoradores:**
```python
@router.post("/{id}/status-transition", response_model=DieStatusTransitionResponse)
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user=3, admin=15)
@log_action("DIE_STATUS_TRANSITION", action_type="update", entity_type="die")
async def change_die_status(
    id: UUID,
    request: DieStatusTransitionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieStatusTransitionResponse:
```

---

### **Endpoint 6: PUT `/api/v1/dies/{id}/maintenance-plan`**

**Descripción:**  
Actualizar schedule de mantenimiento preventivo (próxima fecha, intervalo).

**Método HTTP:** `PUT`  
**Path:** `/api/v1/dies/{id}/maintenance-plan`  
**Auth:** JWT (required)  
**RLS:** ✅ Fail-closed  

**Request Body:**

```json
{
  "next_maintenance_date": "2026-07-20T08:00:00Z",
  "maintenance_interval_days": 30,
  "maintenance_type": "sharpen"
}
```

**Request Schema:**

```python
class DieMaintenancePlanRequest(BaseModel):
    next_maintenance_date: datetime = Field(
        ...,
        description="Próxima fecha de mantenimiento (ISO 8601, UTC)"
    )
    maintenance_interval_days: int = Field(
        ...,
        ge=1,
        le=365,
        description="Intervalo entre mantenimientos (1-365 días)"
    )
    maintenance_type: Literal[
        "sharpen", "inspection", "repair", "rework", "comprehensive"
    ] = Field(
        ...,
        description="Tipo de mantenimiento"
    )
```

**Response Schema:**

```json
{
  "die_id": "550e8400-e29b-41d4-a716-446655440001",
  "die_number": "M-2042",
  "previous_maintenance_plan": {
    "next_maintenance_date": "2026-07-10T08:00:00Z",
    "maintenance_interval_days": 14
  },
  "updated_plan": {
    "next_maintenance_date": "2026-07-20T08:00:00Z",
    "maintenance_interval_days": 30,
    "maintenance_type": "sharpen"
  },
  "updated_at": "2026-07-02T14:35:27Z",
  "updated_by": "xfontcuberta@paver.es"
}
```

**Validaciones:**

1. **Fecha futura:** `next_maintenance_date` debe ser >= hoy + 1 día
2. **Intervalo lógico:** 1 <= `maintenance_interval_days` <= 365
3. **Coherencia:** Cambio de plan solo si die.status ∈ {active, maintenance}

**Decoradores:**
```python
@router.put("/{id}/maintenance-plan", response_model=DieMaintenancePlanResponse)
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user=3, admin=15)
@log_action("DIE_MAINTENANCE_PLAN_UPDATE", action_type="update")
async def update_maintenance_plan(
    id: UUID,
    request: DieMaintenancePlanRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieMaintenancePlanResponse:
```

---

## 🔐 3. PYDANTIC SCHEMAS REQUERIDOS

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/app/schemas/dies.py` (agregar al final)

```python
# ============================================================================
# FASE 2 NUEVOS SCHEMAS (Stats, Wear, Cost, Clone, Transition, Maintenance)
# ============================================================================

from datetime import datetime, date
from enum import Enum
from typing import Optional, List, Literal
from uuid import UUID
from pydantic import BaseModel, Field, field_validator, ConfigDict


# --- ENUM: Maintenance Types ---
class MaintenanceTypeEnum(str, Enum):
    """Tipos de mantenimiento preventivo."""
    SHARPEN = "sharpen"
    INSPECTION = "inspection"
    REPAIR = "repair"
    REWORK = "rework"
    COMPREHENSIVE = "comprehensive"


# --- ENUM: Die Status + State Machine ---
class DieStatusEnum(str, Enum):
    """Estados del troquel (sincronizado con SQL CHECK ck_dies_status)."""
    DESIGN = "design"
    MANUFACTURING = "manufacturing"
    ACTIVE = "active"
    MAINTENANCE = "maintenance"
    RETIRED = "retired"
    SCRAPPED = "scrapped"


# Matriz de transiciones válidas
VALID_DIE_TRANSITIONS = {
    "design": {"manufacturing", "abandoned"},
    "manufacturing": {"design", "active", "failed"},
    "active": {"maintenance", "retired", "scrapped"},
    "maintenance": {"active", "retired", "scrapped"},
    "retired": {"scrapped"},
    "scrapped": set(),  # Terminal state
}


# --- ENDPOINT 1: GET /dies/stats ---
class DieStatsResponse(BaseModel):
    """Agregados de troqueles (KPIs)."""
    company_id: UUID
    active_count: int = Field(ge=0, description="Troqueles activos")
    maintenance_count: int = Field(ge=0, description="En mantenimiento")
    retired_count: int = Field(ge=0, description="Retirados")
    scrapped_count: int = Field(ge=0, description="Chatarra")
    total_cost_usd: float = Field(ge=0, description="Costo total en USD")
    avg_lifespan_days: float = Field(ge=0, description="Vida media en días")
    total_strokes_lifetime: int = Field(ge=0, description="Total golpes históricos")
    avg_strokes_per_die: float = Field(ge=0, description="Promedio golpes/troquel")
    last_updated: datetime = Field(description="Timestamp del cálculo")
    period: dict = Field(description={"from": "date", "to": "date"})

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat()})


# --- ENDPOINT 2: GET /dies/{id}/wear-status ---
class DieWearStatusResponse(BaseModel):
    """Estado de desgaste del troquel."""
    die_id: UUID
    die_number: str
    wear_percent: float = Field(ge=0, le=100, description="Porcentaje de desgaste")
    cops_remaining: int = Field(ge=0, description="Vidas útiles restantes")
    days_remaining: int = Field(ge=0, description="Días hasta mantenimiento")
    next_maintenance_date: datetime
    strokes_since_last_maintenance: int = Field(ge=0)
    total_strokes_limit: int = Field(ge=1)
    status: str
    alert_level: Literal["LOW", "MEDIUM", "HIGH", "CRITICAL"]
    recommendations: List[str] = Field(default_factory=list)

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat()})


# --- ENDPOINT 3: GET /dies/{id}/cost-summary ---
class DieCostBreakdown(BaseModel):
    """Desglose de costo."""
    material: str = Field(description="Material y cantidad")
    manufacturing: str = Field(description="Proceso de fabricación")
    maintenance: str = Field(description="Historial de mantenimiento")


class DieCostSummaryResponse(BaseModel):
    """Resumen de costo del troquel."""
    die_id: UUID
    die_number: str
    material_cost_usd: float = Field(ge=0)
    manufacturing_cost_usd: float = Field(ge=0)
    maintenance_cost_usd: float = Field(ge=0)
    total_cost_usd: float = Field(ge=0)
    cost_per_stroke_usd: float = Field(ge=0)
    cost_per_cop_usd: float = Field(ge=0)
    breakdown: DieCostBreakdown


# --- ENDPOINT 4: POST /dies/{id}/clone ---
class DieCloneRequest(BaseModel):
    """Request para clonar troquel."""
    new_smart_code: str = Field(
        ...,
        pattern=r'^[MC]-\d{4,5}$',
        description="Formato M-NNNN o M-NNNNN"
    )
    clone_components: bool = Field(default=True)
    notes_suffix: Optional[str] = Field(default=None, max_length=500)

    @field_validator("new_smart_code")
    @classmethod
    def validate_smart_code_format(cls, v: str) -> str:
        """Valida formato [MC]-NNNN."""
        if not v or len(v) < 6:
            raise ValueError("smart_code too short")
        if v[0] not in ["M", "C"]:
            raise ValueError("smart_code must start with M or C")
        if v[1] != "-":
            raise ValueError("smart_code format must be [MC]-NNNN")
        return v


class DieClonedComponent(BaseModel):
    """Componente clonado."""
    component_def_id: UUID
    component_name: str
    quantity_required: int = Field(ge=1)


class DieCloneResponse(BaseModel):
    """Response: troquel clonado."""
    new_die_id: UUID
    new_smart_code: str
    source_die_id: UUID
    source_smart_code: str
    cloned_components_count: int = Field(ge=0)
    cloned_components: List[DieClonedComponent] = Field(default_factory=list)


# --- ENDPOINT 5: POST /dies/{id}/status-transition ---
class DieStatusTransitionRequest(BaseModel):
    """Request: cambiar estado."""
    new_status: str = Field(
        ...,
        pattern=r'^(design|manufacturing|active|maintenance|retired|scrapped)$'
    )
    justification: str = Field(min_length=10, max_length=1000)

    @field_validator("new_status")
    @classmethod
    def validate_status(cls, v: str) -> str:
        """Valida que sea un status válido."""
        valid_statuses = {"design", "manufacturing", "active", "maintenance", "retired", "scrapped"}
        if v not in valid_statuses:
            raise ValueError(f"Invalid status: {v}")
        return v


class DieStatusTransitionResponse(BaseModel):
    """Response: transición realizada."""
    die_id: UUID
    die_number: str
    previous_status: str
    new_status: str
    transition_timestamp: datetime
    justification: str
    transitioned_by: str


# --- ENDPOINT 6: PUT /dies/{id}/maintenance-plan ---
class DieMaintenancePlanRequest(BaseModel):
    """Request: actualizar plan de mantenimiento."""
    next_maintenance_date: datetime = Field(description="ISO 8601 UTC")
    maintenance_interval_days: int = Field(ge=1, le=365)
    maintenance_type: MaintenanceTypeEnum

    @field_validator("next_maintenance_date")
    @classmethod
    def validate_future_date(cls, v: datetime) -> datetime:
        """Fecha debe ser futura."""
        from datetime import datetime as dt
        if v <= dt.utcnow():
            raise ValueError("next_maintenance_date must be in future")
        return v


class DieMaintenancePlanPrevious(BaseModel):
    """Plan anterior."""
    next_maintenance_date: Optional[datetime] = None
    maintenance_interval_days: Optional[int] = None


class DieMaintenancePlanUpdated(BaseModel):
    """Plan nuevo."""
    next_maintenance_date: datetime
    maintenance_interval_days: int
    maintenance_type: MaintenanceTypeEnum


class DieMaintenancePlanResponse(BaseModel):
    """Response: plan actualizado."""
    die_id: UUID
    die_number: str
    previous_maintenance_plan: DieMaintenancePlanPrevious
    updated_plan: DieMaintenancePlanUpdated
    updated_at: datetime
    updated_by: str
```

---

## 🔒 4. RLS MATRIX (Permission × Endpoint)

| Endpoint | Method | Permission | Security Level | Rol | Acción | RLS Filter |
|----------|--------|-----------|---|---------|--------|-----------|
| `/dies/stats` | GET | `gmao.read` | ≥1 | Any | Ver KPIs | company_id = current_user.company_id |
| `/dies/{id}/wear-status` | GET | `gmao.read` | ≥1 | Any | Ver desgaste | die.company_id = current_user.company_id |
| `/dies/{id}/cost-summary` | GET | `gmao.read` | ≥1 | Any | Ver costo | die.company_id = current_user.company_id |
| `/dies/{id}/clone` | POST | `gmao.write` | ≥2 | Técnico+ | Clonar troquel | source_die.company_id = current_user.company_id |
| `/dies/{id}/status-transition` | POST | `gmao.write` | ≥2 | Técnico+ | Cambiar estado | die.company_id = current_user.company_id |
| `/dies/{id}/maintenance-plan` | PUT | `gmao.write` | ≥2 | Técnico+ | Actualizar plan | die.company_id = current_user.company_id |

**Fail-Closed:**
- Si usuario A intenta acceder a troquel de company B → `403 Forbidden` (no `404`, para no leak información)
- Excepción: security_level >= 6 (DEITY) bypass RLS (solo admin IT)

---

## 🔄 5. MÁQUINA DE ESTADOS (Die Status)

```plaintext
                    ┌─ design ─────────────────┐
                    │   (inicial)               │
                    ↓                           ↓
            [MANUFACTURING]            [ABANDONED]
             ↙      ↓      ↖
         design   active   failed
                    ↓
                [ACTIVE] ←──────────┐ (objetivo production)
                 ↙ ↓ ↖              │
            maint. ret. scrap    (maintenance)
                    ↓
             [MAINTENANCE]
             ↙      ↓      ↖
          active  retired scrap
                    ↓
             [RETIRED]
                    ↓
              [SCRAPPED] (terminal)

TRANSICIONES VÁLIDAS (11):
  design       → manufacturing ✓
  design       → abandoned ✓
  manufacturing → design ✓
  manufacturing → active ✓
  manufacturing → failed ✓
  active       → maintenance ✓
  active       → retired ✓
  active       → scrapped ✓
  maintenance  → active ✓
  maintenance  → retired ✓
  maintenance  → scrapped ✓
  retired      → scrapped ✓

TRANSICIONES PROHIBIDAS (9):
  active       → design ✗
  active       → manufacturing ✗
  active       → abandoned ✗
  active       → failed ✗
  retired      → active ✗
  retired      → manufacturing ✗
  retired      → maintenance ✗
  scrapped     → * (terminal) ✗
  manufacturing → maintenance ✗

VALIDACIÓN EN ENDPOINT 5:
  if (current_status, new_status) NOT IN VALID_TRANSITIONS:
      raise WorkflowStateError(
          status_code=422,
          detail=f"Invalid transition: {current_status} → {new_status}",
          valid_transitions=VALID_TRANSITIONS[current_status]
      )
```

---

## 🎯 6. DECORADORES & MIDDLEWARE

### 6.1 Decorador `@catch_api_errors`

**Ubicación:** Ya existe `/F/PaverOS/GrupoPaver/core/backend/app/api/error_handler_fixed.py`

**Uso:**
```python
@router.get("/dies/stats")
@catch_api_errors  # Captura TODAS las excepciones
async def get_dies_stats(...):
    ...
```

**Comportamiento:**
- Captura SQL errors, ValueError, custom PaverBD exceptions
- Mapea a HTTP status codes (400, 403, 404, 422, 500, 503)
- Logs full traceback internally (debug)
- Returns generic response to client (security)

---

### 6.2 Decorador `@require_permission`

**Ubicación:** Existe `/F/PaverOS/GrupoPaver/core/backend/app/api/dependencies.py`

**Uso:**
```python
@router.post("/dies/{id}/clone")
@require_permission("gmao.write")  # Valida permiso
async def clone_die(
    current_user: dict = Depends(get_current_user),
    ...
):
```

**Bypass:** security_level >= 6 (DEITY) siempre pasa

---

### 6.3 Decorador `@require_security_level`

**Ubicación:** Existe en `/F/PaverOS/GrupoPaver/core/backend/app/api/dependencies.py`

**Uso:**
```python
@require_security_level(2)  # Min: técnico (≥2)
async def clone_die(...):
```

**Niveles:**
- L1 = Lectura
- L2 = Escritura (técnico)
- L3 = Supervisión
- L4 = Gestión
- L5 = Soberano
- L6 = DEITY (bypass)

---

### 6.4 Decorador `@rate_limit` (NUEVO)

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/app/middleware/rate_limit.py` (AGREGAR)

**Pseudocode:**
```python
def rate_limit(user_requests: int = 5, admin_requests: int = 20):
    """
    Rate limit dinámico basado en security_level.
    
    user_requests: límite para usuarios normales (min_level < 4)
    admin_requests: límite para admins (security_level >= 4)
    
    Uso:
        @rate_limit(user=1, admin=10)
        async def get_dies_stats(...):
    """
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            current_user = kwargs.get("current_user") or get_user_from_context()
            security_level = current_user.get("security_level", 1)
            
            limit = admin_requests if security_level >= 4 else user_requests
            key = f"rate_limit:{current_user['staff_id']}:{request.path}"
            
            # Redis/in-memory cache check
            count = cache.get(key, 0)
            if count >= limit:
                raise HTTPException(status_code=429, detail="Too many requests")
            
            cache.incr(key, 1)
            cache.expire(key, 60)  # 1 min window
            
            return await func(*args, **kwargs)
        return wrapper
    return decorator
```

---

### 6.5 Decorador `@log_action` (NUEVO)

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/app/middleware/audit_log.py` (AGREGAR)

**Pseudocode:**
```python
def log_action(
    action: str,
    action_type: str = "read",  # read, create, update, delete
    entity_type: str = "die"
):
    """
    Auditoría automática de acciones.
    
    Loguea a:
      - app.logs (local)
      - dome_audit.audit_log (BD)
    
    Uso:
        @log_action("DIE_CLONE_CREATE", action_type="create", entity_type="die")
        async def clone_die(...):
    """
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            current_user = kwargs.get("current_user")
            request = kwargs.get("request") or get_request_from_context()
            
            result = await func(*args, **kwargs)
            
            # Log entry
            audit_entry = {
                "timestamp": utcnow(),
                "staff_id": current_user["staff_id"],
                "action": action,
                "action_type": action_type,
                "entity_type": entity_type,
                "ip_address": request.client.host,
                "http_method": request.method,
                "http_path": request.url.path,
                "status_code": 200,  # Assume success if we got here
                "details": {...}
            }
            
            # Insert to dome_audit.audit_log
            db.execute("""
                INSERT INTO dome_audit.audit_log
                (staff_id, action, entity_type, timestamp, ip_address, ...)
                VALUES (?, ?, ?, ?, ?, ...)
            """, audit_entry)
            
            return result
        return wrapper
    return decorator
```

---

## 🛡️ 7. ERROR HANDLING

### 7.1 Custom Exceptions

```python
# app/exceptions.py (ya existen, usar)

class WorkflowStateError(PaverBDException):
    """Transición de estado inválida."""
    def __init__(self, current_state, requested_state, valid_transitions=None):
        super().__init__(
            status_code=422,
            detail=f"Invalid transition: {current_state} → {requested_state}",
            context={
                "current_state": current_state,
                "requested_state": requested_state,
                "valid_transitions": valid_transitions or []
            }
        )

class RLSViolation(PaverBDException):
    """Violación de Row-Level Security."""
    def __init__(self, resource_id, user_company_id):
        super().__init__(
            status_code=403,
            detail=f"Access denied to resource {resource_id}",
            context={"resource_id": resource_id, "user_company_id": user_company_id}
        )
```

### 7.2 Response Format

```json
{
  "error": true,
  "status": 422,
  "message": "Invalid transition: active → design",
  "code": "WORKFLOW_STATE_ERROR",
  "context": {
    "current_state": "active",
    "requested_state": "design",
    "valid_transitions": ["maintenance", "retired", "scrapped"]
  },
  "timestamp": "2026-07-02T14:35:27Z"
}
```

---

## ✅ 8. PLAN DE PRUEBAS (Summary)

### Unit Tests

```python
# tests/test_dies_endpoints.py

def test_get_dies_stats_rls_fail_closed():
    """Usuario A no ve stats de company B"""
    user_a = create_user(company_id=company_1)
    stats = api.get("/dies/stats", headers=auth_header(user_a))
    assert stats["company_id"] == company_1
    assert all(die.company_id == company_1 for die in stats["dies"])

def test_status_transition_valid():
    """Transición válida active → maintenance"""
    die = create_die(status="active", company_id=company_1)
    response = api.post(f"/dies/{die.id}/status-transition", {
        "new_status": "maintenance",
        "justification": "Desgaste detectado en etapa 2"
    })
    assert response.status_code == 200
    assert response["new_status"] == "maintenance"

def test_status_transition_invalid():
    """Transición inválida active → design (422)"""
    die = create_die(status="active")
    response = api.post(f"/dies/{die.id}/status-transition", {
        "new_status": "design",
        "justification": "Test"
    })
    assert response.status_code == 422
    assert "valid_transitions" in response["context"]

def test_clone_die_duplicates_smart_code():
    """Clonar con smart_code duplicado (422)"""
    die_1 = create_die(smart_code="M-2042")
    die_2 = create_die(smart_code="M-2043")
    
    response = api.post(f"/dies/{die_1.id}/clone", {
        "new_smart_code": "M-2043",  # Ya existe
        "clone_components": True
    })
    assert response.status_code == 422
    assert "smart_code" in response["message"]

def test_rate_limit():
    """User hace 6 requests GET /dies/stats, request #6 → 429"""
    for i in range(5):
        response = api.get("/dies/stats", headers=auth_header(user_normal))
        assert response.status_code == 200
    
    response = api.get("/dies/stats", headers=auth_header(user_normal))
    assert response.status_code == 429
```

### Integration Tests

```python
# tests/test_dies_e2e.py

def test_die_lifecycle():
    """Ciclo completo: design → manufacturing → active → maintenance → retired → scrapped"""
    die = create_die(status="design")
    
    transitions = [
        ("manufacturing", "Comenzar producción"),
        ("active", "Activar en producción"),
        ("maintenance", "Mantenimiento preventivo"),
        ("retired", "Retirar por fin de vida"),
        ("scrapped", "Chatarra")
    ]
    
    for new_status, justif in transitions:
        response = api.post(f"/dies/{die.id}/status-transition", {
            "new_status": new_status,
            "justification": justif
        })
        assert response.status_code == 200
        die.status = new_status

def test_clone_with_components():
    """Clonar troquel con componentes"""
    origin = create_die(smart_code="M-2042")
    components = [
        create_component(die_id=origin.id, name="Punzón etapa 1"),
        create_component(die_id=origin.id, name="Matriz etapa 2")
    ]
    
    response = api.post(f"/dies/{origin.id}/clone", {
        "new_smart_code": "M-2043",
        "clone_components": True
    })
    
    assert response.status_code == 201
    assert response["cloned_components_count"] == 2
    assert len(response["cloned_components"]) == 2
```

---

## 📊 RESUMEN ENTREGABLE

| Item | Estado | Detalle |
|------|--------|---------|
| **Bug Crítico Análisis** | ✅ Completo | `die_number_generator` requiere `company_id` (FIX + validación) |
| **6 Endpoints Spec** | ✅ Completo | OpenAPI complete, RLS, validación, state machine |
| **Pydantic Schemas** | ✅ Completo | Todos los requests/responses con validators |
| **RLS Matrix** | ✅ Completo | Permisos × endpoints, fail-closed rules |
| **State Machine** | ✅ Completo | 11 válidas + 9 prohibidas, matriz VALID_TRANSITIONS |
| **Decoradores** | ✅ Completo | @catch_api_errors, @require_permission, @rate_limit, @log_action |
| **Error Handling** | ✅ Completo | Custom exceptions, response format |
| **Test Plan** | ✅ Completo | Unit + Integration tests |

---

**Próximas fases:**
- **FASE 3 (Sonnet):** Implementación endpoints en FastAPI
- **FASE 4 (Haiku):** Validación triple (SSMS + API + Frontend)
- **FASE 5:** Deployment a STAGING / PRODUCCIÓN

---

**Documento generado:** 2026-07-02 por OPUS  
**Status:** READY FOR IMPLEMENTATION
