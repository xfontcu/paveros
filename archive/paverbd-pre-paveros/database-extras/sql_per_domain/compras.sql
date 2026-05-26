-- ============================================================================
-- ARCHIVO: compras.sql
-- DOMINIO: Compras — Proveedores, OC, Subcontratación, Supply Chain
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS:
--   procurement  (gap13: purchasing / compras)
--   supply       (gap13: supply chain / gestión de riesgo de suministro)
--   supply_chain (gap13: SPs de optimización EOQ y KPIs de proveedor)
--   master.suppliers, master.supplier_services  (catálogo maestro proveedores)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — schema: procurement (17 tablas)
-- ============================================================================

-- procurement.contract_price_list
--   Columnas clave: id, framework_contract_id, component_id, unit_price_eur,
--                   currency_code, valid_from, valid_to, company_id
--   Auditoría: tr_contract_price_list_audit, trg_audit_procurement_contract_price_list

-- procurement.framework_contracts
--   Columnas clave: id, supplier_id, contract_number, start_date, end_date,
--                   status, max_value_eur, signed_by, company_id
--   Auditoría: tr_framework_contracts_audit, trg_audit_procurement_framework_contracts

-- procurement.goods_receipt_lines
--   Columnas clave: id, goods_receipt_id, purchase_order_line_id, received_qty,
--                   accepted_qty, rejected_qty, unit_price_eur, company_id
--   Auditoría: tr_goods_receipt_lines_audit, trg_audit_procurement_goods_receipt_lines

-- procurement.goods_receipts
--   Columnas clave: id, purchase_order_id, receipt_number, receipt_date,
--                   warehouse_location, received_by, company_id, created_at
--   Auditoría: tr_goods_receipts_audit, trg_audit_procurement_goods_receipts

-- procurement.material_substitutions
--   Columnas clave: id, original_material_id, substitute_material_id,
--                   approved_by, approved_at, scope, company_id
--   Auditoría: tr_material_substitutions_audit, trg_audit_procurement_material_substitutions

-- procurement.price_revision_formulas
--   Columnas clave: id, formula_name, base_index, index_weight, frequency,
--                   last_applied_at, company_id
--   Auditoría: tr_price_revision_formulas_audit, trg_audit_procurement_price_revision_formulas

-- procurement.purchase_order_lines
--   Columnas clave: id, purchase_order_id, component_id, quantity_ordered,
--                   quantity_received, unit_price_eur, delivery_date, company_id
--   Auditoría: tr_purchase_order_lines_audit, trg_audit_procurement_purchase_order_lines

-- procurement.purchase_orders
--   Columnas clave: id, supplier_id, order_number, order_date, expected_delivery,
--                   status, total_eur, approved_by, company_id, created_at
--   Auditoría: tr_purchase_orders_audit, trg_audit_procurement_purchase_orders

-- procurement.purchase_requisitions
--   Columnas clave: id, requested_by, department_id, urgency, status,
--                   approved_by, approved_at, company_id, created_at
--   Auditoría: tr_purchase_requisitions_audit, trg_audit_procurement_purchase_requisitions

-- procurement.requisition_lines
--   Columnas clave: id, requisition_id, component_id, quantity_requested,
--                   estimated_unit_price_eur, notes, company_id
--   Auditoría: tr_requisition_lines_audit, trg_audit_procurement_requisition_lines

-- procurement.subcontract_certificates
--   Columnas clave: id, subcontract_order_id, certificate_type, issued_by,
--                   issued_date, file_path, company_id
--   Auditoría: tr_subcontract_certificates_audit, trg_audit_procurement_subcontract_certificates

-- procurement.subcontract_orders
--   Columnas clave: id, supplier_id, client_order_id, scope_description,
--                   start_date, end_date, status, agreed_price_eur, company_id
--   Auditoría: tr_subcontract_orders_audit, trg_audit_procurement_subcontract_orders

-- procurement.subcontract_shipments
--   Columnas clave: id, subcontract_order_id, shipment_date, qty_shipped,
--                   carrier, tracking_number, company_id
--   Auditoría: tr_subcontract_shipments_audit, trg_audit_procurement_subcontract_shipments

-- procurement.supplier_incidents
--   Columnas clave: id, supplier_id, incident_type, description, severity,
--                   reported_at, resolved_at, company_id
--   Auditoría: tr_supplier_incidents_audit, trg_audit_procurement_supplier_incidents

-- procurement.supplier_ratings
--   Columnas clave: id, supplier_id, evaluation_date, quality_score,
--                   delivery_score, service_score, overall_score, evaluator_id, company_id
--   Auditoría: tr_supplier_ratings_audit, trg_audit_procurement_supplier_ratings

-- procurement.vendor_references
--   Columnas clave: id, supplier_id, reference_company, reference_contact,
--                   description, verified_at, company_id
--   Auditoría: tr_vendor_references_audit, trg_audit_procurement_vendor_references

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — schema: procurement (4 vistas)
-- ============================================================================

-- procurement.v_contract_status      — estado de contratos marco (activos/expirados/próximos)
-- procurement.v_open_purchase_orders  — OC abiertas con tracking de recepción pendiente
-- procurement.v_pending_receipts      — líneas de recepción pendientes por OC
-- procurement.v_subcontract_tracking  — seguimiento de órdenes de subcontratación

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE TABLAS — schema: supply (5 tablas)
-- ============================================================================

-- supply.coil_fractions
--   Columnas clave: id, coil_id, fraction_number, weight_kg, used_in_entity_type,
--                   used_in_entity_id, company_id
--   Auditoría: tr_coil_fractions_audit, trg_audit_supply_coil_fractions

-- supply.material_criticality
--   Columnas clave: id, material_id, criticality_level, lead_time_days,
--                   single_source_risk, company_id
--   Auditoría: tr_material_criticality_audit, trg_audit_supply_material_criticality

-- supply.supplier_materials
--   Columnas clave: id, supplier_id, material_id, lead_time_days, moq,
--                   unit_price_eur, is_preferred, company_id
--   Auditoría: tr_supplier_materials_audit, trg_audit_supply_supplier_materials

-- supply.supplier_performance
--   Columnas clave: id, supplier_id, period_month, otd_rate, quality_ppm,
--                   response_time_h, company_id, calculated_at
--   Auditoría: tr_supplier_performance_audit, trg_audit_supply_supplier_performance

-- supply.supply_risk_events
--   Columnas clave: id, supplier_id, material_id, risk_type, severity,
--                   detected_at, resolved_at, mitigation_action, company_id
--   Auditoría: tr_supply_risk_events_audit + trg_supply_risk_events_updated_at

-- VISTAS supply (2):
--   supply.v_risk_dashboard        — dashboard de riesgo de suministro
--   supply.v_supplier_scorecard    — scorecard KPIs por proveedor

-- SPs supply (1):
--   supply.sp_generate_stock_alerts(@threshold_days) — genera alertas de stock bajo
--                                                       considerando lead times y criticidad

-- ============================================================================
-- SECCIÓN 4: INVENTARIO — schema: supply_chain (3 SPs, 0 tablas)
-- ============================================================================

-- supply_chain.sp_calculate_eoq(@material_id, @annual_demand, @order_cost, @holding_rate)
--   Desc: Calcula EOQ (Economic Order Quantity) considerando lead time y
--         variabilidad de demanda.

-- supply_chain.sp_create_purchase_order(@supplier_id, @lines_json, @company_id)
--   Desc: Crea una OC completa desde JSON de líneas, aplica contrato marco si existe,
--         y encola notificación al proveedor vía nexus.

-- supply_chain.sp_record_supplier_kpi(@supplier_id, @period_month, @kpi_json)
--   Desc: Registra KPIs mensuales de proveedor (OTD, PPM calidad, tiempo respuesta)
--         y actualiza supply.supplier_performance.

-- ============================================================================
-- SECCIÓN 5: MAESTRO DE PROVEEDORES — schema: master (subconjunto)
-- ============================================================================

-- master.suppliers (30 tablas total en master; subconjunto compras):
--   Columnas clave: id UNIQUEIDENTIFIER PK, supplier_code, name, tax_id,
--                   country_code, payment_terms, currency_code, status,
--                   company_id, created_at, updated_at
--   Tabla temporal: master.suppliers_History (system-versioned)
--   Triggers: master.tr_suppliers_audit, master.trg_audit_master_suppliers

-- master.supplier_services:
--   Columnas clave: id, supplier_id, service_type, description, price_eur, company_id
--   Auditoría: master.tr_supplier_services_audit, master.trg_audit_master_supplier_services

-- master.component_price_history:
--   Columnas clave: id, component_id, supplier_id, unit_price_eur, effective_from,
--                   effective_to, company_id
--   Trigger: master.TR_price_history_immutable (inmutabilidad del historial)
--   Auditoría: master.tr_component_price_history_audit

-- master.component_suppliers:
--   Columnas clave: id, component_id, supplier_id, is_preferred, lead_time_days,
--                   moq, unit_price_eur, company_id
--   Auditoría: master.tr_component_suppliers_audit, master.trg_audit_master_component_suppliers

-- ============================================================================
-- SECCIÓN 6: TRIGGERS TOTALES EN ESTE DOMINIO
-- ============================================================================
-- procurement: 32 triggers (2 por cada una de las 16 tablas = 32 auditoría)
-- supply:       6 triggers (2 auditoría/tabla × 5 + trg_supply_risk_events_updated_at)
-- master subconjunto: TR_price_history_immutable + 4 auditoría = 5
-- TOTAL DOMINIO: ~43 triggers

-- ============================================================================
-- SECCIÓN 7: MIGRACIONES ORIGEN
-- ============================================================================
-- V050  — 050_pgc2007_accounting_schema.sql (base contable, referenciada)
-- V108  — 108_subcontracting_module.sql (subcontract_orders, subcontract_shipments)
-- V117  — 117_v64_exact_coding_live_cost.sql (price_revision_formulas)
-- V127  — 127_supplier_contracts.sql (framework_contracts, contract_price_list)
-- V255  — 255_gap13_supply_chain.sql (supply_chain SPs, supply schema)
-- V255b — 255_gap13_supply_chain_optimization.sql (EOQ optimizer)

-- ============================================================================
-- SECCIÓN 8: CONSULTA DE VERIFICACIÓN
-- ============================================================================
/*
SELECT s.name AS esquema, o.name AS objeto, o.type_desc
FROM sys.objects o
INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name IN ('procurement','supply','supply_chain')
  AND o.type IN ('U','V','P','FN','IF','TF','TR')
ORDER BY s.name, o.type, o.name;
*/

-- ============================================================================
-- RESUMEN DEL DOMINIO compras
-- ============================================================================
-- Tablas:   17 (procurement) + 5 (supply) + 4 master subconjunto = 26
-- Vistas:    4 (procurement) + 2 (supply) = 6
-- SPs:       0 (procurement) + 1 (supply) + 3 (supply_chain) = 4
-- Triggers: 32 (procurement) + 6 (supply) + 5 (master subconjunto) = ~43
-- ============================================================================
