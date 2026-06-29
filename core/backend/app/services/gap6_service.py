"""
GAP 6: Clustering Geométrico 3D - Service Layer
Wraps SSMS stored procedures for geometric clustering operations
"""

import logging
from typing import List, Optional, Dict, Any
from uuid import UUID
from decimal import Decimal
import pyodbc
from datetime import datetime

from app.config import settings
from app.database import set_admin_session_context
from app.schemas.gap6_schemas import (
    CreateClusterResponse,
    AssignPartResponse,
    RegisterPart3DResponse,
    FindSimilarPartsResponse,
    SimilarPartResponse,
    ClusterResponse,
    ClusterStatsResponse,
    Part3DParametersResponse,
)

logger = logging.getLogger(__name__)


class Gap6Service:
    """Service layer for GAP 6 clustering operations"""

    def __init__(self, company_id: int = 1):
        self.company_id = company_id

    def _get_connection(self):
        """Get SSMS connection con SESSION_CONTEXT admin (post-V703 RLS strict fail-closed)."""
        conn = pyodbc.connect(settings.get_connection_string(), autocommit=False)
        set_admin_session_context(conn)
        return conn

    async def create_cluster(
        self,
        cluster_name: str,
        centroid_length_mm: Decimal,
        centroid_width_mm: Decimal,
        centroid_height_mm: Decimal,
        centroid_volume_mm3: Decimal,
        cluster_description: Optional[str] = None,
    ) -> CreateClusterResponse:
        """
        Create new geometric cluster via sp_create_cluster

        Calls: engineering.sp_create_cluster
        Returns: cluster_id (UUID), cluster_name, created_at
        """
        try:
            conn = self._get_connection()
            cursor = conn.cursor()

            # Prepare procedure call with OUTPUT parameter
            cursor.execute(
                """
                DECLARE @cluster_id UNIQUEIDENTIFIER;
                EXEC engineering.sp_create_cluster
                    @cluster_name = ?,
                    @cluster_description = ?,
                    @centroid_length_mm = ?,
                    @centroid_width_mm = ?,
                    @centroid_height_mm = ?,
                    @centroid_volume_mm3 = ?,
                    @cluster_id = @cluster_id OUTPUT;
                SELECT CAST(@cluster_id AS VARCHAR(36)) AS cluster_id;
                """,
                (
                    cluster_name,
                    cluster_description,
                    float(centroid_length_mm),
                    float(centroid_width_mm),
                    float(centroid_height_mm),
                    float(centroid_volume_mm3),
                ),
            )

            row = cursor.fetchone()
            cluster_id = UUID(row[0]) if row else None

            cursor.close()
            conn.close()

            if not cluster_id:
                raise ValueError("Failed to create cluster: no ID returned")

            logger.info(f"Cluster created: {cluster_name} (ID: {cluster_id})")

            return CreateClusterResponse(
                cluster_id=cluster_id,
                cluster_name=cluster_name,
                message="Cluster created successfully",
            )

        except Exception as e:
            logger.error(f"Error creating cluster: {str(e)}")
            raise

    async def assign_part_to_cluster(
        self,
        part_3d_parameters_id: UUID,
        cluster_id: UUID,
        similarity_score: Decimal,
    ) -> AssignPartResponse:
        """
        Assign 3D part to cluster via sp_assign_to_cluster

        Calls: engineering.sp_assign_to_cluster
        Updates: cluster_membership table, increments member_count
        """
        try:
            conn = self._get_connection()
            cursor = conn.cursor()

            # Verify part exists
            cursor.execute(
                """
                SELECT id FROM engineering.part_3d_parameters
                WHERE id = ? AND company_id = ?
                """,
                (str(part_3d_parameters_id), self.company_id),
            )
            if not cursor.fetchone():
                raise ValueError(f"Part not found: {part_3d_parameters_id}")

            # Verify cluster exists
            cursor.execute(
                """
                SELECT id FROM engineering.geometric_clusters
                WHERE id = ? AND company_id = ?
                """,
                (str(cluster_id), self.company_id),
            )
            if not cursor.fetchone():
                raise ValueError(f"Cluster not found: {cluster_id}")

            # Execute assignment
            cursor.execute(
                """
                DECLARE @assignment_id UNIQUEIDENTIFIER = NEWID();
                EXEC engineering.sp_assign_to_cluster
                    @part_3d_id = ?,
                    @cluster_id = ?,
                    @similarity_score = ?;
                SELECT @assignment_id AS assignment_id, GETUTCDATE() AS assigned_at;
                """,
                (str(part_3d_parameters_id), str(cluster_id), float(similarity_score)),
            )

            row = cursor.fetchone()
            assignment_id = UUID(row[0]) if row else None
            assigned_at = row[1] if row else datetime.utcnow()

            cursor.close()
            conn.close()

            logger.info(
                f"Part {part_3d_parameters_id} assigned to cluster {cluster_id}"
            )

            return AssignPartResponse(
                assignment_id=assignment_id or UUID(int=0),
                part_3d_parameters_id=part_3d_parameters_id,
                cluster_id=cluster_id,
                similarity_score=similarity_score,
                assigned_at=assigned_at,
                message="Part assigned to cluster successfully",
            )

        except Exception as e:
            logger.error(f"Error assigning part to cluster: {str(e)}")
            raise

    async def find_similar_parts(
        self,
        part_3d_parameters_id: UUID,
        tolerance_percent: Decimal = Decimal("5.00"),
        limit: int = 20,
    ) -> FindSimilarPartsResponse:
        """
        Find similar parts within tolerance via sp_find_similar

        Calls: engineering.sp_find_similar
        Returns: TOP N similar parts ordered by similarity_score ASC (0.0 = identical)
        """
        try:
            conn = self._get_connection()
            cursor = conn.cursor()

            # Verify part exists
            cursor.execute(
                """
                SELECT id FROM engineering.part_3d_parameters
                WHERE id = ? AND company_id = ?
                """,
                (str(part_3d_parameters_id), self.company_id),
            )
            if not cursor.fetchone():
                raise ValueError(f"Part not found: {part_3d_parameters_id}")

            # Execute search
            cursor.execute(
                """
                EXEC engineering.sp_find_similar
                    @part_3d_id = ?,
                    @tolerance_percent = ?;
                """,
                (str(part_3d_parameters_id), float(tolerance_percent)),
            )

            similar_parts = []
            for row in cursor.fetchall():
                similar_parts.append(
                    SimilarPartResponse(
                        id=UUID(row[0]),
                        die_id=UUID(row[1]) if row[1] else None,
                        bbox_length_mm=Decimal(str(row[2])),
                        bbox_width_mm=Decimal(str(row[3])),
                        bbox_height_mm=Decimal(str(row[4])),
                        volume_mm3=Decimal(str(row[5])),
                        similarity_score=Decimal(str(row[6])),
                        cluster_name=row[7],
                    )
                )

            # Limit results
            similar_parts = similar_parts[:limit]

            cursor.close()
            conn.close()

            logger.info(
                f"Found {len(similar_parts)} similar parts for {part_3d_parameters_id}"
            )

            return FindSimilarPartsResponse(
                query_part_id=part_3d_parameters_id,
                tolerance_percent=tolerance_percent,
                result_count=len(similar_parts),
                similar_parts=similar_parts,
            )

        except Exception as e:
            logger.error(f"Error finding similar parts: {str(e)}")
            raise

    async def register_3d_parameters(
        self,
        bbox_length_mm: Decimal,
        bbox_width_mm: Decimal,
        bbox_height_mm: Decimal,
        volume_mm3: Decimal,
        surface_area_mm2: Decimal,
        die_id: Optional[UUID] = None,
        die_component_id: Optional[UUID] = None,
        num_holes: int = 0,
        num_slots: int = 0,
        num_bends: int = 0,
        num_embosses: int = 0,
        min_radius_mm: Optional[Decimal] = None,
        max_thickness_mm: Optional[Decimal] = None,
        min_thickness_mm: Optional[Decimal] = None,
    ) -> RegisterPart3DResponse:
        """
        Register new 3D geometric parameters for a part

        Inserts into: engineering.part_3d_parameters
        Returns: part_3d_id, normalized_at timestamp
        """
        try:
            conn = self._get_connection()
            cursor = conn.cursor()

            part_id = str(UUID(int=0))  # Will be generated by SSMS

            cursor.execute(
                """
                DECLARE @part_id UNIQUEIDENTIFIER = NEWID();
                INSERT INTO engineering.part_3d_parameters
                    (id, company_id, geometry_analysis_id, die_id, die_component_id,
                     bbox_length_mm, bbox_width_mm, bbox_height_mm, volume_mm3, surface_area_mm2,
                     num_holes, num_slots, num_bends, num_embosses,
                     min_radius_mm, max_thickness_mm, min_thickness_mm,
                     parameters_normalized_at, normalized_by, is_active)
                VALUES
                    (@part_id, ?, NULL, ?, ?,
                     ?, ?, ?, ?, ?,
                     ?, ?, ?, ?,
                     ?, ?, ?,
                     SYSUTCDATETIME(), ?, 1);
                SELECT CAST(@part_id AS VARCHAR(36)) AS part_id, SYSUTCDATETIME() AS normalized_at;
                """,
                (
                    self.company_id,
                    str(die_id) if die_id else None,
                    str(die_component_id) if die_component_id else None,
                    float(bbox_length_mm),
                    float(bbox_width_mm),
                    float(bbox_height_mm),
                    float(volume_mm3),
                    float(surface_area_mm2),
                    num_holes,
                    num_slots,
                    num_bends,
                    num_embosses,
                    float(min_radius_mm) if min_radius_mm else None,
                    float(max_thickness_mm) if max_thickness_mm else None,
                    float(min_thickness_mm) if min_thickness_mm else None,
                    "gap6_service",
                ),
            )

            row = cursor.fetchone()
            part_3d_id = UUID(row[0]) if row else None
            normalized_at = row[1] if row else datetime.utcnow()

            cursor.close()
            conn.close()

            logger.info(f"3D parameters registered: {part_3d_id}")

            return RegisterPart3DResponse(
                part_3d_id=part_3d_id or UUID(int=0),
                bbox_length_mm=bbox_length_mm,
                bbox_width_mm=bbox_width_mm,
                bbox_height_mm=bbox_height_mm,
                normalized_at=normalized_at,
                message="3D parameters registered successfully",
            )

        except Exception as e:
            logger.error(f"Error registering 3D parameters: {str(e)}")
            raise

    async def get_cluster_stats(self, cluster_id: UUID) -> ClusterStatsResponse:
        """
        Get cluster statistics from v_cluster_stats view
        """
        try:
            conn = self._get_connection()
            cursor = conn.cursor()

            cursor.execute(
                """
                SELECT
                    gc.id,
                    gc.cluster_name,
                    COUNT(DISTINCT cm.part_3d_parameters_id) AS member_count,
                    AVG(cm.similarity_score) AS avg_similarity,
                    MIN(cm.similarity_score) AS min_similarity,
                    MAX(cm.similarity_score) AS max_similarity,
                    gc.centroid_bbox_length_mm,
                    gc.centroid_bbox_width_mm,
                    gc.centroid_bbox_height_mm,
                    gc.centroid_volume_mm3,
                    gc.last_recalc_at
                FROM engineering.geometric_clusters gc
                LEFT JOIN engineering.cluster_membership cm
                    ON gc.id = cm.cluster_id
                WHERE gc.is_active = 1
                  AND gc.id = ?
                  AND gc.company_id = ?
                GROUP BY
                    gc.id, gc.cluster_name,
                    gc.centroid_bbox_length_mm, gc.centroid_bbox_width_mm,
                    gc.centroid_bbox_height_mm, gc.centroid_volume_mm3,
                    gc.last_recalc_at
                """,
                (str(cluster_id), self.company_id),
            )

            row = cursor.fetchone()
            cursor.close()
            conn.close()

            if not row:
                raise ValueError(f"Cluster not found: {cluster_id}")

            return ClusterStatsResponse(
                id=UUID(row[0]),
                cluster_name=row[1],
                member_count=row[2],
                avg_similarity=Decimal(str(row[3])) if row[3] else None,
                min_similarity=Decimal(str(row[4])) if row[4] else None,
                max_similarity=Decimal(str(row[5])) if row[5] else None,
                centroid_bbox_length_mm=Decimal(str(row[6])),
                centroid_bbox_width_mm=Decimal(str(row[7])),
                centroid_bbox_height_mm=Decimal(str(row[8])),
                centroid_volume_mm3=Decimal(str(row[9])),
                last_recalc_at=row[10],
            )

        except Exception as e:
            logger.error(f"Error getting cluster stats: {str(e)}")
            raise
