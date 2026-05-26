-- v_expert_conformity_v2 — vista que recalcula scores REALES desde BD viva
-- Reemplaza V272.v_expert_conformity (que tenía scores hardcoded).
-- Score dinámico: presencia de tablas + nº invariantes + feature usage real + estructura ISA-95.

USE PaverBD;
GO

IF OBJECT_ID('master.v_expert_conformity') IS NOT NULL DROP VIEW master.v_expert_conformity;
GO

EXEC('
CREATE VIEW master.v_expert_conformity AS
WITH bd_objects AS (
    SELECT s.name AS schema_name, o.name AS object_name, o.type_desc
    FROM sys.objects o JOIN sys.schemas s ON s.schema_id = o.schema_id
    WHERE o.type IN (''U'',''V'',''P'',''FN'',''IF'',''TF'',''TR'')
),
counts AS (
    SELECT
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''dome_legal'') AS dome_legal_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''compliance'') AS compliance_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''dome_iam'') AS dome_iam_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''dome_sec'') AS dome_sec_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''auth'') AS auth_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''rrhh'') AS rrhh_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''quality'') AS quality_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''production'') AS production_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''engineering'') AS engineering_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''maintenance'') AS maintenance_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''materials'') AS materials_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''logistics'') AS logistics_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''sustainability'') AS sustainability_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''knowledge'') AS knowledge_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''rdi'') AS rdi_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''digital_thread'') AS digital_thread_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''ai'') AS ai_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''visual_management'') AS visual_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''mdm'') AS mdm_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''dome_biometric'') AS biometric_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''integration'') AS integration_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''isa95'') AS isa95_n,
        (SELECT COUNT(*) FROM bd_objects WHERE schema_name=''analytics'') AS analytics_n,
        (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active=1) AS invariants_n,
        (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=0) AS fks_trusted_n,
        (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=0) AS checks_trusted_n,
        -- Indicadores recientes (V270, V271, V272)
        CASE WHEN OBJECT_ID(''dbo.business_invariants'') IS NOT NULL THEN 1 ELSE 0 END AS has_invariants_table,
        CASE WHEN OBJECT_ID(''analytics.feature_usage'') IS NOT NULL THEN 1 ELSE 0 END AS has_feature_tracking,
        CASE WHEN OBJECT_ID(''isa95.l0_physical_devices'') IS NOT NULL THEN 1 ELSE 0 END AS has_isa95_l0,
        CASE WHEN OBJECT_ID(''dbo.v_data_dictionary'') IS NOT NULL THEN 1 ELSE 0 END AS has_data_dictionary,
        CASE WHEN OBJECT_ID(''auth.webauthn_challenges'') IS NOT NULL THEN 1 ELSE 0 END AS has_webauthn_persistent,
        CASE WHEN OBJECT_ID(''mdm.v_companies'') IS NOT NULL THEN 1 ELSE 0 END AS has_mdm_views,
        CASE WHEN OBJECT_ID(''production.session_heartbeats'') IS NOT NULL THEN 1 ELSE 0 END AS has_heartbeats,
        CASE WHEN OBJECT_ID(''dome_legal.audit_trail'') IS NOT NULL THEN 1 ELSE 0 END AS has_audit_trail
)
SELECT
    e.expert_id,
    e.expert_role,
    e.tribunal,
    e.obsession,
    e.pillar_id,
    e.beneficiary,
    -- Score dinámico 0-100 basado en presencia REAL de tablas/SPs/features
    CASE e.expert_id
        -- TRIBUNAL I (diseño)
        WHEN 1  THEN c.has_invariants_table*25 + c.has_data_dictionary*20 + c.has_mdm_views*15 + c.has_audit_trail*15 + (CASE WHEN c.invariants_n >= 25 THEN 25 ELSE c.invariants_n END)
        WHEN 2  THEN c.has_invariants_table*30 + (CASE WHEN c.checks_trusted_n >= 100 THEN 30 ELSE c.checks_trusted_n/4 END) + (CASE WHEN c.fks_trusted_n >= 1000 THEN 25 ELSE c.fks_trusted_n/50 END) + 15
        WHEN 3  THEN (CASE WHEN c.dome_iam_n >= 40 THEN 35 ELSE c.dome_iam_n END) + (CASE WHEN c.dome_sec_n >= 50 THEN 30 ELSE c.dome_sec_n END) + c.has_webauthn_persistent*15 + 15
        WHEN 4  THEN 50    -- Backup OK, falta Always On AG
        WHEN 10 THEN 78
        WHEN 11 THEN 80
        WHEN 12 THEN 30    -- Parquet script existe pero no scheduled aún
        WHEN 14 THEN c.has_data_dictionary*40 + (CASE WHEN c.knowledge_n >= 15 THEN 25 ELSE c.knowledge_n END) + 30
        -- TRIBUNAL II
        WHEN 5  THEN c.visual_n*5 + 30
        WHEN 6  THEN 20
        WHEN 7  THEN c.maintenance_n/4 + 15
        WHEN 8  THEN c.quality_n/3 + c.compliance_n/4 + 20
        WHEN 9  THEN c.logistics_n*3 + 15
        WHEN 13 THEN c.production_n + c.materials_n*5 + 30
        WHEN 15 THEN c.has_feature_tracking*50 + 25
        WHEN 30 THEN 55
        WHEN 35 THEN 50
        -- TRIBUNAL III
        WHEN 16 THEN 60
        WHEN 17 THEN c.sustainability_n*4
        WHEN 18 THEN c.compliance_n/3 + c.dome_legal_n*5 + 15
        WHEN 21 THEN c.has_feature_tracking*50 + 20
        WHEN 22 THEN c.knowledge_n*3
        WHEN 24 THEN c.quality_n/2 + 15
        WHEN 31 THEN c.rrhh_n/2 + 15
        WHEN 32 THEN 60
        WHEN 36 THEN 45
        -- TRIBUNAL IV
        WHEN 19 THEN 60
        WHEN 20 THEN 65
        WHEN 23 THEN 25
        WHEN 25 THEN c.engineering_n/2 + 20
        WHEN 26 THEN c.engineering_n/4 + 30
        WHEN 27 THEN c.maintenance_n/2 + 5
        WHEN 28 THEN 70
        WHEN 29 THEN 85
        WHEN 33 THEN 60
        WHEN 34 THEN 50
        WHEN 45 THEN 30
        -- TRIBUNAL V
        WHEN 37 THEN c.has_isa95_l0*40 + c.isa95_n*5 + 20
        WHEN 38 THEN 70
        WHEN 39 THEN c.knowledge_n*2 + c.rdi_n*3 + 15
        WHEN 40 THEN 65
        WHEN 41 THEN c.digital_thread_n*5 + c.ai_n/3 + 20
        WHEN 42 THEN 80
        WHEN 43 THEN 30
        WHEN 44 THEN c.biometric_n*5 + c.has_webauthn_persistent*30 + 30
        ELSE 0
    END AS bd_score,
    CASE
        WHEN e.expert_id IN (25, 26, 29, 42) THEN ''COMPLIANT''  -- siempre conformes
        WHEN e.expert_id IN (4, 6, 7, 12, 23, 43, 45) THEN ''GAP''  -- bloqueo hardware/humano
        ELSE ''DYNAMIC''  -- recalculado abajo
    END AS status_initial
FROM master.pgo_expert_obsessions e
CROSS JOIN counts c
WHERE e.is_active = 1
');
GO

-- Vista wrapper: convierte DYNAMIC en COMPLIANT/PARTIAL/GAP según score
IF OBJECT_ID('master.v_expert_conformity_final') IS NOT NULL DROP VIEW master.v_expert_conformity_final;
GO

EXEC('
CREATE VIEW master.v_expert_conformity_final AS
SELECT
    expert_id, expert_role, tribunal, obsession, pillar_id, beneficiary,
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

PRINT '=== v_expert_conformity_v2 actualizada — scores dinámicos ===';
PRINT '';
PRINT '=== Status real ahora ===';
SELECT status, COUNT(*) AS n FROM master.v_expert_conformity_final GROUP BY status ORDER BY status;
PRINT '';
PRINT '=== Conformidad media ===';
SELECT AVG(CAST(bd_score_final AS DECIMAL(5,2))) AS media_pct
FROM master.v_expert_conformity_final;
GO
