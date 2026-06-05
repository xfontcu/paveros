/*
 * Migration 111 FIX — Fix SPs and migration_history insert
 */
SET QUOTED_IDENTIFIER ON;
GO
SET ANSI_NULLS ON;
GO

-- Drop all three SPs
IF OBJECT_ID('quality.sp_cascade_generate_children', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_cascade_generate_children;
GO
IF OBJECT_ID('quality.sp_generate_ot_cascade', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_generate_ot_cascade;
GO
IF OBJECT_ID('quality.sp_generate_of_cascade', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_generate_of_cascade;
GO

-- =============================================================================
-- SP quality.sp_cascade_generate_children (FIXED: THROW instead of RAISERROR)
-- =============================================================================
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
        DECLARE @err_msg1 NVARCHAR(200) = N'Parent document not found: ' + CAST(@parent_chain_id AS NVARCHAR(50));
        THROW 50001, @err_msg1, 1;
    END

    -- Find child types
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
        SELECT 0 AS children_created;
        RETURN;
    END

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
        -- === SPECIAL CASE: hoja_ruta — one per component ===
        IF @child_type = 'hoja_ruta' AND @parent_wo_id IS NOT NULL AND @parent_die_id IS NOT NULL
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

                SET @tmpl_id = NULL;
                SELECT TOP 1 @tmpl_id = id FROM engineering.machining_templates
                WHERE component_category = @comp_cat AND is_active = 1;

                DECLARE @hr_header NVARCHAR(MAX) = JSON_MODIFY(
                    JSON_MODIFY(
                        JSON_MODIFY(ISNULL(@parent_header, '{}'), '$.componente', @comp_pos),
                        '$.componente_id', CAST(@comp_id AS NVARCHAR(50))
                    ),
                    '$.template_id', CAST(ISNULL(@tmpl_id, '00000000-0000-0000-0000-000000000000') AS NVARCHAR(50))
                );

                DECLARE @phases_json NVARCHAR(MAX) = '{"phases":[]}';
                IF @tmpl_id IS NOT NULL
                BEGIN
                    DECLARE @phases_raw NVARCHAR(MAX);
                    SELECT @phases_raw = (
                        SELECT phase_order, phase_name, phase_type, machine_category,
                               estimated_minutes, CAST(is_subcontracted AS INT) AS is_subcontracted,
                               CAST(is_mandatory AS INT) AS is_mandatory
                        FROM engineering.machining_template_phases
                        WHERE template_id = @tmpl_id AND is_active = 1
                        ORDER BY phase_order
                        FOR JSON PATH
                    );
                    IF @phases_raw IS NOT NULL
                        SET @phases_json = '{"phases":' + @phases_raw + '}';
                END

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    machine_id, product_id, customer_id, operator_id, material_id,
                    header_snapshot, body_data, status, created_by
                )
                VALUES (
                    @new_code, 'hoja_ruta',
                    @child_name + N' - ' + ISNULL(RTRIM(@comp_pos), 'COMP'),
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @comp_id,
                    @parent_machine_id, @parent_product_id, @parent_customer_id,
                    @parent_operator_id, @parent_material_id,
                    @hr_header, @phases_json, 'borrador', @created_by
                );

                INSERT INTO @results (doc_type, doc_code, doc_id)
                SELECT 'hoja_ruta', @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;

                SET @position = @position + 1;
                FETCH NEXT FROM comp_cursor INTO @comp_id, @comp_pos, @comp_cat;
            END

            CLOSE comp_cursor;
            DEALLOCATE comp_cursor;
        END
        -- === SPECIAL CASE: pedido_subcontratacion ===
        ELSE IF @child_type = 'pedido_subcontratacion' AND @parent_type = 'hoja_ruta'
        BEGIN
            DECLARE @has_sub BIT = 0;
            DECLARE @parent_body NVARCHAR(MAX);
            SELECT @parent_body = body_data FROM quality.document_chain WHERE id = @parent_chain_id;
            IF @parent_body LIKE '%"is_subcontracted":1%'
                SET @has_sub = 1;

            IF @has_sub = 1
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'PSUB-' + CAST(@seq_val AS VARCHAR(10));

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    header_snapshot, body_data, status, created_by
                )
                VALUES (
                    @new_code, @child_type, @child_name,
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                    @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
                );

                INSERT INTO @results (doc_type, doc_code, doc_id)
                SELECT @child_type, @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;
                SET @position = @position + 1;
            END
        END
        -- === SPECIAL CASE: programa_cnc ===
        ELSE IF @child_type = 'programa_cnc' AND @parent_type = 'hoja_ruta'
        BEGIN
            DECLARE @parent_body2 NVARCHAR(MAX);
            SELECT @parent_body2 = body_data FROM quality.document_chain WHERE id = @parent_chain_id;
            IF @parent_body2 LIKE '%"phase_type":"cnc"%'
               OR @parent_body2 LIKE '%"phase_type":"fresado"%'
               OR @parent_body2 LIKE '%"phase_type":"erosion"%'
               OR @parent_body2 LIKE '%"machine_category":"cnc%'
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'CNC-' + CAST(@seq_val AS VARCHAR(10));

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    header_snapshot, body_data, status, created_by
                )
                VALUES (
                    @new_code, 'programa_cnc', @child_name,
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                    @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
                );

                INSERT INTO @results (doc_type, doc_code, doc_id)
                SELECT 'programa_cnc', @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;
                SET @position = @position + 1;
            END
        END
        -- === GENERAL CASE ===
        ELSE
        BEGIN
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
            ELSE IF @child_type = 'parte_trabajo' SET @prefix = 'PTR';
            ELSE IF @child_type = 'checklist_mantenimiento' SET @prefix = 'CHK';
            ELSE IF @child_type = 'instruccion_afilado' SET @prefix = 'IAF';
            ELSE IF @child_type = 'hoja_ruta_afilado' SET @prefix = 'HRA';
            ELSE IF @child_type = 'informe_dimensional_afilado' SET @prefix = 'IDA';
            ELSE IF @child_type = 'estudio_factibilidad' SET @prefix = 'EF';
            ELSE IF @child_type = 'estudio_banda' SET @prefix = 'EB';
            ELSE IF @child_type = 'bom_troquel' SET @prefix = 'BOM';
            ELSE IF @child_type = 'plano_2d' SET @prefix = 'P2D';
            ELSE IF @child_type = 'programa_cam' SET @prefix = 'CAM';
            ELSE IF @child_type = 'plan_control' SET @prefix = 'PC';
            ELSE IF @child_type = 'presupuesto_troquel' SET @prefix = 'PRE';
            ELSE IF @child_type = 'pedido_cliente' SET @prefix = 'PED';

            SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
            SET @new_code = @prefix + '-' + CAST(@seq_val AS VARCHAR(10));

            INSERT INTO quality.document_chain (
                document_code, document_type, title, parent_id, chain_root_id,
                chain_level, chain_position, wo_id, of_id, die_id, component_id,
                machine_id, product_id, customer_id, operator_id, material_id,
                header_snapshot, body_data, status, created_by
            )
            VALUES (
                @new_code, @child_type, @child_name,
                @parent_chain_id, @parent_root_id, @child_level, @position,
                @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                @parent_machine_id, @parent_product_id, @parent_customer_id,
                @parent_operator_id, @parent_material_id,
                @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
            );

            INSERT INTO @results (doc_type, doc_code, doc_id)
            SELECT @child_type, @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;
            SET @position = @position + 1;
        END

        FETCH NEXT FROM child_cursor INTO @child_type, @child_name, @child_level,
              @child_header_fields, @child_body, @child_req_approval, @child_is_gate, @child_gen_word;
    END

    CLOSE child_cursor;
    DEALLOCATE child_cursor;

    SELECT COUNT(*) AS children_created FROM @results;
    SELECT doc_type, doc_code, doc_id FROM @results;
END
GO

PRINT 'Created quality.sp_cascade_generate_children (FIXED)';
GO

-- =============================================================================
-- SP quality.sp_generate_ot_cascade (FIXED)
-- =============================================================================
CREATE PROCEDURE quality.sp_generate_ot_cascade
    @wo_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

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
        DECLARE @err_msg2 NVARCHAR(200) = N'Work order not found: ' + CAST(@wo_id AS NVARCHAR(50));
        THROW 50002, @err_msg2, 1;
    END

    DECLARE @root_type VARCHAR(40) = 'ot_mecanizado';
    IF @maintenance_type NOT IN ('mecanizado', 'fabricacion', 'nuevo')
        SET @root_type = 'ot_mantenimiento';

    DECLARE @header NVARCHAR(MAX) = (
        SELECT @wo_number AS wo_number,
               CAST(@die_id AS NVARCHAR(50)) AS die_id,
               CAST(@assigned_to AS NVARCHAR(50)) AS assigned_to,
               CAST(@machine_id AS NVARCHAR(50)) AS machine_id,
               @maintenance_type AS maintenance_type,
               FORMAT(@scheduled_date, 'yyyy-MM-dd') AS scheduled_date
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );

    DECLARE @seq_val INT = NEXT VALUE FOR quality.seq_document_code;
    DECLARE @root_code VARCHAR(30) = CASE WHEN @root_type = 'ot_mecanizado' THEN 'OT-' ELSE 'OTM-' END + CAST(@seq_val AS VARCHAR(10));
    DECLARE @root_id UNIQUEIDENTIFIER;

    INSERT INTO quality.document_chain (
        document_code, document_type, title, chain_level, chain_position,
        wo_id, die_id, machine_id, operator_id,
        header_snapshot, body_data, status, created_by
    )
    VALUES (
        @root_code, @root_type,
        CASE WHEN @root_type = 'ot_mecanizado' THEN N'OT Mecanizado' ELSE N'OT Mantenimiento' END + N' - ' + @wo_number,
        0, 1, @wo_id, @die_id, @machine_id, @assigned_to,
        @header, '{"sections":["datos_generales","componentes","planificacion"]}',
        'activo', @created_by
    );

    SET @root_id = (SELECT TOP 1 id FROM quality.document_chain WHERE document_code = @root_code AND wo_id = @wo_id);
    UPDATE quality.document_chain SET chain_root_id = @root_id WHERE id = @root_id;

    EXEC quality.sp_cascade_generate_children @root_id, @created_by;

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

    SELECT dc.id, dc.document_code, dc.document_type, dc.title, dc.status,
           dc.chain_level, dc.chain_position, dc.parent_id, dc.chain_root_id
    FROM quality.document_chain dc
    WHERE (dc.chain_root_id = @root_id OR dc.id = @root_id) AND dc.is_active = 1
    ORDER BY dc.chain_level, dc.chain_position;
END
GO

PRINT 'Created quality.sp_generate_ot_cascade (FIXED)';
GO

-- =============================================================================
-- SP quality.sp_generate_of_cascade (FIXED: po_number, workcenter_id)
-- =============================================================================
CREATE PROCEDURE quality.sp_generate_of_cascade
    @of_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @of_number VARCHAR(30), @die_id UNIQUEIDENTIFIER,
            @workcenter_id UNIQUEIDENTIFIER, @product_id UNIQUEIDENTIFIER,
            @customer_id UNIQUEIDENTIFIER;

    SELECT @of_number = po_number, @die_id = die_id,
           @workcenter_id = workcenter_id, @product_id = product_id,
           @customer_id = customer_id
    FROM production.production_orders
    WHERE id = @of_id;

    IF @of_number IS NULL
    BEGIN
        DECLARE @err_msg3 NVARCHAR(200) = N'Production order not found: ' + CAST(@of_id AS NVARCHAR(50));
        THROW 50003, @err_msg3, 1;
    END

    DECLARE @header NVARCHAR(MAX) = (
        SELECT @of_number AS po_number,
               CAST(@die_id AS NVARCHAR(50)) AS die_id,
               CAST(@workcenter_id AS NVARCHAR(50)) AS workcenter_id,
               CAST(@product_id AS NVARCHAR(50)) AS product_id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );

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
        0, 1, @of_id, @die_id, @workcenter_id, @product_id, @customer_id,
        @header, '{"golpes_objetivo":0,"velocidad_gpm":0}',
        'activo', @created_by
    );

    SET @root_id = (SELECT TOP 1 id FROM quality.document_chain WHERE document_code = @root_code AND of_id = @of_id);
    UPDATE quality.document_chain SET chain_root_id = @root_id WHERE id = @root_id;

    EXEC quality.sp_cascade_generate_children @root_id, @created_by;

    SELECT dc.id, dc.document_code, dc.document_type, dc.title, dc.status,
           dc.chain_level, dc.chain_position, dc.parent_id, dc.chain_root_id
    FROM quality.document_chain dc
    WHERE (dc.chain_root_id = @root_id OR dc.id = @root_id) AND dc.is_active = 1
    ORDER BY dc.chain_level, dc.chain_position;
END
GO

PRINT 'Created quality.sp_generate_of_cascade (FIXED)';
GO

-- =============================================================================
-- Fix migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name = '111_document_cascade_automation')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES (111, '111_document_cascade_automation', 'cascade_v1', SYSTEM_USER, SYSUTCDATETIME(), 1);
GO

PRINT '=== Migration 111 FIX COMPLETE ===';
GO
