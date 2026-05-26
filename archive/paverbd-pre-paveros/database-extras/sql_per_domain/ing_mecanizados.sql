-- ============================================================================
-- ARCHIVO: ing_mecanizados.sql
-- DOMINIO: Ingenieria Mecanizados — Dies, Componentes, BOM, CAM, Instrucciones
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS: engineering (subconjunto mecanizados/dies)
-- OBJETOS NUEVOS V229 EN ESTE DOMINIO:
--   engineering.work_instructions  (NUEVA TABLA)
--   engineering.work_instruction_versions (NUEVA TABLA)
--   engineering.trg_wiv_immutability_and_current (NUEVO TRIGGER)
--   engineering.trg_wiv_no_delete_published (NUEVO TRIGGER)
--   engineering.v_active_work_instructions (NUEVA VISTA)
--   production.operator_machine_sessions + work_instruction_version_id (V229)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — engineering (subconjunto mecanizados, ~55 tablas)
-- ============================================================================

-- DIES / HERRAMIENTAS (11 tablas)
-- engineering.dies
--   Columnas clave: id, die_number (único, inmutable), name, die_type,
--                   machine_id, product_id, status, total_strokes, current_strokes,
--                   next_maintenance_at, company_id
--   Tabla temporal: engineering.dies_History (system-versioned)
--   Triggers: TR_dies_immutable_die_number (die_number nunca se modifica)
--             TR_dies_object_index (indexación)
--             TR_dies_recalc_next_maintenance (recalcula próximo mantenimiento)
--             tr_dies_versions_audit / trg_audit_engineering_dies
--             trg_audit_dies_changes (auditoría adicional de cambios)

-- engineering.die_bom
--   BOM de la herramienta (lista de componentes)
--   Tabla temporal: engineering.die_bom_History
--   Auditoría: tr_die_bom_audit / trg_audit_engineering_die_bom

-- engineering.die_components
--   Columnas clave: id, die_id, component_type, material_grade,
--                   length_initial_mm, length_current_mm, min_length_mm,
--                   current_strokes, max_strokes, status, barcode
--   Tabla temporal: engineering.die_components_History
--   Triggers: TR_die_components_cache_die_number (cache número herramienta)
--             TR_instances_immutable_barcode (barcode inmutable)
--             TR_instances_no_delete (componentes no se borran)
--             trg_ci_length_check (bloquea si longitud < mínimo)
--             trg_ci_regrind_check (verifica disponibilidad de afilado)
--             trg_die_wear_status_auto (transición automática estado desgaste)

-- engineering.die_revisions — revisiones documentadas de la herramienta
-- engineering.die_modifications / engineering.die_modification_tasks
-- engineering.die_improvement_actions — acciones de mejora de herramienta
-- engineering.die_wear_counters — contadores de desgaste por estación
-- engineering.die_station_operations — operaciones por estación de herramienta
-- engineering.die_production_map — mapa herramienta → prensas y referencias
-- engineering.die_drawings — planos aprobados de la herramienta
--   Triggers: tr_validate_engineer_signature_required (firma ingeniero obligatoria)

-- engineering.die_budgets — presupuestos de herramienta
-- engineering.rejected_dies — herramientas rechazadas
--   Triggers: trg_rejected_dies_validation, trg_block_rejected_die_assignment_validate

-- engineering.dies_versions — versiones históricas de herramienta (pre-temporal)

-- COMPONENTES NORMALIZADOS (4 tablas)
-- engineering.normalized_components
--   Columnas: id, component_code, name, type, material_grade, category,
--             is_standard, supplier_id, current_stock, unit_cost_eur, company_id
--   Auditoría: tr_normalized_components_audit / trg_audit_engineering_normalized_components

-- engineering.normalized_component_attachments
-- engineering.component_instances (instancias individuales montadas en herramienta)
--   Triggers: TR_instances_immutable_barcode, TR_instances_no_delete

-- engineering.component_interchangeable (intercambiabilidad entre componentes)
--   Trigger: TR_interch_block_expired (bloquea intercambiabilidad expirada)

-- engineering.component_phase_templates — plantillas de fases por tipo de componente
-- engineering.component_3d_models — modelos 3D de componentes

-- PLANTILLAS DE MECANIZADO Y CAM (6 tablas)
-- engineering.machining_templates
--   Columnas clave: id, template_code, name, machine_type_id, material_grade,
--                   total_phases, estimated_hours, status, company_id
--   Auditoría: tr_machining_templates_audit / trg_audit_engineering_machining_templates

-- engineering.machining_template_phases — fases de la plantilla de mecanizado
-- engineering.machining_phase_estimates — estimaciones de tiempo por fase
-- engineering.manufacturing_templates / engineering.manufacturing_template_phases
-- engineering.cam_templates — plantillas CAM (Mastercam/HSM)
-- engineering.cam_executions — ejecuciones CAM registradas

-- INSTRUCCIONES DE TRABAJO VERSIONADAS [NUEVAS V229] (2 tablas)
-- engineering.work_instructions
--   Columnas clave: id, instruction_code (único), title, description,
--                   applies_to_entity_type (machine/machining_template/die/process/generic),
--                   applies_to_entity_id, company_id TINYINT NOT NULL,
--                   phase_type_id INT NULL, created_by, created_at, is_active
--   Índices: UX_wi_instruction_code, IX_wi_entity, IX_wi_company_active

-- engineering.work_instruction_versions
--   Columnas clave: id, work_instruction_id, version_number INT NOT NULL,
--                   status (draft/in_review/published/deprecated),
--                   content_markdown, file_checksum_sha256 (LEN=64, hex),
--                   is_current BIT, published_at, published_by,
--                   company_id TINYINT NOT NULL
--   Inmutabilidad: published no puede modificarse (trg_wiv_immutability_and_current)
--                  published no puede borrarse (trg_wiv_no_delete_published)
--   Auditoría: tr_engineering_reviews_audit (reutilizado para WI)

-- ANÁLISIS Y SIMILITUD (6 tablas)
-- engineering.geometry_analysis (compartida con ing_ofertas)
-- engineering.part_3d_parameters — parámetros 3D de piezas
-- engineering.toollife_stats — estadísticas de vida de herramienta
-- engineering.wear_model_params — parámetros del modelo de desgaste predictivo

-- CONFIGURACIÓN VISI Y EDM (6 tablas)
-- engineering.visi_color_standards — estándares de color VISI para mecanizados
-- engineering.visi_sync_log — log de sincronización VISI-BD
-- engineering.wire_edm_calculations — cálculos de electro-erosión
-- engineering.wire_edm_machine_speeds — velocidades por máquina EDM
-- engineering.wire_edm_speed_presets — presets de velocidad EDM

-- DISEÑO Y PROYECTOS (9 tablas)
-- engineering.design_projects / engineering.design_tasks
-- engineering.design_reviews / engineering.design_review_items
-- engineering.design_time_entries
-- engineering.external_projects / engineering.external_project_costs
-- engineering.external_project_milestones / engineering.external_project_documents

-- PRODUCTOS Y PROCESOS (8 tablas)
-- engineering.products / engineering.products_History
-- engineering.product_versions / engineering.product_versions_History
-- engineering.customers (clientes en contexto engineering)
-- engineering.process_types / engineering.process_parameters
-- engineering.press_lines / engineering.press_setup_recipes
-- engineering.packaging_specs
-- engineering.change_orders — órdenes de cambio de ingeniería

-- MATERIALES EN ENGINEERING (4 tablas)
-- engineering.raw_materials / engineering.raw_material_lots
-- engineering.material_norms / engineering.material_certificates
-- engineering.stamping_material_library (compartida con ing_ofertas)

-- TRYOUT (3 tablas)
-- engineering.tryout_sessions / engineering.tryout_adjustments / engineering.tryout_measurements

-- AJUSTE (1 tabla)
-- engineering.adjustment_diaries — diarios de ajuste de herramienta

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — engineering (subconjunto mecanizados, ~25 vistas)
-- ============================================================================

-- Herramientas y componentes:
-- engineering.v_active_work_instructions  [NUEVA V229]
-- engineering.v_component_lifecycle       — ciclo de vida de componentes
-- engineering.v_component_wear_status     — estado de desgaste de componentes
-- engineering.v_die_bom_with_templates    — BOM con plantillas asociadas
-- engineering.v_die_modifications_active  — modificaciones activas de herramienta
-- engineering.v_die_mtbf_analysis         — análisis MTBF de herramienta
-- engineering.v_die_products              — herramienta → referencias que produce
-- engineering.v_die_revision_history      — historial de revisiones
-- engineering.v_die_traceability_summary  — trazabilidad completa de herramienta
-- engineering.v_interchangeable_spares    — recambios intercambiables

-- Mecanizado y CAM:
-- engineering.v_machining_by_color        — mecanizados por color VISI
-- engineering.v_machining_templates_summary — resumen plantillas de mecanizado
-- engineering.v_visi_color_summary        — resumen de colores VISI
-- engineering.v_visi_wire_edm_color       — colores EDM en VISI
-- engineering.vw_component_phase_averages — promedios de fases por componente

-- Diseño y productos:
-- engineering.v_budget_comparison         — comparativa presupuesto vs real
-- engineering.v_design_project_summary    — resumen proyectos de diseño
-- engineering.v_drawing_status            — estado de planos
-- engineering.v_external_projects_status  — estado proyectos externos
-- engineering.v_milestone_reminders       — recordatorios de hitos
-- engineering.v_nonlinear_wear_prediction — predicción de desgaste no lineal
-- engineering.v_product_detail            — detalle completo de producto
-- engineering.v_product_level_complete    — nivel de completitud de producto
-- engineering.v_traceability_full         — trazabilidad completa pieza→herramienta

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE SPs Y FUNCIONES — engineering (subconjunto mecanizados)
-- ============================================================================

-- engineering.sp_approve_and_sign_drawing(@drawing_id, @engineer_id)
--   Aprueba y firma el plano de herramienta/componente.

-- engineering.sp_clone_die_version(@die_id, @notes)
--   Clona la versión actual de herramienta con todos sus componentes y BOM.

-- engineering.sp_generate_wos_from_bom(@die_id, @machine_id)
--   Genera órdenes de trabajo (WOs) automáticamente desde el BOM de herramienta.

-- engineering.fn_check_drawing_signed(@product_id) — escalar, 1 si plano firmado
-- engineering.fn_generate_smart_code(@prefix, @company_id) — genera código inteligente

-- ============================================================================
-- SECCIÓN 4: DDL OBJETOS NUEVOS V229 EN DOMINIO MECANIZADOS
-- ============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- V229: TABLA engineering.work_instructions
-- ─────────────────────────────────────────────────────────────────────────────
-- DDL completo en verified_v227_v233/V229_work_instructions_versioned.sql Sección 2

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'work_instructions'
)
BEGIN
    CREATE TABLE engineering.work_instructions (
        id                      UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT PK_work_instructions PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        instruction_code        NVARCHAR(50)        NOT NULL
                                CONSTRAINT UQ_wi_code UNIQUE,
        title                   NVARCHAR(200)       NOT NULL,
        description             NVARCHAR(MAX)       NULL,
        applies_to_entity_type  NVARCHAR(50)        NULL
                                CONSTRAINT CK_wi_entity_type CHECK (applies_to_entity_type IN (
                                    'machine', 'machining_template', 'die', 'process', 'generic'
                                )),
        applies_to_entity_id    UNIQUEIDENTIFIER    NULL,
        phase_type_id           INT                 NULL
                                CONSTRAINT FK_wi_phase_type
                                    REFERENCES master.manufacturing_phase_types(id)
                                    ON DELETE SET NULL,
        company_id              TINYINT             NOT NULL
                                CONSTRAINT FK_wi_company
                                    REFERENCES box00_adn.companies(company_id),
        created_by              UNIQUEIDENTIFIER    NULL
                                CONSTRAINT FK_wi_created_by
                                    REFERENCES box00_adn.staff(id)
                                    ON DELETE SET NULL,
        created_at              DATETIME2           NOT NULL DEFAULT SYSUTCDATETIME(),
        updated_at              DATETIME2           NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active               BIT                 NOT NULL DEFAULT 1
    );

    CREATE INDEX IX_wi_entity
        ON engineering.work_instructions (applies_to_entity_type, applies_to_entity_id);

    CREATE INDEX IX_wi_company_active
        ON engineering.work_instructions (company_id)
        WHERE is_active = 1;

    PRINT '[OK] engineering.work_instructions creada.';
END
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- V229: TABLA engineering.work_instruction_versions
-- ─────────────────────────────────────────────────────────────────────────────
-- DDL completo en V229_work_instructions_versioned.sql Sección 3

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'work_instruction_versions'
)
BEGIN
    CREATE TABLE engineering.work_instruction_versions (
        id                      UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT PK_wiv PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        work_instruction_id     UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT FK_wiv_instruction
                                    REFERENCES engineering.work_instructions(id)
                                    ON DELETE CASCADE,
        version_number          INT                 NOT NULL,
        status                  NVARCHAR(20)        NOT NULL DEFAULT 'draft'
                                CONSTRAINT CK_wiv_status CHECK (status IN (
                                    'draft', 'in_review', 'published', 'deprecated'
                                )),
        content_markdown        NVARCHAR(MAX)       NULL,
        file_path               NVARCHAR(500)       NULL,
        file_checksum_sha256    NVARCHAR(64)        NULL
                                CONSTRAINT CK_wiv_sha256 CHECK (
                                    file_checksum_sha256 IS NULL
                                    OR (LEN(file_checksum_sha256) = 64
                                        AND file_checksum_sha256 NOT LIKE N'%[^0-9A-Fa-f]%')
                                ),
        is_current              BIT                 NOT NULL DEFAULT 0,
        change_summary          NVARCHAR(500)       NULL,
        published_at            DATETIME2           NULL,
        published_by            UNIQUEIDENTIFIER    NULL
                                CONSTRAINT FK_wiv_published_by
                                    REFERENCES box00_adn.staff(id)
                                    ON DELETE SET NULL,
        company_id              TINYINT             NOT NULL
                                CONSTRAINT FK_wiv_company
                                    REFERENCES box00_adn.companies(company_id),
        created_at              DATETIME2           NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_wiv_instruction_version UNIQUE (work_instruction_id, version_number)
    );

    CREATE INDEX IX_wiv_instruction_current
        ON engineering.work_instruction_versions (work_instruction_id)
        WHERE is_current = 1;

    PRINT '[OK] engineering.work_instruction_versions creada.';
END
GO

-- Vista: work instructions activas (versión current publicada)
-- V229: FIX 8 — CREATE OR ALTER VIEW
CREATE OR ALTER VIEW engineering.v_active_work_instructions AS
SELECT
    wi.id                       AS instruction_id,
    wi.instruction_code,
    wi.title,
    wi.applies_to_entity_type,
    wi.applies_to_entity_id,
    wi.phase_type_id,
    wiv.id                      AS version_id,
    wiv.version_number,
    wiv.status                  AS version_status,
    wiv.content_markdown,
    wiv.file_path,
    wiv.file_checksum_sha256,
    wiv.published_at,
    wiv.published_by,
    s.full_name                 AS published_by_name,
    wi.company_id
FROM engineering.work_instructions AS wi
INNER JOIN engineering.work_instruction_versions AS wiv
    ON wiv.work_instruction_id = wi.id AND wiv.is_current = 1
LEFT JOIN box00_adn.staff AS s ON s.id = wiv.published_by
WHERE wi.is_active = 1
  AND wiv.status = 'published';
GO

PRINT '[OK] engineering.v_active_work_instructions creada.';
GO

-- ============================================================================
-- SECCIÓN 5: TRIGGERS DE INMUTABILIDAD V229
-- ============================================================================

-- Trigger: trg_wiv_immutability_and_current
-- Bloquea UPDATE en versiones published y gestiona is_current
-- (DDL completo en V229, Sección X)
-- Lógica:
--   AFTER INSERT, UPDATE ON engineering.work_instruction_versions
--   Si status cambia a 'published': marca is_current = 1 y pone a 0 las demás
--   Si se intenta UPDATE en status = 'published': RAISERROR (inmutabilidad)
--   FIX 4: TRIGGER_NESTLEVEL() > 1 → RETURN (evita recursión en el UPDATE de is_current)

-- Trigger: trg_wiv_no_delete_published
-- INSTEAD OF DELETE: bloquea DELETE de versiones con status = 'published'
-- Versiones en draft/in_review/deprecated sí pueden borrarse.

-- ============================================================================
-- SECCIÓN 6: MIGRACIONES ORIGEN
-- ============================================================================
-- V104  — 104_migration_machining_templates_redesign.sql (machining_templates)
-- V106b — 106b_engineering_workflows.sql                 (flujos engineering)
-- V110  — 110_integration_glue_code.sql                  (integración)
-- V111b — 111b_fix_cascade_sps.sql                       (fix cascadas)
-- V120  — 120_design_project_management.sql              (diseño)
-- V132  — 132_flow_gaps_cannibalism_normalized.sql        (canibalismo)
-- V215  — migration_215_dies_temporal.sql                 (dies temporales)
-- V216  — migration_216_clone_die_atomic.sql              (clone die)
-- V229  — V229_work_instructions_versioned.sql [NUEVO]    (instrucciones versionadas)
-- V243  — 243_gap6_clustering_geometrico_3d.sql           (clustering)
-- V252  — 252_gap10_digital_thread.sql                   (hilo digital)

-- ============================================================================
-- RESUMEN DEL DOMINIO ing_mecanizados
-- ============================================================================
-- Tablas:   ~55 (engineering subconjunto mecanizados, +2 nuevas V229)
-- Vistas:   ~25 (+1 nueva V229)
-- SPs:       5 (engineering subconjunto mecanizados)
-- Funciones: 2
-- Triggers: ~130 (auditoría + negocio + 2 nuevos V229)
-- ============================================================================
