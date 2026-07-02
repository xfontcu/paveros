"""
PHASE 2 — Pydantic Schemas para Endpoints Dies (Stats, Wear, Cost, Clone, Transition, Maintenance)
Pseudocode + docstrings completos, listo para implementación Sonnet

Ubicación final: F:\PaverOS\GrupoPaver\core\backend\app\schemas\dies.py (AGREGAR AL FINAL)

Fecha: 2026-07-02
Autor: OPUS
Status: READY FOR IMPLEMENTATION
"""

from datetime import datetime, date
from enum import Enum
from typing import Optional, List, Literal, Dict, Any
from uuid import UUID
from pydantic import BaseModel, Field, field_validator, ConfigDict


# ============================================================================
# ENUMERACIONES
# ============================================================================

class DieStatusEnum(str, Enum):
    """Estados del troquel - SINCRONIZADO con SQL CHECK ck_dies_status.

    Alineado exactamente con los 6 estados en BD:
    - design: Diseño inicial
    - manufacturing: En fabricación
    - active: En producción activa
    - maintenance: En mantenimiento preventivo
    - retired: Retirado de servicio
    - scrapped: Chatarra (terminal)
    """
    DESIGN = "design"
    MANUFACTURING = "manufacturing"
    ACTIVE = "active"
    MAINTENANCE = "maintenance"
    RETIRED = "retired"
    SCRAPPED = "scrapped"


class MaintenanceTypeEnum(str, Enum):
    """Tipos de mantenimiento preventivo."""
    SHARPEN = "sharpen"           # Afilado de punzones/matrices
    INSPECTION = "inspection"     # Inspección visual
    REPAIR = "repair"             # Reparación de daños
    REWORK = "rework"             # Reelaboración
    COMPREHENSIVE = "comprehensive"  # Mantenimiento integral


class AlertLevelEnum(str, Enum):
    """Niveles de alerta de desgaste."""
    LOW = "LOW"          # <25% desgaste
    MEDIUM = "MEDIUM"    # 25-50% desgaste
    HIGH = "HIGH"        # 50-75% desgaste
    CRITICAL = "CRITICAL"  # >75% desgaste


# ============================================================================
# MÁQUINA DE ESTADOS
# ============================================================================

VALID_DIE_TRANSITIONS: Dict[str, set] = {
    """
    Matriz de transiciones válidas (11 totales).

    VÁLIDAS (11):
      design       → manufacturing, abandoned
      manufacturing → design, active, failed
      active       → maintenance, retired, scrapped
      maintenance  → active, retired, scrapped
      retired      → scrapped
      scrapped     → (terminal)

    PROHIBIDAS (9):
      active       → design, manufacturing, abandoned, failed
      retired      → active, manufacturing, maintenance, abandoned, failed, design
      (etc.)

    USO EN ENDPOINT:
      if (current_status, new_status) not in VALID_TRANSITIONS[current_status]:
          raise WorkflowStateError(...)
    """
    "design": {"manufacturing", "abandoned"},
    "manufacturing": {"design", "active", "failed"},
    "active": {"maintenance", "retired", "scrapped"},
    "maintenance": {"active", "retired", "scrapped"},
    "retired": {"scrapped"},
    "scrapped": set(),  # Terminal state
}


# ============================================================================
# ENDPOINT 1: GET /api/v1/dies/stats
# ============================================================================

class DieStatsResponse(BaseModel):
    """
    Respuesta: KPIs agregados de troqueles por company.

    Ejemplo:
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
        "period": {"from": "2026-06-02", "to": "2026-07-02"}
    }
    """
    company_id: UUID = Field(
        ...,
        description="UUID de la empresa (RLS context)"
    )
    active_count: int = Field(
        ge=0,
        description="Cantidad de troqueles con status=active"
    )
    maintenance_count: int = Field(
        ge=0,
        description="Cantidad de troqueles con status=maintenance"
    )
    retired_count: int = Field(
        ge=0,
        description="Cantidad de troqueles con status=retired"
    )
    scrapped_count: int = Field(
        ge=0,
        description="Cantidad de troqueles con status=scrapped"
    )
    total_cost_usd: float = Field(
        ge=0,
        description="Costo total de troqueles (material + manufacturing + maintenance)"
    )
    avg_lifespan_days: float = Field(
        ge=0,
        description="Promedio de vida (created_at → retired/scrapped)"
    )
    total_strokes_lifetime: int = Field(
        ge=0,
        description="Total de golpes históricos acumulados"
    )
    avg_strokes_per_die: float = Field(
        ge=0,
        description="Promedio golpes por troquel"
    )
    last_updated: datetime = Field(
        ...,
        description="Timestamp ISO 8601 UTC del cálculo"
    )
    period: Dict[str, str] = Field(
        ...,
        description="Rango de fechas {'from': YYYY-MM-DD, 'to': YYYY-MM-DD}"
    )

    model_config = ConfigDict(
        json_encoders={datetime: lambda v: v.isoformat()}
    )


# ============================================================================
# ENDPOINT 2: GET /api/v1/dies/{id}/wear-status
# ============================================================================

class DieWearStatusResponse(BaseModel):
    """
    Respuesta: Estado de desgaste del troquel + ETA mantenimiento.

    Cálculo:
    - wear_percent = (current_strokes / total_strokes_limit) * 100
    - cops_remaining = ceil((total_strokes_limit - current_strokes) / strokes_per_cop)
    - days_remaining = (next_maintenance_date - hoy).days
    - alert_level basado en wear_percent:
        * <25% → LOW
        * 25-50% → MEDIUM
        * 50-75% → HIGH
        * >75% → CRITICAL

    Ejemplo:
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
    """
    die_id: UUID
    die_number: str
    wear_percent: float = Field(
        ge=0,
        le=100,
        description="Porcentaje de desgaste (0-100)"
    )
    cops_remaining: int = Field(
        ge=0,
        description="Vidas útiles (cops) restantes estimadas"
    )
    days_remaining: int = Field(
        ge=0,
        description="Días hasta próxima mantención"
    )
    next_maintenance_date: datetime = Field(
        ...,
        description="Próxima fecha de mantenimiento ISO 8601 UTC"
    )
    strokes_since_last_maintenance: int = Field(
        ge=0,
        description="Golpes acumulados desde último mantenimiento"
    )
    total_strokes_limit: int = Field(
        ge=1,
        description="Límite total de golpes diseñados para el troquel"
    )
    status: str = Field(
        ...,
        description="Status actual del troquel (design, manufacturing, active, ...)"
    )
    alert_level: AlertLevelEnum = Field(
        ...,
        description="Nivel de alerta basado en desgaste"
    )
    recommendations: List[str] = Field(
        default_factory=list,
        description="Recomendaciones de mantención/acción"
    )

    model_config = ConfigDict(
        json_encoders={datetime: lambda v: v.isoformat()}
    )


# ============================================================================
# ENDPOINT 3: GET /api/v1/dies/{id}/cost-summary
# ============================================================================

class DieCostBreakdown(BaseModel):
    """Desglose descriptivo de costo."""
    material: str = Field(
        ...,
        description="Tipo de material y cantidad (ej: 'Acero H13, 85kg')"
    )
    manufacturing: str = Field(
        ...,
        description="Descripción del proceso de fabricación (ej: 'Mecanizado CNC + pulido, ~40h')"
    )
    maintenance: str = Field(
        ...,
        description="Historial de mantenimiento (ej: 'Afilados 3x, reparaciones 2x')"
    )


class DieCostSummaryResponse(BaseModel):
    """
    Respuesta: Desglose completo de costo del troquel.

    Cálculos:
    - cost_per_stroke_usd = total_cost_usd / total_strokes_lifetime
    - cost_per_cop_usd = total_cost_usd / cops_completed

    Ejemplo:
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
    """
    die_id: UUID
    die_number: str
    material_cost_usd: float = Field(
        ge=0,
        description="Costo de material USD"
    )
    manufacturing_cost_usd: float = Field(
        ge=0,
        description="Costo de fabricación USD"
    )
    maintenance_cost_usd: float = Field(
        ge=0,
        description="Costo de mantenimiento acumulado USD"
    )
    total_cost_usd: float = Field(
        ge=0,
        description="Costo total acumulado USD"
    )
    cost_per_stroke_usd: float = Field(
        ge=0,
        description="Costo amortizado por golpe USD"
    )
    cost_per_cop_usd: float = Field(
        ge=0,
        description="Costo amortizado por vida útil (cop) USD"
    )
    breakdown: DieCostBreakdown = Field(
        ...,
        description="Desglose descriptivo"
    )


# ============================================================================
# ENDPOINT 4: POST /api/v1/dies/{id}/clone
# ============================================================================

class DieCloneRequest(BaseModel):
    """
    Request: Parámetros para clonar un troquel.

    Validaciones:
    1. new_smart_code debe ser único en BD (raise 422 si duplicado)
    2. new_smart_code debe cumplir patrón [MC]-NNNN o [MC]-NNNNN
    3. Si clone_components=true, copiar BOM del die origen

    Ejemplo:
    {
        "new_smart_code": "M-2043",
        "clone_components": true,
        "notes_suffix": "Clonado de M-2042"
    }
    """
    new_smart_code: str = Field(
        ...,
        pattern=r'^[MC]-\d{4,5}$',
        description="Smart code nuevo formato M-NNNN o M-NNNNN"
    )
    clone_components: bool = Field(
        default=True,
        description="Si true, copiar BOM (componentes) del die origen"
    )
    notes_suffix: Optional[str] = Field(
        default=None,
        max_length=500,
        description="Suffix a agregar en notes del nuevo troquel"
    )

    @field_validator("new_smart_code")
    @classmethod
    def validate_smart_code_format(cls, v: str) -> str:
        """Valida formato [MC]-NNNN o [MC]-NNNNN.

        Ejemplos válidos: M-0001, C-5678, M-12345
        Ejemplos inválidos: M-001 (muy corto), X-1234 (prefijo inválido), M_1234 (separador inválido)
        """
        if not v or len(v) < 6:
            raise ValueError("smart_code too short")
        if v[0] not in ["M", "C"]:
            raise ValueError("smart_code must start with M or C")
        if v[1] != "-":
            raise ValueError("smart_code must have dash after prefix")
        digits = v[2:]
        if not digits.isdigit() or len(digits) < 4 or len(digits) > 5:
            raise ValueError("smart_code must have 4-5 digits")
        return v


class DieClonedComponent(BaseModel):
    """Componente incluido en clonación."""
    component_def_id: UUID = Field(..., description="ID del componente")
    component_name: str = Field(..., description="Nombre legible del componente")
    quantity_required: int = Field(ge=1, description="Cantidad requerida")


class DieCloneResponse(BaseModel):
    """
    Response: Resultado de la clonación.

    Ejemplo:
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
    """
    new_die_id: UUID = Field(..., description="UUID del nuevo troquel creado")
    new_smart_code: str = Field(..., description="Smart code del nuevo troquel")
    source_die_id: UUID = Field(..., description="UUID del troquel origen")
    source_smart_code: str = Field(..., description="Smart code del troquel origen")
    cloned_components_count: int = Field(
        ge=0,
        description="Total de componentes clonados"
    )
    cloned_components: List[DieClonedComponent] = Field(
        default_factory=list,
        description="Lista detallada de componentes clonados"
    )


# ============================================================================
# ENDPOINT 5: POST /api/v1/dies/{id}/status-transition
# ============================================================================

class DieStatusTransitionRequest(BaseModel):
    """
    Request: Cambiar estado del troquel (máquina de estados).

    Validaciones:
    1. new_status debe estar en {design, manufacturing, active, maintenance, retired, scrapped}
    2. Transición (current_status → new_status) debe estar en VALID_TRANSITIONS
    3. justification debe tener min 10 chars, max 1000

    Máquina de estados (VÁLIDAS):
    - design → manufacturing, abandoned
    - manufacturing → design, active, failed
    - active → maintenance, retired, scrapped
    - maintenance → active, retired, scrapped
    - retired → scrapped
    - scrapped → (terminal)

    Si transición es inválida → 422 Unprocessable Entity con lista de transiciones válidas

    Ejemplo:
    {
        "new_status": "maintenance",
        "justification": "Desgaste detectado en etapa 2, afilar punzones"
    }
    """
    new_status: str = Field(
        ...,
        pattern=r'^(design|manufacturing|active|maintenance|retired|scrapped)$',
        description="Nuevo status objetivo"
    )
    justification: str = Field(
        ...,
        min_length=10,
        max_length=1000,
        description="Justificación del cambio (10-1000 caracteres)"
    )

    @field_validator("new_status")
    @classmethod
    def validate_status_value(cls, v: str) -> str:
        """Valida que new_status sea uno de los estados válidos."""
        valid_statuses = {"design", "manufacturing", "active", "maintenance", "retired", "scrapped"}
        if v not in valid_statuses:
            raise ValueError(f"Invalid status: {v}. Must be one of {valid_statuses}")
        return v

    @field_validator("justification")
    @classmethod
    def validate_justification(cls, v: str) -> str:
        """Valida que justification sea descriptiva (no SQL injection, etc)."""
        # Protección básica contra inyección
        forbidden = ["'", '"', ";", "--", "/*", "*/", "xp_", "sp_"]
        v_lower = v.lower()
        for pattern in forbidden:
            if pattern in v_lower:
                raise ValueError(f"Invalid character in justification: {pattern}")
        return v


class DieStatusTransitionResponse(BaseModel):
    """
    Response: Transición completada.

    Ejemplo:
    {
        "die_id": "550e8400-e29b-41d4-a716-446655440001",
        "die_number": "M-2042",
        "previous_status": "active",
        "new_status": "maintenance",
        "transition_timestamp": "2026-07-02T14:35:27Z",
        "justification": "Desgaste detectado en etapa 2, afilar punzones",
        "transitioned_by": "xfontcuberta@paver.es"
    }
    """
    die_id: UUID = Field(..., description="UUID del troquel")
    die_number: str = Field(..., description="Número del troquel (M-NNNN)")
    previous_status: str = Field(..., description="Status anterior")
    new_status: str = Field(..., description="Status nuevo")
    transition_timestamp: datetime = Field(
        ...,
        description="Timestamp ISO 8601 UTC de la transición"
    )
    justification: str = Field(..., description="Justificación guardada")
    transitioned_by: str = Field(
        ...,
        description="Email del usuario que realizó el cambio"
    )

    model_config = ConfigDict(
        json_encoders={datetime: lambda v: v.isoformat()}
    )


# ============================================================================
# ENDPOINT 6: PUT /api/v1/dies/{id}/maintenance-plan
# ============================================================================

class DieMaintenancePlanRequest(BaseModel):
    """
    Request: Actualizar plan de mantenimiento preventivo.

    Validaciones:
    1. next_maintenance_date debe ser futuro (> hoy + 0 días)
    2. maintenance_interval_days debe estar en rango [1, 365]
    3. Solo puede actualizar si die.status ∈ {active, maintenance}

    Ejemplo:
    {
        "next_maintenance_date": "2026-07-20T08:00:00Z",
        "maintenance_interval_days": 30,
        "maintenance_type": "sharpen"
    }
    """
    next_maintenance_date: datetime = Field(
        ...,
        description="Próxima fecha de mantenimiento ISO 8601 UTC"
    )
    maintenance_interval_days: int = Field(
        ...,
        ge=1,
        le=365,
        description="Intervalo entre mantenimientos (1-365 días)"
    )
    maintenance_type: MaintenanceTypeEnum = Field(
        ...,
        description="Tipo de mantenimiento a realizar"
    )

    @field_validator("next_maintenance_date")
    @classmethod
    def validate_future_date(cls, v: datetime) -> datetime:
        """Valida que la fecha sea futura.

        Si fecha es <= ahora → ValueError (Pydantic convierte a 422)
        """
        from datetime import datetime as dt, timezone
        now_utc = dt.now(timezone.utc)
        if v <= now_utc:
            raise ValueError("next_maintenance_date must be in the future")
        return v


class DieMaintenancePlanPrevious(BaseModel):
    """Plan de mantenimiento anterior (antes del update)."""
    next_maintenance_date: Optional[datetime] = None
    maintenance_interval_days: Optional[int] = None

    model_config = ConfigDict(
        json_encoders={datetime: lambda v: v.isoformat() if v else None}
    )


class DieMaintenancePlanUpdated(BaseModel):
    """Plan de mantenimiento nuevo (después del update)."""
    next_maintenance_date: datetime = Field(..., description="Nueva próxima fecha")
    maintenance_interval_days: int = Field(..., description="Nuevo intervalo en días")
    maintenance_type: MaintenanceTypeEnum = Field(..., description="Tipo de mantenimiento")

    model_config = ConfigDict(
        json_encoders={datetime: lambda v: v.isoformat()}
    )


class DieMaintenancePlanResponse(BaseModel):
    """
    Response: Plan de mantenimiento actualizado.

    Ejemplo:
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
    """
    die_id: UUID = Field(..., description="UUID del troquel")
    die_number: str = Field(..., description="Número del troquel")
    previous_maintenance_plan: DieMaintenancePlanPrevious = Field(
        ...,
        description="Plan anterior (puede ser null si era primera actualización)"
    )
    updated_plan: DieMaintenancePlanUpdated = Field(
        ...,
        description="Plan nuevo actualizado"
    )
    updated_at: datetime = Field(
        ...,
        description="Timestamp ISO 8601 UTC de la actualización"
    )
    updated_by: str = Field(
        ...,
        description="Email del usuario que realizó la actualización"
    )

    model_config = ConfigDict(
        json_encoders={datetime: lambda v: v.isoformat()}
    )


# ============================================================================
# VALIDACIONES COMPARTIDAS
# ============================================================================

def validate_rls_company_id(company_id: UUID, current_user: dict) -> None:
    """
    Helper para validar que user tiene acceso a company_id.

    Uso:
        validate_rls_company_id(die.company_id, current_user)

    Raise:
        RLSViolation si company_id != current_user.company_id (y user no es L6)
    """
    from app.exceptions import RLSViolation

    user_company_id = current_user.get("company_id")
    user_security_level = current_user.get("security_level", 0)

    # L6 (DEITY) bypassa RLS
    if user_security_level >= 6:
        return

    if str(company_id) != str(user_company_id):
        raise RLSViolation(
            resource_id=str(company_id),
            user_company_id=str(user_company_id)
        )


def validate_state_transition(current_status: str, new_status: str) -> None:
    """
    Helper para validar transiciones de estado.

    Uso:
        validate_state_transition(die.status, request.new_status)

    Raise:
        WorkflowStateError si transición no es válida
    """
    from app.exceptions import WorkflowStateError

    if new_status not in VALID_DIE_TRANSITIONS.get(current_status, set()):
        valid_transitions = list(VALID_DIE_TRANSITIONS.get(current_status, set()))
        raise WorkflowStateError(
            current_state=current_status,
            requested_state=new_status,
            valid_transitions=valid_transitions
        )


# ============================================================================
# RESUMEN DE SCHEMAS AGREGADOS
# ============================================================================

__all__ = [
    # Enums
    "DieStatusEnum",
    "MaintenanceTypeEnum",
    "AlertLevelEnum",
    # State machine
    "VALID_DIE_TRANSITIONS",
    # Endpoint 1
    "DieStatsResponse",
    # Endpoint 2
    "DieWearStatusResponse",
    # Endpoint 3
    "DieCostBreakdown",
    "DieCostSummaryResponse",
    # Endpoint 4
    "DieCloneRequest",
    "DieClonedComponent",
    "DieCloneResponse",
    # Endpoint 5
    "DieStatusTransitionRequest",
    "DieStatusTransitionResponse",
    # Endpoint 6
    "DieMaintenancePlanRequest",
    "DieMaintenancePlanPrevious",
    "DieMaintenancePlanUpdated",
    "DieMaintenancePlanResponse",
    # Helpers
    "validate_rls_company_id",
    "validate_state_transition",
]
