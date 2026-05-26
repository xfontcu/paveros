-- =======================================================
-- VIEW: telemetry.v_cost_per_stroke
-- =======================================================
CREATE   VIEW telemetry.v_cost_per_stroke AS SELECT os.id AS shift_id, os.machine_id, m.asset_code, m.name AS machine_name, m.machine_rate_eur_hour, os.shift_date, os.shift_number, os.total_strokes, os.good_parts, os.scrap_parts, os.uptime_minutes, os.downtime_minutes, os.oee_pct, os.machine_cost_eur, CASE WHEN os.total_strokes > 0 THEN CAST(os.machine_cost_eur / os.total_strokes AS DECIMAL(10,6)) ELSE NULL END AS cost_per_stroke_eur, CASE WHEN os.good_parts > 0 THEN CAST(os.machine_cost_eur / os.good_parts AS DECIMAL(10,4)) ELSE NULL END AS cost_per_good_part_eur, epc.total_energy_kwh, CASE WHEN os.total_strokes > 0 AND epc.total_energy_kwh IS NOT NULL THEN CAST(epc.total_energy_kwh / os.total_strokes AS DECIMAL(10,6)) ELSE NULL END AS kwh_per_stroke FROM telemetry.oee_shifts os JOIN master.machines m ON m.id = os.machine_id OUTER APPLY (SELECT SUM(energy_kwh) AS total_energy_kwh FROM telemetry.energy_per_cycle e WHERE e.machine_id = os.machine_id AND e.shift_id = os.id) epc
GO

-- =======================================================
-- VIEW: telemetry.v_oee_dashboard
-- =======================================================
CREATE VIEW telemetry.v_oee_dashboard AS
SELECT
    os.machine_id,
    m.asset_code,
    m.name                      AS machine_name,
    m.company_id,
    os.shift_date,
    os.shift_number,
    os.total_strokes,
    os.uptime_minutes,
    os.downtime_minutes,
    os.oee_pct,
    os.availability_pct,
    os.performance_pct,
    os.quality_pct,
    os.total_parts_produced,
    os.scrap_parts,
    os.machine_cost_eur,
    os.die_id,
    d.die_number,
    d.strokes_since_sharpen,
    d.sharpen_limit_strokes,
    CASE
        WHEN d.sharpen_limit_strokes IS NOT NULL
         AND d.strokes_since_sharpen >= d.sharpen_limit_strokes THEN 1
        ELSE 0
    END                         AS die_sharpen_needed,
    pc.oee_warning_pct,
    pc.oee_critical_pct,
    pc.oee_emergency_pct,
    CASE
        WHEN os.oee_pct IS NULL                THEN 'unknown'
        WHEN os.oee_pct < pc.oee_emergency_pct THEN 'emergency'
        WHEN os.oee_pct < pc.oee_critical_pct  THEN 'critical'
        WHEN os.oee_pct < pc.oee_warning_pct   THEN 'warning'
        ELSE 'ok'
    END                         AS oee_status,
    os.data_input_type,
    os.recorded_at
FROM telemetry.oee_shifts os
JOIN master.machines m                          ON m.id  = os.machine_id
LEFT JOIN engineering.dies d                    ON d.id  = os.die_id
LEFT JOIN telemetry.press_configurations pc     ON pc.machine_id = os.machine_id AND pc.is_active = 1
WHERE os.is_active = 1;
GO

-- =======================================================
-- VIEW: costing.v_gct_company_hourly_rate
-- =======================================================
CREATE VIEW costing.v_gct_company_hourly_rate AS
SELECT
    dhr.company_id,
    dhr.company_name,
    dhr.fiscal_year,
    COUNT(DISTINCT dhr.department_id)          AS department_count,
    SUM(dhr.direct_staff_cost_eur)             AS total_direct_staff_cost_eur,
    SUM(dhr.indirect_staff_cost_eur)           AS total_indirect_staff_cost_eur,
    SUM(dhr.depreciation_eur)                  AS total_depreciation_eur,
    SUM(dhr.direct_expenses_eur)               AS total_direct_expenses_eur,
    SUM(dhr.prorated_indirect_expenses_eur)    AS total_indirect_expenses_eur,
    SUM(dhr.profit_target_eur)                 AS total_profit_target_eur,
    SUM(dhr.billable_hours)                    AS total_billable_hours,
    SUM(dhr.total_cost_eur)                    AS total_cost_eur,
    -- Media ponderada por horas facturables
    CAST(
        SUM(dhr.total_cost_eur)
        / NULLIF(SUM(dhr.billable_hours), 0)
    AS DECIMAL(10,4))                          AS hourly_rate_eur
FROM costing.v_gct_department_hourly_rate dhr
GROUP BY dhr.company_id, dhr.company_name, dhr.fiscal_year;
GO

-- =======================================================
-- VIEW: costing.v_gct_department_hourly_rate
-- =======================================================
CREATE VIEW costing.v_gct_department_hourly_rate AS
WITH staff_agg AS (
    SELECT
        s.department_id,
        s.company_id,
        s.fiscal_year,
        SUM(CASE WHEN s.is_direct = 1 THEN s.total_cost_eur ELSE 0 END) AS direct_staff_cost_eur,
        SUM(CASE WHEN s.is_direct = 0 THEN s.total_cost_eur ELSE 0 END) AS indirect_staff_cost_eur,
        SUM(CASE WHEN s.is_direct = 1 THEN s.annual_gross_salary_eur ELSE 0 END) AS direct_salaries_eur,
        SUM(CASE WHEN s.is_direct = 1 THEN s.social_security_eur ELSE 0 END) AS direct_ss_eur,
        SUM(CASE WHEN s.is_direct = 0 THEN s.annual_gross_salary_eur ELSE 0 END) AS indirect_salaries_eur,
        SUM(CASE WHEN s.is_direct = 0 THEN s.social_security_eur ELSE 0 END) AS indirect_ss_eur
    FROM costing.gct_staff_costs s
    WHERE s.is_active = 1
    GROUP BY s.department_id, s.company_id, s.fiscal_year
),
asset_agg AS (
    SELECT
        a.department_id,
        a.company_id,
        SUM(a.annual_depreciation_eur) AS depreciation_eur,
        COUNT(*) AS asset_count
    FROM costing.gct_assets a
    WHERE a.is_active = 1
    GROUP BY a.department_id, a.company_id
),
-- Gastos directos del departamento
direct_exp AS (
    SELECT
        e.department_id,
        e.company_id,
        e.fiscal_year,
        SUM(e.annual_amount_eur) AS direct_expenses_eur
    FROM costing.gct_expenses e
    WHERE e.is_active = 1 AND e.is_direct = 1 AND e.department_id IS NOT NULL
    GROUP BY e.department_id, e.company_id, e.fiscal_year
),
-- Gastos indirectos de empresa (department_id IS NULL) â?" se prorratean entre departamentos
indirect_exp AS (
    SELECT
        e.company_id,
        e.fiscal_year,
        SUM(e.annual_amount_eur) AS total_indirect_expenses_eur
    FROM costing.gct_expenses e
    WHERE e.is_active = 1 AND e.is_direct = 0 AND e.department_id IS NULL
    GROUP BY e.company_id, e.fiscal_year
),
-- Contar departamentos productivos por empresa para prorrateo
dept_count AS (
    SELECT
        c.company_id,
        c.fiscal_year,
        COUNT(DISTINCT c.department_id) AS num_departments
    FROM costing.gct_config c
    WHERE c.is_active = 1 AND c.department_id IS NOT NULL
    GROUP BY c.company_id, c.fiscal_year
)
SELECT
    cfg.id AS config_id,
    cfg.department_id,
    d.code AS department_code,
    d.name AS department_name,
    cfg.company_id,
    co.name AS company_name,
    cfg.fiscal_year,
    cfg.working_days,
    cfg.hours_per_day,
    cfg.efficiency_factor,
    cfg.direct_staff_count,
    cfg.indirect_staff_count,
    cfg.profit_target_eur,

    -- Salarios
    ISNULL(sa.direct_staff_cost_eur, 0)      AS direct_staff_cost_eur,
    ISNULL(sa.direct_salaries_eur, 0)        AS direct_salaries_eur,
    ISNULL(sa.direct_ss_eur, 0)              AS direct_ss_eur,
    ISNULL(sa.indirect_staff_cost_eur, 0)    AS indirect_staff_cost_eur,

    -- Amortizacion
    ISNULL(aa.depreciation_eur, 0)           AS depreciation_eur,
    ISNULL(aa.asset_count, 0)                AS asset_count,

    -- Gastos directos
    ISNULL(de.direct_expenses_eur, 0)        AS direct_expenses_eur,

    -- Gastos indirectos prorrateados
    CAST(ISNULL(ie.total_indirect_expenses_eur, 0)
         / NULLIF(ISNULL(dc.num_departments, 1), 0) AS DECIMAL(12,2))
                                              AS prorated_indirect_expenses_eur,

    -- Horas reales facturables
    CAST(cfg.direct_staff_count * cfg.working_days * cfg.hours_per_day * cfg.efficiency_factor
         AS DECIMAL(12,2))                    AS billable_hours,

    -- Total coste estructura
    CAST(
        ISNULL(sa.direct_staff_cost_eur, 0)
        + ISNULL(aa.depreciation_eur, 0)
        + ISNULL(de.direct_expenses_eur, 0)
        + ISNULL(sa.indirect_staff_cost_eur, 0)
        + (ISNULL(ie.total_indirect_expenses_eur, 0) / NULLIF(ISNULL(dc.num_departments, 1), 0))
        + cfg.profit_target_eur
    AS DECIMAL(14,2))                         AS total_cost_eur,

    -- PRECIO HORA DEPARTAMENTO
    CAST(
        (
            ISNULL(sa.direct_staff_cost_eur, 0)
            + ISNULL(aa.depreciation_eur, 0)
            + ISNULL(de.direct_expenses_eur, 0)
            + ISNULL(sa.indirect_staff_cost_eur, 0)
            + (ISNULL(ie.total_indirect_expenses_eur, 0) / NULLIF(ISNULL(dc.num_departments, 1), 0))
            + cfg.profit_target_eur
        )
        / NULLIF(cfg.direct_staff_count * cfg.working_days * cfg.hours_per_day * cfg.efficiency_factor, 0)
    AS DECIMAL(10,4))                         AS hourly_rate_eur

FROM costing.gct_config cfg
    INNER JOIN box00_adn.departments d ON cfg.department_id = d.id
    INNER JOIN box00_adn.companies co ON cfg.company_id = co.company_id
    LEFT JOIN staff_agg sa ON sa.department_id = cfg.department_id
                           AND sa.company_id = cfg.company_id
                           AND sa.fiscal_year = cfg.fiscal_year
    LEFT JOIN asset_agg aa ON aa.department_id = cfg.department_id
                           AND aa.company_id = cfg.company_id
    LEFT JOIN direct_exp de ON de.department_id = cfg.department_id
                            AND de.company_id = cfg.company_id
                            AND de.fiscal_year = cfg.fiscal_year
    LEFT JOIN indirect_exp ie ON ie.company_id = cfg.company_id
                              AND ie.fiscal_year = cfg.fiscal_year
    LEFT JOIN dept_count dc ON dc.company_id = cfg.company_id
                            AND dc.fiscal_year = cfg.fiscal_year
WHERE cfg.is_active = 1 AND cfg.department_id IS NOT NULL;
GO

-- =======================================================
-- VIEW: costing.v_gct_group_hourly_rate
-- =======================================================
CREATE VIEW costing.v_gct_group_hourly_rate AS
SELECT
    chr.fiscal_year,
    COUNT(DISTINCT chr.company_id)             AS company_count,
    SUM(chr.department_count)                  AS total_department_count,
    SUM(chr.total_direct_staff_cost_eur)       AS group_direct_staff_cost_eur,
    SUM(chr.total_indirect_staff_cost_eur)     AS group_indirect_staff_cost_eur,
    SUM(chr.total_depreciation_eur)            AS group_depreciation_eur,
    SUM(chr.total_direct_expenses_eur)         AS group_direct_expenses_eur,
    SUM(chr.total_indirect_expenses_eur)       AS group_indirect_expenses_eur,
    SUM(chr.total_profit_target_eur)           AS group_profit_target_eur,
    SUM(chr.total_billable_hours)              AS group_billable_hours,
    SUM(chr.total_cost_eur)                    AS group_total_cost_eur,
    -- Media ponderada por horas facturables del grupo
    CAST(
        SUM(chr.total_cost_eur)
        / NULLIF(SUM(chr.total_billable_hours), 0)
    AS DECIMAL(10,4))                          AS hourly_rate_eur
FROM costing.v_gct_company_hourly_rate chr
GROUP BY chr.fiscal_year;
GO

-- =======================================================
-- VIEW: costing.v_hourly_rate_calculation
-- =======================================================
CREATE VIEW costing.v_hourly_rate_calculation
AS
SELECT
    hrc.company_id,
    hrc.fiscal_year,
    hrc.working_days,
    hrc.hours_per_day,
    hrc.efficiency_factor,
    hrc.total_direct_staff,
    hrc.total_indirect_staff,
    hrc.target_profit_eur,

    -- Horas reales disponibles al aÃ±o
    CAST(hrc.working_days * hrc.hours_per_day * hrc.efficiency_factor * hrc.total_direct_staff AS DECIMAL(12,2))
        AS total_effective_hours,

    -- Salarios directos
    ISNULL(sal_d.total_direct_salary_eur, 0)   AS total_direct_salary_eur,
    ISNULL(sal_d.total_direct_ss_eur, 0)       AS total_direct_ss_eur,

    -- Salarios indirectos
    ISNULL(sal_i.total_indirect_salary_eur, 0) AS total_indirect_salary_eur,
    ISNULL(sal_i.total_indirect_ss_eur, 0)     AS total_indirect_ss_eur,

    -- Gastos generales
    ISNULL(exp.total_expenses_eur, 0)          AS total_expenses_eur,

    -- COSTE TOTAL = salarios + SS + gastos + beneficio
    ISNULL(sal_d.total_direct_salary_eur, 0) + ISNULL(sal_d.total_direct_ss_eur, 0)
    + ISNULL(sal_i.total_indirect_salary_eur, 0) + ISNULL(sal_i.total_indirect_ss_eur, 0)
    + ISNULL(exp.total_expenses_eur, 0)
    + hrc.target_profit_eur
        AS total_cost_eur,

    -- PRECIO HORA TALLER
    CASE
        WHEN (hrc.working_days * hrc.hours_per_day * hrc.efficiency_factor * hrc.total_direct_staff) > 0
        THEN CAST((
            ISNULL(sal_d.total_direct_salary_eur, 0) + ISNULL(sal_d.total_direct_ss_eur, 0)
            + ISNULL(sal_i.total_indirect_salary_eur, 0) + ISNULL(sal_i.total_indirect_ss_eur, 0)
            + ISNULL(exp.total_expenses_eur, 0)
            + hrc.target_profit_eur
        ) / (hrc.working_days * hrc.hours_per_day * hrc.efficiency_factor * hrc.total_direct_staff) AS DECIMAL(10,4))
        ELSE 0
    END AS calculated_hourly_rate_eur

FROM costing.hourly_rate_config hrc

LEFT JOIN (
    SELECT fiscal_year,
           SUM(base_salary_eur)         AS total_direct_salary_eur,
           SUM(social_security_eur)     AS total_direct_ss_eur
    FROM costing.salary_components
    WHERE is_direct_labor = 1 AND is_active = 1
    GROUP BY fiscal_year
) sal_d ON sal_d.fiscal_year = hrc.fiscal_year

LEFT JOIN (
    SELECT fiscal_year,
           SUM(base_salary_eur)         AS total_indirect_salary_eur,
           SUM(social_security_eur)     AS total_indirect_ss_eur
    FROM costing.salary_components
    WHERE is_direct_labor = 0 AND is_active = 1
    GROUP BY fiscal_year
) sal_i ON sal_i.fiscal_year = hrc.fiscal_year

LEFT JOIN (
    SELECT ae.fiscal_year,
           SUM(ae.amount_eur) AS total_expenses_eur
    FROM costing.annual_expenses ae
    WHERE ae.is_active = 1
    GROUP BY ae.fiscal_year
) exp ON exp.fiscal_year = hrc.fiscal_year

WHERE hrc.is_active = 1;
GO

-- =======================================================
-- VIEW: costing.v_machining_time_estimate
-- =======================================================
CREATE VIEW costing.v_machining_time_estimate AS
SELECT
    pa.id AS part_analysis_id,
    pa.die_id,
    d.die_number,
    pa.component_def_id,
    dc.position_code,
    dc.component_category,
    pa.material_grade,
    pa.hardness_spec,
    pa.surface_treatment,
    pa.bbox_x_mm, pa.bbox_y_mm, pa.bbox_z_mm,
    pa.raw_volume_cm3,
    pa.finished_volume_cm3,
    pa.material_to_remove_cm3,
    pa.total_surface_area_cm2,
    pa.grinding_area_cm2,
    pa.wire_cut_perimeter_mm,
    pa.wire_cut_thickness_mm,
    pa.num_holes, pa.num_pockets, pa.num_slots, pa.num_bosses, pa.num_complex_features,
    pa.source_type,
    pa.analyzed_at,
    -- Estimacion desbaste (min/cm3)
    ISNULL(mrf_d.setup_time_minutes, 0) +
        ISNULL(pa.material_to_remove_cm3 * mrf_d.rate_per_unit, 0) AS est_desbaste_min,
    -- Estimacion acabado (min/cm2)
    ISNULL(mrf_a.setup_time_minutes, 0) +
        ISNULL(pa.total_surface_area_cm2 * mrf_a.rate_per_unit, 0) AS est_acabado_min,
    -- Estimacion EDM hilo (si hay wire_cut)
    CASE WHEN pa.wire_cut_perimeter_mm > 0 THEN
        ISNULL(mrf_w.setup_time_minutes, 0) +
        (pa.wire_cut_perimeter_mm * ISNULL(pa.wire_cut_thickness_mm, pa.bbox_z_mm) / 100.0) * ISNULL(mrf_w.rate_per_unit, 0)
    ELSE 0 END AS est_edm_hilo_min,
    -- Estimacion rectificado (min/cm2)
    ISNULL(mrf_r.setup_time_minutes, 0) +
        ISNULL(pa.grinding_area_cm2 * mrf_r.rate_per_unit, 0) AS est_rectificado_min,
    -- TOTAL estimado (minutos)
    ISNULL(mrf_d.setup_time_minutes, 0) + ISNULL(pa.material_to_remove_cm3 * mrf_d.rate_per_unit, 0) +
    ISNULL(mrf_a.setup_time_minutes, 0) + ISNULL(pa.total_surface_area_cm2 * mrf_a.rate_per_unit, 0) +
    CASE WHEN pa.wire_cut_perimeter_mm > 0 THEN
        ISNULL(mrf_w.setup_time_minutes, 0) +
        (pa.wire_cut_perimeter_mm * ISNULL(pa.wire_cut_thickness_mm, pa.bbox_z_mm) / 100.0) * ISNULL(mrf_w.rate_per_unit, 0)
    ELSE 0 END +
    ISNULL(mrf_r.setup_time_minutes, 0) + ISNULL(pa.grinding_area_cm2 * mrf_r.rate_per_unit, 0)
    AS est_total_min
FROM engineering.part_analysis pa
JOIN engineering.die_components dc ON dc.id = pa.component_def_id
JOIN engineering.dies d ON d.id = pa.die_id
-- Rate factors: desbaste
LEFT JOIN costing.machining_rate_factors mrf_d ON mrf_d.operation_type = 'desbaste'
    AND mrf_d.material_group = 'acero_herramienta' AND mrf_d.machine_type = 'cnc_3ejes' AND mrf_d.is_active = 1
-- Rate factors: acabado
LEFT JOIN costing.machining_rate_factors mrf_a ON mrf_a.operation_type = 'acabado'
    AND mrf_a.material_group = 'acero_herramienta' AND mrf_a.machine_type = 'cnc_3ejes' AND mrf_a.is_active = 1
-- Rate factors: EDM hilo
LEFT JOIN costing.machining_rate_factors mrf_w ON mrf_w.operation_type = 'edm_hilo'
    AND mrf_w.material_group = 'acero_herramienta' AND mrf_w.machine_type = 'edm_hilo' AND mrf_w.is_active = 1
-- Rate factors: rectificado
LEFT JOIN costing.machining_rate_factors mrf_r ON mrf_r.operation_type = 'rectificado'
    AND mrf_r.material_group = 'acero_herramienta' AND mrf_r.machine_type = 'rectificadora' AND mrf_r.is_active = 1
WHERE pa.is_active = 1;
GO

-- =======================================================
-- VIEW: costing.v_project_profitability
-- =======================================================
CREATE VIEW costing.v_project_profitability
AS
SELECT
    o.id                    AS order_id,
    o.order_number,
    o.company_id,
    o.customer_id,
    c.customer_name,
    o.die_id,
    d.die_number,
    o.order_value_eur       AS invoiced_eur,

    -- Coste real del troquel
    ISNULL(dtc.die_total_cost_eur, 0)   AS die_cost_eur,

    -- Margen
    o.order_value_eur - ISNULL(dtc.die_total_cost_eur, 0)  AS margin_eur,

    -- Margen %
    CASE
        WHEN o.order_value_eur > 0
        THEN CAST((o.order_value_eur - ISNULL(dtc.die_total_cost_eur, 0)) / o.order_value_eur * 100.0 AS DECIMAL(8,2))
        ELSE 0
    END AS margin_pct

FROM commercial.orders o
LEFT JOIN engineering.customers c ON c.id = o.customer_id
LEFT JOIN engineering.dies d ON d.id = o.die_id
LEFT JOIN costing.v_die_total_cost dtc ON dtc.die_id = o.die_id
WHERE o.is_active = 1;
GO

-- =======================================================
-- VIEW: costing.v_die_total_cost
-- =======================================================
CREATE VIEW costing.v_die_total_cost
AS
SELECT
    d.id                AS die_id,
    d.die_number,
    d.company_id,

    -- ISOs internas: labor + material
    ISNULL(iso_agg.total_labor_cost, 0)     AS internal_labor_cost_eur,
    ISNULL(iso_agg.total_material_cost, 0)  AS internal_material_cost_eur,
    ISNULL(iso_agg.total_iso_cost, 0)       AS internal_total_cost_eur,
    ISNULL(iso_agg.total_hours, 0)          AS internal_hours,

    -- Proyectos externos
    ISNULL(ext_agg.external_cost_eur, 0)    AS external_cost_eur,

    -- Componentes normalizados (BOM * precio)
    ISNULL(bom_agg.normalized_cost_eur, 0)  AS normalized_components_eur,

    -- NCRs asociadas
    ISNULL(ncr_agg.ncr_count, 0)            AS ncr_count,

    -- COSTE TOTAL TROQUEL
    ISNULL(iso_agg.total_iso_cost, 0)
    + ISNULL(ext_agg.external_cost_eur, 0)
    + ISNULL(bom_agg.normalized_cost_eur, 0)
        AS die_total_cost_eur

FROM engineering.dies d

LEFT JOIN (
    SELECT
        iso.related_entity_id,
        SUM(iso.actual_hours * iso.chr_rate)  AS total_labor_cost,
        SUM(iso.material_cost)                AS total_material_cost,
        SUM(iso.total_cost)                   AS total_iso_cost,
        SUM(iso.actual_hours)                 AS total_hours
    FROM nexus.internal_service_orders iso
    WHERE iso.related_entity_type = 'die'
      AND iso.is_active = 1
    GROUP BY iso.related_entity_id
) iso_agg ON iso_agg.related_entity_id = d.id

LEFT JOIN (
    SELECT
        ep.die_id,
        SUM(epc.actual_eur) AS external_cost_eur
    FROM engineering.external_projects ep
    JOIN engineering.external_project_costs epc ON epc.project_id = ep.id AND epc.is_active = 1
    WHERE ep.is_active = 1
    GROUP BY ep.die_id
) ext_agg ON ext_agg.die_id = d.id

LEFT JOIN (
    SELECT
        bom.die_id,
        SUM(ISNULL(cs_best.best_price_eur, 0) * bom.quantity_required) AS normalized_cost_eur
    FROM engineering.die_bom bom
    LEFT JOIN (
        SELECT cs.normalized_component_id,
               MIN(cs.last_price_eur) AS best_price_eur
        FROM master.component_suppliers cs
        WHERE cs.is_active = 1 AND cs.last_price_eur > 0
        GROUP BY cs.normalized_component_id
    ) cs_best ON cs_best.normalized_component_id = bom.component_def_id
    WHERE bom.is_active = 1
    GROUP BY bom.die_id
) bom_agg ON bom_agg.die_id = d.id

LEFT JOIN (
    SELECT
        ncr.die_id,
        COUNT(*) AS ncr_count
    FROM quality.non_conformances ncr
    WHERE ncr.die_id IS NOT NULL
    GROUP BY ncr.die_id
) ncr_agg ON ncr_agg.die_id = d.id

WHERE d.is_active = 1;
GO

-- =======================================================
-- VIEW: engineering.v_die_mtbf_analysis
-- =======================================================
CREATE   VIEW engineering.v_die_mtbf_analysis AS
    SELECT
        d.id AS die_id,
        d.die_number,
        d.num_stages,
        d.is_active,
        dwc.total_hits,
        dwc.hits_since_sharpen,
        dwc.hits_before_sharpen,
        dwc.total_sharpens,
        dwc.wear_index_pct,
        dwc.life_index_pct,
        dwc.status AS wear_status,
        inc.total_incidents,
        inc.critical_incidents,
        CASE
            WHEN inc.total_incidents > 0
            THEN dwc.total_hits / inc.total_incidents
            ELSE dwc.total_hits
        END AS mtbf_hits,
        dwc.total_sharpens AS total_repairs,
        CASE
            WHEN dwc.total_sharpens > 0
            THEN dwc.total_hits / dwc.total_sharpens
            ELSE dwc.total_hits
        END AS hits_per_sharpen_avg,
        dqi.quality_incidents,
        pa.total_adjustments,
        pa.last_adjustment_at
    FROM engineering.dies d
    LEFT JOIN engineering.die_wear_counters dwc ON dwc.die_id = d.id
    OUTER APPLY (
        SELECT COUNT(*) AS total_incidents,
               SUM(CASE WHEN severity IN ('high','critical') THEN 1 ELSE 0 END) AS critical_incidents
        FROM maintenance.of_incidents oi WHERE oi.die_id = d.id
    ) inc
    OUTER APPLY (
        SELECT COUNT(*) AS quality_incidents
        FROM quality.die_quality_incidents qi WHERE qi.die_id = d.id
    ) dqi
    OUTER APPLY (
        SELECT COUNT(*) AS total_adjustments, MAX(created_at) AS last_adjustment_at
        FROM master.press_adjustments pa2 WHERE pa2.die_id = d.id
    ) pa
GO

-- =======================================================
-- VIEW: engineering.v_component_lifecycle
-- =======================================================
CREATE VIEW engineering.v_component_lifecycle AS
SELECT
    -- IdentificaciÃ³n del componente
    d.die_number,
    dc.position_code,
    dc.revision_code,
    dc.smart_code_base,
    dc.component_category,
    ci.barcode_id               AS instance_barcode,
    ci.manufacturing_batch,

    -- Estado actual
    ci.status                   AS instance_status,
    ci.current_length_mm,
    ci.regrind_count,
    ci.total_strokes            AS instance_total_strokes,
    dc.nominal_length_mm        AS genoma_length,
    dc.minimum_safe_length_mm   AS genoma_min_length,
    dc.max_regrind_cycles       AS genoma_max_regrinds,

    -- Evento del ciclo de vida
    cl.event_type,
    cl.created_at                AS event_date,
    cl.event_notes               AS event_description,
    cl.strokes_at_event,
    cl.strokes_since_last_event,
    cl.length_at_event_mm,
    cl.length_loss_mm,

    -- OT asociada al evento
    wo.wo_number                AS ot_number,
    wo.maintenance_type         AS ot_type,

    -- Operario que ejecutÃ³
    s.first_name + ' ' + s.last_name AS operario,

    -- MÃ¡quina utilizada
    mach.name                    AS machine_name,

    -- Empresa
    comp.name                   AS empresa

FROM engineering.component_instances ci
JOIN engineering.die_components dc ON dc.id = ci.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
JOIN box00_adn.companies comp ON comp.company_id = d.company_id
-- Eventos del ciclo de vida
LEFT JOIN maintenance.component_lifecycle_log cl ON cl.component_instance_id = ci.id
-- OT vinculada al evento
LEFT JOIN maintenance.work_orders wo ON wo.id = cl.work_order_id
-- Operario que hizo el evento
LEFT JOIN box00_adn.staff s ON s.id = cl.performed_by
-- MÃ¡quina (si aplica)
LEFT JOIN master.machines mach ON mach.id = wo.machine_id

WHERE ci.is_active = 1;
GO

-- =======================================================
-- VIEW: engineering.v_die_traceability_summary
-- =======================================================
CREATE VIEW engineering.v_die_traceability_summary AS
SELECT
    d.die_number,
    d.status AS die_status,
    d.total_strokes_lifetime,
    comp.name AS empresa,
    ISNULL(c.customer_name, 'Sin cliente') AS cliente,
    ISNULL(p.internal_code, 'Sin pieza') AS pieza,
    (SELECT COUNT(*) FROM engineering.die_components dc WHERE dc.die_id = d.id AND dc.is_active = 1) AS total_componentes,
    (SELECT COUNT(*) FROM engineering.component_instances ci
     JOIN engineering.die_components dc2 ON dc2.id = ci.component_def_id
     WHERE dc2.die_id = d.id AND ci.is_active = 1) AS instancias_activas,
    (SELECT COUNT(*) FROM maintenance.work_orders wo WHERE wo.die_id = d.id AND wo.is_active = 1) AS total_ots,
    (SELECT COUNT(*) FROM maintenance.work_orders wo2
     WHERE wo2.die_id = d.id AND wo2.status = 'in_progress') AS ots_en_curso,
    (SELECT MAX(wo3.completed_at) FROM maintenance.work_orders wo3
     WHERE wo3.die_id = d.id AND wo3.status = 'completed') AS ultima_ot_completada
FROM engineering.dies d
JOIN box00_adn.companies comp ON comp.company_id = d.company_id
LEFT JOIN engineering.die_production_map dpm ON dpm.die_id = d.id AND dpm.is_active = 1
LEFT JOIN engineering.products p ON p.id = dpm.product_id
LEFT JOIN engineering.customers c ON c.id = p.customer_id
WHERE d.is_active = 1;
GO

-- =======================================================
-- VIEW: engineering.vw_component_phase_averages
-- =======================================================
CREATE VIEW engineering.vw_component_phase_averages AS
SELECT
    oc.component_def_id,
    ocp.phase_type_id,
    pt.code AS phase_code,
    pt.name AS phase_name,
    COUNT(*) AS completed_count,
    AVG(ocp.actual_minutes) AS avg_minutes,
    MIN(ocp.actual_minutes) AS min_minutes,
    MAX(ocp.actual_minutes) AS max_minutes
FROM maintenance.of_component_phases ocp
JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
WHERE ocp.status = 'completed'
    AND ocp.actual_minutes IS NOT NULL
    AND ocp.is_active = 1
GROUP BY oc.component_def_id, ocp.phase_type_id, pt.code, pt.name;
GO

-- =======================================================
-- VIEW: maintenance.v_phase_cost_summary
-- =======================================================
CREATE VIEW maintenance.v_phase_cost_summary AS
SELECT
    oc.of_id                                                        AS of_id,
    ocp.of_component_id                                             AS line_id,
    ocp.id                                                          AS phase_id,
    ocp.sequence_order,
    dc.position_code,
    dc.revision_code,
    dc.component_category,
    pt.code                                                         AS phase_code,
    pt.name                                                         AS phase_name,
    pt.can_overlap,
    pt.machine_time_pct,
    ocp.machine_id,
    m.asset_code                                                    AS machine_asset_code,
    m.name                                                          AS machine_name,
    m.machine_category,
    COALESCE(NULLIF(m.machine_rate_eur_hour, 0), pt.machine_rate_eur_hour) AS machine_rate_effective,
    m.machine_rate_eur_hour                                         AS machine_rate_from_machine,
    pt.machine_rate_eur_hour                                        AS machine_rate_from_phase_type,
    ocp.status                                                      AS phase_status,
    ocp.estimated_minutes,
    ocp.actual_minutes,
    STUFF((
        SELECT DISTINCT N', ' + ISNULL(st2.first_name, N'') + N' ' + ISNULL(st2.last_name, N'')
        FROM maintenance.phase_time_logs ptl2
        JOIN box00_adn.staff st2 ON st2.id = ptl2.operator_id
        WHERE ptl2.of_component_phase_id = ocp.id AND ptl2.is_active = 1
        FOR XML PATH(N''), TYPE
    ).value(N'.', N'NVARCHAR(MAX)'), 1, 2, N'')                    AS operadores,
    (SELECT COUNT(*) FROM maintenance.phase_time_logs ptl3
     WHERE ptl3.of_component_phase_id = ocp.id
       AND ptl3.ended_at IS NULL AND ptl3.is_active = 1)            AS sesiones_activas,
    ISNULL(ocp.labor_cost_eur, 0)                                   AS labor_cost_eur,
    ISNULL(ocp.machine_cost_eur, 0)                                 AS machine_cost_eur,
    ISNULL(ocp.consumables_cost_eur, 0)                             AS consumables_cost_eur,
    ISNULL(ocp.total_cost_eur, 0)                                   AS total_cost_eur,
    ocp.estimated_cost_eur,
    CAST(ISNULL((
        SELECT SUM(ISNULL(ptl4.labor_cost_eur, 0))
        FROM maintenance.phase_time_logs ptl4
        WHERE ptl4.of_component_phase_id = ocp.id AND ptl4.is_active = 1
    ), 0) AS DECIMAL(18,4))                                         AS labor_cost_logged_eur,
    CAST(ISNULL((
        SELECT SUM(ISNULL(pc.total_cost_eur, 0))
        FROM maintenance.phase_consumables pc
        WHERE pc.of_component_phase_id = ocp.id AND pc.is_active = 1
    ), 0) AS DECIMAL(18,4))                                         AS consumables_logged_eur,
    ocp.is_subcontracted,
    ISNULL(ocp.subcontract_cost, 0)                                 AS subcontract_cost,
    ocp.started_at,
    ocp.completed_at,
    oc.company_id
FROM maintenance.of_component_phases ocp
JOIN maintenance.of_components oc           ON oc.id  = ocp.of_component_id
JOIN engineering.die_components dc          ON dc.id  = oc.component_def_id
JOIN master.manufacturing_phase_types pt    ON pt.id  = ocp.phase_type_id
LEFT JOIN master.machines m                 ON m.id   = ocp.machine_id AND m.is_active = 1
WHERE ocp.is_active = 1
  AND oc.is_active  = 1;
GO

-- =======================================================
-- VIEW: maintenance.v_phase_deviation_analysis
-- =======================================================
CREATE VIEW maintenance.v_phase_deviation_analysis AS
SELECT
    d.die_number,
    d.current_strokes,
    dc.component_category,
    dc.position_code,
    mpt.name AS phase_name,
    ocp.estimated_minutes,
    ocp.actual_minutes,
    ocp.actual_minutes - ocp.estimated_minutes AS deviation_min,
    CASE WHEN ocp.estimated_minutes > 0
         THEN CAST((ocp.actual_minutes - ocp.estimated_minutes) * 100.0 / ocp.estimated_minutes AS DECIMAL(5,1))
         ELSE 0 END AS deviation_pct,
    CASE
        WHEN ocp.estimated_minutes = 0 THEN 'N/A'
        WHEN (ocp.actual_minutes - ocp.estimated_minutes) * 100.0 / ocp.estimated_minutes < -5 THEN 'BAJO'
        WHEN (ocp.actual_minutes - ocp.estimated_minutes) * 100.0 / ocp.estimated_minutes <= 15 THEN 'OK'
        WHEN (ocp.actual_minutes - ocp.estimated_minutes) * 100.0 / ocp.estimated_minutes <= 35 THEN 'RETRASO'
        ELSE 'CRITICO'
    END AS status_desviacion,
    ocp.labor_cost_eur,
    ocp.machine_cost_eur,
    ocp.total_cost_eur,
    CAST(ocp.estimated_minutes / 60.0 * ISNULL(ptl.chr_snapshot_eur_hour, 25) AS DECIMAL(10,2)) AS estimated_cost_eur_calc,
    s.employee_code AS operario,
    ocp.started_at,
    ocp.completed_at,
    ocp.is_subcontracted,
    ocp.id AS phase_id,
    oc.id AS of_component_id
FROM maintenance.of_component_phases ocp
JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
JOIN engineering.die_components dc ON dc.id = oc.component_def_id
JOIN engineering.dies d ON d.id = dc.die_id
JOIN master.manufacturing_phase_types mpt ON mpt.id = ocp.phase_type_id
LEFT JOIN maintenance.phase_time_logs ptl ON ptl.of_component_phase_id = ocp.id
LEFT JOIN box00_adn.staff s ON s.id = ocp.operator_id
WHERE ocp.estimated_minutes > 0;
GO

-- =======================================================
-- VIEW: maintenance.v_preproduction_readiness
-- =======================================================
CREATE VIEW maintenance.v_preproduction_readiness AS
SELECT
    mo.id                                               AS of_id,
    mo.of_number,
    mo.company_id,
    mo.status                                           AS of_status,
    mo.die_id,

    -- â"?â"? TROQUEL â"?â"?
    d.die_number,
    d.status                                            AS die_status,
    d.current_strokes,
    d.strokes_since_sharpen,
    d.sharpen_limit_strokes,
    d.next_maintenance_due                              AS die_next_maintenance,

    -- Checks troquel
    CASE WHEN d.id IS NULL THEN NULL
         WHEN d.status NOT IN ('production', 'commissioning') THEN 1
         ELSE 0 END                                     AS die_not_operative,    -- BLOCKER
    CASE WHEN d.sharpen_limit_strokes IS NOT NULL
              AND d.strokes_since_sharpen >= d.sharpen_limit_strokes
         THEN 1 ELSE 0 END                             AS die_sharpen_needed,   -- WARNING
    CASE WHEN d.next_maintenance_due IS NOT NULL
              AND d.next_maintenance_due < CAST(SYSDATETIME() AS DATE)
         THEN 1 ELSE 0 END                             AS die_maintenance_overdue, -- WARNING

    -- â"?â"? MÃ?QUINAS ASIGNADAS (primera encontrada en fases) â"?â"?
    m_first.id                                          AS machine_id,
    m_first.asset_code                                  AS machine_asset_code,
    m_first.name                                        AS machine_name,
    m_first.status                                      AS machine_status,
    m_first.total_hours_operated,
    m_first.maintenance_interval_hours,
    m_first.next_maintenance_date                       AS machine_next_maintenance,
    m_first.calibration_required,
    m_first.next_calibration_date,

    -- Checks mÃ¡quina
    CASE WHEN m_first.id IS NULL THEN NULL
         WHEN m_first.status <> 'available' THEN 1
         ELSE 0 END                                     AS machine_not_available, -- BLOCKER
    CASE WHEN m_first.calibration_required = 1
              AND m_first.next_calibration_date IS NOT NULL
              AND m_first.next_calibration_date < CAST(SYSDATETIME() AS DATE)
         THEN 1 ELSE 0 END                             AS machine_calibration_expired, -- BLOCKER
    CASE WHEN m_first.maintenance_interval_hours IS NOT NULL
              AND m_first.total_hours_operated >= m_first.maintenance_interval_hours
         THEN 1 ELSE 0 END                             AS machine_mtbf_exceeded, -- WARNING
    CASE WHEN m_first.next_maintenance_date IS NOT NULL
              AND m_first.next_maintenance_date < CAST(SYSDATETIME() AS DATE)
         THEN 1 ELSE 0 END                             AS machine_maintenance_overdue, -- WARNING

    -- â"?â"? RESULTADO â"?â"?
    CASE
        WHEN (CASE WHEN d.id IS NOT NULL AND d.status NOT IN ('production','commissioning') THEN 1 ELSE 0 END) = 1
          OR (CASE WHEN m_first.id IS NOT NULL AND m_first.status <> 'available' THEN 1 ELSE 0 END) = 1
          OR (CASE WHEN m_first.calibration_required = 1
                        AND m_first.next_calibration_date IS NOT NULL
                        AND m_first.next_calibration_date < CAST(SYSDATETIME() AS DATE) THEN 1 ELSE 0 END) = 1
        THEN 'NO-GO'
        ELSE 'GO'
    END                                                 AS gate_result

FROM maintenance.manufacturing_orders mo
LEFT JOIN engineering.dies d ON d.id = mo.die_id AND d.is_active = 1
OUTER APPLY (
    -- Primera mÃ¡quina asignada en las fases de esta OF
    SELECT TOP 1 m.*
    FROM maintenance.of_component_phases ocp
    INNER JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
    INNER JOIN master.machines m ON m.id = ocp.machine_id
    WHERE oc.of_id = mo.id AND oc.is_active = 1 AND ocp.is_active = 1
      AND ocp.machine_id IS NOT NULL
) m_first
WHERE mo.is_active = 1
  AND mo.status IN ('draft', 'active', 'paused');
GO

-- =======================================================
-- VIEW: maintenance.v_quality_flags_active
-- =======================================================
-- ============================================================================
-- 6. VISTA: maintenance.v_quality_flags_active
--    Flags no-acknowledged con contexto OF/componente/fase
-- ============================================================================
CREATE   VIEW maintenance.v_quality_flags_active
AS
SELECT
    qf.id                    AS flag_id,
    qf.flag_type,
    qf.severity,
    qf.title,
    qf.detail,
    qf.metric_value,
    qf.metric_threshold,
    qf.is_acknowledged,
    qf.acknowledged_by,
    qf.acknowledged_at,
    qf.created_at            AS flag_created_at,
    -- Contexto fase
    qf.of_component_phase_id,
    ocp.phase_type_id,
    pt.code                  AS phase_code,
    pt.name                  AS phase_name,
    ocp.status               AS phase_status,
    ocp.actual_minutes,
    -- Contexto componente/OF
    oc.id                    AS of_component_id,
    oc.of_id,
    mo.of_number,
    oc.component_def_id,
    -- Contexto m├íquina
    qf.machine_id,
    m.asset_code             AS machine_asset_code,
    m.name                   AS machine_name,
    -- MTM para comparaci├│n
    mtm.standard_minutes     AS mtm_standard_minutes,
    mtm.tolerance_pct        AS mtm_tolerance_pct,
    qf.company_id
FROM maintenance.quality_flags qf
LEFT JOIN maintenance.of_component_phases ocp ON ocp.id = qf.of_component_phase_id
LEFT JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
LEFT JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = oc.of_id
LEFT JOIN master.machines m ON m.id = qf.machine_id
LEFT JOIN master.mtm_standard_times mtm
    ON mtm.phase_type_id = ocp.phase_type_id
    AND mtm.complexity_level = 'medium'
    AND mtm.material_category IS NULL
    AND mtm.is_active = 1
WHERE qf.is_active = 1;
GO

-- =======================================================
-- VIEW: maintenance.v_die_machining_cost_summary
-- =======================================================
CREATE VIEW maintenance.v_die_machining_cost_summary AS
SELECT
    d.die_number,
    d.num_stages,
    d.total_strokes_lifetime,
    d.current_strokes,
    p.internal_code AS product_code,
    wo.wo_number,
    wo.maintenance_type AS wo_type,
    wo.status AS wo_status,
    wo.completed_at,
    wo.total_cost AS wo_total_cost,
    (SELECT COUNT(*) FROM maintenance.work_order_operations woo WHERE woo.work_order_id = wo.id AND woo.is_active = 1) AS op_count,
    (SELECT SUM(ISNULL(woo.labor_cost_eur,0)) FROM maintenance.work_order_operations woo WHERE woo.work_order_id = wo.id AND woo.is_active = 1) AS total_labor_eur,
    (SELECT SUM(ISNULL(woo.machine_cost_eur,0)) FROM maintenance.work_order_operations woo WHERE woo.work_order_id = wo.id AND woo.is_active = 1) AS total_machine_eur,
    (SELECT SUM(ISNULL(woo.external_cost_eur,0)) FROM maintenance.work_order_operations woo WHERE woo.work_order_id = wo.id AND woo.is_active = 1) AS total_external_eur,
    (SELECT COUNT(*) FROM maintenance.work_order_components woc WHERE woc.work_order_id = wo.id AND woc.is_active = 1) AS components_linked
FROM engineering.dies d
JOIN maintenance.work_orders wo ON wo.die_id = d.id AND wo.is_active = 1
LEFT JOIN engineering.die_production_map dpm ON dpm.die_id = d.id
LEFT JOIN engineering.products p ON p.id = dpm.product_id
WHERE d.is_active = 1
  AND wo.wo_number LIKE 'OT-%';
GO

-- =======================================================
-- VIEW: maintenance.v_die_total_investment
-- =======================================================
CREATE VIEW maintenance.v_die_total_investment AS
SELECT
    d.die_number,
    d.num_stages,
    d.total_strokes_lifetime,
    (SELECT STRING_AGG(px.internal_code, ', ') FROM (SELECT DISTINCT p2.internal_code FROM engineering.die_production_map dpm2 JOIN engineering.products p2 ON p2.id = dpm2.product_id WHERE dpm2.die_id = d.id) px) AS product_codes,
    COUNT(DISTINCT wo.id) AS total_work_orders,
    SUM(CASE WHEN wo.wo_number LIKE 'OT-FAB-%' THEN 1 ELSE 0 END) AS fabrication_wos,
    SUM(CASE WHEN wo.wo_number LIKE 'OT-MTO-%' THEN 1 ELSE 0 END) AS maintenance_wos,
    SUM(CASE WHEN wo.wo_number LIKE 'OT-REP-%' THEN 1 ELSE 0 END) AS replacement_wos,
    SUM(ISNULL(wo.total_cost, 0)) AS total_investment_eur,
    SUM(CASE WHEN wo.wo_number LIKE 'OT-FAB-%' THEN ISNULL(wo.total_cost, 0) ELSE 0 END) AS fabrication_cost_eur,
    SUM(CASE WHEN wo.wo_number LIKE 'OT-MTO-%' THEN ISNULL(wo.total_cost, 0) ELSE 0 END) AS maintenance_cost_eur,
    SUM(CASE WHEN wo.wo_number LIKE 'OT-REP-%' THEN ISNULL(wo.total_cost, 0) ELSE 0 END) AS replacement_cost_eur,
    (SELECT COUNT(*) FROM maintenance.of_incidents inc WHERE inc.die_id = d.id AND inc.is_active = 1) AS total_incidents,
    CASE WHEN d.total_strokes_lifetime > 0
         THEN ROUND(SUM(ISNULL(wo.total_cost, 0)) / (CAST(d.total_strokes_lifetime AS DECIMAL) / 1000000.0), 2)
         ELSE NULL END AS cost_per_million_strokes_eur
FROM engineering.dies d
LEFT JOIN maintenance.work_orders wo ON wo.die_id = d.id AND wo.is_active = 1 AND wo.wo_number LIKE 'OT-%'
LEFT JOIN engineering.die_production_map dpm ON dpm.die_id = d.id
LEFT JOIN engineering.products p ON p.id = dpm.product_id
WHERE d.is_active = 1 AND d.die_number LIKE 'M-20%'
GROUP BY d.id, d.die_number, d.num_stages, d.total_strokes_lifetime;
GO

-- =======================================================
-- VIEW: rrhh.v_operator_fatigue_realtime
-- =======================================================
CREATE VIEW rrhh.v_operator_fatigue_realtime AS
WITH work_7d AS (
    SELECT
        ptl.operator_id,
        SUM(ptl.duration_minutes) / 60.0 AS hours_7d,
        COUNT(DISTINCT CAST(ptl.started_at AS DATE)) AS days_worked_7d,
        SUM(CASE WHEN ptl.checkout_reason IS NOT NULL AND ptl.checkout_reason <> 'normal' THEN 1 ELSE 0 END) AS pause_count_7d,
        MAX(ptl.ended_at) AS last_activity
    FROM maintenance.phase_time_logs ptl
    WHERE ptl.is_active = 1 AND ptl.started_at >= DATEADD(DAY, -7, SYSDATETIME()) AND ptl.duration_minutes IS NOT NULL
    GROUP BY ptl.operator_id
),
underruns_7d AS (
    SELECT qf.created_by AS operator_id, COUNT(*) AS underrun_count_7d
    FROM maintenance.quality_flags qf
    WHERE qf.flag_type = 'time_underrun' AND qf.is_active = 1 AND qf.created_at >= DATEADD(DAY, -7, SYSDATETIME())
    GROUP BY qf.created_by
),
consecutive AS (
    SELECT ptl.operator_id,
        COUNT(DISTINCT CAST(ptl.started_at AS DATE)) AS consecutive_days
    FROM maintenance.phase_time_logs ptl
    WHERE ptl.is_active = 1 AND ptl.duration_minutes IS NOT NULL
      AND ptl.started_at >= DATEADD(DAY, -14, SYSDATETIME())
      AND CAST(ptl.started_at AS DATE) >= (
          SELECT ISNULL(DATEADD(DAY, 1,
              (SELECT TOP 1 d.dt FROM (
                  SELECT DATEADD(DAY, -n.n, CAST(SYSDATETIME() AS DATE)) AS dt
                  FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13)) n(n)
              ) d WHERE d.dt NOT IN (
                  SELECT DISTINCT CAST(p2.started_at AS DATE) FROM maintenance.phase_time_logs p2
                  WHERE p2.operator_id = ptl.operator_id AND p2.is_active = 1 AND p2.duration_minutes IS NOT NULL
              ) AND d.dt < CAST(SYSDATETIME() AS DATE) ORDER BY d.dt DESC)
          ), DATEADD(DAY, -14, CAST(SYSDATETIME() AS DATE)))
      )
    GROUP BY ptl.operator_id
)
SELECT
    s.id AS staff_id, s.employee_code,
    s.first_name + N' ' + s.last_name AS staff_name,
    s.company_id,
    ISNULL(w.hours_7d, 0) AS hours_7d,
    ISNULL(w.days_worked_7d, 0) AS days_worked_7d,
    ISNULL(c.consecutive_days, 0) AS consecutive_days,
    ISNULL(w.pause_count_7d, 0) AS pause_count_7d,
    ISNULL(u.underrun_count_7d, 0) AS underrun_count_7d,
    w.last_activity,
    CAST(
        LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30)
      + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25)
      + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20)
      + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15)
      + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8
                   THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10)
    AS DECIMAL(5,2)) AS auto_ifc_score,
    CASE
        WHEN LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30) + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25) + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20) + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15) + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8 THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10) >= 70 THEN 'critical'
        WHEN LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30) + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25) + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20) + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15) + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8 THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10) >= 50 THEN 'high'
        WHEN LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30) + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25) + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20) + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15) + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8 THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10) >= 30 THEN 'elevated'
        ELSE 'normal'
    END AS auto_risk_level
FROM box00_adn.staff s
LEFT JOIN work_7d w ON w.operator_id = s.id
LEFT JOIN underruns_7d u ON u.operator_id = s.id
LEFT JOIN consecutive c ON c.operator_id = s.id
WHERE s.is_active = 1;
GO

-- =======================================================
-- VIEW: rrhh.v_ifc_completo
-- =======================================================
-- Vista: Ã?ndice de Fatiga Cognitiva completo (8 variables)
-- FÃ³rmula ponderada: cada componente aporta un score 0-100 normalizado.
-- Pesos diseÃ±ados con input de Experto #7 (Mto Predictivo) y #6 (PLC/SCADA).
CREATE VIEW rrhh.v_ifc_completo AS
SELECT
    fr.id,
    fr.staff_id,
    s.employee_code,
    s.first_name + N' ' + s.last_name  AS nombre_completo,
    fr.record_date,
    fr.shift,

    -- Variables base (siempre presentes)
    fr.cognitive_load,
    fr.physical_load,
    fr.hours_worked,
    fr.consecutive_days,

    -- Variables ambientales/fisiolÃ³gicas (opcionales)
    fr.ambient_noise_db,
    fr.ambient_temp_c,
    fr.hydration_level,
    fr.commute_distance_km,

    -- IFC Score: 0-100 (mayor = mÃ¡s fatigado = mÃ¡s riesgo)
    -- Pesos: cognitiva 25%, fÃ­sica 20%, horas 15%, dÃ­as consecutivos 15%,
    --         ruido 8%, temperatura 7%, hidrataciÃ³n 5%, desplazamiento 5%
    CAST(
        (fr.cognitive_load * 2.5)                                                    -- 0-25
      + (fr.physical_load * 2.0)                                                     -- 0-20
      + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15)
              ELSE 0 END)                                                            -- 0-15
      + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15)
              ELSE 0 END)                                                            -- 0-15
      + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8)
                    ELSE 0 END, 0)                                                   -- 0-8
      + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                    WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7)
                    ELSE 0 END, 0)                                                   -- 0-7
      + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0
                    ELSE 0 END, 0)                                                   -- 0-5
      + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5)
                    ELSE 0 END, 0)                                                   -- 0-5
    AS DECIMAL(5,2))                                AS ifc_score,                    -- 0-100

    -- Risk level calculado (reemplaza el manual)
    CASE
        WHEN (
            (fr.cognitive_load * 2.5)
          + (fr.physical_load * 2.0)
          + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15) ELSE 0 END)
          + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15) ELSE 0 END)
          + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                        WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0 ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5) ELSE 0 END, 0)
        ) >= 70 THEN 'critical'
        WHEN (
            (fr.cognitive_load * 2.5)
          + (fr.physical_load * 2.0)
          + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15) ELSE 0 END)
          + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15) ELSE 0 END)
          + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                        WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0 ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5) ELSE 0 END, 0)
        ) >= 50 THEN 'high'
        WHEN (
            (fr.cognitive_load * 2.5)
          + (fr.physical_load * 2.0)
          + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15) ELSE 0 END)
          + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15) ELSE 0 END)
          + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                        WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0 ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5) ELSE 0 END, 0)
        ) >= 30 THEN 'elevated'
        ELSE 'normal'
    END                                             AS ifc_risk_level,

    -- NÃºmero de sensores activos (de 8 posibles)
    4 + CASE WHEN fr.ambient_noise_db IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.ambient_temp_c IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.hydration_level IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.commute_distance_km IS NOT NULL THEN 1 ELSE 0 END
                                                    AS sensors_active

FROM rrhh.fatigue_records fr
INNER JOIN box00_adn.staff s ON fr.staff_id = s.id;
GO

-- =======================================================
-- VIEW: rrhh.v_gct_precio_hora
-- =======================================================
CREATE VIEW rrhh.v_gct_precio_hora AS
SELECT
    p.personal_directo_num,
    p.personal_indirecto_num,
    p.dias_trabajados,
    p.horas_diarias,
    p.beneficio_objetivo,
    p.porcentaje_eficiencia,

    -- Sueldos
    ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_directo   = 1 AND is_active = 1), 0) AS sueldos_directos,
    ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_indirecto = 1 AND is_active = 1), 0) AS sueldos_indirectos,

    -- AmortizaciÃ³n maquinaria
    ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE 0 END)
            FROM rrhh.gct_costes_directos WHERE es_maquinaria = 1 AND is_active = 1), 0) AS amortizacion_anual,

    -- Otros costes directos (herramientas, fungibles)
    ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE precio_compra END)
            FROM rrhh.gct_costes_directos WHERE es_maquinaria = 0 AND is_active = 1), 0) AS otros_directos,

    -- Gastos indirectos (estructura)
    ISNULL((SELECT SUM(importe_anual) FROM rrhh.gct_gastos_indirectos WHERE is_active = 1), 0) AS gastos_indirectos,

    -- Horas facturables (base del denominador CHR)
    CAST(p.personal_directo_num AS DECIMAL(18,6))
        * CAST(p.dias_trabajados   AS DECIMAL(18,6))
        * CAST(p.horas_diarias     AS DECIMAL(18,6))
        * CAST(p.porcentaje_eficiencia AS DECIMAL(18,6))        AS horas_facturables,

    -- Total estructura
    CAST(
        ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_directo   = 1 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_indirecto = 1 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE 0 END)
                FROM rrhh.gct_costes_directos WHERE es_maquinaria = 1 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE precio_compra END)
                FROM rrhh.gct_costes_directos WHERE es_maquinaria = 0 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(importe_anual) FROM rrhh.gct_gastos_indirectos WHERE is_active = 1), 0)
      + p.beneficio_objetivo
    AS DECIMAL(18,6))                                           AS total_estructura,

    -- CHR â?" Coste Hora Real â?" precisiÃ³n micrÃ³nica DECIMAL(18,6)
    CAST(
        CASE
            WHEN (   CAST(p.personal_directo_num   AS DECIMAL(18,6))
                   * CAST(p.dias_trabajados         AS DECIMAL(18,6))
                   * CAST(p.horas_diarias           AS DECIMAL(18,6))
                   * CAST(p.porcentaje_eficiencia   AS DECIMAL(18,6))
                 ) > 0
            THEN (
                ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_directo   = 1 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_indirecto = 1 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE 0 END)
                        FROM rrhh.gct_costes_directos WHERE es_maquinaria = 1 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE precio_compra END)
                        FROM rrhh.gct_costes_directos WHERE es_maquinaria = 0 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(importe_anual) FROM rrhh.gct_gastos_indirectos WHERE is_active = 1), 0)
              + p.beneficio_objetivo
            ) / (
                  CAST(p.personal_directo_num   AS DECIMAL(18,6))
                * CAST(p.dias_trabajados         AS DECIMAL(18,6))
                * CAST(p.horas_diarias           AS DECIMAL(18,6))
                * CAST(p.porcentaje_eficiencia   AS DECIMAL(18,6))
            )
            ELSE 0
        END
    AS DECIMAL(18,6))                                           AS chr_hora
FROM rrhh.gct_parametros p;
GO

-- =======================================================
-- VIEW: rrhh.v_chr_real
-- =======================================================
CREATE VIEW rrhh.v_chr_real AS
SELECT
    gp.staff_id,
    s.employee_code,
    s.first_name + ' ' + s.last_name AS nombre,
    gp.es_directo,
    gp.sueldo_bruto_anual,
    ISNULL(gp.coste_formacion_anual, 0) AS coste_formacion,
    wc.calendar_year,
    wc.total_hours AS horas_convenio,
    ISNULL(abs_sum.horas_ausencia, 0) AS horas_ausencia,
    ISNULL(abs_sum.dias_ausencia, 0) AS dias_ausencia,
    wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0) AS horas_reales,
    CAST(gp.sueldo_bruto_anual / NULLIF(wc.total_hours, 0) AS DECIMAL(8,2)) AS chr_convenio_eur_h,
    CASE
        WHEN (wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0)) > 0
        THEN CAST((gp.sueldo_bruto_anual + ISNULL(gp.coste_formacion_anual, 0))
             / (wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0)) AS DECIMAL(8,2))
        ELSE 0
    END AS chr_real_eur_h,
    CAST(ISNULL(abs_sum.horas_ausencia, 0) * 100.0 / NULLIF(wc.total_hours, 0) AS DECIMAL(5,2)) AS absentismo_pct
FROM rrhh.gct_personal gp
JOIN box00_adn.staff s ON s.id = gp.staff_id
JOIN rrhh.work_calendars wc ON wc.company_id = s.company_id AND wc.is_active = 1
LEFT JOIN (
    SELECT staff_id, YEAR(absence_date) AS yr,
           SUM(hours_absent) AS horas_ausencia,
           COUNT(*) AS dias_ausencia
    FROM rrhh.employee_absences WHERE is_active = 1
    GROUP BY staff_id, YEAR(absence_date)
) abs_sum ON abs_sum.staff_id = gp.staff_id AND abs_sum.yr = wc.calendar_year
WHERE gp.is_active = 1;
GO

-- =======================================================
-- VIEW: rrhh.v_cet_por_empleado
-- =======================================================
CREATE VIEW rrhh.v_cet_por_empleado AS
WITH
seguros AS (
    SELECT
        CAST(ISNULL(SUM(importe_anual), 0) AS DECIMAL(18,6)) AS total_anual
    FROM rrhh.gct_gastos_indirectos
    WHERE concepto LIKE '%segur%' AND is_active = 1
),
headcount AS (
    SELECT COUNT(*) AS total FROM rrhh.gct_personal WHERE is_active = 1
)
SELECT
    gp.id                                               AS gct_personal_id,
    gp.staff_id,
    s.employee_code,
    s.first_name + N' ' + s.last_name                  AS nombre_completo,
    s.company_id,

    -- Componentes CET
    CAST(gp.sueldo_bruto_anual AS DECIMAL(18,6))        AS salario_bruto_anual,

    CAST(gp.sueldo_bruto_anual * 0.304600
        AS DECIMAL(18,6))                               AS seguridad_social_empresa,

    CAST(
        CASE WHEN h.total > 0
             THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6))
             ELSE 0
        END
    AS DECIMAL(18,6))                                   AS prorrateo_seguros,

    CAST(0 AS DECIMAL(18,6))                            AS amortizacion_epis,

    CAST(gp.coste_formacion_anual AS DECIMAL(18,6))     AS coste_formacion_anual,

    -- CET Total (incluye formaciÃ³n)
    CAST(
        gp.sueldo_bruto_anual
      + (gp.sueldo_bruto_anual * 0.304600)
      + CASE WHEN h.total > 0 THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6)) ELSE 0 END
      + 0                                               -- amortizacion_epis
      + gp.coste_formacion_anual
    AS DECIMAL(18,6))                                   AS cet_anual,

    -- CHR individual: CET / horas facturables individuales
    CAST(
        CASE WHEN (par.dias_trabajados * par.horas_diarias * par.porcentaje_eficiencia) > 0
        THEN (
            gp.sueldo_bruto_anual
          + (gp.sueldo_bruto_anual * 0.304600)
          + CASE WHEN h.total > 0 THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6)) ELSE 0 END
          + gp.coste_formacion_anual
        ) / (par.dias_trabajados * par.horas_diarias * par.porcentaje_eficiencia)
        ELSE 0
        END
    AS DECIMAL(18,6))                                   AS chr_individual,

    gp.es_directo,
    gp.es_indirecto

FROM rrhh.gct_personal gp
INNER JOIN box00_adn.staff s
    ON gp.staff_id = s.id
CROSS JOIN seguros seg
CROSS JOIN headcount h
CROSS JOIN (SELECT TOP 1 dias_trabajados, horas_diarias, porcentaje_eficiencia
            FROM rrhh.gct_parametros ORDER BY id) par
WHERE gp.is_active = 1;
GO

-- =======================================================
-- VIEW: rrhh.v_pgo_ranking
-- =======================================================
CREATE VIEW rrhh.v_pgo_ranking AS
SELECT TOP 100
  s.id as staff_id,
  s.first_name + ' ' + s.last_name as companero,
  s.company_id,
  ISNULL((SELECT SUM(pr.points) FROM rrhh.pgo_recognitions pr WHERE pr.to_staff_id = s.id), 0)
  + ISNULL((SELECT COUNT(*) * 5 FROM rrhh.pgo_recognitions pr WHERE pr.from_staff_id = s.id), 0)
  + ISNULL((SELECT SUM(ip.points_awarded) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id), 0)
  + ISNULL((SELECT CAST(SUM(ks.duration_hours) * 10 AS INT) FROM rrhh.pgo_knowledge_shares ks WHERE ks.teacher_id = s.id), 0)
  + ISNULL((SELECT COUNT(*) * 20 FROM rrhh.staff_badges sb WHERE sb.staff_id = s.id AND sb.is_active = 1), 0)
  as pgo_total_score,
  (SELECT COUNT(*) FROM rrhh.staff_badges sb WHERE sb.staff_id = s.id AND sb.is_active = 1) as badges,
  ISNULL((SELECT SUM(ks.duration_hours) FROM rrhh.pgo_knowledge_shares ks WHERE ks.teacher_id = s.id), 0) as hours_teaching,
  (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id AND ip.status = 'completed') as kaizens_completed
FROM box00_adn.staff s
WHERE s.is_active = 1
ORDER BY pgo_total_score DESC;
GO

-- =======================================================
-- VIEW: rrhh.v_pgo_companero
-- =======================================================
CREATE   VIEW rrhh.v_pgo_companero AS
SELECT
  s.id as staff_id,
  s.first_name + ' ' + s.last_name as companero,
  s.company_id,
  (SELECT COUNT(*) FROM rrhh.pgo_recognitions pr WHERE pr.to_staff_id = s.id AND pr.created_at >= DATEADD(DAY, -90, SYSDATETIME())) as recognitions_received_90d,
  (SELECT COUNT(*) FROM rrhh.pgo_recognitions pr WHERE pr.from_staff_id = s.id AND pr.created_at >= DATEADD(DAY, -90, SYSDATETIME())) as recognitions_given_90d,
  (SELECT ISNULL(SUM(pr.points), 0) FROM rrhh.pgo_recognitions pr WHERE pr.to_staff_id = s.id) as total_points_received,
  (SELECT COUNT(*) FROM rrhh.staff_badges sb WHERE sb.staff_id = s.id AND sb.is_active = 1) as badges_count,
  (SELECT ISNULL(SUM(ks.duration_hours), 0) FROM rrhh.pgo_knowledge_shares ks WHERE ks.teacher_id = s.id) as teaching_hours,
  (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id) as proposals_total,
  (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id AND ip.status = 'completed') as proposals_completed,
  (SELECT MAX(iq.level) FROM rrhh.iluo_qualifications iq WHERE iq.staff_id = s.id AND iq.is_active = 1) as max_iluo_level
FROM box00_adn.staff s
WHERE s.is_active = 1;
GO

-- =======================================================
-- VIEW: quality.v_spc_status
-- =======================================================
CREATE VIEW quality.v_spc_status AS
SELECT
    c.chart_id,
    c.chart_code,
    c.characteristic_name,
    c.chart_type,
    c.machine_id,
    c.is_active,
    cap.cpk AS latest_cpk,
    cap.ppk AS latest_ppk,
    cap.capability_status,
    cap.sigma_level,
    (SELECT COUNT(*) FROM quality.spc_readings r WHERE r.chart_id = c.chart_id AND r.is_out_of_control = 1
     AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS ooc_last_30d,
    (SELECT COUNT(*) FROM quality.spc_readings r WHERE r.chart_id = c.chart_id
     AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS readings_last_30d
FROM quality.spc_charts c
OUTER APPLY (
    SELECT TOP 1 cpk, ppk, capability_status, sigma_level
    FROM quality.spc_capability cap
    WHERE cap.chart_id = c.chart_id
    ORDER BY cap.period_end DESC
) cap;
GO

-- =======================================================
-- VIEW: quality.v_fmea_risk_summary
-- =======================================================
CREATE VIEW quality.v_fmea_risk_summary AS
SELECT
    h.fmea_id,
    h.fmea_code,
    h.title,
    h.fmea_type,
    h.status,
    COUNT(i.item_id) AS total_items,
    SUM(CASE WHEN i.ap_level = 'H' THEN 1 ELSE 0 END) AS high_priority,
    SUM(CASE WHEN i.ap_level = 'M' THEN 1 ELSE 0 END) AS medium_priority,
    SUM(CASE WHEN i.ap_level = 'L' THEN 1 ELSE 0 END) AS low_priority,
    AVG(CAST(i.rpn AS FLOAT)) AS avg_rpn,
    MAX(i.rpn) AS max_rpn,
    SUM(CASE WHEN i.action_completed_at IS NOT NULL THEN 1 ELSE 0 END) AS actions_completed,
    SUM(CASE WHEN i.recommended_action IS NOT NULL AND i.action_completed_at IS NULL THEN 1 ELSE 0 END) AS actions_pending
FROM quality.fmea_headers h
LEFT JOIN quality.fmea_items i ON h.fmea_id = i.fmea_id
GROUP BY h.fmea_id, h.fmea_code, h.title, h.fmea_type, h.status;
GO

-- =======================================================
-- VIEW: quality.v_automotive_readiness
-- =======================================================
CREATE VIEW quality.v_automotive_readiness AS
SELECT
  'PPAP' as area,
  (SELECT COUNT(*) FROM quality.ppap_submissions WHERE status='approved' AND is_active=1) as completed,
  (SELECT COUNT(*) FROM quality.ppap_submissions WHERE status IN ('in_preparation','submitted') AND is_active=1) as in_progress,
  (SELECT COUNT(*) FROM quality.ppap_submissions WHERE status='rejected' AND is_active=1) as issues
UNION ALL SELECT
  'MSA',
  (SELECT COUNT(*) FROM quality.msa_studies WHERE verdict='acceptable' AND is_active=1),
  (SELECT COUNT(*) FROM quality.msa_studies WHERE verdict='pending' AND is_active=1),
  (SELECT COUNT(*) FROM quality.msa_studies WHERE verdict='unacceptable' AND is_active=1)
UNION ALL SELECT
  'Capability',
  (SELECT COUNT(*) FROM quality.capability_studies WHERE verdict='capable' AND is_active=1),
  (SELECT COUNT(*) FROM quality.capability_studies WHERE verdict='pending' AND is_active=1),
  (SELECT COUNT(*) FROM quality.capability_studies WHERE verdict='not_capable' AND is_active=1);
GO

-- =======================================================
-- VIEW: quality.v_amfe_risk_matrix
-- =======================================================
CREATE VIEW quality.v_amfe_risk_matrix AS
SELECT
    ad.amfe_code, ad.title AS amfe_title, ad.amfe_type,
    al.line_number, al.process_step,
    al.potential_failure_mode, al.potential_effect, al.potential_cause,
    al.severity, al.occurrence, al.detection, al.rpn,
    al.new_severity, al.new_occurrence, al.new_detection, al.new_rpn,
    al.recommended_action, al.action_status,
    d.die_number, p.internal_code AS product_code,
    CONCAT(r.first_name, ' ', r.last_name) AS accion_responsable,
    CASE
        WHEN al.rpn >= 200 THEN 'critico'
        WHEN al.rpn >= 100 THEN 'alto'
        WHEN al.rpn >= 50 THEN 'medio'
        ELSE 'bajo'
    END AS risk_level
FROM quality.amfe_lines al
JOIN quality.amfe_documents ad ON ad.id = al.amfe_id
LEFT JOIN engineering.dies d ON d.id = ad.die_id
LEFT JOIN engineering.products p ON p.id = ad.product_id
LEFT JOIN box00_adn.staff r ON r.id = al.action_responsible_id
WHERE al.is_active = 1 AND ad.is_active = 1;
GO

-- =======================================================
-- VIEW: sustainability.v_monthly_carbon_summary
-- =======================================================
CREATE VIEW sustainability.v_monthly_carbon_summary
AS
SELECT
    os.company_id,
    YEAR(os.shift_date)     AS year,
    MONTH(os.shift_date)    AS month,
    COUNT(*)                AS total_shifts,
    SUM(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
    )                       AS total_energy_kwh,
    SUM(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
        * 0.25
    )                       AS total_co2_kg,
    SUM(ISNULL(os.good_parts, 0)) AS total_good_parts,
    CASE WHEN SUM(ISNULL(os.good_parts, 0)) > 0
         THEN SUM(
                  ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
                  * 0.25
              ) / SUM(ISNULL(os.good_parts, 0))
         ELSE NULL
    END                     AS avg_co2_per_piece_kg,
    COUNT(DISTINCT os.machine_id) AS machines_active
FROM telemetry.oee_shifts os
JOIN master.machines m ON os.machine_id = m.id
WHERE os.is_active = 1
GROUP BY os.company_id, YEAR(os.shift_date), MONTH(os.shift_date);
GO

-- =======================================================
-- VIEW: sustainability.v_shift_carbon_footprint
-- =======================================================
CREATE VIEW sustainability.v_shift_carbon_footprint
AS
SELECT
    os.id                   AS shift_id,
    os.machine_id,
    os.company_id,
    os.shift_date,
    os.shift_number,
    m.name                  AS machine_name,
    m.asset_code            AS machine_code,
    CAST(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
    AS DECIMAL(10,2))       AS energy_kwh,
    CAST(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
        * 0.25
    AS DECIMAL(10,3))       AS co2_kg,
    CASE WHEN ISNULL(os.good_parts, 0) > 0
         THEN CAST(
             ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
             * 0.25 / os.good_parts
         AS DECIMAL(10,6))
         ELSE NULL
    END                     AS co2_per_piece_kg,
    os.total_strokes,
    os.good_parts,
    os.oee_pct,
    os.is_active
FROM telemetry.oee_shifts os
JOIN master.machines m ON os.machine_id = m.id
WHERE os.is_active = 1;
GO

-- =======================================================
-- VIEW: sustainability.v_esg_scorecard
-- =======================================================
CREATE VIEW sustainability.v_esg_scorecard AS
SELECT
    t.target_code,
    t.category,
    t.description,
    t.metric_unit,
    t.baseline_value,
    t.target_value,
    t.current_value,
    t.reduction_pct,
    t.target_year,
    CASE WHEN t.current_value IS NULL THEN 'NO DATA'
         WHEN t.current_value <= t.target_value THEN 'ACHIEVED'
         WHEN t.reduction_pct >= 0 THEN 'ON TRACK'
         ELSE 'BEHIND' END AS progress_status,
    t.sdg_alignment
FROM sustainability.sustainability_targets t;
GO

-- =======================================================
-- VIEW: supply.v_supplier_scorecard
-- =======================================================
CREATE VIEW supply.v_supplier_scorecard AS
SELECT
    s.supplier_id,
    s.supplier_code,
    s.name,
    s.tier_level,
    s.country_code,
    s.geographic_risk,
    s.financial_risk,
    s.esg_score,
    s.is_approved,
    p.overall_score AS latest_score,
    p.on_time_delivery_pct AS latest_otd,
    p.quality_ppm AS latest_ppm,
    (SELECT COUNT(*) FROM supply.supplier_materials sm WHERE sm.supplier_id = s.supplier_id AND sm.is_active = 1) AS active_materials,
    (SELECT COUNT(*) FROM supply.supply_risk_events re WHERE re.supplier_id = s.supplier_id AND re.status = 'ACTIVE') AS active_risks,
    (SELECT COUNT(*) FROM supply.supplier_materials sm WHERE sm.supplier_id = s.supplier_id AND sm.criticality = 'SINGLE_SOURCE') AS single_source_materials
FROM supply.suppliers s
OUTER APPLY (
    SELECT TOP 1 overall_score, on_time_delivery_pct, quality_ppm
    FROM supply.supplier_performance p
    WHERE p.supplier_id = s.supplier_id
    ORDER BY p.period_year DESC, p.period_month DESC
) p
WHERE s.is_active = 1;
GO

-- =======================================================
-- VIEW: supply.v_risk_dashboard
-- =======================================================
CREATE VIEW supply.v_risk_dashboard AS
SELECT
    'Active Risks' AS metric,
    CAST(COUNT(*) AS NVARCHAR(20)) AS value
FROM supply.supply_risk_events WHERE status = 'ACTIVE'
UNION ALL
SELECT 'Critical Risks',
    CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supply_risk_events WHERE status = 'ACTIVE' AND severity = 'CRITICAL'
UNION ALL
SELECT 'Single Source Materials',
    CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supplier_materials WHERE criticality = 'SINGLE_SOURCE' AND is_active = 1
UNION ALL
SELECT 'Unapproved Suppliers',
    CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.suppliers WHERE is_approved = 0 AND is_active = 1
UNION ALL
SELECT 'Avg Supplier Score',
    CAST(ISNULL(AVG(overall_score), 0) AS NVARCHAR(20))
FROM supply.supplier_performance sp
WHERE sp.period_year = YEAR(GETUTCDATE()) AND sp.period_month = MONTH(GETUTCDATE());
GO

-- =======================================================
-- VIEW: financial.v_project_margin
-- =======================================================
CREATE VIEW financial.v_project_margin AS
SELECT
    pp.project_id,
    p.project_code,
    p.project_name,
    SUM(pp.total_revenue_eur) AS total_revenue,
    SUM(pp.total_cost_eur) AS total_cost,
    SUM(pp.margin_eur) AS total_margin,
    CASE WHEN SUM(pp.total_revenue_eur) > 0
         THEN SUM(pp.margin_eur) / SUM(pp.total_revenue_eur) * 100
         ELSE 0 END AS margin_pct,
    SUM(pp.pieces_produced) AS total_produced,
    SUM(pp.pieces_shipped) AS total_shipped,
    AVG(pp.oee_pct) AS avg_oee
FROM financial.project_profitability pp
JOIN commercial.projects p ON pp.project_id = p.id
GROUP BY pp.project_id, p.project_code, p.project_name;
GO

-- =======================================================
-- VIEW: financial.v_controller_summary
-- =======================================================
CREATE VIEW financial.v_controller_summary AS
WITH staff_costs AS (
    SELECT
        company_id,
        fiscal_year,
        COUNT(*) AS total_employees,
        SUM(CASE WHEN is_direct = 1 THEN 1 ELSE 0 END) AS direct_employees,
        SUM(CASE WHEN is_direct = 0 THEN 1 ELSE 0 END) AS indirect_employees,
        SUM(annual_gross_salary_eur) AS total_salaries,
        SUM(social_security_eur) AS total_ss,
        SUM(total_cost_eur) AS total_labor_cost,
        SUM(severance_provision_eur) AS total_severance_provision,
        SUM(total_cost_eur) + SUM(ISNULL(severance_provision_eur, 0)) AS total_cost_with_severance,
        AVG(annual_gross_salary_eur) AS avg_salary,
        AVG(severance_provision_eur) AS avg_severance
    FROM costing.gct_staff_costs
    WHERE is_active = 1
    GROUP BY company_id, fiscal_year
),
asset_costs AS (
    SELECT
        company_id,
        COUNT(*) AS total_assets,
        SUM(CASE WHEN annual_depreciation_eur > 0 THEN annual_depreciation_eur ELSE 0 END) AS total_depreciation
    FROM costing.gct_assets
    WHERE is_active = 1
    GROUP BY company_id
),
expense_costs AS (
    SELECT
        company_id,
        fiscal_year,
        SUM(CASE WHEN is_direct = 1 THEN annual_amount_eur ELSE 0 END) AS direct_expenses,
        SUM(CASE WHEN is_direct = 0 THEN annual_amount_eur ELSE 0 END) AS indirect_expenses,
        SUM(annual_amount_eur) AS total_expenses
    FROM costing.gct_expenses
    WHERE is_active = 1
    GROUP BY company_id, fiscal_year
),
invoicing AS (
    SELECT
        company_id,
        YEAR(invoice_date) AS fiscal_year,
        COUNT(*) AS total_invoices,
        SUM(total_amount_eur) AS total_invoiced,
        SUM(CASE WHEN status = 'paid' THEN total_amount_eur ELSE 0 END) AS total_collected,
        SUM(CASE WHEN status IN ('sent','overdue') THEN total_amount_eur ELSE 0 END) AS total_pending
    FROM financial.invoices
    GROUP BY company_id, YEAR(invoice_date)
),
hourly AS (
    SELECT company_id, fiscal_year, calculated_hourly_rate
    FROM costing.hourly_rate_config
    WHERE is_active = 1
)
SELECT
    ISNULL(s.company_id, ISNULL(e.company_id, i.company_id)) AS company_id,
    ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) AS fiscal_year,
    ISNULL(s.total_employees, 0) AS total_employees,
    ISNULL(s.direct_employees, 0) AS direct_employees,
    ISNULL(s.indirect_employees, 0) AS indirect_employees,
    ISNULL(s.total_salaries, 0) AS total_salaries,
    ISNULL(s.total_ss, 0) AS total_ss,
    ISNULL(s.total_labor_cost, 0) AS total_labor_cost,
    ISNULL(s.total_severance_provision, 0) AS total_severance_provision,
    ISNULL(s.total_cost_with_severance, 0) AS total_cost_with_severance,
    ISNULL(s.avg_salary, 0) AS avg_salary,
    ISNULL(s.avg_severance, 0) AS avg_severance,
    ISNULL(a.total_assets, 0) AS total_assets,
    ISNULL(a.total_depreciation, 0) AS total_depreciation,
    ISNULL(e.direct_expenses, 0) AS direct_expenses,
    ISNULL(e.indirect_expenses, 0) AS indirect_expenses,
    ISNULL(e.total_expenses, 0) AS total_expenses,
    ISNULL(s.total_cost_with_severance, 0) + ISNULL(a.total_depreciation, 0) + ISNULL(e.total_expenses, 0) AS grand_total_cost,
    ISNULL(i.total_invoices, 0) AS total_invoices,
    ISNULL(i.total_invoiced, 0) AS total_invoiced,
    ISNULL(i.total_collected, 0) AS total_collected,
    ISNULL(i.total_pending, 0) AS total_pending,
    ISNULL(i.total_invoiced, 0) - (ISNULL(s.total_cost_with_severance, 0) + ISNULL(a.total_depreciation, 0) + ISNULL(e.total_expenses, 0)) AS estimated_ebitda,
    ISNULL(h.calculated_hourly_rate, 0) AS hourly_rate
FROM staff_costs s
FULL OUTER JOIN asset_costs a ON s.company_id = a.company_id
FULL OUTER JOIN expense_costs e ON ISNULL(s.company_id, a.company_id) = e.company_id AND s.fiscal_year = e.fiscal_year
FULL OUTER JOIN invoicing i ON ISNULL(s.company_id, ISNULL(a.company_id, e.company_id)) = i.company_id AND ISNULL(s.fiscal_year, e.fiscal_year) = i.fiscal_year
LEFT JOIN hourly h ON ISNULL(s.company_id, ISNULL(a.company_id, ISNULL(e.company_id, i.company_id))) = h.company_id AND ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) = h.fiscal_year;
GO

-- =======================================================
-- VIEW: financial.v_die_profitability
-- =======================================================
CREATE VIEW financial.v_die_profitability AS
SELECT
    d.id AS die_id,
    d.die_number,
    d.status,
    d.company_id,
    d.current_strokes,
    ISNULL(dtc.internal_labor_cost_eur, 0) AS labor_cost_eur,
    ISNULL(dtc.internal_material_cost_eur, 0) AS material_cost_eur,
    ISNULL(dtc.internal_total_cost_eur, 0) AS internal_cost_eur,
    ISNULL(dtc.internal_hours, 0) AS total_hours,
    ISNULL(cb.total_cost, 0) AS commercial_total_cost_eur,
    ISNULL(cb.selling_price, 0) AS selling_price_eur,
    ISNULL(cb.selling_price, 0) - ISNULL(cb.total_cost, 0) AS margin_eur,
    CASE WHEN ISNULL(cb.selling_price, 0) > 0
         THEN ROUND((ISNULL(cb.selling_price, 0) - ISNULL(cb.total_cost, 0)) / cb.selling_price * 100, 1)
         ELSE 0 END AS margin_pct
FROM engineering.dies d
LEFT JOIN costing.v_die_total_cost dtc ON d.id = dtc.die_id
LEFT JOIN (
    SELECT quotation_id,
           SUM(total_cost_eur) AS total_cost,
           SUM(selling_price_eur) AS selling_price
    FROM commercial.die_cost_breakdown
    GROUP BY quotation_id
) cb ON d.project_id = cb.quotation_id
WHERE d.is_active = 1
GO

-- =======================================================
-- VIEW: nexus.v_box_health
-- =======================================================
CREATE VIEW nexus.v_box_health AS
SELECT
    b.id                AS box_id,
    b.box_code,
    b.box_name,
    b.scope_type,
    b.company_id,
    b.box_status,
    b.stats_events_24h,
    b.stats_last_event_at,
    pb.box_code         AS parent_box_code,
    cs.simulation_active,
    (SELECT COUNT(*) FROM nexus.box_data_channels ch WHERE ch.box_id = b.id AND ch.is_active = 1)
                        AS active_channels,
    (SELECT COUNT(*) FROM nexus.event_bus eb
     WHERE eb.source_box_id = b.id AND eb.status = 'pending')
                        AS pending_events
FROM nexus.boxes b
LEFT JOIN nexus.boxes pb                   ON pb.id = b.parent_box_id
LEFT JOIN dome_core.cupula_scopes cs       ON cs.id = b.cupula_scope_id
WHERE b.is_active = 1;
GO

-- =======================================================
-- VIEW: nexus.v_system_census
-- =======================================================
CREATE VIEW nexus.v_system_census AS
SELECT
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = 'BASE TABLE') AS total_tables,
    (SELECT COUNT(*) FROM sys.schemas WHERE schema_id > 4 AND schema_id < 16384) AS total_schemas,
    (SELECT COUNT(*) FROM sys.indexes WHERE type > 0 AND OBJECTPROPERTY(object_id, 'IsMSShipped') = 0) AS total_indexes,
    (SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped = 0) AS total_triggers,
    (SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped = 0) AS total_views,
    (SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped = 0) AS total_procedures,
    (SELECT COUNT(*) FROM sys.sequences) AS total_sequences,
    (SELECT COUNT(*) FROM sys.security_policies) AS total_rls_policies,
    (SELECT COUNT(*) FROM sys.masked_columns) AS total_masked_columns,
    (SELECT COUNT(*) FROM nexus.object_index) AS nexus_objects,
    (SELECT CAST(SUM(a.total_pages) * 8.0 / 1024.0 AS DECIMAL(10,2))
     FROM sys.partitions p JOIN sys.allocation_units a ON p.partition_id = a.container_id
     WHERE OBJECTPROPERTY(p.object_id, 'IsMSShipped') = 0) AS db_size_mb;
GO

-- =======================================================
-- VIEW: production.v_production_dashboard
-- =======================================================
CREATE VIEW production.v_production_dashboard AS
SELECT
    po.po_number, po.status,
    po.quantity_ordered, po.quantity_produced, po.quantity_scrap, po.quantity_good,
    po.oee_overall_pct, po.cost_per_piece_eur,
    po.planned_start, po.actual_start, po.actual_end,
    d.die_number, p.internal_code AS product_code,
    c.customer_name,
    wc.workcenter_name, wc.workcenter_code,
    sh.shift_name,
    CASE WHEN po.quantity_ordered > 0
        THEN ROUND(CAST(po.quantity_good AS DECIMAL) / po.quantity_ordered * 100, 1)
        ELSE NULL
    END AS completion_pct,
    comp.name AS empresa
FROM production.production_orders po
JOIN engineering.dies d ON d.id = po.die_id
JOIN box00_adn.companies comp ON comp.company_id = po.company_id
LEFT JOIN engineering.products p ON p.id = po.product_id
LEFT JOIN engineering.customers c ON c.id = po.customer_id
LEFT JOIN production.workcenters wc ON wc.id = po.workcenter_id
LEFT JOIN production.shifts sh ON sh.id = po.shift_id
WHERE po.is_active = 1;
GO

-- =======================================================
-- VIEW: ai.v_ai_learning_maturity
-- =======================================================
-- Madurez del modelo por dominio
CREATE   VIEW ai.v_ai_learning_maturity AS
SELECT
  mk.model_name,
  mk.domain,
  mk.maturity_level,
  mk.total_rationales_learned,
  mk.total_patterns_discovered,
  mk.total_proposals_made,
  mk.approval_rate_pct,
  mk.success_rate_pct,
  mk.can_propose_actions,
  mk.max_proposal_risk,
  -- Progreso hacia siguiente nivel
  CASE
    WHEN mk.total_rationales_learned < mk.min_rationales_to_propose
    THEN CAST(mk.total_rationales_learned AS DECIMAL) / mk.min_rationales_to_propose * 100
    ELSE 100.0
  END AS progress_to_propose_pct,
  -- SemÃ¡foro
  CASE mk.maturity_level
    WHEN 'novice'        THEN 'Solo observa'
    WHEN 'beginner'      THEN 'Aprende patrones'
    WHEN 'intermediate'  THEN 'Puede proponer bajo riesgo'
    WHEN 'advanced'      THEN 'Propone hasta riesgo medio'
    WHEN 'expert'        THEN 'Propone cualquier nivel'
  END AS capability_description,
  mk.last_training_at,
  mk.last_proposal_at
FROM ai.model_knowledge_state mk;
GO

-- =======================================================
-- VIEW: commercial.v_project_360
-- =======================================================
CREATE VIEW commercial.v_project_360 AS
SELECT
    p.id AS project_id,
    p.project_code,
    p.project_name,
    p.status AS project_status,
    p.priority,
    c.customer_name,
    q.quotation_number,
    q.piece_price_eur,
    q.die_price_eur,
    p.annual_volume_confirmed,
    p.sop_date,
    p.eop_date,
    p.risk_level,
    (SELECT COUNT(*) FROM commercial.project_milestones m WHERE m.project_id = p.id) AS total_milestones,
    (SELECT COUNT(*) FROM commercial.project_milestones m WHERE m.project_id = p.id AND m.status = 'completed') AS completed_milestones,
    (SELECT COUNT(*) FROM quality.customer_claims cc WHERE cc.project_id = p.id AND cc.status != 'closed') AS open_claims,
    (SELECT COUNT(*) FROM engineering.tryout_sessions ts WHERE ts.project_id = p.id) AS tryout_count,
    (SELECT TOP 1 ts.overall_result FROM engineering.tryout_sessions ts WHERE ts.project_id = p.id ORDER BY ts.tryout_number DESC) AS last_tryout_result,
    p.created_at
FROM commercial.projects p
LEFT JOIN engineering.customers c ON p.customer_id = c.id
LEFT JOIN commercial.quotations q ON p.quotation_id = q.id
WHERE p.is_active = 1;
GO

-- =======================================================
-- VIEW: commercial.v_quotation_pipeline
-- =======================================================
CREATE VIEW commercial.v_quotation_pipeline AS
SELECT
    q.quotation_number, q.revision, q.status,
    q.quotation_type, q.quotation_date, q.valid_until,
    q.estimated_cost_eur, q.selling_price_eur, q.margin_pct,
    q.dna_match_score,
    q.annual_volume, q.material_spec,
    c.customer_name, c.customer_code, c.country AS customer_country,
    p.internal_code AS product_code, p.name AS product_name,
    CONCAT(s.first_name, ' ', s.last_name) AS comercial,
    d.die_number AS dna_match_die,
    comp.name AS empresa,
    CASE
        WHEN q.status = 'expirada' OR q.valid_until < CAST(GETDATE() AS DATE) THEN 'expirada'
        WHEN q.status IN ('ganada','perdida','cancelada') THEN q.status
        ELSE q.status
    END AS estado_real,
    (SELECT COUNT(*) FROM commercial.quotation_lines ql WHERE ql.quotation_id = q.id AND ql.is_active = 1) AS num_lineas,
    (SELECT SUM(ql2.total_cost_eur) FROM commercial.quotation_lines ql2 WHERE ql2.quotation_id = q.id AND ql2.is_active = 1) AS coste_lineas
FROM commercial.quotations q
JOIN engineering.customers c ON c.id = q.customer_id
JOIN box00_adn.companies comp ON comp.company_id = q.company_id
LEFT JOIN engineering.products p ON p.id = q.product_id
LEFT JOIN box00_adn.staff s ON s.id = q.sales_rep_id
LEFT JOIN engineering.dies d ON d.id = q.dna_match_die_id
WHERE q.is_active = 1;
GO

-- =======================================================
-- SP: telemetry.sp_record_oee_shift
-- =======================================================
CREATE PROCEDURE telemetry.sp_record_oee_shift
    @machine_id             UNIQUEIDENTIFIER,
    @company_id             TINYINT,
    @shift_date             DATE,
    @shift_number           TINYINT,
    @total_strokes          BIGINT,
    @uptime_minutes         SMALLINT,
    @downtime_minutes       SMALLINT,
    @setup_minutes          SMALLINT          = 0,
    @shift_duration_minutes SMALLINT          = 480,
    @total_parts_produced   INT               = NULL,
    @good_parts             INT               = NULL,
    @scrap_parts            INT               = NULL,
    @data_input_type        VARCHAR(20)       = 'aggregator',
    @source_file_path       NVARCHAR(500)     = NULL,
    @source_file_hash       VARCHAR(64)       = NULL,
    @recorded_by            NVARCHAR(100)     = 'aggregator-service'
AS
BEGIN
    SET NOCOUNT ON;

    -- â"?â"? 1. ConfiguraciÃ³n de la prensa â"?â"?
    DECLARE @nominal_spm    SMALLINT       = 70,
            @machine_rate   DECIMAL(18,4)  = 0,
            @shift_start_t  TIME;

    SELECT @nominal_spm  = pc.nominal_strokes_per_minute,
           @machine_rate = ISNULL(m.machine_rate_eur_hour, 0),
           @shift_start_t = CASE @shift_number
                WHEN 1 THEN pc.shift_1_start
                WHEN 2 THEN pc.shift_2_start
                WHEN 3 THEN pc.shift_3_start
           END
    FROM   telemetry.press_configurations pc
    JOIN   master.machines m ON m.id = pc.machine_id
    WHERE  pc.machine_id = @machine_id AND pc.is_active = 1;

    IF @shift_start_t IS NULL
        SET @shift_start_t = CASE @shift_number WHEN 1 THEN '06:00' WHEN 2 THEN '14:00' ELSE '22:00' END;

    DECLARE @shift_start DATETIME2 = DATEADD(MINUTE,
        DATEDIFF(MINUTE, CAST('00:00' AS TIME), @shift_start_t),
        CAST(@shift_date AS DATETIME2));

    -- â"?â"? 2. CÃ¡lculo OEE â"?â"?
    DECLARE @effective_time SMALLINT = @shift_duration_minutes - @setup_minutes;
    DECLARE @target_strokes BIGINT   = CAST(@nominal_spm AS BIGINT) * @uptime_minutes;

    DECLARE @avail DECIMAL(5,2) = NULL,
            @perf  DECIMAL(5,2) = NULL,
            @qual  DECIMAL(5,2) = NULL,
            @oee   DECIMAL(5,2) = NULL;

    IF @effective_time > 0
        SET @avail = CAST(@uptime_minutes AS DECIMAL(10,4)) / @effective_time * 100;

    IF @target_strokes > 0
        SET @perf = CAST(@total_strokes AS DECIMAL(18,4)) / @target_strokes * 100;
    IF @perf > 200 SET @perf = 200;  -- cap at 200%

    IF @total_parts_produced IS NOT NULL AND @total_parts_produced > 0 AND @good_parts IS NOT NULL
        SET @qual = CAST(@good_parts AS DECIMAL(10,4)) / @total_parts_produced * 100;

    IF @avail IS NOT NULL AND @perf IS NOT NULL AND @qual IS NOT NULL
        SET @oee = (@avail / 100.0) * (@perf / 100.0) * (@qual / 100.0) * 100;

    DECLARE @machine_cost DECIMAL(18,4) = NULL;
    IF @machine_rate > 0
        SET @machine_cost = CAST(@uptime_minutes AS DECIMAL(18,4)) / 60.0 * @machine_rate;

    -- â"?â"? 3. Troquel y OF activa â"?â"?
    DECLARE @die_id UNIQUEIDENTIFIER = NULL,
            @mo_id  UNIQUEIDENTIFIER = NULL;

    SELECT TOP 1 @die_id = mo.die_id, @mo_id = mo.id
    FROM   maintenance.manufacturing_orders mo
    WHERE  mo.press_line_id = @machine_id
      AND  mo.status IN ('active','in_progress')
      AND  mo.is_active = 1
    ORDER BY mo.created_at DESC;

    -- â"?â"? 4. Golpes ya sincronizados (idempotencia â?" Experto #11) â"?â"?
    DECLARE @already_synced BIGINT = 0;
    SELECT @already_synced = ISNULL(die_strokes_synced, 0)
    FROM   telemetry.oee_shifts
    WHERE  machine_id = @machine_id AND shift_date = @shift_date AND shift_number = @shift_number;

    -- â"?â"? 5. UPSERT oee_shifts â"?â"?
    IF EXISTS (SELECT 1 FROM telemetry.oee_shifts WHERE machine_id = @machine_id AND shift_date = @shift_date AND shift_number = @shift_number)
    BEGIN
        UPDATE telemetry.oee_shifts SET
            total_strokes           = @total_strokes,
            target_strokes          = @target_strokes,
            shift_duration_minutes  = @shift_duration_minutes,
            uptime_minutes          = @uptime_minutes,
            downtime_minutes        = @downtime_minutes,
            setup_minutes           = @setup_minutes,
            availability_pct        = @avail,
            performance_pct         = @perf,
            quality_pct             = @qual,
            oee_pct                 = @oee,
            total_parts_produced    = @total_parts_produced,
            good_parts              = @good_parts,
            scrap_parts             = @scrap_parts,
            machine_cost_eur        = @machine_cost,
            die_id                  = ISNULL(@die_id, die_id),
            manufacturing_order_id  = ISNULL(@mo_id, manufacturing_order_id),
            die_strokes_synced      = @total_strokes,
            source_file_path        = ISNULL(@source_file_path, source_file_path),
            source_file_hash        = ISNULL(@source_file_hash, source_file_hash),
            recorded_at             = GETDATE()
        WHERE machine_id = @machine_id AND shift_date = @shift_date AND shift_number = @shift_number;
    END
    ELSE
    BEGIN
        INSERT INTO telemetry.oee_shifts (
            machine_id, company_id, die_id, manufacturing_order_id,
            shift_date, shift_number, shift_start,
            total_strokes, target_strokes,
            shift_duration_minutes, uptime_minutes, downtime_minutes, setup_minutes,
            availability_pct, performance_pct, quality_pct, oee_pct,
            total_parts_produced, good_parts, scrap_parts,
            machine_cost_eur, die_strokes_synced,
            data_input_type, source_file_path, source_file_hash, recorded_by
        ) VALUES (
            @machine_id, @company_id, @die_id, @mo_id,
            @shift_date, @shift_number, @shift_start,
            @total_strokes, @target_strokes,
            @shift_duration_minutes, @uptime_minutes, @downtime_minutes, @setup_minutes,
            @avail, @perf, @qual, @oee,
            @total_parts_produced, @good_parts, @scrap_parts,
            @machine_cost, @total_strokes,
            @data_input_type, @source_file_path, @source_file_hash, @recorded_by
        );
    END

    -- â"?â"? 6. ACTUALIZAR GOLPES TROQUEL (Experto #11: CRÃ?TICO) â"?â"?
    DECLARE @delta_strokes BIGINT = @total_strokes - @already_synced;

    IF @die_id IS NOT NULL AND @delta_strokes > 0
    BEGIN
        UPDATE engineering.dies SET
            current_strokes         = current_strokes + @delta_strokes,
            strokes_since_sharpen   = strokes_since_sharpen + @delta_strokes,
            total_strokes_lifetime  = total_strokes_lifetime + @delta_strokes,
            modified_at             = GETDATE()
        WHERE id = @die_id;

        -- Verificar lÃ­mite afilado
        DECLARE @strokes_since BIGINT, @sharpen_limit BIGINT;
        SELECT @strokes_since = strokes_since_sharpen, @sharpen_limit = sharpen_limit_strokes
        FROM   engineering.dies WHERE id = @die_id;

        IF @sharpen_limit IS NOT NULL AND @strokes_since >= @sharpen_limit
        BEGIN
            DECLARE @die_payload NVARCHAR(MAX) = (
                SELECT @die_id AS die_id, @strokes_since AS strokes_since,
                       @sharpen_limit AS sharpen_limit, @machine_id AS machine_id
                FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
            );
            INSERT INTO nexus.event_bus (
                id, event_type, event_category,
                source_scope_type, source_scope_id,
                source_entity_type, source_entity_id,
                payload_json, status, emitted_at,
                data_source_type, data_source_priority, routed_via_cupula
            )
            SELECT TOP 1 NEWID(), 'die.sharpen_needed', 'operational',
                cs.scope_type, cs.scope_id,
                'die', @die_id,
                @die_payload, 'pending', GETDATE(),
                'telemetry', 3, 1
            FROM dome_core.cupula_scopes cs
            WHERE cs.scope_type = 'department' AND cs.company_id = @company_id
              AND cs.scope_name LIKE N'%Producci%' AND cs.is_active = 1;
        END
    END

    -- â"?â"? 7. ALERTAS OEE (Experto #3, #27) â"?â"?
    IF @oee IS NOT NULL
    BEGIN
        DECLARE @oee_warn DECIMAL(5,2) = 60, @oee_crit DECIMAL(5,2) = 40, @oee_emerg DECIMAL(5,2) = 20;

        SELECT @oee_warn = oee_warning_pct, @oee_crit = oee_critical_pct, @oee_emerg = oee_emergency_pct
        FROM   telemetry.press_configurations WHERE machine_id = @machine_id AND is_active = 1;

        DECLARE @severity VARCHAR(20) = NULL;
        IF      @oee < @oee_emerg SET @severity = 'emergency';
        ELSE IF @oee < @oee_crit  SET @severity = 'critical';
        ELSE IF @oee < @oee_warn  SET @severity = 'warning';

        IF @severity IS NOT NULL
        BEGIN
            DECLARE @oee_payload NVARCHAR(MAX) = (
                SELECT @machine_id AS machine_id, @oee AS oee_pct, @severity AS severity,
                       @shift_date AS shift_date, @shift_number AS shift_number
                FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
            );
            INSERT INTO nexus.event_bus (
                id, event_type, event_category,
                source_scope_type, source_scope_id,
                source_entity_type, source_entity_id,
                payload_json, status, emitted_at,
                data_source_type, data_source_priority, routed_via_cupula
            )
            SELECT TOP 1 NEWID(), 'telemetry.oee_alert', 'operational',
                cs.scope_type, cs.scope_id,
                'machine', @machine_id,
                @oee_payload, 'pending', GETDATE(),
                'telemetry', 3, 1
            FROM dome_core.cupula_scopes cs
            WHERE cs.scope_type = 'department' AND cs.company_id = @company_id
              AND cs.scope_name LIKE N'%Producci%' AND cs.is_active = 1;
        END
    END

    PRINT '[OK] OEE registrado: ' + CAST(@oee AS VARCHAR(10)) + '% | Strokes delta: ' + CAST(@delta_strokes AS VARCHAR(20));
END
GO

-- =======================================================
-- SP: telemetry.sp_generate_daily_summary
-- =======================================================
CREATE PROCEDURE telemetry.sp_generate_daily_summary
    @summary_date DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @summary_date IS NULL SET @summary_date = DATEADD(DAY, -1, CAST(GETDATE() AS DATE));

    -- UPSERT: merge de turnos a resumen diario por mÃ¡quina
    MERGE telemetry.daily_summaries AS tgt
    USING (
        SELECT
            machine_id, company_id,
            SUM(total_strokes)           AS total_strokes,
            SUM(uptime_minutes)          AS total_uptime,
            SUM(downtime_minutes)        AS total_downtime,
            SUM(setup_minutes)           AS total_setup,
            COUNT(*)                     AS shifts_worked,
            SUM(total_parts_produced)    AS total_parts,
            SUM(good_parts)              AS total_good,
            SUM(scrap_parts)             AS total_scrap,
            SUM(machine_cost_eur)        AS total_cost,
            -- Media ponderada OEE por uptime
            CASE WHEN SUM(uptime_minutes) > 0 THEN
                SUM(ISNULL(oee_pct,0) * uptime_minutes) / NULLIF(SUM(CASE WHEN oee_pct IS NOT NULL THEN uptime_minutes ELSE 0 END), 0)
            END AS oee_avg,
            CASE WHEN SUM(uptime_minutes) > 0 THEN
                SUM(ISNULL(availability_pct,0) * uptime_minutes) / NULLIF(SUM(CASE WHEN availability_pct IS NOT NULL THEN uptime_minutes ELSE 0 END), 0)
            END AS avail_avg,
            CASE WHEN SUM(uptime_minutes) > 0 THEN
                SUM(ISNULL(performance_pct,0) * uptime_minutes) / NULLIF(SUM(CASE WHEN performance_pct IS NOT NULL THEN uptime_minutes ELSE 0 END), 0)
            END AS perf_avg,
            CASE WHEN SUM(uptime_minutes) > 0 THEN
                SUM(ISNULL(quality_pct,0) * uptime_minutes) / NULLIF(SUM(CASE WHEN quality_pct IS NOT NULL THEN uptime_minutes ELSE 0 END), 0)
            END AS qual_avg,
            -- Dies JSON
            (SELECT die_id, SUM(total_strokes) AS strokes
             FROM telemetry.oee_shifts sub
             WHERE sub.machine_id = os.machine_id AND sub.shift_date = @summary_date
               AND sub.die_id IS NOT NULL AND sub.is_active = 1
             GROUP BY die_id
             FOR JSON PATH) AS dies_json
        FROM telemetry.oee_shifts os
        WHERE os.shift_date = @summary_date AND os.is_active = 1
        GROUP BY machine_id, company_id
    ) AS src ON tgt.machine_id = src.machine_id AND tgt.summary_date = @summary_date
    WHEN MATCHED THEN UPDATE SET
        total_strokes          = src.total_strokes,
        total_uptime_minutes   = src.total_uptime,
        total_downtime_minutes = src.total_downtime,
        total_setup_minutes    = src.total_setup,
        shifts_worked          = src.shifts_worked,
        total_parts_produced   = src.total_parts,
        total_good_parts       = src.total_good,
        total_scrap_parts      = src.total_scrap,
        total_machine_cost_eur = src.total_cost,
        oee_daily_pct          = src.oee_avg,
        availability_daily_pct = src.avail_avg,
        performance_daily_pct  = src.perf_avg,
        quality_daily_pct      = src.qual_avg,
        dies_used_json         = src.dies_json,
        generated_at           = GETDATE()
    WHEN NOT MATCHED THEN INSERT (
        machine_id, company_id, summary_date,
        total_strokes, total_uptime_minutes, total_downtime_minutes, total_setup_minutes,
        shifts_worked, total_parts_produced, total_good_parts, total_scrap_parts,
        total_machine_cost_eur, oee_daily_pct, availability_daily_pct, performance_daily_pct,
        quality_daily_pct, dies_used_json
    ) VALUES (
        src.machine_id, src.company_id, @summary_date,
        src.total_strokes, src.total_uptime, src.total_downtime, src.total_setup,
        src.shifts_worked, src.total_parts, src.total_good, src.total_scrap,
        src.total_cost, src.oee_avg, src.avail_avg, src.perf_avg,
        src.qual_avg, src.dies_json
    );

    DECLARE @count INT = @@ROWCOUNT;
    PRINT '[OK] Daily summaries generados: ' + CAST(@count AS VARCHAR(10)) + ' mÃ¡quinas para ' + CAST(@summary_date AS VARCHAR(10));
END
GO

-- =======================================================
-- SP: telemetry.sp_deduplicate_readings
-- =======================================================
CREATE   PROCEDURE telemetry.sp_deduplicate_readings
        @machine_id UNIQUEIDENTIFIER = NULL,
        @older_than_days INT = 7,
        @dry_run BIT = 1
    AS
    BEGIN
        SET NOCOUNT ON;

        ;WITH numbered AS (
            SELECT id, machine_id, active_power_kw, cycle_duration_ms, recorded_at,
                   LAG(active_power_kw) OVER (PARTITION BY machine_id ORDER BY recorded_at) AS prev_power,
                   LAG(cycle_duration_ms) OVER (PARTITION BY machine_id ORDER BY recorded_at) AS prev_duration
            FROM telemetry.energy_per_cycle
            WHERE (@machine_id IS NULL OR machine_id = @machine_id)
              AND recorded_at < DATEADD(DAY, -@older_than_days, SYSDATETIME())
        ),
        duplicates AS (
            SELECT id
            FROM numbered
            WHERE active_power_kw = prev_power
              AND cycle_duration_ms = prev_duration
        )
        SELECT @dry_run AS dry_run, COUNT(*) AS duplicate_count FROM duplicates;

        IF @dry_run = 0
        BEGIN
            ;WITH numbered AS (
                SELECT id, machine_id, active_power_kw, cycle_duration_ms, recorded_at,
                       LAG(active_power_kw) OVER (PARTITION BY machine_id ORDER BY recorded_at) AS prev_power,
                       LAG(cycle_duration_ms) OVER (PARTITION BY machine_id ORDER BY recorded_at) AS prev_duration
                FROM telemetry.energy_per_cycle
                WHERE (@machine_id IS NULL OR machine_id = @machine_id)
                  AND recorded_at < DATEADD(DAY, -@older_than_days, SYSDATETIME())
            )
            DELETE FROM telemetry.energy_per_cycle
            WHERE id IN (
                SELECT id FROM numbered
                WHERE active_power_kw = prev_power
                  AND cycle_duration_ms = prev_duration
            );

            SELECT 'DELETED' AS mode, @@ROWCOUNT AS rows_removed;
        END
    END
GO

-- =======================================================
-- SP: nexus.sp_emit_event_safe
-- =======================================================
CREATE PROCEDURE nexus.sp_emit_event_safe
    @event_type             VARCHAR(100),
    @event_category         VARCHAR(30),
    @source_scope_type      VARCHAR(20),
    @source_scope_id        UNIQUEIDENTIFIER,
    @source_entity_type     VARCHAR(50)       = NULL,
    @source_entity_id       UNIQUEIDENTIFIER  = NULL,
    @payload_json           NVARCHAR(MAX)     = NULL,
    @data_source_type       VARCHAR(20)       = 'database',
    @emitted_by             UNIQUEIDENTIFIER  = NULL,
    @correlation_id         UNIQUEIDENTIFIER  = NULL,
    @aggregator_token       VARCHAR(128)      = NULL,
    @event_id               UNIQUEIDENTIFIER  OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    -- â"?â"? 1. Validar token si fuente es telemetrÃ­a o IA (Experto #25) â"?â"?
    IF @data_source_type IN ('telemetry', 'ia_local')
    BEGIN
        IF @aggregator_token IS NULL OR NOT EXISTS (
            SELECT 1 FROM telemetry.aggregator_tokens
            WHERE token_hash = HASHBYTES('SHA2_256', CAST(@aggregator_token AS VARCHAR(128)))
              AND is_active = 1 AND expires_at > GETDATE()
        )
        BEGIN
            RAISERROR('NEXUS_AUTH: Token invÃ¡lido o expirado para fuente [%s]', 16, 1, @data_source_type);
            RETURN;
        END

        UPDATE telemetry.aggregator_tokens SET last_used_at = GETDATE()
        WHERE  token_hash = HASHBYTES('SHA2_256', CAST(@aggregator_token AS VARCHAR(128)));
    END

    -- â"?â"? 2. Localizar Nexus Box de origen (Experto #26) â"?â"?
    DECLARE @source_box_id UNIQUEIDENTIFIER;
    SELECT @source_box_id = id
    FROM   nexus.boxes
    WHERE  scope_type = @source_scope_type AND scope_id = @source_scope_id
      AND  is_active = 1 AND box_status = 'active';

    -- â"?â"? 3. Prioridad por fuente de datos â"?â"?
    DECLARE @priority TINYINT = CASE @data_source_type
        WHEN 'database'  THEN 1
        WHEN 'ia_local'  THEN 2
        WHEN 'telemetry' THEN 3
        WHEN 'manual'    THEN 4
        WHEN 'external'  THEN 5
        ELSE 9
    END;

    -- â"?â"? 4. PRINCIPIO CÃsPULA: siempre al scope departamental PRIMERO â"?â"?
    SET @event_id = NEWID();
    INSERT INTO nexus.event_bus (
        id, event_type, event_category,
        source_scope_type, source_scope_id,
        source_entity_type, source_entity_id,
        target_scope_type, target_scope_id,
        payload_json, correlation_id,
        data_source_type, data_source_priority,
        source_box_id, routed_via_cupula,
        status, emitted_at, emitted_by
    ) VALUES (
        @event_id, @event_type, @event_category,
        @source_scope_type, @source_scope_id,
        @source_entity_type, @source_entity_id,
        @source_scope_type, @source_scope_id,   -- TARGET = SOURCE (departamental)
        @payload_json, @correlation_id,
        @data_source_type, @priority,
        @source_box_id, 1,
        'pending', GETDATE(), @emitted_by
    );

    -- â"?â"? 5. Evaluar reglas de escalaciÃ³n (Experto #27) â"?â"?
    --    Solo auto-escalaciÃ³n (requires_approval = 0)
    --    Escala al scope padre de la caja origen
    DECLARE @parent_scope_type VARCHAR(20), @parent_scope_id UNIQUEIDENTIFIER;

    SELECT @parent_scope_type = pb.scope_type, @parent_scope_id = pb.scope_id
    FROM   nexus.boxes b
    JOIN   nexus.boxes pb ON pb.id = b.parent_box_id
    WHERE  b.id = @source_box_id;

    IF @parent_scope_type IS NOT NULL
    BEGIN
        INSERT INTO nexus.event_bus (
            id, event_type, event_category,
            source_scope_type, source_scope_id,
            source_entity_type, source_entity_id,
            target_scope_type, target_scope_id,
            payload_json, correlation_id, causation_id,
            data_source_type, data_source_priority,
            routed_via_cupula,
            status, emitted_at, emitted_by
        )
        SELECT
            NEWID(), @event_type + '.escalated', @event_category,
            @source_scope_type, @source_scope_id,
            @source_entity_type, @source_entity_id,
            @parent_scope_type, @parent_scope_id,
            @payload_json, @correlation_id, @event_id,
            @data_source_type, @priority, 1,
            'pending', GETDATE(), @emitted_by
        FROM nexus.escalation_rules er
        WHERE er.is_active = 1
          AND er.from_scope_type = @source_scope_type
          AND @event_type LIKE REPLACE(er.event_type_pattern, '*', '%')
          AND (er.event_category IS NULL OR er.event_category = @event_category)
          AND er.requires_approval = 0
          AND (
              -- Sin condiciÃ³n: siempre escala
              er.condition_field IS NULL
              -- Con condiciÃ³n: evalÃºa payload
              OR (er.condition_operator = '<'  AND TRY_CAST(JSON_VALUE(@payload_json, '$.' + er.condition_field) AS DECIMAL(18,4)) <  TRY_CAST(er.condition_value AS DECIMAL(18,4)))
              OR (er.condition_operator = '>'  AND TRY_CAST(JSON_VALUE(@payload_json, '$.' + er.condition_field) AS DECIMAL(18,4)) >  TRY_CAST(er.condition_value AS DECIMAL(18,4)))
              OR (er.condition_operator = '<=' AND TRY_CAST(JSON_VALUE(@payload_json, '$.' + er.condition_field) AS DECIMAL(18,4)) <= TRY_CAST(er.condition_value AS DECIMAL(18,4)))
              OR (er.condition_operator = '>=' AND TRY_CAST(JSON_VALUE(@payload_json, '$.' + er.condition_field) AS DECIMAL(18,4)) >= TRY_CAST(er.condition_value AS DECIMAL(18,4)))
              OR (er.condition_operator = '='  AND JSON_VALUE(@payload_json, '$.' + er.condition_field) = er.condition_value)
              OR (er.condition_operator = '!=' AND JSON_VALUE(@payload_json, '$.' + er.condition_field) != er.condition_value)
          );
    END

    -- â"?â"? 6. Actualizar estadÃ­sticas de la caja â"?â"?
    IF @source_box_id IS NOT NULL
    BEGIN
        UPDATE nexus.boxes SET
            stats_events_24h    = stats_events_24h + 1,
            stats_last_event_at = GETDATE(),
            modified_at         = GETDATE()
        WHERE id = @source_box_id;
    END
END
GO

-- =======================================================
-- SP: nexus.sp_dispatch_event
-- =======================================================
CREATE PROCEDURE nexus.sp_dispatch_event
    @event_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MAX_RETRIES       INT = 3;
    DECLARE @event_type        VARCHAR(100);
    DECLARE @event_category    VARCHAR(50);
    DECLARE @source_scope_type VARCHAR(30);
    DECLARE @source_scope_id   UNIQUEIDENTIFIER;
    DECLARE @target_scope_type VARCHAR(30);
    DECLARE @target_scope_id   UNIQUEIDENTIFIER;
    DECLARE @payload_json      NVARCHAR(MAX);
    DECLARE @emitted_by        UNIQUEIDENTIFIER;
    DECLARE @current_retry     INT;
    DECLARE @rows_locked       INT;
    DECLARE @error_msg         NVARCHAR(1000);
    UPDATE nexus.event_bus
    SET    status = 'processing'
    WHERE  id          = @event_id
      AND  status      IN ('pending', 'failed')
      AND  retry_count <  @MAX_RETRIES;
    SET @rows_locked = @@ROWCOUNT;
    IF @rows_locked = 0 RETURN;
    SELECT
        @event_type        = event_type,
        @event_category    = event_category,
        @source_scope_type = source_scope_type,
        @source_scope_id   = source_scope_id,
        @target_scope_type = target_scope_type,
        @target_scope_id   = target_scope_id,
        @payload_json      = payload_json,
        @emitted_by        = emitted_by,
        @current_retry     = retry_count
    FROM nexus.event_bus
    WHERE id = @event_id;
    BEGIN TRY
        IF @event_category = 'inbox' AND @target_scope_id IS NOT NULL
        BEGIN
            INSERT INTO nexus.inbox
                (scope_type, scope_id, recipient_type, recipient_id,
                 item_type, title, body, priority,
                 entity_type, entity_id)
            VALUES
                (
                    ISNULL(@target_scope_type, 'staff'),
                    @target_scope_id,
                    CASE WHEN @target_scope_type IN ('department','company','group')
                         THEN @target_scope_type ELSE 'staff' END,
                    @target_scope_id,
                    'event_notification',
                    LEFT(REPLACE(REPLACE(@event_type, '.', N' > '), '_', N' '), 200),
                    LEFT(ISNULL(@payload_json, N'{}'), 500),
                    CASE WHEN @event_category = 'system' THEN 2 ELSE 3 END,
                    'event_bus',
                    @event_id
                );
        END;
        UPDATE nexus.event_bus
        SET    status       = 'delivered',
               processed_at = SYSDATETIME()
        WHERE  id = @event_id;
    END TRY
    BEGIN CATCH
        SET @error_msg = LEFT(
            N'[' + ISNULL(ERROR_PROCEDURE(), N'sp_dispatch_event')
            + N':L' + CAST(ERROR_LINE() AS NVARCHAR)
            + N'] ' + ERROR_MESSAGE(), 1000);
        UPDATE nexus.event_bus
        SET    status        = 'failed',
               retry_count   = @current_retry + 1,
               error_message = @error_msg
        WHERE  id = @event_id;
    END CATCH;
END;
GO

-- =======================================================
-- SP: nexus.sp_process_pending_events
-- =======================================================
CREATE PROCEDURE nexus.sp_process_pending_events
    @batch_size      INT = 50,
    @processed_count INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @processed_count = 0;
    DECLARE @batch TABLE (id UNIQUEIDENTIFIER, priority_order INT);
    INSERT INTO @batch (id, priority_order)
    SELECT TOP (@batch_size)
        id,
        CASE WHEN status = 'pending' THEN 0 ELSE 1 END AS priority_order
    FROM nexus.event_bus WITH (UPDLOCK, READPAST)
    WHERE status      IN ('pending', 'failed')
      AND retry_count <  3
    ORDER BY
        CASE WHEN status = 'pending' THEN 0 ELSE 1 END,
        emitted_at ASC;
    DECLARE @event_id UNIQUEIDENTIFIER;
    DECLARE batch_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT id FROM @batch ORDER BY priority_order, id;
    OPEN batch_cur;
    FETCH NEXT FROM batch_cur INTO @event_id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC nexus.sp_dispatch_event @event_id = @event_id;
        SET @processed_count = @processed_count + 1;
        FETCH NEXT FROM batch_cur INTO @event_id;
    END;
    CLOSE batch_cur;
    DEALLOCATE batch_cur;
END;
GO

-- =======================================================
-- SP: nexus.sp_deep_health_check
-- =======================================================
CREATE PROCEDURE nexus.sp_deep_health_check
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @checks TABLE (
        check_name  VARCHAR(100),
        category    VARCHAR(50),
        status      VARCHAR(10),
        details     NVARCHAR(500)
    );

    -- 1. ConexiÃ³n BD
    INSERT INTO @checks VALUES ('db_connection', 'core', 'OK', 'Conectado a PaverBD');

    -- 2. Tablas crÃ­ticas
    DECLARE @table_count INT;
    SELECT @table_count = COUNT(*) FROM sys.tables WHERE temporal_type != 1;
    INSERT INTO @checks VALUES ('tables_count', 'core',
        CASE WHEN @table_count >= 200 THEN 'OK' ELSE 'WARNING' END,
        CAST(@table_count AS VARCHAR) + ' tablas activas');

    -- 3. Service Broker
    DECLARE @broker BIT;
    SELECT @broker = is_broker_enabled FROM sys.databases WHERE name = DB_NAME();
    INSERT INTO @checks VALUES ('service_broker', 'events',
        CASE WHEN @broker = 1 THEN 'OK' ELSE 'WARNING' END,
        CASE WHEN @broker = 1 THEN 'Habilitado' ELSE 'Deshabilitado â?" usando polling' END);

    -- 4. Query Store
    DECLARE @qs VARCHAR(20);
    SELECT @qs = actual_state_desc FROM sys.database_query_store_options;
    INSERT INTO @checks VALUES ('query_store', 'performance',
        CASE WHEN @qs = 'READ_WRITE' THEN 'OK' ELSE 'WARNING' END,
        'Estado: ' + ISNULL(@qs, 'NO CONFIGURADO'));

    -- 5. Temporal Tables
    DECLARE @temporal INT;
    SELECT @temporal = COUNT(*) FROM sys.tables WHERE temporal_type = 2;
    INSERT INTO @checks VALUES ('temporal_tables', 'integrity',
        CASE WHEN @temporal >= 10 THEN 'OK' ELSE 'WARNING' END,
        CAST(@temporal AS VARCHAR) + ' tablas con versionado temporal');

    -- 6. Filegroups
    DECLARE @fg INT;
    SELECT @fg = COUNT(*) FROM sys.filegroups WHERE type = 'FG';
    INSERT INTO @checks VALUES ('filegroups', 'isolation',
        CASE WHEN @fg >= 4 THEN 'OK' ELSE 'WARNING' END,
        CAST(@fg AS VARCHAR) + ' filegroups configurados');

    -- 7. FK sin Ã­ndice (debe ser 0 tras M37)
    DECLARE @unindexed_fk INT;
    SELECT @unindexed_fk = COUNT(*)
    FROM sys.foreign_key_columns fkc
    JOIN sys.tables tp ON fkc.parent_object_id = tp.object_id
    JOIN sys.columns cp ON fkc.parent_object_id = cp.object_id AND fkc.parent_column_id = cp.column_id
    WHERE NOT EXISTS (
        SELECT 1 FROM sys.index_columns ic
        JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        WHERE ic.object_id = fkc.parent_object_id AND ic.column_id = fkc.parent_column_id
        AND i.type IN (1,2) AND ic.key_ordinal = 1
    );
    INSERT INTO @checks VALUES ('fk_indexes', 'performance',
        CASE WHEN @unindexed_fk = 0 THEN 'OK'
             WHEN @unindexed_fk < 10 THEN 'WARNING'
             ELSE 'CRITICAL' END,
        CAST(@unindexed_fk AS VARCHAR) + ' FK sin Ã­ndice de soporte');

    -- 8. Ãsltimo archivado
    DECLARE @last_archive DATETIME2;
    SELECT TOP 1 @last_archive = created_at
    FROM maintenance.audit_ledger
    WHERE table_name LIKE '%archive%'
    ORDER BY performed_at DESC;
    INSERT INTO @checks VALUES ('last_archive', 'maintenance',
        CASE WHEN @last_archive IS NULL THEN 'INFO'
             WHEN DATEDIFF(HOUR, @last_archive, GETDATE()) < 48 THEN 'OK'
             ELSE 'WARNING' END,
        CASE WHEN @last_archive IS NULL THEN 'Sin archivado registrado'
             ELSE 'Ãsltimo: ' + CONVERT(VARCHAR(20), @last_archive, 120) END);

    -- 9. BD size
    DECLARE @db_size_mb DECIMAL(10,2);
    SELECT @db_size_mb = SUM(size * 8.0 / 1024) FROM sys.database_files;
    INSERT INTO @checks VALUES ('database_size', 'storage', 'OK',
        CAST(@db_size_mb AS VARCHAR) + ' MB total');

    -- 10. PolÃ­ticas RGPD activas
    DECLARE @gdpr_policies INT = 0;
    IF OBJECT_ID('compliance.data_retention_policies') IS NOT NULL
        SELECT @gdpr_policies = COUNT(*) FROM compliance.data_retention_policies WHERE is_active = 1;
    INSERT INTO @checks VALUES ('gdpr_policies', 'compliance',
        CASE WHEN @gdpr_policies >= 10 THEN 'OK' ELSE 'WARNING' END,
        CAST(@gdpr_policies AS VARCHAR) + ' polÃ­ticas de retenciÃ³n activas');

    -- 11. AI schema
    DECLARE @ai_catalog INT = 0;
    IF OBJECT_ID('ai.schema_catalog') IS NOT NULL
        SELECT @ai_catalog = COUNT(*) FROM ai.schema_catalog WHERE is_active = 1;
    INSERT INTO @checks VALUES ('ai_schema', 'ai',
        CASE WHEN @ai_catalog >= 20 THEN 'OK' ELSE 'WARNING' END,
        CAST(@ai_catalog AS VARCHAR) + ' entradas en catÃ¡logo IA');

    -- Resultado global
    DECLARE @overall VARCHAR(10) = 'healthy';
    IF EXISTS (SELECT 1 FROM @checks WHERE status = 'CRITICAL')
        SET @overall = 'unhealthy';
    ELSE IF EXISTS (SELECT 1 FROM @checks WHERE status = 'WARNING')
        SET @overall = 'degraded';

    SELECT @overall AS overall_status;
    SELECT * FROM @checks ORDER BY
        CASE status WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'INFO' THEN 3 ELSE 4 END;
END
GO

-- =======================================================
-- SP: nexus.sp_purge_stale_assets
-- =======================================================
CREATE   PROCEDURE nexus.sp_purge_stale_assets
        @dry_run BIT = 1,
        @stale_days INT = 90
    AS
    BEGIN
        SET NOCOUNT ON;

        -- 1. Marcar como stale los assets sin acceso reciente
        UPDATE nexus.digital_asset_lifecycle
        SET status = 'stale'
        WHERE status = 'active'
          AND is_purgeable = 1
          AND last_accessed_at < DATEADD(DAY, -@stale_days, SYSDATETIME());

        DECLARE @stale_count INT = @@ROWCOUNT;

        IF @dry_run = 1
        BEGIN
            SELECT 'DRY RUN' AS mode, @stale_count AS assets_marked_stale;
            SELECT id, asset_type, asset_name, schema_name, size_bytes, last_accessed_at
            FROM nexus.digital_asset_lifecycle
            WHERE status = 'stale' AND is_purgeable = 1
            ORDER BY size_bytes DESC;
            RETURN;
        END

        -- 2. Purgar los stale
        UPDATE nexus.digital_asset_lifecycle
        SET status = 'purged', purged_at = SYSDATETIME()
        WHERE status = 'stale' AND is_purgeable = 1;

        SELECT 'PURGED' AS mode, @@ROWCOUNT AS assets_purged;
    END
GO

-- =======================================================
-- SP: nexus.sp_object_index_upsert
-- =======================================================
-- â"?â"? 1. Fix SP con TODOS los campos NOT NULL â"?â"?
CREATE   PROCEDURE nexus.sp_object_index_upsert
    @object_uuid   UNIQUEIDENTIFIER,
    @object_type   VARCHAR(30),
    @home_schema   VARCHAR(50),
    @home_table    VARCHAR(128),
    @company_id    TINYINT       = 20,
    @friendly_name NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @box_id UNIQUEIDENTIFIER;
    DECLARE @actual_name NVARCHAR(200) = ISNULL(@friendly_name, @home_schema + N'.' + @home_table);
    DECLARE @scope_id UNIQUEIDENTIFIER = '1860BF0D-541E-F111-BD92-3CE9F7C1ABEB'; -- Grupo Paver

    DECLARE @dept_pattern NVARCHAR(50) = CASE @home_schema
        WHEN 'production'      THEN N'Producci%n'
        WHEN 'master'          THEN N'Producci%n'
        WHEN 'telemetry'       THEN N'Producci%n'
        WHEN 'engineering'     THEN N'Ingenieria'
        WHEN 'products'        THEN N'Ingenieria'
        WHEN 'maintenance'     THEN N'Mantenimiento'
        WHEN 'quality'         THEN N'Calidad'
        WHEN 'docvault'        THEN N'Calidad'
        WHEN 'knowledge'       THEN N'Calidad'
        WHEN 'commercial'      THEN N'Comercial'
        WHEN 'procurement'     THEN N'Compras'
        WHEN 'supply'          THEN N'Compras'
        WHEN 'rrhh'            THEN N'RRHH'
        WHEN 'box00_adn'       THEN N'RRHH'
        WHEN 'logistics'       THEN N'Logistica'
        WHEN 'dome_iam'        THEN N'IT / Seguridad'
        WHEN 'dome_core'       THEN N'IT / Seguridad'
        WHEN 'dome_sec'        THEN N'IT / Seguridad'
        WHEN 'dome_sentry'     THEN N'IT / Seguridad'
        WHEN 'dome_time'       THEN N'IT / Seguridad'
        WHEN 'nexus'           THEN N'IT / Seguridad'
        WHEN 'ai'              THEN N'IT / Seguridad'
        WHEN 'integration'     THEN N'IT / Seguridad'
        WHEN 'compliance'      THEN N'Legal / Compliance'
        WHEN 'dome_legal'      THEN N'Legal / Compliance'
        WHEN 'financial'       THEN N'Financiero'
        WHEN 'costing'         THEN N'Financiero'
        WHEN 'sustainability'  THEN N'Sostenibilidad'
        ELSE NULL
    END;

    DECLARE @search_company TINYINT = CASE WHEN @company_id = 10 THEN 20 ELSE @company_id END;

    IF @dept_pattern IS NOT NULL
        SELECT TOP 1 @box_id = b.id
        FROM nexus.boxes b
        JOIN box00_adn.departments d ON d.id = b.scope_id
        WHERE b.scope_type = 'department'
          AND d.name LIKE @dept_pattern
          AND d.company_id = @search_company
          AND b.is_active = 1;

    IF @box_id IS NULL
        SELECT TOP 1 @box_id = id FROM nexus.boxes
        WHERE scope_type = 'company' AND company_id = @company_id AND is_active = 1;

    MERGE nexus.object_index AS target
    USING (SELECT @object_uuid AS object_uuid) AS source
    ON target.object_uuid = source.object_uuid
    WHEN MATCHED THEN
        UPDATE SET
            home_schema    = @home_schema,
            home_table     = @home_table,
            friendly_name  = ISNULL(@actual_name, target.friendly_name),
            box_id         = @box_id,
            modified_at    = SYSDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (id, object_uuid, object_type, home_schema, home_table,
                home_scope_type, home_scope_id, company_id, friendly_name,
                object_status, box_id, created_at, modified_at, is_active)
        VALUES (NEWID(), @object_uuid, @object_type, @home_schema, @home_table,
                'group', @scope_id, @company_id, @actual_name,
                'active', @box_id, SYSDATETIME(), SYSDATETIME(), 1);
END;
GO

-- =======================================================
-- SP: production.sp_validate_production_readiness
-- =======================================================
CREATE PROCEDURE production.sp_validate_production_readiness
    @production_order_id UNIQUEIDENTIFIER,
    @result_json         NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    -- ÔöÇÔöÇ Variables de trabajo ÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇ
    DECLARE @die_id              UNIQUEIDENTIFIER;
    DECLARE @company_id          TINYINT;
    DECLARE @die_number          VARCHAR(50);
    DECLARE @die_status          VARCHAR(30);
    DECLARE @die_strokes         BIGINT;
    DECLARE @strokes_since       BIGINT;
    DECLARE @sharpen_limit       BIGINT;
    DECLARE @last_maint          DATE;
    DECLARE @days_since_maint    INT;
    DECLARE @sharpen_pct         INT;
    DECLARE @low_stock_count     INT;
    DECLARE @pending_wo_count    INT;
    DECLARE @him_last_result     VARCHAR(30);
    DECLARE @him_last_number     VARCHAR(50);
    DECLARE @raw_mat_available   INT;

    -- Colecciones JSON
    DECLARE @blocking_issues     NVARCHAR(MAX) = N'[]';
    DECLARE @warnings            NVARCHAR(MAX) = N'[]';
    DECLARE @proposed_actions    NVARCHAR(MAX) = N'[]';
    DECLARE @pending_wo_json     NVARCHAR(MAX) = N'[]';
    DECLARE @ready               BIT = 1;

    -- ÔöÇÔöÇ Obtener datos de la orden ÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇ
    SELECT @die_id     = po.die_id,
           @company_id = po.company_id
    FROM production.production_orders po
    WHERE po.id = @production_order_id
      AND po.is_active = 1;

    IF @die_id IS NULL
    BEGIN
        SET @result_json = N'{"error":"Orden de produccion no encontrada o sin troquel asignado","ready":false}';
        RETURN;
    END;

    -- ÔöÇÔöÇ Obtener datos del troquel ÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇÔöÇ
    SELECT @die_number      = d.die_number,
           @die_status      = d.status,
           @die_strokes     = ISNULL(d.total_strokes_lifetime, 0),
           @strokes_since   = ISNULL(d.strokes_since_sharpen, 0),
           @sharpen_limit   = ISNULL(d.sharpen_limit_strokes, 0),
           @last_maint      = d.last_maintenance_date
    FROM engineering.dies d
    WHERE d.id = @die_id;

    IF @die_number IS NULL
    BEGIN
        SET @result_json = N'{"error":"Troquel no encontrado en engineering.dies","ready":false}';
        RETURN;
    END;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CHECK 1: ESTADO DEL TROQUEL
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    IF @die_status = 'maintenance'
    BEGIN
        SET @blocking_issues = JSON_MODIFY(@blocking_issues, 'append $',
            JSON_QUERY(N'{"check":"die_status","message":"Troquel en mantenimiento","die_number":"' + @die_number + N'"}'));
        SET @ready = 0;
    END;

    IF @die_status = 'scrapped'
    BEGIN
        SET @blocking_issues = JSON_MODIFY(@blocking_issues, 'append $',
            JSON_QUERY(N'{"check":"die_status","message":"Troquel desguazado. No se puede producir","die_number":"' + @die_number + N'"}'));
        SET @ready = 0;
    END;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CHECK 2: AFILADO
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    IF @sharpen_limit > 0
    BEGIN
        SET @sharpen_pct = CAST((@strokes_since * 100.0 / @sharpen_limit) AS INT);

        IF @strokes_since > @sharpen_limit
        BEGIN
            SET @blocking_issues = JSON_MODIFY(@blocking_issues, 'append $',
                JSON_QUERY(N'{"check":"sharpening","message":"Superado limite de afilado ('
                    + CAST(@sharpen_pct AS NVARCHAR(10))
                    + N'%). Requiere mantenimiento obligatorio","strokes_since":'
                    + CAST(@strokes_since AS NVARCHAR(20))
                    + N',"limit":' + CAST(@sharpen_limit AS NVARCHAR(20)) + N'}'));
            SET @ready = 0;

            SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $',
                JSON_QUERY(N'{"type":"ot_correctiva","reason":"Afilado superado al '
                    + CAST(@sharpen_pct AS NVARCHAR(10))
                    + N'% del limite","priority":"critica","requires_human_approval":true}'));
        END
        ELSE IF @strokes_since > CAST(@sharpen_limit * 0.8 AS BIGINT)
        BEGIN
            SET @warnings = JSON_MODIFY(@warnings, 'append $',
                JSON_QUERY(N'{"check":"sharpening","message":"Afilado al '
                    + CAST(@sharpen_pct AS NVARCHAR(10))
                    + N'% del limite. Propuesta: crear OT preventiva","strokes_since":'
                    + CAST(@strokes_since AS NVARCHAR(20))
                    + N',"limit":' + CAST(@sharpen_limit AS NVARCHAR(20)) + N'}'));

            SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $',
                JSON_QUERY(N'{"type":"ot_preventiva","reason":"Afilado al '
                    + CAST(@sharpen_pct AS NVARCHAR(10))
                    + N'% del limite","priority":"alta","requires_human_approval":true}'));
        END;
    END
    ELSE
        SET @sharpen_pct = 0;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CHECK 3: ├ÜLTIMO MANTENIMIENTO
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    IF @last_maint IS NULL
    BEGIN
        SET @warnings = JSON_MODIFY(@warnings, 'append $',
            JSON_QUERY(N'{"check":"maintenance","message":"Sin registro de mantenimiento para este troquel"}'));
        SET @days_since_maint = -1;
    END
    ELSE
    BEGIN
        SET @days_since_maint = DATEDIFF(DAY, @last_maint, GETDATE());
        IF @days_since_maint > 90
        BEGIN
            SET @warnings = JSON_MODIFY(@warnings, 'append $',
                JSON_QUERY(N'{"check":"maintenance","message":"Ultimo mantenimiento hace '
                    + CAST(@days_since_maint AS NVARCHAR(10))
                    + N' dias (>90 dias)"}'));

            SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $',
                JSON_QUERY(N'{"type":"revision_preventiva","reason":"Mas de 90 dias sin mantenimiento","priority":"media","requires_human_approval":true}'));
        END;
    END;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CHECK 4: OTs PENDIENTES
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    SELECT @pending_wo_count = COUNT(*)
    FROM maintenance.work_orders wo
    WHERE wo.die_id = @die_id
      AND wo.status IN ('pending', 'assigned', 'in_progress')
      AND wo.is_active = 1;

    IF @pending_wo_count > 0
    BEGIN
        -- Recoger n├║meros de OT
        SELECT @pending_wo_json = (
            SELECT wo.wo_number     AS wo_number,
                   wo.status        AS status,
                   wo.priority      AS priority,
                   wo.description   AS description
            FROM maintenance.work_orders wo
            WHERE wo.die_id = @die_id
              AND wo.status IN ('pending', 'assigned', 'in_progress')
              AND wo.is_active = 1
            FOR JSON PATH
        );

        SET @warnings = JSON_MODIFY(@warnings, 'append $',
            JSON_QUERY(N'{"check":"pending_ots","message":"'
                + CAST(@pending_wo_count AS NVARCHAR(10))
                + N' OT(s) abierta(s) para este troquel","count":'
                + CAST(@pending_wo_count AS NVARCHAR(10))
                + N',"work_orders":' + ISNULL(@pending_wo_json, N'[]') + N'}'));
    END;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CHECK 5: STOCK DE COMPONENTES CR├ìTICOS
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- die_components tiene min_stock_level por componente del troquel
    -- die_bom tiene is_critical por componente en BOM
    -- stock_levels tiene available_quantity (puede no existir registro ÔåÆ 0)
    SELECT @low_stock_count = COUNT(*)
    FROM engineering.die_components dc
    WHERE dc.die_id = @die_id
      AND dc.is_active = 1
      AND dc.min_stock_level > 0
      AND ISNULL((
          SELECT TOP 1 sl.available_quantity
          FROM maintenance.stock_levels sl
          WHERE sl.component_def_id = dc.id
            AND sl.company_id = @company_id
            AND sl.is_active = 1
      ), 0) < dc.min_stock_level;

    IF @low_stock_count > 0
    BEGIN
        SET @warnings = JSON_MODIFY(@warnings, 'append $',
            JSON_QUERY(N'{"check":"components","message":"Stock bajo en '
                + CAST(@low_stock_count AS NVARCHAR(10))
                + N' componente(s) critico(s). Propuesta: solicitud de compra","count":'
                + CAST(@low_stock_count AS NVARCHAR(10)) + N'}'));

        SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $',
            JSON_QUERY(N'{"type":"solicitud_compra","reason":"'
                + CAST(@low_stock_count AS NVARCHAR(10))
                + N' componente(s) bajo stock minimo","priority":"media","requires_human_approval":true}'));
    END;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CHECK 6: MATERIA PRIMA DISPONIBLE
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    SELECT @raw_mat_available = COUNT(*)
    FROM engineering.raw_material_lots rml
    WHERE rml.company_id = @company_id
      AND rml.status = 'available'
      AND rml.is_active = 1;

    IF @raw_mat_available = 0
    BEGIN
        SET @warnings = JSON_MODIFY(@warnings, 'append $',
            JSON_QUERY(N'{"check":"raw_material","message":"Sin lotes de materia prima disponibles para esta empresa. Propuesta: solicitar aprovisionamiento"}'));

        SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $',
            JSON_QUERY(N'{"type":"solicitud_aprovisionamiento","reason":"Sin materia prima disponible en empresa","priority":"alta","requires_human_approval":true}'));
    END;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CHECK 7: ├ÜLTIMA VERIFICACI├ôN HIM
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    SELECT TOP 1
           @him_last_result = hi.result,
           @him_last_number = hi.him_number
    FROM maintenance.him_interventions hi
    WHERE hi.die_id = @die_id
      AND hi.is_active = 1
    ORDER BY hi.incident_date DESC, hi.incident_time DESC;

    IF @him_last_result = 'nok'
    BEGIN
        SET @warnings = JSON_MODIFY(@warnings, 'append $',
            JSON_QUERY(N'{"check":"him_history","message":"Ultima verificacion HIM no conforme (HIM '
                + ISNULL(@him_last_number, N'?')
                + N'). Revisar antes de producir"}'));
    END;

    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    -- CONSTRUIR JSON DE RESPUESTA
    -- ÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉÔòÉ
    DECLARE @checks_json NVARCHAR(MAX);
    SET @checks_json = N'{' +
        N'"die_status":{"ok":' + CASE WHEN @die_status NOT IN ('maintenance','scrapped') THEN N'true' ELSE N'false' END +
            N',"status":"' + ISNULL(@die_status, N'unknown') + N'"},' +
        N'"sharpening":{"ok":' + CASE WHEN @sharpen_limit = 0 OR @strokes_since <= @sharpen_limit THEN N'true' ELSE N'false' END +
            N',"pct":' + CAST(ISNULL(@sharpen_pct, 0) AS NVARCHAR(10)) +
            N',"strokes_since":' + CAST(ISNULL(@strokes_since, 0) AS NVARCHAR(20)) +
            N',"limit":' + CAST(ISNULL(@sharpen_limit, 0) AS NVARCHAR(20)) + N'},' +
        N'"maintenance":{"ok":' + CASE WHEN @last_maint IS NOT NULL AND @days_since_maint <= 90 THEN N'true' ELSE N'false' END +
            N',"days_since":' + CAST(ISNULL(@days_since_maint, -1) AS NVARCHAR(10)) + N'},' +
        N'"pending_ots":{"ok":' + CASE WHEN @pending_wo_count = 0 THEN N'true' ELSE N'false' END +
            N',"count":' + CAST(ISNULL(@pending_wo_count, 0) AS NVARCHAR(10)) + N'},' +
        N'"components":{"ok":' + CASE WHEN @low_stock_count = 0 THEN N'true' ELSE N'false' END +
            N',"low_stock":' + CAST(ISNULL(@low_stock_count, 0) AS NVARCHAR(10)) + N'},' +
        N'"raw_material":{"ok":' + CASE WHEN @raw_mat_available > 0 THEN N'true' ELSE N'false' END +
            N',"available_lots":' + CAST(ISNULL(@raw_mat_available, 0) AS NVARCHAR(10)) + N'},' +
        N'"him_history":{"ok":' + CASE WHEN ISNULL(@him_last_result, 'ok') <> 'nok' THEN N'true' ELSE N'false' END +
            N',"last_result":"' + ISNULL(@him_last_result, N'n/a') + N'"}' +
    N'}';

    SET @result_json = N'{' +
        N'"ready":' + CASE WHEN @ready = 1 THEN N'true' ELSE N'false' END + N',' +
        N'"die_number":"' + ISNULL(@die_number, N'') + N'",' +
        N'"die_strokes":' + CAST(ISNULL(@die_strokes, 0) AS NVARCHAR(20)) + N',' +
        N'"requires_human_approval":true,' +
        N'"blocking_issues":' + @blocking_issues + N',' +
        N'"warnings":' + @warnings + N',' +
        N'"proposed_actions":' + @proposed_actions + N',' +
        N'"checks":' + @checks_json +
    N'}';
END;
GO

-- =======================================================
-- SP: ai.sp_execute_safe_query
-- =======================================================
CREATE PROCEDURE ai.sp_execute_safe_query
    @user_id         UNIQUEIDENTIFIER,
    @natural_question NVARCHAR(2000),
    @generated_sql   NVARCHAR(MAX),
    @model_used      VARCHAR(100) = 'paverbd-experts:7b',
    @ip_address      VARCHAR(45)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @user_company_id UNIQUEIDENTIFIER;
    DECLARE @security_level TINYINT = 0;
    DECLARE @was_blocked BIT = 0, @block_reason NVARCHAR(500) = NULL;
    DECLARE @start_time DATETIME2 = GETDATE();
    DECLARE @rows_returned INT = 0;
    DECLARE @error_msg NVARCHAR(2000) = NULL;
    DECLARE @staff_id UNIQUEIDENTIFIER;

    -- 1. Verificar usuario activo
    SELECT @user_company_id = u.company_id, @staff_id = u.staff_id
    FROM dome_iam.users u WHERE u.id = @user_id AND u.is_active = 1;

    IF @user_company_id IS NULL
    BEGIN
        SET @was_blocked = 1;
        SET @block_reason = 'Usuario no encontrado o inactivo';
        GOTO log_and_exit;
    END

    -- Obtener security_level
    SELECT TOP 1 @security_level = r.security_level
    FROM box00_adn.staff_assignments sa
    JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1
    WHERE sa.staff_id = @staff_id AND sa.is_active = 1 AND sa.is_primary = 1
      AND sa.valid_from <= CAST(GETDATE() AS DATE)
      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
    ORDER BY r.security_level DESC;

    SET @security_level = ISNULL(@security_level, 1);

    -- 2. ValidaciÃ³n de seguridad del SQL
    DECLARE @sql_upper NVARCHAR(MAX) = UPPER(LTRIM(@generated_sql));

    IF LEFT(@sql_upper, 6) != 'SELECT' AND LEFT(@sql_upper, 4) != 'WITH'
    BEGIN SET @was_blocked = 1; SET @block_reason = 'Solo SELECT o WITH...SELECT'; GOTO log_and_exit; END

    IF @sql_upper LIKE '%DROP %' OR @sql_upper LIKE '%ALTER %'
       OR @sql_upper LIKE '%CREATE %' OR @sql_upper LIKE '%TRUNCATE %'
    BEGIN SET @was_blocked = 1; SET @block_reason = 'DDL no permitido'; GOTO log_and_exit; END

    IF @sql_upper LIKE '%INSERT %' OR @sql_upper LIKE '%UPDATE %'
       OR @sql_upper LIKE '%DELETE %' OR @sql_upper LIKE '%MERGE %'
    BEGIN SET @was_blocked = 1; SET @block_reason = 'DML no permitido'; GOTO log_and_exit; END

    IF @sql_upper LIKE '%EXEC %' OR @sql_upper LIKE '%EXECUTE %'
       OR @sql_upper LIKE '%XP_%' OR @sql_upper LIKE '%SP_%'
    BEGIN SET @was_blocked = 1; SET @block_reason = 'EjecuciÃ³n de procedimientos no permitida'; GOTO log_and_exit; END

    IF @sql_upper LIKE '%DOME_IAM.%' AND @security_level < 5
    BEGIN SET @was_blocked = 1; SET @block_reason = 'Acceso a dome_iam requiere nivel 5'; GOTO log_and_exit; END

    IF @sql_upper LIKE '%.SYS.%' OR @sql_upper LIKE '%INFORMATION_SCHEMA%'
    BEGIN SET @was_blocked = 1; SET @block_reason = 'Acceso a schemas de sistema no permitido'; GOTO log_and_exit; END

    IF @sql_upper LIKE '%PASSWORD%' OR @sql_upper LIKE '%TOKEN%'
       OR @sql_upper LIKE '%SECRET%' OR @sql_upper LIKE '%BIOMETRIC%'
    BEGIN SET @was_blocked = 1; SET @block_reason = 'Acceso a datos de autenticaciÃ³n no permitido'; GOTO log_and_exit; END

    -- 3. Ejecutar con timeout y lÃ­mite
    BEGIN TRY
        SET LOCK_TIMEOUT 10000;
        EXEC sp_executesql @generated_sql;
        SET @rows_returned = @@ROWCOUNT;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        SET @rows_returned = 0;
    END CATCH

    log_and_exit:

    -- 4. Registrar (company_id como TINYINT de staff, no de users)
    DECLARE @company_tinyint TINYINT = 0;
    SELECT @company_tinyint = s.company_id FROM box00_adn.staff s WHERE s.id = @staff_id;

    INSERT INTO ai.query_audit_log (
        user_id, company_id, security_level, natural_question,
        generated_sql, was_executed, was_blocked, block_reason,
        execution_ms, rows_returned, error_message, model_used, ip_address
    ) VALUES (
        @user_id, ISNULL(@company_tinyint, 0), @security_level, @natural_question,
        @generated_sql,
        CASE WHEN @was_blocked = 0 THEN 1 ELSE 0 END,
        @was_blocked, @block_reason,
        DATEDIFF(MILLISECOND, @start_time, GETDATE()),
        @rows_returned, @error_msg, @model_used, @ip_address
    );

    IF @was_blocked = 1
        SELECT 'BLOCKED' AS status, @block_reason AS reason;
    ELSE IF @error_msg IS NOT NULL
        SELECT 'ERROR' AS status, @error_msg AS reason;
    ELSE
        SELECT 'OK' AS status, @rows_returned AS rows_returned,
               DATEDIFF(MILLISECOND, @start_time, GETDATE()) AS execution_ms;
END
GO

-- =======================================================
-- SP: ai.sp_run_norm_checks
-- =======================================================
-- â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?
-- 4. SP â?" Ejecutar chequeo de normas (el guardiÃ¡n)
-- â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?â?
CREATE   PROCEDURE ai.sp_run_norm_checks
    @frequency VARCHAR(20) = 'daily'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @rule_id INT, @check_sql NVARCHAR(2000), @msg NVARCHAR(500), @help NVARCHAR(500);
    DECLARE @severity VARCHAR(20), @cnt INT, @total_alerts INT = 0;

    DECLARE rc CURSOR LOCAL FAST_FORWARD FOR
      SELECT id, check_sql, friendly_message, help_suggestion, severity
      FROM ai.norm_rules
      WHERE is_active = 1
        AND (check_frequency = @frequency OR @frequency = 'all')
        AND check_sql IS NOT NULL;

    OPEN rc;
    FETCH NEXT FROM rc INTO @rule_id, @check_sql, @msg, @help, @severity;

    WHILE @@FETCH_STATUS = 0
    BEGIN
      BEGIN TRY
        -- Ejecutar la query de chequeo: si devuelve filas, hay incumplimiento
        DECLARE @result TABLE (entity_id UNIQUEIDENTIFIER, detail NVARCHAR(500));
        DELETE FROM @result;

        INSERT INTO @result EXEC sp_executesql @check_sql;

        SET @cnt = (SELECT COUNT(*) FROM @result);

        IF @cnt > 0
        BEGIN
          -- Generar alertas (mÃ¡x 10 por regla por ejecuciÃ³n)
          INSERT INTO ai.norm_alerts (company_id, rule_id, target_entity_id,
            friendly_message, help_suggestion, severity, details_json)
          SELECT TOP 10 20, @rule_id, entity_id,
            @msg, @help, @severity,
            '{"detail": "' + ISNULL(REPLACE(detail, '"', ''''), '') + '"}'
          FROM @result;

          SET @total_alerts = @total_alerts + @@ROWCOUNT;
        END;
      END TRY
      BEGIN CATCH
        -- Silenciar errores en chequeos individuales, no romper el batch
        PRINT '   WARN: Error en regla ' + CAST(@rule_id AS VARCHAR) + ': ' + ERROR_MESSAGE();
      END CATCH;

      FETCH NEXT FROM rc INTO @rule_id, @check_sql, @msg, @help, @severity;
    END;

    CLOSE rc;
    DEALLOCATE rc;

    PRINT '   Norm Guardian: ' + CAST(@total_alerts AS VARCHAR) + ' alertas generadas';
END;
GO

