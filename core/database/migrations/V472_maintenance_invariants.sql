-- =============================================================================
-- V472 — Invariantes detectivas modulo Mantenimiento (Capa 24h Concilio)
-- =============================================================================
-- Autor   : SONNET-V472-V473 (Claude claude-sonnet-4-6) + Concilio 9 expertos
-- Fecha   : 2026-05-25
-- Dictamen: F:/PaverOS/audits/2026-05-25_concilio_mantenimiento/00_dictamen_concilio_mantenimiento.md
-- ADR ref : ADR-008 BD Perfecta, ADR-010 Observabilidad IA
-- Patron  : V423_rls_block_predicates.sql (invariantes), V454_ai_auto_tuner_indexes.sql
--
-- OBJETIVO: 3 invariantes detectivas — NO modifican datos, DETECTAN gaps existentes.
--   INV-PM-COVER      — maquinas activas sin al menos 1 schedule activo
--   INV-CAL-INSTR-MIN — instrumentos calibracion activos < 5 (gap critico metrologia)
--   INV-AI-MODEL-PATH — modelos predictivos activos sin model_path poblado
--
-- TABLAS REALES verificadas en barrido obligatorio:
--   master.machines (113 filas, columna is_active)
--   maintenance.maintenance_schedules (4 filas, columna target_machine_id + is_active)
--   maintenance.calibration_instruments (1 fila, columna is_active)
--   ai.predictive_models (5 filas, columna is_active + model_path)
--
-- NOTA INV-PM-COVER: maintenance_rules solo vincula a die_id (troqueles), no a machines.
--   El mecanismo real de cobertura PM para maquinas es maintenance_schedules.target_machine_id.
--
-- NOTA compliance.standards: ISO-17025 e ISO-45001 ya existen. ISO-55000 no existe.
--   Inserts son cubiertos en V473.
--
-- Idempotente : SI — IF NOT EXISTS / IF EXISTS en cada bloque
-- TRY/CATCH   : SI — por bloque, no para todo o nada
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
PRINT N'V472 START — Invariantes detectivas modulo Mantenimiento';
PRINT CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================';
GO

-- =============================================================================
-- PRE-FLIGHT: estado antes de migración
-- =============================================================================
DECLARE @inv_pre INT = (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1);
DECLARE @maint_pre INT = (
    SELECT COUNT(*) FROM dbo.business_invariants
    WHERE is_active = 1 AND category IN ('mantenimiento', 'compliance', 'arquitectura')
);

PRINT N'';
PRINT N'PRE-FLIGHT:';
PRINT N'  Invariantes activos total : ' + CAST(@inv_pre AS NVARCHAR(10));
PRINT N'  Categorias maint/compl/arq: ' + CAST(@maint_pre AS NVARCHAR(10));
PRINT N'';

-- Verificar precondiciones de tablas reales
IF OBJECT_ID('master.machines', 'U') IS NULL
    THROW 50472, 'PRECHECK FAIL: master.machines no existe', 1;
IF OBJECT_ID('maintenance.maintenance_schedules', 'U') IS NULL
    THROW 50472, 'PRECHECK FAIL: maintenance.maintenance_schedules no existe', 1;
IF OBJECT_ID('maintenance.calibration_instruments', 'U') IS NULL
    THROW 50472, 'PRECHECK FAIL: maintenance.calibration_instruments no existe', 1;
IF OBJECT_ID('ai.predictive_models', 'U') IS NULL
    THROW 50472, 'PRECHECK FAIL: ai.predictive_models no existe', 1;

PRINT N'  [OK] Las 4 tablas objetivo existen';
PRINT N'';
GO

-- =============================================================================
-- BLOQUE 1: INV-PM-COVER
-- Maquinas activas en master.machines sin al menos 1 schedule activo
-- en maintenance.maintenance_schedules (target_machine_id = machine.id, is_active=1)
-- =============================================================================
PRINT N'[V472] BLOQUE 1 — INV-PM-COVER...';
GO

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-PM-COVER'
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
            'INV-PM-COVER',
            N'Cobertura PM: toda maquina activa con schedule preventivo',
            N'Cuenta de maquinas activas en master.machines que NO tienen al menos 1 maintenance_schedule activo '
            + N'(target_machine_id = machine.id AND is_active=1). '
            + N'Resultado 0 = todas las maquinas tienen plan PM. Gap actual esperado: ~112 maquinas sin cobertura.',
            'mantenimiento',
            N'Mant.Prev.PM-COV',
            N'Dictamen Concilio 2026-05-25 — Experto 1 Preventivo, Gap #5',
            N'BD detectiva — no bloquea, detecta y expone al Director via calc.v_maintenance_gaps_dashboard',
            N'SELECT COUNT(*) FROM master.machines m '
            + N'WHERE m.is_active = 1 '
            + N'AND NOT EXISTS ('
            + N'    SELECT 1 FROM maintenance.maintenance_schedules ms '
            + N'    WHERE ms.target_machine_id = m.id AND ms.is_active = 1'
            + N')',
            'high',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] INV-PM-COVER creada';
    END
    ELSE
        PRINT N'  [SKIP] INV-PM-COVER ya existia';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] INV-PM-COVER: ' + ERROR_MESSAGE();
END CATCH;
GO

-- =============================================================================
-- BLOQUE 2: INV-CAL-INSTR-MIN
-- Instrumentos de calibracion activos < 5 (minimo esperado)
-- Logica: CASE WHEN 5 - COUNT(*) > 0 THEN 5 - COUNT(*) ELSE 0 END
-- (T-SQL no tiene GREATEST, se usa CASE WHEN)
-- =============================================================================
PRINT N'[V472] BLOQUE 2 — INV-CAL-INSTR-MIN...';
GO

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CAL-INSTR-MIN'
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
            'INV-CAL-INSTR-MIN',
            N'Calibracion: minimo 5 instrumentos activos (trazabilidad ISO 17025)',
            N'Cuenta cuantos instrumentos faltan para alcanzar el minimo de 5 activos en '
            + N'maintenance.calibration_instruments (is_active=1). '
            + N'Resultado 0 = al menos 5 instrumentos activos. '
            + N'Gap actual: 1 instrumento real vs ~50-100 esperados en planta Paver. '
            + N'Critico para IATF 16949 §7.1.5 y ISO 17025 trazabilidad metrologica.',
            'compliance',
            N'Cal.Metro.INSTR',
            N'Dictamen Concilio 2026-05-25 — Experto 4 Calibraciones, Gap #2 CRITICO',
            N'BD detectiva — expone gap metrologico IATF para accion Sprint B4',
            N'SELECT CASE WHEN (5 - COUNT(*)) > 0 THEN (5 - COUNT(*)) ELSE 0 END '
            + N'FROM maintenance.calibration_instruments WHERE is_active = 1',
            'critical',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] INV-CAL-INSTR-MIN creada';
    END
    ELSE
        PRINT N'  [SKIP] INV-CAL-INSTR-MIN ya existia';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] INV-CAL-INSTR-MIN: ' + ERROR_MESSAGE();
END CATCH;
GO

-- =============================================================================
-- BLOQUE 3: INV-AI-MODEL-PATH
-- Modelos predictivos activos sin model_path poblado
-- =============================================================================
PRINT N'[V472] BLOQUE 3 — INV-AI-MODEL-PATH...';
GO

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AI-MODEL-PATH'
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
            'INV-AI-MODEL-PATH',
            N'IA predictiva: todos los modelos activos deben tener model_path poblado',
            N'Cuenta modelos en ai.predictive_models con is_active=1 y model_path NULL o vacio. '
            + N'Resultado 0 = todos los modelos desplegados. '
            + N'Gap actual: 5/5 modelos activos sin path (die_wear, oee_anomaly, failure_classifier, '
            + N'time_estimator, quality_defect). Modelos son catalogo virtual sin deployment real.',
            'arquitectura',
            N'AI.MODEL-PATH',
            N'Dictamen Concilio 2026-05-25 — Experto 3 Predictivo + Experto 9 IA, Gap #3 CRITICO',
            N'BD detectiva — expone falsa cobertura predictiva para accion Sprint B5',
            N'SELECT COUNT(*) FROM ai.predictive_models '
            + N'WHERE is_active = 1 AND (model_path IS NULL OR model_path = N'''')',
            'high',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] INV-AI-MODEL-PATH creada';
    END
    ELSE
        PRINT N'  [SKIP] INV-AI-MODEL-PATH ya existia';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] INV-AI-MODEL-PATH: ' + ERROR_MESSAGE();
END CATCH;
GO

-- =============================================================================
-- POST-CHECK: verificar que las 3 invariantes existen y están activas
-- =============================================================================
PRINT N'';
PRINT N'[V472] POST-CHECK...';
GO

DECLARE @inv_post  INT = (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1);
DECLARE @new_inv   INT = (SELECT COUNT(*) FROM dbo.business_invariants
                          WHERE code IN ('INV-PM-COVER','INV-CAL-INSTR-MIN','INV-AI-MODEL-PATH')
                            AND is_active = 1);

PRINT N'  Invariantes activos total : ' + CAST(@inv_post AS NVARCHAR(10));
PRINT N'  Invariantes V472 activas  : ' + CAST(@new_inv AS NVARCHAR(10)) + ' / 3 esperadas';
PRINT N'';

-- Evaluar violations actuales de cada nueva invariante
DECLARE @viol_pm       INT;
DECLARE @viol_cal      INT;
DECLARE @viol_ai       INT;

-- INV-PM-COVER
SELECT @viol_pm = COUNT(*)
FROM master.machines m
WHERE m.is_active = 1
  AND NOT EXISTS (
    SELECT 1 FROM maintenance.maintenance_schedules ms
    WHERE ms.target_machine_id = m.id AND ms.is_active = 1
  );

-- INV-CAL-INSTR-MIN
SELECT @viol_cal = CASE WHEN (5 - COUNT(*)) > 0 THEN (5 - COUNT(*)) ELSE 0 END
FROM maintenance.calibration_instruments WHERE is_active = 1;

-- INV-AI-MODEL-PATH
SELECT @viol_ai = COUNT(*)
FROM ai.predictive_models
WHERE is_active = 1 AND (model_path IS NULL OR model_path = N'');

PRINT N'  === VIOLATIONS ACTUALES (Capa 24h — estado real del gap) ===';
PRINT N'  INV-PM-COVER      violations : ' + CAST(@viol_pm  AS NVARCHAR(10)) + ' maquinas sin PM schedule activo';
PRINT N'  INV-CAL-INSTR-MIN violations : ' + CAST(@viol_cal AS NVARCHAR(10)) + ' instrumentos faltantes para minimo 5';
PRINT N'  INV-AI-MODEL-PATH violations : ' + CAST(@viol_ai  AS NVARCHAR(10)) + ' modelos activos sin model_path';
PRINT N'';
PRINT N'  NOTA: Violations esperadas > 0 son CORRECTAS (esta capa DETECTA, no arregla).';
PRINT N'  El Director necesita ver estos numeros. Sprint CAPA 2 los eliminara.';
PRINT N'';
GO

-- =============================================================================
-- MIGRATION HISTORY
-- =============================================================================
PRINT N'[V472] Registrando migration_history...';
GO

BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '472')
    BEGIN
        INSERT INTO dbo.migration_history (
            version, script_name, checksum, applied_by, applied_at, success, error_message
        )
        VALUES (
            '472',
            'V472_maintenance_invariants.sql',
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V472_maintenance_invariants'), 2),
            SYSTEM_USER,
            SYSUTCDATETIME(),
            1,
            NULL
        );
        PRINT N'  [OK] migration_history version 472 registrada';
    END
    ELSE
        PRINT N'  [SKIP] migration_history version 472 ya existia';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'';
PRINT N'================================================================';
PRINT N'V472 COMPLETADA — 3 invariantes detectivas mantenimiento';
PRINT CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT N'================================================================';
GO
