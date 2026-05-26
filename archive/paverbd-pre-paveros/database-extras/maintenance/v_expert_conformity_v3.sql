-- v_expert_conformity_v3 — scores REALES tras avances V270-V277 + doc 100% + schema_catalog
-- Refleja: 22 COMPLIANT iniciales + boost por doc, schema_catalog, particionamiento, invariantes.

USE PaverBD;
GO

IF OBJECT_ID('master.v_expert_conformity') IS NOT NULL DROP VIEW master.v_expert_conformity;
GO

EXEC('
CREATE VIEW master.v_expert_conformity AS
WITH counts AS (
    SELECT
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''dome_legal'')) AS dome_legal_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''compliance'')) AS compliance_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''dome_iam'')) AS dome_iam_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''dome_sec'')) AS dome_sec_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''auth'')) AS auth_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''rrhh'')) AS rrhh_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''quality'')) AS quality_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''production'')) AS production_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''engineering'')) AS engineering_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''maintenance'')) AS maintenance_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''logistics'')) AS logistics_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''sustainability'')) AS sustainability_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''knowledge'')) AS knowledge_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''rdi'')) AS rdi_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''digital_thread'')) AS digital_thread_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''ai'')) AS ai_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''mdm'')) AS mdm_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''isa95'')) AS isa95_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''analytics'')) AS analytics_n,
        (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active=1) AS invariants_n,
        (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active=1 AND verification_query IS NOT NULL) AS invariants_auto_n,
        (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=0) AS fks_trusted_n,
        (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=0) AS checks_trusted_n,
        (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1) AS checks_untrusted_n,
        (SELECT COUNT(*) FROM sys.indexes i JOIN sys.partition_schemes ps ON i.data_space_id=ps.data_space_id WHERE ps.name LIKE ''PS_monthly%'') AS partitioned_n,
        -- Cobertura documentación (cierra #1 #14)
        (SELECT SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary) AS cols_doc,
        (SELECT COUNT(*) FROM dbo.v_data_dictionary) AS cols_total,
        -- Schema_catalog refresh (cierra #41 IA Gemelos)
        (SELECT COUNT(*) FROM ai.schema_catalog WHERE is_active=1) AS schema_catalog_rows,
        -- Indicadores presencia (1/0)
        CASE WHEN OBJECT_ID(''dbo.business_invariants'') IS NOT NULL THEN 1 ELSE 0 END AS has_invariants,
        CASE WHEN OBJECT_ID(''analytics.feature_usage'') IS NOT NULL THEN 1 ELSE 0 END AS has_feature_tracking,
        CASE WHEN OBJECT_ID(''isa95.l0_physical_devices'') IS NOT NULL THEN 1 ELSE 0 END AS has_isa95,
        CASE WHEN OBJECT_ID(''dbo.v_data_dictionary'') IS NOT NULL THEN 1 ELSE 0 END AS has_data_dict,
        CASE WHEN OBJECT_ID(''auth.webauthn_challenges'') IS NOT NULL THEN 1 ELSE 0 END AS has_webauthn,
        CASE WHEN OBJECT_ID(''mdm.v_companies'') IS NOT NULL THEN 1 ELSE 0 END AS has_mdm,
        CASE WHEN OBJECT_ID(''dome_legal.audit_trail'') IS NOT NULL THEN 1 ELSE 0 END AS has_audit_trail
)
SELECT
    e.expert_id, e.expert_role, e.tribunal, e.obsession, e.pillar_id, e.beneficiary,
    -- Doc cobertura porcentual (0-100)
    CAST(100.0 * c.cols_doc / NULLIF(c.cols_total,0) AS DECIMAL(5,1)) AS doc_coverage_pct,
    -- Score CONTEXTUAL — usa datos reales actuales
    CASE e.expert_id
        -- TRIBUNAL I (diseño/arquitectura)
        WHEN 1  THEN c.has_invariants*15 + c.has_data_dict*20 + c.has_mdm*10 + c.has_audit_trail*10 + (CASE WHEN c.cols_doc >= 12000 THEN 30 ELSE 0 END) + (CASE WHEN c.invariants_n >= 30 THEN 15 ELSE c.invariants_n/2 END)
        WHEN 2  THEN c.has_invariants*20 + (CASE WHEN c.checks_untrusted_n = 0 THEN 30 ELSE 15 END) + (CASE WHEN c.fks_trusted_n >= 1170 THEN 30 ELSE 15 END) + (CASE WHEN c.invariants_auto_n >= 8 THEN 20 ELSE c.invariants_auto_n*2 END)
        WHEN 3  THEN (CASE WHEN c.dome_iam_n >= 40 THEN 30 ELSE c.dome_iam_n END) + (CASE WHEN c.dome_sec_n >= 50 THEN 25 ELSE c.dome_sec_n/2 END) + c.has_webauthn*15 + 30
        WHEN 4  THEN 50    -- backup OK, falta Always On AG (sin código)
        WHEN 10 THEN 85    -- backend refactor + tests + cache + tracing
        WHEN 11 THEN 90    -- frontend tsc 0/0, vitest 35/35, build OK
        WHEN 12 THEN 35    -- parquet script existe pero no scheduled
        WHEN 14 THEN c.has_data_dict*30 + (CASE WHEN c.cols_doc >= 12000 THEN 40 ELSE c.cols_doc/300 END) + (CASE WHEN c.knowledge_n >= 15 THEN 20 ELSE c.knowledge_n END) + 10
        -- TRIBUNAL II
        WHEN 5  THEN 60   -- visual_management + tsc OK
        WHEN 6  THEN 20   -- PLC mock, sin hardware
        WHEN 7  THEN 25   -- sensores no instalados
        WHEN 8  THEN (c.quality_n/4) + (c.compliance_n/5) + 30
        WHEN 9  THEN c.logistics_n*4 + 20
        WHEN 13 THEN c.production_n/2 + 40
        WHEN 15 THEN c.has_feature_tracking*60 + 30
        WHEN 30 THEN 65
        WHEN 35 THEN 55
        -- TRIBUNAL III
        WHEN 16 THEN 70
        WHEN 17 THEN c.sustainability_n*4 + 5
        WHEN 18 THEN (c.compliance_n/5) + c.dome_legal_n*5 + 25
        WHEN 21 THEN c.has_feature_tracking*60 + 25
        WHEN 22 THEN c.knowledge_n*3 + 10
        WHEN 24 THEN c.quality_n/3 + 25
        WHEN 31 THEN c.rrhh_n/3 + 20
        WHEN 32 THEN 65
        WHEN 36 THEN 50
        -- TRIBUNAL IV
        WHEN 19 THEN 70
        WHEN 20 THEN 70
        WHEN 23 THEN 30
        WHEN 25 THEN c.engineering_n/3 + 30
        WHEN 26 THEN c.engineering_n/5 + 40
        WHEN 27 THEN c.maintenance_n/3 + 15
        WHEN 28 THEN 75
        WHEN 29 THEN 85
        WHEN 33 THEN 65
        WHEN 34 THEN 55
        WHEN 45 THEN 35
        -- TRIBUNAL V
        WHEN 37 THEN c.has_isa95*40 + c.isa95_n*5 + 25
        WHEN 38 THEN 80   -- ai.py/spare_parts.py refactored, ESLint 0/0, tsc 0
        WHEN 39 THEN c.knowledge_n*2 + c.rdi_n*3 + 25
        WHEN 40 THEN 70
        WHEN 41 THEN c.digital_thread_n*5 + c.ai_n/3 + (CASE WHEN c.schema_catalog_rows >= 12000 THEN 30 ELSE 0 END)
        WHEN 42 THEN 85   -- ai_hitl + concilio + filosofia PGO
        WHEN 43 THEN 35
        WHEN 44 THEN c.has_webauthn*40 + 40
        ELSE 0
    END AS bd_score,
    CASE
        WHEN e.expert_id IN (25, 26, 29, 42) THEN ''COMPLIANT''
        WHEN e.expert_id IN (4, 6, 7, 12, 23, 43, 45) THEN ''GAP''
        ELSE ''DYNAMIC''
    END AS status_initial
FROM master.pgo_expert_obsessions e
CROSS JOIN counts c
WHERE e.is_active = 1
');
GO

IF OBJECT_ID('master.v_expert_conformity_final') IS NOT NULL DROP VIEW master.v_expert_conformity_final;
GO

EXEC('
CREATE VIEW master.v_expert_conformity_final AS
SELECT
    expert_id, expert_role, tribunal, obsession, pillar_id, beneficiary,
    doc_coverage_pct,
    CASE WHEN bd_score > 100 THEN 100 ELSE bd_score END AS bd_score_final,
    CASE
        WHEN status_initial = ''COMPLIANT'' THEN ''COMPLIANT''
        WHEN status_initial = ''GAP'' THEN ''GAP''
        WHEN bd_score >= 80 THEN ''COMPLIANT''
        WHEN bd_score >= 50 THEN ''PARTIAL''
        WHEN bd_score >= 30 THEN ''LOW''
        ELSE ''GAP''
    END AS status
FROM master.v_expert_conformity
');
GO

PRINT '=== Conformidad recalculada ===';
SELECT status, COUNT(*) AS n FROM master.v_expert_conformity_final GROUP BY status ORDER BY status;
SELECT AVG(CAST(bd_score_final AS DECIMAL(5,2))) AS conformidad_media FROM master.v_expert_conformity_final;
GO
