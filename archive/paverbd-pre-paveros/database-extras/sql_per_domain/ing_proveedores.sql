-- ============================================================================
-- ARCHIVO: ing_proveedores.sql
-- DOMINIO: Ingenieria Proveedores — Catalogo, KPIs, Auditorias Tecnicas
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS:
--   master.suppliers (maestro principal de proveedores)
--   master.suppliers_History (tabla historial temporal)
--   master.supplier_services (servicios ofertados por proveedores)
--   master.component_suppliers (relación componente ↔ proveedor)
--   master.component_price_history (historial inmutable de precios)
--   procurement.supplier_incidents (incidentes con proveedores)
--   procurement.supplier_ratings (evaluaciones periódicas)
--   procurement.vendor_references (referencias de proveedor)
--   supply.supplier_materials (materiales ofrecidos por proveedor)
--   supply.supplier_performance (KPIs mensuales)
--   supply.supply_risk_events (eventos de riesgo de suministro)
-- NOTA: Los SPs de supply_chain (sp_record_supplier_kpi, sp_calculate_eoq)
--       también aplican a este dominio (ver compras.sql para DDL completo).
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: CATÁLOGO MAESTRO DE PROVEEDORES — master.suppliers
-- ============================================================================

-- master.suppliers
--   Desc: Maestro global de proveedores del grupo. Referenciado por procurement,
--         supply, materials, quality y engineering.
--   Columnas clave:
--     id               UNIQUEIDENTIFIER NOT NULL PK  — UUID del proveedor
--     supplier_code    NVARCHAR(20) NOT NULL UNIQUE   — código interno Paver
--     name             NVARCHAR(200) NOT NULL          — razón social
--     tax_id           NVARCHAR(50) NULL               — CIF/NIF/VAT
--     country_code     CHAR(2) NOT NULL                — ISO 3166-1 alpha-2
--     address          NVARCHAR(500) NULL
--     city             NVARCHAR(100) NULL
--     postal_code      NVARCHAR(20) NULL
--     contact_email    NVARCHAR(200) NULL
--     contact_phone    NVARCHAR(50) NULL
--     payment_terms    NVARCHAR(50) NULL               -- '30d', '60d', 'immediate'
--     currency_code    CHAR(3) NOT NULL DEFAULT 'EUR'
--     status           NVARCHAR(20) NOT NULL DEFAULT 'active'
--                      CHECK IN ('active','inactive','suspended','blacklisted')
--     supplier_type    NVARCHAR(50) NULL               -- material, service, tooling, logistics
--     approved_at      DATETIME2 NULL                  -- fecha aprobación como proveedor homologado
--     approved_by      UNIQUEIDENTIFIER NULL FK → box00_adn.staff(id)
--     gdpr_dpa_signed  BIT NOT NULL DEFAULT 0          -- DPA GDPR firmado
--     gdpr_dpa_date    DATETIME2 NULL
--     is_active        BIT NOT NULL DEFAULT 1
--     company_id       TINYINT NOT NULL FK → box00_adn.companies(company_id)
--     created_at       DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
--     updated_at       DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
--
--   Tabla temporal (system-versioned): master.suppliers_History
--   Permite auditar cambios históricos en datos maestros del proveedor
--   con columnas SysStartTime / SysEndTime.
--
--   Triggers:
--     master.tr_suppliers_audit          — auditoría estándar
--     master.trg_audit_master_suppliers  — auditoría redundante (patrón trg_audit_)
--
--   Índices: UQ_suppliers_supplier_code, IX_suppliers_country_status,
--            IX_suppliers_status_active (filtrado: is_active = 1)

-- ============================================================================
-- SECCIÓN 2: SERVICIOS Y RELACIONES DE PROVEEDOR — master (subconjunto)
-- ============================================================================

-- master.supplier_services
--   Desc: Servicios específicos ofertados por el proveedor (mecanizado externo,
--         tratamiento térmico, recubrimiento, logística, etc.)
--   Columnas: id, supplier_id, service_type, description, price_eur,
--             lead_time_days, quality_certification, is_active, company_id
--   Relaciones: → master.suppliers(id) ON DELETE CASCADE
--   Auditoría: tr_supplier_services_audit / trg_audit_master_supplier_services

-- master.component_suppliers
--   Desc: Relación M:N entre componentes normalizados y proveedores que los suministran.
--         Permite comparar proveedores para un mismo componente.
--   Columnas: id, component_id, supplier_id, is_preferred, is_active,
--             lead_time_days, moq (minimum order quantity), unit_price_eur,
--             currency_code, last_price_update, company_id
--   Relaciones: → engineering.normalized_components(id), → master.suppliers(id)
--   Auditoría: tr_component_suppliers_audit / trg_audit_master_component_suppliers

-- master.component_price_history
--   Desc: Historial INMUTABLE de precios de componente por proveedor.
--         Cada cambio de precio genera un nuevo registro (period-based).
--         Permite auditoría de costes históricos en OTs.
--   Columnas: id, component_id, supplier_id, unit_price_eur, currency_code,
--             effective_from, effective_to, company_id
--   Trigger: master.TR_price_history_immutable
--             AFTER UPDATE/DELETE: bloquea cualquier modificación del historial.
--   Auditoría: tr_component_price_history_audit (solo registro de auditoría de
--              intentos de INSERT, ya que UPDATE/DELETE están bloqueados)

-- ============================================================================
-- SECCIÓN 3: INCIDENTES Y EVALUACIONES — procurement (subconjunto)
-- ============================================================================

-- procurement.supplier_incidents
--   Desc: Incidencias registradas con proveedores (calidad, entrega, servicio).
--         Base para el sistema de alertas y escalado de proveedores.
--   Columnas: id, supplier_id, incident_type, description, severity,
--             reported_by, reported_at, resolved_at, root_cause,
--             corrective_action, company_id
--   Tipos: quality_failure, delivery_delay, documentation_missing,
--          safety_incident, communication_failure, price_dispute, other
--   Severidades: low, medium, high, critical
--   Auditoría: tr_supplier_incidents_audit / trg_audit_procurement_supplier_incidents

-- procurement.supplier_ratings
--   Desc: Evaluaciones periódicas (normalmente trimestrales) de proveedores.
--         Se usa para el proceso de calificación y re-calificación de proveedores.
--   Columnas: id, supplier_id, evaluation_date, evaluation_period,
--             quality_score (0-100), delivery_score (0-100),
--             service_score (0-100), documentation_score (0-100),
--             overall_score (0-100), overall_rating (A/B/C/D),
--             evaluator_id, notes, company_id
--   Lógica: overall_score = 0.4*quality + 0.3*delivery + 0.2*service + 0.1*documentation
--           rating: A (≥90), B (75-89), C (60-74), D (<60)
--   Auditoría: tr_supplier_ratings_audit / trg_audit_procurement_supplier_ratings

-- procurement.vendor_references
--   Desc: Referencias técnicas y comerciales de proveedores (casos de uso
--         en otras empresas, certificaciones, homologaciones previas).
--   Columnas: id, supplier_id, reference_company, reference_contact,
--             reference_email, description, verified_at, verified_by, company_id
--   Auditoría: tr_vendor_references_audit / trg_audit_procurement_vendor_references

-- ============================================================================
-- SECCIÓN 4: KPIs Y RIESGO — supply (subconjunto)
-- ============================================================================

-- supply.supplier_materials
--   Desc: Materiales que un proveedor puede suministrar, con condiciones.
--         Permite análisis de alternativas de suministro (single source risk).
--   Columnas: id, supplier_id, material_id, material_grade, moq,
--             lead_time_days, is_preferred, unit_price_eur, company_id
--   Relaciones: → master.suppliers(id), → master.materials(id)
--   Auditoría: tr_supplier_materials_audit / trg_audit_supply_supplier_materials

-- supply.supplier_performance
--   Desc: KPIs mensuales calculados por proveedor.
--         Alimentado por sp_record_supplier_kpi (supply_chain schema).
--   Columnas: id, supplier_id, period_month (YYYYMM), otd_rate (On-Time-Delivery %),
--             quality_ppm (Parts Per Million defectuosos), response_time_h (horas),
--             delivery_compliance_pct, documentation_compliance_pct,
--             composite_score, company_id, calculated_at
--   Auditoría: tr_supplier_performance_audit / trg_audit_supply_supplier_performance

-- supply.supply_risk_events
--   Desc: Eventos de riesgo de suministro (geopolíticos, meteorológicos,
--         quiebras, disrupciones de cadena).
--   Columnas: id, supplier_id, material_id, risk_type, severity,
--             description, detected_at, expected_impact_days,
--             resolved_at, mitigation_action, company_id
--   Trigger: trg_supply_risk_events_updated_at (actualiza updated_at)
--   Auditoría: tr_supply_risk_events_audit / trg_audit_supply_supply_risk_events

-- ============================================================================
-- SECCIÓN 5: VISTAS RELACIONADAS CON PROVEEDORES
-- ============================================================================

-- supply.v_supplier_scorecard
--   Desc: Scorecard completo de proveedor: rating, KPIs últimos 12 meses,
--         incidents open, materials_supplied, overall_status.
--   Referencia: supplier_performance + supplier_ratings + supplier_incidents + suppliers

-- supply.v_risk_dashboard
--   Desc: Dashboard de riesgo de suministro.
--         Combina supply_risk_events activos + material_criticality + supplier_performance
--         para identificar proveedores/materiales en situación crítica.

-- procurement.v_contract_status
--   Filtrado a contratos de proveedores activos/expirados/próximos.

-- procurement.v_open_purchase_orders
--   OC abiertas con proveedor y tracking de entrega.

-- master.v_departments_by_company (referencia)
-- master.v_machine_specs (referencia — máquinas asignadas a proveedor de mantenimiento)

-- ============================================================================
-- SECCIÓN 6: SPs RELEVANTES PARA GESTIÓN DE PROVEEDORES
-- ============================================================================

-- supply_chain.sp_record_supplier_kpi(@supplier_id, @period_month, @kpi_json)
--   Registra KPIs mensuales calculados desde datos de OC, recepciones e incidentes.
--   Actualiza supply.supplier_performance.

-- supply_chain.sp_create_purchase_order(@supplier_id, @lines_json, @company_id)
--   Crea OC al proveedor respetando contrato marco si existe.

-- supply.sp_generate_stock_alerts(@threshold_days)
--   Genera alertas cuando el stock de materiales de un proveedor cae por debajo
--   del umbral considerando lead_time_days del proveedor.

-- ============================================================================
-- SECCIÓN 7: AUDITORÍAS TÉCNICAS DE PROVEEDORES (gap17 / gap13)
-- ============================================================================
-- El módulo de auditorías técnicas de proveedores está parcialmente implementado
-- en procurement.supplier_ratings (evaluaciones periódicas) y
-- procurement.supplier_incidents (no conformidades).
-- La auditoría VDA 6.3 de proveedor está documentada en:
--   quality.vda_process_elements (elementos de proceso evaluados)
--   quality.vda65_product_audits / quality.vda65_audit_items (auditorías producto)
-- Recomendación: migración futura V250+ — tabla procurement.supplier_audits
-- con items checklist VDA 6.3 / ISO 9001 y scoring automatizado.

-- ============================================================================
-- SECCIÓN 8: POLÍTICA RLS DE PROVEEDORES
-- ============================================================================
-- master.suppliers y tablas derivadas están protegidas por la política RLS
-- rls_company_isolation del esquema master/rls.
-- SESSION_CONTEXT(N'company_id') TINYINT → filtra por company_id.
-- Excepción: proveedores compartidos (company_id = 0 o NULL) son visibles
-- para todas las empresas del grupo.

-- ============================================================================
-- SECCIÓN 9: MIGRACIONES ORIGEN
-- ============================================================================
-- V113  — 113_unify_fk_types.sql              (unificación tipos FK)
-- V114  — 114_audit_findings_i06_i07.sql      (audit hallazgos proveedor)
-- V117  — 117_v64_exact_coding_live_cost.sql  (historial precios)
-- V127  — 127_supplier_contracts.sql          (contratos marco)
-- V133  — 133_longevity_hardening.sql         (hardening)
-- V217  — migration_217_suppliers_compliance.sql (compliance proveedores)
-- V255  — 255_gap13_supply_chain.sql           (supply chain + KPIs)
-- V259  — 259_gap17_knowledge_management.sql   (knowledge management proveedor)

-- ============================================================================
-- RESUMEN DEL DOMINIO ing_proveedores
-- ============================================================================
-- Tablas:   12 (master subconjunto: 5, procurement subconjunto: 3, supply subconjunto: 3,
--               más suppliers_History tabla temporal)
-- Vistas:    3 (supply.v_supplier_scorecard, supply.v_risk_dashboard,
--               procurement.v_contract_status — directamente relevantes)
-- SPs:       3 (supply_chain.sp_record_supplier_kpi, sp_create_purchase_order,
--               supply.sp_generate_stock_alerts)
-- Triggers: ~25 (auditoría: 2 por tabla × 11 tablas + TR_price_history_immutable
--               + trg_supply_risk_events_updated_at)
-- ============================================================================
