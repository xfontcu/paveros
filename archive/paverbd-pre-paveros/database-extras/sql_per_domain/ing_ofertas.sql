-- ============================================================================
-- ARCHIVO: ing_ofertas.sql
-- DOMINIO: Ingenieria Ofertas — Estudios de Factibilidad, Strip, OCR, IA
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS: engineering (subconjunto ofertas/estudios)
-- TABLAS ASIGNADAS A ESTE DOMINIO:
--   engineering.feasibility_studies
--   engineering.strip_studies
--   engineering.strip_designs
--   engineering.strip_study_results
--   engineering.drawing_ocr_results
--   engineering.simulation_results
--   engineering.stamping_material_library
--   engineering.part_analysis
--   engineering.geometry_analysis
--   engineering.geometric_clusters
--   engineering.cluster_membership
--   engineering.similarity_search_cache
--   engineering.detected_features
--   engineering.feature_rules
--   engineering.tolerance_feedback
--   commercial.ai_quote_drafts  (referencia cruzada — DDL en comercial.sql)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — engineering (subconjunto ing_ofertas, 15 tablas)
-- ============================================================================

-- engineering.feasibility_studies
--   Columnas clave: id, opportunity_id, die_id, product_id, engineer_id,
--                   status, feasibility_score, blocking_issues_json,
--                   estimated_cost_eur, estimated_time_days, company_id,
--                   created_at, approved_at, approved_by
--   Desc: Estudio de factibilidad técnica de una referencia nueva.
--         Precondición para generar oferta. Vinculado a commercial.opportunities.
--   Estados: draft, in_review, approved, rejected
--   Triggers: tr_feasibility_studies_audit, trg_audit_engineering_feasibility_studies

-- engineering.strip_studies
--   Columnas clave: id, feasibility_study_id, engineer_id, material_norm_id,
--                   strip_layout_type, num_stations, step_mm, width_mm,
--                   thickness_mm, coil_weight_kg, material_utilization_pct,
--                   status, company_id, created_at
--   Desc: Estudio de disposición de tira (strip layout) para referencia en oferta.
--         Define la configuración de la herramienta de corte.
--   Layouts: progressive, compound, transfer, tandem
--   Triggers: tr_strip_studies_audit, trg_audit_engineering_strip_studies

-- engineering.strip_designs
--   Columnas clave: id, strip_study_id, design_version, svg_path, dxf_path,
--                   thumbnail_path, notes, is_current, created_by, company_id
--   Desc: Diseño gráfico de tira (archivo DXF/SVG generado por CAD o IA).
--   Triggers: tr_strip_designs_audit, trg_audit_engineering_strip_designs

-- engineering.strip_study_results
--   Columnas clave: id, strip_study_id, tonnage_required_kN, parts_per_stroke,
--                   estimated_cycle_time_s, material_cost_eur_part,
--                   tool_cost_eur_estimate, payback_months, company_id
--   Desc: Resultados calculados del estudio de tira (simulación + cálculo).
--   Triggers: tr_strip_study_results_audit, trg_audit_engineering_strip_study_results

-- engineering.drawing_ocr_results
--   Columnas clave: id, source_file_path, source_file_hash, ocr_engine,
--                   extracted_json, confidence_avg, processed_at,
--                   validated_by, validated_at, company_id
--   Desc: Resultados de OCR sobre planos técnicos del cliente.
--         Extrae tolerancias, materiales, cotas para auto-rellenar oferta.
--         JSON estructurado: dimensiones, tolerancias, rugosidades, notas.
--   Triggers: (no trigger específico — incluido en audit general engineering)

-- engineering.simulation_results
--   Columnas clave: id, strip_study_id, simulation_type, engine_version,
--                   result_json, max_stress_mpa, material_flow_json,
--                   springback_deg, computation_time_s, company_id, created_at
--   Desc: Resultados de simulación FEM/CAE del proceso de estampación.
--   Tipos: forming, springback, wrinkling, fracture
--   Triggers: tr_simulation_results_audit, trg_audit_engineering_simulation_results

-- engineering.stamping_material_library
--   Columnas clave: id, material_grade, supplier, thickness_mm,
--                   yield_strength_mpa, tensile_strength_mpa, elongation_pct,
--                   n_value, r_value, source, company_id
--   Desc: Biblioteca de materiales para simulación de estampación.
--         Datos mecánicos (curvas tensión-deformación, anisotropía).
--   Triggers: tr_stamping_material_library_audit, trg_audit_engineering_stamping_material_library

-- engineering.part_analysis
--   Columnas clave: id, product_id, analyst_id, complexity_score,
--                   features_json, recommended_process, estimated_tooling_cost_eur,
--                   analysis_notes, company_id, created_at
--   Desc: Análisis de la pieza para clasificación de complejidad y proceso óptimo.
--   Triggers: tr_part_analysis_audit, trg_audit_engineering_part_analysis

-- engineering.geometry_analysis
--   Columnas clave: id, product_id, perimeter_mm, area_mm2, max_depth_mm,
--                   aspect_ratio, symmetry_score, feature_count,
--                   cluster_id, analyzed_at, company_id
--   Desc: Análisis geométrico 2D/3D de piezas para clustering y similitud.
--   Triggers: tr_geometry_analysis_audit, trg_audit_engineering_geometry_analysis
--             trg_geometry_analysis_modified (recalcula cluster al modificar)
--             TR_sync_geometry_to_part3d (sincroniza con part_3d_parameters)

-- engineering.geometric_clusters
--   Columnas clave: id, cluster_name, centroid_json, member_count,
--                   avg_complexity, representative_part_id, company_id, updated_at
--   Desc: Clusters geométricos de piezas similares (k-means en espacio de features).
--         Permite sugerir proceso, tiempo y coste de referencias similares previas.

-- engineering.cluster_membership
--   Columnas clave: id, cluster_id, product_id, distance_to_centroid, company_id
--   Relaciones: → geometric_clusters(id), → engineering.products(id)

-- engineering.similarity_search_cache
--   Columnas clave: id, query_product_id, similar_product_id, similarity_score,
--                   algorithm, cached_at, company_id
--   Desc: Caché de resultados de búsqueda de similitud (TTL: 7 días).

-- engineering.detected_features
--   Columnas clave: id, product_id, feature_type, confidence, params_json,
--                   detected_by, detected_at, company_id
--   Desc: Características geométricas detectadas automáticamente (agujeros,
--         nervios, cantos, curvaturas) para clasificación y matching.
--   Tipos: hole, rib, boss, edge_radius, groove, emboss, bend
--   Triggers: tr_detected_features_audit, trg_audit_engineering_detected_features

-- engineering.feature_rules
--   Columnas clave: id, feature_type, condition_json, recommended_process,
--                   cost_factor, notes, is_active, company_id
--   Desc: Reglas de negocio para traducir features detectadas a proceso/coste.
--   Triggers: tr_feature_rules_audit, trg_audit_engineering_feature_rules

-- engineering.tolerance_feedback
--   Columnas clave: id, product_id, feature_id, tolerance_type, nominal_mm,
--                   tolerance_plus_mm, tolerance_minus_mm, actual_mm,
--                   is_critical, feedback_source, company_id, created_at
--   Desc: Retroalimentación de tolerancias reales vs nominales (cierre del loop
--         oferta → producción → calidad → oferta).
--   Triggers: tr_tolerance_feedback_audit, trg_audit_engineering_tolerance_feedback

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — engineering (subconjunto ing_ofertas, 8 vistas)
-- ============================================================================

-- engineering.v_strip_design_search   — búsqueda de strip designs por parámetros
-- engineering.v_geometry_analysis_summary — resumen análisis geométrico por producto
-- engineering.v_similar_parts         — partes similares con score y proceso recomendado
-- engineering.v_cluster_stats         — estadísticas de clusters (tamaño, distribución)
-- engineering.v_feature_learning_summary — resumen aprendizaje de features por tipo
-- engineering.v_material_certificate_status — estado certificados de material para oferta
-- engineering.v_product_material_summary — resumen de materiales por producto
-- engineering.v_drawing_status        — estado de planos (OCR procesado / validado)

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE SPs — engineering (subconjunto ing_ofertas, 5 SPs)
-- ============================================================================

-- engineering.sp_assign_to_cluster(@product_id, @force_recalc BIT = 0)
--   Asigna un producto al cluster geométrico más próximo (distancia euclidiana en
--   espacio normalizado de features). Si @force_recalc = 1, recalcula centroides.

-- engineering.sp_calculate_die_budget(@strip_study_id, @overhead_factor DECIMAL)
--   Calcula presupuesto completo de herramienta (material + mecanizado + overheads)
--   y lo guarda en strip_study_results.

-- engineering.sp_create_cluster(@name NVARCHAR(200), @seed_product_id UNIQUEIDENTIFIER)
--   Crea un nuevo cluster geométrico con un producto semilla.

-- engineering.sp_find_similar(@product_id, @top_n INT = 5)
--   Devuelve las @top_n referencias más similares a un producto dado,
--   con sus costes históricos y tiempo de fabricación.

-- engineering.sp_find_similar_geometries(@geometry_json NVARCHAR(MAX), @threshold FLOAT = 0.85)
--   Búsqueda de similitud directamente desde un JSON de features geométricas
--   (para integración con API/Claude). Devuelve tabla de resultados con score.

-- engineering.sp_recalc_cluster_statistics(@cluster_id UNIQUEIDENTIFIER = NULL)
--   Recalcula centroides y estadísticas de clusters. Si @cluster_id es NULL,
--   recalcula todos los clusters.

-- engineering.sp_tonnage_gate_check(@product_id, @machine_id)
--   Verifica que el tonelaje requerido (strip_study_results.tonnage_required_kN)
--   no excede la capacidad de la prensa seleccionada.

-- ============================================================================
-- SECCIÓN 4: FUNCIONES — engineering (subconjunto ing_ofertas, 2 funciones)
-- ============================================================================

-- engineering.fn_check_drawing_signed(@product_id UNIQUEIDENTIFIER)
--   Scalar function: devuelve 1 si el plano de la referencia tiene firma aprobada.

-- engineering.fn_generate_smart_code(@prefix NVARCHAR(10), @company_id TINYINT)
--   Scalar function: genera código único inteligente para nuevas referencias.

-- ============================================================================
-- SECCIÓN 5: TRIGGERS — engineering (subconjunto ing_ofertas, ~20 triggers)
-- ============================================================================
-- Auditoría:
--   tr_feasibility_studies_audit / trg_audit_engineering_feasibility_studies
--   tr_strip_studies_audit / trg_audit_engineering_strip_studies
--   tr_strip_designs_audit / trg_audit_engineering_strip_designs
--   tr_strip_study_results_audit / trg_audit_engineering_strip_study_results
--   tr_simulation_results_audit / trg_audit_engineering_simulation_results
--   tr_stamping_material_library_audit / trg_audit_engineering_stamping_material_library
--   tr_part_analysis_audit / trg_audit_engineering_part_analysis
--   tr_geometry_analysis_audit / trg_audit_engineering_geometry_analysis
--   tr_detected_features_audit / trg_audit_engineering_detected_features
--   tr_feature_rules_audit / trg_audit_engineering_feature_rules
--   tr_tolerance_feedback_audit / trg_audit_engineering_tolerance_feedback

-- Lógica de negocio:
--   trg_geometry_analysis_modified   — invalida caché de similitud al modificar análisis
--   TR_sync_geometry_to_part3d        — sincroniza geometry_analysis → part_3d_parameters

-- ============================================================================
-- SECCIÓN 6: VÍNCULO CON commercial.ai_quote_drafts
-- ============================================================================
-- Los borradores de oferta IA (commercial.ai_quote_drafts) se generan a partir de:
--   feasibility_studies → strip_study_results → drawing_ocr_results → simulation_results
-- El SP de generación de borrador IA se invoca desde la API con:
--   SELECT o.* FROM commercial.ai_quote_drafts o
--   WHERE o.quotation_id IN (
--       SELECT q.id FROM commercial.quotations q
--       WHERE q.opportunity_id IN (
--           SELECT fs.opportunity_id FROM engineering.feasibility_studies fs
--           WHERE fs.status = 'approved'
--       )
--   )
--   ORDER BY o.created_at DESC;

-- ============================================================================
-- SECCIÓN 7: MIGRACIONES ORIGEN
-- ============================================================================
-- V106b — 106b_engineering_workflows.sql         (flujos engineering)
-- V120  — 120_design_project_management.sql      (proyectos diseño)
-- V124  — 124_simulation_few_shots.sql           (simulación IA, ai_quote_drafts)
-- V140  — 140_simulation_32b_intelligence.sql    (simulación 32B)
-- V243  — 243_gap6_clustering_geometrico_3d.sql  (clustering 3D)
-- V243b — 243_gap6_clustering_geometrico_3d_v2.sql (v2 clustering)

-- ============================================================================
-- RESUMEN DEL DOMINIO ing_ofertas
-- ============================================================================
-- Tablas:   15 (engineering subconjunto)
-- Vistas:    8 (engineering subconjunto)
-- SPs:       7 (engineering subconjunto, incluye 2 funciones)
-- Triggers: ~22 (auditoría + negocio, engineering subconjunto)
-- ============================================================================
