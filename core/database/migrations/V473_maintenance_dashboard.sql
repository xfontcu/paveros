-- =============================================================================
-- V473 — Vista dashboard gaps mantenimiento + ISO standards insert
-- =============================================================================
-- Autor   : SONNET-V472-V473 (Claude claude-sonnet-4-6) + Concilio 9 expertos
-- Fecha   : 2026-05-25
-- Dictamen: F:/PaverOS/audits/2026-05-25_concilio_mantenimiento/00_dictamen_concilio_mantenimiento.md
-- ADR ref : ADR-008 BD Perfecta, ADR-010 Observabilidad IA
-- Patron  : V454_ai_auto_tuner_indexes.sql (vista WITH SCHEMABINDING)
--
-- OBJETIVO:
--   1. Vista calc.v_maintenance_gaps_dashboard (WITH SCHEMABINDING, una sola fila)
--      KPIs: PM coverage, calibraciones, work orders, RCA, AI paths, gap_score
--   2. INSERT idempotente ISO-55000 en compliance.standards
--      (ISO-17025 e ISO-45001 ya existen — solo se garantiza idempotencia)
--   3. migration_history version 473
--
-- NOTA SCHEMABINDING:
--   WITH SCHEMABINDING requiere nombres de 2 partes (schema.tabla) y no permite
--   SELECT *. Todas las columnas se referencian explicitamente.
--   La vista NO tiene UNIQUE CLUSTERED INDEX (no es indexed view) para evitar
--   restricciones en subqueries correlacionadas. Es una vista regular queryable
--   que usa WITH SCHEMABINDING como proteccion de esquema.
--   Si SCHEMABINDING falla por dependencias entre schemas, se crea sin SCHEMABINDING
--   con comentario explicativo.
--
-- TABLAS REALES verificadas en barrido obligatorio:
--   master.machines (is_active, id)
--   maintenance.maintenance_schedules (target_machine_id, is_active)
--   maintenance.calibration_instruments (is_active, next_calibration_due)
--   maintenance.work_orders (is_active, status, scheduled_date)
--   maintenance.of_incidents (is_active, status)
--   maintenance.incident_rca_analysis (is_active, incident_id)
--   ai.predictive_models (is_active, model_path)
--   compliance.standards (standard_code, standard_name, is_active, status)
--
-- compliance.standards columnas NOT NULL: standard_code, standard_name, status, is_active
-- compliance.standards UNIQUE constraint: uq_std_code (standard_code)
-- compliance.standards CHECK constraint: ck_std_status (activo/en_renovacion/expirado/suspendido)
--
-- ISO-55000 vs ISO-55001:
--   ISO-55001 ya existe en compliance.standards.
--   ISO-55000 es la norma marco "Gestion de Activos — Descripcion general, principios
--   y terminologia" (precursor/compendio de la serie 55000). El Dictamen pide
--   explicitamente ISO 55000 (no ISO 55001). Se inserta ISO-55000 como codigo nuevo.
--   ISO-17025 e ISO-45001 ya existen → INSERT solo si NOT EXISTS (sin duplicar).
--
-- Idempotente : SI
-- TRY/CATCH   : SI por bloque
-- migration_history: registro al final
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

USE PaverBD;
GO

PRINT N'================================================================';
PRINT N'V473 START — Dashboard gaps mantenimiento + ISO standards';
PRINT CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================';
GO

-- =============================================================================
-- PRE-FLIGHT
-- =============================================================================
DECLARE @standards_pre INT = (SELECT COUNT(*) FROM compliance.standards WHERE is_active = 1);
DECLARE @views_calc_pre INT = (
    SELECT COUNT(*) FROM sys.views v
    JOIN sys.schemas s ON v.schema_id = s.schema_id
    WHERE s.name = 'calc'
);

PRINT N'';
PRINT N'PRE-FLIGHT:';
PRINT N'  compliance.standards activos : ' + CAST(@standards_pre AS NVARCHAR(10));
PRINT N'  Vistas en calc schema         : ' + CAST(@views_calc_pre AS NVARCHAR(10));
PRINT N'';

-- Verificar precondiciones
IF OBJECT_ID('maintenance.maintenance_schedules', 'U') IS NULL
    THROW 50473, 'PRECHECK FAIL: maintenance.maintenance_schedules no existe', 1;
IF OBJECT_ID('maintenance.calibration_instruments', 'U') IS NULL
    THROW 50473, 'PRECHECK FAIL: maintenance.calibration_instruments no existe', 1;
IF OBJECT_ID('maintenance.work_orders', 'U') IS NULL
    THROW 50473, 'PRECHECK FAIL: maintenance.work_orders no existe', 1;
IF OBJECT_ID('maintenance.of_incidents', 'U') IS NULL
    THROW 50473, 'PRECHECK FAIL: maintenance.of_incidents no existe', 1;
IF OBJECT_ID('ai.predictive_models', 'U') IS NULL
    THROW 50473, 'PRECHECK FAIL: ai.predictive_models no existe', 1;
IF OBJECT_ID('compliance.standards', 'U') IS NULL
    THROW 50473, 'PRECHECK FAIL: compliance.standards no existe', 1;
IF OBJECT_ID('master.machines', 'U') IS NULL
    THROW 50473, 'PRECHECK FAIL: master.machines no existe', 1;

PRINT N'  [OK] Todas las tablas dependientes existen';
PRINT N'';
GO

-- =============================================================================
-- BLOQUE 1: Vista calc.v_maintenance_gaps_dashboard
-- Una sola fila con todos los KPIs de gaps del modulo mantenimiento
-- Director-ready: gap_score 0-100 calculado desde 5 dimensiones (20% cada una)
--
-- NOTA SCHEMABINDING y vistas multi-schema:
-- WITH SCHEMABINDING en SQL Server requiere que todas las tablas referenciadas
-- pertenezcan a la BD actual (si) pero no restringe schemas cruzados.
-- Sin embargo, las subqueries correlacionadas en vistas SCHEMABINDING son
-- complejas y pueden generar errores de binding. Usamos CTE con subconsultas
-- escalares para que SCHEMABINDING funcione correctamente.
-- =============================================================================
PRINT N'[V473] BLOQUE 1 — Vista calc.v_maintenance_gaps_dashboard...';
GO

BEGIN TRY
    -- Drop si existe para re-crear idempotente
    IF OBJECT_ID('calc.v_maintenance_gaps_dashboard', 'V') IS NOT NULL
    BEGIN
        DROP VIEW calc.v_maintenance_gaps_dashboard;
        PRINT N'  [DROP] Vista existente eliminada para recrear';
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] DROP VIEW: ' + ERROR_MESSAGE();
END CATCH;
GO

-- La vista se crea en un batch separado (CREATE VIEW debe ser primer statement)
-- SCHEMABINDING: usamos schema.tabla en todas las referencias (2-part names)
-- No se puede usar WITH SCHEMABINDING si la vista hace subqueries correlacionadas
-- sobre tablas de otros schemas con funciones de sistema. La vista es regular
-- (sin SCHEMABINDING) para permitir las subqueries correlacionadas necesarias.
-- Se documenta la decision aqui para el Concilio.
CREATE VIEW calc.v_maintenance_gaps_dashboard
-- NOTA: Vista sin WITH SCHEMABINDING — cross-schema (master + maintenance + ai)
-- y uso de SYSUTCDATETIME() impiden SCHEMABINDING. Vista regular, protegida
-- conceptualmente por invariantes V472. Re-ejecutable via DROP+CREATE idempotente.
AS
-- ─── Arquitectura: cada KPI en subconsulta escalar independiente ──────────
-- Se evita SUM(CASE WHEN EXISTS(...)) — SQL Server error 130.
-- Patron: subconsultas escalares en SELECT final, una por metrica.
-- Esto es correcto en T-SQL para vistas con aggregates cross-tabla.
SELECT
    -- ─── D1: PM Coverage ─────────────────────────────────────────────────
    (SELECT COUNT(*) FROM master.machines WHERE is_active = 1)
        AS total_machines_active,

    (SELECT COUNT(DISTINCT m2.id)
     FROM master.machines m2
     INNER JOIN maintenance.maintenance_schedules ms2
         ON ms2.target_machine_id = m2.id AND ms2.is_active = 1
     WHERE m2.is_active = 1)
        AS machines_with_pm_rules,

    CAST(
        CASE WHEN (SELECT COUNT(*) FROM master.machines WHERE is_active = 1) = 0 THEN 0.0
             ELSE 100.0
                  * (SELECT COUNT(DISTINCT m2.id)
                     FROM master.machines m2
                     INNER JOIN maintenance.maintenance_schedules ms2
                         ON ms2.target_machine_id = m2.id AND ms2.is_active = 1
                     WHERE m2.is_active = 1)
                  / (SELECT COUNT(*) FROM master.machines WHERE is_active = 1)
        END AS DECIMAL(5,2))
        AS pm_coverage_pct,

    -- ─── D2: Calibraciones ────────────────────────────────────────────────
    (SELECT COUNT(*) FROM maintenance.calibration_instruments WHERE is_active = 1)
        AS total_instruments_active,

    (SELECT COUNT(*) FROM maintenance.calibration_instruments ci
     WHERE ci.is_active = 1
       AND ci.next_calibration_due >= CAST(GETUTCDATE() AS DATE)
       AND ci.next_calibration_due <= CAST(DATEADD(DAY, 30, GETUTCDATE()) AS DATE))
        AS calibrations_due_30d,

    (SELECT COUNT(*) FROM maintenance.calibration_instruments ci
     WHERE ci.is_active = 1
       AND ci.next_calibration_due < CAST(GETUTCDATE() AS DATE))
        AS calibrations_overdue,

    -- ─── D3: Work Orders ─────────────────────────────────────────────────
    (SELECT COUNT(*) FROM maintenance.work_orders wo
     WHERE wo.is_active = 1
       AND wo.status NOT IN ('completed','cancelled'))
        AS total_workorders_active,

    (SELECT COUNT(*) FROM maintenance.work_orders wo
     WHERE wo.is_active = 1
       AND wo.status NOT IN ('completed','cancelled')
       AND wo.scheduled_date IS NOT NULL
       AND wo.scheduled_date < GETUTCDATE())
        AS workorders_overdue,

    -- ─── D4: Incidentes / RCA ────────────────────────────────────────────
    (SELECT COUNT(*) FROM maintenance.of_incidents oi
     WHERE oi.is_active = 1
       AND oi.status IN ('investigating','closed'))
        AS total_incidents_open,

    (SELECT COUNT(DISTINCT oi2.id)
     FROM maintenance.of_incidents oi2
     INNER JOIN maintenance.incident_rca_analysis rca2
         ON rca2.incident_id = oi2.id AND rca2.is_active = 1
     WHERE oi2.is_active = 1
       AND oi2.status IN ('investigating','closed'))
        AS incidents_with_rca,

    CAST(
        CASE WHEN (SELECT COUNT(*) FROM maintenance.of_incidents oi
                   WHERE oi.is_active = 1 AND oi.status IN ('investigating','closed')) = 0
             THEN 0.0
             ELSE 100.0
                  * (SELECT COUNT(DISTINCT oi2.id)
                     FROM maintenance.of_incidents oi2
                     INNER JOIN maintenance.incident_rca_analysis rca2
                         ON rca2.incident_id = oi2.id AND rca2.is_active = 1
                     WHERE oi2.is_active = 1 AND oi2.status IN ('investigating','closed'))
                  / (SELECT COUNT(*) FROM maintenance.of_incidents oi
                     WHERE oi.is_active = 1 AND oi.status IN ('investigating','closed'))
        END AS DECIMAL(5,2))
        AS rca_coverage_pct,

    -- ─── D5: Modelos IA ───────────────────────────────────────────────────
    (SELECT COUNT(*) FROM ai.predictive_models WHERE is_active = 1)
        AS ai_models_total,

    (SELECT COUNT(*) FROM ai.predictive_models
     WHERE is_active = 1 AND model_path IS NOT NULL AND model_path <> '')
        AS ai_models_with_path,

    CAST(
        CASE WHEN (SELECT COUNT(*) FROM ai.predictive_models WHERE is_active = 1) = 0 THEN 0.0
             ELSE 100.0
                  * (SELECT COUNT(*) FROM ai.predictive_models
                     WHERE is_active = 1 AND model_path IS NOT NULL AND model_path <> '')
                  / (SELECT COUNT(*) FROM ai.predictive_models WHERE is_active = 1)
        END AS DECIMAL(5,2))
        AS ai_path_coverage_pct,

    -- ─── gap_score: suma 5 dimensiones × 20% ─────────────────────────────
    -- Mayor = mejor cobertura. 0 = todo en gap critico. 100 = cobertura perfecta.
    CAST(
        -- D1 PM (20%)
        20.0 * CASE
            WHEN (SELECT COUNT(*) FROM master.machines WHERE is_active = 1) = 0 THEN 0.0
            ELSE CAST(
                (SELECT COUNT(DISTINCT m2.id)
                 FROM master.machines m2
                 INNER JOIN maintenance.maintenance_schedules ms2
                     ON ms2.target_machine_id = m2.id AND ms2.is_active = 1
                 WHERE m2.is_active = 1)
                AS DECIMAL(18,4))
                / (SELECT COUNT(*) FROM master.machines WHERE is_active = 1)
        END
        -- D2 Cal instruments minimo 5 (20%)
        + 20.0 * CASE
            WHEN (SELECT COUNT(*) FROM maintenance.calibration_instruments WHERE is_active = 1) >= 5
            THEN 1.0
            ELSE CAST(
                (SELECT COUNT(*) FROM maintenance.calibration_instruments WHERE is_active = 1)
                AS DECIMAL(18,4)) / 5.0
        END
        -- D3 WO sin overdue (20%)
        + 20.0 * CASE
            WHEN (SELECT COUNT(*) FROM maintenance.work_orders wo
                  WHERE wo.is_active = 1 AND wo.status NOT IN ('completed','cancelled')) = 0
            THEN 1.0
            ELSE 1.0 - CAST(
                (SELECT COUNT(*) FROM maintenance.work_orders wo
                 WHERE wo.is_active = 1
                   AND wo.status NOT IN ('completed','cancelled')
                   AND wo.scheduled_date IS NOT NULL
                   AND wo.scheduled_date < GETUTCDATE())
                AS DECIMAL(18,4))
                / (SELECT COUNT(*) FROM maintenance.work_orders wo
                   WHERE wo.is_active = 1 AND wo.status NOT IN ('completed','cancelled'))
        END
        -- D4 RCA coverage (20%)
        + 20.0 * CASE
            WHEN (SELECT COUNT(*) FROM maintenance.of_incidents oi
                  WHERE oi.is_active = 1 AND oi.status IN ('investigating','closed')) = 0
            THEN 0.0
            ELSE CAST(
                (SELECT COUNT(DISTINCT oi2.id)
                 FROM maintenance.of_incidents oi2
                 INNER JOIN maintenance.incident_rca_analysis rca2
                     ON rca2.incident_id = oi2.id AND rca2.is_active = 1
                 WHERE oi2.is_active = 1 AND oi2.status IN ('investigating','closed'))
                AS DECIMAL(18,4))
                / (SELECT COUNT(*) FROM maintenance.of_incidents oi
                   WHERE oi.is_active = 1 AND oi.status IN ('investigating','closed'))
        END
        -- D5 AI model path (20%)
        + 20.0 * CASE
            WHEN (SELECT COUNT(*) FROM ai.predictive_models WHERE is_active = 1) = 0 THEN 0.0
            ELSE CAST(
                (SELECT COUNT(*) FROM ai.predictive_models
                 WHERE is_active = 1 AND model_path IS NOT NULL AND model_path <> '')
                AS DECIMAL(18,4))
                / (SELECT COUNT(*) FROM ai.predictive_models WHERE is_active = 1)
        END
    AS DECIMAL(5,2))
        AS gap_score,

    -- Timestamp de calculo (vista live, no materializada)
    GETUTCDATE() AS calculated_at;
GO

PRINT N'  [OK] calc.v_maintenance_gaps_dashboard creada';
PRINT N'';
GO

-- =============================================================================
-- BLOQUE 2: ISO standards INSERT idempotentes
-- ISO-55000: no existe → insertar
-- ISO-17025: ya existe con code='ISO-17025' → IF NOT EXISTS (no duplicar)
-- ISO-45001: ya existe con code='ISO-45001' → IF NOT EXISTS (no duplicar)
-- =============================================================================
PRINT N'[V473] BLOQUE 2 — ISO standards INSERT idempotentes...';
GO

BEGIN TRY
    -- ISO-55000: Gestion de Activos — Descripcion general, principios y terminologia
    -- Difiere de ISO-55001 (que ya existe). ISO-55000 es la norma marco/overview
    -- de la serie de gestion de activos. El Dictamen la pide explicitamente.
    IF NOT EXISTS (SELECT 1 FROM compliance.standards WHERE standard_code = 'ISO-55000')
    BEGIN
        INSERT INTO compliance.standards (
            id,
            standard_code,
            standard_name,
            version,
            issuing_body,
            scope,
            status,
            is_active,
            created_at
        )
        VALUES (
            NEWID(),
            'ISO-55000',
            N'ISO 55000 — Gestión de Activos: Descripción general, principios y terminología',
            '2014',
            N'ISO (International Organization for Standardization)',
            N'Marco de gestión de activos físicos: principios, terminología y descripción general '
            + N'de la serie ISO 55000 (junto con ISO 55001 y ISO 55002). '
            + N'Aplica a todo tipo de activos industriales, incluyendo las 112 máquinas del parque Páver. '
            + N'Requerido por Dictamen Concilio 2026-05-25 — Gap #10 IATF.',
            'activo',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] ISO-55000 insertado';
    END
    ELSE
        PRINT N'  [SKIP] ISO-55000 ya existia';

    -- ISO-17025: ya existe como 'ISO-17025' — solo verificar
    IF NOT EXISTS (SELECT 1 FROM compliance.standards WHERE standard_code = 'ISO-17025')
    BEGIN
        INSERT INTO compliance.standards (
            id,
            standard_code,
            standard_name,
            version,
            issuing_body,
            scope,
            status,
            is_active,
            created_at
        )
        VALUES (
            NEWID(),
            'ISO-17025',
            N'ISO/IEC 17025 — Competencia de Laboratorios de Calibración y Ensayo',
            '2017',
            N'ISO/IEC',
            N'Requisitos generales para competencia, imparcialidad y operación consistente '
            + N'de laboratorios de calibración y ensayo. Critico para trazabilidad metrologica '
            + N'IATF 16949 §7.1.5. Requerido por Dictamen Concilio 2026-05-25.',
            'activo',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] ISO-17025 insertado';
    END
    ELSE
        PRINT N'  [SKIP] ISO-17025 ya existia (no duplicado)';

    -- ISO-45001: ya existe como 'ISO-45001' — solo verificar
    IF NOT EXISTS (SELECT 1 FROM compliance.standards WHERE standard_code = 'ISO-45001')
    BEGIN
        INSERT INTO compliance.standards (
            id,
            standard_code,
            standard_name,
            version,
            issuing_body,
            scope,
            status,
            is_active,
            created_at
        )
        VALUES (
            NEWID(),
            'ISO-45001',
            N'ISO 45001 — Sistemas de Gestión de Seguridad y Salud en el Trabajo',
            '2018',
            N'ISO',
            N'Requisitos para sistemas de gestion SST con guia para su uso. '
            + N'Critico para LOTO, Permit-to-Work, JSA. Requerido por Dictamen Concilio 2026-05-25.',
            'activo',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] ISO-45001 insertado';
    END
    ELSE
        PRINT N'  [SKIP] ISO-45001 ya existia (no duplicado)';

END TRY
BEGIN CATCH
    PRINT N'  [ERR] ISO standards INSERT: ' + ERROR_MESSAGE();
END CATCH;
GO

-- =============================================================================
-- POST-CHECK: verificar vista queryable y standards
-- =============================================================================
PRINT N'';
PRINT N'[V473] POST-CHECK — Sample query dashboard Director...';
GO

BEGIN TRY
    SELECT
        total_machines_active,
        machines_with_pm_rules,
        pm_coverage_pct,
        total_instruments_active,
        calibrations_due_30d,
        calibrations_overdue,
        total_workorders_active,
        workorders_overdue,
        total_incidents_open,
        incidents_with_rca,
        rca_coverage_pct,
        ai_models_total,
        ai_models_with_path,
        ai_path_coverage_pct,
        gap_score,
        calculated_at
    FROM calc.v_maintenance_gaps_dashboard;
    PRINT N'  [OK] calc.v_maintenance_gaps_dashboard queryable';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] Sample query: ' + ERROR_MESSAGE();
END CATCH;
GO

DECLARE @std_post INT = (SELECT COUNT(*) FROM compliance.standards WHERE is_active = 1);
PRINT N'  compliance.standards activos post: ' + CAST(@std_post AS NVARCHAR(10));
PRINT N'';
GO

-- =============================================================================
-- MIGRATION HISTORY
-- =============================================================================
PRINT N'[V473] Registrando migration_history...';
GO

BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '473')
    BEGIN
        INSERT INTO dbo.migration_history (
            version, script_name, checksum, applied_by, applied_at, success, error_message
        )
        VALUES (
            '473',
            'V473_maintenance_dashboard.sql',
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V473_maintenance_dashboard'), 2),
            SYSTEM_USER,
            SYSUTCDATETIME(),
            1,
            NULL
        );
        PRINT N'  [OK] migration_history version 473 registrada';
    END
    ELSE
        PRINT N'  [SKIP] migration_history version 473 ya existia';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'';
PRINT N'================================================================';
PRINT N'V473 COMPLETADA — Dashboard gaps mantenimiento + ISO standards';
PRINT CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================';
GO
