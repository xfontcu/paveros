-- =============================================================================
-- V366: M10 — Trigger automático lessons_learned por anomalía de tiempos
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Cierra GAP-M10 (Exp.39 ISO 30401 — Gestion del Conocimiento):
--   "Los datos de phase_time_logs no alimentan automaticamente ninguna tabla
--    de lecciones aprendidas. La fuga de conocimiento se hace manual."
--
-- ALCANCE:
--   1. INSERT proyecto sentinel `rdi.research_projects` "AUTO_ANOMALY_DETECTION"
--      con id fijo conocido para que el trigger lo referencie estable.
--   2. CREATE TRIGGER `maintenance.trg_ptl_lessons_on_anomaly`:
--      - AFTER UPDATE en phase_time_logs.
--      - Si ended_at pasa de NULL a NOT NULL y duration_minutes > 200% del
--        estimated_minutes de la fase, crea lesson_learned en estado DRAFT.
--      - Categoria 'PROCESS', impact_level 'MEDIUM'.
--   3. INV-051 estructural verifica que el trigger existe y enabled.
--
-- IMPORTANTE: el proyecto sentinel se crea con NEWID() pesado pero predecible.
-- Si ya existe (idempotente check) no se duplica.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'366')
BEGIN
    PRINT 'V366 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) Proyecto sentinel
DECLARE @sentinel_id UNIQUEIDENTIFIER = '00000000-0000-0000-0000-A1A1A1A1A1A1';
DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE name = N'Grupo Páver' AND is_active=1);

IF @company_id IS NULL
    SET @company_id = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY created_at);

IF NOT EXISTS (SELECT 1 FROM rdi.research_projects WHERE id = @sentinel_id)
BEGIN
    INSERT INTO rdi.research_projects (
        id, project_code, title, description, rdi_type, trl_current, status,
        confidentiality, uncertainty_level, customer_involvement,
        proposed_date, actual_cost_eur, vda_audit_required, is_active, company_id, created_at, modified_at
    )
    VALUES (
        @sentinel_id,
        'AUTO-ANOMALY',
        N'Sistema Automatico de Deteccion de Anomalias',
        N'Proyecto sentinel para agrupar lessons_learned generadas automaticamente por triggers de deteccion de anomalias en phase_time_logs (V366). NO TOCAR — referenciado por trg_ptl_lessons_on_anomaly. Cierra GAP-M10 del Concilio 45 expertos (Exp.39 ISO 30401).',
        'innovation',
        9,
        'active',
        'internal',
        'low',
        'none',
        SYSUTCDATETIME(), 0, 0, 1, @company_id,
        SYSUTCDATETIME(), SYSUTCDATETIME()
    );
    PRINT 'Proyecto sentinel AUTO-ANOMALY creado.';
END
ELSE
    PRINT 'Proyecto sentinel AUTO-ANOMALY ya existe.';
GO

-- (2) Trigger maintenance.trg_ptl_lessons_on_anomaly
CREATE OR ALTER TRIGGER maintenance.trg_ptl_lessons_on_anomaly
ON maintenance.phase_time_logs
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar cuando ended_at pasa de NULL a NOT NULL (cierre de sesion)
    IF NOT UPDATE(ended_at) RETURN;

    DECLARE @sentinel_id UNIQUEIDENTIFIER = '00000000-0000-0000-0000-A1A1A1A1A1A1';

    INSERT INTO rdi.lessons_learned (
        lesson_code, research_project_id, title,
        what_happened, recommendation,
        lesson_type, impact_level, dissemination_status,
        category, source_type, source_ref_id,
        status, company_id
    )
    SELECT
        N'AUTO-PTL-' + FORMAT(SYSUTCDATETIME(), 'yyyyMMddHHmmssfff') + N'-' + LEFT(REPLACE(CAST(i.id AS NVARCHAR(36)),'-',''), 8),
        @sentinel_id,
        N'Anomalia: duracion ' + CAST(CAST(100.0 * i.duration_minutes / NULLIF(ocp.estimated_minutes,0) AS DECIMAL(7,1)) AS NVARCHAR(20))
          + N'% del estimado en fase ' + CAST(i.of_component_phase_id AS NVARCHAR(36)),
        N'Sesion ' + CAST(i.id AS NVARCHAR(36))
          + N' duro ' + CAST(i.duration_minutes AS NVARCHAR(20)) + N' min'
          + N' (estimado: ' + CAST(ocp.estimated_minutes AS NVARCHAR(20)) + N' min). '
          + N'Operario: ' + CAST(i.operator_id AS NVARCHAR(36))
          + N'. checkout_reason: ' + ISNULL(i.checkout_reason, N'NULL') + N'.',
        N'Revisar el estimated_minutes del tipo de fase o investigar la causa de la desviacion (operario, maquina, material, instruccion de trabajo).',
        N'process',
        N'medium',
        N'pending',
        N'AUTO_ANOMALY',
        N'PHASE_TIME_LOG',
        i.id,
        N'draft',
        i.company_id
    FROM inserted i
    INNER JOIN deleted d ON d.id = i.id
    INNER JOIN maintenance.of_component_phases ocp ON ocp.id = i.of_component_phase_id
    WHERE d.ended_at IS NULL
      AND i.ended_at IS NOT NULL
      AND ISNULL(i.is_training_session, 0) = 0
      AND ocp.estimated_minutes IS NOT NULL
      AND ocp.estimated_minutes > 0
      AND i.duration_minutes IS NOT NULL
      AND i.duration_minutes > ocp.estimated_minutes * 2;
END;
GO

PRINT 'Trigger maintenance.trg_ptl_lessons_on_anomaly creado.';
GO

-- (3) INV-051
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-051')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-051', N'Trigger lessons_learned automatico por anomalia',
            N'maintenance.trg_ptl_lessons_on_anomaly debe existir y estar habilitado para generar lessons_learned automaticamente cuando una sesion cerrada supera el 200% del estimated_minutes. Cierra GAP-M10 (Exp.39 ISO 30401 Gestion Conocimiento). El proyecto sentinel rdi.research_projects con id 00000000-0000-0000-0000-A1A1A1A1A1A1 agrupa las lecciones autogeneradas.',
            N'compliance', N'GAP-M10', N'Concilio 45 expertos / ISO 30401', N'trigger',
            N'SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name=''trg_ptl_lessons_on_anomaly'' AND parent_id=OBJECT_ID(''maintenance.phase_time_logs'') AND is_disabled=0) AND EXISTS (SELECT 1 FROM rdi.research_projects WHERE id=''00000000-0000-0000-0000-A1A1A1A1A1A1'') THEN 0 ELSE 1 END',
            N'medium', 1);
GO

PRINT 'INV-051 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'366')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'366', N'V366_m10_trigger_lessons_anomaly_auto.sql', N'SHA256_V366_M10',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V366 OK: trigger lessons anomaly + INV-051 activo.';
END
GO

SET NOEXEC OFF;
GO
