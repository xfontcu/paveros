-- =============================================================================
-- V738 - Re-certificar constraints v430 softlock (WITH CHECK CHECK CONSTRAINT)
-- =============================================================================
-- Autor   : Sonnet-A / Oleada1-IATF-Critical (2026-06-05)
-- Req     : Forense 2026-06-05 - is_not_trusted=1 en 2 CHECK constraints
-- Clausula: IATF 16949 §9.2 (auditoria interna - integridad datos)
-- Contexto V430:
--   V430 creo CK_compliance_audit_ledger_v430_softlock y
--   CK_audit_audit_ledger_v430_softlock con clausula (1)=(0), NOCHECK.
--   El objetivo era impedir nuevos INSERTs en las 2 tablas huerfanas.
--   El softlock es INTENCIONAL: CHECK (1=0) viola cualquier fila existente,
--   por lo que la certificacion WITH CHECK solo es posible en tablas con 0 filas.
-- ANALISIS DE FILAS:
--   compliance.audit_ledger: 0 filas -> WITH CHECK es seguro (0 filas que violar).
--   audit.audit_ledger:      2 filas -> WITH CHECK FALLARA (1=0 viola las 2 filas).
-- DECISION:
--   1. compliance.audit_ledger: ALTER TABLE WITH CHECK CHECK CONSTRAINT -> OK.
--   2. audit.audit_ledger: se documenta como deuda conocida V430-DEBT-001.
--      El constraint es funcionalmente correcto (impide INSERTs) pero
--      is_not_trusted=1 persiste porque las 2 filas historicas (pre-V430,
--      2026-04-23) no pueden certificarse sin violar el softlock.
--      La exclusion en sp_check_all_invariants (NOT LIKE '%_v430_softlock')
--      ya documenta este caso como exento de INV-032.
-- INV relacionados:
--   INV-032: ya excluye los v430_softlock con NOT LIKE '%_v430_softlock'.
--   No hay INV que exija is_not_trusted=0 en softlocks V430.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

USE PaverBD;
GO

DECLARE @start        DATETIME2(7) = SYSUTCDATETIME();
DECLARE @cnt_rows_cpl BIGINT;
DECLARE @cnt_rows_aud BIGINT;

PRINT N'================================================================';
PRINT N'V738 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Re-certificar constraints v430 softlock';
PRINT N'================================================================';

-- Verificar que los constraints existen
IF OBJECT_ID(N'compliance.audit_ledger', N'U') IS NULL
    OR OBJECT_ID(N'audit.audit_ledger', N'U') IS NULL
BEGIN
    PRINT N'AVISO: Una o ambas tablas audit_ledger no existen. Verificar entorno.';
    GOTO migration_done;
END

-- Contar filas
SELECT @cnt_rows_cpl = COUNT_BIG(*) FROM compliance.audit_ledger;
SELECT @cnt_rows_aud = COUNT_BIG(*) FROM audit.audit_ledger;

PRINT N'compliance.audit_ledger filas: ' + CAST(@cnt_rows_cpl AS NVARCHAR(10));
PRINT N'audit.audit_ledger filas:      ' + CAST(@cnt_rows_aud AS NVARCHAR(10));

BEGIN TRY
    BEGIN TRAN;

    -- -------------------------------------------------------------------------
    -- compliance.audit_ledger: 0 filas -> WITH CHECK es seguro
    -- -------------------------------------------------------------------------
    IF @cnt_rows_cpl = 0
    BEGIN
        IF EXISTS (
            SELECT 1 FROM sys.check_constraints
            WHERE name = N'CK_compliance_audit_ledger_v430_softlock'
              AND is_not_trusted = 1
        )
        BEGIN
            ALTER TABLE compliance.audit_ledger
                WITH CHECK CHECK CONSTRAINT CK_compliance_audit_ledger_v430_softlock;
            PRINT N'CK_compliance_audit_ledger_v430_softlock: certificado WITH CHECK (is_not_trusted->0).';
        END
        ELSE
        BEGIN
            PRINT N'CK_compliance_audit_ledger_v430_softlock: ya trusted o no existe - saltando.';
        END
    END
    ELSE
    BEGIN
        PRINT N'AVISO: compliance.audit_ledger tiene ' + CAST(@cnt_rows_cpl AS NVARCHAR(10))
              + N' filas. WITH CHECK sobre (1=0) fallaria. Saltando.';
        PRINT N'ACCION REQUERIDA: analizar por que hay filas en tabla softlockeada.';
    END

    -- -------------------------------------------------------------------------
    -- audit.audit_ledger: 2 filas historicas -> WITH CHECK no es posible
    -- -------------------------------------------------------------------------
    IF @cnt_rows_aud > 0
    BEGIN
        PRINT N'';
        PRINT N'V430-DEBT-001: CK_audit_audit_ledger_v430_softlock permanece is_not_trusted=1.';
        PRINT N'  Motivo: ' + CAST(@cnt_rows_aud AS NVARCHAR(10)) + N' fila(s) historica(s) de 2026-04-23';
        PRINT N'  violan la clausula (1=0). El constraint es correcto - impide nuevos INSERTs.';
        PRINT N'  Exencion documentada en sp_check_all_invariants (NOT LIKE ''%_v430_softlock'').';
        PRINT N'  Opcion de resolucion definitiva: mover las 2 filas a obsoleto/ y truncar.';
        PRINT N'  Requiere autorizacion Director (PGO: NUNCA borrar datos sin mover a obsoleto/).';
    END
    ELSE
    BEGIN
        IF EXISTS (
            SELECT 1 FROM sys.check_constraints
            WHERE name = N'CK_audit_audit_ledger_v430_softlock'
              AND is_not_trusted = 1
        )
        BEGIN
            ALTER TABLE audit.audit_ledger
                WITH CHECK CHECK CONSTRAINT CK_audit_audit_ledger_v430_softlock;
            PRINT N'CK_audit_audit_ledger_v430_softlock: certificado WITH CHECK (is_not_trusted->0).';
        END
        ELSE
        BEGIN
            PRINT N'CK_audit_audit_ledger_v430_softlock: ya trusted o no existe - saltando.';
        END
    END

    -- Registrar migracion
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '738')
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES ('738', 'V738_recheck_v430_softlock_constraints.sql', 'V738-RECHECK-V430-SOFTLOCK-COMPLIANCE-OLEADA1', SUSER_SNAME(), SYSUTCDATETIME(), 1);
        PRINT N'migration_history: V738 registrado.';
    END

    COMMIT TRAN;
    PRINT N'V738 COMMIT OK.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'ERROR V738: ' + ERROR_MESSAGE();
    PRINT N'Numero: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
    PRINT N'Linea:  ' + CAST(ERROR_LINE() AS NVARCHAR(10));
    THROW;
END CATCH

migration_done:
-- POST-FLIGHT: estado final de los constraints
PRINT N'';
PRINT N'POST-FLIGHT - estado constraints v430_softlock:';
SELECT
    OBJECT_SCHEMA_NAME(parent_object_id) AS schema_name,
    OBJECT_NAME(parent_object_id)        AS table_name,
    name                                 AS constraint_name,
    is_disabled,
    is_not_trusted
FROM sys.check_constraints
WHERE name LIKE N'%v430_softlock%';

PRINT N'================================================================';
PRINT N'V738 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'================================================================';
GO
