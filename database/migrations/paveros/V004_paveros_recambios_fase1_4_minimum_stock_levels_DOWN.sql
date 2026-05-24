/*
================================================================================
  PaverOS — Migración V004 (Sprint 1.4) — ROLLBACK (DOWN)
================================================================================
  Número:      V004 DOWN
  Nombre:      paveros_recambios_fase1_4_minimum_stock_levels_DOWN
  Fecha:       2026-05-17
  Autores:     Opus (diseño) + Sonnet (implementación)
  ADR:         ADR-004-paveros-recambios-fundacional

  Propósito:   Revertir completamente V004 UP en orden inverso seguro.

  Orden de eliminación (inverso al UP):
    1. Triggers PaverOS sobre master.minimum_stock_levels (2):
       - master.TR_minimum_stock_levels_audit
       - master.tr_paveros_minmax_append_only
    2. Vista:
       - master.v_current_min_stock
    3. Índices PaverOS (sin PK clustered — se elimina con la tabla):
       - IX_minimum_stock_levels_item
       - IX_minimum_stock_levels_vigente
    4. DROP TABLE master.minimum_stock_levels
       (elimina también PK, defaults, checks, FK auto-referencia)

  NORMAS:
    - IDEMPOTENTE: IF EXISTS antes de cada DROP
    - NUNCA toca maintenance.spare_part_minimum_stock (heredada PaverBD)
    - ATOMICO: SET XACT_ABORT ON + transacciones separadas por bloque
    - MENSAJES en castellano

  PK real master.minimum_stock_levels: columna level_id

  ADVERTENCIA: ejecutar solo en entorno de desarrollo/staging.
  En producción, consultar con Director antes de rollback (norma HITL).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '=== PaverOS V004 DOWN — Inicio rollback Sprint 1.4 ===';
PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT 'ATENCIÓN: Este script elimina todo lo creado por V004 UP.';
PRINT '          maintenance.spare_part_minimum_stock (heredada PaverBD) NO se toca.';
GO

-- =========================================================================
-- PASO 1: Eliminar triggers PaverOS
-- (Primero que la vista y la tabla — los triggers dependen de la tabla)
-- El trigger INSTEAD OF se elimina antes que el AFTER para evitar conflictos.
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    -- 1a. Trigger auditoría AFTER INSERT/DELETE
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'minimum_stock_levels'
          AND t.name = 'TR_minimum_stock_levels_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_minimum_stock_levels_audit;
        PRINT '[V004 DOWN] Trigger TR_minimum_stock_levels_audit eliminado.';
    END
    ELSE
        PRINT '[V004 DOWN] Trigger TR_minimum_stock_levels_audit no existía — omitido.';

    -- 1b. Trigger append-only INSTEAD OF UPDATE
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'minimum_stock_levels'
          AND t.name = 'tr_paveros_minmax_append_only'
    )
    BEGIN
        DROP TRIGGER master.tr_paveros_minmax_append_only;
        PRINT '[V004 DOWN] Trigger tr_paveros_minmax_append_only eliminado.';
    END
    ELSE
        PRINT '[V004 DOWN] Trigger tr_paveros_minmax_append_only no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V004 DOWN] PASO 1 completado — 2 triggers PaverOS eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V004 DOWN PASO 1 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 2: Eliminar vista master.v_current_min_stock
-- (Antes de DROP TABLE — la vista depende de la tabla)
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.views v
        JOIN sys.schemas s ON v.schema_id = s.schema_id
        WHERE s.name = 'master' AND v.name = 'v_current_min_stock'
    )
    BEGIN
        DROP VIEW master.v_current_min_stock;
        PRINT '[V004 DOWN] Vista master.v_current_min_stock eliminada.';
    END
    ELSE
        PRINT '[V004 DOWN] Vista master.v_current_min_stock no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V004 DOWN] PASO 2 completado — vista eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V004 DOWN PASO 2 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 3: Eliminar índices PaverOS
-- SQL Server elimina automáticamente los índices al hacer DROP TABLE,
-- pero los eliminamos explícitamente por claridad y para permitir
-- reversión parcial si DROP TABLE falla.
-- Los índices deben eliminarse ANTES del DROP TABLE.
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'minimum_stock_levels'
    )
    BEGIN
        PRINT '[V004 DOWN] master.minimum_stock_levels no existe — PASO 3 omitido.';
    END
    ELSE
    BEGIN
        -- IX_minimum_stock_levels_item
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('master.minimum_stock_levels')
              AND name = 'IX_minimum_stock_levels_item'
        )
        BEGIN
            DROP INDEX IX_minimum_stock_levels_item ON master.minimum_stock_levels;
            PRINT '[V004 DOWN] Índice IX_minimum_stock_levels_item eliminado.';
        END
        ELSE
            PRINT '[V004 DOWN] Índice IX_minimum_stock_levels_item no existía — omitido.';

        -- IX_minimum_stock_levels_vigente (índice filtrado)
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('master.minimum_stock_levels')
              AND name = 'IX_minimum_stock_levels_vigente'
        )
        BEGIN
            DROP INDEX IX_minimum_stock_levels_vigente ON master.minimum_stock_levels;
            PRINT '[V004 DOWN] Índice IX_minimum_stock_levels_vigente eliminado.';
        END
        ELSE
            PRINT '[V004 DOWN] Índice IX_minimum_stock_levels_vigente no existía — omitido.';
    END

    COMMIT TRANSACTION;
    PRINT '[V004 DOWN] PASO 3 completado — índices eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V004 DOWN PASO 3 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 4: DROP TABLE master.minimum_stock_levels
-- Elimina la tabla junto con todos sus constraints (PK, defaults, checks,
-- FK auto-referencia superseded_by).
-- SQL Server requiere eliminar primero la FK auto-referencia para poder
-- hacer DROP TABLE (FK que apunta a sí misma).
-- Orden: FK auto-ref → DROP TABLE
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'minimum_stock_levels'
    )
    BEGIN
        PRINT '[V004 DOWN] master.minimum_stock_levels no existe — PASO 4 omitido.';
    END
    ELSE
    BEGIN
        -- Eliminar FK auto-referencia (superseded_by → level_id)
        -- SQL Server no permite DROP TABLE si existe FK (aunque sea auto-referencia)
        IF EXISTS (
            SELECT 1 FROM sys.foreign_keys
            WHERE parent_object_id = OBJECT_ID('master.minimum_stock_levels')
              AND name = 'FK_minimum_stock_levels_superseded'
        )
        BEGIN
            ALTER TABLE master.minimum_stock_levels
                DROP CONSTRAINT FK_minimum_stock_levels_superseded;
            PRINT '[V004 DOWN] FK auto-referencia FK_minimum_stock_levels_superseded eliminada.';
        END
        ELSE
            PRINT '[V004 DOWN] FK FK_minimum_stock_levels_superseded no existía — omitida.';

        -- DROP TABLE (elimina PK, defaults DF_*, checks CK_* automáticamente)
        DROP TABLE master.minimum_stock_levels;
        PRINT '[V004 DOWN] Tabla master.minimum_stock_levels eliminada.';
        PRINT '[V004 DOWN] Nota: maintenance.spare_part_minimum_stock (heredada PaverBD) intacta.';
    END

    COMMIT TRANSACTION;
    PRINT '[V004 DOWN] PASO 4 completado — tabla eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V004 DOWN PASO 4 — ROLLBACK ===';
    THROW;
END CATCH;
GO

PRINT '=== PaverOS V004 DOWN completado (COMMIT). Rollback exitoso. ===';
PRINT 'NOTA: maintenance.spare_part_minimum_stock (heredada PaverBD) intacta.';
PRINT 'NOTA: Schema master permanece (creado por V001 — no es responsabilidad de V004).';
GO
