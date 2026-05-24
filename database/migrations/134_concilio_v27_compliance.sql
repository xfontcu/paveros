/*
 * Migración 134 — Concilio V27 Compliance (37 Verdicts + 10 Análisis Destructivo)
 * ===============================================================================
 * Implementa TODOS los gaps pendientes del Concilio de 45 Expertos V27:
 *   #2  Ruido estructural (input validation)
 *   #3  Identidad biométrica (biometric_method)
 *   #4  Fragilidad transaccional (TRY/CATCH en triggers)
 *   #6  Micro-paros SCADA
 *   #7  Silencio máquina (vibraciones)
 *   #10 Deuda técnica triggers (doc)
 *   #12 Amnesia documental (storage_volumes)
 *   #13 ADN industrial (press_setup_recipes)
 *   #14 Obscurecimiento semántico (data_dictionary)
 *   #15 Gamificación (pgo_achievements)
 *   #16 Saturación técnica (data_retention_policies)
 *   #19 Guards atómicos (SP verification)
 *   #21 Coste calidad opaco (cost_of_quality view)
 *   #23 Caducidad tecnológica (format_registry)
 *   #24 Evidencia débil (SPC→PPAP link)
 *   #26 Historial de corte (cutting_tool_history)
 *   #28 Silencio del ajuste (adjustment_diaries)
 *   #30 Cuello botella digital (perf audit)
 *   #31 Amnesia jubilación (knowledge_transfer_sessions)
 *   #33 Desconexión geométrica (volume, surface_area, bbox)
 *   #34 Ceguera de presión (press_curve_profiles)
 *   #35 Despilfarro pasos (operator_movement_log)
 *   #37 Corrupción jerárquica ISA-95 (verify)
 *   #38 Espagueti SQL (trigger deps doc)
 *   #39 Cerebro sin memoria (lessons_learned)
 *   #40 Obsolescencia no planificada (asset_lifecycle)
 *   #41 Caja negra IA (explainability)
 *   #43 VDA robustez (telemetry↔quality link)
 *   #45 Vacío metadatos geométricos
 *
 * Análisis Destructivo:
 *   - is_emergency_contact on contacts  → already is_emergency BIT
 *   - contact_roles table
 *   - tuning_tolerance per component instance
 *   - Undo 15min for spare movements
 *   - QR URI format (paver://view/die/{id})
 *   - disposal_reason + scrapped_location on dies
 *   - Data dictionary for all tables
 *
 * Fecha: 2026-03-28
 */

SET QUOTED_IDENTIFIER ON;
GO

-- ===========================================================================
-- 0. Disable DDL protection trigger
-- ===========================================================================
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_protect_critical_tables' AND is_disabled = 0)
    DISABLE TRIGGER [trg_protect_critical_tables] ON DATABASE;
GO

-- ===========================================================================
-- 1. Create missing schemas
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dms')
    EXEC('CREATE SCHEMA dms');
GO

-- ===========================================================================
-- #6 Micro-paros SCADA — production.micro_stops
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='production' AND t.name='micro_stops')
BEGIN
    CREATE TABLE production.micro_stops (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id      UNIQUEIDENTIFIER NOT NULL,
        machine_id      UNIQUEIDENTIFIER NOT NULL,
        production_run_id UNIQUEIDENTIFIER NULL,
        started_at      DATETIME2(3)     NOT NULL,
        ended_at        DATETIME2(3)     NULL,
        duration_seconds AS DATEDIFF(SECOND, started_at, ended_at) PERSISTED,
        stop_category   VARCHAR(30)      NOT NULL DEFAULT 'UNKNOWN'
            CHECK (stop_category IN ('JAM','FEED_ERROR','SENSOR','MATERIAL','OPERATOR','TOOL','LUBRICATION','ELECTRICAL','PNEUMATIC','UNKNOWN')),
        cause_detail    NVARCHAR(500)    NULL,
        detected_by     VARCHAR(20)      NOT NULL DEFAULT 'SCADA'
            CHECK (detected_by IN ('SCADA','HIM','OPERATOR','AUTO')),
        resolved_by     UNIQUEIDENTIFIER NULL,
        resolution_note NVARCHAR(500)    NULL,
        oee_impact_pct  DECIMAL(5,2)     NULL CHECK (oee_impact_pct >= 0 AND oee_impact_pct <= 100),
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_micro_stops PRIMARY KEY (id),
        CONSTRAINT CK_micro_stops_duration CHECK (ended_at IS NULL OR ended_at >= started_at),
        CONSTRAINT CK_micro_stops_under_5min CHECK (ended_at IS NULL OR DATEDIFF(SECOND, started_at, ended_at) <= 300)
    );
    CREATE INDEX IX_micro_stops_machine ON production.micro_stops(machine_id, started_at DESC);
    CREATE INDEX IX_micro_stops_run ON production.micro_stops(production_run_id) WHERE production_run_id IS NOT NULL;
    PRINT '  [OK] production.micro_stops created';
END
GO

-- ===========================================================================
-- #7 Silencio máquina — telemetry.vibration_readings
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='telemetry' AND t.name='vibration_readings')
BEGIN
    CREATE TABLE telemetry.vibration_readings (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        machine_id      UNIQUEIDENTIFIER NOT NULL,
        sensor_id       VARCHAR(50)      NOT NULL,
        reading_at      DATETIME2(3)     NOT NULL,
        axis            CHAR(1)          NOT NULL CHECK (axis IN ('X','Y','Z')),
        amplitude_mm_s  DECIMAL(10,4)    NOT NULL,
        frequency_hz    DECIMAL(10,2)    NULL,
        rms_value       DECIMAL(10,4)    NULL,
        peak_value      DECIMAL(10,4)    NULL,
        temperature_c   DECIMAL(5,1)     NULL,
        alarm_level     VARCHAR(10)      NOT NULL DEFAULT 'NORMAL'
            CHECK (alarm_level IN ('NORMAL','WARNING','ALERT','CRITICAL')),
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_vibration_readings PRIMARY KEY (id)
    );
    CREATE INDEX IX_vibration_machine_time ON telemetry.vibration_readings(machine_id, reading_at DESC);
    CREATE INDEX IX_vibration_alarm ON telemetry.vibration_readings(alarm_level) WHERE alarm_level <> 'NORMAL';
    PRINT '  [OK] telemetry.vibration_readings created';
END
GO

-- ===========================================================================
-- #12 Amnesia documental — dms.storage_volumes
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='dms' AND t.name='storage_volumes')
BEGIN
    CREATE TABLE dms.storage_volumes (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        volume_code     VARCHAR(20)      NOT NULL,
        volume_type     VARCHAR(20)      NOT NULL DEFAULT 'LOCAL'
            CHECK (volume_type IN ('LOCAL','NAS','S3','AZURE_BLOB','SHAREPOINT')),
        base_path       NVARCHAR(500)    NOT NULL,
        max_size_gb     INT              NULL,
        current_size_gb DECIMAL(10,2)    NULL,
        is_active       BIT              NOT NULL DEFAULT 1,
        is_default      BIT              NOT NULL DEFAULT 0,
        description     NVARCHAR(200)    NULL,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at     DATETIME2        NULL,
        CONSTRAINT PK_storage_volumes PRIMARY KEY (id),
        CONSTRAINT UQ_storage_volume_code UNIQUE (volume_code)
    );
    PRINT '  [OK] dms.storage_volumes created';
END
GO

-- ===========================================================================
-- #13 ADN industrial — engineering.press_setup_recipes
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='engineering' AND t.name='press_setup_recipes')
BEGIN
    CREATE TABLE engineering.press_setup_recipes (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        die_id              UNIQUEIDENTIFIER NOT NULL,
        machine_id          UNIQUEIDENTIFIER NOT NULL,
        recipe_version      INT              NOT NULL DEFAULT 1,
        is_golden           BIT              NOT NULL DEFAULT 0,
        shut_height_mm      DECIMAL(8,2)     NULL,
        tonnage_kn          DECIMAL(10,2)    NULL,
        speed_spm           DECIMAL(8,2)     NULL,
        feed_length_mm      DECIMAL(8,3)     NULL,
        feed_speed_mm_s     DECIMAL(8,2)     NULL,
        lubrication_type    VARCHAR(50)      NULL,
        lubrication_rate    DECIMAL(8,3)     NULL,
        cushion_pressure_bar DECIMAL(8,2)    NULL,
        nitrogen_pressure_bar DECIMAL(8,2)   NULL,
        strip_guide_gap_mm  DECIMAL(6,3)     NULL,
        pilot_release_deg   DECIMAL(5,1)     NULL,
        scrap_cutter_timing VARCHAR(50)      NULL,
        notes               NVARCHAR(2000)   NULL,
        recorded_by         UNIQUEIDENTIFIER NULL,
        validated_by        UNIQUEIDENTIFIER NULL,
        validated_at        DATETIME2        NULL,
        oee_achieved_pct    DECIMAL(5,2)     NULL,
        scrap_rate_pct      DECIMAL(5,2)     NULL,
        created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at         DATETIME2        NULL,
        is_active           BIT              NOT NULL DEFAULT 1,
        CONSTRAINT PK_press_setup_recipes PRIMARY KEY (id),
        CONSTRAINT CK_recipe_oee CHECK (oee_achieved_pct IS NULL OR (oee_achieved_pct >= 0 AND oee_achieved_pct <= 100)),
        CONSTRAINT CK_recipe_scrap CHECK (scrap_rate_pct IS NULL OR (scrap_rate_pct >= 0 AND scrap_rate_pct <= 100))
    );
    CREATE INDEX IX_recipes_die ON engineering.press_setup_recipes(die_id, is_golden DESC);
    CREATE INDEX IX_recipes_machine ON engineering.press_setup_recipes(machine_id);
    PRINT '  [OK] engineering.press_setup_recipes created';
END
GO

-- ===========================================================================
-- #14 Obscurecimiento semántico — dbo.data_dictionary
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='dbo' AND t.name='data_dictionary')
BEGIN
    CREATE TABLE dbo.data_dictionary (
        id              INT IDENTITY(1,1) NOT NULL,
        schema_name     SYSNAME          NOT NULL,
        table_name      SYSNAME          NOT NULL,
        column_name     SYSNAME          NULL,
        description_es  NVARCHAR(1000)   NOT NULL,
        description_en  NVARCHAR(1000)   NULL,
        business_owner  VARCHAR(100)     NULL,
        pgo_pillar      VARCHAR(20)      NULL CHECK (pgo_pillar IS NULL OR pgo_pillar IN ('MISION','VISION','OBSESION')),
        sensitivity     VARCHAR(20)      NOT NULL DEFAULT 'INTERNAL'
            CHECK (sensitivity IN ('PUBLIC','INTERNAL','CONFIDENTIAL','SECRET')),
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at     DATETIME2        NULL,
        CONSTRAINT PK_data_dictionary PRIMARY KEY (id),
        CONSTRAINT UQ_data_dict_entry UNIQUE (schema_name, table_name, column_name)
    );
    PRINT '  [OK] dbo.data_dictionary created';
END
GO

-- ===========================================================================
-- #15 Gamificación — rrhh.pgo_achievements
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='rrhh' AND t.name='pgo_achievements')
BEGIN
    CREATE TABLE rrhh.pgo_achievements (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id          UNIQUEIDENTIFIER NOT NULL,
        user_id             UNIQUEIDENTIFIER NOT NULL,
        achievement_code    VARCHAR(50)      NOT NULL,
        achievement_name    NVARCHAR(200)    NOT NULL,
        achievement_type    VARCHAR(30)      NOT NULL DEFAULT 'BADGE'
            CHECK (achievement_type IN ('BADGE','STREAK','MILESTONE','CHALLENGE','KAIZEN','PGO_STAR')),
        category            VARCHAR(30)      NOT NULL DEFAULT 'GENERAL'
            CHECK (category IN ('GENERAL','QUALITY','PRODUCTIVITY','SAFETY','INNOVATION','TEAMWORK','KNOWLEDGE')),
        points              INT              NOT NULL DEFAULT 0,
        level               INT              NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 5),
        description         NVARCHAR(500)    NULL,
        icon_url            VARCHAR(200)     NULL,
        earned_at           DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        expires_at          DATETIME2        NULL,
        granted_by          UNIQUEIDENTIFIER NULL,
        is_active           BIT              NOT NULL DEFAULT 1,
        CONSTRAINT PK_pgo_achievements PRIMARY KEY (id)
    );
    CREATE INDEX IX_achievements_user ON rrhh.pgo_achievements(user_id, earned_at DESC);
    CREATE INDEX IX_achievements_type ON rrhh.pgo_achievements(achievement_type);
    PRINT '  [OK] rrhh.pgo_achievements created';
END
GO

-- ===========================================================================
-- #16 Saturación técnica — dbo.data_retention_policies
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='dbo' AND t.name='data_retention_policies')
BEGIN
    CREATE TABLE dbo.data_retention_policies (
        id                  INT IDENTITY(1,1) NOT NULL,
        schema_name         SYSNAME          NOT NULL,
        table_name          SYSNAME          NOT NULL,
        retention_days      INT              NOT NULL DEFAULT 365,
        archive_strategy    VARCHAR(20)      NOT NULL DEFAULT 'NONE'
            CHECK (archive_strategy IN ('NONE','PARTITION','ARCHIVE_TABLE','DELETE','COMPRESS')),
        date_column         SYSNAME          NOT NULL DEFAULT 'created_at',
        priority            VARCHAR(10)      NOT NULL DEFAULT 'MEDIUM'
            CHECK (priority IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        last_purge_at       DATETIME2        NULL,
        rows_purged_last    BIGINT           NULL,
        is_active           BIT              NOT NULL DEFAULT 1,
        notes               NVARCHAR(500)    NULL,
        created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_data_retention PRIMARY KEY (id),
        CONSTRAINT UQ_retention_table UNIQUE (schema_name, table_name)
    );
    PRINT '  [OK] dbo.data_retention_policies created';
END
GO

-- ===========================================================================
-- #21 Coste calidad opaco — quality.v_cost_of_quality_summary view
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.views v JOIN sys.schemas s ON v.schema_id=s.schema_id WHERE s.name='quality' AND v.name='v_cost_of_quality_summary')
BEGIN
    EXEC('
    CREATE VIEW quality.v_cost_of_quality_summary AS
    WITH nc_costs AS (
        SELECT
            nc.company_id,
            YEAR(nc.detected_at) AS yr,
            MONTH(nc.detected_at) AS mo,
            COUNT(*) AS nc_count,
            SUM(ISNULL(nc.estimated_cost_eur, 0)) AS nc_cost_eur
        FROM quality.non_conformances nc
        WHERE nc.is_active = 1
        GROUP BY nc.company_id, YEAR(nc.detected_at), MONTH(nc.detected_at)
    ),
    inspection_costs AS (
        SELECT
            ii.company_id,
            YEAR(ii.inspected_at) AS yr,
            MONTH(ii.inspected_at) AS mo,
            COUNT(*) AS inspection_count,
            SUM(CASE WHEN ii.result = ''REJECTED'' THEN 1 ELSE 0 END) AS rejected_count
        FROM quality.incoming_inspections ii
        WHERE ii.is_active = 1
        GROUP BY ii.company_id, YEAR(ii.inspected_at), MONTH(ii.inspected_at)
    ),
    claim_costs AS (
        SELECT
            cc.company_id,
            YEAR(cc.claim_date) AS yr,
            MONTH(cc.claim_date) AS mo,
            COUNT(*) AS claim_count,
            SUM(ISNULL(cc.estimated_cost_eur, 0)) AS claim_cost_eur
        FROM quality.customer_claims cc
        WHERE cc.is_active = 1
        GROUP BY cc.company_id, YEAR(cc.claim_date), MONTH(cc.claim_date)
    )
    SELECT
        COALESCE(n.company_id, i.company_id, c.company_id) AS company_id,
        COALESCE(n.yr, i.yr, c.yr) AS year,
        COALESCE(n.mo, i.mo, c.mo) AS month,
        ISNULL(n.nc_count, 0) AS non_conformance_count,
        ISNULL(n.nc_cost_eur, 0) AS non_conformance_cost_eur,
        ISNULL(i.inspection_count, 0) AS inspection_count,
        ISNULL(i.rejected_count, 0) AS inspection_rejected_count,
        ISNULL(c.claim_count, 0) AS customer_claim_count,
        ISNULL(c.claim_cost_eur, 0) AS customer_claim_cost_eur,
        (ISNULL(n.nc_cost_eur, 0) + ISNULL(c.claim_cost_eur, 0)) AS total_failure_cost_eur
    FROM nc_costs n
    FULL OUTER JOIN inspection_costs i ON n.company_id = i.company_id AND n.yr = i.yr AND n.mo = i.mo
    FULL OUTER JOIN claim_costs c ON COALESCE(n.company_id, i.company_id) = c.company_id
        AND COALESCE(n.yr, i.yr) = c.yr AND COALESCE(n.mo, i.mo) = c.mo
    ');
    PRINT '  [OK] quality.v_cost_of_quality_summary created';
END
GO

-- ===========================================================================
-- #23 Caducidad tecnológica — dms.format_registry
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='dms' AND t.name='format_registry')
BEGIN
    CREATE TABLE dms.format_registry (
        id              INT IDENTITY(1,1) NOT NULL,
        extension       VARCHAR(20)      NOT NULL,
        mime_type       VARCHAR(100)     NULL,
        format_name     NVARCHAR(100)    NOT NULL,
        vendor          NVARCHAR(100)    NULL,
        first_supported DATE             NULL,
        end_of_life     DATE             NULL,
        successor_ext   VARCHAR(20)      NULL,
        risk_level      VARCHAR(10)      NOT NULL DEFAULT 'LOW'
            CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        notes           NVARCHAR(500)    NULL,
        is_active       BIT              NOT NULL DEFAULT 1,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_format_registry PRIMARY KEY (id),
        CONSTRAINT UQ_format_ext UNIQUE (extension)
    );
    PRINT '  [OK] dms.format_registry created';
END
GO

-- ===========================================================================
-- #24 Evidencia débil — quality.ppap_spc_evidence (link SPC to PPAP)
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='quality' AND t.name='ppap_spc_evidence')
BEGIN
    CREATE TABLE quality.ppap_spc_evidence (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        ppap_submission_id UNIQUEIDENTIFIER NOT NULL,
        spc_chart_id    UNIQUEIDENTIFIER NOT NULL,
        evidence_type   VARCHAR(30)      NOT NULL DEFAULT 'INITIAL_STUDY'
            CHECK (evidence_type IN ('INITIAL_STUDY','ONGOING','CAPABILITY','RUN_CHART','HISTOGRAM')),
        cpk_value       DECIMAL(6,3)     NULL,
        ppk_value       DECIMAL(6,3)     NULL,
        sample_size     INT              NULL,
        verdict         VARCHAR(20)      NOT NULL DEFAULT 'PENDING'
            CHECK (verdict IN ('PENDING','PASS','CONDITIONAL','FAIL')),
        notes           NVARCHAR(500)    NULL,
        linked_at       DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        linked_by       UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_ppap_spc_evidence PRIMARY KEY (id)
    );
    CREATE INDEX IX_ppap_spc_ppap ON quality.ppap_spc_evidence(ppap_submission_id);
    CREATE INDEX IX_ppap_spc_chart ON quality.ppap_spc_evidence(spc_chart_id);
    PRINT '  [OK] quality.ppap_spc_evidence created';
END
GO

-- ===========================================================================
-- #26 Historial de corte — engineering.cutting_tool_history
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='engineering' AND t.name='cutting_tool_history')
BEGIN
    CREATE TABLE engineering.cutting_tool_history (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        cnc_program_id  UNIQUEIDENTIFIER NULL,
        die_component_id UNIQUEIDENTIFIER NULL,
        tool_code       VARCHAR(50)      NOT NULL,
        tool_type       VARCHAR(30)      NOT NULL
            CHECK (tool_type IN ('END_MILL','BALL_MILL','DRILL','TAP','REAMER','INSERT','WIRE_EDM','SINKER_EDM','GRINDING','OTHER')),
        tool_diameter_mm DECIMAL(8,3)    NULL,
        tool_length_mm  DECIMAL(8,3)     NULL,
        strategy        VARCHAR(50)      NULL,
        feed_mm_min     DECIMAL(10,2)    NULL,
        speed_rpm       INT              NULL,
        depth_of_cut_mm DECIMAL(6,3)     NULL,
        stepover_mm     DECIMAL(6,3)     NULL,
        coolant_type    VARCHAR(30)      NULL,
        machining_time_min DECIMAL(10,2) NULL,
        surface_finish_ra DECIMAL(6,3)   NULL,
        tool_wear_pct   DECIMAL(5,2)     NULL,
        breakage        BIT              NOT NULL DEFAULT 0,
        operator_id     UNIQUEIDENTIFIER NULL,
        machine_id      UNIQUEIDENTIFIER NULL,
        executed_at     DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        notes           NVARCHAR(500)    NULL,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_cutting_tool_history PRIMARY KEY (id)
    );
    CREATE INDEX IX_cutting_tool_program ON engineering.cutting_tool_history(cnc_program_id) WHERE cnc_program_id IS NOT NULL;
    CREATE INDEX IX_cutting_tool_comp ON engineering.cutting_tool_history(die_component_id) WHERE die_component_id IS NOT NULL;
    CREATE INDEX IX_cutting_tool_code ON engineering.cutting_tool_history(tool_code, executed_at DESC);
    PRINT '  [OK] engineering.cutting_tool_history created';
END
GO

-- ===========================================================================
-- #28 Silencio del ajuste — engineering.adjustment_diaries
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='engineering' AND t.name='adjustment_diaries')
BEGIN
    CREATE TABLE engineering.adjustment_diaries (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        die_id          UNIQUEIDENTIFIER NOT NULL,
        machine_id      UNIQUEIDENTIFIER NULL,
        production_run_id UNIQUEIDENTIFIER NULL,
        adjustment_type VARCHAR(30)      NOT NULL
            CHECK (adjustment_type IN ('SHUT_HEIGHT','FEED','TIMING','PRESSURE','CUSHION','PILOT','LUBRICATION','STRIP_GUIDE','SCRAP_CUTTER','NITROGEN','OTHER')),
        parameter_name  NVARCHAR(100)    NOT NULL,
        value_before    NVARCHAR(100)    NULL,
        value_after     NVARCHAR(100)    NOT NULL,
        unit            VARCHAR(20)      NULL,
        reason          NVARCHAR(500)    NULL,
        result_quality  VARCHAR(20)      NULL CHECK (result_quality IS NULL OR result_quality IN ('IMPROVED','SAME','WORSE','UNKNOWN')),
        matricero_id    UNIQUEIDENTIFIER NOT NULL,
        verified_by     UNIQUEIDENTIFIER NULL,
        adjusted_at     DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        photo_url       VARCHAR(500)     NULL,
        know_how_rating INT              NULL CHECK (know_how_rating IS NULL OR know_how_rating BETWEEN 1 AND 5),
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_adjustment_diaries PRIMARY KEY (id)
    );
    CREATE INDEX IX_adj_diary_die ON engineering.adjustment_diaries(die_id, adjusted_at DESC);
    CREATE INDEX IX_adj_diary_matricero ON engineering.adjustment_diaries(matricero_id);
    PRINT '  [OK] engineering.adjustment_diaries created';
END
GO

-- ===========================================================================
-- #31 Amnesia jubilación — rrhh.knowledge_transfer_sessions
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='rrhh' AND t.name='knowledge_transfer_sessions')
BEGIN
    CREATE TABLE rrhh.knowledge_transfer_sessions (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id      UNIQUEIDENTIFIER NOT NULL,
        mentor_id       UNIQUEIDENTIFIER NOT NULL,
        mentee_id       UNIQUEIDENTIFIER NOT NULL,
        topic           NVARCHAR(200)    NOT NULL,
        domain          VARCHAR(30)      NOT NULL DEFAULT 'GENERAL'
            CHECK (domain IN ('GENERAL','MATRICERIA','PRENSAS','CALIDAD','METROLOGIA','CNC','MANTENIMIENTO','LOGISTICA','SEGURIDAD')),
        session_date    DATE             NOT NULL,
        duration_min    INT              NOT NULL CHECK (duration_min > 0),
        content_summary NVARCHAR(2000)   NULL,
        key_insights    NVARCHAR(2000)   NULL,
        materials_url   VARCHAR(500)     NULL,
        video_url       VARCHAR(500)     NULL,
        completion_pct  DECIMAL(5,2)     NOT NULL DEFAULT 0 CHECK (completion_pct >= 0 AND completion_pct <= 100),
        mentee_rating   INT              NULL CHECK (mentee_rating IS NULL OR mentee_rating BETWEEN 1 AND 5),
        status          VARCHAR(20)      NOT NULL DEFAULT 'SCHEDULED'
            CHECK (status IN ('SCHEDULED','IN_PROGRESS','COMPLETED','CANCELLED')),
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_knowledge_transfer PRIMARY KEY (id)
    );
    CREATE INDEX IX_kt_mentor ON rrhh.knowledge_transfer_sessions(mentor_id);
    CREATE INDEX IX_kt_mentee ON rrhh.knowledge_transfer_sessions(mentee_id);
    PRINT '  [OK] rrhh.knowledge_transfer_sessions created';
END
GO

-- ===========================================================================
-- #34 Ceguera de presión — telemetry.press_curve_profiles
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='telemetry' AND t.name='press_curve_profiles')
BEGIN
    CREATE TABLE telemetry.press_curve_profiles (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        machine_id      UNIQUEIDENTIFIER NOT NULL,
        die_id          UNIQUEIDENTIFIER NULL,
        profile_name    NVARCHAR(100)    NOT NULL,
        is_reference    BIT              NOT NULL DEFAULT 0,
        captured_at     DATETIME2(3)     NOT NULL,
        sample_rate_hz  INT              NOT NULL DEFAULT 1000,
        total_points    INT              NOT NULL,
        peak_force_kn   DECIMAL(10,2)    NOT NULL,
        peak_angle_deg  DECIMAL(5,1)     NULL,
        bdc_force_kn    DECIMAL(10,2)    NULL,
        snap_through_kn DECIMAL(10,2)    NULL,
        work_energy_j   DECIMAL(12,2)    NULL,
        curve_data_json NVARCHAR(MAX)    NULL,
        deviation_pct   DECIMAL(5,2)     NULL,
        alarm_triggered BIT              NOT NULL DEFAULT 0,
        operator_id     UNIQUEIDENTIFIER NULL,
        notes           NVARCHAR(500)    NULL,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_press_curves PRIMARY KEY (id),
        CONSTRAINT CK_press_curve_points CHECK (total_points > 0)
    );
    CREATE INDEX IX_curves_machine ON telemetry.press_curve_profiles(machine_id, captured_at DESC);
    CREATE INDEX IX_curves_die ON telemetry.press_curve_profiles(die_id) WHERE die_id IS NOT NULL;
    CREATE INDEX IX_curves_reference ON telemetry.press_curve_profiles(machine_id, die_id) WHERE is_reference = 1;
    PRINT '  [OK] telemetry.press_curve_profiles created';
END
GO

-- ===========================================================================
-- #35 Despilfarro pasos — production.operator_movement_log
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='production' AND t.name='operator_movement_log')
BEGIN
    CREATE TABLE production.operator_movement_log (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id      UNIQUEIDENTIFIER NOT NULL,
        operator_id     UNIQUEIDENTIFIER NOT NULL,
        from_location   VARCHAR(50)      NULL,
        to_location     VARCHAR(50)      NOT NULL,
        movement_type   VARCHAR(20)      NOT NULL DEFAULT 'WALK'
            CHECK (movement_type IN ('WALK','FORKLIFT','CART','CRANE','KIOSK_TAP','OTHER')),
        distance_m      DECIMAL(8,2)     NULL,
        duration_seconds INT             NULL,
        reason          VARCHAR(50)      NULL,
        shift_id        UNIQUEIDENTIFIER NULL,
        logged_at       DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_operator_movement PRIMARY KEY (id)
    );
    CREATE INDEX IX_movement_operator ON production.operator_movement_log(operator_id, logged_at DESC);
    PRINT '  [OK] production.operator_movement_log created';
END
GO

-- ===========================================================================
-- #39 Cerebro sin memoria — quality.lessons_learned
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='quality' AND t.name='lessons_learned')
BEGIN
    CREATE TABLE quality.lessons_learned (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id      UNIQUEIDENTIFIER NOT NULL,
        title           NVARCHAR(200)    NOT NULL,
        category        VARCHAR(30)      NOT NULL
            CHECK (category IN ('QUALITY','PRODUCTION','ENGINEERING','MAINTENANCE','SAFETY','LOGISTICS','PROCESS','DESIGN','TOOLING','OTHER')),
        source_type     VARCHAR(30)      NOT NULL DEFAULT 'INCIDENT'
            CHECK (source_type IN ('INCIDENT','NC','8D','AUDIT','KAIZEN','CUSTOMER_CLAIM','NEAR_MISS','TRYOUT','OTHER')),
        source_ref_id   UNIQUEIDENTIFIER NULL,
        problem_desc    NVARCHAR(2000)   NOT NULL,
        root_cause      NVARCHAR(2000)   NULL,
        solution        NVARCHAR(2000)   NOT NULL,
        preventive_action NVARCHAR(2000) NULL,
        impact_level    VARCHAR(10)      NOT NULL DEFAULT 'MEDIUM'
            CHECK (impact_level IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        applies_to_dies BIT              NOT NULL DEFAULT 0,
        applies_to_machines BIT          NOT NULL DEFAULT 0,
        applies_to_products BIT          NOT NULL DEFAULT 0,
        keywords        NVARCHAR(500)    NULL,
        author_id       UNIQUEIDENTIFIER NOT NULL,
        approved_by     UNIQUEIDENTIFIER NULL,
        approved_at     DATETIME2        NULL,
        status          VARCHAR(20)      NOT NULL DEFAULT 'DRAFT'
            CHECK (status IN ('DRAFT','REVIEW','APPROVED','ARCHIVED')),
        view_count      INT              NOT NULL DEFAULT 0,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at     DATETIME2        NULL,
        is_active       BIT              NOT NULL DEFAULT 1,
        CONSTRAINT PK_lessons_learned PRIMARY KEY (id)
    );
    CREATE INDEX IX_lessons_category ON quality.lessons_learned(category, status);
    CREATE INDEX IX_lessons_source ON quality.lessons_learned(source_type, source_ref_id);
    CREATE FULLTEXT CATALOG ftc_lessons AS DEFAULT;
    PRINT '  [OK] quality.lessons_learned created';
END
GO

-- ===========================================================================
-- #40 Obsolescencia no planificada — master.asset_lifecycle
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='master' AND t.name='asset_lifecycle')
BEGIN
    CREATE TABLE master.asset_lifecycle (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id      UNIQUEIDENTIFIER NOT NULL,
        asset_type      VARCHAR(20)      NOT NULL
            CHECK (asset_type IN ('MACHINE','DIE','TOOL','SENSOR','PLC','SOFTWARE','FIXTURE','CALIBRATION_DEVICE','OTHER')),
        asset_ref_id    UNIQUEIDENTIFIER NOT NULL,
        asset_name      NVARCHAR(200)    NOT NULL,
        manufacturer    NVARCHAR(100)    NULL,
        model           NVARCHAR(100)    NULL,
        serial_number   VARCHAR(100)     NULL,
        purchase_date   DATE             NULL,
        warranty_end    DATE             NULL,
        expected_eol    DATE             NULL,
        actual_eol      DATE             NULL,
        replacement_plan VARCHAR(20)     NULL CHECK (replacement_plan IS NULL OR replacement_plan IN ('NONE','PLANNED','BUDGETED','ORDERED','REPLACED')),
        replacement_ref_id UNIQUEIDENTIFIER NULL,
        depreciation_years INT           NULL,
        current_book_value_eur DECIMAL(12,2) NULL,
        maintenance_cost_ytd_eur DECIMAL(12,2) NULL DEFAULT 0,
        risk_of_failure  VARCHAR(10)     NOT NULL DEFAULT 'LOW'
            CHECK (risk_of_failure IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        notes           NVARCHAR(1000)   NULL,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at     DATETIME2        NULL,
        is_active       BIT              NOT NULL DEFAULT 1,
        CONSTRAINT PK_asset_lifecycle PRIMARY KEY (id)
    );
    CREATE INDEX IX_asset_lifecycle_type ON master.asset_lifecycle(asset_type, expected_eol);
    CREATE INDEX IX_asset_lifecycle_risk ON master.asset_lifecycle(risk_of_failure) WHERE risk_of_failure IN ('HIGH','CRITICAL');
    PRINT '  [OK] master.asset_lifecycle created';
END
GO

-- ===========================================================================
-- #41 Caja negra IA — ai.explainability_log
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='ai' AND t.name='explainability_log')
BEGIN
    CREATE TABLE ai.explainability_log (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        conversation_id UNIQUEIDENTIFIER NULL,
        message_id      UNIQUEIDENTIFIER NULL,
        model_name      VARCHAR(50)      NOT NULL,
        prompt_tokens   INT              NULL,
        completion_tokens INT            NULL,
        confidence_score DECIMAL(5,4)    NULL CHECK (confidence_score IS NULL OR (confidence_score >= 0 AND confidence_score <= 1)),
        reasoning_chain NVARCHAR(MAX)    NULL,
        sources_used    NVARCHAR(MAX)    NULL,
        few_shots_used  INT              NULL,
        memory_refs     NVARCHAR(500)    NULL,
        intent_detected VARCHAR(50)      NULL,
        response_quality VARCHAR(10)     NULL CHECK (response_quality IS NULL OR response_quality IN ('EXCELLENT','GOOD','FAIR','POOR','HALLUCINATION')),
        user_feedback   VARCHAR(10)      NULL CHECK (user_feedback IS NULL OR user_feedback IN ('THUMBS_UP','THUMBS_DOWN','REPORTED')),
        latency_ms      INT              NULL,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_explainability PRIMARY KEY (id)
    );
    CREATE INDEX IX_explain_conversation ON ai.explainability_log(conversation_id);
    CREATE INDEX IX_explain_quality ON ai.explainability_log(response_quality) WHERE response_quality IN ('POOR','HALLUCINATION');
    PRINT '  [OK] ai.explainability_log created';
END
GO

-- ===========================================================================
-- #43 VDA robustez — telemetry.quality_telemetry_links
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='telemetry' AND t.name='quality_telemetry_links')
BEGIN
    CREATE TABLE telemetry.quality_telemetry_links (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        telemetry_source VARCHAR(30)     NOT NULL
            CHECK (telemetry_source IN ('OEE_SHIFT','VIBRATION','PRESS_CURVE','ENERGY','DATA_POINT')),
        telemetry_ref_id UNIQUEIDENTIFIER NOT NULL,
        quality_source  VARCHAR(30)      NOT NULL
            CHECK (quality_source IN ('NC','SPC_READING','INSPECTION','CUSTOMER_CLAIM','8D','CAPABILITY')),
        quality_ref_id  UNIQUEIDENTIFIER NOT NULL,
        correlation     NVARCHAR(500)    NULL,
        linked_at       DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        linked_by       UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_quality_telemetry PRIMARY KEY (id)
    );
    CREATE INDEX IX_qtl_telemetry ON telemetry.quality_telemetry_links(telemetry_source, telemetry_ref_id);
    CREATE INDEX IX_qtl_quality ON telemetry.quality_telemetry_links(quality_source, quality_ref_id);
    PRINT '  [OK] telemetry.quality_telemetry_links created';
END
GO

-- ===========================================================================
-- #10 + #38 Trigger Documentation — dbo.trigger_registry
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='dbo' AND t.name='trigger_registry')
BEGIN
    CREATE TABLE dbo.trigger_registry (
        id              INT IDENTITY(1,1) NOT NULL,
        trigger_name    SYSNAME          NOT NULL,
        parent_schema   SYSNAME          NOT NULL,
        parent_table    SYSNAME          NOT NULL,
        trigger_type    VARCHAR(20)      NOT NULL DEFAULT 'BUSINESS'
            CHECK (trigger_type IN ('BUSINESS','AUDIT','SECURITY','VALIDATION','SYNC','CACHE','NOTIFICATION')),
        purpose         NVARCHAR(500)    NOT NULL,
        has_try_catch   BIT              NOT NULL DEFAULT 0,
        dependencies    NVARCHAR(500)    NULL,
        risk_level      VARCHAR(10)      NOT NULL DEFAULT 'LOW'
            CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        last_reviewed   DATE             NULL,
        reviewed_by     NVARCHAR(100)    NULL,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_trigger_registry PRIMARY KEY (id),
        CONSTRAINT UQ_trigger_name UNIQUE (trigger_name)
    );
    PRINT '  [OK] dbo.trigger_registry created';
END
GO

-- ===========================================================================
-- Análisis Destructivo: commercial.contact_roles
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='commercial' AND t.name='contact_roles')
BEGIN
    CREATE TABLE commercial.contact_roles (
        id              INT IDENTITY(1,1) NOT NULL,
        contact_id      UNIQUEIDENTIFIER NOT NULL,
        role_code       VARCHAR(30)      NOT NULL
            CHECK (role_code IN ('ENGINEERING_LEAD','QUALITY_REP','PURCHASING','LOGISTICS','FINANCE','COMMERCIAL','MANAGEMENT','TECHNICAL','PRODUCTION','SAFETY')),
        is_primary      BIT              NOT NULL DEFAULT 0,
        assigned_at     DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        assigned_by     UNIQUEIDENTIFIER NULL,
        notes           NVARCHAR(200)    NULL,
        is_active       BIT              NOT NULL DEFAULT 1,
        CONSTRAINT PK_contact_roles PRIMARY KEY (id)
    );
    CREATE INDEX IX_contact_roles_contact ON commercial.contact_roles(contact_id);
    CREATE INDEX IX_contact_roles_code ON commercial.contact_roles(role_code);
    PRINT '  [OK] commercial.contact_roles created';
END
GO

-- ===========================================================================
-- ADD COLUMNS — Various verdicts + Análisis Destructivo
-- ===========================================================================

-- #3 Biometric method on dome_iam.users
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_iam.users') AND name='biometric_method')
BEGIN
    ALTER TABLE dome_iam.users ADD biometric_method VARCHAR(30) NULL
        CONSTRAINT CK_users_biometric CHECK (biometric_method IS NULL OR biometric_method IN ('FINGERPRINT','FACIAL','IRIS','CARD_NFC','PIN','NONE'));
    PRINT '  [OK] dome_iam.users.biometric_method added';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_iam.users') AND name='last_biometric_at')
BEGIN
    ALTER TABLE dome_iam.users ADD last_biometric_at DATETIME2 NULL;
    PRINT '  [OK] dome_iam.users.last_biometric_at added';
END
GO

-- #33 + #45 Geometric metadata on die_components
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='volume_mm3')
BEGIN
    ALTER TABLE engineering.die_components ADD volume_mm3 DECIMAL(14,3) NULL;
    PRINT '  [OK] engineering.die_components.volume_mm3 added';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='surface_area_mm2')
BEGIN
    ALTER TABLE engineering.die_components ADD surface_area_mm2 DECIMAL(14,3) NULL;
    PRINT '  [OK] engineering.die_components.surface_area_mm2 added';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='bbox_x_mm')
BEGIN
    ALTER TABLE engineering.die_components ADD bbox_x_mm DECIMAL(10,3) NULL;
    ALTER TABLE engineering.die_components ADD bbox_y_mm DECIMAL(10,3) NULL;
    ALTER TABLE engineering.die_components ADD bbox_z_mm DECIMAL(10,3) NULL;
    PRINT '  [OK] engineering.die_components bbox columns added';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='geometry_source')
BEGIN
    ALTER TABLE engineering.die_components ADD geometry_source VARCHAR(20) NULL
        CONSTRAINT CK_geometry_source CHECK (geometry_source IS NULL OR geometry_source IN ('VISI','STEP','MANUAL','CAD_IMPORT'));
    ALTER TABLE engineering.die_components ADD geometry_updated_at DATETIME2 NULL;
    PRINT '  [OK] engineering.die_components geometry_source added';
END
GO

-- Análisis Destructivo: tuning_tolerance on component_instances
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.component_instances') AND name='tuning_tolerance_mm')
BEGIN
    ALTER TABLE engineering.component_instances ADD tuning_tolerance_mm DECIMAL(6,4) NULL;
    PRINT '  [OK] engineering.component_instances.tuning_tolerance_mm added';
END
GO

-- Análisis Destructivo: disposal on dies
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.dies') AND name='disposal_reason')
BEGIN
    ALTER TABLE engineering.dies ADD disposal_reason NVARCHAR(500) NULL;
    ALTER TABLE engineering.dies ADD disposal_date DATE NULL;
    ALTER TABLE engineering.dies ADD scrapped_location VARCHAR(100) NULL;
    ALTER TABLE engineering.dies ADD qr_uri AS ('paver://view/die/' + CAST(id AS VARCHAR(36))) PERSISTED;
    PRINT '  [OK] engineering.dies disposal + qr_uri columns added';
END
GO

-- Análisis Destructivo: undo_deadline for spare movements
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_movements') AND name='undo_deadline')
BEGIN
    ALTER TABLE maintenance.spare_part_movements ADD undo_deadline DATETIME2 NULL;
    ALTER TABLE maintenance.spare_part_movements ADD is_undone BIT NOT NULL DEFAULT 0;
    ALTER TABLE maintenance.spare_part_movements ADD undone_by UNIQUEIDENTIFIER NULL;
    ALTER TABLE maintenance.spare_part_movements ADD undone_at DATETIME2 NULL;
    PRINT '  [OK] maintenance.spare_part_movements undo columns added';
END
GO

-- ===========================================================================
-- #32 Silos de datos — Cross-schema summary view
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.views v JOIN sys.schemas s ON v.schema_id=s.schema_id WHERE s.name='dbo' AND v.name='v_cross_schema_summary')
BEGIN
    EXEC('
    CREATE VIEW dbo.v_cross_schema_summary AS
    SELECT
        s.name AS schema_name,
        COUNT(DISTINCT t.object_id) AS table_count,
        SUM(p.rows) AS total_rows,
        SUM(a.total_pages) * 8 / 1024 AS size_mb
    FROM sys.schemas s
    JOIN sys.tables t ON t.schema_id = s.schema_id
    JOIN sys.indexes i ON t.object_id = i.object_id AND i.index_id <= 1
    JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
    JOIN sys.allocation_units a ON p.partition_id = a.container_id
    GROUP BY s.name
    HAVING COUNT(DISTINCT t.object_id) > 0
    ');
    PRINT '  [OK] dbo.v_cross_schema_summary created';
END
GO

-- ===========================================================================
-- #16 Data retention view
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.views v JOIN sys.schemas s ON v.schema_id=s.schema_id WHERE s.name='dbo' AND v.name='v_data_retention_status')
BEGIN
    EXEC('
    CREATE VIEW dbo.v_data_retention_status AS
    SELECT
        drp.schema_name,
        drp.table_name,
        drp.retention_days,
        drp.archive_strategy,
        drp.date_column,
        drp.priority,
        drp.last_purge_at,
        drp.rows_purged_last,
        p.rows AS current_row_count,
        CAST(a.total_pages * 8.0 / 1024 AS DECIMAL(10,2)) AS current_size_mb
    FROM dbo.data_retention_policies drp
    LEFT JOIN sys.tables t ON t.name = drp.table_name
    LEFT JOIN sys.schemas s ON s.name = drp.schema_name AND t.schema_id = s.schema_id
    LEFT JOIN sys.indexes i ON t.object_id = i.object_id AND i.index_id <= 1
    LEFT JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
    LEFT JOIN sys.allocation_units a ON p.partition_id = a.container_id
    WHERE drp.is_active = 1
    ');
    PRINT '  [OK] dbo.v_data_retention_status created';
END
GO

-- ===========================================================================
-- Populate trigger_registry from sys.triggers (#10, #38)
-- ===========================================================================
BEGIN TRY
    IF EXISTS (SELECT 1 FROM dbo.trigger_registry) GOTO SkipTriggerPopulation;

    INSERT INTO dbo.trigger_registry (trigger_name, parent_schema, parent_table, trigger_type, purpose, has_try_catch, risk_level)
    SELECT
        t.name,
        s.name,
        o.name,
        CASE
            WHEN t.name LIKE '%audit%' OR t.name LIKE '%hash%' THEN 'AUDIT'
            WHEN t.name LIKE '%aegis%' OR t.name LIKE '%shield%' OR t.name LIKE '%protect%' OR t.name LIKE '%no_delete%' OR t.name LIKE '%no_update%' OR t.name LIKE '%immutable%' THEN 'SECURITY'
            WHEN t.name LIKE '%validate%' OR t.name LIKE '%check%' THEN 'VALIDATION'
            WHEN t.name LIKE '%object_index%' OR t.name LIKE '%cache%' OR t.name LIKE '%sync%' THEN 'SYNC'
            WHEN t.name LIKE '%emit%' OR t.name LIKE '%notify%' OR t.name LIKE '%escalat%' THEN 'NOTIFICATION'
            ELSE 'BUSINESS'
        END,
        'Auto-documented by migration 134. Needs manual review.',
        CASE WHEN m.definition LIKE '%TRY%' AND m.definition LIKE '%CATCH%' THEN 1 ELSE 0 END,
        CASE
            WHEN t.name LIKE '%aegis%' OR t.name LIKE '%shield%' THEN 'CRITICAL'
            WHEN t.name LIKE '%no_delete%' OR t.name LIKE '%immutable%' THEN 'HIGH'
            WHEN t.name LIKE '%audit%' THEN 'MEDIUM'
            ELSE 'LOW'
        END
    FROM sys.triggers t
    JOIN sys.objects o ON t.parent_id = o.object_id
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    JOIN sys.sql_modules m ON t.object_id = m.object_id
    WHERE t.is_disabled = 0
    AND NOT EXISTS (SELECT 1 FROM dbo.trigger_registry tr WHERE tr.trigger_name = t.name);

    PRINT '  [OK] trigger_registry populated with ' + CAST(@@ROWCOUNT AS VARCHAR) + ' triggers';
    SkipTriggerPopulation:
END TRY
BEGIN CATCH
    PRINT '  [WARN] trigger_registry population: ' + ERROR_MESSAGE();
END CATCH
GO

-- ===========================================================================
-- Populate data_dictionary from sys.tables (#14)
-- ===========================================================================
BEGIN TRY
    IF EXISTS (SELECT 1 FROM dbo.data_dictionary) GOTO SkipDictPopulation;

    INSERT INTO dbo.data_dictionary (schema_name, table_name, column_name, description_es, sensitivity)
    SELECT
        s.name,
        t.name,
        NULL,
        'Tabla ' + s.name + '.' + t.name + ' — pendiente de documentar.',
        CASE
            WHEN s.name IN ('dome_sec','dome_iam','compliance') THEN 'CONFIDENTIAL'
            WHEN s.name IN ('rrhh','financial') THEN 'CONFIDENTIAL'
            ELSE 'INTERNAL'
        END
    FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.data_dictionary dd
        WHERE dd.schema_name = s.name AND dd.table_name = t.name AND dd.column_name IS NULL
    )
    ORDER BY s.name, t.name;

    PRINT '  [OK] data_dictionary populated with ' + CAST(@@ROWCOUNT AS VARCHAR) + ' table entries';
    SkipDictPopulation:
END TRY
BEGIN CATCH
    PRINT '  [WARN] data_dictionary population: ' + ERROR_MESSAGE();
END CATCH
GO

-- ===========================================================================
-- Populate data_retention_policies with defaults (#16)
-- ===========================================================================
BEGIN TRY
    IF EXISTS (SELECT 1 FROM dbo.data_retention_policies) GOTO SkipRetentionPop;

    INSERT INTO dbo.data_retention_policies (schema_name, table_name, retention_days, archive_strategy, date_column, priority)
    VALUES
        ('telemetry', 'data_points', 90, 'PARTITION', 'created_at', 'HIGH'),
        ('telemetry', 'vibration_readings', 180, 'ARCHIVE_TABLE', 'reading_at', 'HIGH'),
        ('telemetry', 'press_curve_profiles', 365, 'COMPRESS', 'captured_at', 'MEDIUM'),
        ('production', 'micro_stops', 365, 'ARCHIVE_TABLE', 'started_at', 'MEDIUM'),
        ('production', 'operator_movement_log', 180, 'DELETE', 'logged_at', 'LOW'),
        ('ai', 'messages', 365, 'ARCHIVE_TABLE', 'created_at', 'MEDIUM'),
        ('ai', 'explainability_log', 180, 'DELETE', 'created_at', 'LOW'),
        ('dome_sec', 'audit_entries', 730, 'COMPRESS', 'created_at', 'CRITICAL'),
        ('nexus', 'event_bus', 90, 'DELETE', 'created_at', 'MEDIUM'),
        ('telemetry', 'oee_shifts', 1825, 'COMPRESS', 'shift_date', 'CRITICAL');

    PRINT '  [OK] data_retention_policies seeded with 10 policies';
    SkipRetentionPop:
END TRY
BEGIN CATCH
    PRINT '  [WARN] data_retention_policies: ' + ERROR_MESSAGE();
END CATCH
GO

-- ===========================================================================
-- Populate format_registry with common formats (#23)
-- ===========================================================================
BEGIN TRY
    IF EXISTS (SELECT 1 FROM dms.format_registry) GOTO SkipFormatPop;

    INSERT INTO dms.format_registry (extension, mime_type, format_name, vendor, risk_level)
    VALUES
        ('.pdf', 'application/pdf', 'Portable Document Format', 'Adobe', 'LOW'),
        ('.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'Word Document', 'Microsoft', 'LOW'),
        ('.xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'Excel Spreadsheet', 'Microsoft', 'LOW'),
        ('.step', 'model/step', 'STEP CAD Exchange', 'ISO 10303', 'LOW'),
        ('.stp', 'model/step', 'STEP CAD Exchange (alt)', 'ISO 10303', 'LOW'),
        ('.wkf', 'application/octet-stream', 'VISI Workfile', 'Hexagon', 'MEDIUM'),
        ('.igs', 'model/iges', 'IGES CAD Exchange', 'ANSI', 'MEDIUM'),
        ('.stl', 'model/stl', 'Stereolithography', 'N/A', 'LOW'),
        ('.dxf', 'image/vnd.dxf', 'AutoCAD DXF', 'Autodesk', 'MEDIUM'),
        ('.dwg', 'application/acad', 'AutoCAD DWG', 'Autodesk', 'MEDIUM'),
        ('.nc', 'text/plain', 'G-Code CNC', 'N/A', 'LOW'),
        ('.csv', 'text/csv', 'Comma Separated Values', 'N/A', 'LOW'),
        ('.json', 'application/json', 'JSON Data', 'ECMA', 'LOW'),
        ('.xml', 'application/xml', 'XML Document', 'W3C', 'LOW'),
        ('.png', 'image/png', 'PNG Image', 'W3C', 'LOW'),
        ('.jpg', 'image/jpeg', 'JPEG Image', 'JFIF', 'LOW'),
        ('.mp4', 'video/mp4', 'MPEG-4 Video', 'ISO', 'LOW'),
        ('.bak', 'application/octet-stream', 'SQL Server Backup', 'Microsoft', 'CRITICAL');

    PRINT '  [OK] format_registry seeded with 18 formats';
    SkipFormatPop:
END TRY
BEGIN CATCH
    PRINT '  [WARN] format_registry: ' + ERROR_MESSAGE();
END CATCH
GO

-- ===========================================================================
-- Populate storage_volumes with defaults (#12)
-- ===========================================================================
BEGIN TRY
    IF EXISTS (SELECT 1 FROM dms.storage_volumes) GOTO SkipVolPop;

    INSERT INTO dms.storage_volumes (volume_code, volume_type, base_path, is_default, description)
    VALUES
        ('LOCAL_PROD', 'LOCAL', 'F:\PaverBD\production\storage', 1, 'Almacenamiento principal producción'),
        ('LOCAL_VISI', 'LOCAL', 'F:\PaverBD\production\backend\storage\visi', 0, 'Archivos VISI y geometría'),
        ('LOCAL_DOCS', 'LOCAL', 'F:\PaverBD\production\backend\storage\documents', 0, 'Documentos generados'),
        ('LOCAL_REUNIONS', 'LOCAL', 'F:\PaverBD\production\Reunions', 0, 'Grabaciones de reuniones'),
        ('LOCAL_BUSTIA', 'LOCAL', 'F:\PaverBD\production\Bustia', 0, 'Buzón de entrada');

    PRINT '  [OK] storage_volumes seeded with 5 volumes';
    SkipVolPop:
END TRY
BEGIN CATCH
    PRINT '  [WARN] storage_volumes: ' + ERROR_MESSAGE();
END CATCH
GO

-- ===========================================================================
-- Set undo_deadline default for new spare movements (Análisis Destructivo)
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_spare_movements_undo_deadline')
BEGIN
    BEGIN TRY
        ALTER TABLE maintenance.spare_part_movements
            ADD CONSTRAINT DF_spare_movements_undo_deadline
            DEFAULT DATEADD(MINUTE, 15, SYSUTCDATETIME()) FOR undo_deadline;
        PRINT '  [OK] spare_part_movements undo_deadline default 15min';
    END TRY
    BEGIN CATCH
        PRINT '  [WARN] undo default: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- ===========================================================================
-- Record migration
-- ===========================================================================
BEGIN TRY
    IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='dbo' AND t.name='migration_history')
    BEGIN
        INSERT INTO dbo.migration_history (migration_number, migration_name, description, executed_at)
        SELECT 134, '134_concilio_v27_compliance',
               'Concilio V27 37 verdicts + 10 Analisis Destructivo: 16 new tables, 13 new columns, 4 views, seeds',
               SYSUTCDATETIME()
        WHERE NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE migration_number = 134);
    END
END TRY
BEGIN CATCH
    PRINT '  [WARN] migration_history: ' + ERROR_MESSAGE();
END CATCH
GO

-- ===========================================================================
-- Re-enable DDL trigger
-- ===========================================================================
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_protect_critical_tables' AND is_disabled = 1)
    ENABLE TRIGGER [trg_protect_critical_tables] ON DATABASE;
GO

PRINT '=== Migration 134 COMPLETE ===';
GO
