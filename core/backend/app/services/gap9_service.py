"""
GAP 9 Service Layer - Material Batch Management
Wraps SSMS stored procedures with error handling and data transformation
"""

import logging
from typing import Optional, List, Dict, Any
from datetime import date, datetime
from fastapi import HTTPException, status

from app.database import db
from app.utils.sql_errors import is_missing_stored_proc, FEATURE_NOT_DEPLOYED_DETAIL

logger = logging.getLogger(__name__)


class Gap9Service:
    """Service class for GAP 9 material batch operations"""

    @staticmethod
    async def create_material_batch(
        supplier_id: str,
        material_type: str,
        batch_date: date,
        quantity_kg: float,
        lot_number: Optional[str],
        company_id: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Create a new material batch by calling SSMS stored procedure.
        Returns: {batch_id, batch_code, traceability_code}
        """
        try:
            with db.connection() as conn:
                cur = conn.cursor()
                try:
                    # Execute stored procedure
                    cur.execute("""
                        DECLARE @batch_code NVARCHAR(100);
                        DECLARE @traceability_code NVARCHAR(100);
                        DECLARE @batch_id INT;

                        EXEC compliance.sp_create_material_batch
                            @supplier_id = ?,
                            @material_type = ?,
                            @batch_date = ?,
                            @quantity_kg = ?,
                            @lot_number = ?,
                            @batch_code = @batch_code OUTPUT,
                            @traceability_code = @traceability_code OUTPUT,
                            @batch_id = @batch_id OUTPUT;

                        SELECT @batch_id AS batch_id, @batch_code AS batch_code, @traceability_code AS traceability_code;
                    """, (supplier_id, material_type, batch_date, quantity_kg, lot_number))

                    row = cur.fetchone()
                    if row:
                        return {
                            "batch_id": row[0],
                            "batch_code": row[1],
                            "traceability_code": row[2]
                        }
                    else:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail={"error": "Failed to create batch", "code": 50001}
                        )
                finally:
                    cur.close()
        except HTTPException:
            raise
        except Exception as e:
            logger.error(f"Error in create_material_batch: {str(e)}")
            if is_missing_stored_proc(e):
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail={"error": FEATURE_NOT_DEPLOYED_DETAIL}
                )
            if "Supplier" in str(e) or "supplier" in str(e):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail={"error": "Supplier not found", "code": 50001}
                )
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def upload_certificate(
        batch_id: int,
        certificate_number: str,
        cert_date: date,
        cert_expiry: date,
        cert_type: str,
        pdf_content: Optional[bytes] = None,
        company_id: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Upload and register a 3.1 certificate via SSMS stored procedure.
        Returns: {cert_id, batch_id, certificate_number, validation_status}
        """
        try:
            with db.connection() as conn:
                cur = conn.cursor()
                try:
                    # Execute stored procedure
                    cur.execute("""
                        DECLARE @cert_id INT;

                        EXEC compliance.sp_validate_certificate_3_1
                            @batch_id = ?,
                            @certificate_number = ?,
                            @cert_date = ?,
                            @cert_expiry = ?,
                            @cert_type = ?,
                            @chemical_analysis = NULL,
                            @mechanical_properties = NULL,
                            @validation_status = 'PENDING',
                            @cert_id = @cert_id OUTPUT;

                        SELECT @cert_id AS cert_id;
                    """, (batch_id, certificate_number, cert_date, cert_expiry, cert_type))

                    row = cur.fetchone()
                    if row and row[0]:
                        return {
                            "cert_id": row[0],
                            "batch_id": batch_id,
                            "certificate_number": certificate_number,
                            "validation_status": "PENDING"
                        }
                    else:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail={"error": "Batch not found", "code": 50002}
                        )
                finally:
                    cur.close()
        except HTTPException:
            raise
        except Exception as e:
            logger.error(f"Error in upload_certificate: {str(e)}")
            if is_missing_stored_proc(e):
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail={"error": FEATURE_NOT_DEPLOYED_DETAIL}
                )
            if "Batch" in str(e) or "batch" in str(e):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail={"error": "Batch not found", "code": 50002}
                )
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def allocate_material(
        batch_id: int,
        article_code: str,
        allocated_quantity_kg: float,
        production_line: Optional[str],
        company_id: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Allocate material from batch to production order via SSMS stored procedure.
        Returns: {allocation_id, batch_id, article_code, allocated_quantity_kg, consumption_status}
        """
        try:
            with db.connection() as conn:
                cur = conn.cursor()
                try:
                    # Execute stored procedure
                    cur.execute("""
                        DECLARE @allocation_id INT;

                        EXEC compliance.sp_allocate_material_to_order
                            @batch_id = ?,
                            @article_code = ?,
                            @allocated_quantity_kg = ?,
                            @production_line = ?,
                            @allocation_id = @allocation_id OUTPUT;

                        SELECT @allocation_id AS allocation_id;
                    """, (batch_id, article_code, allocated_quantity_kg, production_line))

                    row = cur.fetchone()
                    if row and row[0]:
                        return {
                            "allocation_id": row[0],
                            "batch_id": batch_id,
                            "article_code": article_code,
                            "allocated_quantity_kg": allocated_quantity_kg,
                            "consumption_status": "PENDING"
                        }
                    else:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail={"error": "Failed to allocate material", "code": 50003}
                        )
                finally:
                    cur.close()
        except HTTPException:
            raise
        except Exception as e:
            logger.error(f"Error in allocate_material: {str(e)}")
            if is_missing_stored_proc(e):
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail={"error": FEATURE_NOT_DEPLOYED_DETAIL}
                )
            if "Insufficient" in str(e) or "available" in str(e):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail={"error": "Insufficient material available", "code": 50004}
                )
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_batches_list(
        page: int = 1,
        limit: int = 20,
        supplier_id: Optional[str] = None,
        batch_status: Optional[str] = None,
        company_id: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Get paginated list of material batches.
        """
        try:
            offset = (page - 1) * limit

            with db.connection() as conn:
                cur = conn.cursor()
                try:
                    # Get total count
                    count_query = "SELECT COUNT(*) FROM compliance.material_batches WHERE 1=1"
                    params = []

                    if supplier_id:
                        count_query += " AND supplier_id = ?"
                        params.append(supplier_id)

                    cur.execute(count_query, params)
                    total = cur.fetchone()[0]

                    # Get paginated data — column is creation_date (not created_date)
                    query = """
                        SELECT
                            batch_id, batch_code, supplier_id, material_type,
                            batch_date, quantity_kg, lot_number, traceability_code,
                            creation_date
                        FROM compliance.material_batches
                        WHERE 1=1
                    """
                    params = []

                    if supplier_id:
                        query += " AND supplier_id = ?"
                        params.append(supplier_id)

                    query += " ORDER BY creation_date DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
                    params.extend([offset, limit])

                    cur.execute(query, params)
                    rows = cur.fetchall()

                    batches = []
                    for row in rows:
                        batches.append({
                            "batch_id": row[0],
                            "batch_code": row[1],
                            "supplier_id": row[2],
                            "material_type": row[3],
                            "batch_date": row[4],
                            "quantity_kg": row[5],
                            "lot_number": row[6],
                            "traceability_code": row[7],
                            "creation_date": row[8]
                        })

                    pages = (total + limit - 1) // limit

                    return {
                        "data": batches,
                        "pagination": {
                            "total": total,
                            "page": page,
                            "limit": limit,
                            "pages": pages
                        }
                    }
                finally:
                    cur.close()
        except HTTPException:
            raise
        except Exception as e:
            logger.error(f"Error in get_batches_list: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_batch_status(
        batch_id: int,
        company_id: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Get detailed batch status including certificates and allocations.
        v_batch_certificate_status may not exist in all environments — inline
        the aggregation from supplier_certs_3_1 directly to avoid a missing-view 500.
        """
        try:
            with db.connection() as conn:
                cur = conn.cursor()
                try:
                    # Get batch row (no dependency on missing view)
                    cur.execute("""
                        SELECT
                            batch_id, batch_code, material_type, quantity_kg,
                            traceability_code
                        FROM compliance.material_batches
                        WHERE batch_id = ?
                    """, (batch_id,))

                    batch_row = cur.fetchone()
                    if not batch_row:
                        raise HTTPException(
                            status_code=status.HTTP_404_NOT_FOUND,
                            detail={"error": "Batch not found", "code": 50002}
                        )

                    # Get certificates — column is creation_date (not created_date)
                    cur.execute("""
                        SELECT
                            cert_id, certificate_number, cert_type, lab_name,
                            cert_expiry, validation_status
                        FROM compliance.supplier_certs_3_1
                        WHERE batch_id = ?
                        ORDER BY creation_date DESC
                    """, (batch_id,))

                    cert_rows = cur.fetchall()
                    certificates = [
                        {
                            "cert_id": row[0],
                            "certificate_number": row[1],
                            "cert_type": row[2],
                            "lab_name": row[3],
                            "cert_expiry": row[4],
                            "validation_status": row[5]
                        }
                        for row in cert_rows
                    ]

                    # Inline certification status aggregation (replaces missing view)
                    verified_certs = sum(1 for c in certificates if c["validation_status"] == "VERIFIED")
                    if not certificates:
                        certification_status = "NO_CERT"
                    elif verified_certs == len(certificates):
                        certification_status = "FULLY_CERTIFIED"
                    elif verified_certs > 0:
                        certification_status = "PARTIALLY_CERTIFIED"
                    else:
                        certification_status = "PENDING"

                    expiry_dates = [c["cert_expiry"] for c in certificates if c["cert_expiry"] is not None]
                    earliest_expiry = min(expiry_dates) if expiry_dates else None

                    # Get allocations
                    cur.execute("""
                        SELECT
                            allocation_id, article_code, allocated_quantity_kg,
                            allocated_date, consumption_status, production_line
                        FROM production.material_allocation
                        WHERE batch_id = ?
                        ORDER BY allocated_date DESC
                    """, (batch_id,))

                    alloc_rows = cur.fetchall()
                    allocations = [
                        {
                            "allocation_id": row[0],
                            "article_code": row[1],
                            "allocated_quantity_kg": row[2],
                            "allocated_date": row[3],
                            "consumption_status": row[4],
                            "production_line": row[5]
                        }
                        for row in alloc_rows
                    ]

                    return {
                        "batch_id": batch_row[0],
                        "batch_code": batch_row[1],
                        "material_type": batch_row[2],
                        "quantity_kg": batch_row[3],
                        "traceability_code": batch_row[4],
                        "certification_status": certification_status,
                        "verified_certs": verified_certs,
                        "earliest_expiry": earliest_expiry,
                        "certificates": certificates,
                        "allocations": allocations
                    }
                finally:
                    cur.close()
        except HTTPException:
            raise
        except Exception as e:
            logger.error(f"Error in get_batch_status: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )
