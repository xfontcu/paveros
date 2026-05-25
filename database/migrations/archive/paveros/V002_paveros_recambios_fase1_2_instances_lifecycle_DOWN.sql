/*
================================================================================
  PaverOS — Migración V002 (Sprint 1.2) — ROLLBACK (DOWN)
================================================================================
  Número:      V002 DOWN
  Nombre:      paveros_recambios_fase1_2_instances_lifecycle_DOWN
  Fecha:       2026-05-17
  Autores:     Opus (diseño) + Sonnet (implementación)
  ADR:         ADR-004-paveros-recambios-fundacional

  Propósito:   Revertir completamente V002 UP en orden inverso seguro.

  Orden de eliminación (inverso al UP):
    1. Triggers PaverOS sobre component_instances (4 triggers)
    2. Trigger PaverOS sobre component_lifecycle_log (si existe)
    3. Desactivar FK master.code_translations → component_instances
    4. DROP columnas PaverOS de component_instances (solo las añadidas por V002)
       NUNCA toca columnas heredadas PaverBD (id, barcode_id, status, etc.)

  NORMAS:
    - IDEMPOTENTE: IF EXISTS antes de cada DROP
    - NUNCA toca columnas heredadas de PaverBD (las 26 originales)
    - ATOMICO: SET XACT_ABORT ON + transacciones separadas por bloque
    - MENSAJES en castellano

  PK real: columna `id` (NO instance_id)
  Barcode real: columna `barcode_id` (NO barcode)

  Columnas PaverOS revertidas (13 en total):
    minimum_safe_length_mm, grinding_offset_mm,
    quality_status, released_by_user_id, released_at, released_certificate_path,
    rejected_by_user_id, rejected_at, rejected_reason,
    manufacturer_id, scrapped_at, scrapped_reason, scrapped_by

  ADVERTENCIA: ejecutar solo en entorno de desarrollo/staging.
  En producción, consultar con Director antes de rollback (norma HITL).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V002 DOWN — Inicio rollback Sprint 1.2 ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
    PRINT 'ATENCIÓN: Este script elimina todo lo creado por V002 UP.';
    PRINT '          Las 26 columnas originales PaverBD NO se tocan.';

    -- =========================================================================
    -- PASO 1: Eliminar triggers PaverOS sobre engineering.component_instances
    -- (Primero que las columnas; los triggers referencian columnas PaverOS)
    -- =========================================================================

    -- 1a. Trigger auditoría general
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
          AND t.name = 'TR_component_instances_paveros_audit'
    )
    BEGIN
        DROP TRIGGER engineering.TR_component_instances_paveros_audit;
        PRINT '[V002 DOWN] Trigger TR_component_instances_paveros_audit eliminado.';
    END
    ELSE
        PRINT '[V002 DOWN] Trigger TR_component_instances_paveros_audit no existía — omitido.';

    -- 1b. Trigger auto-scrap seguridad
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
          AND t.name = 'tr_paveros_auto_scrap_below_safe_length'
    )
    BEGIN
        DROP TRIGGER engineering.tr_paveros_auto_scrap_below_safe_length;
        PRINT '[V002 DOWN] Trigger tr_paveros_auto_scrap_below_safe_length eliminado.';
    END
    ELSE
        PRINT '[V002 DOWN] Trigger tr_paveros_auto_scrap_below_safe_length no existía — omitido.';

    -- 1c. Trigger prevent install quality hold
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
          AND t.name = 'tr_paveros_prevent_install_quality_hold'
    )
    BEGIN
        DROP TRIGGER engineering.tr_paveros_prevent_install_quality_hold;
        PRINT '[V002 DOWN] Trigger tr_paveros_prevent_install_quality_hold eliminado.';
    END
    ELSE
        PRINT '[V002 DOWN] Trigger tr_paveros_prevent_install_quality_hold no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V002 DOWN] PASO 1 completado — triggers sobre component_instances eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V002 DOWN PASO 1 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 2: Eliminar trigger sobre component_lifecycle_log (si existe)
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_lifecycle_log'
          AND t.name = 'tr_paveros_regrind_requires_measurement'
    )
    BEGIN
        DROP TRIGGER engineering.tr_paveros_regrind_requires_measurement;
        PRINT '[V002 DOWN] Trigger tr_paveros_regrind_requires_measurement eliminado.';
    END
    ELSE
        PRINT '[V002 DOWN] Trigger tr_paveros_regrind_requires_measurement no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V002 DOWN] PASO 2 completado — trigger sobre component_lifecycle_log eliminado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V002 DOWN PASO 2 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 3: Desactivar FK master.code_translations → component_instances
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE parent_object_id = OBJECT_ID('master.code_translations')
          AND name = 'FK_code_translations_instance'
    )
    BEGIN
        ALTER TABLE master.code_translations
            DROP CONSTRAINT FK_code_translations_instance;
        PRINT '[V002 DOWN] FK FK_code_translations_instance desactivada.';
    END
    ELSE
        PRINT '[V002 DOWN] FK FK_code_translations_instance no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V002 DOWN] PASO 3 completado — FK code_translations desactivada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V002 DOWN PASO 3 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 4: Revertir columnas PaverOS de engineering.component_instances
-- Solo elimina las 13 columnas añadidas por V002. NUNCA toca las 26 PaverBD.
-- Orden: primero constraints/FK/índices, luego columnas (SQL Server lo exige).
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND t.name = 'component_instances'
    )
    BEGIN
        PRINT '[V002 DOWN] engineering.component_instances no existe — nada que revertir en PASO 4.';
    END
    ELSE
    BEGIN
        PRINT '[V002 DOWN] Eliminando columnas PaverOS de engineering.component_instances...';

        -- ---------------------------------------------------------------
        -- 4a. FK fabricante (antes de DROP COLUMN manufacturer_id)
        -- ---------------------------------------------------------------
        IF EXISTS (
            SELECT 1 FROM sys.foreign_keys
            WHERE parent_object_id = OBJECT_ID('engineering.component_instances')
              AND name = 'FK_ci_manufacturer'
        )
        BEGIN
            ALTER TABLE engineering.component_instances
                DROP CONSTRAINT FK_ci_manufacturer;
            PRINT '[V002 DOWN] FK FK_ci_manufacturer eliminada.';
        END

        -- ---------------------------------------------------------------
        -- 4b. CHECK constraints PaverOS
        -- ---------------------------------------------------------------
        IF EXISTS (
            SELECT 1 FROM sys.check_constraints
            WHERE parent_object_id = OBJECT_ID('engineering.component_instances')
              AND name = 'chk_quality_released'
        )
        BEGIN
            ALTER TABLE engineering.component_instances
                DROP CONSTRAINT chk_quality_released;
            PRINT '[V002 DOWN] Constraint chk_quality_released eliminada.';
        END

        IF EXISTS (
            SELECT 1 FROM sys.check_constraints
            WHERE parent_object_id = OBJECT_ID('engineering.component_instances')
              AND name = 'CK_component_instances_quality_status'
        )
        BEGIN
            ALTER TABLE engineering.component_instances
                DROP CONSTRAINT CK_component_instances_quality_status;
            PRINT '[V002 DOWN] Constraint CK_component_instances_quality_status eliminada.';
        END

        -- ---------------------------------------------------------------
        -- 4c. DEFAULT constraint quality_status
        -- ---------------------------------------------------------------
        IF EXISTS (
            SELECT 1 FROM sys.default_constraints
            WHERE parent_object_id = OBJECT_ID('engineering.component_instances')
              AND name = 'DF_ci_quality_status'
        )
        BEGIN
            ALTER TABLE engineering.component_instances
                DROP CONSTRAINT DF_ci_quality_status;
            PRINT '[V002 DOWN] Default DF_ci_quality_status eliminado.';
        END

        -- ---------------------------------------------------------------
        -- 4d. Índices PaverOS
        -- ---------------------------------------------------------------
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('engineering.component_instances')
              AND name = 'IX_ci_quality_status'
        )
        BEGIN
            DROP INDEX IX_ci_quality_status ON engineering.component_instances;
            PRINT '[V002 DOWN] Índice IX_ci_quality_status eliminado.';
        END

        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('engineering.component_instances')
              AND name = 'IX_ci_manufacturer_id'
        )
        BEGIN
            DROP INDEX IX_ci_manufacturer_id ON engineering.component_instances;
            PRINT '[V002 DOWN] Índice IX_ci_manufacturer_id eliminado.';
        END

        -- ---------------------------------------------------------------
        -- 4e. DROP columnas PaverOS (una a una)
        -- Orden: primero las que tienen constraints eliminadas ya
        -- ---------------------------------------------------------------

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'minimum_safe_length_mm')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN minimum_safe_length_mm;
            PRINT '[V002 DOWN] Columna minimum_safe_length_mm eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'grinding_offset_mm')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN grinding_offset_mm;
            PRINT '[V002 DOWN] Columna grinding_offset_mm eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'quality_status')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN quality_status;
            PRINT '[V002 DOWN] Columna quality_status eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'released_by_user_id')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN released_by_user_id;
            PRINT '[V002 DOWN] Columna released_by_user_id eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'released_at')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN released_at;
            PRINT '[V002 DOWN] Columna released_at eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'released_certificate_path')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN released_certificate_path;
            PRINT '[V002 DOWN] Columna released_certificate_path eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'rejected_by_user_id')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN rejected_by_user_id;
            PRINT '[V002 DOWN] Columna rejected_by_user_id eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'rejected_at')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN rejected_at;
            PRINT '[V002 DOWN] Columna rejected_at eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'rejected_reason')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN rejected_reason;
            PRINT '[V002 DOWN] Columna rejected_reason eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'manufacturer_id')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN manufacturer_id;
            PRINT '[V002 DOWN] Columna manufacturer_id eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'scrapped_at')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN scrapped_at;
            PRINT '[V002 DOWN] Columna scrapped_at eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'scrapped_reason')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN scrapped_reason;
            PRINT '[V002 DOWN] Columna scrapped_reason eliminada.';
        END

        IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'scrapped_by')
        BEGIN
            ALTER TABLE engineering.component_instances DROP COLUMN scrapped_by;
            PRINT '[V002 DOWN] Columna scrapped_by eliminada.';
        END

        PRINT '[V002 DOWN] 13 columnas PaverOS eliminadas. Columnas PaverBD heredadas intactas.';
    END

    COMMIT TRANSACTION;
    PRINT '[V002 DOWN] PASO 4 completado — engineering.component_instances revertida.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V002 DOWN PASO 4 — ROLLBACK ===';
    THROW;
END CATCH;
GO

PRINT '=== PaverOS V002 DOWN completado (COMMIT). Rollback exitoso. ===';
PRINT 'NOTA: Las 26 columnas PaverBD heredadas (id, barcode_id, status, etc.)';
PRINT '      NO han sido modificadas. Solo se eliminaron las 13 adiciones de V002.';
GO
