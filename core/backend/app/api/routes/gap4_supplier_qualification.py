"""
GAP 4 API Routes - Supplier Qualification + Dynamic Scoring
5 endpoints: scoring rules, calculate scores, ranking, trends, alert thresholds
"""

import logging
from fastapi import APIRouter, HTTPException, Depends, status, Request
from typing import Optional
from uuid import UUID

logger = logging.getLogger(__name__)

from app.api.dependencies import get_current_user
from app.middleware.rate_limit import limiter
from app.services.gap4_service import Gap4SupplierQualificationService
from app.schemas.gap4_schemas import (
    CreateScoringRuleRequest, UpdateQualityIndicatorRequest, CreateAlertThresholdRequest,
    CalculateScoresRequest, ScoringRuleResponse, QualityIndicatorResponse,
    SupplierRankingResponse, AlertThresholdResponse, SupplierTrendResponse,
    CalculateScoresResponse
)

router = APIRouter(prefix="/gap4", tags=["gap4-supplier-qualification"])
service = Gap4SupplierQualificationService()


# ============================================================================
# ENDPOINT 1: POST /api/gap4/scoring-rules — Create/Update scoring rule
# ============================================================================
@router.post(
    "/scoring-rules",
    response_model=ScoringRuleResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create Scoring Rule",
    description="Create or update a dynamic supplier scoring rule with weighted criteria"
)
@limiter.limit("50/minute")
async def create_scoring_rule(
    http_request: Request,
    request: CreateScoringRuleRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Crear Regla de Scoring**

    Define criterios dinámicos de evaluación de proveedores con pesos personalizables:
    - Calidad 40%: defectiva, rework rate
    - On-time 30%: entregas a tiempo
    - Precio 20%: índice de costo normalizado
    - Cumplimiento 10%: auditorías, certificaciones

    **Ejemplo Request**:
    ```json
    {
      "rule_name": "Q1-2026 Standard",
      "weight_quality": 40,
      "weight_on_time": 30,
      "weight_price": 20,
      "weight_compliance": 10,
      "quality_threshold_min": 70,
      "on_time_threshold_min": 85
    }
    ```

    **Cumplimiento Normativo**:
    - IATF 16949 8.4.1 (Supplier Management)
    - ISO 14001 8.4.1 (Supplier Evaluation)
    - ISO 9001 8.4 (Supplier Control)
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.create_or_update_scoring_rule(request, company_id, user_id)
        return response

    except Exception as e:
        logger.exception("gap4_supplier: error creating scoring rule")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 2: POST /api/gap4/quality-indicators — Update quality metrics
# ============================================================================
@router.post(
    "/quality-indicators",
    response_model=QualityIndicatorResponse,
    status_code=status.HTTP_200_OK,
    summary="Update Quality Indicator",
    description="Update supplier quality metrics and recalculate weighted score"
)
@limiter.limit("100/minute")
async def update_quality_indicator(
    request: Request,
    supplier_id: UUID,
    body: UpdateQualityIndicatorRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Actualizar Indicador de Calidad**

    Actualiza métricas de rendimiento del proveedor:
    - Quality Score [0,100]: tasa de defectos, rework
    - On-time Delivery % [0,100]: entregas a tiempo
    - Cost Index: precio normalizado (100 = baseline)
    - Compliance Rating [0,100]: estado auditorías

    Sistema recalcula automáticamente el score ponderado.

    **Ejemplo Request**:
    ```json
    {
      "quality_score": 92.5,
      "on_time_delivery_pct": 96.0,
      "cost_index": 98.5,
      "compliance_rating": 94.0
    }
    ```

    **Tiers Automáticos**:
    - GOLD: >= 95
    - SILVER: >= 85
    - BRONZE: >= 70
    - AT_RISK: < 70
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.update_quality_indicator(company_id, supplier_id, body, user_id)
        return response

    except Exception as e:
        logger.exception("gap4_supplier: error updating quality indicator")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 3: GET /api/gap4/suppliers/ranking — Supplier ranking
# ============================================================================
@router.get(
    "/suppliers/ranking",
    response_model=SupplierRankingResponse,
    summary="Get Supplier Ranking",
    description="Get supplier ranking by weighted score with optional tier filter"
)
@limiter.limit("200/minute")
async def get_supplier_ranking(
    request: Request,
    performance_tier: Optional[str] = None,
    limit: int = 100,
    current_user: dict = Depends(get_current_user)
):
    """
    **Ranking de Proveedores**

    Obtiene ranking de proveedores ordenado por score ponderado.

    **Parámetros Query**:
    - `performance_tier`: Filtrar por GOLD, SILVER, BRONZE, AT_RISK (opcional)
    - `limit`: Número máximo de resultados (default: 100)

    **Respuesta**:
    ```json
    {
      "total_suppliers": 45,
      "suppliers": [
        {
          "supplier_id": "...",
          "supplier_name": "Supplier A",
          "weighted_score": 96.2,
          "performance_tier": "GOLD",
          "quality_score": 97.0,
          "on_time_delivery_pct": 98.5,
          "cost_index": 102.0,
          "compliance_rating": 95.0,
          "audit_findings_open": 0
        }
      ]
    }
    ```

    **Aplicaciones**:
    - Sourcing: seleccionar proveedores calificados
    - Procurement: negociación basada en performance
    - Quality: priorizar auditorías a proveedores AT_RISK
    """
    try:
        company_id = UUID(current_user.get('company_id'))

        response = await service.get_supplier_ranking(company_id, performance_tier, limit)
        return response

    except Exception as e:
        logger.exception("gap4_supplier: error fetching ranking")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 4: POST /api/gap4/calculate-scores — Trigger score calculation
# ============================================================================
@router.post(
    "/calculate-scores",
    response_model=CalculateScoresResponse,
    status_code=status.HTTP_200_OK,
    summary="Calculate Supplier Scores",
    description="Trigger weighted score calculation for a supplier"
)
@limiter.limit("100/minute")
async def calculate_supplier_scores(
    http_request: Request,
    request: CalculateScoresRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Calcular Scores**

    Ejecuta recálculo del score ponderado para un proveedor.

    **Trigger Reasons**:
    - `auto_calc`: Cálculo automático (scheduled)
    - `audit_result`: Tras auditoría de proveedor
    - `delivery_metric`: Actualización KPI entregas
    - `manual_adjustment`: Ajuste manual por usuario

    **Ejemplo Request**:
    ```json
    {
      "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
      "trigger_reason": "audit_result"
    }
    ```

    **Respuesta**:
    ```json
    {
      "supplier_id": "...",
      "weighted_score": 93.8,
      "performance_tier": "GOLD",
      "quality_score": 92.5,
      "on_time_delivery_pct": 96.0,
      "cost_index": 98.5,
      "compliance_rating": 94.0,
      "calculated_at": "2026-05-09T18:30:00"
    }
    ```
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.calculate_supplier_scores(
            company_id,
            request.supplier_id,
            user_id,
            request.trigger_reason
        )
        return response

    except Exception as e:
        logger.exception("gap4_supplier: error calculating scores")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 5: GET /api/gap4/suppliers/{supplier_id}/trends — Score trends
# ============================================================================
@router.get(
    "/suppliers/{supplier_id}/trends",
    response_model=SupplierTrendResponse,
    summary="Get Supplier Score Trends",
    description="Get historical score trends for a supplier (last 90 days by default)"
)
@limiter.limit("200/minute")
async def get_supplier_trends(
    request: Request,
    supplier_id: UUID,
    days_back: int = 90,
    current_user: dict = Depends(get_current_user)
):
    """
    **Tendencias de Score**

    Obtiene histórico de cambios de score para análisis de tendencias.

    **Parámetros Query**:
    - `days_back`: Días a retroceder (default: 90)

    **Respuesta**:
    ```json
    {
      "supplier_id": "...",
      "supplier_name": "Supplier A",
      "current_score": 93.8,
      "current_tier": "GOLD",
      "trend_direction": "UP",
      "history": [
        {
          "history_id": 1,
          "weighted_score_before": 91.2,
          "weighted_score_after": 93.8,
          "performance_tier_before": "SILVER",
          "performance_tier_after": "GOLD",
          "change_reason": "audit_result",
          "triggered_at": "2026-05-09T18:30:00"
        }
      ]
    }
    ```

    **Trend Directions**:
    - `UP`: Score ha mejorado > 2 puntos
    - `DOWN`: Score ha empeorado > 2 puntos
    - `STABLE`: Variación <= 2 puntos

    **Casos de Uso**:
    - Monitoreo contínuo de performance
    - Identificar proveedores en degradación
    - Justificar cambios de términos comerciales
    """
    try:
        company_id = UUID(current_user.get('company_id'))

        response = await service.get_supplier_trends(company_id, supplier_id, days_back)
        return response

    except Exception as e:
        logger.exception("gap4_supplier: error fetching trends")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 6 (BONUS): POST /api/gap4/alert-thresholds — Create alert threshold
# ============================================================================
@router.post(
    "/alert-thresholds",
    response_model=AlertThresholdResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create Alert Threshold",
    description="Create alert rule for supplier performance anomalies"
)
@limiter.limit("50/minute")
async def create_alert_threshold(
    http_request: Request,
    request: CreateAlertThresholdRequest,
    current_user: dict = Depends(get_current_user)
):
    """
    **Crear Alerta de Umbral**

    Define alertas automáticas cuando supplier cruza threshold crítico.

    **Tipos de Alerta**:
    - `QUALITY_DROP`: Calidad baja < threshold
    - `ON_TIME_MISS`: On-time % < threshold
    - `PRICE_INCREASE`: Costo > baseline * threshold
    - `COMPLIANCE_AUDIT`: Hallazgos abiertos > threshold
    - `OVERALL_SCORE`: Score ponderado < threshold

    **Severidades**:
    - `CRITICAL`: Requiere acción inmediata
    - `WARNING`: Monitorear y revisar
    - `INFO`: Solo notificación

    **Ejemplo Request**:
    ```json
    {
      "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
      "alert_type": "QUALITY_DROP",
      "threshold_value": 80.0,
      "severity_level": "WARNING",
      "escalation_emails": ["qa@paver.es", "procurement@paver.es"]
    }
    ```
    """
    try:
        user_id = UUID(current_user.get('staff_id'))
        company_id = UUID(current_user.get('company_id'))

        response = await service.create_alert_threshold(company_id, request, user_id)
        return response

    except Exception as e:
        logger.exception("gap4_supplier: error creating alert threshold")
        raise HTTPException(status_code=500, detail="Internal error")
