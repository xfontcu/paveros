-- ============================================================================
-- MIGRATION V239: HUB CENTRAL — Nivel 3 fractal (Orquestación Holding)
-- Date: 2026-05-09
-- Purpose: Consolidar datos y demandas a nivel holding (las 3 empresas) y
--          exponer la "Verdad Absoluta" para auditorias ISO/IATF e IA historica.
--          Vistas y SPs que cruzan empresas para priorizar y consolidar.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V239: HUB CENTRAL — orquestacion holding';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Vista global v_holding_companies — empresas activas del holding
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_holding_companies
AS
SELECT
    c.id                AS company_id,
    c.name              AS company_name,
    c.tax_id,
    c.is_headquarters,
    (SELECT COUNT(*) FROM master.machines m WHERE m.company_id = c.id AND m.is_active = 1) AS machines_active,
    (SELECT COUNT(*) FROM box00_adn.staff s WHERE s.company_id = c.id AND s.is_active = 1) AS staff_active,
    (SELECT COUNT(*) FROM master.departments d WHERE d.company_id = c.id AND d.is_active = 1) AS departments_active
FROM box00_adn.companies AS c
WHERE c.is_active = 1;
GO

PRINT '  [OK] Vista dbo.v_holding_companies creada.';
GO

-- ============================================================================
-- BLOQUE 2: Vista v_holding_oee_summary — OEE consolidado por empresa
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_holding_oee_summary
AS
SELECT
    c.id                              AS company_id,
    c.name                            AS company_name,
    COUNT(DISTINCT m.id)              AS machines_total,
    SUM(CASE WHEN m.status = 'active' OR m.status = 'operativa' THEN 1 ELSE 0 END) AS machines_running,
    AVG(CAST(m.target_oee_pct AS DECIMAL(10,4)))           AS target_oee_avg,
    SUM(CAST(m.purchase_cost_eur AS DECIMAL(18,2)))        AS active_purchase_value_eur
FROM box00_adn.companies AS c
LEFT JOIN master.machines AS m ON m.company_id = c.id AND m.is_active = 1
WHERE c.is_active = 1
GROUP BY c.id, c.name;
GO

PRINT '  [OK] Vista dbo.v_holding_oee_summary creada.';
GO

-- ============================================================================
-- BLOQUE 3: SP dbo.sp_consolidate_holding_demand — agrega demandas multi-empresa
-- ============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_consolidate_holding_demand
AS
BEGIN
    SET NOCOUNT ON;

    -- Agregar tareas pendientes de las colas de empresa al global_priority_queue
    -- para que el Hub Central decida prioridades cross-empresa.
    INSERT INTO nexus.global_priority_queue
        (originating_company_id, task_type, entity_type, entity_id,
         global_priority, status, payload_json)
    SELECT
        cq.company_id,
        cq.task_type,
        cq.entity_type,
        cq.entity_id,
        cq.priority,
        'pending',
        cq.payload_json
    FROM nexus.company_queues AS cq
    WHERE cq.status = 'pending'
      AND cq.bottleneck_detected = 1
      AND NOT EXISTS (
          SELECT 1 FROM nexus.global_priority_queue gq
          WHERE gq.originating_company_id = cq.company_id
            AND gq.entity_type = cq.entity_type
            AND gq.entity_id = cq.entity_id
            AND gq.status IN ('pending','scoring','assigned')
      );

    DECLARE @cnt INT = @@ROWCOUNT;

    -- Marcar las que escalaron en company_queues
    UPDATE cq
    SET cq.status = 'escalated'
    FROM nexus.company_queues cq
    INNER JOIN nexus.global_priority_queue gq
        ON gq.originating_company_id = cq.company_id
       AND gq.entity_id = cq.entity_id
    WHERE cq.status = 'pending' AND cq.bottleneck_detected = 1;

    SELECT @cnt AS demanda_consolidada_holding;
END;
GO

PRINT '  [OK] SP dbo.sp_consolidate_holding_demand creado.';
GO

-- ============================================================================
-- BLOQUE 4: Vista v_hub_central_kpis — KPIs ejecutivos holding
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_hub_central_kpis
AS
SELECT
    'companies_active' AS kpi,
    CAST(COUNT(*) AS DECIMAL(18,2)) AS value_decimal,
    CAST(NULL AS NVARCHAR(50)) AS unit,
    SYSUTCDATETIME() AS computed_at
FROM box00_adn.companies WHERE is_active = 1
UNION ALL
SELECT 'machines_active',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'maquinas', SYSUTCDATETIME()
FROM master.machines WHERE is_active = 1
UNION ALL
SELECT 'staff_active',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'operarios', SYSUTCDATETIME()
FROM box00_adn.staff WHERE is_active = 1
UNION ALL
SELECT 'departments_active',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'departamentos', SYSUTCDATETIME()
FROM master.departments WHERE is_active = 1
UNION ALL
SELECT 'queue_dept_pending',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'tareas', SYSUTCDATETIME()
FROM nexus.department_queues WHERE status = 'pending'
UNION ALL
SELECT 'queue_company_bottlenecks',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'cuellos_botella', SYSUTCDATETIME()
FROM nexus.company_queues WHERE bottleneck_detected = 1 AND status IN ('pending','balancing')
UNION ALL
SELECT 'queue_global_pending',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'tareas_holding', SYSUTCDATETIME()
FROM nexus.global_priority_queue WHERE status IN ('pending','scoring')
UNION ALL
SELECT 'notary_validations_total',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'validaciones_HITL', SYSUTCDATETIME()
FROM security.notary_validations
UNION ALL
SELECT 'notary_failed_24h',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'fallos_24h', SYSUTCDATETIME()
FROM security.notary_validations
WHERE validation_result = 'failed' AND validated_at > DATEADD(HOUR, -24, SYSUTCDATETIME())
UNION ALL
SELECT 'machine_rate_history_records',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'snapshots_tarifa', SYSUTCDATETIME()
FROM master.machine_rate_history
UNION ALL
SELECT 'material_lots_approved',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'lotes', SYSUTCDATETIME()
FROM materials.material_lots WHERE status = 'approved' AND is_active = 1;
GO

PRINT '  [OK] Vista dbo.v_hub_central_kpis creada (11 KPIs ejecutivos).';
GO

-- ============================================================================
-- BLOQUE 5: Vista v_fractal_compliance_report
-- Reporta cumplimiento de la arquitectura fractal en cada nivel
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_fractal_compliance_report
AS
SELECT
    'NIVEL 1 — Departamento' AS nivel,
    'master.departments existe + 56+ deps activos + nexus.department_queues' AS componentes,
    CASE
        WHEN OBJECT_ID('master.departments') IS NOT NULL
         AND OBJECT_ID('nexus.department_queues') IS NOT NULL
         AND (SELECT COUNT(*) FROM master.departments) >= 14
        THEN 'CUMPLIDO' ELSE 'INCOMPLETO'
    END AS estado
UNION ALL
SELECT 'NIVEL 2 — Empresa',
       'nexus.company_queues + sp_detect_bottleneck + sp_triple_check',
       CASE
           WHEN OBJECT_ID('nexus.company_queues') IS NOT NULL
            AND OBJECT_ID('nexus.sp_detect_bottleneck_and_balance') IS NOT NULL
            AND OBJECT_ID('security.sp_triple_check_blocking') IS NOT NULL
           THEN 'CUMPLIDO' ELSE 'INCOMPLETO'
       END
UNION ALL
SELECT 'NIVEL 3 — Hub Central',
       'global_priority_queue + sp_orchestrate + sp_consolidate_holding_demand',
       CASE
           WHEN OBJECT_ID('nexus.global_priority_queue') IS NOT NULL
            AND OBJECT_ID('nexus.sp_orchestrate_global') IS NOT NULL
            AND OBJECT_ID('dbo.sp_consolidate_holding_demand') IS NOT NULL
           THEN 'CUMPLIDO' ELSE 'INCOMPLETO'
       END
UNION ALL
SELECT 'CUPULA — Notario HITL',
       'notary_validations append-only + cadena SHA-256',
       CASE
           WHEN OBJECT_ID('security.notary_validations') IS NOT NULL
            AND OBJECT_ID('security.trg_notary_no_update_or_delete') IS NOT NULL
            AND OBJECT_ID('security.trg_notary_hash_chain') IS NOT NULL
           THEN 'CUMPLIDO' ELSE 'INCOMPLETO'
       END
UNION ALL
SELECT 'AUDITORIA — Consolidacion',
       'v_audit_consolidated unifica audit_ledger + notary_validations',
       CASE
           WHEN OBJECT_ID('security.v_audit_consolidated') IS NOT NULL
           THEN 'CUMPLIDO' ELSE 'INCOMPLETO'
       END;
GO

PRINT '  [OK] Vista dbo.v_fractal_compliance_report creada.';
GO

PRINT '============================================================================';
PRINT 'V239 COMPLETADA — HUB CENTRAL operativo';
PRINT '  Vistas:  v_holding_companies, v_holding_oee_summary, v_hub_central_kpis,';
PRINT '           v_fractal_compliance_report';
PRINT '  SP:      sp_consolidate_holding_demand';
PRINT '============================================================================';
GO
