-- ============================================================================
-- V260: Documentación teórica — diccionario datos + flujos + ER conceptual
-- Date: 2026-05-10
-- Crea estructuras de auto-documentacion en la BD que pueden generar
-- diccionarios, mapas, y flujos de negocio en tiempo real.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'V260: Documentacion teorica';
PRINT '============================================================================';
GO

-- ============================================================================
-- VISTA 1: Diccionario de datos auto-generado
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_data_dictionary
AS
SELECT
    s.name + N'.' + t.name              AS table_full_name,
    c.column_id                         AS pos,
    c.name                              AS column_name,
    ty.name                             AS data_type,
    CASE
        WHEN ty.name IN ('nvarchar','varchar','char','nchar') AND c.max_length > 0
            THEN CONCAT(ty.name, N'(', CAST(c.max_length / CASE WHEN ty.name LIKE 'n%' THEN 2 ELSE 1 END AS NVARCHAR(10)), N')')
        WHEN ty.name = 'decimal'
            THEN CONCAT(N'decimal(', c.precision, N',', c.scale, N')')
        ELSE ty.name
    END                                 AS type_display,
    c.is_nullable                       AS nullable,
    c.is_computed                       AS computed,
    OBJECT_DEFINITION(c.default_object_id) AS default_value,
    -- Es PK?
    (SELECT COUNT(*) FROM sys.index_columns ic
     INNER JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
     WHERE ic.object_id = c.object_id AND ic.column_id = c.column_id AND i.is_primary_key = 1) AS is_pk,
    -- Es FK?
    (SELECT COUNT(*) FROM sys.foreign_key_columns fkc
     WHERE fkc.parent_object_id = c.object_id AND fkc.parent_column_id = c.column_id) AS is_fk,
    -- Tipo de FK
    (SELECT TOP 1 OBJECT_SCHEMA_NAME(fkc.referenced_object_id) + N'.' + OBJECT_NAME(fkc.referenced_object_id) + N'(' + cc.name + N')'
     FROM sys.foreign_key_columns fkc
     INNER JOIN sys.columns cc ON cc.object_id = fkc.referenced_object_id AND cc.column_id = fkc.referenced_column_id
     WHERE fkc.parent_object_id = c.object_id AND fkc.parent_column_id = c.column_id) AS fk_target
FROM sys.columns c
INNER JOIN sys.tables t ON t.object_id = c.object_id
INNER JOIN sys.schemas s ON s.schema_id = t.schema_id
INNER JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE s.name NOT IN ('sys','INFORMATION_SCHEMA');
GO

PRINT 'v_data_dictionary creada';
GO

-- ============================================================================
-- VISTA 2: Mapa de objetos por dominio fractal
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_objects_by_fractal_layer
AS
SELECT
    s.name AS schema_name,
    o.type_desc AS object_type,
    o.name AS object_name,
    CASE s.name
        WHEN 'master' THEN 'Nivel Holding (maestros globales)'
        WHEN 'box00_adn' THEN 'Nivel Holding (identidades + empresas)'
        WHEN 'nexus' THEN 'Capa Nexus (3 niveles: dept/company/holding)'
        WHEN 'security' THEN 'Cupula Cuantica Global (notario + biometria + GDPR)'
        WHEN 'visual_management' THEN 'Cupula Cuantica Departamental (LED + Andon)'
        WHEN 'telemetry' THEN 'Cupula Cuantica Departamental (IoT filter)'
        WHEN 'edge_ai' THEN 'Edge AI parada <50ms'
        WHEN 'production' THEN 'Nivel Empresa - Produccion'
        WHEN 'maintenance' THEN 'Nivel Empresa - Mantenimiento (GMAO)'
        WHEN 'engineering' THEN 'Nivel Empresa/Hub - Ingenieria + matriceria'
        WHEN 'quality' THEN 'Nivel Empresa - Calidad (SPC, NCs, gates)'
        WHEN 'commercial' THEN 'Nivel Empresa - Comercial + GeSim subcontratacion'
        WHEN 'materials' THEN 'Nivel Empresa - Trazabilidad material'
        WHEN 'rrhh' THEN 'Nivel Empresa - RRHH + ILUO'
        WHEN 'ai' THEN 'Cerebro IA HITL (sugerencias + revisiones)'
        WHEN 'audit' THEN 'Audit ledger consolidado'
        WHEN 'compliance' THEN 'Compliance GDPR + IATF + ISO'
        WHEN 'fiscal' THEN 'Nivel Empresa - Fiscal'
        WHEN 'banking' THEN 'Nivel Empresa - Banca'
        WHEN 'accounting' THEN 'Nivel Empresa - Contabilidad'
        WHEN 'logistics' THEN 'Nivel Empresa - Logistica'
        ELSE 'Nivel Empresa - ' + s.name
    END AS fractal_layer,
    CASE
        WHEN s.name IN ('master','box00_adn','engineering') THEN 'Hub'
        WHEN s.name IN ('nexus','security') THEN 'Cupula'
        WHEN s.name IN ('visual_management','telemetry','edge_ai') THEN 'Cupula Departamental'
        WHEN s.name IN ('ai','audit','compliance') THEN 'Servicios transversales'
        ELSE 'Operacion'
    END AS layer_type
FROM sys.objects o
INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE o.type IN ('U','V','P','FN','IF','TF','TR')
  AND s.name NOT IN ('sys','INFORMATION_SCHEMA');
GO

PRINT 'v_objects_by_fractal_layer creada';
GO

-- ============================================================================
-- VISTA 3: Mapa de FKs (diagrama ER conceptual)
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_er_diagram
AS
SELECT
    s1.name + N'.' + t1.name AS from_table,
    c1.name                  AS from_column,
    s2.name + N'.' + t2.name AS to_table,
    c2.name                  AS to_column,
    fk.name                  AS fk_name,
    fk.delete_referential_action_desc AS on_delete,
    fk.update_referential_action_desc AS on_update
FROM sys.foreign_keys fk
INNER JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
INNER JOIN sys.tables t1 ON t1.object_id = fkc.parent_object_id
INNER JOIN sys.schemas s1 ON s1.schema_id = t1.schema_id
INNER JOIN sys.columns c1 ON c1.object_id = fkc.parent_object_id AND c1.column_id = fkc.parent_column_id
INNER JOIN sys.tables t2 ON t2.object_id = fkc.referenced_object_id
INNER JOIN sys.schemas s2 ON s2.schema_id = t2.schema_id
INNER JOIN sys.columns c2 ON c2.object_id = fkc.referenced_object_id AND c2.column_id = fkc.referenced_column_id;
GO

PRINT 'v_er_diagram creada';
GO

-- ============================================================================
-- VISTA 4: Flujo de negocio — Triple Check (documentacion ejecutable)
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_business_flow_triple_check
AS
SELECT 1 AS step, N'Operario solicita arranque PLC desde kiosko' AS action,
       N'sp_kiosk_start_session o flujo manual' AS sp_invoked,
       N'production.operator_machine_sessions, master.machine_iluo_requirements' AS tables_read
UNION ALL SELECT 2, N'Validacion ILUO trigger AFTER INSERT',
                    N'trg_oms_iluo_check', N'rrhh.iluo_qualifications, dbo.fn_check_operator_iluo'
UNION ALL SELECT 3, N'Triple Check pre-arm',
                    N'sp_triple_check_blocking', N'fn_check_maintenance_for_die, fn_check_recambios_for_die, materials.material_lots'
UNION ALL SELECT 4, N'Si TODO passed -> emite token PLC y enciende baliza VERDE',
                    N'sp_plc_arm_request -> sp_set_led_for_machine', N'visual_management.led_states'
UNION ALL SELECT 5, N'Si algo failed -> baliza ROJA + audit notario',
                    N'sp_set_led_for_machine + INSERT notary_validations', N'security.notary_validations (cadena SHA-256)'
UNION ALL SELECT 6, N'Cierre sesion con checkout_reason obligatorio',
                    N'sp_kiosk_end_session', N'production.checkout_reason_codes'
UNION ALL SELECT 7, N'Si reason.requires_root_cause -> bloquea proximo arm',
                    N'trg_oms_block_machine_acr_pending', N'production.operator_machine_sessions'
UNION ALL SELECT 8, N'Audit final en notario inmutable',
                    N'security.trg_notary_hash_chain (auto)', N'security.rfc3161_timestamps + audit.audit_ledger';
GO

PRINT 'v_business_flow_triple_check creada';
GO

-- ============================================================================
-- VISTA 5: Resumen ejecutivo BD
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_bd_executive_summary
AS
SELECT
    (SELECT COUNT(*) FROM sys.tables WHERE schema_id NOT IN (SELECT schema_id FROM sys.schemas WHERE name IN ('sys','INFORMATION_SCHEMA'))) AS total_tables,
    (SELECT COUNT(*) FROM sys.views WHERE schema_id NOT IN (SELECT schema_id FROM sys.schemas WHERE name IN ('sys','INFORMATION_SCHEMA'))) AS total_views,
    (SELECT COUNT(*) FROM sys.procedures WHERE schema_id NOT IN (SELECT schema_id FROM sys.schemas WHERE name IN ('sys','INFORMATION_SCHEMA'))) AS total_procedures,
    (SELECT COUNT(*) FROM sys.objects WHERE type IN ('FN','IF','TF') AND schema_id NOT IN (SELECT schema_id FROM sys.schemas WHERE name IN ('sys','INFORMATION_SCHEMA'))) AS total_functions,
    (SELECT COUNT(*) FROM sys.triggers WHERE parent_class_desc='OBJECT_OR_COLUMN') AS total_dml_triggers,
    (SELECT COUNT(*) FROM sys.triggers WHERE parent_class_desc='DATABASE') AS total_ddl_triggers,
    (SELECT COUNT(*) FROM sys.foreign_keys) AS total_foreign_keys,
    (SELECT COUNT(*) FROM sys.indexes WHERE is_primary_key=0 AND is_unique_constraint=0 AND type > 0) AS total_indexes,
    (SELECT COUNT(*) FROM sys.check_constraints) AS total_check_constraints,
    (SELECT COUNT(*) FROM sys.schemas WHERE name NOT IN ('sys','INFORMATION_SCHEMA','dbo','guest','db_owner','db_accessadmin','db_securityadmin','db_ddladmin','db_backupoperator','db_datareader','db_datawriter','db_denydatareader','db_denydatawriter')) AS total_schemas,
    (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1) AS total_invariants,
    SYSUTCDATETIME() AS computed_at;
GO

PRINT 'v_bd_executive_summary creada';
GO

-- ============================================================================
-- SP: Generar reporte completo de la BD (markdown)
-- ============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_generate_bd_report
AS
BEGIN
    SET NOCOUNT ON;

    PRINT '# REPORTE BD PaverBD V256-Fractal-4.0';
    PRINT '';
    PRINT CONCAT(N'Generado: ', CONVERT(NVARCHAR(50), SYSUTCDATETIME(), 121));
    PRINT '';

    PRINT '## Resumen ejecutivo';
    SELECT * FROM dbo.v_bd_executive_summary;

    PRINT '';
    PRINT '## Cumplimiento ERS Nexus 4.0';
    SELECT * FROM dbo.v_compliance_100_report;

    PRINT '';
    PRINT '## Cumplimiento Fractal';
    SELECT * FROM dbo.v_fractal_compliance_report;

    PRINT '';
    PRINT '## KPIs Holding';
    SELECT * FROM dbo.v_hub_central_kpis ORDER BY kpi;

    PRINT '';
    PRINT '## Invariantes activos';
    SELECT category, COUNT(*) AS total FROM dbo.business_invariants
    WHERE is_active = 1 GROUP BY category ORDER BY 1;

    PRINT '';
    PRINT '## Objetos por capa fractal';
    SELECT layer_type, COUNT(*) AS objects FROM dbo.v_objects_by_fractal_layer
    GROUP BY layer_type ORDER BY objects DESC;

    PRINT '';
    PRINT '## Flujo Triple Check';
    SELECT * FROM dbo.v_business_flow_triple_check ORDER BY step;
END;
GO

PRINT 'sp_generate_bd_report creado';
GO

PRINT '============================================================================';
PRINT 'V260 COMPLETADA — Documentacion teorica viva';
PRINT 'EJECUTAR: EXEC dbo.sp_generate_bd_report';
PRINT '============================================================================';
GO
