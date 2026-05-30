-- V591 — Huella carbono infraestructura TI (ISO 14067 §7.2.4 + NM3-3 Concilio)
-- Concilio Forense Mitocondrial 2026-05-29 Bloque B + NM3 detectó:
--   ISO 14067 exige incluir Scope 2 (electricidad consumida) en cálculo carbon footprint.
--   Enjambre Hub-Cajas H5 estima 17.500-26.700 kWh/año (+3-5x vs monolito).
--   Sin esto, auditor ISO 14001 marca boundary incompleto del sistema gestión ambiental.
--
-- Plan implementación:
--   1. Tabla sustainability.ti_infrastructure_power (esta migración)
--   2. Worker bcp_health_monitor.py también recoge consumo (en sprint posterior)
--   3. Dashboard EsgDashboard.tsx nueva pestaña "Infraestructura TI"
--   4. KPI inferencias/kWh (cache LRU O6 reduce 70-80% inferencias)
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- Catálogo dispositivos TI (Hub HA + cajas departamentales + servidores soporte)
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='ti_infrastructure_devices' AND schema_id=SCHEMA_ID('sustainability'))
BEGIN
    CREATE TABLE sustainability.ti_infrastructure_devices (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        device_code         NVARCHAR(50) NOT NULL UNIQUE,
        device_type         NVARCHAR(30) NOT NULL CHECK (device_type IN
            ('hub_primary', 'hub_secondary', 'caja_dept', 'gpu_server',
             'storage_array', 'network_switch', 'firewall', 'ups', 'cooling', 'other')),
        location_id         UNIQUEIDENTIFIER NULL,
        nexus_box_id        UNIQUEIDENTIFIER NULL,
        rated_power_watts   DECIMAL(8,2) NOT NULL,
        is_24x7             BIT NOT NULL DEFAULT 1,
        pue_factor          DECIMAL(4,2) NOT NULL DEFAULT 1.5,
            -- PUE = Power Usage Effectiveness (1.5 típico data center industrial)
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by          NVARCHAR(256) NULL,
        modified_at         DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by         NVARCHAR(256) NULL,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        CONSTRAINT FK_ti_devices_location FOREIGN KEY (location_id)
            REFERENCES master.locations(id),
        CONSTRAINT FK_ti_devices_box FOREIGN KEY (nexus_box_id)
            REFERENCES nexus.boxes(id)
    );
    CREATE INDEX IX_ti_devices_company ON sustainability.ti_infrastructure_devices(company_id, is_active);
    CREATE INDEX IX_ti_devices_type ON sustainability.ti_infrastructure_devices(device_type, is_active);
    PRINT 'V591 — sustainability.ti_infrastructure_devices creada.';
END
GO

-- Lecturas consumo eléctrico (smart PDU o estimación)
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='ti_infrastructure_power' AND schema_id=SCHEMA_ID('sustainability'))
BEGIN
    CREATE TABLE sustainability.ti_infrastructure_power (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        device_id           UNIQUEIDENTIFIER NOT NULL,
        reading_date        DATE NOT NULL,
        reading_hour        INT NULL CHECK (reading_hour BETWEEN 0 AND 23),  -- NULL = daily aggregate
        kwh_consumed        DECIMAL(10,3) NOT NULL,
        kwh_estimated       BIT NOT NULL DEFAULT 0,
            -- 0 = lectura real smart PDU/IPMI · 1 = estimación nameplate × horas
        source              NVARCHAR(30) NULL CHECK (source IN
            ('smart_pdu', 'ipmi', 'snmp', 'estimated', 'manual', NULL)),
        ai_inferences_count INT NULL,
            -- nº inferencias IA en esa hora (KPI inferencias/kWh)
        ai_cache_hit_rate   DECIMAL(5,2) NULL,
            -- % cache LRU O6 hit (reduce inferencias = reduce kWh)
        notes               NVARCHAR(500) NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by          NVARCHAR(256) NULL,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        CONSTRAINT FK_ti_power_device FOREIGN KEY (device_id)
            REFERENCES sustainability.ti_infrastructure_devices(id)
    );
    CREATE INDEX IX_ti_power_device_date ON sustainability.ti_infrastructure_power(device_id, reading_date DESC);
    CREATE INDEX IX_ti_power_company_date ON sustainability.ti_infrastructure_power(company_id, reading_date DESC);
    PRINT 'V591 — sustainability.ti_infrastructure_power creada.';
END
GO

-- Vista agregada por mes + factor emisión grid
IF OBJECT_ID('sustainability.v_ti_carbon_footprint_monthly') IS NOT NULL
    DROP VIEW sustainability.v_ti_carbon_footprint_monthly;
GO
CREATE VIEW sustainability.v_ti_carbon_footprint_monthly AS
SELECT
    YEAR(p.reading_date) AS year,
    MONTH(p.reading_date) AS month,
    p.company_id,
    d.device_type,
    COUNT(DISTINCT p.device_id) AS devices_count,
    SUM(p.kwh_consumed) AS total_kwh,
    SUM(p.kwh_consumed * d.pue_factor) AS total_kwh_with_pue,
    -- Factor emisión grid España REE 2025: 0.18 kg CO2eq/kWh
    SUM(p.kwh_consumed * d.pue_factor * 0.18) AS total_co2eq_kg,
    AVG(CAST(p.ai_inferences_count AS DECIMAL(15,2))) AS avg_inferences_hour,
    AVG(p.ai_cache_hit_rate) AS avg_cache_hit_rate_pct,
    p.is_demo_data
FROM sustainability.ti_infrastructure_power p
INNER JOIN sustainability.ti_infrastructure_devices d ON d.id = p.device_id
WHERE d.is_active = 1
GROUP BY YEAR(p.reading_date), MONTH(p.reading_date),
         p.company_id, d.device_type, p.is_demo_data;
GO

PRINT 'V591 — vista sustainability.v_ti_carbon_footprint_monthly creada.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='591')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('591', 'V591_ti_infrastructure_energy.sql', '__V591_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V591 — ISO 14067 huella carbono infraestructura TI lista.';
GO
