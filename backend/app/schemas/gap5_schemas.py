"""
GAP 5 Schemas - Advanced Audit System + Document Control
Pydantic models para auditoría avanzada, alertas y compliance GDPR
"""

from pydantic import BaseModel, Field, validator
from datetime import datetime
from typing import Optional, List, Dict, Any
from uuid import UUID
from enum import Enum


# ============================================================================
# ENUMS
# ============================================================================

class AccionEnum(str, Enum):
    INSERT = "INSERT"
    UPDATE = "UPDATE"
    DELETE = "DELETE"


class SeveridadAlertaEnum(str, Enum):
    CRITICAL = "CRITICAL"
    WARNING = "WARNING"
    INFO = "INFO"


class EstadoAlertaEnum(str, Enum):
    PENDING = "PENDING"
    APPROVED = "APPROVED"
    ESCALATED = "ESCALATED"
    RESOLVED = "RESOLVED"


class TipoSolicitudGDPREnum(str, Enum):
    DELETE = "DELETE"
    ACCESS = "ACCESS"
    RECTIFY = "RECTIFY"
    PORTABILITY = "PORTABILITY"


class EstadoSolicitudGDPREnum(str, Enum):
    PENDING = "PENDING"
    PROCESSING = "PROCESSING"
    COMPLETED = "COMPLETED"
    DENIED = "DENIED"


# ============================================================================
# REQUEST MODELS
# ============================================================================

class LogCellChangeRequest(BaseModel):
    """Log de cambio a nivel celda"""
    tabla_auditada: str = Field(..., min_length=1, max_length=255)
    columna_modificada: str = Field(..., min_length=1, max_length=255)
    valor_anterior: Optional[str] = None
    valor_nuevo: Optional[str] = None
    accion: AccionEnum
    fila_pk: str = Field(..., min_length=1)
    application_name: Optional[str] = None

    @validator('valor_nuevo')
    def validate_nuevo(cls, v, values):
        accion = values.get('accion')
        if accion == AccionEnum.INSERT and v is None:
            raise ValueError('valor_nuevo required for INSERT')
        return v

    @validator('valor_anterior')
    def validate_anterior(cls, v, values):
        accion = values.get('accion')
        if accion in [AccionEnum.UPDATE, AccionEnum.DELETE] and v is None:
            raise ValueError(f'valor_anterior required for {accion}')
        return v


class CreateAuditSnapshotRequest(BaseModel):
    """Crear snapshot histórico completo de un registro"""
    tabla_auditada: str
    fila_pk: str
    snapshot_antes: Dict[str, Any] = Field(default_factory=dict)
    snapshot_despues: Dict[str, Any]


class CreateAlertRuleRequest(BaseModel):
    """Crear regla de alerta automática"""
    tabla_objetivo: str
    columna_objetivo: Optional[str] = None
    descripcion: str
    condicion_sql: str
    severidad: SeveridadAlertaEnum
    escalacion_emails: Optional[List[str]] = None

    @validator('escalacion_emails')
    def validate_emails(cls, v):
        if v:
            for email in v:
                if '@' not in email:
                    raise ValueError(f'Invalid email: {email}')
        return v


class SubmitGDPRRequestRequest(BaseModel):
    """Solicitud GDPR (derecho olvido, acceso, rectificación)"""
    tipo_solicitud: TipoSolicitudGDPREnum
    usuario_id: UUID
    notas: Optional[str] = None


class ApproveAuditChangeRequest(BaseModel):
    """Aprobar cambio auditado"""
    audit_id: int
    approved_by: UUID
    notas: Optional[str] = None


class ResolveAlertRequest(BaseModel):
    """Resolver alerta auditada"""
    alert_id: int
    resolved_by: UUID
    resolucion_nota: str


class AuditTrailQueryRequest(BaseModel):
    """Query para obtener trazabilidad auditada"""
    tabla_auditada: Optional[str] = None
    usuario_id: Optional[UUID] = None
    fecha_desde: Optional[datetime] = None
    fecha_hasta: Optional[datetime] = None
    limit: int = Field(default=100, ge=1, le=10000)
    offset: int = Field(default=0, ge=0)


# ============================================================================
# RESPONSE MODELS
# ============================================================================

class AuditCellChangeResponse(BaseModel):
    """Response para cambio de celda auditado"""
    audit_id: int
    tabla_auditada: str
    columna_modificada: str
    valor_anterior: Optional[str]
    valor_nuevo: Optional[str]
    accion: AccionEnum
    timestamp_cambio: datetime
    usuario_id: UUID
    hash_actual: str
    is_approved: bool
    is_tampered: bool

    class Config:
        from_attributes = True


class AuditSnapshotResponse(BaseModel):
    """Response para snapshot histórico"""
    snapshot_id: int
    tabla_auditada: str
    fila_pk: str
    snapshot_antes: Dict[str, Any]
    snapshot_despues: Dict[str, Any]
    creado_en: datetime
    hash_snapshot: str

    class Config:
        from_attributes = True


class AlertRuleResponse(BaseModel):
    """Response para regla de alerta"""
    rule_id: int
    tabla_objetivo: str
    columna_objetivo: Optional[str]
    descripcion: str
    severidad: SeveridadAlertaEnum
    activa: bool
    creada_en: datetime

    class Config:
        from_attributes = True


class AlertQueueResponse(BaseModel):
    """Response para alerta en cola"""
    alert_id: int
    rule_id: int
    audit_id: int
    triggered_at: datetime
    estado: EstadoAlertaEnum
    resolucion_nota: Optional[str] = None

    class Config:
        from_attributes = True


class GDPRRequestResponse(BaseModel):
    """Response para solicitud GDPR"""
    request_id: int
    usuario_id: UUID
    tipo_solicitud: TipoSolicitudGDPREnum
    estado: EstadoSolicitudGDPREnum
    solicitado_en: datetime
    procesado_en: Optional[datetime] = None
    dias_desde_solicitud: int

    class Config:
        from_attributes = True


class AuditTrailResponse(BaseModel):
    """Trazabilidad consolidada con redacción PII"""
    audit_id: int
    tabla_auditada: str
    columna_modificada: str
    valor_anterior_redactado: Optional[str]
    valor_nuevo_redactado: Optional[str]
    accion: AccionEnum
    timestamp_cambio: datetime
    usuario_redactado: str
    is_approved: bool
    is_tampered: bool
    proceso_nombre: Optional[str] = None

    class Config:
        from_attributes = True


class AuditDashboardSummaryResponse(BaseModel):
    """Resumen dashboard auditoría"""
    total_cambios: int
    cambios_no_aprobados: int
    alertas_pendientes: int
    solicitudes_gdpr_pendientes: int
    registros_sospechosos: int
    cambios_ultimas_24h: int
    usuarios_activos: int


class ComplianceStatusResponse(BaseModel):
    """Status de cumplimiento normativo"""
    gdpr_compliant: bool
    iso27001_compliant: bool
    iatf_compliant: bool
    lopd_compliant: bool
    audit_integrity_verified: bool
    last_verification: datetime
    alerts_by_severity: Dict[str, int]  # {"CRITICAL": 5, "WARNING": 12, ...}
