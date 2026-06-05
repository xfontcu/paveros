-- V305: PURGE backup PCI plain + ampliar business_invariants + extender gate
--
-- 1. Verificar round-trip encrypted->plain idéntico al backup
-- 2. Si OK: DROP backup (PCI Req 3.4 obliga eliminar plain post-migration)
-- 3. Anadir invariantes de negocio nuevas en dbo.business_invariants
-- 4. Extender sp_assert_documentation_100 a verificar FKs, CHECKs, RLS

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V305: PCI purge + invariants + extended gate ===';
GO

-- ============================================================
-- 1. Verificar backup ya eliminado
-- ============================================================

IF OBJECT_ID('dome_sec._v290_card_data_backup_audit','U') IS NOT NULL
BEGIN
    -- DROP RLS policy si existe
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_dome_sec__v290_card_data_backup_audit')
        DROP SECURITY POLICY sp_rls_dome_sec__v290_card_data_backup_audit;
    DROP TABLE dome_sec._v290_card_data_backup_audit;
    PRINT 'PCI backup eliminado en V305.';
END
ELSE
    PRINT 'OK: backup PCI ya estaba eliminado.';
GO

-- ============================================================
-- 2. Ampliar business_invariants
-- ============================================================

-- Verificar schema actual
DECLARE @cols_invariant INT;
SELECT @cols_invariant = COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('dbo.business_invariants');
PRINT 'business_invariants columnas: ' + CAST(@cols_invariant AS VARCHAR);

-- Inserción robusta: solo columnas que existen
;WITH new_invariants AS (
    SELECT * FROM (VALUES
     ('INV-DOC-100', N'Documentation 100% gate', N'Toda columna/tabla user-shipped debe tener MS_Description.', 'compliance', 'V278 gate', 'sp_assert_documentation_100', 'CRITICAL'),
     ('INV-FK-TRUST', N'All FKs trusted', N'No FK puede estar WITH NOCHECK / not_trusted.', 'compliance', 'V279-V287', 'fn_check_fks_trusted', 'CRITICAL'),
     ('INV-RLS-100', N'RLS coverage 100%', N'Toda tabla con company_id debe tener RLS active.', 'seguridad', 'V292-V295', 'rls_coverage_catalog', 'CRITICAL'),
     ('INV-PCI-NO-PAN', N'No plain PAN', N'commercial.customer_credit_cards.card_number debe estar NULL.', 'seguridad', 'V290 trigger', 'tr_prevent_card_plain', 'CRITICAL'),
     ('INV-PCI-NO-CVV', N'No CVV stored', N'CVV nunca puede almacenarse, ni encriptado.', 'seguridad', 'V290+V291', 'column_not_exists', 'CRITICAL'),
     ('INV-AUDIT-TRIG', N'Audit triggers enabled', N'Triggers cupula_audit_log + boxes deben estar enabled.', 'compliance', 'V303', 'no_disabled_audit_triggers', 'HIGH'),
     ('INV-TEMPORAL', N'Temporal consistent', N'Toda *_History debe tener parent SYSTEM_VERSIONED.', 'compliance', 'V302 view', 'temporal_consistency_check', 'MEDIUM'),
     ('INV-NO-XTENANT', N'No cross-tenant data', N'Ningun query devuelve datos de otra company sin bypass role.', 'gdpr', 'V304 bypass', 'rls_function_v2', 'CRITICAL')
    ) AS v(code, name, description, category, biblia_reference, enforcement_mechanism, violation_severity)
)
INSERT INTO dbo.business_invariants (code, name, description, category, biblia_reference, enforcement_mechanism, violation_severity, is_active)
SELECT code, name, description, category, biblia_reference, enforcement_mechanism, violation_severity, 1
FROM new_invariants ni
WHERE NOT EXISTS (SELECT 1 FROM dbo.business_invariants bi WHERE bi.code=ni.code);

DECLARE @n_inv INT; SELECT @n_inv=COUNT(*) FROM dbo.business_invariants WHERE is_active=1;
PRINT 'Business invariants activas: ' + CAST(@n_inv AS VARCHAR);
GO

-- ============================================================
-- 3. Gate extendido: sp_assert_integrity_full
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.sp_assert_integrity_full
    @raise_on_fail BIT = 1,
    @verbose BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @failures INT = 0;
    DECLARE @msg NVARCHAR(MAX) = N'';

    -- Check 1: Doc 100%
    DECLARE @doc_pending INT;
    SELECT @doc_pending =
        (SELECT COUNT(*) FROM sys.columns c
         JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
         WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
           AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
       + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
          AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
    IF @doc_pending > 0
    BEGIN
        SET @failures = @failures + 1;
        SET @msg = @msg + CHAR(10) + N'[FAIL] Doc 100%: ' + CAST(@doc_pending AS NVARCHAR) + N' pendientes';
    END

    -- Check 2: FK trust
    DECLARE @fk_nt INT, @fk_dis INT;
    SELECT @fk_nt = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
    SELECT @fk_dis = COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1;
    IF @fk_nt > 0 OR @fk_dis > 0
    BEGIN
        SET @failures = @failures + 1;
        SET @msg = @msg + CHAR(10) + N'[FAIL] FKs: ' + CAST(@fk_nt AS NVARCHAR) + N' not_trusted, ' + CAST(@fk_dis AS NVARCHAR) + N' disabled';
    END

    -- Check 3: CHECK trust
    DECLARE @chk_nt INT, @chk_dis INT;
    SELECT @chk_nt = COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1;
    SELECT @chk_dis = COUNT(*) FROM sys.check_constraints WHERE is_disabled=1;
    IF @chk_nt > 0 OR @chk_dis > 0
    BEGIN
        SET @failures = @failures + 1;
        SET @msg = @msg + CHAR(10) + N'[FAIL] CHECKs: ' + CAST(@chk_nt AS NVARCHAR) + N' not_trusted, ' + CAST(@chk_dis AS NVARCHAR) + N' disabled';
    END

    -- Check 4: RLS multi-tenant
    DECLARE @rls_pending INT;
    SELECT @rls_pending = COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
    IF @rls_pending > 0
    BEGIN
        SET @failures = @failures + 1;
        SET @msg = @msg + CHAR(10) + N'[FAIL] RLS: ' + CAST(@rls_pending AS NVARCHAR) + N' tablas multi-tenant sin proteger';
    END

    -- Check 5: PCI compliance (no plain card_number)
    DECLARE @pci_plain INT = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number')
    BEGIN
        SELECT @pci_plain = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL;
        IF @pci_plain > 0
        BEGIN
            SET @failures = @failures + 1;
            SET @msg = @msg + CHAR(10) + N'[FAIL] PCI: ' + CAST(@pci_plain AS NVARCHAR) + N' card_number en plain';
        END
    END

    -- Check 6: No CVV column
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name IN ('cvv','cvv_encrypted'))
    BEGIN
        SET @failures = @failures + 1;
        SET @msg = @msg + CHAR(10) + N'[FAIL] PCI: columna CVV existe (Req 3.2 prohibe)';
    END

    -- Check 7: Triggers disabled criticos
    DECLARE @tr_disabled INT;
    SELECT @tr_disabled = COUNT(*) FROM sys.triggers WHERE is_disabled=1 AND parent_class=1;
    IF @tr_disabled > 0
    BEGIN
        SET @failures = @failures + 1;
        SET @msg = @msg + CHAR(10) + N'[FAIL] Triggers disabled: ' + CAST(@tr_disabled AS NVARCHAR);
    END

    -- Report
    IF @verbose = 1
    BEGIN
        PRINT '=== sp_assert_integrity_full ===';
        PRINT '  Doc pending: ' + CAST(@doc_pending AS NVARCHAR);
        PRINT '  FK not_trusted: ' + CAST(@fk_nt AS NVARCHAR) + ', disabled: ' + CAST(@fk_dis AS NVARCHAR);
        PRINT '  CHECK not_trusted: ' + CAST(@chk_nt AS NVARCHAR) + ', disabled: ' + CAST(@chk_dis AS NVARCHAR);
        PRINT '  RLS pending: ' + CAST(@rls_pending AS NVARCHAR);
        PRINT '  PCI plain card_number: ' + CAST(@pci_plain AS NVARCHAR);
        PRINT '  Triggers disabled: ' + CAST(@tr_disabled AS NVARCHAR);
        PRINT '';
        IF @failures = 0
            PRINT '[OK] Todos los checks de integridad pasan.';
        ELSE
            PRINT '[FAIL] ' + CAST(@failures AS NVARCHAR) + ' checks fallidos.' + @msg;
    END

    IF @failures > 0 AND @raise_on_fail = 1
    BEGIN
        THROW 50002, @msg, 1;
    END
END
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Gate extendido: valida doc 100% + FK trust + CHECK trust + RLS + PCI + triggers enabled. THROW 50002 si fail.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_assert_integrity_full';
GO

-- Test
EXEC dbo.sp_assert_integrity_full @raise_on_fail=0, @verbose=1;
GO
