/*
================================================================================
  PaverOS — Migración V001 (Sprint 1.1) — ROLLBACK (DOWN)
================================================================================
  Número:      V001 DOWN
  Nombre:      paveros_recambios_fase1_1_master_schemas_DOWN
  Fecha:       2026-05-16
  Autores:     Opus (diseño) + Sonnet (implementación)
  ADR:         ADR-004-paveros-recambios-fundacional
  Propósito:   Revertir completamente V001 UP en orden inverso seguro

  Orden de eliminación (inverso al UP):
    1. Triggers de auditoría (sobre las tablas)
    2. Vista v_code_lookup (depende de code_translations)
    3. Funciones (no tienen dependencias internas)
    4. Tablas (en orden inverso a su creación para respetar dependencias)
       → master_data_requests
       → notification_routes
       → code_translations
       → code_position_rules
       → manufacturers
       → item_categories
    5. Schema master (SOLO si está vacío; no eliminar si contiene otras tablas)

  NORMAS:
    - IDEMPOTENTE: IF EXISTS antes de cada DROP
    - NUNCA toca tablas de PaverBD existentes (solo lo creado por V001 UP)
    - ATOMICO: SET XACT_ABORT ON + transacción única
    - SIN HARD DROP de nada que no haya creado V001

  ADVERTENCIA: ejecutar solo en entorno de desarrollo/staging.
  En producción, siempre consultar con Director antes de rollback.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V001 DOWN — Inicio rollback Sprint 1.1 ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
    PRINT 'ATENCIÓN: Este script elimina todo lo creado por V001 UP.';
    PRINT '          Solo ejecutar si está seguro de que desea revertir.';

    -- =========================================================================
    -- PASO 1: Eliminar triggers de auditoría
    -- (Primero que las tablas, pues viven sobre ellas)
    -- =========================================================================

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'item_categories'
          AND t.name = 'TR_item_categories_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_item_categories_audit;
        PRINT '[V001 DOWN] Trigger TR_item_categories_audit eliminado.';
    END
    ELSE
        PRINT '[V001 DOWN] Trigger TR_item_categories_audit no existía — omitido.';

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'manufacturers'
          AND t.name = 'TR_manufacturers_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_manufacturers_audit;
        PRINT '[V001 DOWN] Trigger TR_manufacturers_audit eliminado.';
    END
    ELSE
        PRINT '[V001 DOWN] Trigger TR_manufacturers_audit no existía — omitido.';

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'code_position_rules'
          AND t.name = 'TR_code_position_rules_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_code_position_rules_audit;
        PRINT '[V001 DOWN] Trigger TR_code_position_rules_audit eliminado.';
    END
    ELSE
        PRINT '[V001 DOWN] Trigger TR_code_position_rules_audit no existía — omitido.';

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'code_translations'
          AND t.name = 'TR_code_translations_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_code_translations_audit;
        PRINT '[V001 DOWN] Trigger TR_code_translations_audit eliminado.';
    END
    ELSE
        PRINT '[V001 DOWN] Trigger TR_code_translations_audit no existía — omitido.';

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'notification_routes'
          AND t.name = 'TR_notification_routes_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_notification_routes_audit;
        PRINT '[V001 DOWN] Trigger TR_notification_routes_audit eliminado.';
    END
    ELSE
        PRINT '[V001 DOWN] Trigger TR_notification_routes_audit no existía — omitido.';

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'master_data_requests'
          AND t.name = 'TR_master_data_requests_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_master_data_requests_audit;
        PRINT '[V001 DOWN] Trigger TR_master_data_requests_audit eliminado.';
    END
    ELSE
        PRINT '[V001 DOWN] Trigger TR_master_data_requests_audit no existía — omitido.';

    -- =========================================================================
    -- PASO 2: Eliminar vista v_code_lookup
    -- =========================================================================
    IF EXISTS (
        SELECT 1 FROM sys.views v
        JOIN sys.schemas s ON v.schema_id = s.schema_id
        WHERE s.name = 'master' AND v.name = 'v_code_lookup'
    )
    BEGIN
        DROP VIEW master.v_code_lookup;
        PRINT '[V001 DOWN] Vista master.v_code_lookup eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Vista master.v_code_lookup no existía — omitida.';

    -- =========================================================================
    -- PASO 3: Eliminar funciones
    -- (Orden no importa entre ellas; no tienen dependencias mutuas)
    -- =========================================================================
    IF EXISTS (
        SELECT 1 FROM sys.objects o
        JOIN sys.schemas s ON o.schema_id = s.schema_id
        WHERE s.name = 'master' AND o.name = 'fn_smart_to_mdct' AND o.type = 'FN'
    )
    BEGIN
        DROP FUNCTION master.fn_smart_to_mdct;
        PRINT '[V001 DOWN] Función master.fn_smart_to_mdct eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Función master.fn_smart_to_mdct no existía — omitida.';

    IF EXISTS (
        SELECT 1 FROM sys.objects o
        JOIN sys.schemas s ON o.schema_id = s.schema_id
        WHERE s.name = 'master' AND o.name = 'fn_mdct_to_smart' AND o.type = 'FN'
    )
    BEGIN
        DROP FUNCTION master.fn_mdct_to_smart;
        PRINT '[V001 DOWN] Función master.fn_mdct_to_smart eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Función master.fn_mdct_to_smart no existía — omitida.';

    IF EXISTS (
        SELECT 1 FROM sys.objects o
        JOIN sys.schemas s ON o.schema_id = s.schema_id
        WHERE s.name = 'master' AND o.name = 'fn_should_apply_quality_hold' AND o.type = 'FN'
    )
    BEGIN
        DROP FUNCTION master.fn_should_apply_quality_hold;
        PRINT '[V001 DOWN] Función master.fn_should_apply_quality_hold eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Función master.fn_should_apply_quality_hold no existía — omitida.';

    -- =========================================================================
    -- PASO 4: Eliminar tablas en orden inverso a dependencias
    -- (master_data_requests y notification_routes no tienen FK hijos en V001)
    -- (code_translations podría FK a component_instances en Sprint 1.2 → primero)
    -- =========================================================================

    -- 4a. master_data_requests (sin dependientes)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'master_data_requests'
    )
    BEGIN
        DROP TABLE master.master_data_requests;
        PRINT '[V001 DOWN] Tabla master.master_data_requests eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Tabla master.master_data_requests no existía — omitida.';

    -- 4b. notification_routes (sin dependientes)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'notification_routes'
    )
    BEGIN
        DROP TABLE master.notification_routes;
        PRINT '[V001 DOWN] Tabla master.notification_routes eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Tabla master.notification_routes no existía — omitida.';

    -- 4c. code_translations (sin dependientes en V001; FK a component_instances es TODO)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'code_translations'
    )
    BEGIN
        DROP TABLE master.code_translations;
        PRINT '[V001 DOWN] Tabla master.code_translations eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Tabla master.code_translations no existía — omitida.';

    -- 4d. code_position_rules (sin dependientes)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'code_position_rules'
    )
    BEGIN
        DROP TABLE master.code_position_rules;
        PRINT '[V001 DOWN] Tabla master.code_position_rules eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Tabla master.code_position_rules no existía — omitida.';

    -- 4e. manufacturers (sin dependientes en V001; Sprint 1.2 añadirá FK desde component_instances)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'manufacturers'
    )
    BEGIN
        DROP TABLE master.manufacturers;
        PRINT '[V001 DOWN] Tabla master.manufacturers eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Tabla master.manufacturers no existía — omitida.';

    -- 4f. item_categories (sin dependientes en V001)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'item_categories'
    )
    BEGIN
        DROP TABLE master.item_categories;
        PRINT '[V001 DOWN] Tabla master.item_categories eliminada.';
    END
    ELSE
        PRINT '[V001 DOWN] Tabla master.item_categories no existía — omitida.';

    -- =========================================================================
    -- PASO 5: Eliminar schema master SOLO si está completamente vacío
    -- (Puede contener tablas de PaverBD heredadas como master.suppliers,
    --  master.normalized_components — NO eliminar en ese caso)
    -- =========================================================================
    IF EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'master')
    BEGIN
        DECLARE @tablas_restantes_master INT = (
            SELECT COUNT(*)
            FROM sys.tables t
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            WHERE s.name = 'master'
        );

        IF @tablas_restantes_master = 0
        BEGIN
            EXEC('DROP SCHEMA master');
            PRINT '[V001 DOWN] Schema master eliminado (estaba vacío).';
        END
        ELSE
        BEGIN
            PRINT CONCAT('[V001 DOWN] Schema master conservado — contiene ',
                         @tablas_restantes_master,
                         ' tabla(s) de otros sprints/PaverBD heredadas.');
        END
    END
    ELSE
        PRINT '[V001 DOWN] Schema master no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '=== PaverOS V001 DOWN completado (COMMIT). Rollback exitoso. ===';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V001 DOWN — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO
