-- =============================================================================
--  V713b - Master tables Pilar 2 wrappers (5 tablas master.* nuevas)
--
--  Director 2026-06-03: Sonnets Z03-Z05 refactor Pilar 2 dejaron TODOs BD
--  para master tables nuevas que dan soporte a wrappers (stops, rejects,
--  quality dimensions, phases RRHH, gauges medicion). Sonnet Z06 ya tomo
--  V713 (INV-FE-ZERO-TYPING), por lo que esta migracion usa sufijo V713b.
--
--  V713b crea bajo schema master:
--    1) master.stop_types          (categorias parada operativa)
--    2) master.reject_reasons      (motivos rechazo - link opcional FMEA)
--    3) master.quality_dimensions  (dimensiones medibles QC)
--    4) master.phase_types         (fases ciclo vida RRHH)
--    5) master.gauges              (galgas/instrumentos medicion calibrados)
--
--  NOTA material_types: master.materials YA existe (V599 + V409 + V413 +
--  V630 + 7 mig adicionales). NO se crea master.material_types. Sonnet
--  V713c agregara endpoint /api/v1/masters/material_types como SELECT
--  DISTINCT material_type FROM master.materials.
--
--  RLS: NO se aplica. Catalogos master.* son visibles cross-dept/company.
--
--  Pitfalls T-SQL aplicados (memoria feedback_sql_server_redaccion_scripts):
--    - 1 SECURITY POLICY por tabla (aqui ninguna por catalogo global)
--    - EXEC sp_executesql N'...' en UNA LINEA por tabla
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - TRY/CATCH + BEGIN TRAN/COMMIT por iteracion
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro en comentarios
--    - SYSTEM_VERSIONING ON las 5 tablas (auditoria IATF 7.5.3 retencion)
--    - is_demo_data DEFAULT (dbo.fn_resolve_is_demo_from_session())
--
--  INV nuevas TODO post-apply (NO crear en V713b, anotar para V714+):
--    - INV-MASTER-STOP-TYPES-NON-EMPTY
--    - INV-MASTER-REJECT-REASONS-NON-EMPTY
--    - INV-MASTER-PHASE-TYPES-NON-EMPTY
--    - INV-MASTER-GAUGES-CALIBRATION-DUE-90D
--
--  Author: Sonnet BB (brief Director, post refactor Pilar 2 Z03-Z05)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V713b master tables Pilar 2 wrappers --------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '713b' AND success = 1)
BEGIN
    PRINT '   [SKIP] V713b ya aplicada.';
END
ELSE IF OBJECT_ID('dbo.fn_resolve_is_demo_from_session', 'FN') IS NULL
    AND OBJECT_ID('dbo.fn_resolve_is_demo_from_session', 'IF') IS NULL
    AND OBJECT_ID('dbo.fn_resolve_is_demo_from_session', 'TF') IS NULL
BEGIN
    PRINT '   [ERROR] dbo.fn_resolve_is_demo_from_session no existe. Requiere V528+.';
    RAISERROR('V713B_REQUIRES_FN_RESOLVE_IS_DEMO_FROM_SESSION', 16, 1);
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE SCHEMA master (si no existe)';
    PRINT '      2) CREATE TABLE master.stop_types         (TEMPORAL) + 6 seeds';
    PRINT '      3) CREATE TABLE master.reject_reasons     (TEMPORAL) + 7 seeds';
    PRINT '      4) CREATE TABLE master.quality_dimensions (TEMPORAL) + 10 seeds';
    PRINT '      5) CREATE TABLE master.phase_types        (TEMPORAL) + 7 seeds';
    PRINT '      6) CREATE TABLE master.gauges             (TEMPORAL) + 5 seeds';
    PRINT '      7) master.material_types: SKIP (master.materials ya existe V599+)';
    PRINT '      8) MS_Description tablas + INSERT migration_history';
    PRINT '      Estimacion rows post-apply: stop_types=6 reject_reasons=7';
    PRINT '         quality_dimensions=10 phase_types=7 gauges=5 (total 35 seeds)';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v713b;

        -- 1) CREATE SCHEMA master (si no existe)
        IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'master')
        BEGIN
            EXEC sp_executesql N'CREATE SCHEMA master AUTHORIZATION dbo;';
            PRINT '   [OK] CREATE SCHEMA master';
        END
        ELSE PRINT '   [SKIP] schema master ya existe';

        -- 2) master.stop_types (TEMPORAL SYSTEM_VERSIONING)
        IF OBJECT_ID('master.stop_types', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE master.stop_types ( stop_type_id INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_stop_types PRIMARY KEY, code NVARCHAR(20) NOT NULL CONSTRAINT UQ_stop_types_code UNIQUE, name NVARCHAR(100) NOT NULL, category NVARCHAR(40) NOT NULL, color_hex NCHAR(7) NOT NULL CONSTRAINT DF_stop_types_color DEFAULT N''#808080'', is_active BIT NOT NULL CONSTRAINT DF_stop_types_active DEFAULT 1, is_demo_data BIT NOT NULL CONSTRAINT DF_stop_types_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_stop_types_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_stop_types_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_stop_types_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_stop_types_modified_by DEFAULT SUSER_SNAME(), sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN CONSTRAINT DF_stop_types_sys_start DEFAULT SYSUTCDATETIME() NOT NULL, sys_end_time DATETIME2(7) GENERATED ALWAYS AS ROW END HIDDEN CONSTRAINT DF_stop_types_sys_end DEFAULT CONVERT(DATETIME2(7), ''9999-12-31 23:59:59.9999999'') NOT NULL, PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time), CONSTRAINT CK_stop_types_category CHECK (category IN (N''planificada'', N''no_planificada'', N''control'')), CONSTRAINT CK_stop_types_color_hex CHECK (color_hex LIKE N''#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]'') );';
            EXEC sp_executesql N'ALTER TABLE master.stop_types SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = master.stop_types_history));';
            PRINT '   [OK] CREATE TABLE master.stop_types (TEMPORAL)';
        END
        ELSE PRINT '   [SKIP] master.stop_types ya existe';

        -- Seeds stop_types (6)
        IF NOT EXISTS (SELECT 1 FROM master.stop_types WHERE code = N'PLANIFICADA')
            INSERT INTO master.stop_types (code, name, category, color_hex, is_demo_data)
            VALUES (N'PLANIFICADA', N'Parada planificada', N'planificada', N'#4CAF50', 0);
        IF NOT EXISTS (SELECT 1 FROM master.stop_types WHERE code = N'NO_PLANIFICADA')
            INSERT INTO master.stop_types (code, name, category, color_hex, is_demo_data)
            VALUES (N'NO_PLANIFICADA', N'Parada no planificada', N'no_planificada', N'#F44336', 0);
        IF NOT EXISTS (SELECT 1 FROM master.stop_types WHERE code = N'CAMBIO_OPERARIO')
            INSERT INTO master.stop_types (code, name, category, color_hex, is_demo_data)
            VALUES (N'CAMBIO_OPERARIO', N'Cambio de operario / turno', N'planificada', N'#2196F3', 0);
        IF NOT EXISTS (SELECT 1 FROM master.stop_types WHERE code = N'CONTROL')
            INSERT INTO master.stop_types (code, name, category, color_hex, is_demo_data)
            VALUES (N'CONTROL', N'Control de calidad en proceso', N'control', N'#FFC107', 0);
        IF NOT EXISTS (SELECT 1 FROM master.stop_types WHERE code = N'AVERIA')
            INSERT INTO master.stop_types (code, name, category, color_hex, is_demo_data)
            VALUES (N'AVERIA', N'Averia maquina', N'no_planificada', N'#B71C1C', 0);
        IF NOT EXISTS (SELECT 1 FROM master.stop_types WHERE code = N'MTTO_CORRECTIVO')
            INSERT INTO master.stop_types (code, name, category, color_hex, is_demo_data)
            VALUES (N'MTTO_CORRECTIVO', N'Mantenimiento correctivo', N'no_planificada', N'#FF5722', 0);
        PRINT '   [OK] seeds stop_types (6 rows)';

        -- 3) master.reject_reasons (TEMPORAL SYSTEM_VERSIONING)
        IF OBJECT_ID('master.reject_reasons', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE master.reject_reasons ( reject_reason_id INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_reject_reasons PRIMARY KEY, code NVARCHAR(20) NOT NULL CONSTRAINT UQ_reject_reasons_code UNIQUE, name NVARCHAR(100) NOT NULL, category NVARCHAR(40) NOT NULL, failure_mode_id UNIQUEIDENTIFIER NULL, is_active BIT NOT NULL CONSTRAINT DF_reject_reasons_active DEFAULT 1, is_demo_data BIT NOT NULL CONSTRAINT DF_reject_reasons_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_reject_reasons_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_reject_reasons_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_reject_reasons_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_reject_reasons_modified_by DEFAULT SUSER_SNAME(), sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN CONSTRAINT DF_reject_reasons_sys_start DEFAULT SYSUTCDATETIME() NOT NULL, sys_end_time DATETIME2(7) GENERATED ALWAYS AS ROW END HIDDEN CONSTRAINT DF_reject_reasons_sys_end DEFAULT CONVERT(DATETIME2(7), ''9999-12-31 23:59:59.9999999'') NOT NULL, PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time), CONSTRAINT CK_reject_reasons_category CHECK (category IN (N''material'', N''process'', N''machine'', N''operator'', N''other'')) );';
            EXEC sp_executesql N'ALTER TABLE master.reject_reasons SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = master.reject_reasons_history));';
            PRINT '   [OK] CREATE TABLE master.reject_reasons (TEMPORAL)';

            -- FK opcional a quality.amfe_lines (solo si tabla existe)
            IF OBJECT_ID('quality.amfe_lines', 'U') IS NOT NULL
            BEGIN
                EXEC sp_executesql N'ALTER TABLE master.reject_reasons WITH NOCHECK ADD CONSTRAINT FK_reject_reasons_failure_mode FOREIGN KEY (failure_mode_id) REFERENCES quality.amfe_lines (id);';
                EXEC sp_executesql N'ALTER TABLE master.reject_reasons WITH CHECK CHECK CONSTRAINT FK_reject_reasons_failure_mode;';
                PRINT '   [OK] FK reject_reasons.failure_mode_id -> quality.amfe_lines (trusted)';
            END
            ELSE PRINT '   [WARN] quality.amfe_lines no existe - FK failure_mode_id NO creada (link opcional)';
        END
        ELSE PRINT '   [SKIP] master.reject_reasons ya existe';

        -- Seeds reject_reasons (7)
        IF NOT EXISTS (SELECT 1 FROM master.reject_reasons WHERE code = N'TOOLING_WEAR')
            INSERT INTO master.reject_reasons (code, name, category, is_demo_data)
            VALUES (N'TOOLING_WEAR', N'Desgaste de utillaje', N'machine', 0);
        IF NOT EXISTS (SELECT 1 FROM master.reject_reasons WHERE code = N'MATERIAL_DEFECT')
            INSERT INTO master.reject_reasons (code, name, category, is_demo_data)
            VALUES (N'MATERIAL_DEFECT', N'Defecto de material', N'material', 0);
        IF NOT EXISTS (SELECT 1 FROM master.reject_reasons WHERE code = N'MACHINE_FAILURE')
            INSERT INTO master.reject_reasons (code, name, category, is_demo_data)
            VALUES (N'MACHINE_FAILURE', N'Fallo de maquina', N'machine', 0);
        IF NOT EXISTS (SELECT 1 FROM master.reject_reasons WHERE code = N'OPERATOR_ERROR')
            INSERT INTO master.reject_reasons (code, name, category, is_demo_data)
            VALUES (N'OPERATOR_ERROR', N'Error de operario', N'operator', 0);
        IF NOT EXISTS (SELECT 1 FROM master.reject_reasons WHERE code = N'DIM_OUT_TOLERANCE')
            INSERT INTO master.reject_reasons (code, name, category, is_demo_data)
            VALUES (N'DIM_OUT_TOLERANCE', N'Cota fuera de tolerancia', N'process', 0);
        IF NOT EXISTS (SELECT 1 FROM master.reject_reasons WHERE code = N'SURFACE_DEFECT')
            INSERT INTO master.reject_reasons (code, name, category, is_demo_data)
            VALUES (N'SURFACE_DEFECT', N'Defecto superficial', N'process', 0);
        IF NOT EXISTS (SELECT 1 FROM master.reject_reasons WHERE code = N'OTHER')
            INSERT INTO master.reject_reasons (code, name, category, is_demo_data)
            VALUES (N'OTHER', N'Otro (especificar)', N'other', 0);
        PRINT '   [OK] seeds reject_reasons (7 rows)';

        -- 4) master.quality_dimensions (TEMPORAL SYSTEM_VERSIONING)
        IF OBJECT_ID('master.quality_dimensions', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE master.quality_dimensions ( dimension_id INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_quality_dimensions PRIMARY KEY, code NVARCHAR(30) NOT NULL CONSTRAINT UQ_quality_dimensions_code UNIQUE, name NVARCHAR(100) NOT NULL, unit NVARCHAR(20) NOT NULL, dimension_type NVARCHAR(40) NOT NULL, is_active BIT NOT NULL CONSTRAINT DF_quality_dim_active DEFAULT 1, is_demo_data BIT NOT NULL CONSTRAINT DF_quality_dim_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_quality_dim_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_quality_dim_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_quality_dim_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_quality_dim_modified_by DEFAULT SUSER_SNAME(), sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN CONSTRAINT DF_quality_dim_sys_start DEFAULT SYSUTCDATETIME() NOT NULL, sys_end_time DATETIME2(7) GENERATED ALWAYS AS ROW END HIDDEN CONSTRAINT DF_quality_dim_sys_end DEFAULT CONVERT(DATETIME2(7), ''9999-12-31 23:59:59.9999999'') NOT NULL, PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time), CONSTRAINT CK_quality_dim_unit CHECK (unit IN (N''mm'', N''um'', N''deg'', N''kg'', N''N'', N''HRC'', N''HV'', N''Ra'')), CONSTRAINT CK_quality_dim_type CHECK (dimension_type IN (N''length'', N''angle'', N''weight'', N''force'', N''hardness'', N''roughness'')) );';
            EXEC sp_executesql N'ALTER TABLE master.quality_dimensions SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = master.quality_dimensions_history));';
            PRINT '   [OK] CREATE TABLE master.quality_dimensions (TEMPORAL)';
        END
        ELSE PRINT '   [SKIP] master.quality_dimensions ya existe';

        -- Seeds quality_dimensions (10)
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'LONGITUD_TOTAL')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'LONGITUD_TOTAL', N'Longitud total', N'mm', N'length', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'ANCHURA')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'ANCHURA', N'Anchura', N'mm', N'length', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'ESPESOR')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'ESPESOR', N'Espesor', N'mm', N'length', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'DIAM_INTERIOR')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'DIAM_INTERIOR', N'Diametro interior', N'mm', N'length', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'DIAM_EXTERIOR')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'DIAM_EXTERIOR', N'Diametro exterior', N'mm', N'length', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'PROFUNDIDAD')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'PROFUNDIDAD', N'Profundidad', N'mm', N'length', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'ANGULO')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'ANGULO', N'Angulo', N'deg', N'angle', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'DUREZA_HRC')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'DUREZA_HRC', N'Dureza Rockwell C', N'HRC', N'hardness', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'DUREZA_HV')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'DUREZA_HV', N'Dureza Vickers', N'HV', N'hardness', 0);
        IF NOT EXISTS (SELECT 1 FROM master.quality_dimensions WHERE code = N'RUGOSIDAD_RA')
            INSERT INTO master.quality_dimensions (code, name, unit, dimension_type, is_demo_data)
            VALUES (N'RUGOSIDAD_RA', N'Rugosidad superficial Ra', N'Ra', N'roughness', 0);
        PRINT '   [OK] seeds quality_dimensions (10 rows)';

        -- 5) master.phase_types (TEMPORAL SYSTEM_VERSIONING) - RRHH lifecycle
        IF OBJECT_ID('master.phase_types', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE master.phase_types ( phase_type_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_phase_types_id DEFAULT NEWID() CONSTRAINT PK_phase_types PRIMARY KEY, code NVARCHAR(20) NOT NULL CONSTRAINT UQ_phase_types_code UNIQUE, name NVARCHAR(100) NOT NULL, description NVARCHAR(500) NULL, duration_typical_months INT NULL, is_active BIT NOT NULL CONSTRAINT DF_phase_types_active DEFAULT 1, is_demo_data BIT NOT NULL CONSTRAINT DF_phase_types_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_phase_types_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_phase_types_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_phase_types_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_phase_types_modified_by DEFAULT SUSER_SNAME(), sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN CONSTRAINT DF_phase_types_sys_start DEFAULT SYSUTCDATETIME() NOT NULL, sys_end_time DATETIME2(7) GENERATED ALWAYS AS ROW END HIDDEN CONSTRAINT DF_phase_types_sys_end DEFAULT CONVERT(DATETIME2(7), ''9999-12-31 23:59:59.9999999'') NOT NULL, PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time), CONSTRAINT CK_phase_types_duration CHECK (duration_typical_months IS NULL OR (duration_typical_months >= 0 AND duration_typical_months <= 600)) );';
            EXEC sp_executesql N'ALTER TABLE master.phase_types SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = master.phase_types_history));';
            PRINT '   [OK] CREATE TABLE master.phase_types (TEMPORAL)';
        END
        ELSE PRINT '   [SKIP] master.phase_types ya existe';

        -- Seeds phase_types (7)
        IF NOT EXISTS (SELECT 1 FROM master.phase_types WHERE code = N'PROBATION')
            INSERT INTO master.phase_types (code, name, description, duration_typical_months, is_demo_data)
            VALUES (N'PROBATION', N'Periodo de prueba', N'Fase legal periodo prueba contractual (ET art 14).', 6, 0);
        IF NOT EXISTS (SELECT 1 FROM master.phase_types WHERE code = N'INDUCTION')
            INSERT INTO master.phase_types (code, name, description, duration_typical_months, is_demo_data)
            VALUES (N'INDUCTION', N'Onboarding / induccion', N'Bienvenida + tour planta + EPI + Biblias basicas.', 1, 0);
        IF NOT EXISTS (SELECT 1 FROM master.phase_types WHERE code = N'TRAIN_INITIAL')
            INSERT INTO master.phase_types (code, name, description, duration_typical_months, is_demo_data)
            VALUES (N'TRAIN_INITIAL', N'Formacion inicial', N'Formacion tecnica inicial puesto (acompanado por mentor).', 3, 0);
        IF NOT EXISTS (SELECT 1 FROM master.phase_types WHERE code = N'TRAIN_ADVANCED')
            INSERT INTO master.phase_types (code, name, description, duration_typical_months, is_demo_data)
            VALUES (N'TRAIN_ADVANCED', N'Formacion avanzada', N'Especializacion tecnica avanzada y poliv. tareas adyacentes.', 12, 0);
        IF NOT EXISTS (SELECT 1 FROM master.phase_types WHERE code = N'AUTONOMOUS')
            INSERT INTO master.phase_types (code, name, description, duration_typical_months, is_demo_data)
            VALUES (N'AUTONOMOUS', N'Operario autonomo', N'Trabaja sin mentor, decisiones tecnicas autonomas.', 60, 0);
        IF NOT EXISTS (SELECT 1 FROM master.phase_types WHERE code = N'MENTOR_ROLE')
            INSERT INTO master.phase_types (code, name, description, duration_typical_months, is_demo_data)
            VALUES (N'MENTOR_ROLE', N'Mentor de nuevos', N'Forma a operarios en TRAIN_INITIAL / TRAIN_ADVANCED.', 36, 0);
        IF NOT EXISTS (SELECT 1 FROM master.phase_types WHERE code = N'LEADERSHIP')
            INSERT INTO master.phase_types (code, name, description, duration_typical_months, is_demo_data)
            VALUES (N'LEADERSHIP', N'Liderazgo / mando intermedio', N'Jefe equipo / coordinador planta / responsable seccion.', 120, 0);
        PRINT '   [OK] seeds phase_types (7 rows)';

        -- 6) master.gauges (TEMPORAL SYSTEM_VERSIONING)
        IF OBJECT_ID('master.gauges', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE master.gauges ( gauge_id INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_gauges PRIMARY KEY, code NVARCHAR(30) NOT NULL CONSTRAINT UQ_gauges_code UNIQUE, name NVARCHAR(100) NOT NULL, gauge_type NVARCHAR(40) NOT NULL, range_min DECIMAL(18,4) NULL, range_max DECIMAL(18,4) NULL, unit NVARCHAR(20) NULL, calibration_due DATE NULL, is_active BIT NOT NULL CONSTRAINT DF_gauges_active DEFAULT 1, is_demo_data BIT NOT NULL CONSTRAINT DF_gauges_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_gauges_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_gauges_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_gauges_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_gauges_modified_by DEFAULT SUSER_SNAME(), sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN CONSTRAINT DF_gauges_sys_start DEFAULT SYSUTCDATETIME() NOT NULL, sys_end_time DATETIME2(7) GENERATED ALWAYS AS ROW END HIDDEN CONSTRAINT DF_gauges_sys_end DEFAULT CONVERT(DATETIME2(7), ''9999-12-31 23:59:59.9999999'') NOT NULL, PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time), CONSTRAINT CK_gauges_type CHECK (gauge_type IN (N''caliper'', N''micrometer'', N''CMM'', N''gauge_block'', N''hardness_tester'')), CONSTRAINT CK_gauges_range CHECK (range_min IS NULL OR range_max IS NULL OR range_min <= range_max) );';
            EXEC sp_executesql N'ALTER TABLE master.gauges SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = master.gauges_history));';
            PRINT '   [OK] CREATE TABLE master.gauges (TEMPORAL)';
        END
        ELSE PRINT '   [SKIP] master.gauges ya existe';

        -- Seeds gauges (5 ejemplos tipicos planta)
        IF NOT EXISTS (SELECT 1 FROM master.gauges WHERE code = N'CAL-150-001')
            INSERT INTO master.gauges (code, name, gauge_type, range_min, range_max, unit, calibration_due, is_demo_data)
            VALUES (N'CAL-150-001', N'Pie de rey digital 0-150 mm', N'caliper', 0.0, 150.0, N'mm', '20270101', 0);
        IF NOT EXISTS (SELECT 1 FROM master.gauges WHERE code = N'CAL-300-001')
            INSERT INTO master.gauges (code, name, gauge_type, range_min, range_max, unit, calibration_due, is_demo_data)
            VALUES (N'CAL-300-001', N'Pie de rey analogico 0-300 mm', N'caliper', 0.0, 300.0, N'mm', '20270101', 0);
        IF NOT EXISTS (SELECT 1 FROM master.gauges WHERE code = N'MIC-025-001')
            INSERT INTO master.gauges (code, name, gauge_type, range_min, range_max, unit, calibration_due, is_demo_data)
            VALUES (N'MIC-025-001', N'Micrometro exterior 0-25 mm', N'micrometer', 0.0, 25.0, N'mm', '20270101', 0);
        IF NOT EXISTS (SELECT 1 FROM master.gauges WHERE code = N'CMM-001')
            INSERT INTO master.gauges (code, name, gauge_type, range_min, range_max, unit, calibration_due, is_demo_data)
            VALUES (N'CMM-001', N'Maquina medicion 3D CMM 1000x800x600', N'CMM', 0.0, 1000.0, N'mm', '20270601', 0);
        IF NOT EXISTS (SELECT 1 FROM master.gauges WHERE code = N'HRC-001')
            INSERT INTO master.gauges (code, name, gauge_type, range_min, range_max, unit, calibration_due, is_demo_data)
            VALUES (N'HRC-001', N'Durometro Rockwell C', N'hardness_tester', 20.0, 70.0, N'HRC', '20270301', 0);
        PRINT '   [OK] seeds gauges (5 rows)';

        -- 7) MS_Description tablas (auditoria IATF 7.5.3)
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('master.stop_types') AND minor_id = 0 AND name = 'MS_Description')
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Catalogo tipos parada operativa (planificada/no_planificada/control). V713b wrapper Pilar 2 Z03-Z05.', @level0type = N'SCHEMA', @level0name = N'master', @level1type = N'TABLE', @level1name = N'stop_types';

        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('master.reject_reasons') AND minor_id = 0 AND name = 'MS_Description')
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Catalogo motivos rechazo (material/process/machine/operator/other). FK opcional a quality.amfe_lines (FMEA). V713b.', @level0type = N'SCHEMA', @level0name = N'master', @level1type = N'TABLE', @level1name = N'reject_reasons';

        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('master.quality_dimensions') AND minor_id = 0 AND name = 'MS_Description')
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Catalogo dimensiones medibles control calidad (length/angle/weight/force/hardness/roughness). V713b.', @level0type = N'SCHEMA', @level0name = N'master', @level1type = N'TABLE', @level1name = N'quality_dimensions';

        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('master.phase_types') AND minor_id = 0 AND name = 'MS_Description')
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Catalogo fases ciclo vida RRHH (probation/induction/training/autonomous/mentor/leadership). V713b.', @level0type = N'SCHEMA', @level0name = N'master', @level1type = N'TABLE', @level1name = N'phase_types';

        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('master.gauges') AND minor_id = 0 AND name = 'MS_Description')
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Catalogo galgas / instrumentos medicion calibrados (caliper/micrometer/CMM/gauge_block/hardness_tester). V713b. calibration_due monitorizado por INV-MASTER-GAUGES-CALIBRATION-DUE-90D (V714).', @level0type = N'SCHEMA', @level0name = N'master', @level1type = N'TABLE', @level1name = N'gauges';

        -- 8) NOTA master.material_types (DOC ONLY - NO DDL)
        IF OBJECT_ID('master.materials', 'U') IS NOT NULL
            PRINT '   [INFO] master.materials confirmado existente. V713c agregara endpoint /api/v1/masters/material_types como SELECT DISTINCT material_type FROM master.materials. NO crear master.material_types separada.';
        ELSE
            PRINT '   [WARN] master.materials NO existe en este BD (esperado por V599+). Sonnet V713c debe revisar.';

        -- 9) migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('713b', 'V713b_master_tables_pilar2_wrappers.sql', '__V713B_MASTER_PILAR2__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v713b;
        PRINT '   V713b APPLY OK - 5 master tables + 35 seeds + MS_Description';
        PRINT '   TODO V714: INV-MASTER-STOP-TYPES-NON-EMPTY / INV-MASTER-REJECT-REASONS-NON-EMPTY / INV-MASTER-PHASE-TYPES-NON-EMPTY / INV-MASTER-GAUGES-CALIBRATION-DUE-90D';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v713b;
        PRINT '   V713b FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
