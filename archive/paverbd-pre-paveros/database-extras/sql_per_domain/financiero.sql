-- ============================================================================
-- ARCHIVO: financiero.sql
-- DOMINIO: Financiero — Contabilidad PGC 2007, Fiscal, Bancos, Analítica Financiera,
--          Facturación interna, Rentabilidad proyecto, Controller, Budget variance
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Cierra obsesiones de los expertos:
--   #21 Analista Financiero ROI — Desperdicio de Recursos
--   #16 Business Analyst KPIs — Relevancia del Dato
--   #40 ISO 55001 Activos — TCO Total
-- ============================================================================
-- ESQUEMAS CUBIERTOS: accounting, fiscal, banking, financial, financial_analytics
-- Generado: 2026-05-11
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: ACCOUNTING (PGC 2007) — Plan Contable Español
-- ============================================================================

-- accounting.plan_cuentas
--   Plan General Contable 2007 (PGC). Cuentas 9-niveles.
--   Genérico: 1-Financiación básica, 2-Inmovilizado, 3-Existencias,
--   4-Acreedores/Deudores, 5-Cuentas financieras, 6-Compras/Gastos,
--   7-Ventas/Ingresos, 8-Gastos imputados a Patrimonio Neto,
--   9-Ingresos imputados a Patrimonio Neto.

-- accounting.asiento
--   Asientos contables (libro diario). Cada asiento tiene N apuntes que cuadran (debe=haber).
--   Origen: V050 PGC 2007 accounting schema.

-- ============================================================================
-- SECCION 2: FISCAL — Modelos AEAT
-- ============================================================================

-- fiscal.modelo_303
--   Modelo 303 IVA trimestral. Auto-generado desde commercial.invoices.
--   Validación: cuadre con asientos 472 (IVA repercutido) y 477 (IVA soportado).

-- ============================================================================
-- SECCION 3: BANKING — Cuentas Bancarias
-- ============================================================================

-- banking.cuenta_bancaria
--   Cuentas corporativas (IBAN, BIC, banco). Tabla central para pagos/cobros.
--   Encriptado: numero_iban_encrypted (AES-256, ver dome_sec.encryption_keys).

-- ============================================================================
-- SECCION 4: FINANCIAL — Cuentas a cobrar, pagos, rentabilidad
-- ============================================================================

-- financial.invoice_lines
--   Líneas detalle de facturas (commercial.invoices). Permite analítica por línea.

-- financial.payments
--   Pagos realizados (entrantes y salientes). Vincula con commercial.payment_entries.

-- financial.project_profitability
--   Rentabilidad por proyecto/diseño/troquel. Coste real vs estimado.
--   Fórmula: ingreso_facturado - (mat + mano_obra + maquina + indirectos)

-- financial.project_risk_scenarios
--   Escenarios de riesgo what-if (subida acero, cambio EUR/USD).

-- ── VISTAS FINANCIERAS ─────────────────────────────────────────────────────
-- financial.v_accounts_receivable     — Cuentas pendientes de cobro (aging)
-- financial.v_budget_vs_actual        — Presupuesto vs ejecución real
-- financial.v_controller_summary      — Resumen ejecutivo para Controller
-- financial.v_die_profitability       — Rentabilidad por troquel
-- financial.v_project_margin          — Margen bruto/neto por proyecto
-- financial.v_revenue_by_customer     — Ingresos por cliente (top 20)
-- financial.v_staff_cost_detail       — Coste detallado personal (consume rrhh.gct_personal)

-- ============================================================================
-- SECCION 5: FINANCIAL_ANALYTICS — Variance & KPIs
-- ============================================================================

-- financial_analytics.budget_variance
--   Desviaciones presupuesto vs real, por linea presupuestaria. Refresh mensual.

-- financial_analytics.cost_analysis
--   Análisis costes por categoría (material, energía, RRHH, indirectos).

-- financial_analytics.sp_analyze_budget_variance
--   SP que recalcula budget_variance al cierre mensual. Llamar desde scheduler.

-- ============================================================================
-- SECCION 6: ENLACES CRUZADOS
-- ============================================================================

-- commercial.invoices           → financial.invoice_lines (1:N)
-- commercial.internal_invoices  → financial.payments (relacionado por invoice_id)
-- commercial.payment_entries    → financial.payments (mismo dato, vista distinta)
-- engineering.dies              → financial.project_profitability.die_id
-- engineering.design_projects   → financial.project_profitability.project_id
-- rrhh.gct_personal             → financial.v_staff_cost_detail (vía join salarios)
-- box00_adn.companies           → todas las tablas via company_id (RLS)

-- ============================================================================
-- SECCION 7: MIGRACIONES ORIGEN
-- ============================================================================

-- V050 050_pgc2007_accounting_schema.sql   — accounting.plan_cuentas, asiento
-- V051 051_pgc2007_fiscal_schema.sql       — fiscal.modelo_303
-- V052 052_pgc2007_banking_schema.sql      — banking.cuenta_bancaria
-- V117 117_v64_exact_coding_live_cost.sql  — Live cost integration con commercial
-- V122 122_payment_tracking.sql            — financial.payments
-- V257 257_gap15_financial_analytics.sql   — financial_analytics + cost_analysis

-- ============================================================================
-- SECCION 8: SEGURIDAD Y CONTROL DE ACCESO
-- ============================================================================

-- RLS aplicado en TODAS las tablas via company_id + SESSION_CONTEXT('company_id').
-- Niveles:
--   L1-L3: NO acceso (financiero restringido)
--   L4 Gerente: ve su empresa
--   L5 Soberano: ve cross-company (Controller, Auditor)

-- Encriptación PII:
-- - banking.cuenta_bancaria.iban_encrypted (AES-256)
-- - financial.payments.beneficiary_iban_encrypted (AES-256)
-- - financial.v_staff_cost_detail enmascara salarios si user.security_level < 5

-- ============================================================================
-- SECCION 9: TRIGGERS Y AUDITORÍA
-- ============================================================================

-- Cada tabla tiene trigger AUDIT a dome_legal.audit_trail.
-- accounting.asiento adicionalmente: trigger que valida cuadre debe=haber (genera
-- maintenance.quality_flags si discrepancia >0.01€).

-- ============================================================================
-- SECCION 10: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ⚠️ #21 Analista Financiero ROI         — Parcial: v_controller_summary existe,
--                                          FALTA dashboard feature_usage analytics
-- ✅ #16 Business Analyst KPIs            — Cubierto: 8 vistas analíticas
-- ⚠️ #40 ISO 55001 Activos TCO            — Parcial: project_profitability incluye TCO,
--                                          FALTA depreciación automática de inmovilizado

-- GAPS pendientes:
-- - Modelo 347 AEAT (operaciones >3.005€ anuales por cliente)
-- - Modelo 390 IVA resumen anual
-- - Conciliación bancaria automática vía PSD2 (requiere proveedor agregador)
-- - Reporte EINF (Estado de Información No Financiera) ESG

PRINT '=== financiero.sql cargado — inventario completo ===';
GO
