-- =============================================================================
--  V682 - IATF 16949 Recambios R9: Sign-off Concilio Ingenieria
--         pre-fabricacion de recambio (workflow firma hash-protected).
--
--  Cierre gap R9 audit IATF Recambios.
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 4 expertos firmas (Rol 1/13/26/35)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP IATF cubierto
--  ============================================================================
--  IATF 16949 §8.3.5 "Design and development outputs" + §8.3.6 "Design and
--  development changes". Cada recambio nuevo o cambio de revision DEBE tener:
--    - Aprobacion formal de Ingenieria (Rol 26 Lead Engineering)
--    - Verificacion conformidad PPAP (Rol 35 Calidad)
--    - Firma Compliance Manager (Rol 13)
--    - Hash cadena (anti-tampering)
--    - Vinculacion con spare_part_inventory + die_id + revision
--
--  ============================================================================
--  Estrategia
--  ============================================================================
--  Nueva tabla engineering.spare_part_approvals con:
--    - FK spare_part_id -> maintenance.spare_part_inventory(id)
--    - approval_type (NEW | REVISION | DEACTIVATION)
--    - 3 slots firmas (engineering_lead_id + quality_lead_id + compliance_id)
--    - Estado workflow (DRAFT | PENDING_ENG | PENDING_QC | PENDING_COMP | APPROVED | REJECTED)
--    - hash_chain anti-tampering (link previous_approval_hash + current_hash)
--    - revision NVARCHAR(20)
--    - approval_date DATETIME2(7)
--    - rejection_reason NVARCHAR(800)
--    - company_id + department_id + is_demo_data (RLS 4-dim)
--
--  + 5 indices
--  + RLS 4-dim
--  + INV-IATF-R9-ENG-SIGNOFF
--  + Trigger DENY DELETE para retention auditoria
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V682 IATF R9 Sign-off Ingenieria recambios --------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '682' AND success = 1)
BEGIN
    PRINT '   [SKIP] V682 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('maintenance.spare_part_inventory') IS NULL
BEGIN
    PRINT '   [ERROR] Falta maintenance.spare_part_inventory.';
    RAISERROR('V682_REQUIRES_SPARE_PART_INVENTORY', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] maintenance.spare_part_inventory existe.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se crea engineering.spare_part_approvals + 5 indices + RLS + trigger + INV.';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Creando engineering.spare_part_approvals...';

        BEGIN TRY
            BEGIN TRANSACTION v682;

            EXEC sp_executesql N'
            CREATE TABLE engineering.spare_part_approvals (
                approval_id           UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_spa_id DEFAULT (NEWSEQUENTIALID()),
                spare_part_id         UNIQUEIDENTIFIER NOT NULL,
                approval_type         VARCHAR(20) NOT NULL CONSTRAINT CK_spa_type CHECK (approval_type IN (''NEW'', ''REVISION'', ''DEACTIVATION'')),
                revision              NVARCHAR(20) NOT NULL,
                status                VARCHAR(20) NOT NULL CONSTRAINT DF_spa_status DEFAULT (''DRAFT'') CONSTRAINT CK_spa_status CHECK (status IN (''DRAFT'', ''PENDING_ENG'', ''PENDING_QC'', ''PENDING_COMP'', ''APPROVED'', ''REJECTED'')),
                engineering_lead_id   UNIQUEIDENTIFIER NULL,
                engineering_signed_at DATETIME2(7) NULL,
                quality_lead_id       UNIQUEIDENTIFIER NULL,
                quality_signed_at     DATETIME2(7) NULL,
                compliance_id         UNIQUEIDENTIFIER NULL,
                compliance_signed_at  DATETIME2(7) NULL,
                approval_date         DATETIME2(7) NULL,
                rejection_reason      NVARCHAR(800) NULL,
                rejected_by           UNIQUEIDENTIFIER NULL,
                previous_approval_id  UNIQUEIDENTIFIER NULL,
                previous_approval_hash VARBINARY(32) NULL,
                current_hash          VARBINARY(32) NULL,
                ppap_submission_id    UNIQUEIDENTIFIER NULL,
                ppap_level            INT NULL,
                die_id                UNIQUEIDENTIFIER NULL,
                die_component_id      UNIQUEIDENTIFIER NULL,
                notes                 NVARCHAR(MAX) NULL,
                company_id            UNIQUEIDENTIFIER NOT NULL,
                department_id         UNIQUEIDENTIFIER NULL,
                is_demo_data          BIT NOT NULL CONSTRAINT DF_spa_demo DEFAULT (0),
                created_at            DATETIME2(7) NOT NULL CONSTRAINT DF_spa_created_at DEFAULT (SYSUTCDATETIME()),
                created_by            NVARCHAR(128) NOT NULL CONSTRAINT DF_spa_created_by DEFAULT (SUSER_SNAME()),
                modified_at           DATETIME2(7) NULL,
                modified_by           NVARCHAR(128) NULL,
                CONSTRAINT PK_engineering_spare_part_approvals PRIMARY KEY CLUSTERED (approval_id),
                CONSTRAINT FK_spa_spare_part FOREIGN KEY (spare_part_id) REFERENCES maintenance.spare_part_inventory(id),
                CONSTRAINT FK_spa_previous FOREIGN KEY (previous_approval_id) REFERENCES engineering.spare_part_approvals(approval_id)
            );';
            PRINT '   [OK] tabla engineering.spare_part_approvals creada';

            -- 5 indices performance
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_spa_spare_revision ON engineering.spare_part_approvals (spare_part_id, revision, status);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_spa_status_pending ON engineering.spare_part_approvals (status, created_at DESC) WHERE status IN (''PENDING_ENG'', ''PENDING_QC'', ''PENDING_COMP'');';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_spa_approved ON engineering.spare_part_approvals (approval_date DESC) WHERE status = ''APPROVED'';';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_spa_company_dept ON engineering.spare_part_approvals (company_id, department_id) INCLUDE (is_demo_data);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_spa_ppap_link ON engineering.spare_part_approvals (ppap_submission_id) WHERE ppap_submission_id IS NOT NULL;';
            PRINT '   [OK] 5 indices performance';

            -- RLS 4-dim
            EXEC sp_executesql N'CREATE SECURITY POLICY engineering.sp_rls_spare_part_approvals ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON engineering.spare_part_approvals, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON engineering.spare_part_approvals AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON engineering.spare_part_approvals AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON engineering.spare_part_approvals BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON engineering.spare_part_approvals BEFORE DELETE WITH (STATE = ON);';
            PRINT '   [OK] RLS 4-dim FILTER + 4 BLOCK';

            -- Trigger DENY DELETE (retention auditoria 5+ anios)
            EXEC sp_executesql N'CREATE TRIGGER engineering.tr_spa_deny_delete ON engineering.spare_part_approvals INSTEAD OF DELETE AS BEGIN RAISERROR(''V682_R9_DELETE_FORBIDDEN_RETENTION_5Y'', 16, 1); ROLLBACK TRANSACTION; END';
            PRINT '   [OK] trigger DENY DELETE (retention IATF 5+ anios)';

            -- MS_Description
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V682 IATF 16949 §8.3.5 + §8.3.6 sign-off Concilio Ingenieria pre-fabricacion recambio. Workflow 4 estados (DRAFT/PENDING_ENG/PENDING_QC/PENDING_COMP) hasta APPROVED|REJECTED. Hash-chain anti-tampering. Trigger DENY DELETE para retention 5+ anios.', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'spare_part_approvals';
            PRINT '   [OK] MS_Description';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IATF-R9-ENG-SIGNOFF')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-IATF-R9-ENG-SIGNOFF',
                    @name = N'IATF R9 - sign-off Concilio Ingenieria recambios',
                    @description = N'Cada spare_part_approvals status=APPROVED debe tener engineering_lead_id + quality_lead_id + compliance_id NOT NULL + 3 signed_at NOT NULL + approval_date NOT NULL + current_hash NOT NULL.',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §8.3.5 + §8.3.6',
                    @biblia_reference = N'BIBLIA_RECAMBIOS R9 + BIBLIA_INGENIERIA',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM engineering.spare_part_approvals WHERE status = ''APPROVED'' AND (engineering_lead_id IS NULL OR quality_lead_id IS NULL OR compliance_id IS NULL OR engineering_signed_at IS NULL OR quality_signed_at IS NULL OR compliance_signed_at IS NULL OR approval_date IS NULL OR current_hash IS NULL)',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-IATF-R9-ENG-SIGNOFF registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('682', 'V682_iatf_recambios_engineering_signoff.sql', '__V682_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V682 insertada';

            COMMIT TRANSACTION v682;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V682 APPLY OK - IATF R9 sign-off engineering operativo';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v682;
            PRINT '   V682 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DROP TRIGGER engineering.tr_spa_deny_delete;
--  DROP SECURITY POLICY engineering.sp_rls_spare_part_approvals;
--  DROP TABLE engineering.spare_part_approvals;
--  DELETE FROM dbo.migration_history WHERE version = '682';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-IATF-R9-ENG-SIGNOFF';
-- =============================================================================
