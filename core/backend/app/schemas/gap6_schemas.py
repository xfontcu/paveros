"""
GAP 6: Clustering Geométrico 3D - Pydantic Schemas
Parametric 3D geometric search for die component reuse
"""

from pydantic import BaseModel, Field, field_validator, ConfigDict
from typing import Optional, List
from decimal import Decimal
from uuid import UUID
from datetime import datetime


# ============================================
# REQUEST MODELS
# ============================================

class CreateClusterRequest(BaseModel):
    cluster_name: str = Field(..., min_length=3, max_length=100)
    cluster_description: Optional[str] = Field(None, max_length=500)
    centroid_bbox_length_mm: Decimal = Field(..., gt=0, decimal_places=3)
    centroid_bbox_width_mm: Decimal = Field(..., gt=0, decimal_places=3)
    centroid_bbox_height_mm: Decimal = Field(..., gt=0, decimal_places=3)
    centroid_volume_mm3: Decimal = Field(..., gt=0, decimal_places=2)

    @field_validator('cluster_name')
    @classmethod
    def validate_name(cls, v):
        if not v.replace(' ', '').replace('-', '').replace('_', '').isalnum():
            raise ValueError('cluster_name debe contener solo alfanuméricos, espacios, guiones')
        return v


class AssignPartToClusterRequest(BaseModel):
    part_3d_parameters_id: UUID
    cluster_id: UUID
    similarity_score: Decimal = Field(..., ge=0, le=1, decimal_places=3)

    @field_validator('similarity_score')
    @classmethod
    def validate_score(cls, v):
        if v < 0 or v > 1:
            raise ValueError('similarity_score debe estar entre 0.0 y 1.0')
        return v


class FindSimilarPartsRequest(BaseModel):
    part_3d_parameters_id: UUID
    tolerance_percent: Decimal = Field(default=5.00, ge=0.1, le=100, decimal_places=2)
    limit: int = Field(default=20, ge=1, le=100)


class RegisterPart3DParametersRequest(BaseModel):
    die_id: Optional[UUID] = None
    die_component_id: Optional[UUID] = None
    bbox_length_mm: Decimal = Field(..., gt=0, decimal_places=3)
    bbox_width_mm: Decimal = Field(..., gt=0, decimal_places=3)
    bbox_height_mm: Decimal = Field(..., gt=0, decimal_places=3)
    volume_mm3: Decimal = Field(..., gt=0, decimal_places=2)
    surface_area_mm2: Decimal = Field(..., gt=0, decimal_places=2)
    num_holes: int = Field(default=0, ge=0)
    num_slots: int = Field(default=0, ge=0)
    num_bends: int = Field(default=0, ge=0)
    num_embosses: int = Field(default=0, ge=0)
    min_radius_mm: Optional[Decimal] = Field(None, decimal_places=3)
    max_thickness_mm: Optional[Decimal] = Field(None, decimal_places=3)
    min_thickness_mm: Optional[Decimal] = Field(None, decimal_places=3)


# ============================================
# RESPONSE MODELS
# ============================================

class ClusterResponse(BaseModel):
    id: UUID
    cluster_name: str
    cluster_description: Optional[str]
    centroid_bbox_length_mm: Decimal
    centroid_bbox_width_mm: Decimal
    centroid_bbox_height_mm: Decimal
    centroid_volume_mm3: Decimal
    member_count: int
    avg_similarity_score: Optional[Decimal]
    created_at: datetime
    last_recalc_at: Optional[datetime]

    model_config = ConfigDict(from_attributes=True)


class ClusterStatsResponse(BaseModel):
    id: UUID
    cluster_name: str
    member_count: int
    avg_similarity: Optional[Decimal]
    min_similarity: Optional[Decimal]
    max_similarity: Optional[Decimal]
    centroid_bbox_length_mm: Decimal
    centroid_bbox_width_mm: Decimal
    centroid_bbox_height_mm: Decimal
    centroid_volume_mm3: Decimal
    last_recalc_at: Optional[datetime]

    model_config = ConfigDict(from_attributes=True)


class Part3DParametersResponse(BaseModel):
    id: UUID
    die_id: Optional[UUID]
    die_component_id: Optional[UUID]
    bbox_length_mm: Decimal
    bbox_width_mm: Decimal
    bbox_height_mm: Decimal
    volume_mm3: Decimal
    surface_area_mm2: Decimal
    num_holes: int
    num_slots: int
    num_bends: int
    num_embosses: int
    parameters_normalized_at: datetime

    model_config = ConfigDict(from_attributes=True)


class SimilarPartResponse(BaseModel):
    id: UUID
    die_id: Optional[UUID]
    bbox_length_mm: Decimal
    bbox_width_mm: Decimal
    bbox_height_mm: Decimal
    volume_mm3: Decimal
    similarity_score: Decimal
    cluster_name: str

    model_config = ConfigDict(from_attributes=True)


class FindSimilarPartsResponse(BaseModel):
    query_part_id: UUID
    tolerance_percent: Decimal
    result_count: int
    similar_parts: List[SimilarPartResponse]


class CreateClusterResponse(BaseModel):
    cluster_id: UUID
    cluster_name: str
    message: str = "Cluster created successfully"

    model_config = ConfigDict(from_attributes=True)


class AssignPartResponse(BaseModel):
    assignment_id: UUID
    part_3d_parameters_id: UUID
    cluster_id: UUID
    similarity_score: Decimal
    assigned_at: datetime
    message: str = "Part assigned to cluster successfully"

    model_config = ConfigDict(from_attributes=True)


class RegisterPart3DResponse(BaseModel):
    part_3d_id: UUID
    bbox_length_mm: Decimal
    bbox_width_mm: Decimal
    bbox_height_mm: Decimal
    normalized_at: datetime
    message: str = "3D parameters registered successfully"

    model_config = ConfigDict(from_attributes=True)


class ErrorResponse(BaseModel):
    error_code: int
    error_message: str
    details: Optional[str] = None
