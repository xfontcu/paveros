"""
Pydantic schemas for GAP 9 - Material Batch Management (Coladas + Certificados 3.1)
"""

from pydantic import BaseModel, Field, model_validator, ConfigDict
from typing import Optional, List
from datetime import datetime, date
from enum import Enum


class CertTypeEnum(str, Enum):
    """Certificate types"""
    CERT_3_1 = "3.1"
    COC = "CoC"
    MILL = "Mill"


class CertificationStatusEnum(str, Enum):
    """Certification status aggregation"""
    NO_CERT = "NO_CERT"
    CERTIFIED = "CERTIFIED"
    CERT_PENDING = "CERT_PENDING"


class ValidationStatusEnum(str, Enum):
    """Individual certificate validation status"""
    PENDING = "PENDING"
    VERIFIED = "VERIFIED"
    REJECTED = "REJECTED"
    EXPIRED = "EXPIRED"


class ConsumptionStatusEnum(str, Enum):
    """Material allocation consumption status"""
    PENDING = "PENDING"
    IN_PRODUCTION = "IN_PRODUCTION"
    CONSUMED = "CONSUMED"
    SCRAP = "SCRAP"


# ============ REQUEST SCHEMAS ============

class CreateMaterialBatchRequest(BaseModel):
    """POST /api/gap9/batches request"""
    supplier_id: str = Field(..., description="UUID of supplier")
    material_type: str = Field(..., min_length=1, max_length=100)
    batch_date: date = Field(...)
    quantity_kg: float = Field(..., gt=0)
    lot_number: Optional[str] = Field(None, max_length=50)

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                "material_type": "Steel Grade A",
                "batch_date": "2026-05-09",
                "quantity_kg": 1000.50,
                "lot_number": "LOT-2026-05-001"
            }
        }
    )

class UploadCertificateRequest(BaseModel):
    """POST /api/gap9/certificates request"""
    batch_id: int = Field(...)
    certificate_number: str = Field(..., min_length=1, max_length=100)
    cert_date: date = Field(...)
    cert_expiry: date = Field(...)
    cert_type: CertTypeEnum = Field(...)
    # Note: certificate_file (PDF) is handled via multipart/form-data, not in this schema

    @model_validator(mode="after")
    def expiry_after_cert_date(self):
        if self.cert_date and self.cert_expiry and self.cert_expiry <= self.cert_date:
            raise ValueError('cert_expiry must be after cert_date')
        return self

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "batch_id": 1,
                "certificate_number": "MRN123456",
                "cert_date": "2026-05-09",
                "cert_expiry": "2027-05-09",
                "cert_type": "3.1"
            }
        }
    )

class AllocateMaterialRequest(BaseModel):
    """POST /api/gap9/allocations request"""
    batch_id: int = Field(...)
    article_code: str = Field(..., min_length=1, max_length=100)
    allocated_quantity_kg: float = Field(..., gt=0)
    production_line: Optional[str] = Field(None, max_length=100)

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "batch_id": 1,
                "article_code": "PART-2024-001",
                "allocated_quantity_kg": 250.00,
                "production_line": "LINE-A1"
            }
        }
    )
# ============ RESPONSE SCHEMAS ============

class CreateMaterialBatchResponse(BaseModel):
    """POST /api/gap9/batches response (200)"""
    batch_id: int
    batch_code: str
    traceability_code: str
    message: str = "Material batch created successfully"

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "batch_id": 1,
                "batch_code": "BTH_20260509_ABC12345",
                "traceability_code": "TRC_2026-05-09T14:15:30Z",
                "message": "Material batch created successfully"
            }
        }
    )

class UploadCertificateResponse(BaseModel):
    """POST /api/gap9/certificates response (200)"""
    cert_id: int
    batch_id: int
    certificate_number: str
    validation_status: ValidationStatusEnum
    message: str = "Certificate uploaded successfully. Pending verification."

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "cert_id": 1,
                "batch_id": 1,
                "certificate_number": "MRN123456",
                "validation_status": "PENDING",
                "message": "Certificate uploaded successfully. Pending verification."
            }
        }
    )

class AllocateMaterialResponse(BaseModel):
    """POST /api/gap9/allocations response (200)"""
    allocation_id: int
    batch_id: int
    article_code: str
    allocated_quantity_kg: float
    consumption_status: ConsumptionStatusEnum
    message: str = "Material allocated successfully"

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "allocation_id": 1,
                "batch_id": 1,
                "article_code": "PART-2024-001",
                "allocated_quantity_kg": 250.00,
                "consumption_status": "PENDING",
                "message": "Material allocated successfully"
            }
        }
    )

class MaterialBatchListItem(BaseModel):
    """Individual batch in GET /api/gap9/batches response"""
    batch_id: int
    batch_code: str
    supplier_id: str
    material_type: str
    batch_date: date
    quantity_kg: float
    lot_number: Optional[str]
    traceability_code: str
    creation_date: datetime


class PaginationMeta(BaseModel):
    """Pagination metadata"""
    total: int
    page: int
    limit: int
    pages: int


class GetBatchesListResponse(BaseModel):
    """GET /api/gap9/batches response (200)"""
    data: List[MaterialBatchListItem]
    pagination: PaginationMeta

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "data": [
                    {
                        "batch_id": 1,
                        "batch_code": "BTH_20260509_ABC12345",
                        "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                        "material_type": "Steel Grade A",
                        "batch_date": "2026-05-09",
                        "quantity_kg": 1000.50,
                        "lot_number": "LOT-2026-05-001",
                        "traceability_code": "TRC_2026-05-09T14:15:30Z",
                        "creation_date": "2026-05-09T14:15:30Z"
                    }
                ],
                "pagination": {
                    "total": 45,
                    "page": 1,
                    "limit": 20,
                    "pages": 3
                }
            }
        }
    )

class CertificateDetail(BaseModel):
    """Certificate in batch status response"""
    cert_id: int
    certificate_number: str
    cert_type: CertTypeEnum
    lab_name: Optional[str]
    cert_expiry: date
    validation_status: ValidationStatusEnum


class AllocationDetail(BaseModel):
    """Allocation in batch status response"""
    allocation_id: int
    article_code: str
    allocated_quantity_kg: float
    allocated_date: datetime
    consumption_status: ConsumptionStatusEnum
    production_line: Optional[str]


class GetBatchStatusResponse(BaseModel):
    """GET /api/gap9/batches/{id}/status response (200)"""
    batch_id: int
    batch_code: str
    material_type: str
    quantity_kg: float
    traceability_code: str
    certification_status: CertificationStatusEnum
    verified_certs: int
    earliest_expiry: Optional[date]
    certificates: List[CertificateDetail]
    allocations: List[AllocationDetail]

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "batch_id": 1,
                "batch_code": "BTH_20260509_ABC12345",
                "material_type": "Steel Grade A",
                "quantity_kg": 1000.50,
                "traceability_code": "TRC_2026-05-09T14:15:30Z",
                "certification_status": "CERTIFIED",
                "verified_certs": 2,
                "earliest_expiry": "2027-05-09",
                "certificates": [
                    {
                        "cert_id": 1,
                        "certificate_number": "MRN123456",
                        "cert_type": "3.1",
                        "lab_name": "TÜV SÜD",
                        "cert_expiry": "2027-05-09",
                        "validation_status": "VERIFIED"
                    }
                ],
                "allocations": [
                    {
                        "allocation_id": 1,
                        "article_code": "PART-2024-001",
                        "allocated_quantity_kg": 250.00,
                        "allocated_date": "2026-05-09T14:20:00Z",
                        "consumption_status": "PENDING",
                        "production_line": "LINE-A1"
                    }
                ]
            }
        }
    )

class ErrorResponse(BaseModel):
    """Error response (400, 500)"""
    error: str
    code: Optional[int] = None

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "error": "Supplier not found",
                "code": 50001
            }
        }
    )