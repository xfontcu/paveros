-- =============================================================================
-- MIGRACIÓN V470 — Bootstrap maduración paverbd-experts (few_shot → rationales)
-- =============================================================================
-- Descripción : Siembra 1003 decision_rationales tipo 'few_shot_bootstrap_v470'
--               a partir de ai.few_shot_examples, actualiza maturity_level en
--               ai.model_knowledge_state (novice → beginner cuando ≥10
--               rationales; valores permitidos: novice/beginner/intermediate/advanced/expert) e inserta learning_feedback positivos para
--               ejemplos con quality_score ≥ 7.
--               Cierra forense P0-IA-02 (experts en novice = inservibles).
-- Invariante   : INV-EXPERTS-LEARNED — todos los dominios deben tener ≥1
-- Idempotente  : SÍ — guarda por version='470' en migration_history + tag
--               V470_FSB_{id} en ai.decision_rationales.tags
-- BD           : PaverBD
-- Autor        : V470 bootstrap · director Xavier Fontcuberta
-- Fecha        : 2026-05-25
-- ADR refs     : ADR-008 BD Perfecta, bootstrap teacher-student
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
GO

-- =============================================================================
-- BLOQUE 0 — Comprobación mitocondrial (idempotencia global)
-- =============================================================================
-- Nota: GOTO no cruza GO-batch en sqlcmd. La idempotencia se garantiza
-- individualmente en cada bloque con NOT EXISTS / condición antes del DML.
-- Este bloque registra la detección para trazabilidad en el log de salida.
IF EXISTS (
    SELECT 1 FROM dbo.migration_history
    WHERE version = '470' AND success = 1
)
BEGIN
    PRINT '[V470] AVISO: migration_history v470 ya existe (success=1). '
        + 'Todos los bloques siguientes son idempotentes y saldrán en SKIP.';
END
ELSE
BEGIN
    PRINT '[V470] BLOQUE 0 OK — primera ejecución detectada. Iniciando bootstrap.';
END
GO

-- =============================================================================
-- BLOQUE 1 — Tabla temporal: mapping category → domain (datos reales del corpus)
-- =============================================================================
BEGIN TRY
    IF OBJECT_ID('tempdb..#cat_domain_map') IS NOT NULL DROP TABLE #cat_domain_map;

    CREATE TABLE #cat_domain_map (
        category    VARCHAR(60) NOT NULL PRIMARY KEY,
        domain      VARCHAR(50) NOT NULL
    );

    INSERT INTO #cat_domain_map (category, domain)
    SELECT v.category, v.domain
    FROM (VALUES
      ('engineering',                'engineering'),
      ('dies',                       'engineering'),
      ('visi',                       'engineering'),
      ('motor_detail',               'engineering'),
      ('motor_teaching',             'engineering'),
      ('fabrication',                'engineering'),
      ('vision_inspect',             'engineering'),
      ('MC-18_inversion_troquel',    'engineering'),
      ('MC-05_tiempo_mecanizado',    'engineering'),
      ('MC-19_coste_mecanizado',     'engineering'),
      ('MC-14_desviacion_fase_mtm',  'engineering'),
      ('MC-15_coste_fase',           'engineering'),
      ('MC-23_ifc_completo',         'engineering'),
      ('MC-20_trazabilidad',         'engineering'),
      ('MC-17_ciclo_vida_componente','engineering'),
      ('MC-38_controller_summary',   'engineering'),
      ('quality',                    'quality'),
      ('spc',                        'quality'),
      ('8d',                         'quality'),
      ('aql',                        'quality'),
      ('frontend',                   'quality'),
      ('system',                     'quality'),
      ('MC-28_spc_status',           'quality'),
      ('MC-30_automotive_readiness', 'quality'),
      ('MC-31_quality_flags',        'quality'),
      ('MC-29_fmea_risk',            'quality'),
      ('maintenance',                'maintenance'),
      ('spare_parts',                'maintenance'),
      ('mtbf',                       'maintenance'),
      ('MC-16_mtbf_troquel',         'maintenance'),
      ('commercial',                 'financial'),
      ('quotes',                     'financial'),
      ('invoices',                   'financial'),
      ('financial',                  'financial'),
      ('MC-08_rentabilidad_proyecto','financial'),
      ('MC-37_margen_proyecto',      'financial'),
      ('MC-39_rentabilidad_troquel_fin','financial'),
      ('MC-06_coste_total_troquel',  'financial'),
      ('procurement',                'procurement'),
      ('MC-32_supplier_scorecard',   'procurement'),
      ('MC-33_supply_risk',          'procurement'),
      ('rrhh',                       'rrhh'),
      ('hr',                         'rrhh'),
      ('payroll',                    'rrhh'),
      ('MC-24_cet_empleado',         'rrhh'),
      ('MC-04_tarifa_horaria',       'rrhh'),
      ('MC-22_fatiga_operario',      'rrhh'),
      ('MC-02_GCT_precio_hora_empresa','rrhh'),
      ('MC-03_GCT_precio_hora_depto','rrhh'),
      ('MC-01_GCT_precio_hora_grupo','rrhh'),
      ('production',                 'production'),
      ('oee',                        'production'),
      ('MC-09_oee_turno',            'production'),
      ('MC-10_oee_dashboard',        'production'),
      ('MC-12_dashboard_produccion', 'production'),
      ('MC-11_resumen_diario',       'production'),
      ('MC-13_preproduction_gate',   'production'),
      ('MC-21_media_tiempos_fase',   'production'),
      ('MC-07_coste_por_golpe',      'production'),
      ('MC-26_pgo_ranking',          'production'),
      ('MC-25_chr_real',             'production'),
      ('safety',                     'safety'),
      ('iluo',                       'safety'),
      ('iat',                        'safety'),
      ('MC-27_iluo_resumen',         'safety'),
      ('sustainability',             'sustainability'),
      ('esg',                        'sustainability'),
      ('MC-36_esg_scorecard',        'sustainability'),
      ('MC-35_carbono_turno',        'sustainability'),
      ('MC-34_carbono_mensual',      'sustainability')
    ) AS v(category, domain);

    DECLARE @cnt1 INT = (SELECT COUNT(*) FROM #cat_domain_map);
    PRINT '[V470] BLOQUE 1 OK — tabla #cat_domain_map creada (' +
          CAST(@cnt1 AS VARCHAR) + ' mappings).';
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- =============================================================================
-- BLOQUE 2 — Obtener company_id válido (FK NOT NULL en decision_rationales)
-- =============================================================================
BEGIN TRY
    IF OBJECT_ID('tempdb..#v470_ctx') IS NOT NULL DROP TABLE #v470_ctx;
    CREATE TABLE #v470_ctx (company_id UNIQUEIDENTIFIER NOT NULL);

    INSERT INTO #v470_ctx (company_id)
    SELECT TOP 1 id FROM box00_adn.companies WHERE is_active = 1 ORDER BY created_at;

    IF NOT EXISTS (SELECT 1 FROM #v470_ctx)
    BEGIN
        RAISERROR('[V470] FATAL: no existe ninguna company activa en box00_adn.companies. Abortar.', 16, 1);
    END

    DECLARE @cid_print VARCHAR(40) = (SELECT TOP 1 CAST(company_id AS VARCHAR(40)) FROM #v470_ctx);
    PRINT '[V470] BLOQUE 2 OK — company_id capturado: ' + ISNULL(@cid_print, 'NULL');
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 2: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- =============================================================================
-- BLOQUE 3 — INSERT ai.decision_rationales (idempotente por tag V470_FSB_{id})
-- =============================================================================
BEGIN TRY
    DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 company_id FROM #v470_ctx);
    DECLARE @now        DATETIME2        = SYSUTCDATETIME();
    DECLARE @inserted   INT              = 0;
    DECLARE @skipped    INT              = 0;

    -- Categorías sin mapping explícito caen en 'engineering' (fallback)
    -- La idempotencia se garantiza: si tags contiene 'V470_FSB_<id>', se salta
    INSERT INTO ai.decision_rationales (
        id,
        decision_domain,
        decision_type,
        decision_summary,
        rationale_text,
        root_cause,
        contributing_factors,
        entity_type,
        entity_id,
        related_kpis,
        expected_outcome,
        actual_outcome,
        outcome_assessed_at,
        decided_by,
        decided_at,
        confidence_level,
        was_ai_assisted,
        ai_interaction_id,
        tags,
        pillar_id,
        created_at,
        modified_at,
        is_active,
        company_id,
        created_by,
        modified_by
    )
    SELECT
        NEWID()                                                         AS id,
        COALESCE(m.domain, 'engineering')                               AS decision_domain,
        'parameter_change'                                              AS decision_type,
        LEFT(N'[V470 bootstrap] ' + f.category + N': ' +
             LEFT(f.user_input, 300), 500)                              AS decision_summary,
        LEFT(N'FEW_SHOT_BOOTSTRAP v470 | category=' + f.category +
             N' | quality_score=' + CAST(f.quality_score AS NVARCHAR(10)) +
             N' | usage_count=' + CAST(f.usage_count AS NVARCHAR(10)) +
             N' | context_tags=' + COALESCE(f.context_tags, N'NULL') +
             N' | ideal_response_excerpt: ' + LEFT(f.ideal_response, 800), 2000)
                                                                        AS rationale_text,
        N'few_shot corpus seed V470'                                    AS root_cause,
        LEFT(N'category=' + f.category +
             N'; quality_score=' + CAST(f.quality_score AS NVARCHAR(10)), 1000)
                                                                        AS contributing_factors,
        NULL                                                            AS entity_type,
        NULL                                                            AS entity_id,
        NULL                                                            AS related_kpis,
        N'Subir maturity_level de novice a apprentice tras ingesta del corpus curado'
                                                                        AS expected_outcome,
        NULL                                                            AS actual_outcome,
        NULL                                                            AS outcome_assessed_at,
        NULL                                                            AS decided_by,
        @now                                                            AS decided_at,
        CASE
            WHEN f.quality_score >= 4  THEN 'high'
            WHEN f.quality_score >= 2  THEN 'medium'
            ELSE                            'low'
        END                                                             AS confidence_level,
        1                                                               AS was_ai_assisted,
        NULL                                                            AS ai_interaction_id,
        N'V470_FSB_' + CAST(f.id AS NVARCHAR(40))                      AS tags,
        NULL                                                            AS pillar_id,
        @now                                                            AS created_at,
        @now                                                            AS modified_at,
        1                                                               AS is_active,
        @company_id                                                     AS company_id,
        N'V470_bootstrap'                                               AS created_by,
        N'V470_bootstrap'                                               AS modified_by
    FROM ai.few_shot_examples f
    LEFT JOIN #cat_domain_map m ON m.category = f.category
    WHERE f.is_active = 1
      -- idempotencia: no insertar si ya existe rationale con este tag
      AND NOT EXISTS (
          SELECT 1 FROM ai.decision_rationales dr
          WHERE dr.tags = N'V470_FSB_' + CAST(f.id AS NVARCHAR(40))
      );

    SET @inserted = @@ROWCOUNT;
    SET @skipped  = (SELECT COUNT(*) FROM ai.few_shot_examples WHERE is_active=1) - @inserted;

    PRINT '[V470] BLOQUE 3 OK — decision_rationales insertadas: ' +
          CAST(@inserted AS VARCHAR) + ' | saltadas (ya existían): ' + CAST(@skipped AS VARCHAR);
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- =============================================================================
-- BLOQUE 4 — UPDATE ai.model_knowledge_state por dominio
-- =============================================================================
BEGIN TRY
    DECLARE @now2 DATETIME2 = SYSUTCDATETIME();

    -- Idempotencia: calcular total absoluto de rationales bootstrap por dominio
    -- (contando las filas reales en decision_rationales con tag V470_FSB_*)
    -- y SET absoluto en vez de += para que re-ejecuciones no dupliquen.
    UPDATE mks
    SET
        total_rationales_learned = stats.bootstrap_total,
        last_training_at         = @now2,
        maturity_level           = CASE
                                       WHEN stats.bootstrap_total >= 10
                                            AND mks.maturity_level = 'novice'
                                       THEN 'beginner'
                                       ELSE mks.maturity_level
                                   END,
        -- beginner no propone todavía (sube de novice → beginner)
        can_propose_actions      = CASE
                                       WHEN stats.bootstrap_total >= 10
                                            AND mks.maturity_level = 'novice'
                                       THEN 0
                                       ELSE mks.can_propose_actions
                                   END,
        modified_at              = @now2,
        modified_by              = N'V470_bootstrap'
    FROM ai.model_knowledge_state mks
    INNER JOIN (
        SELECT
            dr.decision_domain              AS domain,
            COUNT(*)                        AS bootstrap_total
        FROM ai.decision_rationales dr
        WHERE dr.tags LIKE 'V470_FSB_%'
          AND dr.is_active = 1
        GROUP BY dr.decision_domain
    ) stats ON stats.domain = mks.domain;

    PRINT '[V470] BLOQUE 4 OK — model_knowledge_state actualizado (' +
          CAST(@@ROWCOUNT AS VARCHAR) + ' filas).';
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 4: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- =============================================================================
-- BLOQUE 5 — INSERT ai.learning_feedback positivos (quality_score >= 7)
--            Uno por few_shot con quality_score alto; rationale_id via tag lookup
-- =============================================================================
BEGIN TRY
    DECLARE @now3       DATETIME2 = SYSUTCDATETIME();
    DECLARE @inserted5  INT;

    INSERT INTO ai.learning_feedback (
        id,
        proposal_id,
        rationale_id,
        outcome_type,
        outcome_description,
        measured_kpis,
        actual_saving_eur,
        lesson_learned,
        would_recommend,
        improvement_notes,
        pattern_id,
        pattern_reinforced,
        assessed_by,
        assessed_at,
        is_active,
        created_at,
        created_by,
        modified_at,
        modified_by
    )
    SELECT
        NEWID()                                                         AS id,
        NULL                                                            AS proposal_id,
        -- vincular al rationale recién creado (busca por tag idempotente)
        dr.id                                                           AS rationale_id,
        'success'                                                       AS outcome_type,
        LEFT(N'[V470 positive bootstrap] few_shot cat=' + f.category +
             N' quality=' + CAST(f.quality_score AS NVARCHAR(10)) +
             N' — corpus de alta calidad incorporado al experto dominio ' +
             COALESCE(m.domain,'engineering'), 1000)                    AS outcome_description,
        N'quality_score=' + CAST(f.quality_score AS NVARCHAR(10)) +
        N'; usage_count=' + CAST(f.usage_count AS NVARCHAR(10))        AS measured_kpis,
        NULL                                                            AS actual_saving_eur,
        LEFT(N'Ejemplo de alta calidad (score>=' + CAST(f.quality_score AS NVARCHAR(10)) +
             N') de categoría "' + f.category +
             N'" bootstrapped en dominio ' +
             COALESCE(m.domain,'engineering') +
             N'. Base para futura validación de patrones por el experto.', 1000)
                                                                        AS lesson_learned,
        1                                                               AS would_recommend,
        NULL                                                            AS improvement_notes,
        NULL                                                            AS pattern_id,
        0                                                               AS pattern_reinforced,
        NULL                                                            AS assessed_by,
        @now3                                                           AS assessed_at,
        1                                                               AS is_active,
        @now3                                                           AS created_at,
        N'V470_bootstrap'                                               AS created_by,
        @now3                                                           AS modified_at,
        N'V470_bootstrap'                                               AS modified_by
    FROM ai.few_shot_examples f
    LEFT JOIN #cat_domain_map m ON m.category = f.category
    -- vinculamos al rationale creado en bloque 3 (o existente si ya corrió)
    INNER JOIN ai.decision_rationales dr
           ON dr.tags = N'V470_FSB_' + CAST(f.id AS NVARCHAR(40))
    WHERE f.is_active = 1
      AND f.quality_score >= 7
      -- idempotencia: no insertar si ya existe un feedback con la misma rationale_id y source
      AND NOT EXISTS (
          SELECT 1 FROM ai.learning_feedback lf
          WHERE lf.rationale_id = dr.id
      );

    SET @inserted5 = @@ROWCOUNT;
    PRINT '[V470] BLOQUE 5 OK — learning_feedback positivos insertados: ' +
          CAST(@inserted5 AS VARCHAR);
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 5: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- =============================================================================
-- BLOQUE 6 — Invariante INV-EXPERTS-LEARNED
-- =============================================================================
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-EXPERTS-LEARNED'
    )
    BEGIN
        INSERT INTO dbo.business_invariants (
            id,
            code,
            name,
            description,
            category,
            ers_section,
            biblia_reference,
            enforcement_mechanism,
            verification_query,
            violation_severity,
            is_active,
            created_at
        )
        VALUES (
            NEWID(),
            'INV-EXPERTS-LEARNED',
            N'Todos los expertos han aprendido ≥1 rationale',
            N'Cada dominio de ai.model_knowledge_state debe tener total_rationales_learned > 0. '
          + N'Un experto con 0 rationales es inservible para proponer acciones (forense P0-IA-02).',
            'operations',
            NULL,
            N'ADR-008 BD Perfecta; bootstrap teacher-student V470',
            N'V470_bootstrap INSERT rationales; nightly CI scanner; alert si COUNT > 0',
            N'SELECT COUNT(*) FROM ai.model_knowledge_state WHERE total_rationales_learned = 0',
            'high',
            1,
            SYSUTCDATETIME()
        );
        PRINT '[V470] BLOQUE 6 OK — INV-EXPERTS-LEARNED insertada.';
    END
    ELSE
    BEGIN
        PRINT '[V470] BLOQUE 6 SKIP — INV-EXPERTS-LEARNED ya existe.';
    END
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 6: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- =============================================================================
-- BLOQUE 7 — migration_history (idempotente)
-- =============================================================================
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '470')
    BEGIN
        INSERT INTO dbo.migration_history (
            version,
            script_name,
            checksum,
            applied_by,
            applied_at,
            success,
            error_message,
            created_at,
            created_by
        )
        VALUES (
            '470',
            'V470_bootstrap_experts_maduration.sql',
            CONVERT(VARCHAR(64),
                HASHBYTES('SHA2_256',
                    N'V470_bootstrap_experts_maduration_2026-05-25'),
                2),
            SYSTEM_USER,
            SYSUTCDATETIME(),
            1,
            NULL,
            SYSUTCDATETIME(),
            N'V470_bootstrap'
        );
        PRINT '[V470] BLOQUE 7 OK — migration_history v470 registrada.';
    END
    ELSE
    BEGIN
        PRINT '[V470] BLOQUE 7 SKIP — migration_history v470 ya existe.';
    END
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 7: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- =============================================================================
-- BLOQUE 8 — POST-FLIGHT 8 CAPAS
-- =============================================================================
BEGIN TRY
    PRINT '=== POST-FLIGHT V470 ===';

    -- Capa 1: Rationales nuevas por dominio
    PRINT '--- [C1] Rationales bootstrap por dominio ---';
    SELECT
        decision_domain    AS domain,
        COUNT(*)           AS rationales_bootstrap
    FROM ai.decision_rationales
    WHERE tags LIKE 'V470_FSB_%'
    GROUP BY decision_domain
    ORDER BY rationales_bootstrap DESC;

    -- Capa 2: Estado final model_knowledge_state
    PRINT '--- [C2] Estado model_knowledge_state post-V470 ---';
    SELECT
        domain,
        maturity_level,
        total_rationales_learned,
        can_propose_actions,
        last_training_at
    FROM ai.model_knowledge_state
    ORDER BY total_rationales_learned DESC;

    -- Capa 3: Dominios que subieron maturity (ahora beginner o superior)
    PRINT '--- [C3] Dominios subidos a beginner o superior ---';
    SELECT
        domain,
        maturity_level,
        total_rationales_learned
    FROM ai.model_knowledge_state
    WHERE maturity_level <> 'novice'
    ORDER BY domain;

    -- Capa 4: Sample 3 rationales bootstrap
    PRINT '--- [C4] Sample 3 rationales bootstrap ---';
    SELECT TOP 3
        id,
        decision_domain,
        LEFT(decision_summary, 80) AS summary_excerpt,
        confidence_level,
        created_at
    FROM ai.decision_rationales
    WHERE tags LIKE 'V470_FSB_%'
    ORDER BY created_at DESC;

    -- Capa 5: learning_feedback positivos insertados
    PRINT '--- [C5] learning_feedback positivos (quality_score>=7) ---';
    SELECT COUNT(*) AS lf_positive_bootstrap
    FROM ai.learning_feedback
    WHERE created_by = 'V470_bootstrap';

    -- Capa 6: INV-EXPERTS-LEARNED verificación
    PRINT '--- [C6] INV-EXPERTS-LEARNED — dominios con 0 rationales ---';
    SELECT COUNT(*) AS domains_with_zero_rationales
    FROM ai.model_knowledge_state
    WHERE total_rationales_learned = 0;

    -- Capa 7: migration_history check
    PRINT '--- [C7] migration_history v470 ---';
    SELECT id, version, script_name, applied_by, applied_at, success
    FROM dbo.migration_history
    WHERE version = '470';

    -- Capa 8: Total rationales en BD ahora
    PRINT '--- [C8] Total rationales en ai.decision_rationales ---';
    SELECT COUNT(*) AS total_rationales_all FROM ai.decision_rationales WHERE is_active=1;

    PRINT '[V470] POST-FLIGHT COMPLETO OK.';
END TRY
BEGIN CATCH
    PRINT '[V470] ERROR BLOQUE 8 POST-FLIGHT: ' + ERROR_MESSAGE();
    -- Post-flight no bloquea; sólo informa
END CATCH
GO

PRINT '[V470] Migración V470 finalizada.';
GO
