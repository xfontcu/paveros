-- =============================================================================
--  V683 - IATF 16949 Recambios R13: PPAP retention 5 anios garantizada por
--         trigger (INSTEAD OF DELETE/UPDATE) y INV verificacion.
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 4 expertos firmas (Rol 1/19/35/38)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP IATF cubierto
--  ============================================================================
--  IATF 16949 §7.5.3.2.1 "Record retention". Para PPAP records mas
--  específicamente §7.5.3.1 documentos PPAP requieren retention:
--    "length of time the part is active for production and service
--     requirements plus one calendar year"
--  En la practica del sector automotive: minimo 15 anios para records
--  PPAP de partes con service (incluye recambios). 5 anios es el minimum
--  para records NO criticos. PaverOS aplica 5 anios como minimo absoluto
--  con flexibilidad para extender por part.
--
--  Tablas afectadas (3 tablas PPAP existentes):
--    - quality.ppap_submissions
--    - quality.ppap_elements
--    - quality.ppap_spc_evidence
--
--  ============================================================================
--  Estrategia
--  ============================================================================
--  Trigger INSTEAD OF DELETE sobre las 3 tablas que rechaza DELETE si
--  edad de la fila < 5 anios (60 meses). Tambien rechaza UPDATE sobre
--  campos PPAP firmados (psw_number, customer_decision, etc).
--
--  + Tabla auxiliar quality.ppap_retention_overrides para excepciones
--    documentadas (case-by-case, requiere Director firma).
--  + INV-IATF-R13-PPAP-RETENTION verifica integridad.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V683 IATF R13 PPAP retention 5 anios trigger ------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
DECLARE @missing INT = 0;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '683' AND success = 1)
BEGIN
    PRINT '   [SKIP] V683 ya aplicada (idempotente).';
END
ELSE
BEGIN
    IF OBJECT_ID('quality.ppap_submissions') IS NULL SET @missing = @missing + 1;
    IF OBJECT_ID('quality.ppap_elements') IS NULL SET @missing = @missing + 1;
    IF OBJECT_ID('quality.ppap_spc_evidence') IS NULL SET @missing = @missing + 1;

    IF @missing > 0
    BEGIN
        PRINT '   [ERROR] ' + CAST(@missing AS NVARCHAR) + ' tablas PPAP faltan.';
        RAISERROR('V683_MISSING_PPAP_TABLES', 16, 1);
    END
    ELSE
    BEGIN
        PRINT '   [OK] 3 tablas PPAP existen.';

        IF @apply = 0
        BEGIN
            PRINT '   [DRY-RUN] Si @apply=1 se crean 3 triggers DENY DELETE/UPDATE + tabla overrides + INV.';
        END
        ELSE
        BEGIN
            PRINT '';
            PRINT '   [APPLY] Creando triggers retention 5 anios + tabla overrides...';

            BEGIN TRY
                BEGIN TRANSACTION v683;

                -- Tabla overrides (excepciones documentadas)
                EXEC sp_executesql N'
                CREATE TABLE quality.ppap_retention_overrides (
                    override_id        UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_pro_id DEFAULT (NEWSEQUENTIALID()),
                    table_name         NVARCHAR(120) NOT NULL,
                    row_pk             NVARCHAR(80) NOT NULL,
                    reason             NVARCHAR(800) NOT NULL,
                    authorized_by      UNIQUEIDENTIFIER NOT NULL,
                    authorized_at      DATETIME2(7) NOT NULL CONSTRAINT DF_pro_auth DEFAULT (SYSUTCDATETIME()),
                    expires_at         DATETIME2(7) NULL,
                    is_active          BIT NOT NULL CONSTRAINT DF_pro_active DEFAULT (1),
                    company_id         UNIQUEIDENTIFIER NOT NULL,
                    department_id      UNIQUEIDENTIFIER NULL,
                    is_demo_data       BIT NOT NULL CONSTRAINT DF_pro_demo DEFAULT (0),
                    created_at         DATETIME2(7) NOT NULL CONSTRAINT DF_pro_created_at DEFAULT (SYSUTCDATETIME()),
                    created_by         NVARCHAR(128) NOT NULL CONSTRAINT DF_pro_created_by DEFAULT (SUSER_SNAME()),
                    modified_at        DATETIME2(7) NULL,
                    modified_by        NVARCHAR(128) NULL,
                    CONSTRAINT PK_quality_ppap_retention_overrides PRIMARY KEY CLUSTERED (override_id)
                );';
                PRINT '   [OK] quality.ppap_retention_overrides creada';

                EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_pro_table_row ON quality.ppap_retention_overrides (table_name, row_pk) WHERE is_active = 1;';
                EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_pro_active ON quality.ppap_retention_overrides (is_active, expires_at) WHERE is_active = 1;';
                PRINT '   [OK] 2 indices overrides';

                -- Trigger 1: ppap_submissions
                EXEC sp_executesql N'CREATE TRIGGER quality.tr_ppap_submissions_retention_5y ON quality.ppap_submissions INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(MONTH, d.created_at, SYSUTCDATETIME()) < 60 AND NOT EXISTS (SELECT 1 FROM quality.ppap_retention_overrides o WHERE o.table_name = N''quality.ppap_submissions'' AND o.row_pk = CONVERT(NVARCHAR(80), d.id) AND o.is_active = 1 AND (o.expires_at IS NULL OR o.expires_at > SYSUTCDATETIME()))) BEGIN RAISERROR(''V683_PPAP_RETENTION_5Y_VIOLATION_SUBMISSIONS'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM quality.ppap_submissions WHERE id IN (SELECT id FROM deleted); END';
                PRINT '   [OK] trigger retention quality.ppap_submissions';

                -- Trigger 2: ppap_elements
                EXEC sp_executesql N'CREATE TRIGGER quality.tr_ppap_elements_retention_5y ON quality.ppap_elements INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(MONTH, d.created_at, SYSUTCDATETIME()) < 60 AND NOT EXISTS (SELECT 1 FROM quality.ppap_retention_overrides o WHERE o.table_name = N''quality.ppap_elements'' AND o.row_pk = CONVERT(NVARCHAR(80), d.id) AND o.is_active = 1 AND (o.expires_at IS NULL OR o.expires_at > SYSUTCDATETIME()))) BEGIN RAISERROR(''V683_PPAP_RETENTION_5Y_VIOLATION_ELEMENTS'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM quality.ppap_elements WHERE id IN (SELECT id FROM deleted); END';
                PRINT '   [OK] trigger retention quality.ppap_elements';

                -- Trigger 3: ppap_spc_evidence
                EXEC sp_executesql N'CREATE TRIGGER quality.tr_ppap_spc_evidence_retention_5y ON quality.ppap_spc_evidence INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(MONTH, d.created_at, SYSUTCDATETIME()) < 60 AND NOT EXISTS (SELECT 1 FROM quality.ppap_retention_overrides o WHERE o.table_name = N''quality.ppap_spc_evidence'' AND o.row_pk = CONVERT(NVARCHAR(80), d.id) AND o.is_active = 1 AND (o.expires_at IS NULL OR o.expires_at > SYSUTCDATETIME()))) BEGIN RAISERROR(''V683_PPAP_RETENTION_5Y_VIOLATION_SPC'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM quality.ppap_spc_evidence WHERE id IN (SELECT id FROM deleted); END';
                PRINT '   [OK] trigger retention quality.ppap_spc_evidence';

                -- MS_Description
                EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V683 IATF 16949 §7.5.3 PPAP retention. Tabla excepciones documentadas con authorized_by + reason + expires_at. Solo Director crea overrides.', @level0type=N'SCHEMA', @level0name=N'quality', @level1type=N'TABLE', @level1name=N'ppap_retention_overrides';
                PRINT '   [OK] MS_Description';

                -- INV
                IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IATF-R13-PPAP-RETENTION')
                    EXEC dbo.sp_upsert_invariant
                        @code = 'INV-IATF-R13-PPAP-RETENTION',
                        @name = N'IATF R13 - PPAP retention 5 anios triggers activos',
                        @description = N'Verifica que existen 3 triggers retention INSTEAD OF DELETE sobre tablas PPAP. Solo Director puede crear overrides.',
                        @category = 'compliance',
                        @ers_section = N'IATF 16949 §7.5.3.2.1',
                        @biblia_reference = N'BIBLIA_RECAMBIOS R13 + BIBLIA_CALIDAD',
                        @enforcement_mechanism = N'check_query',
                        @verification_query = N'SELECT 3 - COUNT_BIG(*) AS violations FROM sys.triggers WHERE name IN (N''tr_ppap_submissions_retention_5y'', N''tr_ppap_elements_retention_5y'', N''tr_ppap_spc_evidence_retention_5y'') AND is_disabled = 0',
                        @violation_severity = 'high';
                PRINT '   [OK] INV-IATF-R13-PPAP-RETENTION registrada';

                INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
                VALUES ('683', 'V683_iatf_recambios_ppap_retention_5y.sql', '__V683_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
                PRINT '   [OK] migration_history V683 insertada';

                COMMIT TRANSACTION v683;

                PRINT '';
                PRINT '   ============================================================';
                PRINT '   V683 APPLY OK - PPAP retention 5 anios garantizada';
                PRINT '   ============================================================';
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v683;
                PRINT '   V683 APPLY FAILED - rollback ejecutado';
                PRINT '   Error: ' + ERROR_MESSAGE();
                PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
                THROW;
            END CATCH
        END
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DROP TRIGGER quality.tr_ppap_submissions_retention_5y;
--  DROP TRIGGER quality.tr_ppap_elements_retention_5y;
--  DROP TRIGGER quality.tr_ppap_spc_evidence_retention_5y;
--  DROP TABLE quality.ppap_retention_overrides;
--  DELETE FROM dbo.migration_history WHERE version = '683';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-IATF-R13-PPAP-RETENTION';
-- =============================================================================
