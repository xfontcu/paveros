-- =============================================================================
-- Para cada nombre 'muerto' del forense, buscar tabla/vista con nombre similar.
-- Director 2026-05-27 — sesión #43 refactor endpoints muertos.
-- =============================================================================

SET NOCOUNT ON;

DECLARE @dead TABLE (dead_fqname NVARCHAR(200));
INSERT INTO @dead VALUES
('accounting.linea_asiento'), ('banking.movimiento_bancario'),
('commercial.customers'), ('commercial.v_payment_aging'),
('communication.alert_subscriptions'), ('communication.notification_delivery'),
('communication.notifications'),
('compliance.gdpr_erasure_requests'),
('costing.staff_cost_items'),
('engineering.cam_tool_libraries'), ('engineering.component_definitions'),
('engineering.geometry_analyses'), ('engineering.geometry_features'),
('engineering.normalized_components'),
('it.ticket_comments'), ('it.v_ticket_dashboard'),
('logistics.picking_lines'), ('logistics.v_shipping_dashboard'),
('maintenance.component_instances'), ('maintenance.component_types'),
('maintenance.him_tasks'), ('maintenance.v_spare_fill_rate'),
('master.dies'), ('master.equipment_assignments'),
('master.machine_specs'), ('master.quality_indicators'),
('nexus.v_dashboard_auditor_iatf'), ('nexus.v_dashboard_operator'),
('notary.chain_verifications'), ('notary.notary_validations'),
('production.andon_events'), ('production.manufacturing_orders'),
('production.operator_actions'), ('production.v_operator_current_assignments'),
('products.products'),
('quality.incidents'), ('quality.production_runs'), ('quality.production_stops'),
('quality.v_incoming_quality_dashboard'), ('quality.v_production_run_status'),
('quality.v_shift_report'), ('quality.vda_audit_summary'),
('ai.document_analysis_tasks'), ('ai.m365_tokens'),
('audit.supplier_score_history'),
('dbo.supplier_alert_thresholds');

-- Por cada dead, buscar tabla viva con palabra clave similar
SELECT
    d.dead_fqname,
    o.type_desc,
    SCHEMA_NAME(o.schema_id) + '.' + o.name AS candidate_fqname
FROM @dead d
CROSS APPLY (
    SELECT TOP 3 schema_id, name, type_desc, object_id
    FROM sys.objects
    WHERE type IN ('U','V','IF','FN','TF','P')
      AND is_ms_shipped = 0
      AND (
        -- mismo schema y nombre similar (último token sin schema)
        SCHEMA_NAME(schema_id) = LEFT(d.dead_fqname, CHARINDEX('.', d.dead_fqname) - 1)
        AND name LIKE '%' + REPLACE(SUBSTRING(d.dead_fqname, CHARINDEX('.', d.dead_fqname) + 1, 200), '_', '%') + '%'
      ) OR (
        -- mismo nombre exacto cualquier schema
        name = SUBSTRING(d.dead_fqname, CHARINDEX('.', d.dead_fqname) + 1, 200)
      )
    ORDER BY type_desc, name
) o
WHERE o.object_id IS NOT NULL
ORDER BY d.dead_fqname;
