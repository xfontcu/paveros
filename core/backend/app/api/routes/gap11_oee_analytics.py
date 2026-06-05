"""
GAP 11 - OEE Analytics: Overall Equipment Effectiveness API
Real-time OEE calculation, downtime tracking, quality & performance issues
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, status, Query, Request
from typing import Optional

from app.middleware.auth import verify_token, RLSContext
from app.schemas.gap11_schemas import (
    CalculateOEERequest, OEEMetricsResponse, OEESummaryResponse, OEETrendResponse,
    RecordDowntimeEventRequest, DowntimeEventResponse, DowntimeListResponse, DowntimeAnalysisResponse,
    RecordPerformanceIssueRequest, PerformanceIssueResponse,
    RecordQualityIssueRequest, QualityIssueResponse, QualityIssueListResponse,
    EquipmentHealthResponse, EquipmentHealthListResponse
)
from app.services.gap11_service import Gap11Service
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/gap11", tags=["gap11_oee_analytics"])


# ============================================================================
# OEE METRICS ENDPOINTS
# ============================================================================
@router.post(
    "/oee/calculate",
    response_model=OEEMetricsResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Calculate OEE metrics",
    description="Calculate and record OEE for a machine/period"
)
@limiter.limit("100/minute")
async def calculate_oee(
    http_request: Request,
    request: CalculateOEERequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Calculate OEE metrics (Availability × Performance × Quality).

    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS SP: oee.sp_calculate_oee
    """
    try:
        result = await Gap11Service.calculate_oee(
            company_id=rls_context.company_id,
            machine_id=request.machine_id,
            metric_date=request.metric_date,
            period_type=request.period_type.value,
            metric_hour=request.metric_hour,
            planned_operating_minutes=request.planned_operating_minutes,
            actual_operating_minutes=request.actual_operating_minutes,
            planned_output_units=request.planned_output_units,
            actual_output_units=request.actual_output_units,
            good_output_units=request.good_output_units
        )
        logger.info(f"OEE calculated: {result['oee_percent']}%")
        return OEEMetricsResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error calculating OEE: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.get(
    "/oee/summary/{machine_id}",
    response_model=OEETrendResponse,
    status_code=status.HTTP_200_OK,
    summary="Get OEE trend",
    description="Get OEE trend for a machine over specified days"
)
@limiter.limit("200/minute")
async def get_oee_summary(
    request: Request,
    machine_id: str,
    days: int = Query(7, ge=1, le=90),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get OEE summary and trend for a machine.

    **Auth Level**: Level 1+
    **Rate Limit**: 200 requests/minute
    **Path Parameters**:
      - machine_id: Machine identifier
    **Query Parameters**:
      - days: Number of days to analyze (1-90, default 7)

    Returns daily OEE metrics, trend direction, and below-target analysis.
    """
    try:
        result = await Gap11Service.get_oee_summary(
            company_id=rls_context.company_id,
            machine_id=machine_id,
            days=days
        )
        logger.info(f"OEE summary retrieved for {machine_id}")
        return OEETrendResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving OEE summary: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# DOWNTIME ENDPOINTS
# ============================================================================
@router.post(
    "/downtime/events",
    response_model=DowntimeEventResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Record downtime event",
    description="Record a downtime event with root cause analysis"
)
@limiter.limit("100/minute")
async def record_downtime_event(
    http_request: Request,
    request: RecordDowntimeEventRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Record a downtime event.

    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS SP: oee.sp_record_downtime_event

    Tracks downtime by category (MECHANICAL, ELECTRICAL, SOFTWARE, HUMAN, MATERIAL, OTHER)
    with severity levels and estimated production loss.
    """
    try:
        result = await Gap11Service.record_downtime_event(
            company_id=rls_context.company_id,
            machine_id=request.machine_id,
            event_start=request.event_start,
            event_end=request.event_end,
            downtime_category=request.downtime_category.value,
            downtime_reason=request.downtime_reason,
            root_cause_description=request.root_cause_description,
            severity_level=request.severity_level,
            is_scheduled=request.is_scheduled,
            estimated_loss_units=request.estimated_loss_units
        )
        logger.info(f"Downtime event recorded: {result['event_id']}")
        return DowntimeEventResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error recording downtime: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.get(
    "/downtime/events",
    response_model=DowntimeListResponse,
    status_code=status.HTTP_200_OK,
    summary="List downtime events",
    description="Retrieve downtime events with pagination"
)
@limiter.limit("200/minute")
async def get_downtime_events(
    request: Request,
    machine_id: Optional[str] = Query(None),
    limit: int = Query(50, ge=1, le=500),
    offset: int = Query(0, ge=0),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get downtime events.

    **Auth Level**: Level 1+
    **Rate Limit**: 200 requests/minute
    **Query Parameters**:
      - machine_id: Filter by machine (optional)
      - limit: Number of events (default 50)
      - offset: Pagination offset

    Returns active downtime events with resolution status.
    """
    try:
        result = await Gap11Service.get_downtime_events(
            company_id=rls_context.company_id,
            machine_id=machine_id,
            limit=limit,
            offset=offset
        )
        logger.info(f"Retrieved {len(result['events'])} downtime events")
        return DowntimeListResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving downtime events: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# QUALITY ISSUES ENDPOINTS
# ============================================================================
@router.post(
    "/quality/issues",
    response_model=QualityIssueResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Record quality issue",
    description="Record a defect or quality issue"
)
@limiter.limit("100/minute")
async def record_quality_issue(
    http_request: Request,
    request: RecordQualityIssueRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Record a quality issue.

    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Tracks defect types (DIMENSIONAL, SURFACE, COLOR, ASSEMBLY, etc.)
    with impact on units reworked/scrapped and customer exposure.
    """
    try:
        result = await Gap11Service.record_quality_issue(
            company_id=rls_context.company_id,
            machine_id=request.machine_id,
            product_id=request.product_id,
            issue_date=request.issue_date,
            defect_type=request.defect_type,
            units_affected=request.units_affected,
            units_reworked=request.units_reworked,
            units_scrapped=request.units_scrapped,
            severity_level=request.severity_level,
            customer_impact=request.customer_impact,
            root_cause=request.root_cause,
            corrective_action=request.corrective_action
        )
        logger.info(f"Quality issue recorded: {result['quality_issue_id']}")
        return QualityIssueResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error recording quality issue: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# EQUIPMENT HEALTH ENDPOINT
# ============================================================================
@router.get(
    "/equipment/health",
    response_model=EquipmentHealthListResponse,
    status_code=status.HTTP_200_OK,
    summary="Get equipment health",
    description="Retrieve health scores for all equipment"
)
@limiter.limit("100/minute")
async def get_equipment_health(
    request: Request,
    limit: int = Query(50, ge=1, le=500),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get equipment health scores.

    **Auth Level**: Level 1+
    **Rate Limit**: 100 requests/minute
    **Query Parameters**:
      - limit: Maximum machines to return

    Returns health status (HEALTHY, WARNING, CRITICAL) based on OEE trends and active issues.
    """
    try:
        result = await Gap11Service.get_equipment_health(
            company_id=rls_context.company_id,
            limit=limit
        )
        logger.info(f"Equipment health retrieved: {result['total_machines']} machines")
        return EquipmentHealthListResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving equipment health: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )
