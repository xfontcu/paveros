-- ============================================================================
-- ARCHIVO: sostenibilidad.sql
-- DOMINIO: Sostenibilidad Industrial — ESG, Huella Carbono, Energía, Agua,
--          Residuos, GRI Reporting, ISO 50001/14001, Objetivos sostenibilidad
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Cierra obsesiones de los expertos:
--   #17 Sostenibilidad Industrial — Generosidad Intergeneracional (2075)
--   #40 ISO 55001 Activos — TCO Total (energía + desgaste)
-- ============================================================================
-- ESQUEMAS CUBIERTOS: sustainability
-- Generado: 2026-05-11
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: SUSTAINABILITY — ESG completo (11 tablas + 3 vistas)
-- ============================================================================

-- ── Energía ─────────────────────────────────────────────────────────────────
-- sustainability.energy_readings      — Lecturas energía (kWh) por máquina/turno
--                                       Requiere sensores energía instalados (hardware pendiente)
-- sustainability.consumption_records  — Consumo agregado (electricidad, gas, agua)

-- ── Huella de Carbono ──────────────────────────────────────────────────────
-- sustainability.emission_factors     — Factores emisión por tipo energía/material
--                                       (kgCO2e por kWh, por kg material...)
-- sustainability.product_carbon_footprint — PCF por producto (Scope 1+2+3)
-- sustainability.carbon_targets       — Objetivos reducción CO2 (corto/medio/largo plazo)

-- ── Agua y Residuos ────────────────────────────────────────────────────────
-- sustainability.water_consumption    — Consumo agua m³ por proceso/línea
-- sustainability.waste_records        — Residuos generados (peligrosos/no peligrosos)
--                                       LER codes (Lista Europea Residuos)

-- ── GRI Reporting (Global Reporting Initiative) ────────────────────────────
-- sustainability.gri_reports          — Reportes ESG anuales GRI Standards
-- sustainability.gri_disclosures      — Divulgaciones GRI por estándar (200-400 series)

-- ── ESG Suppliers (cadena suministro) ──────────────────────────────────────
-- sustainability.supplier_esg_scores  — Scoring ESG proveedores (incentiva mejora)

-- ── Objetivos sostenibilidad ───────────────────────────────────────────────
-- sustainability.sustainability_targets — Targets SBTi alineados (Science Based Targets)

-- ── Vistas ─────────────────────────────────────────────────────────────────
-- sustainability.v_esg_scorecard          — Scorecard ESG consolidado
-- sustainability.v_monthly_carbon_summary — Resumen huella carbono mensual
-- sustainability.v_shift_carbon_footprint — Footprint por turno (granularidad operativa)

-- ============================================================================
-- SECCION 2: ENLACES CRUZADOS
-- ============================================================================

-- master.machines                    ↔ sustainability.energy_readings
-- master.materials                   ↔ sustainability.product_carbon_footprint
-- master.suppliers                   ↔ sustainability.supplier_esg_scores
-- maintenance.manufacturing_orders   ↔ sustainability.product_carbon_footprint (PCF por OF)
-- production.operator_machine_sessions ↔ sustainability.v_shift_carbon_footprint
-- compliance.environment_records     ↔ sustainability.waste_records (cumplimiento ISO 14001)

-- ============================================================================
-- SECCION 3: MIGRACIONES ORIGEN
-- ============================================================================

-- (sustainability sin migración numerada explícita — schema heredado V100+)
-- Tablas creadas progresivamente con GAPs específicos (ESG, GRI)

-- ============================================================================
-- SECCION 4: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ✅ #17 Sostenibilidad Generosidad Intergeneracional — Estructura BD completa
-- ⚠️ #40 ISO 55001 TCO                                 — Energy tracking listo pero...
--
-- BLOQUEANTES (todos requieren hardware):
-- - Sensores energía Schneider M5560 por línea (~15K€)
-- - Sensores agua caudal en muelles
-- - Báscula residuos peligrosos calibrada
-- - Sistema EMS (Energy Management System) integrado

-- ============================================================================
-- SECCION 5: REPORTES OBLIGATORIOS (regulatorios)
-- ============================================================================

-- - EINF (Estado Información No Financiera) — Ley 11/2018 transposición Dir 2014/95/UE
--   ⚠️ Páver/Fontime/Relem >250 empleados → OBLIGATORIO
-- - CSRD (Corporate Sustainability Reporting Directive) — desde 2024
-- - SFDR (Sustainable Finance Disclosure Regulation) — si vendemos a financiados PIIE
-- - CBAM (Carbon Border Adjustment) — desde 2026 si exportamos UE

-- GAPS pendientes (acción humana):
-- - DPO Sostenibilidad designado (puede ser mismo que DPO GDPR)
-- - Verificación externa GHG (Verificador acreditado ISO 14064)
-- - Plan acción reducción 4.2% anual (alineado Paris Agreement)

PRINT '=== sostenibilidad.sql cargado — inventario completo ===';
GO
