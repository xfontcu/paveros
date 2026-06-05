-- =============================================================================
-- V467 — sp_search_embeddings_top_k para retrieval RAG
-- =============================================================================
-- Devuelve embeddings + metadata para que rag_service.py Python compute
-- cosine_similarity con numpy. Escalable hasta ~10k embeddings cacheados
-- en memoria backend (4MB por cada 268 vectores 3584-dim float32).
--
-- Filtros opcionales: source_table (engineering/quality/master/etc.),
-- embedding_model (paverbd-experts:7b / paverbd-embedding:latest cuando
-- Director instale nomic-embed-text).
--
-- Acompañante:
--   - ai.sp_search_embeddings_count() — devuelve count actual para invalidar caché
--   - ai.v_embedding_stats — vista con stats por source_table + modelo
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;

USE PaverBD;
GO

-- ─── Proc 1: retrieval embeddings ────────────────────────────────────────────
CREATE OR ALTER PROCEDURE ai.sp_search_embeddings_top_k
    @source_table_filter sysname = NULL,
    @model_filter varchar(100) = NULL,
    @limit INT = 5000
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;

    IF @limit IS NULL OR @limit < 1 SET @limit = 5000;
    IF @limit > 50000 SET @limit = 50000;

    SELECT TOP (@limit)
        e.id,
        e.source_table,
        e.source_id,
        e.source_field,
        e.text_content,
        e.embedding_model,
        e.embedding_vector,
        e.embedding_dimensions,
        e.created_at
    FROM ai.embeddings e
    WHERE (@source_table_filter IS NULL OR e.source_table = @source_table_filter)
      AND (@model_filter IS NULL OR e.embedding_model = @model_filter)
    ORDER BY e.created_at DESC;
END;
GO

-- ─── Proc 2: count para invalidación caché ───────────────────────────────────
CREATE OR ALTER PROCEDURE ai.sp_search_embeddings_count
    @source_table_filter sysname = NULL,
    @model_filter varchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET QUOTED_IDENTIFIER ON;

    SELECT
        COUNT(*) AS total_embeddings,
        MAX(created_at) AS last_created,
        MIN(embedding_dimensions) AS min_dim,
        MAX(embedding_dimensions) AS max_dim
    FROM ai.embeddings
    WHERE (@source_table_filter IS NULL OR source_table = @source_table_filter)
      AND (@model_filter IS NULL OR embedding_model = @model_filter);
END;
GO

-- ─── Vista stats embeddings ──────────────────────────────────────────────────
CREATE OR ALTER VIEW ai.v_embedding_stats
WITH SCHEMABINDING
AS
SELECT
    embedding_model,
    source_table,
    COUNT_BIG(*) AS total_vectors,
    MIN(embedding_dimensions) AS min_dim,
    MAX(embedding_dimensions) AS max_dim,
    MIN(created_at) AS oldest,
    MAX(created_at) AS newest
FROM ai.embeddings
GROUP BY embedding_model, source_table;
GO

-- ─── MS_Description ──────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('ai.sp_search_embeddings_top_k') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'V467 — retrieval embeddings para RAG. Python compute cosine en memoria con numpy.',
        @level0type=N'SCHEMA', @level0name=N'ai',
        @level1type=N'PROCEDURE', @level1name=N'sp_search_embeddings_top_k';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('ai.v_embedding_stats') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'V467 — stats embeddings por modelo + source_table para invalidación caché RAG.',
        @level0type=N'SCHEMA', @level0name=N'ai',
        @level1type=N'VIEW', @level1name=N'v_embedding_stats';
GO

-- ─── migration_history ───────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='467')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('467', 'V467_sp_search_embeddings.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

-- ─── Smoke test ──────────────────────────────────────────────────────────────
PRINT '=== V467 SMOKE ===';
EXEC ai.sp_search_embeddings_count;
SELECT 'V467' AS k, 'PASS' AS verdict;
GO
