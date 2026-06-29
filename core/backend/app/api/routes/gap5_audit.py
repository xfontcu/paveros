"""
GAP 5 API Routes - Advanced Audit System
5 endpoints para auditoría avanzada, alertas y cumplimiento GDPR
"""

import logging
from fastapi import APIRouter, HTTPException, Depends, status, Request
from typing import Optional
from datetime import datetime
from uuid import UUID

logger = logging.getLogger(__name__)

from app.api.dependencies import get_current_user
from app.middleware.rate_limit import limiter
from app.services.gap5_service import Gap5AuditService
from app.schemas.gap5_schemas import (
    LogCellChangeRequest, AuditCellChangeResponse,
    CreateAuditSnapshotRequest, AuditSnapshotResponse,
    CreateAlertRuleRequest, AlertRuleResponse,
    SubmitGDPRRequestRequest, GDPRRequestResponse,
    AuditTrailQueryRequest, AuditTrailResponse,
    AuditDashboardSummaryResponse, ComplianceStatusResponse
)

router = APIRouter(prefix="/gap5", tags=["gap5-audit"])
service = Gap5AuditService()


# ============================================================================
# ENDPOINT 1: POST /api/gap5/audit-log — Log cambio celda
# ============================================================================
@router.post(
    "/audit-log",
    response_model=AuditCellChangeResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Log Cell Change",
    description="Register a change at cell level (column value modification) with full traceability"
)
@limiter.limit("100/minute")
async def log_cell_change(
    http_request: Request,
    request: LogCellChangeRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Auditoría a Nivel Celda**

    Registra cambios de valor en columnas individuales con:
    - Hash criptográfico (SHA256)
    - Trazabilidad usuario/timestamp
    - Validación integridad
    - Verificación automática alertas

    **Ejemplo Request**:
    ```json
    {
      "tabla_auditada": "master.suppliers",
      "columna_modificada": "quality_score",
      "valor_anterior": "95.5",
      "valor_nuevo": "92.3",
      "accion": "UPDATE",
      "fila_pk": "sup_12345"
    }
    ```

    **Normativa Cumplida**:
    - ISO 27001 A.12.4.1 (Event Logging)
    - GDPR Art. 5(b) (Integridad)
    - IATF 16949 4.4.3 (Trazabilidad)
    """
    try:
        usuario_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.log_cell_change(request, usuario_id, company_id)
        return response

    except Exception as e:
        logger.exception("gap5_audit: error logging cell change")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 2: POST /api/gap5/snapshots — Crear snapshot histórico
# ============================================================================
@router.post(
    "/snapshots",
    response_model=AuditSnapshotResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create Record Snapshot",
    description="Create a complete JSON snapshot of a record before/after modification"
)
@limiter.limit("100/minute")
async def create_snapshot(
    http_request: Request,
    request: CreateAuditSnapshotRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Snapshots Históricos**

    Crea snapshots JSON completos de registros para:
    - Auditoría detallada de cambios
    - Recuperación punto-en-tiempo
    - Análisis impacto cambios
    - Cumplimiento GDPR Art. 15 (derecho acceso)

    **Ejemplo Request**:
    ```json
    {
      "tabla_auditada": "master.suppliers",
      "fila_pk": "sup_12345",
      "snapshot_antes": {
        "quality_score": 95.5,
        "on_time_delivery": 98.2,
        "last_audit_date": "2026-05-01"
      },
      "snapshot_despues": {
        "quality_score": 92.3,
        "on_time_delivery": 98.2,
        "last_audit_date": "2026-05-09"
      }
    }
    ```
    """
    try:
        usuario_id = UUID(current_user.get('staff_id'))
        response = await service.create_snapshot(request, usuario_id)
        return response

    except Exception as e:
        logger.exception("gap5_audit: error creating snapshot")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 3: POST /api/gap5/alert-rules — Crear regla de alerta
# ============================================================================
@router.post(
    "/alert-rules",
    response_model=AlertRuleResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create Alert Rule",
    description="Create automatic alert rule for critical changes"
)
@limiter.limit("50/minute")
async def create_alert_rule(
    http_request: Request,
    request: CreateAlertRuleRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Reglas de Alertas Automáticas**

    Define reglas que triggean alertas automáticas cuando:
    - Cambios críticos en datos sensibles
    - Valores fuera de rango permitido
    - Cambios por usuarios no autorizados
    - Patrones anómalo de cambios

    **Ejemplo Request**:
    ```json
    {
      "tabla_objetivo": "master.suppliers",
      "columna_objetivo": "quality_score",
      "descripcion": "Alert if quality score drops >5%",
      "condicion_sql": "ABS(valor_nuevo::float - valor_anterior::float) > 5",
      "severidad": "WARNING",
      "escalacion_emails": ["qa_manager@paver.com"]
    }
    ```
    """
    try:
        usuario_id = UUID(current_user.get('staff_id'))
        response = await service.create_alert_rule(request, usuario_id)
        return response

    except Exception as e:
        logger.exception("gap5_audit: error creating alert rule")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 4: GET /api/gap5/audit-trail — Obtener trazabilidad (con redacción PII)
# ============================================================================
@router.post(
    "/audit-trail",
    response_model=dict,
    summary="Get Audit Trail",
    description="Query audit trail with optional filters (PII redacted)"
)
@limiter.limit("200/minute")
async def get_audit_trail(
    http_request: Request,
    request: AuditTrailQueryRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Trazabilidad Auditada**

    Consulta el audit trail con:
    - Redacción automática de PII (emails, teléfonos, contraseñas)
    - Filtros flexibles (tabla, usuario, fecha)
    - Paginación
    - Compliance GDPR

    **Parámetros Query**:
    - `tabla_auditada`: Filtrar por tabla específica
    - `usuario_id`: Filtrar cambios de usuario específico
    - `fecha_desde`: Desde fecha (ISO 8601)
    - `fecha_hasta`: Hasta fecha (ISO 8601)
    - `limit`: Items por página (default: 100, max: 10000)
    - `offset`: Paginación offset (default: 0)

    **Ejemplo Request**:
    ```json
    {
      "tabla_auditada": "master.suppliers",
      "limit": 50,
      "offset": 0
    }
    ```

    **Normativa GDPR**: Datos sensibles automaticamente redactados para cumplir GDPR
    """
    try:
        response = await service.get_audit_trail(request)
        return response

    except Exception as e:
        logger.exception("gap5_audit: error fetching audit trail")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 5: GET /api/gap5/dashboard-summary — Resumen dashboard auditoría
# ============================================================================
@router.get(
    "/dashboard-summary",
    response_model=AuditDashboardSummaryResponse,
    summary="Audit Dashboard Summary",
    description="Get KPI summary for audit dashboard"
)
@limiter.limit("200/minute")
async def get_dashboard_summary(
    request: Request,
    current_user: dict = Depends(get_current_user)
):
    """
    **Dashboard KPIs**

    Retorna métricas clave para dashboard de auditoría:
    - Total cambios registrados
    - Cambios pendientes aprobación
    - Alertas pendientes resolución
    - Solicitudes GDPR pendientes
    - Registros con posible tampering
    - Actividad últimas 24h
    - Usuarios activos

    **Response**:
    ```json
    {
      "total_cambios": 15234,
      "cambios_no_aprobados": 42,
      "alertas_pendientes": 3,
      "solicitudes_gdpr_pendientes": 1,
      "registros_sospechosos": 0,
      "cambios_ultimas_24h": 156,
      "usuarios_activos": 23
    }
    ```
    """
    try:
        response = await service.get_dashboard_summary()
        return response

    except Exception as e:
        logger.exception("gap5_audit: error fetching dashboard summary")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT BONUS 1: POST /api/gap5/gdpr-request — Solicitud GDPR
# ============================================================================
@router.post(
    "/gdpr-request",
    response_model=GDPRRequestResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Submit GDPR Request",
    description="Submit GDPR request (right to deletion, access, etc)"
)
@limiter.limit("10/minute")
async def submit_gdpr_request(
    http_request: Request,
    request: SubmitGDPRRequestRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Solicitudes GDPR**

    Procesa solicitudes del artículo 17 GDPR:
    - Derecho al olvido (DELETE)
    - Derecho de acceso (ACCESS)
    - Derecho de rectificación (RECTIFY)
    - Derecho portabilidad (PORTABILITY)

    **Cumplimiento**: GDPR Art. 12 (30 días máximo respuesta)
    """
    try:
        usuario_solicitante = UUID(current_user.get('staff_id'))
        response = await service.submit_gdpr_request(request, usuario_solicitante)
        return response

    except Exception as e:
        logger.exception("gap5_audit: error submitting GDPR request")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT BONUS 2: GET /api/gap5/compliance-status — Estado cumplimiento
# ============================================================================
@router.get(
    "/compliance-status",
    response_model=ComplianceStatusResponse,
    summary="Compliance Status",
    description="Check compliance status against GDPR, ISO 27001, IATF 16949, LOPD"
)
@limiter.limit("200/minute")
async def get_compliance_status(
    request: Request,
    current_user: dict = Depends(get_current_user)
):
    """
    **Estado Cumplimiento Normativo**

    Verifica cumplimiento en tiempo real:
    - GDPR (integridad, derecho olvido, anonimización)
    - ISO 27001 (logging, protección logs)
    - IATF 16949 (trazabilidad)
    - LOPD (español, derechos ciudadanos)

    **Response**:
    ```json
    {
      "gdpr_compliant": true,
      "iso27001_compliant": true,
      "iatf_compliant": true,
      "lopd_compliant": true,
      "audit_integrity_verified": true,
      "last_verification": "2026-05-09T18:30:00",
      "alerts_by_severity": {
        "CRITICAL": 0,
        "WARNING": 2,
        "INFO": 5
      }
    }
    ```
    """
    try:
        response = await service.get_compliance_status()
        return response

    except Exception as e:
        logger.exception("gap5_audit: error fetching compliance status")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT BONUS 3: POST /api/gap5/verify-integrity — Verificar integridad
# ============================================================================
@router.post(
    "/verify-integrity",
    status_code=status.HTTP_200_OK,
    summary="Verify Audit Integrity",
    description="Verify audit logs integrity (detect tampering via hash verification)"
)
@limiter.limit("5/minute")
async def verify_integrity(
    request: Request,
    current_user: dict = Depends(get_current_user)
):
    """
    **Verificación Integridad Auditoría**

    Ejecuta verificación de integridad:
    - Valida hashes SHA256 de cambios
    - Detecta tampering (modificaciones post-facto)
    - Verifica cadena secuencial (sin gaps)
    - Reporta registros sospechosos

    **Cumplimiento ISO 27001 A.12.4.3**: Log protection
    """
    try:
        response = await service.verify_audit_integrity()
        return response

    except Exception as e:
        logger.exception("gap5_audit: error verifying integrity")
        raise HTTPException(status_code=500, detail="Internal error")
