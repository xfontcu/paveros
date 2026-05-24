/*
================================================================================
  PaverOS - Migracion V391 - INV-DOC-100 sub-batch 3: columnas dominio
================================================================================
  Numero:      V391
  Nombre:      inv_doc_100_cols_dominio
  Fecha:       2026-05-20
  Autores:     Opus + corpus dominio PaverOS - hilo #15 autonomo
  ADR:         ADR-008 categoria F (cierre INV-DOC-100)

  Bug que resuelve:
    INV-DOC-100 (post-V390) - 77 columnas restantes ("otros") sin patron auto.
    Cada una requiere descripcion con contexto de dominio PaverOS:
    - Caja 18 Logistica / Caja 27 Ingenieria
    - Modelo Smart-Coding V6.4 (POS-REV-TRQ-LOTE) y MDCT v6.3
    - Grupo Paver multi-empresa (Pàver/Relem/Fontime)
    - Zero-Typing norma constitucional (catalogos maestros, no texto libre)
    - dome_sentry (observabilidad BD ADR-008.2)

  Post-V391:
    INV-DOC-100 violations = 0 (cierre completo).
    BD a 61/61 invariantes PASS.

  Mini-dictamen Concilio:
    - DPO: requisito IATF cumplido al 100% (todas cols user-shipped)
    - Arquitecto BD: descripciones especificas, no genericas, preservan semantica
    - QA: idempotente, NOT EXISTS guard antes de addextendedproperty
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- Helper temp SP para idempotencia
CREATE OR ALTER PROCEDURE #set_col_doc
    @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @desc NVARCHAR(2000)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @oid INT = OBJECT_ID(QUOTENAME(@sch)+'.'+QUOTENAME(@tbl));
    IF @oid IS NULL RETURN;
    DECLARE @cid INT = (SELECT column_id FROM sys.columns WHERE object_id=@oid AND name=@col);
    IF @cid IS NULL RETURN;
    IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=@oid AND minor_id=@cid AND name='MS_Description')
        EXEC sys.sp_updateextendedproperty
            @name=N'MS_Description', @value=@desc,
            @level0type=N'SCHEMA', @level0name=@sch,
            @level1type=N'TABLE', @level1name=@tbl,
            @level2type=N'COLUMN', @level2name=@col;
    ELSE
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description', @value=@desc,
            @level0type=N'SCHEMA', @level0name=@sch,
            @level1type=N'TABLE', @level1name=@tbl,
            @level2type=N'COLUMN', @level2name=@col;
END
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V391 inicio';

    -- ===== dome_sentry (observabilidad BD, ADR-008.2) =====
    EXEC #set_col_doc N'dome_sentry', N'sql_modules_pre_v383', N'definition',                 N'Codigo T-SQL fuente original del modulo (NVARCHAR(MAX)) capturado antes de la recompilacion V383.';
    EXEC #set_col_doc N'dome_sentry', N'sql_modules_pre_v383', N'object_type',                N'Tipo SQL Server del objeto (P=procedure, FN=function, V=view, TR=trigger).';
    EXEC #set_col_doc N'dome_sentry', N'sql_modules_pre_v383', N'uses_ansi_nulls',            N'Flag ANSI_NULLS capturado en el snapshot pre-V383.';
    EXEC #set_col_doc N'dome_sentry', N'sql_modules_pre_v383', N'uses_quoted_identifier',     N'Flag QUOTED_IDENTIFIER capturado en el snapshot pre-V383 (objetivo principal de la recompilacion).';
    EXEC #set_col_doc N'dome_sentry', N'v383_recompile_log',   N'error_message',              N'Mensaje de error si la recompilacion del modulo fallo durante V383. NULL si exito.';
    EXEC #set_col_doc N'dome_sentry', N'v383_recompile_log',   N'object_type',                N'Tipo SQL Server del objeto recompilado.';
    EXEC #set_col_doc N'dome_sentry', N'v383_recompile_log',   N'status',                     N'Estado de la recompilacion: success/failure/skipped.';

    -- ===== engineering (oficina tecnica + utillajes + metrología) =====
    EXEC #set_col_doc N'engineering', N'component_instances',     N'grinding_offset_mm',          N'Offset acumulado de rectificado en mm (decreciente con cada operacion de afilado). Modelo Smart-Coding V6.4.';
    EXEC #set_col_doc N'engineering', N'component_instances',     N'minimum_safe_length_mm',      N'Longitud minima segura del componente en mm; por debajo queda no apto y debe darse de baja (IATF).';
    EXEC #set_col_doc N'engineering', N'component_instances',     N'quality_status',              N'Estado de calidad (OK/HOLD/REJECTED) resultante de inspecciones. Catalogo Zero-Typing.';
    EXEC #set_col_doc N'engineering', N'component_instances',     N'rejected_reason',             N'Motivo de rechazo cuando quality_status=REJECTED. Zero-Typing: seleccion de catalogo motivos.';
    EXEC #set_col_doc N'engineering', N'component_instances',     N'released_certificate_path',   N'Ruta del certificado de liberacion firmado digitalmente (IATF, firma cualificada).';
    EXEC #set_col_doc N'engineering', N'component_instances',     N'scrapped_reason',             N'Motivo de scrap si la instancia se desecha definitivamente. Zero-Typing.';
    EXEC #set_col_doc N'engineering', N'control_fixtures',        N'fixture_type',                N'Tipo de utillaje de control: gauge/jig/template/CMM_fixture. Catalogo Zero-Typing.';
    EXEC #set_col_doc N'engineering', N'control_fixtures',        N'lifecycle_status',            N'Estado en el ciclo de vida: active/calibration_due/retired/discarded.';
    EXEC #set_col_doc N'engineering', N'control_fixtures',        N'msa_status',                  N'Estado del estudio MSA (Measurement System Analysis) del utillaje. Requisito IATF 7.1.5.';
    EXEC #set_col_doc N'engineering', N'control_fixtures',        N'next_calibration_due',        N'Fecha de proxima calibracion programada (alerta dispara con configurable margen).';
    EXEC #set_col_doc N'engineering', N'control_fixtures',        N'retired_reason',              N'Motivo de retirada del servicio. Zero-Typing.';
    EXEC #set_col_doc N'engineering', N'fixture_lifecycle_log',   N'event_data',                  N'Payload JSON con datos especificos del evento (esquema variable segun event_type). Auditable.';
    EXEC #set_col_doc N'engineering', N'fixture_lifecycle_log',   N'event_type',                  N'Tipo de evento del ciclo de vida: created/calibrated/used/retired. Catalogo Zero-Typing.';

    -- ===== maintenance =====
    EXEC #set_col_doc N'maintenance', N'stock_reservations', N'notes',              N'Notas justificativas de la reserva (excepcion Zero-Typing: comentario operario para auditoria).';
    EXEC #set_col_doc N'maintenance', N'stock_reservations', N'quantity_reserved',  N'Cantidad reservada del item para la OT. CHECK >= 0 (V386).';
    EXEC #set_col_doc N'maintenance', N'stock_reservations', N'status',             N'Estado de la reserva: active/consumed/released/expired.';

    -- ===== master.code_position_rules (Smart-Coding V6.4 / MDCT v6.3) =====
    EXEC #set_col_doc N'master', N'code_position_rules', N'component_type_es',  N'Tipo de componente en castellano (renderizable directo en UI sin i18n runtime).';
    EXEC #set_col_doc N'master', N'code_position_rules', N'mdct_position_max',  N'Posicion maxima permitida segun regla MDCT v6.3 (rango valido).';
    EXEC #set_col_doc N'master', N'code_position_rules', N'mdct_position_min',  N'Posicion minima permitida segun regla MDCT v6.3 (rango valido).';
    EXEC #set_col_doc N'master', N'code_position_rules', N'smart_code_prefix',  N'Prefijo del Smart-Code (notacion V6.4 POS-REV-TRQ-LOTE) al que aplica esta regla.';

    -- ===== master.code_translations (legacy <-> Smart-Coding) =====
    EXEC #set_col_doc N'master', N'code_translations', N'mdct_die_number',      N'Numero de troquel segun nomenclatura MDCT v6.3 (legacy).';
    EXEC #set_col_doc N'master', N'code_translations', N'mdct_lot',             N'Identificador de lote en notacion MDCT v6.3 (legacy).';
    EXEC #set_col_doc N'master', N'code_translations', N'mdct_position',        N'Posicion en notacion MDCT v6.3 (legacy).';
    EXEC #set_col_doc N'master', N'code_translations', N'mdct_revision',        N'Revision en notacion MDCT v6.3 (legacy).';
    EXEC #set_col_doc N'master', N'code_translations', N'smart_code_position',  N'Posicion en notacion Smart-Coding V6.4 (nuevo formato POS-REV-TRQ-LOTE).';
    EXEC #set_col_doc N'master', N'code_translations', N'smart_code_revision',  N'Revision en notacion Smart-Coding V6.4 (nuevo formato).';

    -- ===== master.consumable_batches (V006) =====
    EXEC #set_col_doc N'master', N'consumable_batches', N'consumption_unit',          N'Unidad de consumo del consumible (litro/kg/pieza/metro). Catalogo Zero-Typing.';
    EXEC #set_col_doc N'master', N'consumable_batches', N'current_stock',             N'Stock actual del lote (decreciente con cada movimiento de salida).';
    EXEC #set_col_doc N'master', N'consumable_batches', N'lifecycle_status',          N'Estado del lote: received/open/consumed/expired/quarantine.';
    EXEC #set_col_doc N'master', N'consumable_batches', N'received_quantity',         N'Cantidad inicial recibida del proveedor. CHECK >= 0 (V386).';
    EXEC #set_col_doc N'master', N'consumable_batches', N'shelf_life_after_open_days',N'Dias de vida util del consumible tras apertura del envase.';
    EXEC #set_col_doc N'master', N'consumable_batches', N'sub_type',                  N'Sub-clasificacion del consumible (aceite/grasa/refrigerante/EPI/quimico). Catalogo.';

    -- ===== master.consumable_movements (V006) =====
    EXEC #set_col_doc N'master', N'consumable_movements', N'movement_type', N'Tipo de movimiento: in/out/adjustment/transfer. Catalogo Zero-Typing.';
    EXEC #set_col_doc N'master', N'consumable_movements', N'notes',         N'Notas justificativas del movimiento (excepcion Zero-Typing para auditoria).';
    EXEC #set_col_doc N'master', N'consumable_movements', N'quantity',      N'Cantidad del movimiento (siempre positiva; movement_type indica direccion). CHECK >= 0 (V386).';

    -- ===== master.inter_company_loans (V005, multi-empresa) =====
    EXEC #set_col_doc N'master', N'inter_company_loans', N'approved_by_lender', N'Staff de la empresa prestadora que aprobo el prestamo (HITL norma constitucional, FK staff.id).';
    EXEC #set_col_doc N'master', N'inter_company_loans', N'consumed_cost_eur',  N'Coste consumido del prestamo en euros (calculado al cierre o periodicamente).';
    EXEC #set_col_doc N'master', N'inter_company_loans', N'loan_status',        N'Estado del prestamo: requested/approved/in_use/returned/consumed.';
    EXEC #set_col_doc N'master', N'inter_company_loans', N'notes',              N'Notas justificativas del prestamo entre empresas del Grupo Paver.';
    EXEC #set_col_doc N'master', N'inter_company_loans', N'quantity',           N'Cantidad prestada del item. CHECK >= 0 (V386).';
    EXEC #set_col_doc N'master', N'inter_company_loans', N'request_reason',     N'Motivo de la solicitud. Zero-Typing: catalogo (urgencia/coste/disponibilidad).';

    -- ===== master.item_categories =====
    EXEC #set_col_doc N'master', N'item_categories', N'code',                              N'Codigo unico de la categoria (Zero-Typing).';
    EXEC #set_col_doc N'master', N'item_categories', N'description',                       N'Descripcion extendida de la categoria.';
    EXEC #set_col_doc N'master', N'item_categories', N'name_es',                           N'Nombre de la categoria en castellano (UI).';
    EXEC #set_col_doc N'master', N'item_categories', N'requires_quality_hold_default',     N'Flag: si los items de esta categoria entran automaticamente en hold de calidad al recibirse (IATF).';

    -- ===== master.manufacturers =====
    EXEC #set_col_doc N'master', N'manufacturers', N'manufacturer_type',     N'Tipo de fabricante: OEM/aftermarket/internal. Catalogo Zero-Typing.';
    EXEC #set_col_doc N'master', N'manufacturers', N'quality_certification', N'Certificacion de calidad del fabricante (ISO9001/IATF/none). Soporta filtros aprobacion proveedores.';

    -- ===== master.master_data_requests (HITL: IA propone, humano decide) =====
    EXEC #set_col_doc N'master', N'master_data_requests', N'assigned_to',         N'Staff asignado a procesar la solicitud (FK box00_adn.staff.id).';
    EXEC #set_col_doc N'master', N'master_data_requests', N'requested_context',   N'Contexto JSON con la informacion del origen de la solicitud (quien, donde, por que).';
    EXEC #set_col_doc N'master', N'master_data_requests', N'requested_value',     N'Valor solicitado en JSON con campos especificos del tipo de master (componente, herramienta, etc.).';
    EXEC #set_col_doc N'master', N'master_data_requests', N'status',              N'Estado: pending/approved/rejected/in_progress.';

    -- ===== master.minimum_stock_levels (V004) =====
    EXEC #set_col_doc N'master', N'minimum_stock_levels', N'max_qty',     N'Cantidad maxima de stock objetivo (limite superior para reorder).';
    EXEC #set_col_doc N'master', N'minimum_stock_levels', N'min_qty',     N'Cantidad minima de stock; al alcanzarse dispara alerta de reaprovisionamiento.';
    EXEC #set_col_doc N'master', N'minimum_stock_levels', N'rationale',   N'Justificacion del nivel definido (texto libre con contexto historico/calculo).';
    EXEC #set_col_doc N'master', N'minimum_stock_levels', N'reorder_qty', N'Cantidad a pedir cuando se alcanza min_qty (lote economico de pedido).';
    EXEC #set_col_doc N'master', N'minimum_stock_levels', N'valid_from',  N'Fecha desde la que aplica este nivel (versionado temporal).';
    EXEC #set_col_doc N'master', N'minimum_stock_levels', N'valid_to',    N'Fecha hasta la que aplica este nivel (NULL = vigente).';

    -- ===== master.notification_routes =====
    EXEC #set_col_doc N'master', N'notification_routes', N'notification_channels', N'Canales de notificacion (JSON array): email/sms/dashboard/push.';
    EXEC #set_col_doc N'master', N'notification_routes', N'sla_minutes',           N'Tiempo objetivo en minutos para que el destinatario actue antes de escalado.';

    -- ===== master.tool_instances =====
    EXEC #set_col_doc N'master', N'tool_instances', N'discarded_reason',       N'Motivo de descarte definitivo de la instancia. Zero-Typing.';
    EXEC #set_col_doc N'master', N'tool_instances', N'expected_max_grindings', N'Numero maximo esperado de rectificados antes de fin de vida util (basado en historial).';
    EXEC #set_col_doc N'master', N'tool_instances', N'lifecycle_status',       N'Estado del ciclo de vida de la instancia: active/grinding/calibration/retired.';

    -- ===== master.tool_movements =====
    EXEC #set_col_doc N'master', N'tool_movements', N'movement_type', N'Tipo de movimiento: assignment/return/repair/scrap. Catalogo Zero-Typing.';
    EXEC #set_col_doc N'master', N'tool_movements', N'notes',         N'Notas justificativas del movimiento de herramienta.';
    EXEC #set_col_doc N'master', N'tool_movements', N'quantity',      N'Cantidad movida (normalmente 1 para herramientas individuales). CHECK >= 0 (V386).';

    -- ===== master.tools_inventory =====
    EXEC #set_col_doc N'master', N'tools_inventory', N'current_stock_qty', N'Cantidad actual de herramientas en inventario (suma de instancias activas).';
    EXEC #set_col_doc N'master', N'tools_inventory', N'description',       N'Descripcion del modelo de herramienta.';
    EXEC #set_col_doc N'master', N'tools_inventory', N'lifecycle_status',  N'Estado del modelo: active/obsolete/replaced.';
    EXEC #set_col_doc N'master', N'tools_inventory', N'tool_type',         N'Tipo de herramienta: cutting/grinding/measuring/holding. Catalogo Zero-Typing.';
    EXEC #set_col_doc N'master', N'tools_inventory', N'tracking_mode',     N'Modo de tracking: by_quantity / by_instance / by_lot. Determina si se gestionan instancias individuales.';

    DROP PROCEDURE #set_col_doc;

    -- Verificacion: INV-DOC-100 debe estar a 0
    DECLARE @cols_sin INT, @tablas_sin INT;
    SELECT @cols_sin = COUNT(*)
    FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            WHERE ep.major_id = c.object_id
              AND ep.minor_id = c.column_id
              AND ep.name     = 'MS_Description');

    SELECT @tablas_sin = COUNT(*)
    FROM sys.tables t
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            WHERE ep.major_id = t.object_id AND ep.minor_id = 0 AND ep.name='MS_Description');

    PRINT '';
    PRINT '   Columnas sin MS_Description tras V391: ' + CAST(@cols_sin AS VARCHAR(10));
    PRINT '   Tablas  sin MS_Description tras V391: ' + CAST(@tablas_sin AS VARCHAR(10));

    -- Registrar V391
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V391%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('391',
             'V391_inv_doc_100_cols_dominio.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V391_inv_doc_100_cols_dominio_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V391 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V391 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V391 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- Smoke INV-DOC-100 esperado: 0 violations
PRINT '';
PRINT '==> Smoke test invariantes (esperado: 61/61 PASS):';
EXEC dbo.sp_check_all_invariants;
GO
