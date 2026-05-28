-- =============================================================================
-- V522 — quality.production_runs + production_stops + vistas (#45 opción A)
-- =============================================================================
-- Director 2026-05-27: production_kiosk.py (837 LOC, frontend PickToLightPanel)
-- asume 4 objetos en schema quality que nunca se crearon. Sin estas tablas
-- el endpoint rompe runtime, frontend rompe.
--
-- 10 opciones evaluadas, chosen A: CREATE tablas + vistas con schema deducido
-- de queries production_kiosk.py L113-770 (verificado 100%).
--
-- Concilio:
--   • Production (workflow OF→setup→inicio_serie→production→finalizado)
--   • Quality (control plan + dimensional/visual NOK trigger stop)
--   • DBA (FK integrity con quality.control_plans + engineering.dies + master.machines)

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V522 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. quality.production_runs ────────────────────────────────────────────
IF OBJECT_ID('quality.production_runs','U') IS NULL
BEGIN
    CREATE TABLE quality.production_runs (
        id                    UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_quality_production_runs_id DEFAULT (NEWSEQUENTIALID()),
        company_id            UNIQUEIDENTIFIER NOT NULL,
        of_id                 UNIQUEIDENTIFIER NULL,
        die_id                UNIQUEIDENTIFIER NULL,
        machine_id            UNIQUEIDENTIFIER NULL,
        control_plan_id       UNIQUEIDENTIFIER NULL,
        status                VARCHAR(30)      NOT NULL CONSTRAINT DF_quality_production_runs_status DEFAULT 'setup',
        current_operator_id   UNIQUEIDENTIFIER NULL,
        shift                 VARCHAR(20)      NULL,
        started_at            DATETIME2(7)     NOT NULL CONSTRAINT DF_quality_production_runs_started_at DEFAULT SYSUTCDATETIME(),
        finalized_at          DATETIME2(7)     NULL,
        pieces_good           INT              NOT NULL CONSTRAINT DF_quality_production_runs_pieces_good DEFAULT 0,
        pieces_reject         INT              NOT NULL CONSTRAINT DF_quality_production_runs_pieces_reject DEFAULT 0,
        created_at            DATETIME2(7)     NOT NULL CONSTRAINT DF_quality_production_runs_created_at DEFAULT SYSUTCDATETIME(),
        created_by            UNIQUEIDENTIFIER NULL,
        modified_at           DATETIME2(7)     NULL,
        modified_by           UNIQUEIDENTIFIER NULL,
        is_active             BIT              NOT NULL CONSTRAINT DF_quality_production_runs_is_active DEFAULT 1,
        CONSTRAINT PK_quality_production_runs PRIMARY KEY CLUSTERED (id),
        CONSTRAINT CK_quality_production_runs_status CHECK (status IN ('setup','inicio_serie','production','paused','finalizado','aborted')),
        CONSTRAINT FK_quality_production_runs_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
        CONSTRAINT FK_quality_production_runs_machine FOREIGN KEY (machine_id) REFERENCES master.machines(id),
        CONSTRAINT FK_quality_production_runs_control_plan FOREIGN KEY (control_plan_id) REFERENCES quality.control_plans(id)
    );

    CREATE INDEX IX_quality_production_runs_status_active ON quality.production_runs(status, is_active) WHERE is_active=1;
    CREATE INDEX IX_quality_production_runs_of_id ON quality.production_runs(of_id) WHERE is_active=1;
    CREATE INDEX IX_quality_production_runs_started_at ON quality.production_runs(started_at DESC) WHERE is_active=1;

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Runs de producción quality kiosk (workflow setup→inicio_serie→production→finalizado). Used by production_kiosk.py.',
        @level0type=N'SCHEMA', @level0name=N'quality',
        @level1type=N'TABLE',  @level1name=N'production_runs';

    PRINT '  [V522 F1] CREATE quality.production_runs (17 cols + 3 FK + 3 idx + CK status)';
END
ELSE PRINT '  [V522 F1] quality.production_runs ya existe';
GO

-- ─── F2. quality.production_stops ───────────────────────────────────────────
IF OBJECT_ID('quality.production_stops','U') IS NULL
BEGIN
    CREATE TABLE quality.production_stops (
        id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_quality_production_stops_id DEFAULT (NEWSEQUENTIALID()),
        run_id          UNIQUEIDENTIFIER NOT NULL,
        stop_code       VARCHAR(30)      NOT NULL,
        stop_reason     NVARCHAR(500)    NULL,
        stop_type       VARCHAR(30)      NOT NULL,
        reported_by     UNIQUEIDENTIFIER NULL,
        started_at      DATETIME2(7)     NOT NULL CONSTRAINT DF_quality_production_stops_started_at DEFAULT SYSUTCDATETIME(),
        ended_at        DATETIME2(7)     NULL,
        duration_minutes AS (
            CASE WHEN ended_at IS NOT NULL
                 THEN DATEDIFF(MINUTE, started_at, ended_at)
                 ELSE NULL END
        ) PERSISTED,
        company_id      UNIQUEIDENTIFIER NULL,
        created_at      DATETIME2(7)     NOT NULL CONSTRAINT DF_quality_production_stops_created_at DEFAULT SYSUTCDATETIME(),
        created_by      UNIQUEIDENTIFIER NULL,
        is_active       BIT              NOT NULL CONSTRAINT DF_quality_production_stops_is_active DEFAULT 1,
        CONSTRAINT PK_quality_production_stops PRIMARY KEY CLUSTERED (id),
        CONSTRAINT CK_quality_production_stops_type CHECK (stop_type IN ('control','breakdown','setup','quality','operator','planned','other')),
        CONSTRAINT FK_quality_production_stops_run FOREIGN KEY (run_id) REFERENCES quality.production_runs(id)
    );

    CREATE INDEX IX_quality_production_stops_run_id ON quality.production_stops(run_id) WHERE is_active=1;
    CREATE INDEX IX_quality_production_stops_started_at ON quality.production_stops(started_at DESC);

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Paradas justificadas por operario en kiosk producción (stop_code, stop_reason, duración calculada). Used by production_kiosk.py.',
        @level0type=N'SCHEMA', @level0name=N'quality',
        @level1type=N'TABLE',  @level1name=N'production_stops';

    PRINT '  [V522 F2] CREATE quality.production_stops (computed duration_minutes + 1 FK + 2 idx + CK stop_type)';
END
ELSE PRINT '  [V522 F2] quality.production_stops ya existe';
GO

-- ─── F3. quality.v_production_run_status ────────────────────────────────────
IF OBJECT_ID('quality.v_production_run_status','V') IS NOT NULL DROP VIEW quality.v_production_run_status;
GO

CREATE VIEW quality.v_production_run_status
AS
SELECT
    pr.id              AS run_id,
    pr.company_id,
    pr.of_id,
    pr.die_id,
    pr.machine_id,
    pr.control_plan_id,
    pr.status,
    pr.current_operator_id,
    pr.shift,
    pr.started_at,
    pr.finalized_at,
    pr.pieces_good,
    pr.pieces_reject,
    pr.is_active,
    (pr.pieces_good + pr.pieces_reject)      AS pieces_total,
    CASE WHEN (pr.pieces_good + pr.pieces_reject) > 0
         THEN CAST(pr.pieces_reject AS FLOAT) * 100.0 / (pr.pieces_good + pr.pieces_reject)
         ELSE 0 END                          AS scrap_pct,
    (SELECT COUNT(*) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1) AS stops_count,
    (SELECT ISNULL(SUM(duration_minutes),0) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1 AND duration_minutes IS NOT NULL) AS stops_total_minutes,
    d.die_number,
    m.name             AS machine_name,
    cp.title           AS control_plan_name
FROM quality.production_runs pr
LEFT JOIN engineering.dies d ON d.id = pr.die_id
LEFT JOIN master.machines m ON m.id = pr.machine_id
LEFT JOIN quality.control_plans cp ON cp.id = pr.control_plan_id;
GO

PRINT '  [V522 F3] CREATE quality.v_production_run_status (run + agg stops + dies + machines + control_plans)';
GO

-- ─── F4. quality.v_shift_report ─────────────────────────────────────────────
IF OBJECT_ID('quality.v_shift_report','V') IS NOT NULL DROP VIEW quality.v_shift_report;
GO

CREATE VIEW quality.v_shift_report
AS
SELECT
    pr.id               AS run_id,
    pr.company_id,
    pr.shift,
    pr.started_at,
    pr.finalized_at,
    pr.status,
    pr.pieces_good,
    pr.pieces_reject,
    DATEDIFF(MINUTE, pr.started_at, ISNULL(pr.finalized_at, SYSUTCDATETIME())) AS run_minutes,
    (SELECT COUNT(*) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1) AS stops_count,
    (SELECT ISNULL(SUM(duration_minutes),0) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1 AND duration_minutes IS NOT NULL) AS stops_total_minutes,
    d.die_number,
    m.name              AS machine_name,
    s.first_name + N' ' + s.last_name AS operator_name
FROM quality.production_runs pr
LEFT JOIN engineering.dies d ON d.id = pr.die_id
LEFT JOIN master.machines m ON m.id = pr.machine_id
LEFT JOIN box00_adn.staff s ON s.id = pr.current_operator_id;
GO

PRINT '  [V522 F4] CREATE quality.v_shift_report (run + stops agg + die + machine + operator)';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('522', 'V522_quality_production_runs_stops.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V522 COMMIT ════';
GO
