"""
GAP 6: Clustering Geométrico 3D - FastAPI Endpoints
5 endpoints for 3D geometric clustering and similarity search
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, status
from typing import List
from uuid import UUID
from decimal import Decimal

from app.middleware.auth import verify_token, RLSContext
from app.services.gap6_service import Gap6Service
from app.schemas.gap6_schemas import (
    CreateClusterRequest,
    CreateClusterResponse,
    AssignPartToClusterRequest,
    AssignPartResponse,
    FindSimilarPartsRequest,
    FindSimilarPartsResponse,
    RegisterPart3DParametersRequest,
    RegisterPart3DResponse,
    ClusterStatsResponse,
    ErrorResponse,
)

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/gap6", tags=["GAP 6 - Geometric Clustering"])


@router.post(
    "/clusters",
    response_model=CreateClusterResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create new 3D cluster",
    responses={
        400: {"model": ErrorResponse, "description": "Invalid cluster parameters"},
        401: {"model": ErrorResponse, "description": "Unauthorized"},
        500: {"model": ErrorResponse, "description": "Database error"},
    },
)
async def create_cluster(
    request: CreateClusterRequest,
    token_data: dict = Depends(verify_token),
) -> CreateClusterResponse:
    """
    Create a new geometric cluster for 3D parts.

    **Body Parameters:**
    - `cluster_name`: Name of the cluster (3-100 chars, alphanumeric + spaces/hyphens)
    - `centroid_bbox_length_mm`: Cluster centroid length (mm)
    - `centroid_bbox_width_mm`: Cluster centroid width (mm)
    - `centroid_bbox_height_mm`: Cluster centroid height (mm)
    - `centroid_volume_mm3`: Cluster centroid volume (mm³)
    - `cluster_description`: Optional description

    **Returns:**
    - `cluster_id`: UUID of created cluster
    - `cluster_name`: Name
    - `message`: Success message

    **Error Codes:**
    - 400: Invalid parameters
    - 401: Unauthorized
    - 500: Database error
    """
    try:
        company_id = token_data.get("company_id", 1)
        service = Gap6Service(company_id=company_id)

        logger.debug(f"Creating cluster: {request.cluster_name}")

        result = await service.create_cluster(
            cluster_name=request.cluster_name,
            centroid_length_mm=request.centroid_bbox_length_mm,
            centroid_width_mm=request.centroid_bbox_width_mm,
            centroid_height_mm=request.centroid_bbox_height_mm,
            centroid_volume_mm3=request.centroid_volume_mm3,
            cluster_description=request.cluster_description,
        )

        return result

    except ValueError as e:
        logger.warning("gap6_clustering: create_cluster validation error: %s", e)
        raise HTTPException(status_code=400, detail="Invalid cluster parameters")
    except Exception as e:
        logger.exception("gap6_clustering: create_cluster unexpected error")
        raise HTTPException(status_code=500, detail="Failed to create cluster")


@router.post(
    "/assignments",
    response_model=AssignPartResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Assign part to cluster",
    responses={
        400: {"model": ErrorResponse, "description": "Invalid assignment parameters"},
        401: {"model": ErrorResponse, "description": "Unauthorized"},
        404: {"model": ErrorResponse, "description": "Part or cluster not found"},
        500: {"model": ErrorResponse, "description": "Database error"},
    },
)
async def assign_part_to_cluster(
    request: AssignPartToClusterRequest,
    token_data: dict = Depends(verify_token),
) -> AssignPartResponse:
    """
    Assign a 3D part to a geometric cluster.

    **Body Parameters:**
    - `part_3d_parameters_id`: UUID of 3D part parameters
    - `cluster_id`: UUID of target cluster
    - `similarity_score`: Euclidean distance score (0.0 = identical, 1.0 = different)

    **Returns:**
    - `assignment_id`: UUID of assignment record
    - `part_3d_parameters_id`: Part UUID
    - `cluster_id`: Cluster UUID
    - `similarity_score`: Score value
    - `assigned_at`: Assignment timestamp
    - `message`: Success message

    **Error Codes:**
    - 400: Invalid score (not 0-1 range)
    - 404: Part or cluster not found
    - 500: Database error
    """
    try:
        company_id = token_data.get("company_id", 1)
        service = Gap6Service(company_id=company_id)

        logger.debug(
            f"Assigning part {request.part_3d_parameters_id} to cluster {request.cluster_id}"
        )

        result = await service.assign_part_to_cluster(
            part_3d_parameters_id=request.part_3d_parameters_id,
            cluster_id=request.cluster_id,
            similarity_score=request.similarity_score,
        )

        return result

    except ValueError as e:
        logger.warning("gap6_clustering: assign_part not found: %s", e)
        raise HTTPException(status_code=404, detail="Part or cluster not found")
    except Exception as e:
        logger.exception("gap6_clustering: assign_part unexpected error")
        raise HTTPException(status_code=500, detail="Failed to assign part to cluster")


@router.post(
    "/search-similar",
    response_model=FindSimilarPartsResponse,
    status_code=status.HTTP_200_OK,
    summary="Find similar parts",
    responses={
        400: {"model": ErrorResponse, "description": "Invalid search parameters"},
        401: {"model": ErrorResponse, "description": "Unauthorized"},
        404: {"model": ErrorResponse, "description": "Part not found"},
        500: {"model": ErrorResponse, "description": "Database error"},
    },
)
async def find_similar_parts(
    request: FindSimilarPartsRequest,
    token_data: dict = Depends(verify_token),
) -> FindSimilarPartsResponse:
    """
    Find similar 3D parts within tolerance using parametric bounding box search.

    **Body Parameters:**
    - `part_3d_parameters_id`: UUID of query part
    - `tolerance_percent`: Tolerance percentage for dimension matching (0.1-100%, default 5%)
    - `limit`: Maximum results to return (1-100, default 20)

    **Returns:**
    - `query_part_id`: UUID of query part
    - `tolerance_percent`: Tolerance used in search
    - `result_count`: Number of similar parts found
    - `similar_parts`: List of similar parts with dimensions and similarity scores

    **Algorithm:**
    Euclidean distance-based similarity using normalized bounding box dimensions:
    - similarity = sqrt((Δlength/length)² + (Δwidth/width)² + (Δheight/height)²)
    - Results ordered by similarity_score ASC (0.0 = identical)

    **Error Codes:**
    - 404: Part not found
    - 500: Database error
    """
    try:
        company_id = token_data.get("company_id", 1)
        service = Gap6Service(company_id=company_id)

        logger.debug(
            f"Finding similar parts for {request.part_3d_parameters_id} "
            f"with tolerance {request.tolerance_percent}%"
        )

        result = await service.find_similar_parts(
            part_3d_parameters_id=request.part_3d_parameters_id,
            tolerance_percent=request.tolerance_percent,
            limit=request.limit,
        )

        return result

    except ValueError as e:
        logger.warning("gap6_clustering: find_similar part not found: %s", e)
        raise HTTPException(status_code=404, detail="Part not found")
    except Exception as e:
        logger.exception("gap6_clustering: find_similar unexpected error")
        raise HTTPException(status_code=500, detail="Failed to search similar parts")


@router.post(
    "/parts",
    response_model=RegisterPart3DResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Register 3D part parameters",
    responses={
        400: {"model": ErrorResponse, "description": "Invalid part parameters"},
        401: {"model": ErrorResponse, "description": "Unauthorized"},
        500: {"model": ErrorResponse, "description": "Database error"},
    },
)
async def register_3d_parameters(
    request: RegisterPart3DParametersRequest,
    token_data: dict = Depends(verify_token),
) -> RegisterPart3DResponse:
    """
    Register new 3D geometric parameters for a die component.

    **Body Parameters:**
    - `bbox_length_mm`: Bounding box length (mm)
    - `bbox_width_mm`: Bounding box width (mm)
    - `bbox_height_mm`: Bounding box height (mm)
    - `volume_mm3`: Volume (mm³)
    - `surface_area_mm2`: Surface area (mm²)
    - `die_id`: Optional reference to die
    - `die_component_id`: Optional reference to component
    - `num_holes`: Number of holes (default 0)
    - `num_slots`: Number of slots (default 0)
    - `num_bends`: Number of bends (default 0)
    - `num_embosses`: Number of embosses (default 0)
    - `min_radius_mm`: Minimum radius (optional)
    - `max_thickness_mm`: Maximum thickness (optional)
    - `min_thickness_mm`: Minimum thickness (optional)

    **Returns:**
    - `part_3d_id`: UUID of registered part
    - `bbox_length_mm`: Length
    - `bbox_width_mm`: Width
    - `bbox_height_mm`: Height
    - `normalized_at`: Registration timestamp
    - `message`: Success message

    **Error Codes:**
    - 400: Invalid parameters (dimensions must be > 0)
    - 401: Unauthorized
    - 500: Database error
    """
    try:
        company_id = token_data.get("company_id", 1)
        service = Gap6Service(company_id=company_id)

        logger.debug(
            f"Registering 3D parameters: {request.bbox_length_mm}x"
            f"{request.bbox_width_mm}x{request.bbox_height_mm}mm"
        )

        result = await service.register_3d_parameters(
            bbox_length_mm=request.bbox_length_mm,
            bbox_width_mm=request.bbox_width_mm,
            bbox_height_mm=request.bbox_height_mm,
            volume_mm3=request.volume_mm3,
            surface_area_mm2=request.surface_area_mm2,
            die_id=request.die_id,
            die_component_id=request.die_component_id,
            num_holes=request.num_holes,
            num_slots=request.num_slots,
            num_bends=request.num_bends,
            num_embosses=request.num_embosses,
            min_radius_mm=request.min_radius_mm,
            max_thickness_mm=request.max_thickness_mm,
            min_thickness_mm=request.min_thickness_mm,
        )

        return result

    except ValueError as e:
        logger.warning("gap6_clustering: register_3d validation error: %s", e)
        raise HTTPException(status_code=400, detail="Invalid 3D part parameters")
    except Exception as e:
        logger.exception("gap6_clustering: register_3d unexpected error")
        raise HTTPException(status_code=500, detail="Failed to register 3D parameters")


@router.get(
    "/clusters/{cluster_id}/stats",
    response_model=ClusterStatsResponse,
    status_code=status.HTTP_200_OK,
    summary="Get cluster statistics",
    responses={
        401: {"model": ErrorResponse, "description": "Unauthorized"},
        404: {"model": ErrorResponse, "description": "Cluster not found"},
        500: {"model": ErrorResponse, "description": "Database error"},
    },
)
async def get_cluster_stats(
    cluster_id: UUID,
    token_data: dict = Depends(verify_token),
) -> ClusterStatsResponse:
    """
    Get statistics for a geometric cluster.

    **URL Parameters:**
    - `cluster_id`: UUID of cluster

    **Returns:**
    - `id`: Cluster UUID
    - `cluster_name`: Name
    - `member_count`: Number of parts in cluster
    - `avg_similarity`: Average similarity score
    - `min_similarity`: Minimum similarity score
    - `max_similarity`: Maximum similarity score
    - `centroid_*`: Centroid dimensions
    - `last_recalc_at`: Last recalculation timestamp

    **Error Codes:**
    - 404: Cluster not found
    - 500: Database error
    """
    try:
        company_id = token_data.get("company_id", 1)
        service = Gap6Service(company_id=company_id)

        logger.debug(f"Getting stats for cluster {cluster_id}")

        result = await service.get_cluster_stats(cluster_id=cluster_id)

        return result

    except ValueError as e:
        logger.warning("gap6_clustering: get_cluster_stats not found: %s", e)
        raise HTTPException(status_code=404, detail="Cluster not found")
    except Exception as e:
        logger.exception("gap6_clustering: get_cluster_stats unexpected error")
        raise HTTPException(status_code=500, detail="Failed to get cluster statistics")
