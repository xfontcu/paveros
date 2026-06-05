-- V271: Feature usage tracking — analítica adoption
-- Cierra obsesiones de los expertos:
--   #15 Gestión del Cambio — Tasa de Adopción Real ("BD que no se usa es un fracaso")
--   #21 Analista Financiero ROI — Desperdicio de Recursos ("Tiempo en funciones sin valor")
-- Permite identificar features con <5% adoption → candidatas a eliminación.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== V271: Feature usage tracking ===';
GO

-- Schema dedicado (separado de telemetry/dome_monitoring que tienen otros propósitos)
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name='analytics')
    EXEC('CREATE SCHEMA analytics AUTHORIZATION dbo');
GO

-- 1. Tabla central: hits por endpoint/feature
IF OBJECT_ID('analytics.feature_usage') IS NULL
BEGIN
    CREATE TABLE analytics.feature_usage (
        id              BIGINT IDENTITY(1,1) NOT NULL,
        staff_id        UNIQUEIDENTIFIER NULL,         -- NULL = anónimo
        company_id      UNIQUEIDENTIFIER NULL,
        feature_path    NVARCHAR(500) NOT NULL,        -- /api/v1/work-orders, /dashboard, etc.
        feature_method  VARCHAR(10) NOT NULL,          -- GET | POST | PUT | DELETE | UI
        feature_module  NVARCHAR(100) NULL,            -- 'work_orders' | 'dies' | 'spare_parts'
        action          NVARCHAR(100) NULL,            -- 'list' | 'create' | 'detail' | 'export'
        latency_ms      INT NULL,
        status_code     INT NULL,
        session_id      NVARCHAR(128) NULL,
        client_type     VARCHAR(20) NULL,              -- 'web' | 'kiosk' | 'mobile' | 'api'
        occurred_at     DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_feature_usage PRIMARY KEY CLUSTERED (id),
        INDEX IX_feature_usage_path_time NONCLUSTERED (feature_path, occurred_at),
        INDEX IX_feature_usage_staff_time NONCLUSTERED (staff_id, occurred_at),
        INDEX IX_feature_usage_module NONCLUSTERED (feature_module)
    );
    PRINT 'OK: analytics.feature_usage';
END
ELSE PRINT 'SKIP analytics.feature_usage ya existe';
GO

-- 2. Vista: DAU/WAU/MAU
CREATE OR ALTER VIEW analytics.v_daily_active_users AS
SELECT
    CAST(occurred_at AS DATE) AS day,
    COUNT(DISTINCT staff_id) AS dau,
    COUNT(*) AS total_actions
FROM analytics.feature_usage
WHERE staff_id IS NOT NULL
GROUP BY CAST(occurred_at AS DATE);
GO

CREATE OR ALTER VIEW analytics.v_weekly_active_users AS
SELECT
    DATEFROMPARTS(YEAR(occurred_at), MONTH(occurred_at), DAY(occurred_at) - (DATEPART(weekday, occurred_at)-1)) AS week_start,
    COUNT(DISTINCT staff_id) AS wau,
    COUNT(*) AS total_actions
FROM analytics.feature_usage
WHERE staff_id IS NOT NULL
GROUP BY DATEFROMPARTS(YEAR(occurred_at), MONTH(occurred_at), DAY(occurred_at) - (DATEPART(weekday, occurred_at)-1));
GO

CREATE OR ALTER VIEW analytics.v_monthly_active_users AS
SELECT
    DATEFROMPARTS(YEAR(occurred_at), MONTH(occurred_at), 1) AS month_start,
    COUNT(DISTINCT staff_id) AS mau,
    COUNT(*) AS total_actions
FROM analytics.feature_usage
WHERE staff_id IS NOT NULL
GROUP BY DATEFROMPARTS(YEAR(occurred_at), MONTH(occurred_at), 1);
GO

-- 3. Vista: Adoption rate por feature (% usuarios que la usan al menos 1x/30 días)
CREATE OR ALTER VIEW analytics.v_feature_adoption AS
WITH total_active AS (
    SELECT COUNT(DISTINCT staff_id) AS total_users
    FROM analytics.feature_usage
    WHERE staff_id IS NOT NULL
      AND occurred_at >= DATEADD(DAY, -30, SYSUTCDATETIME())
),
feature_users AS (
    SELECT
        feature_path,
        feature_method,
        feature_module,
        COUNT(DISTINCT staff_id) AS users_using,
        COUNT(*) AS total_hits,
        MIN(occurred_at) AS first_hit,
        MAX(occurred_at) AS last_hit
    FROM analytics.feature_usage
    WHERE staff_id IS NOT NULL
      AND occurred_at >= DATEADD(DAY, -30, SYSUTCDATETIME())
    GROUP BY feature_path, feature_method, feature_module
)
SELECT
    fu.feature_path,
    fu.feature_method,
    fu.feature_module,
    fu.users_using,
    ta.total_users,
    CAST(100.0 * fu.users_using / NULLIF(ta.total_users, 0) AS DECIMAL(5,1)) AS adoption_pct,
    fu.total_hits,
    fu.first_hit,
    fu.last_hit,
    CASE
        WHEN ta.total_users = 0 THEN 'NO_BASELINE'
        WHEN 100.0 * fu.users_using / ta.total_users < 5 THEN 'CANDIDATE_DEPRECATION'
        WHEN 100.0 * fu.users_using / ta.total_users < 20 THEN 'LOW_ADOPTION'
        WHEN 100.0 * fu.users_using / ta.total_users < 50 THEN 'MEDIUM_ADOPTION'
        ELSE 'HIGH_ADOPTION'
    END AS adoption_tier
FROM feature_users fu
CROSS JOIN total_active ta;
GO

-- 4. SP: Registrar uso desde backend (idempotent, fire-and-forget)
CREATE OR ALTER PROCEDURE analytics.sp_track_feature_usage
    @staff_id UNIQUEIDENTIFIER = NULL,
    @company_id UNIQUEIDENTIFIER = NULL,
    @feature_path NVARCHAR(500),
    @feature_method VARCHAR(10),
    @feature_module NVARCHAR(100) = NULL,
    @action NVARCHAR(100) = NULL,
    @latency_ms INT = NULL,
    @status_code INT = NULL,
    @session_id NVARCHAR(128) = NULL,
    @client_type VARCHAR(20) = 'web'
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO analytics.feature_usage
            (staff_id, company_id, feature_path, feature_method, feature_module,
             action, latency_ms, status_code, session_id, client_type)
        VALUES
            (@staff_id, @company_id, @feature_path, @feature_method, @feature_module,
             @action, @latency_ms, @status_code, @session_id, @client_type);
    END TRY
    BEGIN CATCH
        -- Tracking nunca debe romper la app — log error silenciosamente
        DECLARE @msg NVARCHAR(2000) = ERROR_MESSAGE();
        INSERT INTO dome_legal.audit_trail (event_category, event_type, action_detail, created_at)
        VALUES ('analytics_error', 'track_failure', @msg, SYSUTCDATETIME());
    END CATCH
END
GO
PRINT 'OK: analytics.sp_track_feature_usage';
GO

-- 5. SP: Purga datos antiguos (>180 días)
CREATE OR ALTER PROCEDURE analytics.sp_purge_old_usage
    @days_to_keep INT = 180
AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM analytics.feature_usage
    WHERE occurred_at < DATEADD(DAY, -@days_to_keep, SYSUTCDATETIME());
    SELECT @@ROWCOUNT AS purged;
END
GO
PRINT 'OK: analytics.sp_purge_old_usage';
GO

PRINT '';
PRINT '=== V271 COMPLETADA ===';
PRINT 'Próximo: integrar tracking en backend middleware (auto-track de cada request autenticado)';
GO
