/*
================================================================================
  PaverOS — Migración V005 (Sprint 1.5) — ROLLBACK (DOWN)
================================================================================
  Número:      V005 DOWN
  Nombre:      paveros_recambios_fase1_5_inter_company_loans_DOWN
  Fecha:       2026-05-17
  Autores:     Opus (diseño) + Sonnet (implementación)
  ADR:         ADR-004-paveros-recambios-fundacional

  Propósito:   Revertir completamente V005 UP en orden inverso seguro.

  Orden de eliminación (inverso al UP):
    1. Trigger → master.TR_inter_company_loans_audit
    2. SP → master.sp_mark_overdue_loans
    3. Índices → IX_loans_lender, IX_loans_borrower, IX_loans_overdue
       (SQL Server los elimina automáticamente con DROP TABLE, pero
        los eliminamos explícitamente para reversión parcial segura)
    4. DROP TABLE master.inter_company_loans
       (elimina PK, defaults DF_*, checks CK_* automáticamente)

  NORMAS:
    - IDEMPOTENTE: IF EXISTS antes de cada DROP
    - ATOMICO: SET XACT_ABORT ON + transacciones separadas por bloque
    - MENSAJES en castellano
    - NUNCA toca tablas heredadas de PaverBD

  ADVERTENCIA: ejecutar solo en entorno de desarrollo/staging.
  En producción, consultar con Director antes de rollback (norma HITL).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '=== PaverOS V005 DOWN — Inicio rollback Sprint 1.5 ===';
PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT 'ATENCIÓN: Este script elimina todo lo creado por V005 UP.';
PRINT '          No toca ninguna tabla heredada de PaverBD.';
GO

-- =========================================================================
-- PASO 1: Eliminar trigger de auditoría
-- (Primero que la tabla — el trigger depende de ella)
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'inter_company_loans'
          AND t.name = 'TR_inter_company_loans_audit'
    )
    BEGIN
        DROP TRIGGER master.TR_inter_company_loans_audit;
        PRINT '[V005 DOWN] Trigger TR_inter_company_loans_audit eliminado.';
    END
    ELSE
        PRINT '[V005 DOWN] Trigger TR_inter_company_loans_audit no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V005 DOWN] PASO 1 completado — trigger eliminado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V005 DOWN PASO 1 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 2: Eliminar stored procedure sp_mark_overdue_loans
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.objects o
        JOIN sys.schemas s ON o.schema_id = s.schema_id
        WHERE s.name = 'master' AND o.name = 'sp_mark_overdue_loans' AND o.type = 'P'
    )
    BEGIN
        DROP PROCEDURE master.sp_mark_overdue_loans;
        PRINT '[V005 DOWN] SP master.sp_mark_overdue_loans eliminado.';
    END
    ELSE
        PRINT '[V005 DOWN] SP master.sp_mark_overdue_loans no existía — omitido.';

    COMMIT TRANSACTION;
    PRINT '[V005 DOWN] PASO 2 completado — SP eliminado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V005 DOWN PASO 2 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 3: Eliminar índices PaverOS
-- SQL Server los elimina automáticamente con DROP TABLE, pero se hace
-- explícitamente para permitir reversión parcial si DROP TABLE falla.
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'inter_company_loans'
    )
    BEGIN
        PRINT '[V005 DOWN] master.inter_company_loans no existe — PASO 3 omitido.';
    END
    ELSE
    BEGIN
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('master.inter_company_loans')
              AND name = 'IX_loans_lender'
        )
        BEGIN
            DROP INDEX IX_loans_lender ON master.inter_company_loans;
            PRINT '[V005 DOWN] Índice IX_loans_lender eliminado.';
        END
        ELSE
            PRINT '[V005 DOWN] Índice IX_loans_lender no existía — omitido.';

        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('master.inter_company_loans')
              AND name = 'IX_loans_borrower'
        )
        BEGIN
            DROP INDEX IX_loans_borrower ON master.inter_company_loans;
            PRINT '[V005 DOWN] Índice IX_loans_borrower eliminado.';
        END
        ELSE
            PRINT '[V005 DOWN] Índice IX_loans_borrower no existía — omitido.';

        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID('master.inter_company_loans')
              AND name = 'IX_loans_overdue'
        )
        BEGIN
            DROP INDEX IX_loans_overdue ON master.inter_company_loans;
            PRINT '[V005 DOWN] Índice IX_loans_overdue eliminado.';
        END
        ELSE
            PRINT '[V005 DOWN] Índice IX_loans_overdue no existía — omitido.';
    END

    COMMIT TRANSACTION;
    PRINT '[V005 DOWN] PASO 3 completado — índices eliminados.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V005 DOWN PASO 3 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =========================================================================
-- PASO 4: DROP TABLE master.inter_company_loans
-- Elimina la tabla junto con todos sus constraints:
--   PK_inter_company_loans (clustered)
--   DF_inter_company_loans_pk
--   DF_inter_company_loans_status
--   DF_inter_company_loans_requested_at
--   CK_inter_company_loans_qty
--   CK_inter_company_loans_status
--   CK_inter_company_loans_different_companies
--   CK_inter_company_loans_return_date_reasonable
--   CK_inter_company_loans_consumption_paid
-- No hay FKs activas (todas son soft/comentadas) → DROP directo.
-- =========================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'inter_company_loans'
    )
    BEGIN
        PRINT '[V005 DOWN] master.inter_company_loans no existe — PASO 4 omitido.';
    END
    ELSE
    BEGIN
        DROP TABLE master.inter_company_loans;
        PRINT '[V005 DOWN] Tabla master.inter_company_loans eliminada.';
        PRINT '[V005 DOWN] Constraints (PK, DF_*, CK_*) eliminadas automáticamente.';
    END

    COMMIT TRANSACTION;
    PRINT '[V005 DOWN] PASO 4 completado — tabla eliminada.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V005 DOWN PASO 4 — ROLLBACK ===';
    THROW;
END CATCH;
GO

PRINT '=== PaverOS V005 DOWN completado. Rollback exitoso. ===';
PRINT 'NOTA: Schema master permanece (creado por V001 — no es responsabilidad de V005).';
PRINT 'NOTA: nexus.change_log conserva las entradas de auditoría del periodo V005 (no se purgan).';
GO
