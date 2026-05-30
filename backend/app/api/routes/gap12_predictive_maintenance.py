"""
GAP 12 Routes - Predictive Maintenance: Equipment failure forecasting, MTBF tracking, maintenance scheduling
FastAPI endpoints for predictive maintenance analytics
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, status, Query, Request
from typing import Optional

from app.middleware.auth import verify_token, RLSContext
from app.schemas.gap12_schemas import (
    RecordEquipmentFailureRequest, EquipmentFailureResponse, EquipmentFailureListResponse,
    CalculateMTBFRequest, MTBFResponse, FailureForecastListResponse,
    ScheduleMaintenanceRequest, MaintenanceScheduleResponse, MaintenanceScheduleListResponse,
    EquipmentHealthListResponse
)
from app.services.gap12_service import Gap12Service
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/gap12", tags=["gap12_predictive_maintenance"])


# ============================================================================
# EQUIPMENT FAILURE ENDPOINTS
# ============================================================================
@router.post(
    "/failures/record",
    response_model=EquipmentFailureResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Record equipment failure",
    description="Record an equipment failure with root cause analysis"
)
@limiter.limit("100/minute")
async def record_equipment_failure(
    http_request: Request,
    request: RecordEquipmentFailureRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Record an equipment failure.

    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS SP: maintenance.sp_record_equipment_failure

    Tracks failure type, duration, cost, and severity for predictive analytics.
    """
    try:
        result = await Gap12Service.record_equipment_failure(
            company_id=rls_context.company_id,
            machine_id=request.machine_id,
            failure_date=request.failure_date,
            failure_type=request.failure_type.value,
            root_cause_description=request.root_cause_description,
            repair_start_datetime=request.repair_start_datetime,
            repair_end_datetime=request.repair_end_datetime,
            cost_of_repair=request.cost_of_repair,
            severity_level=request.severity_level
        )
        logger.info(f"Equipment failure recorded: {result['failure_id']}")
        return EquipmentFailureResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error recording failure: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# MTBF & FORECASTING ENDPOINTS
# ============================================================================
@router.post(
    "/mtbf/calculate",
    response_model=MTBFResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Calculate MTBF using Weibull",
    description="Calculate Mean Time Between Failures using Weibull distribution"
)
@limiter.limit("50/minute")
async def calculate_mtbf(
    http_request: Request,
    request: CalculateMTBFRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Calculate MTBF and Weibull parameters.

    **Auth Level**: Level 2+
    **Rate Limit**: 50 requests/minute

    Calls SSMS SP: maintenance.sp_calculate_weibull_mtbf

    Estimates failure distribution and next expected failure datetime.
    """
    try:
        result = await Gap12Service.calculate_mtbf(
            company_id=rls_context.company_id,
            machine_id=request.machine_id,
            failure_type=request.failure_type.value
        )
        logger.info(f"MTBF calculated: {result['mtbf_hours']} hours")
        return MTBFResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error calculating MTBF: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.get(
    "/forecasts",
    response_model=FailureForecastListResponse,
    status_code=status.HTTP_200_OK,
    summary="Get failure forecasts",
    description="Retrieve failure forecasts for all equipment"
)
@limiter.limit("200/minute")
async def get_failure_forecasts(
    request: Request,
    limit: int = Query(50, ge=1, le=500),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get failure forecasts.

    **Auth Level**: Level 1+
    **Rate Limit**: 200 requests/minute
    **Query Parameters**:
      - limit: Maximum forecasts to return

    Returns CRITICAL/HIGH/MEDIUM/LOW risk predictions with hours until failure.
    """
    try:
        result = await Gap12Service.get_failure_forecasts(
            company_id=rls_context.company_id,
            limit=limit
        )
        logger.info(f"Retrieved {len(result['forecasts'])} failure forecasts")
        return FailureForecastListResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving forecasts: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# MAINTENANCE SCHEDULING ENDPOINTS
# ============================================================================
@router.post(
    "/schedule",
    response_model=MaintenanceScheduleResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Schedule maintenance",
    description="Schedule preventive maintenance based on forecasts"
)
@limiter.limit("100/minute")
async def schedule_maintenance(
    http_request: Request,
    request: ScheduleMaintenanceRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Schedule preventive maintenance.

    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS SP: maintenance.sp_schedule_maintenance

    Assigns technician and tracks scheduled vs actual maintenance.
    """
    try:
        result = await Gap12Service.schedule_maintenance(
            company_id=rls_context.company_id,
            machine_id=request.machine_id,
            maintenance_type=request.maintenance_type.value,
            scheduled_date=request.scheduled_date,
            scheduled_duration_minutes=request.scheduled_duration_minutes,
            priority_level=request.priority_level,
            assigned_technician_id=request.assigned_technician_id
        )
        logger.info(f"Maintenance scheduled: {result['schedule_id']}")
        return MaintenanceScheduleResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error scheduling maintenance: {str(e)}")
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
    summary="Get equipment health scores",
    description="Retrieve health scores based on failure trends and maintenance costs"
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

    Returns health scores (0-100) based on failure frequency and downtime.
    """
    try:
        result = await Gap12Service.get_equipment_health_scores(
            company_id=rls_context.company_id,
            limit=limit
        )
        logger.info(f"Equipment health retrieved: {result['total_machines']} machines")
        return EquipmentHealthListResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving health scores: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )
