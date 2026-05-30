"""
GAP 10 - Digital Thread: Supply Chain & Production Traceability API
Thread links, shift handovers, machine capabilities, process parameters
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, status, Query, Request
from typing import Optional

from app.middleware.auth import verify_token, RLSContext
from app.schemas.gap10_schemas import (
    CreateThreadLinkRequest, ThreadLinkResponse, ThreadGraphResponse,
    CreateShiftHandoverRequest, ShiftHandoverResponse, ShiftHandoverListResponse,
    CreateMachineCapabilityRequest, MachineCapabilityResponse, MachineCapabilityListResponse,
    CreateProcessParameterRequest, ProcessParameterResponse, ProcessParameterListResponse,
    SystemCensusResponse
)
from app.services.gap10_service import Gap10Service
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/gap10", tags=["gap10_digital_thread"])


# ============================================================================
# THREAD LINKS ENDPOINTS
# ============================================================================
@router.post(
    "/thread-links",
    response_model=ThreadLinkResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create thread link",
    description="Create a new link between two entities in the digital thread"
)
@limiter.limit("100/minute")
async def create_thread_link(
    http_request: Request,
    request: CreateThreadLinkRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Create a thread link between entities (machine→product, supplier→material, etc.)

    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS SP: digital_thread.sp_create_thread_link
    """
    try:
        result = await Gap10Service.create_thread_link(
            company_id=rls_context.company_id,
            source_entity_type=request.source_entity_type.value,
            source_entity_id=request.source_entity_id,
            source_entity_name=request.source_entity_name,
            target_entity_type=request.target_entity_type.value,
            target_entity_id=request.target_entity_id,
            target_entity_name=request.target_entity_name,
            link_type=request.link_type.value,
            link_strength=request.link_strength,
            is_critical=request.is_critical
        )
        logger.info(f"Thread link created: {result['link_id']}")
        return ThreadLinkResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error creating thread link: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.get(
    "/thread-graph",
    response_model=ThreadGraphResponse,
    status_code=status.HTTP_200_OK,
    summary="Get thread graph",
    description="Retrieve the complete entity relationship graph"
)
@limiter.limit("200/minute")
async def get_thread_graph(
    request: Request,
    link_type: Optional[str] = Query(None),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get the digital thread graph showing all entity links.

    **Auth Level**: Level 1+
    **Rate Limit**: 200 requests/minute
    **Query Parameters**:
      - link_type: Filter by link type (PRODUCES, REQUIRES, FEEDS, etc.)

    Returns complete graph with link strengths and criticality.
    """
    try:
        result = await Gap10Service.get_thread_graph(
            company_id=rls_context.company_id,
            link_type=link_type
        )
        logger.info(f"Retrieved thread graph: {result['total_links']} links")
        return ThreadGraphResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving thread graph: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# SHIFT HANDOVER ENDPOINTS
# ============================================================================
@router.post(
    "/shift-handovers",
    response_model=ShiftHandoverResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Record shift handover",
    description="Document shift handover with production summary and issues"
)
@limiter.limit("100/minute")
async def record_shift_handover(
    http_request: Request,
    request: CreateShiftHandoverRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Record a shift handover document.

    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS SP: digital_thread.sp_record_shift_handover

    Captures: machines status, incidents, production summary, outstanding issues.
    """
    try:
        result = await Gap10Service.record_shift_handover(
            company_id=rls_context.company_id,
            handover_date=request.handover_date,
            from_shift=request.from_shift,
            to_shift=request.to_shift,
            area_name=request.area_name,
            machines_running=request.machines_running,
            machines_down=request.machines_down,
            open_incidents=request.open_incidents,
            production_summary=request.production_summary,
            issues_notes=request.issues_notes
        )
        logger.info(f"Shift handover recorded: {result['handover_id']}")
        return ShiftHandoverResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error recording handover: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.get(
    "/shift-handovers",
    response_model=ShiftHandoverListResponse,
    status_code=status.HTTP_200_OK,
    summary="List shift handovers",
    description="Retrieve recent shift handovers with acknowledgment status"
)
@limiter.limit("200/minute")
async def get_shift_handovers(
    request: Request,
    limit: int = Query(50, ge=1, le=500),
    offset: int = Query(0, ge=0),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get recent shift handovers.

    **Auth Level**: Level 1+
    **Rate Limit**: 200 requests/minute
    **Query Parameters**:
      - limit: Number of handovers to retrieve (default 50)
      - offset: Pagination offset (default 0)

    Returns unacknowledged handovers and recent 7 days of activity.
    """
    try:
        result = await Gap10Service.get_shift_handovers(
            company_id=rls_context.company_id,
            limit=limit,
            offset=offset
        )
        logger.info(f"Retrieved {len(result['handovers'])} shift handovers")
        return ShiftHandoverListResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving handovers: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# MACHINE CAPABILITIES ENDPOINTS
# ============================================================================
@router.get(
    "/machines/{machine_id}/capabilities",
    response_model=MachineCapabilityListResponse,
    status_code=status.HTTP_200_OK,
    summary="Get machine capabilities",
    description="Retrieve all capabilities (products) that a machine can produce"
)
@limiter.limit("200/minute")
async def get_machine_capabilities(
    request: Request,
    machine_id: str,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get capabilities for a specific machine.

    **Auth Level**: Level 1+
    **Rate Limit**: 200 requests/minute
    **Path Parameters**:
      - machine_id: Machine identifier

    Returns list of products machine can produce with OEE baselines and requirements.
    """
    try:
        result = await Gap10Service.get_machine_capabilities(
            machine_id=machine_id,
            company_id=rls_context.company_id
        )
        logger.info(f"Retrieved capabilities for machine {machine_id}")
        return MachineCapabilityListResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving capabilities: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# PROCESS PARAMETERS ENDPOINTS
# ============================================================================
@router.get(
    "/machines/{machine_id}/parameters",
    response_model=ProcessParameterListResponse,
    status_code=status.HTTP_200_OK,
    summary="Get process parameters",
    description="Retrieve process control parameters for a machine"
)
@limiter.limit("200/minute")
async def get_process_parameters(
    request: Request,
    machine_id: str,
    critical_only: bool = Query(False),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get process parameters for a specific machine.

    **Auth Level**: Level 1+
    **Rate Limit**: 200 requests/minute
    **Path Parameters**:
      - machine_id: Machine identifier
    **Query Parameters**:
      - critical_only: Show only critical-to-quality parameters

    Returns pressure, temperature, speed, force, and other controlled parameters
    with nominal values and tolerance bands.
    """
    try:
        result = await Gap10Service.get_process_parameters(
            machine_id=machine_id,
            critical_only=critical_only,
            company_id=rls_context.company_id
        )
        logger.info(f"Retrieved parameters for machine {machine_id}")
        return ProcessParameterListResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving parameters: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


# ============================================================================
# SYSTEM CENSUS ENDPOINT
# ============================================================================
@router.get(
    "/system-census",
    response_model=SystemCensusResponse,
    status_code=status.HTTP_200_OK,
    summary="Get system census",
    description="Retrieve database structure metrics and health indicators"
)
@limiter.limit("100/minute")
async def get_system_census(
    request: Request,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get system-wide census metrics.

    **Auth Level**: Level 1+
    **Rate Limit**: 100 requests/minute

    Returns database structure information (tables, schemas, indexes, triggers, views, SPs)
    and database size metrics.
    """
    try:
        result = await Gap10Service.get_system_census()
        logger.info("System census retrieved")
        return SystemCensusResponse(**result)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error retrieving census: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )
