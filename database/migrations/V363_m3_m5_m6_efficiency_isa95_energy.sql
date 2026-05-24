-- =============================================================================
-- V363: M3 efficiency_pct + M5 ISA-95 + M6 energía en phase_time_logs
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
--
-- Cierra 3 gaps MEDIUM del Concilio 45 expertos:
--   M3 (Exp.16) — Falta efficiency_pct en v_phase_cost_summary.
--   M5 (Exp.37) — Falta ISA-95 Part 4 en phase_time_logs (work_request_id,
--                segment_response_id, production_event_type, time_segments_json,
--                primary_time_category). OMS ya los tiene.
--   M6 (Exp.17) — Falta consumo energetico en phase_time_logs.
--                OMS ya tiene energy_kwh_consumed + co2_kg_estimated.
--
-- IMPACTO ESPERADO sp_check_all_invariants: 48 -> 51 (anade INV-046, 047, 048).
--
-- IDEMPOTENCIA: IF NOT EXISTS en cada columna y CHECK. CREATE OR ALTER VIEW.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'363')
BEGIN
    PRINT 'V363 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- =========================================================================
-- (M5) Columnas ISA-95 Part 4 en maintenance.phase_time_logs
-- =========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='work_request_id')
    ALTER TABLE maintenance.phase_time_logs ADD work_request_id UNIQUEIDENTIFIER NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='segment_response_id')
    ALTER TABLE maintenance.phase_time_logs ADD segment_response_id UNIQUEIDENTIFIER NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='production_event_type')
    ALTER TABLE maintenance.phase_time_logs ADD production_event_type VARCHAR(50) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='time_segments_json')
    ALTER TABLE maintenance.phase_time_logs ADD time_segments_json NVARCHAR(MAX) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='primary_time_category')
    ALTER TABLE maintenance.phase_time_logs ADD primary_time_category VARCHAR(30) NULL;
GO

-- CHECKs
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_prod_event_type' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_prod_event_type
        CHECK (production_event_type IS NULL OR production_event_type IN
            ('PLANNED_PRODUCTION','UNPLANNED_DOWNTIME','PLANNED_DOWNTIME',
             'SETUP','CHANGEOVER','QUALITY_INSPECTION','SUBCONTRACT'));
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_time_segments_json' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_time_segments_json
        CHECK (time_segments_json IS NULL OR ISJSON(time_segments_json) = 1);
GO

PRINT 'M5: ISA-95 columnas + CHECKs creadas en phase_time_logs.';
GO

-- =========================================================================
-- (M6) Columnas energía en maintenance.phase_time_logs
-- =========================================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='energy_kwh_consumed')
    ALTER TABLE maintenance.phase_time_logs ADD energy_kwh_consumed DECIMAL(10,3) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name='co2_kg_estimated')
    ALTER TABLE maintenance.phase_time_logs ADD co2_kg_estimated DECIMAL(10,3) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_energy_nn' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_energy_nn
        CHECK (energy_kwh_consumed IS NULL OR energy_kwh_consumed >= 0);
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_ptl_co2_nn' AND parent_object_id=OBJECT_ID('maintenance.phase_time_logs'))
    ALTER TABLE maintenance.phase_time_logs WITH CHECK
        ADD CONSTRAINT CK_ptl_co2_nn
        CHECK (co2_kg_estimated IS NULL OR co2_kg_estimated >= 0);
GO

PRINT 'M6: energy_kwh_consumed + co2_kg_estimated creadas en phase_time_logs.';
GO

-- =========================================================================
-- Documentacion MS_Description (gate INV-DOC-100)
-- =========================================================================
DECLARE @docs TABLE (col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @docs VALUES
('work_request_id', N'ISA-95 Part 4: ID del work request que origino esta sesion. Para integracion ERP nivel 4. Espejo del campo en OMS. GAP-M5.'),
('segment_response_id', N'ISA-95 Part 4: ID del segment response. Permite reportar al ERP el tiempo real consumido en cada segmento productivo. GAP-M5.'),
('production_event_type', N'ISA-95 Part 4: tipo de evento productivo (PLANNED_PRODUCTION, UNPLANNED_DOWNTIME, SETUP, CHANGEOVER, etc.). GAP-M5.'),
('time_segments_json', N'ISA-95 Part 4: desglose JSON de subsegmentos temporales dentro de la sesion (setup_seconds, productive_seconds, idle_seconds, etc.). GAP-M5.'),
('primary_time_category', N'Categoria primaria del tiempo registrado: production/setup/maintenance/five_s/pause/training. INV-006. GAP-M5.'),
('energy_kwh_consumed', N'Consumo energetico real durante la sesion (kWh). Capturado desde master.machine_energy_meters. ISO 50001. GAP-M6 (Exp.17).'),
('co2_kg_estimated', N'CO2 equivalente estimado por la sesion (kg). Calculo: energy_kwh_consumed * co2_factor_kg_per_kwh. ISO 14001. GAP-M6.');

DECLARE @col SYSNAME, @descr NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT col, descr FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @col, @descr;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
                   WHERE major_id=OBJECT_ID('maintenance.phase_time_logs')
                     AND minor_id=COLUMNPROPERTY(OBJECT_ID('maintenance.phase_time_logs'), @col, 'ColumnId')
                     AND name='MS_Description')
    BEGIN
        DECLARE @sv SQL_VARIANT = CAST(@descr AS NVARCHAR(3750));
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description', @value=@sv,
            @level0type=N'SCHEMA', @level0name=N'maintenance',
            @level1type=N'TABLE',  @level1name=N'phase_time_logs',
            @level2type=N'COLUMN', @level2name=@col;
    END
    FETCH NEXT FROM c INTO @col, @descr;
END
CLOSE c; DEALLOCATE c;
PRINT 'MS_Description añadida a las 7 columnas nuevas.';
GO

-- =========================================================================
-- (M3) ALTER VIEW v_phase_cost_summary con efficiency_pct + cost_variance_eur
-- =========================================================================
CREATE OR ALTER VIEW maintenance.v_phase_cost_summary AS
SELECT
    oc.of_id AS of_id,
    ocp.of_component_id AS line_id,
    ocp.id AS phase_id,
    ocp.sequence_order,
    dc.position_code, dc.revision_code, dc.component_category,
    pt.code AS phase_code, pt.name AS phase_name, pt.can_overlap, pt.machine_time_pct,
    ocp.machine_id,
    m.asset_code AS machine_asset_code, m.name AS machine_name, m.machine_category,
    COALESCE(NULLIF(m.machine_rate_eur_hour, 0), pt.machine_rate_eur_hour) AS machine_rate_effective,
    m.machine_rate_eur_hour AS machine_rate_from_machine,
    pt.machine_rate_eur_hour AS machine_rate_from_phase_type,
    ocp.status AS phase_status,
    ocp.estimated_minutes, ocp.actual_minutes,
    STUFF((SELECT DISTINCT N', ' + ISNULL(st2.first_name, N'') + N' ' + ISNULL(st2.last_name, N'')
           FROM maintenance.phase_time_logs ptl2
           JOIN box00_adn.staff st2 ON st2.id = ptl2.operator_id
           WHERE ptl2.of_component_phase_id = ocp.id AND ptl2.is_active = 1
           FOR XML PATH(N''), TYPE).value(N'.', N'NVARCHAR(MAX)'), 1, 2, N'') AS operadores,
    (SELECT COUNT(*) FROM maintenance.phase_time_logs ptl3
     WHERE ptl3.of_component_phase_id = ocp.id AND ptl3.ended_at IS NULL AND ptl3.is_active = 1) AS sesiones_activas,
    ISNULL(ocp.labor_cost_eur, 0) AS labor_cost_eur,
    ISNULL(ocp.machine_cost_eur, 0) AS machine_cost_eur,
    ISNULL(ocp.consumables_cost_eur, 0) AS consumables_cost_eur,
    ISNULL(ocp.total_cost_eur, 0) AS total_cost_eur,
    ocp.estimated_cost_eur,
    CAST(ISNULL((SELECT SUM(ISNULL(ptl4.labor_cost_eur, 0))
                 FROM maintenance.phase_time_logs ptl4
                 WHERE ptl4.of_component_phase_id = ocp.id AND ptl4.is_active = 1), 0) AS DECIMAL(18,4)) AS labor_cost_logged_eur,
    CAST(ISNULL((SELECT SUM(ISNULL(pc.total_cost_eur, 0))
                 FROM maintenance.phase_consumables pc
                 WHERE pc.of_component_phase_id = ocp.id AND pc.is_active = 1), 0) AS DECIMAL(18,4)) AS consumables_logged_eur,
    ocp.is_subcontracted,
    ISNULL(ocp.subcontract_cost, 0) AS subcontract_cost,
    ocp.started_at, ocp.completed_at, oc.company_id,
    -- V363 GAP-M3: nuevas metricas de eficiencia
    CASE WHEN ocp.estimated_minutes IS NOT NULL AND ocp.estimated_minutes > 0 AND ocp.actual_minutes IS NOT NULL
         THEN CAST(100.0 * ocp.actual_minutes / ocp.estimated_minutes AS DECIMAL(9,2))
         ELSE NULL
    END AS efficiency_pct,
    CASE WHEN ocp.total_cost_eur IS NOT NULL AND ocp.estimated_cost_eur IS NOT NULL
         THEN CAST(ocp.total_cost_eur - ocp.estimated_cost_eur AS DECIMAL(18,4))
         ELSE NULL
    END AS cost_variance_eur
FROM maintenance.of_component_phases ocp
JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
JOIN engineering.die_components dc ON dc.id = oc.component_def_id
JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
LEFT JOIN master.machines m ON m.id = ocp.machine_id AND m.is_active = 1
WHERE ocp.is_active = 1 AND oc.is_active = 1;
GO

PRINT 'M3: v_phase_cost_summary alterada con efficiency_pct + cost_variance_eur.';
GO

-- =========================================================================
-- Invariantes INV-046/047/048 (estructurales, activables inmediato)
-- =========================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-046')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-046', N'v_phase_cost_summary expone efficiency_pct',
            N'maintenance.v_phase_cost_summary debe incluir las columnas efficiency_pct y cost_variance_eur. Cierra GAP-M3 (Exp.16 - relevancia del dato, eficiencia visible).',
            N'compliance', N'GAP-M3', N'Concilio 45 expertos', N'view + verification_query',
            N'SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.v_phase_cost_summary'') AND name=''efficiency_pct'') AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.v_phase_cost_summary'') AND name=''cost_variance_eur'') THEN 0 ELSE 1 END',
            N'medium', 1);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-047')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-047', N'ISA-95 Part 4 en phase_time_logs',
            N'phase_time_logs debe tener las 5 columnas ISA-95: work_request_id, segment_response_id, production_event_type, time_segments_json, primary_time_category. Cierra GAP-M5 (Exp.37 - semantica datos produccion).',
            N'compliance', N'GAP-M5', N'Concilio 45 expertos / ISA-95 Part 4', N'columnas + verification_query',
            N'SELECT 5 - COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.phase_time_logs'') AND name IN (''work_request_id'',''segment_response_id'',''production_event_type'',''time_segments_json'',''primary_time_category'')',
            N'medium', 1);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-048')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-048', N'phase_time_logs registra energia',
            N'phase_time_logs debe tener energy_kwh_consumed + co2_kg_estimated para ISO 50001 / ISO 14001. Cierra GAP-M6 (Exp.17 - huella carbono, energia invisible).',
            N'compliance', N'GAP-M6', N'Concilio 45 expertos / ISO 50001', N'columnas + verification_query',
            N'SELECT 2 - COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.phase_time_logs'') AND name IN (''energy_kwh_consumed'',''co2_kg_estimated'')',
            N'medium', 1);
GO

PRINT 'INV-046, INV-047, INV-048 creados y activos.';
GO

-- Registro migracion
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'363')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'363', N'V363_m3_m5_m6_efficiency_isa95_energy.sql', N'SHA256_V363_M3_M5_M6',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V363 OK: M3 efficiency_pct + M5 ISA-95 + M6 energia. 3 invariantes activos.';
END
GO

SET NOEXEC OFF;
GO
