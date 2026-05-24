-- ============================================
-- MIGRATION 243: GAP 6 - Clustering Geométrico 3D
-- Objective: Parametric 3D geometric search for die component reuse
-- Date: 2026-05-09
-- Status: SSMS Pure Implementation
-- ============================================

SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON
GO

USE [PaverBD];
GO

-- ============================================
-- PHASE 1: CREATE TABLES
-- ============================================

-- TABLE 1: engineering.part_3d_parameters
IF OBJECT_ID('engineering.part_3d_parameters', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.part_3d_parameters (
        -- === PRIMARY KEY & IDENTIFICATION ===
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,

        -- === RELATIONSHIPS ===
        geometry_analysis_id UNIQUEIDENTIFIER NULL UNIQUE,
        die_id UNIQUEIDENTIFIER NULL,
        die_component_id UNIQUEIDENTIFIER NULL,

        -- === BOUNDING BOX DIMENSIONS (mm) ===
        bbox_length_mm DECIMAL(12,3) NOT NULL,
        bbox_width_mm DECIMAL(12,3) NOT NULL,
        bbox_height_mm DECIMAL(12,3) NOT NULL,

        -- === VOLUMETRIC PROPERTIES ===
        volume_mm3 DECIMAL(18,2) NOT NULL,
        surface_area_mm2 DECIMAL(18,2) NOT NULL,

        -- === TOPOLOGICAL FEATURES ===
        num_solids INT NULL,
        num_faces INT NULL,
        num_edges INT NULL,
        num_vertices INT NULL,

        -- === FEATURE COUNT ===
        num_holes INT NOT NULL DEFAULT 0,
        num_slots INT NOT NULL DEFAULT 0,
        num_bends INT NOT NULL DEFAULT 0,
        num_embosses INT NOT NULL DEFAULT 0,

        -- === CRITICAL MEASUREMENTS ===
        min_radius_mm DECIMAL(10,3) NULL,
        max_thickness_mm DECIMAL(10,3) NULL,
        min_thickness_mm DECIMAL(10,3) NULL,

        -- === HASH FOR CHANGE DETECTION ===
        geometry_hash VARCHAR(64) NULL,

        -- === AUDIT ===
        parameters_normalized_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        normalized_by UNIQUEIDENTIFIER NULL,
        is_active BIT NOT NULL DEFAULT 1,

        -- === CONSTRAINTS ===
        CONSTRAINT FK_part3d_geometry FOREIGN KEY (geometry_analysis_id)
            REFERENCES engineering.geometry_analysis(id),
        CONSTRAINT FK_part3d_die FOREIGN KEY (die_id)
            REFERENCES engineering.dies(id),
        CONSTRAINT FK_part3d_component FOREIGN KEY (die_component_id)
            REFERENCES engineering.die_components(id),
        CONSTRAINT CK_part3d_dimensions CHECK (
            bbox_length_mm > 0 AND bbox_width_mm > 0 AND bbox_height_mm > 0
        ),
        CONSTRAINT CK_part3d_volume CHECK (volume_mm3 >= 0),
        CONSTRAINT CK_part3d_features CHECK (
            num_holes >= 0 AND num_slots >= 0 AND num_bends >= 0 AND num_embosses >= 0
        )
    )
    PRINT '[✓] Table engineering.part_3d_parameters created'
END
GO

-- TABLE 2: engineering.geometric_clusters
IF OBJECT_ID('engineering.geometric_clusters', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.geometric_clusters (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,
        cluster_name VARCHAR(100) NOT NULL,
        cluster_description NVARCHAR(MAX),

        -- === CLUSTER CENTROID (representative point in 3D parameter space) ===
        centroid_bbox_length_mm DECIMAL(12,3) NOT NULL,
        centroid_bbox_width_mm DECIMAL(12,3) NOT NULL,
        centroid_bbox_height_mm DECIMAL(12,3) NOT NULL,
        centroid_volume_mm3 DECIMAL(18,2) NOT NULL,

        -- === CLUSTER STATISTICS ===
        member_count INT NOT NULL DEFAULT 0,
        avg_similarity_score DECIMAL(5,3),
        min_similarity_score DECIMAL(5,3),
        max_similarity_score DECIMAL(5,3),

        -- === METADATA ===
        created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        last_recalc_at DATETIME2,
        is_active BIT NOT NULL DEFAULT 1,

        CONSTRAINT CK_cluster_name_len CHECK (LEN(cluster_name) > 0)
    )
    PRINT '[✓] Table engineering.geometric_clusters created'
END
GO

-- TABLE 3: engineering.cluster_membership
IF OBJECT_ID('engineering.cluster_membership', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.cluster_membership (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,

        -- === RELATIONSHIPS ===
        part_3d_parameters_id UNIQUEIDENTIFIER NOT NULL,
        cluster_id UNIQUEIDENTIFIER NOT NULL,

        -- === SIMILARITY SCORE ===
        -- Euclidean distance-based similarity (0.0 = identical, 1.0 = max different)
        similarity_score DECIMAL(5,3) NOT NULL,

        -- === AUDIT ===
        assigned_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        is_primary_cluster BIT NOT NULL DEFAULT 1,

        CONSTRAINT FK_membership_params FOREIGN KEY (part_3d_parameters_id)
            REFERENCES engineering.part_3d_parameters(id) ON DELETE CASCADE,
        CONSTRAINT FK_membership_cluster FOREIGN KEY (cluster_id)
            REFERENCES engineering.geometric_clusters(id) ON DELETE CASCADE,
        CONSTRAINT CK_similarity CHECK (similarity_score >= 0 AND similarity_score <= 1),
        CONSTRAINT UQ_primary_cluster UNIQUE (part_3d_parameters_id, is_primary_cluster)
            WHERE is_primary_cluster = 1
    )
    PRINT '[✓] Table engineering.cluster_membership created'
END
GO

-- TABLE 4: engineering.similarity_search_cache
IF OBJECT_ID('engineering.similarity_search_cache', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.similarity_search_cache (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,

        -- === QUERY PARAMETERS ===
        search_part_3d_id UNIQUEIDENTIFIER NOT NULL,
        tolerance_percent DECIMAL(5,2) NOT NULL, -- e.g., 5.00 for ±5%

        -- === RESULTS (JSON for flexibility) ===
        similar_parts_json NVARCHAR(MAX) NOT NULL, -- [{part_id, similarity_score, die_id}...]
        result_count INT NOT NULL,

        -- === CACHE METADATA ===
        cached_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        cache_ttl_minutes INT NOT NULL DEFAULT 60,
        cache_expires_at DATETIME2 NOT NULL,

        CONSTRAINT FK_search_cache_part FOREIGN KEY (search_part_3d_id)
            REFERENCES engineering.part_3d_parameters(id) ON DELETE CASCADE
    )
    PRINT '[✓] Table engineering.similarity_search_cache created'
END
GO

-- ============================================
-- PHASE 2: CREATE INDEXES
-- ============================================

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_part3d_die')
    CREATE NONCLUSTERED INDEX IX_part3d_die
        ON engineering.part_3d_parameters(die_id)
        WHERE is_active = 1
    PRINT '[✓] Index IX_part3d_die created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_part3d_component')
    CREATE NONCLUSTERED INDEX IX_part3d_component
        ON engineering.part_3d_parameters(die_component_id)
        WHERE is_active = 1
    PRINT '[✓] Index IX_part3d_component created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_part3d_geometry')
    CREATE NONCLUSTERED INDEX IX_part3d_geometry
        ON engineering.part_3d_parameters(geometry_analysis_id)
        WHERE is_active = 1
    PRINT '[✓] Index IX_part3d_geometry created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_part3d_search_composite')
    CREATE NONCLUSTERED INDEX IX_part3d_search_composite
        ON engineering.part_3d_parameters(bbox_length_mm, bbox_width_mm, bbox_height_mm, volume_mm3)
        INCLUDE (surface_area_mm2, num_holes, num_slots)
        WHERE is_active = 1
    PRINT '[✓] Index IX_part3d_search_composite created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cluster_membership_cluster')
    CREATE NONCLUSTERED INDEX IX_cluster_membership_cluster
        ON engineering.cluster_membership(cluster_id)
    PRINT '[✓] Index IX_cluster_membership_cluster created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cluster_membership_part')
    CREATE NONCLUSTERED INDEX IX_cluster_membership_part
        ON engineering.cluster_membership(part_3d_parameters_id)
    PRINT '[✓] Index IX_cluster_membership_part created'
GO

-- ============================================
-- PHASE 3: CREATE VIEWS
-- ============================================

-- VIEW 1: v_similar_parts_by_geometry
IF OBJECT_ID('engineering.v_similar_parts_by_geometry', 'V') IS NOT NULL
    DROP VIEW engineering.v_similar_parts_by_geometry
GO

CREATE VIEW engineering.v_similar_parts_by_geometry AS
SELECT
    p1.id AS query_part_id,
    p2.id AS similar_part_id,
    cm.similarity_score,
    cm.cluster_id,
    p2.die_id,
    p2.die_component_id,
    p2.bbox_length_mm,
    p2.bbox_width_mm,
    p2.bbox_height_mm,
    p2.volume_mm3,
    p2.surface_area_mm2,
    gc.cluster_name,
    gc.member_count
FROM engineering.part_3d_parameters p1
INNER JOIN engineering.cluster_membership cm ON p1.id = cm.part_3d_parameters_id
INNER JOIN engineering.geometric_clusters gc ON cm.cluster_id = gc.id
INNER JOIN engineering.cluster_membership cm2 ON gc.id = cm2.cluster_id
INNER JOIN engineering.part_3d_parameters p2 ON cm2.part_3d_parameters_id = p2.id
WHERE p1.is_active = 1 AND p2.is_active = 1 AND p1.id <> p2.id
GO

PRINT '[✓] View v_similar_parts_by_geometry created'
GO

-- VIEW 2: v_cluster_statistics
IF OBJECT_ID('engineering.v_cluster_statistics', 'V') IS NOT NULL
    DROP VIEW engineering.v_cluster_statistics
GO

CREATE VIEW engineering.v_cluster_statistics AS
SELECT
    gc.id AS cluster_id,
    gc.cluster_name,
    gc.member_count,
    COUNT(DISTINCT cm.part_3d_parameters_id) AS actual_members,
    AVG(cm.similarity_score) AS avg_similarity,
    MIN(cm.similarity_score) AS min_similarity,
    MAX(cm.similarity_score) AS max_similarity,
    gc.centroid_bbox_length_mm,
    gc.centroid_bbox_width_mm,
    gc.centroid_bbox_height_mm,
    gc.centroid_volume_mm3,
    gc.is_active,
    gc.last_recalc_at
FROM engineering.geometric_clusters gc
LEFT JOIN engineering.cluster_membership cm ON gc.id = cm.cluster_id
GROUP BY
    gc.id, gc.cluster_name, gc.member_count,
    gc.centroid_bbox_length_mm, gc.centroid_bbox_width_mm,
    gc.centroid_bbox_height_mm, gc.centroid_volume_mm3,
    gc.is_active, gc.last_recalc_at
GO

PRINT '[✓] View v_cluster_statistics created'
GO

-- ============================================
-- PHASE 4: CREATE STORED PROCEDURES
-- ============================================

-- SP 1: sp_normalize_part_3d_parameters
IF OBJECT_ID('engineering.sp_normalize_part_3d_parameters', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_normalize_part_3d_parameters
GO

CREATE PROCEDURE engineering.sp_normalize_part_3d_parameters
    @geometry_analysis_id UNIQUEIDENTIFIER,
    @part_3d_id UNIQUEIDENTIFIER = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    IF NOT EXISTS (SELECT 1 FROM engineering.geometry_analysis WHERE id = @geometry_analysis_id)
    BEGIN
        RAISERROR('Geometry analysis not found', 16, 1)
        RETURN
    END

    SET @part_3d_id = NEWSEQUENTIALID()

    INSERT INTO engineering.part_3d_parameters
        (id, company_id, geometry_analysis_id, die_id, die_component_id,
         bbox_length_mm, bbox_width_mm, bbox_height_mm,
         volume_mm3, surface_area_mm2,
         num_solids, num_faces, num_edges, num_vertices,
         num_holes, num_slots, num_bends, num_embosses,
         min_radius_mm, max_thickness_mm, min_thickness_mm,
         normalized_by)
    SELECT
        @part_3d_id,
        ga.company_id,
        ga.id,
        ga.die_id,
        ga.component_def_id,
        ga.bbox_length_mm,
        ga.bbox_width_mm,
        ga.bbox_height_mm,
        ga.total_volume_mm3,
        ga.total_surface_area_mm2,
        ga.num_solids,
        ga.num_faces,
        ga.num_edges,
        ga.num_vertices,
        COALESCE(CAST(JSON_VALUE(ga.holes_json, '$.count') AS INT), 0),
        COALESCE(CAST(JSON_VALUE(ga.features_json, '$.slot_count') AS INT), 0),
        0, 0,
        ga.min_radius_mm,
        ga.max_thickness_mm,
        ga.min_thickness_mm,
        CURRENT_USER
    FROM engineering.geometry_analysis ga
    WHERE ga.id = @geometry_analysis_id
    PRINT CONCAT('[✓] Part 3D parameters normalized: ', CAST(@part_3d_id AS VARCHAR(50)))
END
GO

-- SP 2: sp_create_geometric_cluster
IF OBJECT_ID('engineering.sp_create_geometric_cluster', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_create_geometric_cluster
GO

CREATE PROCEDURE engineering.sp_create_geometric_cluster
    @cluster_name VARCHAR(100),
    @centroid_length_mm DECIMAL(12,3),
    @centroid_width_mm DECIMAL(12,3),
    @centroid_height_mm DECIMAL(12,3),
    @centroid_volume_mm3 DECIMAL(18,2),
    @cluster_id UNIQUEIDENTIFIER = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    SET @cluster_id = NEWSEQUENTIALID()

    INSERT INTO engineering.geometric_clusters
        (id, cluster_name, centroid_bbox_length_mm, centroid_bbox_width_mm,
         centroid_bbox_height_mm, centroid_volume_mm3)
    VALUES
        (@cluster_id, @cluster_name, @centroid_length_mm, @centroid_width_mm,
         @centroid_height_mm, @centroid_volume_mm3)

    PRINT CONCAT('[✓] Cluster created: ', @cluster_name, ' (ID: ', CAST(@cluster_id AS VARCHAR(50)), ')')
END
GO

-- SP 3: sp_assign_to_cluster
IF OBJECT_ID('engineering.sp_assign_to_cluster', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_assign_to_cluster
GO

CREATE PROCEDURE engineering.sp_assign_to_cluster
    @part_3d_id UNIQUEIDENTIFIER,
    @cluster_id UNIQUEIDENTIFIER,
    @similarity_score DECIMAL(5,3),
    @membership_id UNIQUEIDENTIFIER = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    IF NOT EXISTS (SELECT 1 FROM engineering.part_3d_parameters WHERE id = @part_3d_id)
    BEGIN
        RAISERROR('Part 3D parameters not found', 16, 1)
        RETURN
    END

    IF NOT EXISTS (SELECT 1 FROM engineering.geometric_clusters WHERE id = @cluster_id)
    BEGIN
        RAISERROR('Cluster not found', 16, 1)
        RETURN
    END

    SET @membership_id = NEWSEQUENTIALID()

    INSERT INTO engineering.cluster_membership
        (id, part_3d_parameters_id, cluster_id, similarity_score)
    VALUES
        (@membership_id, @part_3d_id, @cluster_id, @similarity_score)

    UPDATE engineering.geometric_clusters
    SET member_count = member_count + 1
    WHERE id = @cluster_id

    PRINT CONCAT('[✓] Part assigned to cluster with similarity: ', CAST(@similarity_score AS VARCHAR(10)))
END
GO

-- SP 4: sp_find_similar_geometries
IF OBJECT_ID('engineering.sp_find_similar_geometries', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_find_similar_geometries
GO

CREATE PROCEDURE engineering.sp_find_similar_geometries
    @part_3d_id UNIQUEIDENTIFIER,
    @tolerance_percent DECIMAL(5,2) = 5.00
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @bbox_length DECIMAL(12,3), @bbox_width DECIMAL(12,3), @bbox_height DECIMAL(12,3)

    SELECT
        @bbox_length = bbox_length_mm,
        @bbox_width = bbox_width_mm,
        @bbox_height = bbox_height_mm
    FROM engineering.part_3d_parameters
    WHERE id = @part_3d_id

    IF @bbox_length IS NULL
    BEGIN
        RAISERROR('Part 3D not found', 16, 1)
        RETURN
    END

    SELECT TOP 20
        p.id,
        p.die_id,
        p.die_component_id,
        p.bbox_length_mm,
        p.bbox_width_mm,
        p.bbox_height_mm,
        p.volume_mm3,
        cm.similarity_score,
        gc.cluster_name,
        ABS(p.bbox_length_mm - @bbox_length) AS length_diff,
        ABS(p.bbox_width_mm - @bbox_width) AS width_diff,
        ABS(p.bbox_height_mm - @bbox_height) AS height_diff
    FROM engineering.part_3d_parameters p
    INNER JOIN engineering.cluster_membership cm ON p.id = cm.part_3d_parameters_id
    INNER JOIN engineering.geometric_clusters gc ON cm.cluster_id = gc.id
    WHERE p.id <> @part_3d_id
    AND p.is_active = 1
    AND ABS(p.bbox_length_mm - @bbox_length) / @bbox_length <= @tolerance_percent / 100.0
    AND ABS(p.bbox_width_mm - @bbox_width) / @bbox_width <= @tolerance_percent / 100.0
    AND ABS(p.bbox_height_mm - @bbox_height) / @bbox_height <= @tolerance_percent / 100.0
    ORDER BY cm.similarity_score ASC

    PRINT CONCAT('[✓] Found similar geometries for part (tolerance: ', CAST(@tolerance_percent AS VARCHAR(10)), '%)')
END
GO

-- SP 5: sp_recalc_cluster_statistics
IF OBJECT_ID('engineering.sp_recalc_cluster_statistics', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_recalc_cluster_statistics
GO

CREATE PROCEDURE engineering.sp_recalc_cluster_statistics
    @cluster_id UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON

    -- If no specific cluster, recalc all
    IF @cluster_id IS NULL
    BEGIN
        UPDATE engineering.geometric_clusters
        SET
            member_count = (SELECT COUNT(*) FROM engineering.cluster_membership WHERE cluster_id = engineering.geometric_clusters.id),
            avg_similarity_score = (SELECT AVG(similarity_score) FROM engineering.cluster_membership WHERE cluster_id = engineering.geometric_clusters.id),
            min_similarity_score = (SELECT MIN(similarity_score) FROM engineering.cluster_membership WHERE cluster_id = engineering.geometric_clusters.id),
            max_similarity_score = (SELECT MAX(similarity_score) FROM engineering.cluster_membership WHERE cluster_id = engineering.geometric_clusters.id),
            last_recalc_at = SYSUTCDATETIME()
        WHERE is_active = 1
    END
    ELSE
    BEGIN
        UPDATE engineering.geometric_clusters
        SET
            member_count = (SELECT COUNT(*) FROM engineering.cluster_membership WHERE cluster_id = @cluster_id),
            avg_similarity_score = (SELECT AVG(similarity_score) FROM engineering.cluster_membership WHERE cluster_id = @cluster_id),
            min_similarity_score = (SELECT MIN(similarity_score) FROM engineering.cluster_membership WHERE cluster_id = @cluster_id),
            max_similarity_score = (SELECT MAX(similarity_score) FROM engineering.cluster_membership WHERE cluster_id = @cluster_id),
            last_recalc_at = SYSUTCDATETIME()
        WHERE id = @cluster_id
    END

    PRINT '[✓] Cluster statistics recalculated'
END
GO

-- ============================================
-- PHASE 5: CREATE TRIGGERS
-- ============================================

-- TRIGGER: sync geometry_analysis changes to part_3d_parameters
IF OBJECT_ID('engineering.TR_sync_geometry_to_part3d', 'TR') IS NOT NULL
    DROP TRIGGER engineering.TR_sync_geometry_to_part3d
GO

CREATE TRIGGER engineering.TR_sync_geometry_to_part3d
ON engineering.geometry_analysis
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON

    UPDATE engineering.part_3d_parameters
    SET
        bbox_length_mm = i.bbox_length_mm,
        bbox_width_mm = i.bbox_width_mm,
        bbox_height_mm = i.bbox_height_mm,
        volume_mm3 = i.total_volume_mm3,
        surface_area_mm2 = i.total_surface_area_mm2,
        parameters_normalized_at = SYSUTCDATETIME()
    FROM engineering.part_3d_parameters p
    INNER JOIN inserted i ON p.geometry_analysis_id = i.id
    PRINT '[✓] Part 3D parameters synced from geometry_analysis update'
END
GO

PRINT ''
PRINT '==============================================='
PRINT 'MIGRATION 243 COMPLETE: GAP 6 - Clustering'
PRINT '==============================================='
PRINT '[✓] 4 Tables created'
PRINT '[✓] 6 Indexes created'
PRINT '[✓] 2 Views created'
PRINT '[✓] 5 Stored Procedures created'
PRINT '[✓] 1 Trigger created'
PRINT '[✓] Status: SSMS Pure - Ready for testing'
PRINT '==============================================='
