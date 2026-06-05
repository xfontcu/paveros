-- ============================================================================
-- V675 - Indices de rendimiento para slow queries observados
-- ============================================================================
-- Director: Xavier Fontcuberta (2026-06-02)
-- Origen: backend-service.out.log SLOW QUERY warnings sostenidos
--   * ai.sp_speech_dequeue (3-10s)
--   * ai.sp_dequeue_for_processing (embedding_queue, 7s)
--   * ai.sp_predictions_dequeue (3-24s)
--   * engineering.v_bcp_critical_components SELECT (2-3s)
--   * engineering.v_tonnage_gate aggregation (1-2s)
--   * compliance.iocs SELECT (1-3s)
--
-- Root cause analisis:
--   1. UPDATE TOP @batch_size con OUTPUT INTO + triggers AFTER fuerza
--      plan suboptimo cuando indice filtered no incluye columnas OUTPUT.
--   2. ORDER BY priority DESC, created_at ASC en sp_dequeue no usaba
--      indice por falta de created_at en key columns.
--   3. v_bcp_critical_components hace JOIN die_components+suppliers con
--      filter wear_class IN ('A','B') AND is_active=1 sin indice cubriente.
--   4. compliance.iocs query ORDER BY detected_at sin columna en INCLUDE.
--   5. dm_db_missing_index_details reporta impact_score >200 en
--      engineering.die_components para combinaciones is_active+wear_class.
--
-- Constitucion:
--   * BD perfecta - sin parches
--   * Idempotente - IF NOT EXISTS en cada CREATE
--   * WITH (DATA_COMPRESSION = PAGE) en todos
--   * WHERE filtered cuando reduce storage significativamente
--
-- Volumen baseline (2026-06-02):
--   ai.spoken_responses=2, ai.embedding_queue=316, ai.prediction_queue=557,
--   engineering.die_components=1269, engineering.dies=55,
--   engineering.strip_study_results=3, compliance.iocs=0
-- ============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT 'V675 - Inicio creacion de indices de rendimiento';
GO

-- ============================================================================
-- 1. ai.spoken_responses - sp_speech_dequeue (UPDATE TOP status=pending OUTPUT)
-- ============================================================================
-- Indice existente ix_spoken_pending (filtered status='pending') solo cubre
-- status, created_at. UPDATE OUTPUT necesita response_text, language,
-- audio_format, staff_id. Anyadiendo como INCLUDE evita key lookup +
-- evita re-fetch en trigger TR_pgo_tokens_on_speech_ready.
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='ix_spoken_pending' AND object_id=OBJECT_ID('ai.spoken_responses'))
BEGIN
    DROP INDEX ix_spoken_pending ON ai.spoken_responses;
    PRINT '  [drop] ix_spoken_pending (sera recreado con includes)';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_spoken_pending_v675' AND object_id=OBJECT_ID('ai.spoken_responses'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_spoken_pending_v675
        ON ai.spoken_responses(status, created_at)
        INCLUDE (response_text, language, audio_format, staff_id)
        WHERE status = 'pending'
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_spoken_pending_v675 (filtered status=pending + INCLUDE OUTPUT cols)';
END
GO

-- ============================================================================
-- 2. ai.embedding_queue - sp_dequeue_for_processing
-- ============================================================================
-- Existente IX_emb_q_status_priority key (status, priority DESC) no incluye
-- created_at - el TOP+ORDER BY priority DESC, created_at ASC requiere sort.
-- Recreamos con created_at en key y columnas devueltas como INCLUDE.
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_emb_q_status_priority' AND object_id=OBJECT_ID('ai.embedding_queue'))
BEGIN
    DROP INDEX IX_emb_q_status_priority ON ai.embedding_queue;
    PRINT '  [drop] IX_emb_q_status_priority (sera reemplazado por v668)';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_emb_q_pending_dispatch_v675' AND object_id=OBJECT_ID('ai.embedding_queue'))
BEGIN
    -- NOTA: status es VARCHAR(20), NO usar prefijo N en filtro (incompatible
    -- con filtered index por collation precedence).
    CREATE NONCLUSTERED INDEX IX_emb_q_pending_dispatch_v675
        ON ai.embedding_queue(status, priority DESC, created_at ASC)
        INCLUDE (source_table, source_id, source_field, text_content,
                 retry_count, company_id)
        WHERE status = 'pending'
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_emb_q_pending_dispatch_v675 (filtered status=pending + priority+created_at + INCLUDE cols)';
END
GO

-- ============================================================================
-- 3. ai.prediction_queue - sp_predictions_dequeue
-- ============================================================================
-- IX_pred_q_status_priority OK para CTE dequeue, falta optimizar JOIN final
-- WHERE status='processing' AND processed_at >= DATEADD(SECOND,-10,SYSUTCDATETIME()).
-- Indice filtered status='processing' con processed_at.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_pred_q_processing_recent_v675' AND object_id=OBJECT_ID('ai.prediction_queue'))
BEGIN
    -- NOTA: status es VARCHAR(20), no usar prefijo N en filtro.
    CREATE NONCLUSTERED INDEX IX_pred_q_processing_recent_v675
        ON ai.prediction_queue(status, processed_at)
        INCLUDE (id, model_id, input_entity_type, input_entity_id,
                 input_features_json, retry_count, priority, company_id)
        WHERE status = 'processing'
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_pred_q_processing_recent_v675 (filtered status=processing + processed_at)';
END
GO

-- ============================================================================
-- 4. engineering.die_components - v_bcp_critical_components
-- ============================================================================
-- Vista filtra is_active=1 AND wear_class IN ('A','B') y devuelve columnas
-- (id, die_id, position_code, component_category, wear_class, min_stock_level,
--  supplier_id, company_id, is_demo_data). Sin indice cubriente.
-- dm_db_missing_index_details reporta impact_score 674 para
-- equality is_active=1 + inequality wear_class + included
-- (supplier_id, company_id, is_demo_data) - se materializa con filtered idx.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dc_bcp_active_wear_v675' AND object_id=OBJECT_ID('engineering.die_components'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_dc_bcp_active_wear_v675
        ON engineering.die_components(wear_class, is_active)
        INCLUDE (die_id, position_code, component_category,
                 min_stock_level, supplier_id, company_id, is_demo_data)
        WHERE is_active = 1 AND wear_class IN ('A','B')
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_dc_bcp_active_wear_v675 (filtered v_bcp_critical_components)';
END
GO

-- ============================================================================
-- 5. engineering.dies - v_tonnage_gate
-- ============================================================================
-- Vista v_tonnage_gate filtra d.is_active=1 con JOIN press_lines y
-- OUTER APPLY strip_study_results. Indice cubriente sobre dies(is_active).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dies_active_tonnage_v675' AND object_id=OBJECT_ID('engineering.dies'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_dies_active_tonnage_v675
        ON engineering.dies(is_active)
        INCLUDE (id, die_number, company_id, is_demo_data, press_line_id)
        WHERE is_active = 1
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_dies_active_tonnage_v675 (filtered v_tonnage_gate)';
END
GO

-- ============================================================================
-- 6. compliance.iocs - ioc_propagator worker
-- ============================================================================
-- Query: WHERE propagated=0 AND is_active=1 ORDER BY detected_at DESC.
-- Existente IX_iocs_propagated filtered is_active=1 con key (propagated, severity)
-- pero falta detected_at - requiere sort. Anyadir indice filtered con
-- detected_at en key + INCLUDE columnas devueltas.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_iocs_pending_propagation_v675' AND object_id=OBJECT_ID('compliance.iocs'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_iocs_pending_propagation_v675
        ON compliance.iocs(propagated, detected_at DESC)
        INCLUDE (ioc_id, ioc_type, ioc_value, source_box_id,
                 severity, confidence_score)
        WHERE is_active = 1 AND propagated = 0
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_iocs_pending_propagation_v675 (filtered propagated=0 + detected_at DESC)';
END
GO

-- ============================================================================
-- 7. engineering.die_components - missing_index recomendaciones top
-- ============================================================================
-- dm_db_missing_index_details impact_score 354 + 339 + 288 + 284 + 282 + 153
-- consolidamos en pocos indices estrategicos:

-- 7a. is_active + supplier_id queries (impact 674 ya cubierto por IX_dc_bcp).
--     Anyadir variante para queries que filtran solo is_active sin wear_class
--     (impact 67 + 81 + 117 + parcial). Filtered is_active=1 amplio.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dc_active_extraction_v675' AND object_id=OBJECT_ID('engineering.die_components'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_dc_active_extraction_v675
        ON engineering.die_components(is_active, extraction_method)
        INCLUDE (company_id, is_demo_data, component_category,
                 mdct_subcategory, is_spare_part_effective)
        WHERE is_active = 1
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_dc_active_extraction_v675 (active+extraction_method consolidado)';
END
GO

-- 7b. PFMEA queries (fmeca_severity + action_priority, impact 288)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dc_fmeca_severity_v675' AND object_id=OBJECT_ID('engineering.die_components'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_dc_fmeca_severity_v675
        ON engineering.die_components(fmeca_severity, action_priority)
        INCLUDE (company_id, is_demo_data, die_id, position_code)
        WHERE fmeca_severity IS NOT NULL
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_dc_fmeca_severity_v675 (PFMEA query coverage)';
END
GO

-- 7c. MSA queries (last_grr_percent, characteristic_class, impact 284)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dc_msa_grr_v675' AND object_id=OBJECT_ID('engineering.die_components'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_dc_msa_grr_v675
        ON engineering.die_components(is_active, last_grr_percent)
        INCLUDE (company_id, is_demo_data, characteristic_class,
                 action_priority, die_id)
        WHERE is_active = 1 AND last_grr_percent IS NOT NULL
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_dc_msa_grr_v675 (MSA studies query coverage)';
END
GO

-- ============================================================================
-- 8. dbo.business_invariants - impact 354 + 133
-- ============================================================================
-- Query: WHERE is_active=1 con included [code].
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_business_invariants_active_v675' AND object_id=OBJECT_ID('dbo.business_invariants'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_business_invariants_active_v675
        ON dbo.business_invariants(is_active)
        INCLUDE (code)
        WHERE is_active = 1
        WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
    PRINT '  [+] IX_business_invariants_active_v675 (filtered is_active=1)';
END
GO

-- ============================================================================
-- 9. mesh.peer_topology - impact 153
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_peer_topology_active_v675' AND object_id=OBJECT_ID('mesh.peer_topology'))
BEGIN
    -- Verificar tabla existe primero (V662 mesh)
    IF OBJECT_ID('mesh.peer_topology') IS NOT NULL
    BEGIN
        CREATE NONCLUSTERED INDEX IX_peer_topology_active_v675
            ON mesh.peer_topology(is_active)
            WHERE is_active = 1
            WITH (DATA_COMPRESSION = PAGE, ONLINE = OFF);
        PRINT '  [+] IX_peer_topology_active_v675 (filtered is_active=1)';
    END
    ELSE
        PRINT '  [skip] mesh.peer_topology no existe - omito IX_peer_topology_active_v675';
END
GO

-- ============================================================================
-- 10. Estadisticas: actualizar tras crear indices
-- ============================================================================
PRINT 'V675 - Actualizando estadisticas en tablas afectadas';
UPDATE STATISTICS ai.spoken_responses WITH FULLSCAN;
UPDATE STATISTICS ai.embedding_queue WITH FULLSCAN;
UPDATE STATISTICS ai.prediction_queue WITH FULLSCAN;
UPDATE STATISTICS engineering.die_components WITH FULLSCAN;
UPDATE STATISTICS engineering.dies WITH FULLSCAN;
UPDATE STATISTICS compliance.iocs WITH FULLSCAN;
UPDATE STATISTICS dbo.business_invariants WITH FULLSCAN;
PRINT 'V675 - Estadisticas FULLSCAN OK';
GO

-- ============================================================================
-- Registrar migracion
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='675')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, checksum, success)
    VALUES ('675', 'V675_performance_indices_slow_queries.sql',
            SUSER_SNAME(), SYSUTCDATETIME(),
            '__V675_AUTO__', 1);
    PRINT 'V675 - registrado en migration_history';
END
ELSE
    PRINT 'V675 - ya registrado en migration_history (idempotente)';
GO

PRINT '============================================================================';
PRINT 'V675 OK - 10 indices creados (8 nuevos + 2 reemplazo) + stats actualizadas';
PRINT '  Reemplazados: ix_spoken_pending, IX_emb_q_status_priority';
PRINT '  Nuevos: IX_spoken_pending_v675, IX_emb_q_pending_dispatch_v675,';
PRINT '          IX_pred_q_processing_recent_v675, IX_dc_bcp_active_wear_v675,';
PRINT '          IX_dies_active_tonnage_v675, IX_iocs_pending_propagation_v675,';
PRINT '          IX_dc_active_extraction_v675, IX_dc_fmeca_severity_v675,';
PRINT '          IX_dc_msa_grr_v675, IX_business_invariants_active_v675,';
PRINT '          IX_peer_topology_active_v675';
PRINT '============================================================================';
GO
