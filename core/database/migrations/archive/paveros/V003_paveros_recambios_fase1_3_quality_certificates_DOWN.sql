/*
================================================================================
  PaverOS — Migración V003 (Sprint 1.3) — ROLLBACK (DOWN)
================================================================================
  Número:      V003 DOWN
  Nombre:      paveros_recambios_fase1_3_quality_certificates_DOWN
  Fecha:       2026-05-17
  Autores:     Opus (diseño) + Sonnet (implementación)
  ADR:         ADR-004-paveros-recambios-fundacional

  Propósito:   Revertir completamente V003 UP en orden inverso seguro.

  Orden de eliminación (inverso al UP):
    1. Triggers PaverOS (3 en total):
       - engineering.tr_paveros_quality_release_requires_certificate
       - engineering.tr_paveros_quality_release_requires_role
       - quality.TR_certificates_paveros_audit
    2. Índices PaverOS sobre quality.certificates:
       - IX_certificates_verification_status
       - IX_certificates_component_instance
    3. CHECK constraint PaverOS:
       - CK_certificates_type
    4. FK constraint PaverOS:
       - FK_certificates_component_instance
    5. DROP columna PaverOS:
       - applies_to_component_instance_id

  NORMAS:
    - IDEMPOTENTE: IF EXISTS antes de cada DROP
    - NUNCA toca columnas heredadas de PaverBD (las 19 originales)
    - ATOMICO: SET XACT_ABORT ON + transacciones separadas por bloque
    - MENSAJES en castellano

  PK real quality.certificates: columna `id`
  PK real component_instances: columna `id`

  ADVERTENCIA: ejecutar solo en entorno de desarrollo/staging.
  En producción, consultar con Director antes de rollback (norma HITL).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '=== PaverOS V003 DOWN — Inicio rollback Sprint 1.3 ===';
PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT 'ATENCIÓN: Este script elimina todo lo creado por V003 UP.';
PRINT '          Las 19 columnas originales PaverBD de quality.certificates NO se tocan.';
GO

-- =========================================================================
-- PASO 1: Eliminar triggers PaverOS
-- (Primero que las columnas/constraints — los triggers referencian la columna PaverOS)
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    -- 1a. Trigger seguridad sobre engineering.component_instances: requires_certificate
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
          AND t.name = 'tr_paveros_quality_release_requires_certificate'
    )
    BEGIN
        DROP TRIGGER engineering.tr_paveros_quality_release_requires_certificate;
        PRINT '[V003 DOWN] Trigger tr_paveros_quality_release_requires_certificate eliminado.';
    END
    ELSE
        PRINT '[V003 DOWN] Trigger tr_paveros_quality_release_requires_certificate no existía — omitido.';

    -- 1b. Trigger seguridad sobre engineering.component_instances: requires_role
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
          AND t.name = 'tr_paveros_quality_release_requires_role'
    )
    BEGIN
        DROP TRIGGER engineering.tr_paveros_quality_release_requires_role;
        PRINT '[V003 DOWN] Trigger tr_paveros_quality_release_requires_role eliminado.';
    END
    ELSE
        PRINT '[V003 DOWN] Trigger tr_paveros_quality_release_requires_role no existía — omitido.';

    -- 1c. Trigger auditoría sobre quality.certificates
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'quality' AND tbl.name = 'certificates'
          AND t.name = 'TR_certificates_paveros_audit'
    )
    BEGIN
        DROP TRIGGER quality.TR_certificates_paveros_audit;
        PRINT '[V003 DOWN] Trigger quality.TR_certificates_paveros_audit eliminado.';
    END
    ELSE
        PRINT '[V003 DOWN] Trigger quality.TR_certificates_paveros_audit no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V003 DOWN] PASO 1 completado — 3 triggers PaverOS eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V003 DOWN PASO 1 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 2: Eliminar índices PaverOS sobre quality.certificates
-- Los índices deben eliminarse ANTES de la FK y la columna
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'quality' AND t.name = 'certificates'
    )
    BEGIN
        PRINT '[V003 DOWN] quality.certificates no existe — PASO 2 omitido.';
    END
    ELSE
    BEGIN
        -- IX_certificates_verification_status
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('quality.certificates')
              AND name = 'IX_certificates_verification_status'
        )
        BEGIN
            DROP INDEX IX_certificates_verification_status ON quality.certificates;
            PRINT '[V003 DOWN] Índice IX_certificates_verification_status eliminado.';
        END
        ELSE
            PRINT '[V003 DOWN] Índice IX_certificates_verification_status no existía — omitido.';

        -- IX_certificates_component_instance
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('quality.certificates')
              AND name = 'IX_certificates_component_instance'
        )
        BEGIN
            DROP INDEX IX_certificates_component_instance ON quality.certificates;
            PRINT '[V003 DOWN] Índice IX_certificates_component_instance eliminado.';
        END
        ELSE
            PRINT '[V003 DOWN] Índice IX_certificates_component_instance no existía — omitido.';
    END

    COMMIT TRANSACTION;
    PRINT '[V003 DOWN] PASO 2 completado — índices PaverOS eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V003 DOWN PASO 2 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 3: Eliminar CHECK constraint PaverOS
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID('quality.certificates')
          AND name = 'CK_certificates_type'
    )
    BEGIN
        ALTER TABLE quality.certificates
            DROP CONSTRAINT CK_certificates_type;
        PRINT '[V003 DOWN] Constraint CK_certificates_type eliminada.';
    END
    ELSE
        PRINT '[V003 DOWN] Constraint CK_certificates_type no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V003 DOWN] PASO 3 completado — CHECK CK_certificates_type eliminado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V003 DOWN PASO 3 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 4: Eliminar FK constraint PaverOS
-- (Antes de DROP COLUMN applies_to_component_instance_id)
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE parent_object_id = OBJECT_ID('quality.certificates')
          AND name = 'FK_certificates_component_instance'
    )
    BEGIN
        ALTER TABLE quality.certificates
            DROP CONSTRAINT FK_certificates_component_instance;
        PRINT '[V003 DOWN] FK FK_certificates_component_instance eliminada.';
    END
    ELSE
        PRINT '[V003 DOWN] FK FK_certificates_component_instance no existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '[V003 DOWN] PASO 4 completado — FK eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V003 DOWN PASO 4 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 5: DROP columna PaverOS de quality.certificates
-- Solo elimina applies_to_component_instance_id (añadida por V003).
-- NUNCA toca las 19 columnas heredadas de PaverBD.
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'quality' AND t.name = 'certificates'
    )
    BEGIN
        PRINT '[V003 DOWN] quality.certificates no existe — PASO 5 omitido.';
    END
    ELSE
    BEGIN
        IF EXISTS (
            SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID('quality.certificates')
              AND name = 'applies_to_component_instance_id'
        )
        BEGIN
            ALTER TABLE quality.certificates
                DROP COLUMN applies_to_component_instance_id;
            PRINT '[V003 DOWN] Columna applies_to_component_instance_id eliminada.';
        END
        ELSE
            PRINT '[V003 DOWN] Columna applies_to_component_instance_id no existía — omitida.';

        PRINT '[V003 DOWN] Columnas PaverBD heredadas (19) intactas.';
    END

    COMMIT TRANSACTION;
    PRINT '[V003 DOWN] PASO 5 completado — columna PaverOS eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V003 DOWN PASO 5 — ROLLBACK ===';
    THROW;
END CATCH;
GO

PRINT '=== PaverOS V003 DOWN completado (COMMIT). Rollback exitoso. ===';
PRINT 'NOTA: Las 19 columnas PaverBD heredadas de quality.certificates';
PRINT '      NO han sido modificadas. Solo se eliminó la adición de V003.';
PRINT 'NOTA: Los triggers sobre engineering.component_instances de V002';
PRINT '      (auto_scrap, prevent_install) NO han sido afectados.';
GO
