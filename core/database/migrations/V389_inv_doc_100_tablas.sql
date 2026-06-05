/*
================================================================================
  PaverOS - Migracion V389 - INV-DOC-100 sub-batch 1: descripciones tablas
================================================================================
  Numero:      V389
  Nombre:      inv_doc_100_tablas
  Fecha:       2026-05-20
  Autores:     Opus (corpus dominio PaverOS) - hilo #15 autonomo
  ADR:         ADR-008 categoria F (documentacion 100% gate V278)

  Bug que resuelve:
    INV-DOC-100 "Documentation 100% gate" - 229 objetos sin MS_Description.
    De los 229: 18 son TABLAS, 211 son COLUMNAS (sub-batches 2-3).
    Esta migracion cubre las 18 tablas.

  Origen descripciones:
    Basadas en corpus PaverOS:
    - Memoria [[project-paveros-modelo-v64-smart-coding]] (POS-REV-TRQ-LOTE)
    - Memoria [[project-paveros-recambios-inventario]] (Caja 18 Logística)
    - Memoria [[project-paveros-estructura-organizativa]] (Páver/Relem/Fontime)
    - Sesiones V004/V005/V006 (consumibles, prestamos, herramientas)
    - Sesion 2026-05-19 V381 (stock_reservations recovery)
    - Sub-acciones ADR-008.2 (V383 recompile, dome_sentry)

  Verificacion:
    Post-V389: 18 -> 0 tablas sin MS_Description. INV-DOC-100 violations debe
    bajar de 229 a 211 (solo columnas).

  Mini-dictamen Concilio:
    - DPO: requisito IATF cubierto para tablas (auditoria externa OK)
    - Arquitecto BD: sp_addextendedproperty es la mecanica correcta SQL Server
    - QA: idempotente via fn_check_property (si ya existe MERGE no-op)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- Helper: addextendedproperty o updateextendedproperty segun exista
CREATE OR ALTER PROCEDURE #set_table_doc
    @schema NVARCHAR(128),
    @table  NVARCHAR(128),
    @desc   NVARCHAR(2000)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @oid INT = OBJECT_ID(QUOTENAME(@schema)+'.'+QUOTENAME(@table));
    IF @oid IS NULL
    BEGIN
        PRINT '   [SKIP] tabla no existe: ' + @schema + '.' + @table;
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=@oid AND minor_id=0 AND name='MS_Description')
    BEGIN
        EXEC sys.sp_updateextendedproperty
            @name=N'MS_Description', @value=@desc,
            @level0type=N'SCHEMA', @level0name=@schema,
            @level1type=N'TABLE',  @level1name=@table;
        PRINT '   [UPD] ' + @schema + '.' + @table;
    END
    ELSE
    BEGIN
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description', @value=@desc,
            @level0type=N'SCHEMA', @level0name=@schema,
            @level1type=N'TABLE',  @level1name=@table;
        PRINT '   [ADD] ' + @schema + '.' + @table;
    END
END
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V389 inicio';

    -- dome_sentry (monitoring/observabilidad BD)
    EXEC #set_table_doc N'dome_sentry', N'sql_modules_pre_v383',
        N'Snapshot del codigo (definition) de modulos T-SQL ANTES de V383 (recompile masiva QUOTED_IDENTIFIER). Soporte ADR-008.2 para rollback selectivo si V383 hubiese roto algo.';
    EXEC #set_table_doc N'dome_sentry', N'v383_recompile_log',
        N'Log de cada modulo T-SQL recompilado por V383 (QUOTED_IDENTIFIER ON). Captura status (success/failure), tiempo y errores. Soporte ADR-008.2.';

    -- engineering (oficina tecnica + utillajes + metrología)
    EXEC #set_table_doc N'engineering', N'control_fixtures',
        N'Utillajes de control de la celula de metrologia (Caja 18 Logistica/Caja 27 Ingenieria). Asocia un fixture a la pieza/proceso que valida. Trazabilidad IATF.';
    EXEC #set_table_doc N'engineering', N'fixture_lifecycle_log',
        N'Historial del ciclo de vida de cada utillaje de control: cambios de estado (creado/calibrado/en_uso/retirado), eventos y responsables. Trazabilidad IATF.';

    -- maintenance (mantenimiento + reservas stock)
    EXEC #set_table_doc N'maintenance', N'stock_reservations',
        N'Reservas de stock vinculadas a ordenes de trabajo de mantenimiento. Bloquea cantidad reservada hasta que la OT consume o libera el stock. Recuperada en V381 (ADR-006).';

    -- master (master data multi-empresa Pàver/Relem/Fontime)
    EXEC #set_table_doc N'master', N'code_position_rules',
        N'Reglas de codificacion de posicion segun MDCT v6.3 (Modelo Smart-Coding V6.4 POS-REV-TRQ-LOTE). Define como se construye el codigo de posicion de cada componente.';
    EXEC #set_table_doc N'master', N'code_translations',
        N'Traducciones entre codigos legacy y codigos PaverOS actuales. Permite migracion gradual de datos heredados (ej. nomenclatura caja16_maint -> maintenance/master).';
    EXEC #set_table_doc N'master', N'consumable_batches',
        N'Lotes de consumibles recibidos del proveedor. Cantidad recibida, fecha, proveedor, certificado calidad. Base para trazabilidad consumibles (V006).';
    EXEC #set_table_doc N'master', N'consumable_movements',
        N'Movimientos de stock de consumibles (entrada/salida/ajuste). Vinculado a consumable_batches via FK. Auditable para IATF (V006).';
    EXEC #set_table_doc N'master', N'inter_company_loans',
        N'Prestamos de componentes/herramientas entre las 3 empresas del Grupo Paver (Pàver/Relem/Fontime). Ingenieria es compartida entre las 3 (V005, ADR estructura organizativa).';
    EXEC #set_table_doc N'master', N'item_categories',
        N'Categorias jerarquicas de items maestros (componentes, consumibles, herramientas). Soporte para agrupacion en kardex y reportes Smart-Coding.';
    EXEC #set_table_doc N'master', N'manufacturers',
        N'Catalogo de fabricantes (origen) de items. Distinto de suppliers (proveedor directo): un fabricante puede tener multiples proveedores intermediarios.';
    EXEC #set_table_doc N'master', N'master_data_requests',
        N'Solicitudes de creacion/modificacion de datos maestros pendientes de aprobacion. HITL: IA propone, humano (Director o delegado) decide.';
    EXEC #set_table_doc N'master', N'minimum_stock_levels',
        N'Niveles minimos de stock por item y ubicacion. Dispara alertas cuando stock cae bajo el minimo. Base para reaprovisionamiento automatico (V004).';
    EXEC #set_table_doc N'master', N'notification_routes',
        N'Rutas de notificacion por tipo de evento: a quien notificar (rol/departamento), por que canal (email/SMS/dashboard) y cuando (umbral). Zero-Typing: no se escribe destinatario libre.';
    EXEC #set_table_doc N'master', N'tool_instances',
        N'Instancias fisicas individuales de herramientas (numero de serie, ubicacion actual, estado calibracion). Distinto de tools_inventory (catalogo modelo) (V006).';
    EXEC #set_table_doc N'master', N'tool_movements',
        N'Movimientos de herramientas entre ubicaciones de planta (almacen->maquina->calibracion). Trazabilidad fisica completa para IATF (V006).';
    EXEC #set_table_doc N'master', N'tools_inventory',
        N'Inventario catalogo de modelos de herramientas (no instancias). Define stock minimo, fabricante, especificaciones tecnicas. Caja 18 Logistica.';

    DROP PROCEDURE #set_table_doc;

    -- Verificacion: 0 tablas user-shipped sin MS_Description tras V389
    DECLARE @sin_doc INT;
    SELECT @sin_doc = COUNT(*)
    FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE t.is_ms_shipped=0
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
                      WHERE ep.major_id=t.object_id AND ep.minor_id=0
                        AND ep.name='MS_Description');

    PRINT '';
    PRINT '   Tablas sin MS_Description tras V389: ' + CAST(@sin_doc AS VARCHAR(10));

    IF @sin_doc > 0
    BEGIN
        RAISERROR('V389 ABORTADO: quedan %d tablas sin MS_Description. Revisar.', 16, 1, @sin_doc);
        RETURN;
    END

    -- Registrar V389
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V389%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('389',
             'V389_inv_doc_100_tablas.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V389_inv_doc_100_tablas_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V389 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V389 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V389 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
