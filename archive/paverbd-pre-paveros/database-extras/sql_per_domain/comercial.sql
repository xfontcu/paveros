-- ============================================================================
-- ARCHIVO: comercial.sql
-- DOMINIO: Comercial — CRM, Pedidos, Ofertas, Facturación, EDI
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS: commercial
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — schema: commercial (23 tablas)
-- ============================================================================

-- commercial.activity_log
--   Columnas clave: id, staff_id, entity_type, entity_id, activity_type,
--                   description, company_id, created_at
--   Auditoría: tr_activity_log_audit, trg_audit_commercial_activity_log

-- commercial.ai_quote_drafts
--   Columnas clave: id, quotation_id, prompt_text, draft_json, ai_model,
--                   confidence_score, status, company_id, created_at, created_by
--   Desc: Borradores de oferta generados por IA (Claude API)
--   Auditoría: (ningún trigger específico — auditado vía quotations)

-- commercial.client_claims
--   Columnas clave: id, client_order_id, claim_type, description, resolution,
--                   status, company_id, created_at, closed_at
--   Auditoría: tr_client_claims_audit, trg_audit_commercial_client_claims

-- commercial.client_orders
--   Columnas clave: id, customer_id, order_number, order_date, delivery_date,
--                   status, total_amount_eur, company_id, created_at, updated_at
--   Auditoría: tr_client_orders_audit, trg_audit_commercial_client_orders
--   Trigger business: TR_ord_status_machine (máquina de estado de pedido)

-- commercial.contact_roles
--   Columnas clave: id, contact_id, customer_id, role, is_primary, company_id
--   Auditoría: tr_contact_roles_audit, trg_audit_commercial_contact_roles

-- commercial.customer_contacts
--   Columnas clave: id, customer_id, full_name, email, phone, position, company_id
--   Auditoría: tr_customer_contacts_audit, trg_audit_commercial_customer_contacts

-- commercial.delivery_notes
--   Columnas clave: id, client_order_id, delivery_date, tracking_number,
--                   carrier, status, company_id, created_at
--   Auditoría: tr_delivery_notes_audit, trg_audit_commercial_delivery_notes

-- commercial.die_cost_breakdown
--   Columnas clave: id, quotation_line_id, material_cost, machining_cost,
--                   overhead_cost, profit_margin, total_cost_eur, company_id
--   Auditoría: tr_die_cost_breakdown_audit, trg_audit_commercial_die_cost_breakdown

-- commercial.dna_match_criteria
--   Columnas clave: id, criteria_name, weight, parameters_json, company_id
--   Desc: Criterios del algoritmo DNA de matching de referencias similares
--   Auditoría: tr_dna_match_criteria_audit, trg_audit_commercial_dna_match_criteria

-- commercial.dna_match_results
--   Columnas clave: id, source_part_id, matched_part_id, similarity_score,
--                   criteria_scores_json, company_id, created_at
--   Auditoría: tr_dna_match_results_audit, trg_audit_commercial_dna_match_results

-- commercial.internal_invoices
--   Columnas clave: id, order_id, invoice_number, amount_eur, vat_rate,
--                   invoice_date, due_date, paid_at, company_id
--   Auditoría: tr_internal_invoices_audit, trg_audit_commercial_internal_invoices
--   Trigger business: TR_inv_status_machine

-- commercial.invoices
--   Columnas clave: id, client_order_id, invoice_number, amount_eur, vat_amount,
--                   invoice_date, due_date, status, company_id
--   Auditoría: tr_invoices_audit, trg_audit_commercial_invoices

-- commercial.opportunities
--   Columnas clave: id, customer_id, title, stage, probability_pct,
--                   estimated_value_eur, expected_close_date, company_id
--   Auditoría: tr_opportunities_audit, trg_audit_commercial_opportunities

-- commercial.orders
--   Columnas clave: id, quotation_id, client_order_id, order_type, status,
--                   company_id, created_at, updated_at
--   Auditoría: tr_orders_audit, trg_audit_commercial_orders
--   Trigger business: TR_ord_status_machine

-- commercial.payment_entries
--   Columnas clave: id, invoice_id, payment_date, amount_eur, payment_method,
--                   reference, company_id, created_at
--   Auditoría: tr_payment_entries_audit, trg_audit_commercial_payment_entries

-- commercial.piece_cost_breakdown
--   Columnas clave: id, quotation_line_id, material_cost, cycle_time_s,
--                   machine_rate_eur_h, pieces_per_stroke, total_cost_eur
--   Auditoría: tr_piece_cost_breakdown_audit, trg_audit_commercial_piece_cost_breakdown

-- commercial.profitability_analysis
--   Columnas clave: id, client_order_id, revenue_eur, direct_cost_eur,
--                   gross_margin_eur, gross_margin_pct, company_id
--   Auditoría: tr_profitability_analysis_audit, trg_audit_commercial_profitability_analysis

-- commercial.project_milestones
--   Columnas clave: id, project_id, milestone_name, due_date, completed_at,
--                   completion_pct, company_id
--   Auditoría: tr_project_milestones_audit, trg_audit_commercial_project_milestones

-- commercial.projects
--   Columnas clave: id, client_order_id, project_code, start_date, end_date,
--                   status, budget_eur, actual_cost_eur, company_id
--   Auditoría: tr_projects_audit, trg_audit_commercial_projects
--   Triggers: TR_project_auto_milestones, TR_project_status_dispatch

-- commercial.quotation_lines
--   Columnas clave: id, quotation_id, product_ref, description, quantity,
--                   unit_price_eur, discount_pct, total_eur, company_id
--   Auditoría: tr_quotation_lines_audit, trg_audit_commercial_quotation_lines

-- commercial.quotations
--   Columnas clave: id, opportunity_id, quotation_number, issue_date, valid_until,
--                   status, total_eur, company_id, created_by, updated_at
--   Auditoría: tr_quotations_audit, trg_audit_commercial_quotations
--   Triggers: TR_quot_status_machine, TR_quot_xss_and_guards,
--             TR_quot_xss_prevention, TR_quot_mass_update_guard

-- commercial.subcontract_delivery_notes
--   Columnas clave: id, subcontract_order_id, delivery_date, parts_delivered_qty,
--                   accepted_qty, rejected_qty, company_id, created_at
--   Desc: Albaranes de entrega de subcontratistas (gap subcontracting_module)

-- commercial.supplier_milestone_events
--   Columnas clave: id, project_id, supplier_id, milestone_type, event_date,
--                   status, notes, company_id
--   Desc: Hitos de proveedores vinculados a proyectos comerciales

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — schema: commercial (13 vistas)
-- ============================================================================

-- commercial.v_claim_traceability      — trazabilidad reclamación → pedido → producto
-- commercial.v_cost_variance           — varianza coste real vs ofertado
-- commercial.v_inter_company_summary   — resumen intercompany (inter_company_model)
-- commercial.v_margin_by_company       — margen bruto por empresa del grupo
-- commercial.v_order_profitability_auto — rentabilidad calculada automáticamente
-- commercial.v_order_status            — estado actual de pedidos activos
-- commercial.v_order_tracking          — tracking de entrega de pedidos
-- commercial.v_profitability_by_customer — rentabilidad agrupada por cliente
-- commercial.v_profitability_by_product  — rentabilidad agrupada por referencia
-- commercial.v_project_360             — vista 360° de proyecto (hitos, costes, KPIs)
-- commercial.v_project_workload        — carga de trabajo por proyecto y recurso
-- commercial.v_quotation_pipeline      — pipeline de ofertas por stage
-- commercial.v_sales_pipeline          — pipeline de ventas (oportunidades + ofertas)

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE SPs — schema: commercial (2 SPs)
-- ============================================================================

-- commercial.sp_create_of_from_order(@client_order_id, @company_id)
--   Desc: Genera automáticamente una OF de producción desde un pedido de cliente
--         validando stock de herramientas y disponibilidad de máquinas.

-- commercial.sp_dispatch_project_tasks(@project_id, @assignee_id)
--   Desc: Despacha tareas de proyecto al módulo de planificación y notifica
--         al equipo asignado.

-- ============================================================================
-- SECCIÓN 4: INVENTARIO DE TRIGGERS — schema: commercial (50 triggers)
-- ============================================================================
-- Triggers de auditoría (pares tr_/trg_audit_, uno por tabla = 23 pares):
--   tr_activity_log_audit / trg_audit_commercial_activity_log
--   tr_client_claims_audit / trg_audit_commercial_client_claims
--   tr_client_orders_audit / trg_audit_commercial_client_orders
--   tr_contact_roles_audit / trg_audit_commercial_contact_roles
--   tr_customer_contacts_audit / trg_audit_commercial_customer_contacts
--   tr_delivery_notes_audit / trg_audit_commercial_delivery_notes
--   tr_die_cost_breakdown_audit / trg_audit_commercial_die_cost_breakdown
--   tr_dna_match_criteria_audit / trg_audit_commercial_dna_match_criteria
--   tr_dna_match_results_audit / trg_audit_commercial_dna_match_results
--   tr_internal_invoices_audit / trg_audit_commercial_internal_invoices
--   tr_invoices_audit / trg_audit_commercial_invoices
--   tr_opportunities_audit / trg_audit_commercial_opportunities
--   tr_orders_audit / trg_audit_commercial_orders
--   tr_payment_entries_audit / trg_audit_commercial_payment_entries
--   tr_piece_cost_breakdown_audit / trg_audit_commercial_piece_cost_breakdown
--   tr_profitability_analysis_audit / trg_audit_commercial_profitability_analysis
--   tr_project_milestones_audit / trg_audit_commercial_project_milestones
--   tr_projects_audit / trg_audit_commercial_projects
--   tr_quotation_lines_audit / trg_audit_commercial_quotation_lines
--   tr_quotations_audit / trg_audit_commercial_quotations
--
-- Triggers de lógica de negocio (4):
--   TR_inv_status_machine        — máquina de estado facturas (draft→issued→paid→cancelled)
--   TR_ord_status_machine        — máquina de estado pedidos
--   TR_quot_status_machine       — máquina de estado ofertas (draft→sent→won/lost)
--   TR_quot_mass_update_guard    — bloquea update masivo de quotations
--   TR_quot_xss_and_guards       — sanitización XSS en campos texto de oferta
--   TR_quot_xss_prevention       — prevención XSS adicional
--   TR_project_auto_milestones   — genera hitos automáticos al crear proyecto
--   TR_project_status_dispatch   — despacha eventos al cambiar estado de proyecto

-- ============================================================================
-- SECCIÓN 5: MIGRACIONES ORIGEN
-- ============================================================================
-- V106  — 106_commercial_complete_module.sql     (módulo comercial completo)
-- V108  — 108_subcontracting_module.sql          (subcontract_delivery_notes)
-- V111  — 111_document_cascade_automation.sql    (cascade automation)
-- V117  — 117_v64_exact_coding_live_cost.sql     (live cost en oferta)
-- V120  — 120_design_project_management.sql      (gestión proyectos)
-- V122  — 122_payment_tracking.sql               (payment_entries)
-- V124  — 124_simulation_few_shots.sql           (ai_quote_drafts)
-- V128  — 128_shipping.sql                       (delivery_notes ampliado)
-- V129  — 129_powerbi_views.sql                  (vistas BI comerciales)
-- V130  — 130_inter_company_model.sql            (v_inter_company_summary)
-- V132  — 132_flow_gaps_cannibalism_normalized.sql (dna_match_*)
-- V133  — 133_longevity_hardening.sql            (hardening general)
-- V136  — 136_human_malpractice_hardening.sql    (guards y XSS)
-- V137  — 137_remaining_hardening.sql            (hardening restante)

-- ============================================================================
-- SECCIÓN 6: CONSULTA DE VERIFICACIÓN
-- ============================================================================
/*
SELECT o.name AS obj_name, o.type_desc,
       CASE WHEN o.type='U' THEN 'TABLE'
            WHEN o.type='V' THEN 'VIEW'
            WHEN o.type='P' THEN 'SP'
            WHEN o.type='TR' THEN 'TRIGGER'
            ELSE o.type END AS tipo
FROM sys.objects o
INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = 'commercial'
  AND o.type IN ('U','V','P','FN','IF','TF','TR')
ORDER BY o.type, o.name;
*/

-- ============================================================================
-- RESUMEN DEL DOMINIO comercial
-- ============================================================================
-- Tablas:   23 (activity_log, ai_quote_drafts, client_claims, client_orders,
--               contact_roles, customer_contacts, delivery_notes, die_cost_breakdown,
--               dna_match_criteria, dna_match_results, internal_invoices, invoices,
--               opportunities, orders, payment_entries, piece_cost_breakdown,
--               profitability_analysis, project_milestones, projects,
--               quotation_lines, quotations, subcontract_delivery_notes,
--               supplier_milestone_events)
-- Vistas:   13
-- SPs:       2
-- Triggers: 50 (2 por tabla auditoría + 8 de negocio)
-- ============================================================================
