-- ============================================
-- MIGRATION 243 v2: GAP 6 - Clustering Geométrico 3D (Simplified)
-- Objective: Parametric 3D geometric search for die component reuse
-- Status: SSMS Pure - Robust Version
-- ============================================

SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON
GO

USE [PaverBD];
GO

PRINT 'Starting Migration 243 - GAP 6 Clustering'
GO

-- ============================================
-- TABLE 1: engineering.part_3d_parameters
-- ============================================

IF OBJECT_ID('engineering.part_3d_parameters', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.part_3d_parameters (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,
        geometry_analysis_id UNIQUEIDENTIFIER NULL,
        die_id UNIQUEIDENTIFIER NULL,
        die_component_id UNIQUEIDENTIFIER NULL,
        -- Dimensions (mm)
        bbox_length_mm DECIMAL(12,3) NOT NULL,
        bbox_width_mm DECIMAL(12,3) NOT NULL,
        bbox_height_mm DECIMAL(12,3) NOT NULL,
        -- Properties
        volume_mm3 DECIMAL(18,2) NOT NULL,
        surface_area_mm2 DECIMAL(18,2) NOT NULL,
        -- Features
        num_holes INT NOT NULL DEFAULT 0,
        num_slots INT NOT NULL DEFAULT 0,
        num_bends INT NOT NULL DEFAULT 0,
        num_embosses INT NOT NULL DEFAULT 0,
        -- Critical measurements
        min_radius_mm DECIMAL(10,3) NULL,
        max_thickness_mm DECIMAL(10,3) NULL,
        min_thickness_mm DECIMAL(10,3) NULL,
        -- Metadata
        parameters_normalized_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        normalized_by VARCHAR(128) NULL,
        is_active BIT NOT NULL DEFAULT 1,
        CONSTRAINT FK_part3d_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
        CONSTRAINT CK_dimensions CHECK (bbox_length_mm > 0 AND bbox_width_mm > 0 AND bbox_height_mm > 0)
    )
    PRINT '[✓] Table engineering.part_3d_parameters created'
END
GO

-- ============================================
-- TABLE 2: engineering.geometric_clusters
-- ============================================

IF OBJECT_ID('engineering.geometric_clusters', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.geometric_clusters (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,
        cluster_name VARCHAR(100) NOT NULL,
        cluster_description NVARCHAR(MAX) NULL,
        -- Centroid (representative point)
        centroid_bbox_length_mm DECIMAL(12,3) NOT NULL,
        centroid_bbox_width_mm DECIMAL(12,3) NOT NULL,
        centroid_bbox_height_mm DECIMAL(12,3) NOT NULL,
        centroid_volume_mm3 DECIMAL(18,2) NOT NULL,
        -- Statistics
        member_count INT NOT NULL DEFAULT 0,
        avg_similarity_score DECIMAL(5,3) NULL,
        -- Metadata
        created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        last_recalc_at DATETIME2 NULL,
        is_active BIT NOT NULL DEFAULT 1
    )
    PRINT '[✓] Table engineering.geometric_clusters created'
END
GO

-- ============================================
-- TABLE 3: engineering.cluster_membership
-- ============================================

IF OBJECT_ID('engineering.cluster_membership', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.cluster_membership (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,
        part_3d_parameters_id UNIQUEIDENTIFIER NOT NULL,
        cluster_id UNIQUEIDENTIFIER NOT NULL,
        -- Similarity score (0.0 = identical, 1.0 = different)
        similarity_score DECIMAL(5,3) NOT NULL,
        assigned_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        is_primary_cluster BIT NOT NULL DEFAULT 1,
        CONSTRAINT FK_membership_part FOREIGN KEY (part_3d_parameters_id)
            REFERENCES engineering.part_3d_parameters(id) ON DELETE CASCADE,
        CONSTRAINT FK_membership_cluster FOREIGN KEY (cluster_id)
            REFERENCES engineering.geometric_clusters(id) ON DELETE CASCADE,
        CONSTRAINT CK_similarity CHECK (similarity_score >= 0 AND similarity_score <= 1)
    )
    PRINT '[✓] Table engineering.cluster_membership created'
END
GO

-- ============================================
-- TABLE 4: engineering.similarity_search_cache
-- ============================================

IF OBJECT_ID('engineering.similarity_search_cache', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.similarity_search_cache (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id TINYINT NOT NULL DEFAULT 1,
        search_part_3d_id UNIQUEIDENTIFIER NOT NULL,
        tolerance_percent DECIMAL(5,2) NOT NULL,
        similar_parts_json NVARCHAR(MAX) NOT NULL,
        result_count INT NOT NULL,
        cached_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        cache_ttl_minutes INT NOT NULL DEFAULT 60,
        cache_expires_at DATETIME2 NOT NULL,
        CONSTRAINT FK_search_part FOREIGN KEY (search_part_3d_id)
            REFERENCES engineering.part_3d_parameters(id) ON DELETE CASCADE
    )
    PRINT '[✓] Table engineering.similarity_search_cache created'
END
GO

-- ============================================
-- INDEXES
-- ============================================

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_part3d_die')
    CREATE NONCLUSTERED INDEX IX_part3d_die ON engineering.part_3d_parameters(die_id) WHERE is_active = 1
    PRINT '[✓] Index IX_part3d_die created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_part3d_search')
    CREATE NONCLUSTERED INDEX IX_part3d_search ON engineering.part_3d_parameters
        (bbox_length_mm, bbox_width_mm, bbox_height_mm, volume_mm3)
        INCLUDE (num_holes, num_slots)
        WHERE is_active = 1
    PRINT '[✓] Index IX_part3d_search created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cluster_membership')
    CREATE NONCLUSTERED INDEX IX_cluster_membership ON engineering.cluster_membership(cluster_id)
    PRINT '[✓] Index IX_cluster_membership created'
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cluster_membership_part')
    CREATE NONCLUSTERED INDEX IX_cluster_membership_part ON engineering.cluster_membership(part_3d_parameters_id)
    PRINT '[✓] Index IX_cluster_membership_part created'
GO

-- ============================================
-- VIEWS
-- ============================================

IF OBJECT_ID('engineering.v_similar_parts', 'V') IS NOT NULL
    DROP VIEW engineering.v_similar_parts
GO

CREATE VIEW engineering.v_similar_parts AS
SELECT
    cm1.part_3d_parameters_id AS query_part_id,
    cm2.part_3d_parameters_id AS similar_part_id,
    cm2.similarity_score,
    p2.die_id,
    p2.bbox_length_mm,
    p2.bbox_width_mm,
    p2.bbox_height_mm,
    p2.volume_mm3,
    gc.cluster_name
FROM engineering.cluster_membership cm1
INNER JOIN engineering.geometric_clusters gc ON cm1.cluster_id = gc.id
INNER JOIN engineering.cluster_membership cm2 ON gc.id = cm2.cluster_id
INNER JOIN engineering.part_3d_parameters p2 ON cm2.part_3d_parameters_id = p2.id
WHERE cm1.part_3d_parameters_id <> cm2.part_3d_parameters_id
GO

PRINT '[✓] View engineering.v_similar_parts created'
GO

IF OBJECT_ID('engineering.v_cluster_stats', 'V') IS NOT NULL
    DROP VIEW engineering.v_cluster_stats
GO

CREATE VIEW engineering.v_cluster_stats AS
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
LEFT JOIN engineering.cluster_membership cm ON gc.id = cm.cluster_id
WHERE gc.is_active = 1
GROUP BY gc.id, gc.cluster_name,
    gc.centroid_bbox_length_mm, gc.centroid_bbox_width_mm,
    gc.centroid_bbox_height_mm, gc.centroid_volume_mm3,
    gc.last_recalc_at
GO

PRINT '[✓] View engineering.v_cluster_stats created'
GO

-- ============================================
-- STORED PROCEDURES
-- ============================================

IF OBJECT_ID('engineering.sp_create_cluster', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_create_cluster
GO

CREATE PROCEDURE engineering.sp_create_cluster
    @cluster_name VARCHAR(100),
    @centroid_length_mm DECIMAL(12,3),
    @centroid_width_mm DECIMAL(12,3),
    @centroid_height_mm DECIMAL(12,3),
    @centroid_volume_mm3 DECIMAL(18,2),
    @cluster_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @new_cluster_id UNIQUEIDENTIFIER = NEWID()

    INSERT INTO engineering.geometric_clusters
        (cluster_name, centroid_bbox_length_mm, centroid_bbox_width_mm,
         centroid_bbox_height_mm, centroid_volume_mm3)
    VALUES
        (@cluster_name, @centroid_length_mm, @centroid_width_mm,
         @centroid_height_mm, @centroid_volume_mm3)

    -- Return the generated ID
    SELECT @cluster_id = id FROM engineering.geometric_clusters
    WHERE cluster_name = @cluster_name AND is_active = 1
    ORDER BY created_at DESC
END
GO

PRINT '[✓] Procedure engineering.sp_create_cluster created'
GO

IF OBJECT_ID('engineering.sp_assign_to_cluster', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_assign_to_cluster
GO

CREATE PROCEDURE engineering.sp_assign_to_cluster
    @part_3d_id UNIQUEIDENTIFIER,
    @cluster_id UNIQUEIDENTIFIER,
    @similarity_score DECIMAL(5,3)
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO engineering.cluster_membership
        (part_3d_parameters_id, cluster_id, similarity_score)
    VALUES
        (@part_3d_id, @cluster_id, @similarity_score)

    UPDATE engineering.geometric_clusters
    SET member_count = member_count + 1
    WHERE id = @cluster_id
END
GO

PRINT '[✓] Procedure engineering.sp_assign_to_cluster created'
GO

IF OBJECT_ID('engineering.sp_find_similar', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_find_similar
GO

CREATE PROCEDURE engineering.sp_find_similar
    @part_3d_id UNIQUEIDENTIFIER,
    @tolerance_percent DECIMAL(5,2) = 5.00
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @length DECIMAL(12,3), @width DECIMAL(12,3), @height DECIMAL(12,3)

    SELECT @length = bbox_length_mm, @width = bbox_width_mm, @height = bbox_height_mm
    FROM engineering.part_3d_parameters
    WHERE id = @part_3d_id

    IF @length IS NULL
    BEGIN
        RAISERROR('Part not found', 16, 1)
        RETURN
    END

    SELECT TOP 20
        p.id,
        p.die_id,
        p.bbox_length_mm,
        p.bbox_width_mm,
        p.bbox_height_mm,
        p.volume_mm3,
        cm.similarity_score,
        gc.cluster_name
    FROM engineering.part_3d_parameters p
    INNER JOIN engineering.cluster_membership cm ON p.id = cm.part_3d_parameters_id
    INNER JOIN engineering.geometric_clusters gc ON cm.cluster_id = gc.id
    WHERE p.id <> @part_3d_id
    AND ABS(p.bbox_length_mm - @length) / @length <= @tolerance_percent / 100.0
    AND ABS(p.bbox_width_mm - @width) / @width <= @tolerance_percent / 100.0
    AND ABS(p.bbox_height_mm - @height) / @height <= @tolerance_percent / 100.0
    ORDER BY cm.similarity_score ASC
END
GO

PRINT '[✓] Procedure engineering.sp_find_similar created'
GO

-- ============================================
-- COMPLETION
-- ============================================

PRINT ''
PRINT '==============================================='
PRINT 'MIGRATION 243 v2 COMPLETE - GAP 6'
PRINT '==============================================='
PRINT '[✓] 4 Tables created'
PRINT '[✓] 5 Indexes created'
PRINT '[✓] 2 Views created'
PRINT '[✓] 3 Stored Procedures created'
PRINT '[✓] Status: SSMS Pure - Robust and ready'
PRINT '==============================================='
GO
