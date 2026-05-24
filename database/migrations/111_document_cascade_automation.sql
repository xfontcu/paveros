/*
 * Migration 111 — Document Cascade Automation
 * "Write Once, Cascade Everywhere" — FULL implementation
 *
 * New tables:
 *   quality.document_type_definitions — 50 document types with cascade rules
 *
 * New SPs:
 *   quality.sp_cascade_generate_children — auto-generate child documents from parent
 *   quality.sp_generate_ot_cascade       — full OT cascade
 *   quality.sp_generate_of_cascade       — full OF cascade
 *
 * New sequence:
 *   quality.seq_document_code
 *
 * Date: 2026-03-26
 */

SET QUOTED_IDENTIFIER ON;
GO
SET ANSI_NULLS ON;
GO

-- =============================================================================
-- 1. SEQUENCE for auto document codes
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = 'seq_document_code' AND schema_id = SCHEMA_ID('quality'))
BEGIN
    CREATE SEQUENCE quality.seq_document_code START WITH 10001 INCREMENT BY 1;
    PRINT 'Created quality.seq_document_code';
END
GO

-- =============================================================================
-- 2. quality.document_type_definitions
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='document_type_definitions')
BEGIN
    CREATE TABLE quality.document_type_definitions (
        id INT IDENTITY(1,1) PRIMARY KEY,
        document_type VARCHAR(40) NOT NULL,
        display_name NVARCHAR(200) NOT NULL,
        description NVARCHAR(500) NULL,
        category VARCHAR(30) NOT NULL,

        -- Cascade rules
        auto_generate_from VARCHAR(40) NULL,
        cascade_level INT NOT NULL DEFAULT 0,

        -- Header fields (JSON array of field names)
        header_fields NVARCHAR(MAX) NULL,

        -- Body template (JSON structure)
        body_template NVARCHAR(MAX) NULL,

        -- Flags
        requires_approval BIT DEFAULT 0,
        is_gate BIT DEFAULT 0,
        generates_word BIT DEFAULT 0,

        is_active BIT DEFAULT 1,
        created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT UQ_dtd_document_type UNIQUE (document_type),
        CONSTRAINT CK_dtd_category CHECK (category IN (
            'mecanizado','mantenimiento','ingenieria','produccion','calidad','comercial'
        ))
    );
    PRINT 'Created quality.document_type_definitions';
END
GO

-- Index for cascade lookups
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('quality.document_type_definitions') AND name = 'IX_dtd_auto_generate')
    CREATE NONCLUSTERED INDEX IX_dtd_auto_generate ON quality.document_type_definitions(auto_generate_from) WHERE auto_generate_from IS NOT NULL;
GO

-- =============================================================================
-- 3. SEED 50 Document Types
-- =============================================================================
PRINT 'Seeding document type definitions...';

-- Helper: upsert pattern
-- Level 1 - Mecanizado
MERGE quality.document_type_definitions AS tgt
USING (VALUES
  -- 1. ot_mecanizado (root)
  ('ot_mecanizado', N'OT Mecanizado', N'Orden de trabajo de mecanizado - documento raiz', 'mecanizado',
   NULL, 0, '["troquel","componentes","material","operario","maquina","fecha_inicio","fecha_fin"]',
   '{"sections":["datos_generales","componentes","planificacion"]}', 0, 0, 0),

  -- 2. hoja_ruta
  ('hoja_ruta', N'Hoja de Ruta', N'Secuencia de fases de mecanizado por componente', 'mecanizado',
   'ot_mecanizado', 1, '["troquel","componente","material","template"]',
   '{"phases":[]}', 0, 0, 0),

  -- 3. programa_cnc
  ('programa_cnc', N'Programa CNC', N'Programa CNC para fase de mecanizado', 'mecanizado',
   'hoja_ruta', 2, '["componente","fase","maquina","programa"]',
   '{"program_ref":"","cam_file":"","setup_notes":""}', 0, 0, 0),

  -- 4. pedido_material
  ('pedido_material', N'Pedido de Material', N'Solicitud de material para OT', 'mecanizado',
   'ot_mecanizado', 1, '["troquel","material","cantidad","proveedor"]',
   '{"lines":[],"urgente":false}', 0, 0, 0),

  -- 5. albaran_recepcion
  ('albaran_recepcion', N'Albaran de Recepcion', N'Albaran de recepcion de material', 'mecanizado',
   'pedido_material', 2, '["pedido_ref","proveedor","material","lote"]',
   '{"lines":[],"conforme":null}', 0, 0, 0),

  -- 6. certificado_material
  ('certificado_material', N'Certificado de Material', N'Certificado de calidad del material recibido', 'mecanizado',
   'albaran_recepcion', 3, '["material","lote","proveedor","norma"]',
   '{"propiedades":{},"conforme":null}', 1, 0, 0),

  -- 7. pedido_subcontratacion
  ('pedido_subcontratacion', N'Pedido de Subcontratacion', N'Pedido para tratamiento termico/recubrimiento externo', 'mecanizado',
   'hoja_ruta', 2, '["componente","tratamiento","proveedor","fecha_entrega"]',
   '{"piezas":[],"especificaciones":""}', 0, 0, 0),

  -- 8. albaran_salida
  ('albaran_salida', N'Albaran de Salida', N'Albaran salida piezas a subcontratista', 'mecanizado',
   'pedido_subcontratacion', 3, '["pedido_sub_ref","proveedor","piezas"]',
   '{"piezas":[],"transportista":""}', 0, 0, 0),

  -- 9. albaran_entrada
  ('albaran_entrada', N'Albaran de Entrada', N'Albaran retorno piezas de subcontratista', 'mecanizado',
   'pedido_subcontratacion', 3, '["pedido_sub_ref","proveedor","piezas"]',
   '{"piezas":[],"estado_visual":""}', 0, 0, 0),

  -- 10. certificado_tt
  ('certificado_tt', N'Certificado Tratamiento Termico', N'Certificado del tratamiento termico/recubrimiento', 'mecanizado',
   'albaran_entrada', 4, '["proveedor","tratamiento","dureza_spec","lote"]',
   '{"dureza_medida":null,"conforme":null}', 1, 0, 0),

  -- 11. control_dimensional
  ('control_dimensional', N'Control Dimensional', N'Medicion dimensional en metrologia', 'mecanizado',
   'hoja_ruta', 2, '["componente","fase","operario","maquina_cmm"]',
   '{"mediciones":[],"plano_ref":""}', 0, 0, 0),

  -- 12. certificado_dimensional
  ('certificado_dimensional', N'Certificado Dimensional', N'Certificado de conformidad dimensional', 'mecanizado',
   'control_dimensional', 3, '["componente","plano_ref","fecha"]',
   '{"resultado":"","conforme":null}', 1, 0, 1),

  -- 13. parte_trabajo
  ('parte_trabajo', N'Parte de Trabajo', N'Registro de tiempos del kiosco por fase', 'mecanizado',
   'hoja_ruta', 2, '["componente","fase","operario","maquina","turno"]',
   '{"inicio":"","fin":"","minutos_reales":0}', 0, 0, 0),

  -- 14. informe_costes_ot
  ('informe_costes_ot', N'Informe de Costes OT', N'Resumen de costes reales vs estimados de la OT', 'mecanizado',
   'ot_mecanizado', 1, '["troquel","fecha_cierre"]',
   '{"horas_maquina":0,"horas_mano_obra":0,"material_eur":0,"subcontratacion_eur":0,"total_eur":0}', 0, 0, 1),

  -- 15. dossier_troquel
  ('dossier_troquel', N'Dossier del Troquel', N'Compilacion final de toda la documentacion del troquel', 'mecanizado',
   'ot_mecanizado', 1, '["troquel","cliente","pieza","fecha"]',
   '{"documentos_incluidos":[],"estado_final":""}', 1, 0, 1),

  -- Level 2 - Mantenimiento
  -- 16. ot_mantenimiento
  ('ot_mantenimiento', N'OT Mantenimiento', N'Orden de trabajo de mantenimiento', 'mantenimiento',
   NULL, 0, '["troquel","tipo_mantenimiento","operario","maquina"]',
   '{"descripcion":"","prioridad":3}', 0, 0, 0),

  -- 17. checklist_mantenimiento
  ('checklist_mantenimiento', N'Checklist Mantenimiento', N'Lista de verificacion de mantenimiento', 'mantenimiento',
   'ot_mantenimiento', 1, '["troquel","tipo_mantenimiento"]',
   '{"checks":[]}', 0, 0, 0),

  -- 18. instruccion_afilado
  ('instruccion_afilado', N'Instruccion de Afilado', N'Instrucciones especificas de afilado', 'mantenimiento',
   'ot_mantenimiento', 1, '["troquel","componente","desgaste_mm"]',
   '{"cota_actual":null,"cota_objetivo":null,"pasadas":0}', 0, 0, 0),

  -- 19. hoja_ruta_afilado
  ('hoja_ruta_afilado', N'Hoja de Ruta Afilado', N'Secuencia de fases para afilado', 'mantenimiento',
   'instruccion_afilado', 2, '["componente","maquina"]',
   '{"phases":[]}', 0, 0, 0),

  -- 20. informe_dimensional_afilado
  ('informe_dimensional_afilado', N'Informe Dimensional Afilado', N'Medicion post-afilado', 'mantenimiento',
   'hoja_ruta_afilado', 2, '["componente","cota_final"]',
   '{"mediciones":[],"conforme":null}', 1, 0, 0),

  -- 21. certificado_calibracion
  ('certificado_calibracion', N'Certificado de Calibracion', N'Certificado calibracion equipos de medida', 'mantenimiento',
   NULL, 0, '["equipo","norma","laboratorio","fecha_caducidad"]',
   '{"resultado":"","incertidumbre":""}', 1, 0, 1),

  -- Level 2.5 - Ingenieria
  -- 22. proyecto_troquel
  ('proyecto_troquel', N'Proyecto de Troquel', N'Proyecto completo de diseno de troquel', 'ingenieria',
   NULL, 0, '["cliente","pieza","referencia","responsable"]',
   '{"fases_proyecto":[],"plazo_semanas":0}', 0, 0, 0),

  -- 23. estudio_factibilidad
  ('estudio_factibilidad', N'Estudio de Factibilidad', N'Analisis de viabilidad tecnica', 'ingenieria',
   'proyecto_troquel', 1, '["pieza","material_pieza","espesor","complejidad"]',
   '{"factible":null,"observaciones":"","riesgos":[]}', 1, 1, 1),

  -- 24. estudio_banda
  ('estudio_banda', N'Estudio de Banda', N'Estudio del layout de banda/strip', 'ingenieria',
   'proyecto_troquel', 1, '["pieza","material","espesor","ancho_banda","paso"]',
   '{"aprovechamiento_pct":0,"estaciones":[]}', 0, 0, 0),

  -- 25. bom_troquel
  ('bom_troquel', N'BOM Troquel', N'Lista de materiales del troquel', 'ingenieria',
   'proyecto_troquel', 1, '["troquel","num_componentes"]',
   '{"componentes":[]}', 0, 0, 0),

  -- 26. plano_2d
  ('plano_2d', N'Plano 2D', N'Plano de fabricacion de componente', 'ingenieria',
   'bom_troquel', 2, '["componente","material","tolerancias"]',
   '{"formato":"A3","escala":"1:1","archivo_ref":""}', 1, 0, 0),

  -- 27. programa_cam
  ('programa_cam', N'Programa CAM', N'Programa de mecanizado CAM (WorkNC/VISI)', 'ingenieria',
   'plano_2d', 3, '["componente","software","maquina_destino"]',
   '{"operaciones":[],"tiempo_estimado_min":0}', 0, 0, 0),

  -- 28. amfe
  ('amfe', N'AMFE', N'Analisis modal de fallos y efectos', 'ingenieria',
   'proyecto_troquel', 1, '["pieza","proceso","equipo_amfe"]',
   '{"modos_fallo":[],"rpn_max":0}', 1, 0, 1),

  -- 29. plan_control
  ('plan_control', N'Plan de Control', N'Plan de control de calidad derivado del AMFE', 'ingenieria',
   'amfe', 2, '["pieza","proceso","revision"]',
   '{"caracteristicas":[]}', 1, 1, 1),

  -- 30. presupuesto_troquel
  ('presupuesto_troquel', N'Presupuesto Troquel', N'Presupuesto detallado del troquel', 'ingenieria',
   'bom_troquel', 2, '["troquel","cliente"]',
   '{"materiales_eur":0,"mecanizado_eur":0,"subcontratacion_eur":0,"total_eur":0}', 1, 0, 1),

  -- Level 3 - Produccion
  -- 31. of_produccion
  ('of_produccion', N'OF Produccion', N'Orden de fabricacion de serie', 'produccion',
   NULL, 0, '["pieza","troquel","maquina","cantidad","cliente"]',
   '{"golpes_objetivo":0,"velocidad_gpm":0}', 0, 0, 0),

  -- 32. pauta_control
  ('pauta_control', N'Pauta de Control', N'Pauta de control en produccion (vinculada a plan_control)', 'produccion',
   NULL, 0, '["pieza","troquel","plan_control_ref"]',
   '{"items":[]}', 1, 1, 0),

  -- 33. control_inicio_serie
  ('control_inicio_serie', N'Control Inicio de Serie', N'Verificacion primera pieza antes de producir', 'produccion',
   'of_produccion', 1, '["pieza","troquel","maquina","operario"]',
   '{"mediciones":[],"aprobado":null}', 1, 1, 0),

  -- 34. registro_produccion
  ('registro_produccion', N'Registro de Produccion', N'Registro continuo de produccion en turno', 'produccion',
   'of_produccion', 1, '["pieza","maquina","turno","operario"]',
   '{"golpes_inicio":0,"golpes_fin":0,"piezas_ok":0,"piezas_nok":0}', 0, 0, 0),

  -- 35. control_dimensional_serie
  ('control_dimensional_serie', N'Control Dimensional Serie', N'Control dimensional periodico en serie', 'produccion',
   'of_produccion', 1, '["pieza","golpe_numero","operario"]',
   '{"mediciones":[],"conforme":null}', 0, 0, 0),

  -- 36. parte_turno
  ('parte_turno', N'Parte de Turno', N'Resumen de turno de produccion', 'produccion',
   'of_produccion', 1, '["maquina","turno","operario","fecha"]',
   '{"golpes":0,"paradas_min":0,"oee_pct":0}', 0, 0, 0),

  -- 37. control_final_lote
  ('control_final_lote', N'Control Final de Lote', N'Verificacion final antes de expedicion', 'produccion',
   'of_produccion', 1, '["pieza","lote","cantidad","operario_calidad"]',
   '{"items_checked":[],"aprobado":null}', 1, 1, 0),

  -- 38. certificado_lote
  ('certificado_lote', N'Certificado de Lote', N'Certificado de conformidad del lote', 'produccion',
   'control_final_lote', 2, '["pieza","lote","cliente","norma"]',
   '{"resultado":"conforme","observaciones":""}', 1, 0, 1),

  -- 39. informe_oee
  ('informe_oee', N'Informe OEE', N'Informe de eficiencia global de la OF', 'produccion',
   'of_produccion', 1, '["maquina","of_ref","periodo"]',
   '{"disponibilidad":0,"rendimiento":0,"calidad":0,"oee":0}', 0, 0, 1),

  -- 40. informe_costes_produccion
  ('informe_costes_produccion', N'Informe Costes Produccion', N'Desglose de costes reales de la OF', 'produccion',
   'of_produccion', 1, '["of_ref","pieza","cliente"]',
   '{"material_eur":0,"mano_obra_eur":0,"maquina_eur":0,"total_eur":0,"coste_pieza_eur":0}', 0, 0, 1),

  -- Level 4 - Calidad
  -- 41. no_conformidad
  ('no_conformidad', N'No Conformidad', N'Registro de no conformidad', 'calidad',
   NULL, 0, '["origen","pieza","troquel","severidad"]',
   '{"descripcion":"","accion_inmediata":"","causa_raiz":""}', 0, 0, 0),

  -- 42. informe_8d
  ('informe_8d', N'Informe 8D', N'Informe de resolucion 8 disciplinas', 'calidad',
   'no_conformidad', 1, '["nc_ref","equipo","cliente"]',
   '{"d1_equipo":"","d2_descripcion":"","d3_contencion":"","d4_causa_raiz":"","d5_acciones":"","d6_verificacion":"","d7_prevencion":"","d8_reconocimiento":""}', 1, 0, 1),

  -- 43. ppap_dossier
  ('ppap_dossier', N'Dossier PPAP', N'Dossier PPAP completo para cliente', 'calidad',
   NULL, 0, '["pieza","cliente","nivel_ppap"]',
   '{"elementos":[]}', 1, 0, 1),

  -- Level 5 - Comercial
  -- 44. oferta_comercial
  ('oferta_comercial', N'Oferta Comercial', N'Oferta/presupuesto al cliente', 'comercial',
   NULL, 0, '["cliente","pieza","referencia","comercial"]',
   '{"lineas":[],"total_eur":0,"validez_dias":30}', 0, 0, 1),

  -- 45. pedido_cliente
  ('pedido_cliente', N'Pedido de Cliente', N'Pedido confirmado del cliente', 'comercial',
   'oferta_comercial', 1, '["cliente","oferta_ref","fecha_entrega"]',
   '{"lineas":[],"total_eur":0}', 0, 0, 0),

  -- 46. orden_compra_mp
  ('orden_compra_mp', N'Orden Compra Materia Prima', N'Pedido de materia prima para produccion', 'comercial',
   'of_produccion', 1, '["material","proveedor","cantidad","fecha_necesidad"]',
   '{"lineas":[]}', 0, 0, 0),

  -- 47. albaran_entrega
  ('albaran_entrega', N'Albaran de Entrega', N'Albaran de envio al cliente', 'comercial',
   'of_produccion', 1, '["cliente","pedido_ref","lote","transportista"]',
   '{"lineas":[],"bultos":0,"peso_kg":0}', 0, 0, 1),

  -- 48. factura
  ('factura', N'Factura', N'Factura al cliente', 'comercial',
   'albaran_entrega', 2, '["cliente","albaran_ref","fecha"]',
   '{"lineas":[],"base_eur":0,"iva_eur":0,"total_eur":0}', 0, 0, 1),

  -- 49. informe_rentabilidad
  ('informe_rentabilidad', N'Informe de Rentabilidad', N'Analisis de rentabilidad post-facturacion', 'comercial',
   'factura', 2, '["cliente","pieza","of_ref"]',
   '{"ingreso_eur":0,"coste_eur":0,"margen_pct":0}', 0, 0, 1),

  -- 50. reclamacion_cliente
  ('reclamacion_cliente', N'Reclamacion de Cliente', N'Reclamacion formal del cliente', 'comercial',
   NULL, 0, '["cliente","pieza","of_ref","fecha_reclamacion"]',
   '{"descripcion":"","tipo":"","accion_inmediata":""}', 0, 0, 0)
) AS src (document_type, display_name, description, category, auto_generate_from, cascade_level,
          header_fields, body_template, requires_approval, is_gate, generates_word)
ON tgt.document_type = src.document_type
WHEN NOT MATCHED THEN INSERT (
    document_type, display_name, description, category, auto_generate_from, cascade_level,
    header_fields, body_template, requires_approval, is_gate, generates_word
) VALUES (
    src.document_type, src.display_name, src.description, src.category, src.auto_generate_from, src.cascade_level,
    src.header_fields, src.body_template, src.requires_approval, src.is_gate, src.generates_word
)
WHEN MATCHED THEN UPDATE SET
    display_name = src.display_name,
    description = src.description,
    category = src.category,
    auto_generate_from = src.auto_generate_from,
    cascade_level = src.cascade_level,
    header_fields = src.header_fields,
    body_template = src.body_template,
    requires_approval = src.requires_approval,
    is_gate = src.is_gate,
    generates_word = src.generates_word;
GO

PRINT 'Seeded 50 document type definitions';
GO

-- =============================================================================
-- 4. SP quality.sp_cascade_generate_children
-- =============================================================================
IF OBJECT_ID('quality.sp_cascade_generate_children', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_cascade_generate_children;
GO

CREATE PROCEDURE quality.sp_cascade_generate_children
    @parent_chain_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @parent_type VARCHAR(40), @parent_root_id UNIQUEIDENTIFIER,
            @parent_level INT, @parent_wo_id UNIQUEIDENTIFIER,
            @parent_of_id UNIQUEIDENTIFIER, @parent_die_id UNIQUEIDENTIFIER,
            @parent_component_id UNIQUEIDENTIFIER, @parent_machine_id UNIQUEIDENTIFIER,
            @parent_product_id UNIQUEIDENTIFIER, @parent_customer_id UNIQUEIDENTIFIER,
            @parent_material_id UNIQUEIDENTIFIER, @parent_operator_id UNIQUEIDENTIFIER,
            @parent_header NVARCHAR(MAX), @parent_code VARCHAR(30);

    -- Get parent info
    SELECT @parent_type = document_type, @parent_root_id = chain_root_id,
           @parent_level = chain_level, @parent_wo_id = wo_id,
           @parent_of_id = of_id, @parent_die_id = die_id,
           @parent_component_id = component_id, @parent_machine_id = machine_id,
           @parent_product_id = product_id, @parent_customer_id = customer_id,
           @parent_material_id = material_id, @parent_operator_id = operator_id,
           @parent_header = header_snapshot, @parent_code = document_code
    FROM quality.document_chain
    WHERE id = @parent_chain_id AND is_active = 1;

    IF @parent_type IS NULL
    BEGIN
        RAISERROR('Parent document not found: %s', 16, 1, @parent_chain_id);
        RETURN;
    END

    -- Find child types to auto-generate
    DECLARE @child_types TABLE (
        document_type VARCHAR(40), display_name NVARCHAR(200),
        cascade_level INT, header_fields NVARCHAR(MAX),
        body_template NVARCHAR(MAX), requires_approval BIT,
        is_gate BIT, generates_word BIT
    );

    INSERT INTO @child_types
    SELECT document_type, display_name, cascade_level, header_fields,
           body_template, requires_approval, is_gate, generates_word
    FROM quality.document_type_definitions
    WHERE auto_generate_from = @parent_type AND is_active = 1;

    IF NOT EXISTS (SELECT 1 FROM @child_types)
    BEGIN
        -- No children to generate
        SELECT 0 AS children_created;
        RETURN;
    END

    -- Results table
    DECLARE @results TABLE (doc_type VARCHAR(40), doc_code VARCHAR(30), doc_id UNIQUEIDENTIFIER);

    DECLARE @child_type VARCHAR(40), @child_name NVARCHAR(200), @child_level INT,
            @child_header_fields NVARCHAR(MAX), @child_body NVARCHAR(MAX),
            @child_req_approval BIT, @child_is_gate BIT, @child_gen_word BIT;
    DECLARE @seq_val INT, @new_code VARCHAR(30), @new_id UNIQUEIDENTIFIER;
    DECLARE @position INT = 1;

    DECLARE child_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT document_type, display_name, cascade_level, header_fields,
               body_template, requires_approval, is_gate, generates_word
        FROM @child_types;

    OPEN child_cursor;
    FETCH NEXT FROM child_cursor INTO @child_type, @child_name, @child_level,
          @child_header_fields, @child_body, @child_req_approval, @child_is_gate, @child_gen_word;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- === SPECIAL CASE: hoja_ruta — one per component in the WO's die ===
        IF @child_type = 'hoja_ruta' AND @parent_wo_id IS NOT NULL
        BEGIN
            DECLARE @comp_id UNIQUEIDENTIFIER, @comp_pos CHAR(4), @comp_cat VARCHAR(50);
            DECLARE @tmpl_id UNIQUEIDENTIFIER;

            DECLARE comp_cursor CURSOR LOCAL FAST_FORWARD FOR
                SELECT dc.id, dc.position_code, dc.component_category
                FROM engineering.die_components dc
                WHERE dc.die_id = @parent_die_id AND dc.is_active = 1;

            OPEN comp_cursor;
            FETCH NEXT FROM comp_cursor INTO @comp_id, @comp_pos, @comp_cat;

            WHILE @@FETCH_STATUS = 0
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'HR-' + CAST(@seq_val AS VARCHAR(10));

                -- Find matching template
                SET @tmpl_id = NULL;
                SELECT TOP 1 @tmpl_id = id FROM engineering.machining_templates
                WHERE component_category = @comp_cat AND is_active = 1;

                -- Build header from parent + component
                DECLARE @hr_header NVARCHAR(MAX) = JSON_MODIFY(
                    JSON_MODIFY(
                        JSON_MODIFY(ISNULL(@parent_header, '{}'), '$.componente', @comp_pos),
                        '$.componente_id', CAST(@comp_id AS NVARCHAR(50))
                    ),
                    '$.template_id', CAST(ISNULL(@tmpl_id, '00000000-0000-0000-0000-000000000000') AS NVARCHAR(50))
                );

                -- Build body: phases from template
                DECLARE @phases_json NVARCHAR(MAX) = '{"phases":[]}';
                IF @tmpl_id IS NOT NULL
                BEGIN
                    SELECT @phases_json = '{"phases":' + (
                        SELECT phase_order, phase_name, phase_type, machine_category,
                               estimated_minutes, CAST(is_subcontracted AS INT) AS is_subcontracted,
                               CAST(is_mandatory AS INT) AS is_mandatory
                        FROM engineering.machining_template_phases
                        WHERE template_id = @tmpl_id AND is_active = 1
                        ORDER BY phase_order
                        FOR JSON PATH
                    ) + '}';
                END

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    machine_id, product_id, customer_id, operator_id, material_id,
                    header_snapshot, body_data, status, created_by
                )
                OUTPUT INSERTED.id INTO @results(doc_id)
                VALUES (
                    @new_code, 'hoja_ruta',
                    @child_name + N' - ' + ISNULL(@comp_pos, 'COMP'),
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @comp_id,
                    @parent_machine_id, @parent_product_id, @parent_customer_id,
                    @parent_operator_id, @parent_material_id,
                    @hr_header, @phases_json, 'borrador', @created_by
                );

                UPDATE @results SET doc_type = 'hoja_ruta', doc_code = @new_code
                WHERE doc_type IS NULL;

                SET @position = @position + 1;
                FETCH NEXT FROM comp_cursor INTO @comp_id, @comp_pos, @comp_cat;
            END

            CLOSE comp_cursor;
            DEALLOCATE comp_cursor;
        END
        -- === SPECIAL CASE: pedido_subcontratacion — only for subcontracted phases ===
        ELSE IF @child_type = 'pedido_subcontratacion' AND @parent_type = 'hoja_ruta'
        BEGIN
            -- Check if body has any subcontracted phases
            DECLARE @has_sub BIT = 0;
            IF ISJSON(@parent_header) = 1 OR EXISTS (
                SELECT 1 FROM quality.document_chain
                WHERE id = @parent_chain_id
                AND body_data LIKE '%"is_subcontracted":1%'
            )
                SET @has_sub = 1;

            IF @has_sub = 1
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'PSUB-' + CAST(@seq_val AS VARCHAR(10));

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    machine_id, product_id, customer_id, operator_id,
                    header_snapshot, body_data, status, created_by
                )
                OUTPUT INSERTED.id INTO @results(doc_id)
                VALUES (
                    @new_code, @child_type, @child_name,
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                    @parent_machine_id, @parent_product_id, @parent_customer_id, @parent_operator_id,
                    @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
                );

                UPDATE @results SET doc_type = @child_type, doc_code = @new_code
                WHERE doc_type IS NULL;
                SET @position = @position + 1;
            END
        END
        -- === SPECIAL CASE: programa_cnc — only for CNC phases ===
        ELSE IF @child_type = 'programa_cnc' AND @parent_type = 'hoja_ruta'
        BEGIN
            -- Check phases for CNC type
            IF EXISTS (
                SELECT 1 FROM quality.document_chain
                WHERE id = @parent_chain_id
                AND (body_data LIKE '%"phase_type":"cnc"%'
                     OR body_data LIKE '%"phase_type":"fresado"%'
                     OR body_data LIKE '%"phase_type":"erosion"%'
                     OR body_data LIKE '%"machine_category":"cnc%')
            )
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'CNC-' + CAST(@seq_val AS VARCHAR(10));

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    header_snapshot, body_data, status, created_by
                )
                OUTPUT INSERTED.id INTO @results(doc_id)
                VALUES (
                    @new_code, 'programa_cnc', @child_name,
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                    @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
                );

                UPDATE @results SET doc_type = 'programa_cnc', doc_code = @new_code
                WHERE doc_type IS NULL;
                SET @position = @position + 1;
            END
        END
        -- === GENERAL CASE ===
        ELSE
        BEGIN
            -- Generate code prefix from type
            DECLARE @prefix VARCHAR(10) = UPPER(LEFT(@child_type, 3));
            IF @child_type = 'control_dimensional' SET @prefix = 'CD';
            ELSE IF @child_type = 'control_inicio_serie' SET @prefix = 'CIS';
            ELSE IF @child_type = 'control_final_lote' SET @prefix = 'CFL';
            ELSE IF @child_type = 'certificado_lote' SET @prefix = 'CLOT';
            ELSE IF @child_type = 'registro_produccion' SET @prefix = 'RP';
            ELSE IF @child_type = 'parte_turno' SET @prefix = 'PT';
            ELSE IF @child_type = 'informe_oee' SET @prefix = 'OEE';
            ELSE IF @child_type = 'informe_costes_ot' SET @prefix = 'ICO';
            ELSE IF @child_type = 'informe_costes_produccion' SET @prefix = 'ICP';
            ELSE IF @child_type = 'albaran_salida' SET @prefix = 'AS';
            ELSE IF @child_type = 'albaran_entrada' SET @prefix = 'AE';
            ELSE IF @child_type = 'certificado_tt' SET @prefix = 'CTT';
            ELSE IF @child_type = 'certificado_material' SET @prefix = 'CMAT';
            ELSE IF @child_type = 'certificado_dimensional' SET @prefix = 'CDIM';
            ELSE IF @child_type = 'dossier_troquel' SET @prefix = 'DT';
            ELSE IF @child_type = 'informe_8d' SET @prefix = '8D';
            ELSE IF @child_type = 'albaran_entrega' SET @prefix = 'ALE';
            ELSE IF @child_type = 'informe_rentabilidad' SET @prefix = 'RENT';
            ELSE IF @child_type = 'orden_compra_mp' SET @prefix = 'OCMP';
            ELSE IF @child_type = 'control_dimensional_serie' SET @prefix = 'CDS';

            SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
            SET @new_code = @prefix + '-' + CAST(@seq_val AS VARCHAR(10));

            INSERT INTO quality.document_chain (
                document_code, document_type, title, parent_id, chain_root_id,
                chain_level, chain_position, wo_id, of_id, die_id, component_id,
                machine_id, product_id, customer_id, operator_id, material_id,
                header_snapshot, body_data, status, created_by
            )
            OUTPUT INSERTED.id INTO @results(doc_id)
            VALUES (
                @new_code, @child_type, @child_name,
                @parent_chain_id, @parent_root_id, @child_level, @position,
                @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                @parent_machine_id, @parent_product_id, @parent_customer_id,
                @parent_operator_id, @parent_material_id,
                @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
            );

            UPDATE @results SET doc_type = @child_type, doc_code = @new_code
            WHERE doc_type IS NULL;
            SET @position = @position + 1;
        END

        FETCH NEXT FROM child_cursor INTO @child_type, @child_name, @child_level,
              @child_header_fields, @child_body, @child_req_approval, @child_is_gate, @child_gen_word;
    END

    CLOSE child_cursor;
    DEALLOCATE child_cursor;

    -- Return results
    SELECT COUNT(*) AS children_created FROM @results;
    SELECT doc_type, doc_code, doc_id FROM @results;
END
GO

PRINT 'Created quality.sp_cascade_generate_children';
GO

-- =============================================================================
-- 5. SP quality.sp_generate_ot_cascade
-- =============================================================================
IF OBJECT_ID('quality.sp_generate_ot_cascade', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_generate_ot_cascade;
GO

CREATE PROCEDURE quality.sp_generate_ot_cascade
    @wo_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Check WO exists
    DECLARE @die_id UNIQUEIDENTIFIER, @wo_number VARCHAR(30),
            @assigned_to UNIQUEIDENTIFIER, @machine_id UNIQUEIDENTIFIER,
            @maintenance_type VARCHAR(50), @scheduled_date DATETIME2;

    SELECT @die_id = die_id, @wo_number = wo_number,
           @assigned_to = assigned_to, @machine_id = machine_id,
           @maintenance_type = maintenance_type, @scheduled_date = scheduled_date
    FROM maintenance.work_orders
    WHERE id = @wo_id AND is_active = 1;

    IF @wo_number IS NULL
    BEGIN
        RAISERROR('Work order not found: %s', 16, 1, @wo_id);
        RETURN;
    END

    -- Determine document type based on maintenance_type
    DECLARE @root_type VARCHAR(40) = 'ot_mecanizado';
    IF @maintenance_type NOT IN ('mecanizado', 'fabricacion', 'nuevo')
        SET @root_type = 'ot_mantenimiento';

    -- Build header
    DECLARE @header NVARCHAR(MAX) = (
        SELECT @wo_number AS wo_number,
               CAST(@die_id AS NVARCHAR(50)) AS die_id,
               CAST(@assigned_to AS NVARCHAR(50)) AS assigned_to,
               CAST(@machine_id AS NVARCHAR(50)) AS machine_id,
               @maintenance_type AS maintenance_type,
               FORMAT(@scheduled_date, 'yyyy-MM-dd') AS scheduled_date
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );

    -- Create root doc
    DECLARE @seq_val INT = NEXT VALUE FOR quality.seq_document_code;
    DECLARE @root_code VARCHAR(30) = CASE WHEN @root_type = 'ot_mecanizado' THEN 'OT-' ELSE 'OTM-' END + CAST(@seq_val AS VARCHAR(10));
    DECLARE @root_id UNIQUEIDENTIFIER;

    INSERT INTO quality.document_chain (
        document_code, document_type, title, chain_level, chain_position,
        wo_id, die_id, machine_id, operator_id,
        header_snapshot, body_data, status, created_by
    )
    OUTPUT INSERTED.id
    VALUES (
        @root_code, @root_type,
        CASE WHEN @root_type = 'ot_mecanizado' THEN N'OT Mecanizado' ELSE N'OT Mantenimiento' END + N' - ' + @wo_number,
        0, 1, @wo_id, @die_id, @machine_id, @assigned_to,
        @header, '{"sections":["datos_generales","componentes","planificacion"]}',
        'activo', @created_by
    );

    -- Get the inserted root ID
    SET @root_id = (SELECT TOP 1 id FROM quality.document_chain WHERE document_code = @root_code AND wo_id = @wo_id);

    -- Set chain_root_id = self
    UPDATE quality.document_chain SET chain_root_id = @root_id WHERE id = @root_id;

    -- Generate level 1 children (hoja_ruta, pedido_material, informe_costes_ot, dossier_troquel)
    EXEC quality.sp_cascade_generate_children @root_id, @created_by;

    -- Generate level 2 children for each hoja_ruta
    DECLARE @hr_id UNIQUEIDENTIFIER;
    DECLARE hr_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id FROM quality.document_chain
        WHERE parent_id = @root_id AND document_type = 'hoja_ruta' AND is_active = 1;

    OPEN hr_cursor;
    FETCH NEXT FROM hr_cursor INTO @hr_id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC quality.sp_cascade_generate_children @hr_id, @created_by;
        FETCH NEXT FROM hr_cursor INTO @hr_id;
    END
    CLOSE hr_cursor;
    DEALLOCATE hr_cursor;

    -- Return full tree
    SELECT dc.id, dc.document_code, dc.document_type, dc.title, dc.status,
           dc.chain_level, dc.chain_position, dc.parent_id, dc.chain_root_id
    FROM quality.document_chain dc
    WHERE (dc.chain_root_id = @root_id OR dc.id = @root_id) AND dc.is_active = 1
    ORDER BY dc.chain_level, dc.chain_position;
END
GO

PRINT 'Created quality.sp_generate_ot_cascade';
GO

-- =============================================================================
-- 6. SP quality.sp_generate_of_cascade
-- =============================================================================
IF OBJECT_ID('quality.sp_generate_of_cascade', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_generate_of_cascade;
GO

CREATE PROCEDURE quality.sp_generate_of_cascade
    @of_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Check OF exists
    DECLARE @of_number VARCHAR(30), @die_id UNIQUEIDENTIFIER,
            @machine_id UNIQUEIDENTIFIER, @product_id UNIQUEIDENTIFIER,
            @customer_id UNIQUEIDENTIFIER;

    SELECT @of_number = order_number, @die_id = die_id,
           @machine_id = machine_id, @product_id = product_id
    FROM production.production_orders
    WHERE id = @of_id;

    IF @of_number IS NULL
    BEGIN
        RAISERROR('Production order not found: %s', 16, 1, @of_id);
        RETURN;
    END

    -- Build header
    DECLARE @header NVARCHAR(MAX) = (
        SELECT @of_number AS of_number,
               CAST(@die_id AS NVARCHAR(50)) AS die_id,
               CAST(@machine_id AS NVARCHAR(50)) AS machine_id,
               CAST(@product_id AS NVARCHAR(50)) AS product_id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );

    -- Create root doc
    DECLARE @seq_val INT = NEXT VALUE FOR quality.seq_document_code;
    DECLARE @root_code VARCHAR(30) = 'OF-' + CAST(@seq_val AS VARCHAR(10));
    DECLARE @root_id UNIQUEIDENTIFIER;

    INSERT INTO quality.document_chain (
        document_code, document_type, title, chain_level, chain_position,
        of_id, die_id, machine_id, product_id, customer_id,
        header_snapshot, body_data, status, created_by
    )
    VALUES (
        @root_code, 'of_produccion',
        N'OF Produccion - ' + @of_number,
        0, 1, @of_id, @die_id, @machine_id, @product_id, @customer_id,
        @header, '{"golpes_objetivo":0,"velocidad_gpm":0}',
        'activo', @created_by
    );

    SET @root_id = (SELECT TOP 1 id FROM quality.document_chain WHERE document_code = @root_code AND of_id = @of_id);
    UPDATE quality.document_chain SET chain_root_id = @root_id WHERE id = @root_id;

    -- Auto-link to existing pauta_control if exists
    -- (pautas are created from plan_control, not auto-generated here)

    -- Generate level 1 children (control_inicio_serie, registro_produccion, etc.)
    EXEC quality.sp_cascade_generate_children @root_id, @created_by;

    -- Return full tree
    SELECT dc.id, dc.document_code, dc.document_type, dc.title, dc.status,
           dc.chain_level, dc.chain_position, dc.parent_id, dc.chain_root_id
    FROM quality.document_chain dc
    WHERE (dc.chain_root_id = @root_id OR dc.id = @root_id) AND dc.is_active = 1
    ORDER BY dc.chain_level, dc.chain_position;
END
GO

PRINT 'Created quality.sp_generate_of_cascade';
GO

-- =============================================================================
-- 7. View: quality.v_cascade_progress — progress tracking for cascades
-- =============================================================================
IF OBJECT_ID('quality.v_cascade_progress', 'V') IS NOT NULL
    DROP VIEW quality.v_cascade_progress;
GO

CREATE VIEW quality.v_cascade_progress AS
SELECT
    dc.chain_root_id,
    root.document_code AS root_code,
    root.document_type AS root_type,
    root.title AS root_title,
    root.wo_id,
    root.of_id,
    root.die_id,
    COUNT(*) AS total_documents,
    SUM(CASE WHEN dc.status IN ('aprobado','cerrado') THEN 1 ELSE 0 END) AS completed_documents,
    SUM(CASE WHEN dc.status = 'activo' THEN 1 ELSE 0 END) AS active_documents,
    SUM(CASE WHEN dc.status = 'borrador' THEN 1 ELSE 0 END) AS draft_documents,
    SUM(CASE WHEN dtd.is_gate = 1 AND dc.status NOT IN ('aprobado','cerrado') THEN 1 ELSE 0 END) AS pending_gates,
    SUM(CASE WHEN dtd.generates_word = 1 THEN 1 ELSE 0 END) AS word_documents,
    CAST(
        CASE WHEN COUNT(*) > 0
        THEN (100.0 * SUM(CASE WHEN dc.status IN ('aprobado','cerrado') THEN 1 ELSE 0 END)) / COUNT(*)
        ELSE 0 END
    AS DECIMAL(5,1)) AS progress_pct,
    MIN(dc.created_at) AS cascade_started_at,
    MAX(dc.modified_at) AS last_activity_at
FROM quality.document_chain dc
INNER JOIN quality.document_chain root ON root.id = dc.chain_root_id
LEFT JOIN quality.document_type_definitions dtd ON dtd.document_type = dc.document_type
WHERE dc.is_active = 1 AND root.is_active = 1
GROUP BY dc.chain_root_id, root.document_code, root.document_type, root.title,
         root.wo_id, root.of_id, root.die_id;
GO

PRINT 'Created quality.v_cascade_progress';
GO

-- =============================================================================
-- 8. Migration record
-- =============================================================================
IF OBJECT_ID('dbo.migration_history', 'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name = '111_document_cascade_automation')
        INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success)
        VALUES (111, '111_document_cascade_automation', SYSTEM_USER, SYSUTCDATETIME(), 1);
END
GO

PRINT '=== Migration 111 - Document Cascade Automation - COMPLETE ===';
GO
