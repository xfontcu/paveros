SET QUOTED_IDENTIFIER ON;
GO
ALTER VIEW maintenance.v_phase_cost_summary AS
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
PRINT '[OK] v_phase_cost_summary actualizada con estimated_cost_eur';
GO
