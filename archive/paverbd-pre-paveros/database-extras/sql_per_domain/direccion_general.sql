-- ============================================================================
-- ARCHIVO: direccion_general.sql
-- DOMINIO: Dirección General — KPIs estratégicos cross-departamento,
--          Gobernanza, Master Data Management (MDM), Dashboards ejecutivos,
--          OEE consolidado, Engine Dashboard, AI Activity overview
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
--
-- A diferencia de otros archivos departamentales, este NO se ata a un único schema:
-- agrupa las VISTAS y dashboards que la Dirección consume para tomar decisiones.
-- Cierra obsesiones de los expertos:
--   #16 Business Analyst KPIs — Relevancia del Dato
--   #21 Analista Financiero ROI — Desperdicio de Recursos
--   #42 Industria 5.0 — Sinergia Hombre-Máquina (visión holding)
-- ============================================================================
-- ESQUEMAS CUBIERTOS (transversales): mdm, dome_core, oee, financial, ai, box00_adn
-- Generado: 2026-05-11
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: MDM — Master Data Management (3 vistas + 2 funciones + 1 SP)
-- ============================================================================

-- Fuente única de verdad para entidades estratégicas del grupo.

-- mdm.v_companies              — Vista canónica empresas (4 empresas: Grupo + 3 ops)
-- mdm.v_companies_active       — Solo empresas activas (frontend usa SIEMPRE esta)
-- mdm.v_companies_hierarchical — Jerarquía Group → Subsidiaries
-- mdm.fn_company_by_tax_id     — Lookup por NIF/CIF (validación entrada)
-- mdm.fn_company_by_name       — Lookup fuzzy por nombre (importaciones)
-- mdm.sp_validate_company_id   — Valida UUID empresa (defensivo)

-- ============================================================================
-- SECCION 2: GOBERNANZA — Cúpula Cuántica (dome_core)
-- ============================================================================

-- dome_core.system_state       — Estado del sistema (IMPLEMENTACION / SIMULACION / REAL)
--                                Solo L5 puede cambiar.
-- dome_core.cupula_scopes      — Cúpula polimórfica (cada empresa/departamento la tiene)
-- dome_core.cupula_audit_log   — Registro gobernanza
-- dome_core.simulation_scenarios — Motor what-if con datos sombra
-- dome_core.shadow_*           — Shadow tables (simulación local sin afectar real)
-- dome_core.v_5s_health        — Salud 5S por planta/área
-- dome_core.v_ai_inbox         — Inbox IA agregado (decisiones pendientes humanas)
-- dome_core.v_automation_dashboard — Estado automatizaciones globales
-- dome_core.v_engine_dashboard — Motor productivo dashboard ejecutivo

-- ============================================================================
-- SECCION 3: DASHBOARDS EJECUTIVOS (Cross-departamento)
-- ============================================================================

-- ── Visión Holding (Grupo Páver) ───────────────────────────────────────────
-- dashboards_v243.* (router) usa estas vistas:
-- - mdm.v_companies_hierarchical            — Estructura grupo
-- - financial.v_controller_summary          — Resumen financiero consolidado
-- - financial.v_revenue_by_customer         — Ingresos top clientes
-- - financial.v_budget_vs_actual            — Ejecución presupuestaria

-- ── OEE Consolidado ────────────────────────────────────────────────────────
-- oee.v_oee_summary             — OEE consolidado por máquina/línea/empresa
-- oee.v_downtime_analysis       — Análisis paradas (RC1-RC8 Pareto)

-- ── KPIs Personas ──────────────────────────────────────────────────────────
-- rrhh.v_chr_por_grupo          — Coste hora real por grupo empresarial
-- rrhh.v_pgo_ranking            — Ranking PGO cross-empresa
-- rrhh.v_safety_dashboard       — Indicadores seguridad laboral
-- box00_adn.v_staff_directory   — Directorio empleados (cross-company para L5)
-- box00_adn.v_department_relations — Relaciones internas departamento

-- ── IA Operativa (cómo está siendo usada IA) ───────────────────────────────
-- ai.v_ai_activity_dashboard    — Volumen consultas IA, % éxito
-- ai.v_ai_learning_loop         — Learning loop activo (mejora continua)
-- ai.v_ai_learning_maturity     — Madurez modelos
-- ai.v_ai_proposal_dashboard    — Propuestas IA pendientes revisión humana (HITL)
-- ai.v_norm_alerts_active       — Alertas normativas que IA detecta
-- ai.v_vision_recent            — Inspecciones visión IA recientes
-- ai.v_sql_sandbox_pending      — Queries SQL sandbox pendiente aprobación
-- ai.v_m365_connected_users     — Usuarios M365 Copilot conectados

-- ── Sostenibilidad (visión grupo) ──────────────────────────────────────────
-- sustainability.v_esg_scorecard         — Score ESG agregado
-- sustainability.v_monthly_carbon_summary — Huella CO2 mensual grupo
-- sustainability.v_shift_carbon_footprint — Granularidad operativa

-- ── Compliance ─────────────────────────────────────────────────────────────
-- compliance.v_compliance_dashboard — Estado compliance consolidado
-- compliance.v_compliance_status    — Por estándar (IATF/ISO9001/ISO27001/...)
-- compliance.v_audit_calendar       — Calendario auditorías

-- ============================================================================
-- SECCION 4: GDPR-SAFE Views (Dirección NO debería ver PII innecesaria)
-- ============================================================================

-- box00_adn.v_staff_gdpr_safe   — Staff con PII enmascarado
-- knowledge.v_public_suggestion_wall — Sugerencias anonimizadas (ya en RRHH también)

-- ============================================================================
-- SECCION 5: KPIs OPERATIVOS CONSOLIDADOS (recomendado para Daily Direction)
-- ============================================================================

-- Para crear un "Direction Daily Cockpit", la SQL mínima viable:

/*
SELECT
    (SELECT COUNT(*) FROM engineering.dies WHERE status='active' AND is_active=1) AS troqueles_activos,
    (SELECT COUNT(*) FROM maintenance.manufacturing_orders WHERE status='en_proceso') AS ofs_curso,
    (SELECT COUNT(*) FROM maintenance.work_orders WHERE status NOT IN ('completed','cancelled')) AS ots_abiertas,
    (SELECT COUNT(*) FROM master.machines WHERE status='active') AS maquinas_activas,
    (SELECT CAST(AVG(oee_pct) AS DECIMAL(5,2)) FROM maintenance.oee_snapshots WHERE snapshot_date >= DATEADD(day,-7,GETDATE())) AS oee_7d,
    (SELECT COUNT(*) FROM compliance.audit_findings WHERE status='open') AS findings_abiertos,
    (SELECT COUNT(*) FROM commercial.opportunities WHERE stage IN ('qualified','proposal')) AS pipeline_comercial;
*/

-- ============================================================================
-- SECCION 6: MIGRACIONES ORIGEN
-- ============================================================================

-- V200 row_level_security      — RLS para que L5 vea cross-company
-- V243 dashboards_v243         — Backend endpoints dashboard fractal
-- V253 gap11_oee_analytics     — oee.v_oee_summary, v_downtime_analysis
-- V267 mdm_companies_canonical — mdm.* (V267 actual sprint)

-- ============================================================================
-- SECCION 7: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ✅ #16 Business Analyst Relevancia    — 28 vistas analíticas cross-departamento
-- ⚠️ #21 Analista Financiero ROI         — Vistas financieras OK, FALTA dashboard adoption
-- ⚠️ #42 Industria 5.0 Sinergia          — Tablas BD listas, FALTA UX que potencie humano

-- GAPS pendientes (acción humana):
-- - Daily standup ejecutivo con cockpit definido
-- - KPIs estratégicos definidos formalmente por dirección
-- - Cadencia revisión: semanal/mensual/trimestral
-- - Decisiones tomadas registradas en knowledge.acta_decisions

PRINT '=== direccion_general.sql cargado — inventario consolidado ===';
GO
