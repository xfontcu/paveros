"""
GAP 9 - Material Batch Management API Endpoints
Control Documental de Coladas + Certificados 3.1
"""

import logging
from fastapi import APIRouter, Depends, File, Form, UploadFile, Query, HTTPException, status, Request
from fastapi.responses import JSONResponse
from typing import Optional

from app.middleware.auth import verify_token, RLSContext
from app.schemas.gap9_schemas import (
    CreateMaterialBatchRequest, CreateMaterialBatchResponse,
    UploadCertificateRequest, UploadCertificateResponse,
    AllocateMaterialRequest, AllocateMaterialResponse,
    GetBatchesListResponse, GetBatchStatusResponse,
    ErrorResponse
)
from app.services.gap9_service import Gap9Service
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/gap9", tags=["gap9_material_batches"])  # 2026-06-24 unificado a /api/v1 (mount con settings.API_PREFIX)


@router.post(
    "/batches",
    response_model=CreateMaterialBatchResponse,
    status_code=status.HTTP_200_OK,
    responses={400: {"model": ErrorResponse}, 500: {"model": ErrorResponse}}
)
@limiter.limit("100/minute")
async def create_material_batch(
    http_request: Request,
    request: CreateMaterialBatchRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Create a new material batch (colada).

    **Endpoint**: POST /api/gap9/batches
    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS stored procedure: compliance.sp_create_material_batch

    Returns batch_id, batch_code (generated), and traceability_code (generated).
    """
    try:
        logger.info(f"Creating batch for supplier {request.supplier_id}")

        result = await Gap9Service.create_material_batch(
            supplier_id=request.supplier_id,
            material_type=request.material_type,
            batch_date=request.batch_date,
            quantity_kg=request.quantity_kg,
            lot_number=request.lot_number,
            company_id=rls_context.company_id
        )

        logger.info(f"Batch created: {result['batch_code']}")

        return CreateMaterialBatchResponse(
            batch_id=result["batch_id"],
            batch_code=result["batch_code"],
            traceability_code=result["traceability_code"]
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Unexpected error in create_material_batch: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.post(
    "/certificates",
    response_model=UploadCertificateResponse,
    status_code=status.HTTP_200_OK,
    responses={400: {"model": ErrorResponse}, 500: {"model": ErrorResponse}}
)
@limiter.limit("100/minute")
async def upload_certificate(
    request: Request,
    batch_id: int = Form(...),
    certificate_number: str = Form(...),
    cert_date: str = Form(...),  # YYYY-MM-DD format
    cert_expiry: str = Form(...),  # YYYY-MM-DD format
    cert_type: str = Form(...),
    certificate_file: Optional[UploadFile] = File(None),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Upload and register a 3.1 certificate for a material batch.

    **Endpoint**: POST /api/gap9/certificates
    **Auth Level**: Level 2+
    **Content-Type**: multipart/form-data
    **Rate Limit**: 100 requests/minute

    Calls SSMS stored procedure: compliance.sp_validate_certificate_3_1

    Certificate PDF file is stored as VARBINARY in the database.
    Validation status defaults to PENDING (requires expert review).
    """
    try:
        logger.info(f"Uploading certificate {certificate_number} for batch {batch_id}")

        # Parse date strings
        from datetime import datetime
        cert_date_obj = datetime.strptime(cert_date, "%Y-%m-%d").date()
        cert_expiry_obj = datetime.strptime(cert_expiry, "%Y-%m-%d").date()

        # Read PDF content if provided
        pdf_content = None
        if certificate_file and certificate_file.content_type == "application/pdf":
            pdf_content = await certificate_file.read()
            logger.debug(f"PDF file read: {len(pdf_content)} bytes")

        result = await Gap9Service.upload_certificate(
            batch_id=batch_id,
            certificate_number=certificate_number,
            cert_date=cert_date_obj,
            cert_expiry=cert_expiry_obj,
            cert_type=cert_type,
            pdf_content=pdf_content,
            company_id=rls_context.company_id
        )

        logger.info(f"Certificate registered: cert_id={result['cert_id']}")

        return UploadCertificateResponse(
            cert_id=result["cert_id"],
            batch_id=result["batch_id"],
            certificate_number=result["certificate_number"],
            validation_status=result["validation_status"]
        )

    except ValueError as e:
        logger.error(f"Date parsing error: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={"error": "Invalid date format. Use YYYY-MM-DD."}
        )
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Unexpected error in upload_certificate: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.post(
    "/allocations",
    response_model=AllocateMaterialResponse,
    status_code=status.HTTP_200_OK,
    responses={400: {"model": ErrorResponse}, 500: {"model": ErrorResponse}}
)
@limiter.limit("100/minute")
async def allocate_material(
    http_request: Request,
    request: AllocateMaterialRequest,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Allocate material from a batch to a production order.

    **Endpoint**: POST /api/gap9/allocations
    **Auth Level**: Level 2+
    **Rate Limit**: 100 requests/minute

    Calls SSMS stored procedure: compliance.sp_allocate_material_to_order

    Validates that sufficient material is available in the batch.
    Prevents over-allocation. Returns allocation_id and consumption_status (PENDING).
    """
    try:
        logger.info(f"Allocating {request.allocated_quantity_kg} kg from batch {request.batch_id}")

        result = await Gap9Service.allocate_material(
            batch_id=request.batch_id,
            article_code=request.article_code,
            allocated_quantity_kg=request.allocated_quantity_kg,
            production_line=request.production_line,
            company_id=rls_context.company_id
        )

        logger.info(f"Material allocated: allocation_id={result['allocation_id']}")

        return AllocateMaterialResponse(
            allocation_id=result["allocation_id"],
            batch_id=result["batch_id"],
            article_code=result["article_code"],
            allocated_quantity_kg=result["allocated_quantity_kg"],
            consumption_status=result["consumption_status"]
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Unexpected error in allocate_material: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.get(
    "/batches",
    response_model=GetBatchesListResponse,
    status_code=status.HTTP_200_OK,
    responses={500: {"model": ErrorResponse}}
)
@limiter.limit("200/minute")
async def get_batches_list(
    request: Request,
    page: int = Query(1, ge=1),
    limit: int = Query(20, ge=1, le=100),
    supplier_id: Optional[str] = Query(None),
    batch_status: Optional[str] = Query(None),
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get paginated list of material batches.

    **Endpoint**: GET /api/gap9/batches
    **Auth Level**: Level 2+
    **Rate Limit**: 200 requests/minute
    **Query Parameters**:
      - page: Page number (default 1)
      - limit: Results per page (default 20, max 100)
      - supplier_id: Filter by supplier UUID (optional)
      - batch_status: Filter by status (optional)

    Returns list of batches with pagination metadata.
    """
    try:
        logger.info(f"Listing batches - page {page}, limit {limit}")

        result = await Gap9Service.get_batches_list(
            page=page,
            limit=limit,
            supplier_id=supplier_id,
            batch_status=batch_status,
            company_id=rls_context.company_id
        )

        return GetBatchesListResponse(
            data=result["data"],
            pagination=result["pagination"]
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Unexpected error in get_batches_list: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )


@router.get(
    "/batches/{batch_id}/status",
    response_model=GetBatchStatusResponse,
    status_code=status.HTTP_200_OK,
    responses={404: {"model": ErrorResponse}, 500: {"model": ErrorResponse}}
)
@limiter.limit("200/minute")
async def get_batch_status(
    request: Request,
    batch_id: int,
    rls_context: RLSContext = Depends(verify_token)
):
    """
    Get detailed batch status including all certificates and allocations.

    **Endpoint**: GET /api/gap9/batches/{id}/status
    **Auth Level**: Level 2+
    **Rate Limit**: 200 requests/minute
    **Path Parameters**:
      - batch_id: Batch ID (integer)

    Returns batch information, certification status aggregation, list of certificates,
    and list of allocations. Uses database view v_batch_certificate_status for
    certification status calculation.
    """
    try:
        logger.info(f"Getting batch status for batch_id {batch_id}")

        result = await Gap9Service.get_batch_status(
            batch_id=batch_id,
            company_id=rls_context.company_id
        )

        return GetBatchStatusResponse(
            batch_id=result["batch_id"],
            batch_code=result["batch_code"],
            material_type=result["material_type"],
            quantity_kg=result["quantity_kg"],
            traceability_code=result["traceability_code"],
            certification_status=result["certification_status"],
            verified_certs=result["verified_certs"],
            earliest_expiry=result["earliest_expiry"],
            certificates=result["certificates"],
            allocations=result["allocations"]
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Unexpected error in get_batch_status: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail={"error": "Internal error"}
        )
