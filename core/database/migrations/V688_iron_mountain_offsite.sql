-- =============================================================================
--  V688 - Iron Mountain offsite custody registro (gap critico DR)
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 6 expertos firmas
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  Tabla dome_dr.offsite_custody + 1 INV + trigger DENY DELETE retention 7y.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V688 DR Iron Mountain offsite custody --------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '688' AND success = 1)
BEGIN
    PRINT '   [SKIP] V688 ya aplicada (idempotente).';
END
ELSE IF SCHEMA_ID('dome_dr') IS NULL
BEGIN
    PRINT '   [ERROR] Falta schema dome_dr.';
    RAISERROR('V688_REQUIRES_DOME_DR_SCHEMA', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] dome_dr schema existe.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se crea dome_dr.offsite_custody + INV + trigger.';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Creando dome_dr.offsite_custody...';

        BEGIN TRY
            BEGIN TRANSACTION v688;

            EXEC sp_executesql N'
            CREATE TABLE dome_dr.offsite_custody (
                custody_id           UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_oc_id DEFAULT (NEWSEQUENTIALID()),
                vendor               VARCHAR(60) NOT NULL,
                vendor_ref           NVARCHAR(120) NOT NULL,
                assets_inventory     NVARCHAR(MAX) NOT NULL,
                shipped_at           DATETIME2(7) NOT NULL,
                received_at          DATETIME2(7) NULL,
                retrieved_at         DATETIME2(7) NULL,
                retention_until      DATE NOT NULL,
                cert_link            VARCHAR(800) NULL,
                hash_chain           VARBINARY(32) NULL,
                shipping_carrier     NVARCHAR(80) NULL,
                shipping_cost_eur    DECIMAL(10,2) NULL,
                notes                NVARCHAR(MAX) NULL,
                company_id           UNIQUEIDENTIFIER NOT NULL,
                department_id        UNIQUEIDENTIFIER NULL,
                is_demo_data         BIT NOT NULL CONSTRAINT DF_oc_demo DEFAULT (0),
                created_at           DATETIME2(7) NOT NULL CONSTRAINT DF_oc_created_at DEFAULT (SYSUTCDATETIME()),
                created_by           NVARCHAR(128) NOT NULL CONSTRAINT DF_oc_created_by DEFAULT (SUSER_SNAME()),
                modified_at          DATETIME2(7) NULL,
                modified_by          NVARCHAR(128) NULL,
                CONSTRAINT PK_dome_dr_offsite_custody PRIMARY KEY CLUSTERED (custody_id),
                CONSTRAINT UQ_oc_vendor_ref UNIQUE (vendor, vendor_ref),
                CONSTRAINT CK_oc_vendor CHECK (vendor IN (N''Iron Mountain'', N''AWS S3 Glacier'', N''Azure Cool Blob'', N''Internal NAS'', N''Other''))
            );';
            PRINT '   [OK] tabla dome_dr.offsite_custody creada';

            -- Indices
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_oc_shipped ON dome_dr.offsite_custody (shipped_at DESC);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_oc_retention ON dome_dr.offsite_custody (retention_until) WHERE retrieved_at IS NULL;';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_oc_vendor_status ON dome_dr.offsite_custody (vendor, shipped_at DESC) WHERE retrieved_at IS NULL;';
            PRINT '   [OK] 3 indices';

            -- Trigger DENY DELETE retention 7 anios
            EXEC sp_executesql N'CREATE TRIGGER dome_dr.tr_oc_deny_delete_7y ON dome_dr.offsite_custody INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(YEAR, d.created_at, SYSUTCDATETIME()) < 7) BEGIN RAISERROR(''V688_OFFSITE_CUSTODY_DELETE_FORBIDDEN_RETENTION_7Y'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM dome_dr.offsite_custody WHERE custody_id IN (SELECT custody_id FROM deleted); END';
            PRINT '   [OK] trigger DENY DELETE 7 anios';

            -- MS_Description
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V688 DR Iron Mountain offsite custody registro. Trigger DENY DELETE retention 7 anios. Vendor: Iron Mountain | AWS S3 Glacier | Azure Cool Blob | Internal NAS.', @level0type=N'SCHEMA', @level0name=N'dome_dr', @level1type=N'TABLE', @level1name=N'offsite_custody';
            PRINT '   [OK] MS_Description';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DR-IRON-MOUNTAIN-FRESH')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-DR-IRON-MOUNTAIN-FRESH',
                    @name = N'DR Iron Mountain offsite fresh (envio trimestral)',
                    @description = N'Warn si ultimo envio offsite > 90 dias. Target: trimestral.',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §6.1 + ISO 27001 A.17',
                    @biblia_reference = N'BIBLIA_CONTINUIDAD_DIGITAL',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM dome_dr.offsite_custody WHERE shipped_at >= DATEADD(DAY, -90, SYSUTCDATETIME())) THEN 0 ELSE 1 END AS violations',
                    @violation_severity = 'medium';
            PRINT '   [OK] INV-DR-IRON-MOUNTAIN-FRESH registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('688', 'V688_iron_mountain_offsite.sql', '__V688_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V688 insertada';

            COMMIT TRANSACTION v688;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V688 APPLY OK - Iron Mountain offsite custody registro';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v688;
            PRINT '   V688 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DROP TRIGGER dome_dr.tr_oc_deny_delete_7y;
--  DROP TABLE dome_dr.offsite_custody;
--  DELETE FROM dbo.migration_history WHERE version = '688';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-DR-IRON-MOUNTAIN-FRESH';
-- =============================================================================
