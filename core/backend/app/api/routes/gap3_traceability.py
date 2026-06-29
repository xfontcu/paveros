"""
GAP 3 API Routes - Integrated Traceability (Piece + Batch + Machine)
6 endpoints: log events, get chains, map items, log usage, log actions, impact analysis
"""

import logging
from fastapi import APIRouter, HTTPException, Depends, status, Request
from typing import Optional
from uuid import UUID

logger = logging.getLogger(__name__)

from app.api.dependencies import get_current_user
from app.middleware.rate_limit import limiter
from app.services.gap3_service import Gap3TraceabilityService
from app.schemas.gap3_schemas import (
    LogTraceabilityEventRequest, MapItemToBatchRequest, LogMachineUsageRequest,
    LogOperatorActionRequest, TraceabilityChainResponse,
    ItemBatchMappingResponse, MachineUsageResponse, OperatorActionResponse,
    ImpactAnalysisResponse, LogEventResponse
)

router = APIRouter(prefix="/gap3", tags=["gap3-traceability"])
service = Gap3TraceabilityService()


# ============================================================================
# ENDPOINT 1: POST /api/gap3/log-event — Log traceability event
# ============================================================================
@router.post(
    "/log-event",
    response_model=LogEventResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Log Traceability Event",
    description="Log an event in the complete traceability chain"
)
@limiter.limit("100/minute")
async def log_traceability_event(
    http_request: Request,
    request: LogTraceabilityEventRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Registrar Evento de Trazabilidad**

    Registra un evento en la cadena de trazabilidad integrada.

    **Tipos de Evento**:
    - `RECEIVED`: Recepción de material
    - `PROCESSED`: Procesamiento en máquina
    - `SHIPPED`: Envío/despacho
    - `SCRAPPED`: Rechazo/desecho
    - `REWORKED`: Reprocesamiento
    - `INSPECTED`: Inspección de calidad

    **Ejemplo Request**:
    ```json
    {
      "item_instance_id": "550e8400-e29b-41d4-a716-446655440000",
      "batch_id": "550e8400-e29b-41d4-a716-446655440001",
      "machine_id": "550e8400-e29b-41d4-a716-446655440002",
      "event_type": "PROCESSED",
      "location": "Machine A-01",
      "status": "OK",
      "quantity_processed": 100,
      "quantity_defect": 2
    }
    ```

    **Cumplimiento Normativo**:
    - IATF 16949 8.5.2 (Trazabilidad)
    - ISO 14001 8.5.2 (Gestión supply chain)
    - ISO 9001 8.2.4 (Control información externa)
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.log_traceability_event(request, company_id, user_id)
        return response

    except Exception as e:
        logger.exception("gap3_traceability: error logging event")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 2: GET /api/gap3/chain — Get traceability chain
# ============================================================================
@router.get(
    "/chain",
    response_model=TraceabilityChainResponse,
    summary="Get Traceability Chain",
    description="Get complete traceability chain for an item or batch"
)
@limiter.limit("200/minute")
async def get_traceability_chain(
    request: Request,
    item_instance_id: Optional[UUID] = None,
    batch_id: Optional[UUID] = None,
    current_user: dict = Depends(get_current_user)
):
    """
    **Obtener Cadena de Trazabilidad**

    Recupera la cadena completa de trazabilidad para un componente o lote.

    **Parámetros Query** (al menos uno requerido):
    - `item_instance_id`: ID de instancia del componente
    - `batch_id`: ID del lote de material

    **Respuesta Incluye**:
    - Lista de eventos cronológicos
    - Timestamps de inicio/fin
    - Duración total del proceso
    - Score de calidad (basado en defectos)
    - Estado de la cadena (ACTIVE, COMPLETED, SCRAPPED, RECALLED)

    **Casos de Uso**:
    - Rastrear componente de inicio a fin
    - Análisis de calidad de lote completo
    - Recall de producto (encontrar todos los afectados)
    - Auditoría de proceso
    """
    try:
        if not item_instance_id and not batch_id:
            raise HTTPException(
                status_code=400,
                detail="At least one of item_instance_id or batch_id is required"
            )

        company_id = UUID(current_user.get('company_id'))

        response = await service.get_traceability_chain(company_id, item_instance_id, batch_id)
        return response

    except Exception as e:
        logger.exception("gap3_traceability: error fetching chain")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 3: POST /api/gap3/map-item — Map item to batch
# ============================================================================
@router.post(
    "/map-item",
    response_model=ItemBatchMappingResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Map Item to Batch",
    description="Create mapping between item instance and material batch"
)
@limiter.limit("100/minute")
async def map_item_to_batch(
    http_request: Request,
    request: MapItemToBatchRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Mapear Componente a Lote**

    Establece la relación entre una instancia de componente y un lote de material.

    **Códigos de Uso**:
    - `CONSUMED`: Consumido en producción
    - `RESERVED`: Reservado para proyecto futuro
    - `ALLOCATED`: Asignado pero no usado
    - `SCRAPED`: Rechazo/desecho

    **Ejemplo Request**:
    ```json
    {
      "item_instance_id": "550e8400-e29b-41d4-a716-446655440000",
      "batch_id": "550e8400-e29b-41d4-a716-446655440001",
      "quantity_received": 500,
      "material_usage_code": "ALLOCATED"
    }
    ```

    **Uso**: Fundamental para rastrear qué lotes entraron en qué componentes.
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.map_item_to_batch(company_id, request, user_id)
        return response

    except Exception as e:
        logger.exception("gap3_traceability: error mapping item")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 4: POST /api/gap3/machine-usage — Log machine usage
# ============================================================================
@router.post(
    "/machine-usage",
    response_model=MachineUsageResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Log Machine Usage",
    description="Register machine usage for production run"
)
@limiter.limit("100/minute")
async def log_machine_usage(
    http_request: Request,
    request: LogMachineUsageRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Registrar Uso de Máquina**

    Registra el uso de una máquina durante un run de producción.

    **Parámetros Capturados**:
    - Tiempos inicio/fin
    - Cantidad procesada
    - Defectos detectados
    - Estado de máquina (RUNNING, IDLE, MAINTENANCE, etc)
    - Operador responsable

    **Ejemplo Request**:
    ```json
    {
      "machine_id": "550e8400-e29b-41d4-a716-446655440002",
      "start_datetime": "2026-05-09T14:00:00",
      "end_datetime": "2026-05-09T18:00:00",
      "items_processed": 1000,
      "items_defect": 5,
      "machine_status": "RUNNING"
    }
    ```

    **Aplicaciones**:
    - OEE calculation (Overall Equipment Effectiveness)
    - Predictive maintenance
    - Machine downtime analysis
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.log_machine_usage(company_id, request, user_id)
        return response

    except Exception as e:
        logger.exception("gap3_traceability: error logging machine usage")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 5: POST /api/gap3/operator-action — Log operator action
# ============================================================================
@router.post(
    "/operator-action",
    response_model=OperatorActionResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Log Operator Action",
    description="Register operator action during production"
)
@limiter.limit("200/minute")
async def log_operator_action(
    http_request: Request,
    request: LogOperatorActionRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Registrar Acción de Operario**

    Registra acciones del operario durante la producción.

    **Tipos de Acción**:
    - `START_JOB`: Inicio del job
    - `PAUSE_JOB`: Pausa (cambio herramienta, inspección)
    - `RESUME_JOB`: Reanudación
    - `END_JOB`: Finalización
    - `QUALITY_CHECK`: Control de calidad
    - `ADJUSTMENT`: Ajuste de máquina
    - `TOOL_CHANGE`: Cambio de herramienta
    - `ERROR`: Evento de error/incidencia

    **Ejemplo Request**:
    ```json
    {
      "operator_id": "550e8400-e29b-41d4-a716-446655440003",
      "machine_id": "550e8400-e29b-41d4-a716-446655440002",
      "action_type": "START_JOB",
      "quantity_produced": 500,
      "performance_rating": 4.5
    }
    ```

    **Métricas Capturadas**:
    - Rating de desempeño (1-5)
    - Cantidad producida
    - Defectos reportados
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.log_operator_action(company_id, request, user_id)
        return response

    except Exception as e:
        logger.exception("gap3_traceability: error logging operator action")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 6: GET /api/gap3/impact/{batch_id} — Impact analysis
# ============================================================================
@router.get(
    "/impact/{batch_id}",
    response_model=ImpactAnalysisResponse,
    summary="Impact Analysis",
    description="Analyze downstream impact of a batch or component"
)
@limiter.limit("50/minute")
async def analyze_impact(
    request: Request,
    batch_id: UUID,
    current_user: dict = Depends(get_current_user)
):
    """
    **Análisis de Impacto**

    Analiza el impacto de un lote/componente en el proceso completo.

    **Métricas Calculadas**:
    - Cantidad de componentes afectados
    - Máquinas impactadas
    - Operarios involucrados
    - Tasa de defectos
    - Tasa de reprocesamiento
    - Tasa de rechazo

    **Respuesta**:
    ```json
    {
      "source_batch_id": "...",
      "affected_items_count": 1500,
      "affected_machines": ["M-A01", "M-A02", "M-B01"],
      "defect_rate": 3.2,
      "rework_rate": 2.1,
      "scrap_rate": 1.1
    }
    ```

    **Casos de Uso**:
    - Root cause analysis (RCA) de lotes problemáticos
    - Recall planning (¿cuántos componentes afectados?)
    - Cost analysis (cuánto cuesta este lote defectuoso)
    - Supplier performance evaluation
    """
    try:
        company_id = UUID(current_user.get('company_id'))

        response = await service.analyze_impact(company_id, batch_id)
        return response

    except Exception as e:
        logger.exception("gap3_traceability: error analyzing impact")
        raise HTTPException(status_code=500, detail="Internal error")
