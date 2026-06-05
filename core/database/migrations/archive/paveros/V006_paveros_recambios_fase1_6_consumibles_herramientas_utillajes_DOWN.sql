/*
================================================================================
  PaverOS — Migración V006 (Sprint 1.6) — ROLLBACK (DOWN)
================================================================================
  Número:      V006 DOWN
  Nombre:      paveros_recambios_fase1_6_consumibles_herramientas_utillajes_DOWN
  Fecha:       2026-05-17
  Autores:     Opus (diseño) + Sonnet (implementación)
  ADR:         ADR-004-paveros-recambios-fundacional

  Propósito:   Revertir completamente V006 UP en orden inverso seguro.

  Orden de eliminación (INVERSO al UP — respetando dependencias FK):
    PASO 1:  Triggers de auditoría (todos los AFTER)
    PASO 2:  Triggers de negocio (tr_paveros_* — antes de las tablas que referencian)
    PASO 3:  SP master.sp_mark_expired_consumables
    PASO 4:  Tablas hijas (con FK hacia tablas padre):
               - engineering.fixture_lifecycle_log  (FK → control_fixtures)
               - master.consumable_movements         (FK → consumable_batches)
               - master.tool_movements               (FK → tools_inventory + tool_instances)
               - master.tool_instances               (FK → tools_inventory)
    PASO 5:  Tablas padre:
               - engineering.control_fixtures
               - master.consumable_batches
               - master.tools_inventory

  NORMAS:
    - IDEMPOTENTE: IF EXISTS antes de cada DROP
    - ATOMICO: SET XACT_ABORT ON + transacciones separadas por bloque
    - MENSAJES en castellano
    - NUNCA toca tablas heredadas de PaverBD
    - NO elimina schemas master / engineering (creados antes de V006)

  ADVERTENCIA: ejecutar solo en entorno de desarrollo/staging.
  En producción, consultar con Director antes de rollback (norma HITL).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '=== PaverOS V006 DOWN — Inicio rollback Sprint 1.6 ===';
PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT 'ATENCIÓN: Este script elimina todo lo creado por V006 UP.';
PRINT '          No toca ninguna tabla heredada de PaverBD.';
GO

-- =============================================================================
-- PASO 1: Eliminar triggers de auditoría (AFTER INSERT/UPDATE/DELETE)
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    -- TR_fixture_lifecycle_log_audit
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'fixture_lifecycle_log'
          AND t.name = 'TR_fixture_lifecycle_log_audit'
    )
    BEGIN
        DROP TRIGGER engineering.TR_fixture_lifecycle_log_audit;
        PRINT '[V006 DOWN] Trigger TR_fixture_lifecycle_log_audit eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] TR_fixture_lifecycle_log_audit no existía — omitido.';

    -- TR_control_fixtures_audit
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'control_fixtures'
          AND t.name = 'TR_control_fixtures_audit'
    )
    BEGIN
        DROP TRIGGER engineering.TR_control_fixtures_audit;
        PRINT '[V006 DOWN] Trigger TR_control_fixtures_audit eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] TR_control_fixtures_audit no existía — omitido.';

    -- TR_tool_movements_audit
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'tool_movements'
          AND t.name = 'TR_tool_movements_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_tool_movements_audit;
        PRINT '[V006 DOWN] Trigger TR_tool_movements_audit eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] TR_tool_movements_audit no existía — omitido.';

    -- TR_tools_inventory_audit
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'tools_inventory'
          AND t.name = 'TR_tools_inventory_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_tools_inventory_audit;
        PRINT '[V006 DOWN] Trigger TR_tools_inventory_audit eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] TR_tools_inventory_audit no existía — omitido.';

    -- TR_consumable_movements_audit
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'consumable_movements'
          AND t.name = 'TR_consumable_movements_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_consumable_movements_audit;
        PRINT '[V006 DOWN] Trigger TR_consumable_movements_audit eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] TR_consumable_movements_audit no existía — omitido.';

    -- TR_consumable_batches_audit
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'consumable_batches'
          AND t.name = 'TR_consumable_batches_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_consumable_batches_audit;
        PRINT '[V006 DOWN] Trigger TR_consumable_batches_audit eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] TR_consumable_batches_audit no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 1 completado — triggers auditoría eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 1 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 2: Eliminar triggers de negocio (PaverOS)
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    -- tr_paveros_products_eop_retires_fixtures (sobre engineering.products)
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'products'
          AND t.name = 'tr_paveros_products_eop_retires_fixtures'
    )
    BEGIN
        DROP TRIGGER engineering.tr_paveros_products_eop_retires_fixtures;
        PRINT '[V006 DOWN] Trigger tr_paveros_products_eop_retires_fixtures eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] tr_paveros_products_eop_retires_fixtures no existía — omitido.';

    -- tr_paveros_prevent_use_of_expired (INSTEAD OF INSERT sobre consumable_movements)
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'consumable_movements'
          AND t.name = 'tr_paveros_prevent_use_of_expired'
    )
    BEGIN
        DROP TRIGGER master.tr_paveros_prevent_use_of_expired;
        PRINT '[V006 DOWN] Trigger tr_paveros_prevent_use_of_expired eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] tr_paveros_prevent_use_of_expired no existía — omitido.';

    -- tr_paveros_consumable_opened (AFTER UPDATE sobre consumable_batches)
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'consumable_batches'
          AND t.name = 'tr_paveros_consumable_opened'
    )
    BEGIN
        DROP TRIGGER master.tr_paveros_consumable_opened;
        PRINT '[V006 DOWN] Trigger tr_paveros_consumable_opened eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] tr_paveros_consumable_opened no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 2 completado — triggers de negocio eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 2 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 3: Eliminar Stored Procedure
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.objects o
        JOIN sys.schemas s ON o.schema_id = s.schema_id
        WHERE s.name = 'master' AND o.name = 'sp_mark_expired_consumables' AND o.type = 'P'
    )
    BEGIN
        DROP PROCEDURE master.sp_mark_expired_consumables;
        PRINT '[V006 DOWN] SP master.sp_mark_expired_consumables eliminado.';
    END
    ELSE
        PRINT '[V006 DOWN] SP master.sp_mark_expired_consumables no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 3 completado — SP eliminado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 3 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 4a: DROP engineering.fixture_lifecycle_log
-- Hija de engineering.control_fixtures — debe eliminarse primero
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND t.name = 'fixture_lifecycle_log'
    )
    BEGIN
        DROP TABLE engineering.fixture_lifecycle_log;
        PRINT '[V006 DOWN] Tabla engineering.fixture_lifecycle_log eliminada.';
    END
    ELSE
        PRINT '[V006 DOWN] engineering.fixture_lifecycle_log no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 4a completado — fixture_lifecycle_log eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 4a — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 4b: DROP master.consumable_movements
-- Hija de master.consumable_batches
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'consumable_movements'
    )
    BEGIN
        DROP TABLE master.consumable_movements;
        PRINT '[V006 DOWN] Tabla master.consumable_movements eliminada.';
    END
    ELSE
        PRINT '[V006 DOWN] master.consumable_movements no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 4b completado — consumable_movements eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 4b — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 4c: DROP master.tool_movements
-- Hija de tools_inventory y tool_instances
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'tool_movements'
    )
    BEGIN
        DROP TABLE master.tool_movements;
        PRINT '[V006 DOWN] Tabla master.tool_movements eliminada.';
    END
    ELSE
        PRINT '[V006 DOWN] master.tool_movements no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 4c completado — tool_movements eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 4c — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 4d: DROP master.tool_instances
-- Hija de tools_inventory
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'tool_instances'
    )
    BEGIN
        DROP TABLE master.tool_instances;
        PRINT '[V006 DOWN] Tabla master.tool_instances eliminada.';
    END
    ELSE
        PRINT '[V006 DOWN] master.tool_instances no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 4d completado — tool_instances eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 4d — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 5a: DROP engineering.control_fixtures
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND t.name = 'control_fixtures'
    )
    BEGIN
        DROP TABLE engineering.control_fixtures;
        PRINT '[V006 DOWN] Tabla engineering.control_fixtures eliminada.';
        PRINT '[V006 DOWN] Constraints (PK, DF_*, CK_*, UQ_*) eliminadas automáticamente.';
    END
    ELSE
        PRINT '[V006 DOWN] engineering.control_fixtures no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 5a completado — control_fixtures eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 5a — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 5b: DROP master.consumable_batches
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'consumable_batches'
    )
    BEGIN
        DROP TABLE master.consumable_batches;
        PRINT '[V006 DOWN] Tabla master.consumable_batches eliminada.';
        PRINT '[V006 DOWN] Constraints (PK, DF_*, CK_*) eliminadas automáticamente.';
    END
    ELSE
        PRINT '[V006 DOWN] master.consumable_batches no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 5b completado — consumable_batches eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 5b — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- PASO 5c: DROP master.tools_inventory
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'tools_inventory'
    )
    BEGIN
        DROP TABLE master.tools_inventory;
        PRINT '[V006 DOWN] Tabla master.tools_inventory eliminada.';
        PRINT '[V006 DOWN] Constraints (PK, DF_*, CK_*, UQ_*, FK_category) eliminadas automáticamente.';
    END
    ELSE
        PRINT '[V006 DOWN] master.tools_inventory no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V006 DOWN] PASO 5c completado — tools_inventory eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V006 DOWN PASO 5c — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- Verificación final DOWN
-- =============================================================================
PRINT '=== Verificación final V006 DOWN ===';

SELECT
    s.name AS schema_name,
    t.name AS table_name
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE
    (s.name = 'master' AND t.name IN (
        'consumable_batches', 'consumable_movements',
        'tools_inventory', 'tool_instances', 'tool_movements'
    ))
    OR
    (s.name = 'engineering' AND t.name IN (
        'control_fixtures', 'fixture_lifecycle_log'
    ));
-- Esperado: 0 filas (todas eliminadas)

PRINT '=== PaverOS V006 DOWN completado. Rollback Sprint 1.6 exitoso. ===';
PRINT 'NOTA: schemas master + engineering permanecen (no son responsabilidad de V006).';
PRINT 'NOTA: nexus.change_log conserva entradas de auditoría del periodo V006 (no se purgan).';
PRINT 'NOTA: inter_company_loans.batch_id_fk pendiente (FK soft — V005 no se toca).';
GO
