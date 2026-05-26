-- ============================================================================
-- ARCHIVO: calidad.sql
-- DOMINIO: Calidad — SPC, NC, 8D, AQL, Gates, Vision, Lotes de Material
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS:
--   quality    (SPC, NC/8D, PPAP, AMFE, AQL, vision, gates, homologación)
--   materials  (lotes de material — gap14 + trazabilidad V228)
-- OBJETOS NUEVOS V228 EN ESTE DOMINIO:
--   materials.material_lots (NUEVA TABLA)
--   materials.material_lot_consumption (NUEVA TABLA)
--   materials.v_lots_traceability (NUEVA VISTA)
--   materials.trg_mlc_descuenta_stock (NUEVO TRIGGER)
--   materials.fn_rls_material_lots_company (NUEVA FUNCIÓN RLS)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — schema: quality (48 tablas)
-- ============================================================================

-- quality.amfe_documents       — documentos AMFE (Análisis Modal de Fallos y Efectos)
-- quality.amfe_lines           — líneas de AMFE (función, modo fallo, efecto, causa, S/O/D)
-- quality.aql_inspections      — inspecciones por muestreo AQL (ISO 2859)
-- quality.capability_studies   — estudios de capacidad de proceso (Cp, Cpk, Pp, Ppk)
-- quality.certificates         — certificados de calidad (material, calibración, etc.)
-- quality.cmm_feature_mapping  — mapeo de características CMM a tolerancias
-- quality.containment_actions  — acciones de contención ante NC crítica
-- quality.control_measurements — mediciones del plan de control
-- quality.control_plan_characteristics — características del plan de control
-- quality.control_plan_headers — cabeceras del plan de control
-- quality.control_plan_items   — ítems del plan de control
-- quality.control_plans        — planes de control (por referencia/proceso)
-- quality.corrective_actions   — acciones correctoras CAPA
-- quality.critical_characteristics — características críticas / especiales
-- quality.customer_claims      — reclamaciones de cliente (externas)
-- quality.customer_satisfaction — encuestas de satisfacción de cliente
-- quality.customer_specific_requirements — requisitos específicos de cliente (CSR)
-- quality.die_quality_incidents — incidencias de calidad en herramienta
-- quality.dimensional_measurements — mediciones dimensionales (CMM, manual)
-- quality.dimensional_reports  — informes dimensionales (IPAI, run@rate)
-- quality.document_chain       — cadena de documentos asociados (PPAP, NC, 8D)
-- quality.document_type_definitions — definición de tipos de documentos QMS
-- quality.eight_d_workflow     — flujo de trabajo 8D (resolución de problemas)
-- quality.fmea_headers         — cabeceras FMEA
-- quality.fmea_items           — ítems FMEA (diseño/proceso)
-- quality.gate_definitions     — definición de gates de calidad en producción
-- quality.homologation_checklists — checklists de homologación de herramienta/proceso
-- quality.homologation_items   — ítems de checklist de homologación
-- quality.homologation_template_items — plantillas de homologación
-- quality.incoming_inspections — inspecciones de entrada (recepción proveedor)
-- quality.incoming_parameters  — parámetros a inspeccionar en recepción
-- quality.lab_accreditations   — acreditaciones del laboratorio de medición
-- quality.lab_test_methods     — métodos de ensayo del laboratorio
-- quality.lot_certificates     — certificados de lote (3.1, material, ensayo)
-- quality.msa_studies          — estudios MSA (Gage R&R, linealidad, sesgo)
-- quality.non_conformances     — no conformidades internas
-- quality.non_conformities     — no conformidades (también externas/proveedor)
-- quality.ppap_elements        — elementos PPAP (18 elementos AIAG)
-- quality.ppap_spc_evidence    — evidencia SPC para PPAP
-- quality.ppap_submissions     — entregas PPAP al cliente
-- quality.problem_reports_8d   — informes de resolución 8D
-- quality.production_registers — registros de producción con datos de calidad
-- quality.quality_gates        — instancias de gates de calidad (aprobado/rechazado)
-- quality.spc_capability       — resultados de capacidad SPC por característica
-- quality.spc_charts           — gráficos de control SPC (X-bar R, IMR, CUSUM)
-- quality.spc_measurements     — mediciones SPC
-- quality.spc_readings         — lecturas individuales SPC
-- quality.vda_process_elements — elementos de proceso VDA 6.3
-- quality.vda65_audit_items    — ítems de auditoría VDA 6.5
-- quality.vda65_product_audits — auditorías de producto VDA 6.5
-- quality.vision_inspections   — inspecciones de visión artificial
-- quality.vision_measurement_points — puntos de medición en visión
-- quality.vision_stations      — estaciones de visión (cámaras, algoritmos)

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — schema: quality (24 vistas)
-- ============================================================================

-- quality.v_8d_dashboard                  — estado de todos los 8Ds activos
-- quality.v_amfe_risk_matrix              — matriz de riesgo AMFE (RPN)
-- quality.v_automotive_readiness          — readiness para auditoría IATF/VDA
-- quality.v_capa_status                   — estado CAPA (acciones correctoras)
-- quality.v_cascade_progress             — progreso de generación en cascada documentos
-- quality.v_control_plan_summary_cascade  — resumen plan control en cascada
-- quality.v_cost_of_quality_summary       — resumen CoQ (prevención, evaluación, fallos)
-- quality.v_die_quality_open             — incidencias abiertas de herramienta
-- quality.v_dimensional_reports_summary   — resumen informes dimensionales
-- quality.v_document_traceability        — trazabilidad completa de documentos
-- quality.v_fmea_risk_summary            — resumen riesgo FMEA
-- quality.v_full_traceability            — trazabilidad completa pieza→proceso→material
-- quality.v_homologation_summary         — estado de homologaciones
-- quality.v_incoming_monthly_summary     — resumen mensual inspecciones entrada
-- quality.v_nc_reactive_dashboard        — dashboard NC reactivo (tiempo real)
-- quality.v_ncr_dashboard               — dashboard NCR consolidado
-- quality.v_ppap_completeness           — completitud de PPAP por referencia
-- quality.v_quality_cost_summary        — resumen coste calidad
-- quality.v_quality_gates_dashboard     — estado gates de calidad en producción
-- quality.v_scrap_by_die               — scrap agrupado por herramienta
-- quality.v_scrap_by_machine           — scrap agrupado por máquina
-- quality.v_spc_control_chart          — datos para gráfico de control SPC
-- quality.v_spc_realtime              — SPC en tiempo real (últimas N lecturas)
-- quality.v_spc_status               — estado SPC por característica (in/out of control)
-- quality.v_spc_western_electric_violations — violaciones reglas Western Electric
-- quality.v_supplier_quality_performance — KPIs calidad por proveedor
-- quality.v_vision_summary            — resumen inspecciones visión por estación

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE SPs — schema: quality (9 SPs)
-- ============================================================================

-- quality.sp_auto_generate_cascade_docs(@of_id, @company_id)
--   Genera automáticamente documentos en cascada (plan control, FMEA, etc.) para una OF

-- quality.sp_cascade_generate_children(@parent_doc_id, @doc_type)
--   Genera documentos hijo en la cadena de documentos QMS

-- quality.sp_check_press_clearance(@machine_id, @die_id, @operator_id)
--   Verifica clearance de prensa antes de autorizar inicio de producción

-- quality.sp_compile_ppap(@ppap_submission_id, @output_format)
--   Compila el paquete PPAP completo (18 elementos) para entrega al cliente

-- quality.sp_cpk_rolling_evaluation(@chart_id, @window_size)
--   Calcula Cpk/Ppk en ventana deslizante para SPC en tiempo real

-- quality.sp_create_nc_from_measurement(@measurement_id, @threshold_sigma)
--   Crea automáticamente una NC cuando una medición supera el umbral sigma

-- quality.sp_evaluate_quality_gate(@gate_id, @production_order_id)
--   Evalúa si una OF supera el gate de calidad y registra resultado

-- quality.sp_generate_of_cascade(@of_id)
--   Genera cascada completa de documentos QMS para una OF

-- quality.sp_generate_of_gates(@of_id, @template_id)
--   Genera instancias de gates de calidad para una OF a partir de plantilla

-- quality.sp_generate_ot_cascade(@ot_id)
--   Genera cascada de documentos para una OT de mantenimiento

-- quality.sp_generate_vda_evidence(@audit_id, @output_path)
--   Genera paquete de evidencia para auditoría VDA 6.3/6.5

-- ============================================================================
-- SECCIÓN 4: TRIGGERS — schema: quality (~115 triggers)
-- ============================================================================
-- Auditoría (pares tr_/trg_audit_, ~100 triggers, uno por tabla × 2):
--   Ejemplos: tr_amfe_documents_audit / trg_audit_quality_amfe_documents
--             tr_spc_charts_audit / trg_audit_quality_spc_charts
--             tr_vision_inspections_audit / trg_audit_quality_vision_inspections
--   ... (ver inventario completo vía consulta)

-- Triggers de lógica de negocio (10):
--   quality.TR_measurements_immutable      — mediciones SPC inmutables una vez aprobadas
--   quality.TR_nc_status_machine           — máquina de estado NC (open→analysis→closed)
--   quality.TR_dimreport_status_guard      — protege estado informe dimensional
--   quality.trg_auto_quarantine_critical_nc — cuarentena automática NC crítica (S=9/10)
--   quality.trg_control_plan_headers_updated_at
--   quality.trg_corrective_actions_updated_at
--   quality.trg_fmea_headers_updated_at
--   quality.trg_problem_reports_8d_updated_at
--   quality.trg_spc_charts_updated_at
--   quality.trg_audit_quality_lot_certificates

-- ============================================================================
-- SECCIÓN 5: INVENTARIO — schema: materials (objetos V228)
-- ============================================================================

-- TABLAS (2 nuevas):
-- materials.material_lots              [NUEVA V228]
-- materials.material_lot_consumption   [NUEVA V228]

-- VISTA (1 nueva):
-- materials.v_lots_traceability        [NUEVA V228]

-- TRIGGER (1 nuevo):
-- materials.trg_mlc_descuenta_stock   [NUEVA V228]

-- FUNCIÓN RLS (1 nueva):
-- materials.fn_rls_material_lots_company [NUEVA V228]

-- POLÍTICA RLS:
-- materials.rls_material_lots_company  — filtro company_id en material_lots

-- ============================================================================
-- SECCIÓN 6: DDL OBJETOS NUEVOS V228 (materiales)
-- ============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- V228: TABLA materials.material_lots
-- ─────────────────────────────────────────────────────────────────────────────
-- DDL completo en verified_v227_v233/V228_material_lots_traceability.sql Bloque 2

-- Columnas resumen:
-- id                              UNIQUEIDENTIFIER NOT NULL PK DEFAULT NEWSEQUENTIALID()
-- lot_code                        NVARCHAR(50) NOT NULL  -- código colada proveedor (UNIQUE)
-- internal_lot_code               NVARCHAR(50) NULL      -- código interno Paver (unique filtrado)
-- material_type                   NVARCHAR(50) NOT NULL CHECK IN (steel_tool, steel_structural,
--                                                                  aluminum, copper, carbide, other)
-- material_grade                  NVARCHAR(50) NOT NULL
-- supplier_id                     UNIQUEIDENTIFIER NULL FK → master.suppliers(id)
-- company_id                      TINYINT NOT NULL FK → box00_adn.companies(company_id)
-- reception_date                  DATETIME2 NOT NULL
-- reception_inspection_id         UNIQUEIDENTIFIER NULL FK → quality.incoming_inspections(id)
-- hardness_hrc                    DECIMAL(4,1) NULL CHECK (0-80)
-- hardness_certificate_id         UNIQUEIDENTIFIER NULL
-- chemical_composition_json       NVARCHAR(MAX) NULL CHECK ISJSON
-- spectrometry_test_date          DATETIME2 NULL
-- spectrometry_passed             BIT NULL
-- spectrometry_certificate_path   NVARCHAR(500) NULL
-- heat_treatment_certificate_path NVARCHAR(500) NULL
-- quantity_received               INT NOT NULL CHECK (>0)
-- quantity_remaining              INT NOT NULL CHECK (>=0)
-- status                          NVARCHAR(30) NOT NULL DEFAULT 'pending_inspection'
--                                 CHECK IN (pending_inspection, approved, quarantined,
--                                           rejected, consumed, blocked)
-- approved_at                     DATETIME2 NULL
-- approved_by                     UNIQUEIDENTIFIER NULL FK → box00_adn.staff(id)
-- is_active                       BIT NOT NULL DEFAULT 1
-- created_at / updated_at         DATETIME2

-- Índices: IX_material_lots_lot_code, UX_material_lots_internal_lot_code (filtrado),
--          IX_material_lots_supplier_id, IX_material_lots_status_active,
--          IX_material_lots_reception_date

-- ─────────────────────────────────────────────────────────────────────────────
-- V228: TABLA materials.material_lot_consumption
-- ─────────────────────────────────────────────────────────────────────────────
-- id                          UNIQUEIDENTIFIER NOT NULL PK
-- material_lot_id             UNIQUEIDENTIFIER NOT NULL FK → material_lots(id)
-- consumed_in_entity_type     NVARCHAR(50) NOT NULL CHECK IN (production_order,
--                                                              manufacturing_order,
--                                                              work_order, die_component)
-- consumed_in_entity_id       UNIQUEIDENTIFIER NOT NULL
-- quantity_consumed           INT NOT NULL CHECK (>0)
-- consumed_at                 DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
-- consumed_by                 UNIQUEIDENTIFIER NULL FK → box00_adn.staff(id)
-- operation_phase             NVARCHAR(50) NULL
-- reverted                    BIT NOT NULL DEFAULT 0
-- revert_reason               NVARCHAR(500) NULL
-- notes                       NVARCHAR(500) NULL

-- ============================================================================
-- SECCIÓN 7: MIGRACIONES ORIGEN
-- ============================================================================
-- V105  — 105_reactive_quality_spc_nc_8d_aql.sql   (módulo calidad reactiva)
-- V107  — 107_ppap_generator.sql                    (PPAP automático)
-- V111  — 111_document_cascade_automation.sql       (cascada documentos)
-- V126  — 126_incoming_quality.sql                  (calidad de entrada)
-- V242  — 242_gap9_material_batches_certificates_3_1.sql (lotes material)
-- V256  — 256_gap14_quality_control.sql             (control calidad avanzado)
-- V256b — 256_gap14_quality_control_advanced.sql    (quality_advanced)
-- V228  — V228_material_lots_traceability.sql [NUEVO] trazabilidad lotes

-- ============================================================================
-- RESUMEN DEL DOMINIO calidad
-- ============================================================================
-- quality: 48 tablas / 24 vistas / 9 SPs / ~115 triggers
-- materials: 2 tablas / 1 vista / 0 SPs / 1 trigger + 1 fn RLS (V228 nuevo)
-- ============================================================================
