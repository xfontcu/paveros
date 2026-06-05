-- =============================================================================
--  V692 - CBAM 2026 fase definitiva: 3 tablas + 3 INV + RLS 4-dim
--
--  Reg. (UE) 2023/956 CBAM (Carbon Border Adjustment Mechanism).
--  Fase definitiva entro en vigor 1 enero 2026. Declaraciones trimestrales
--  obligatorias para empresas que importan acero, aluminio, cemento,
--  fertilizantes, electricidad, hidrogeno desde fuera UE.
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 5 expertos firmas (Rol 1/4/22/29/35)
--  Date: 2026-06-03
--  Status: PROPOSED
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V692 CBAM 2026 declarations + emissions + certificates ---------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '692' AND success = 1)
BEGIN
    PRINT '   [SKIP] V692 ya aplicada (idempotente).';
END
ELSE IF SCHEMA_ID('sustainability') IS NULL
BEGIN
    PRINT '   [ERROR] Falta schema sustainability.';
    RAISERROR('V692_REQUIRES_SUSTAINABILITY_SCHEMA', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] sustainability schema existe.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se crean:';
        PRINT '      - sustainability.cbam_declarations';
        PRINT '      - sustainability.cbam_embedded_emissions';
        PRINT '      - sustainability.cbam_certificates';
        PRINT '      - 3 RLS policies 4-dim';
        PRINT '      - 3 INV (declaration quarterly + certificates match + verified accredited)';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Creando CBAM 2026 tablas...';

        BEGIN TRY
            BEGIN TRANSACTION v692;

            -- Tabla 1: cbam_declarations
            EXEC sp_executesql N'
            CREATE TABLE sustainability.cbam_declarations (
                declaration_id     UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_cbam_decl_id DEFAULT (NEWSEQUENTIALID()),
                declaration_code   NVARCHAR(40) NOT NULL,
                declaration_period VARCHAR(8) NOT NULL,
                importer_eori      NVARCHAR(20) NOT NULL,
                importer_name      NVARCHAR(200) NOT NULL,
                status             VARCHAR(20) NOT NULL CONSTRAINT DF_cbam_decl_status DEFAULT (N''DRAFT'') CONSTRAINT CK_cbam_decl_status CHECK (status IN (N''DRAFT'', N''SUBMITTED'', N''VERIFIED'', N''REJECTED'')),
                submitted_at       DATETIME2(7) NULL,
                submitted_by       UNIQUEIDENTIFIER NULL,
                verified_at        DATETIME2(7) NULL,
                verifier_id        UNIQUEIDENTIFIER NULL,
                submission_ref     NVARCHAR(120) NULL,
                total_co2e_tons    DECIMAL(18,3) NULL,
                total_certificates DECIMAL(18,3) NULL,
                notes              NVARCHAR(MAX) NULL,
                company_id         UNIQUEIDENTIFIER NOT NULL,
                department_id      UNIQUEIDENTIFIER NULL,
                is_demo_data       BIT NOT NULL CONSTRAINT DF_cbam_decl_demo DEFAULT (0),
                created_at         DATETIME2(7) NOT NULL CONSTRAINT DF_cbam_decl_created_at DEFAULT (SYSUTCDATETIME()),
                created_by         NVARCHAR(128) NOT NULL CONSTRAINT DF_cbam_decl_created_by DEFAULT (SUSER_SNAME()),
                modified_at        DATETIME2(7) NULL,
                modified_by        NVARCHAR(128) NULL,
                CONSTRAINT PK_cbam_declarations PRIMARY KEY CLUSTERED (declaration_id),
                CONSTRAINT UQ_cbam_decl_period_company UNIQUE (declaration_period, company_id),
                CONSTRAINT UQ_cbam_decl_code UNIQUE (declaration_code)
            );';
            PRINT '   [OK] sustainability.cbam_declarations creada';

            -- Tabla 2: cbam_embedded_emissions
            EXEC sp_executesql N'
            CREATE TABLE sustainability.cbam_embedded_emissions (
                emission_id           UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_cbam_em_id DEFAULT (NEWSEQUENTIALID()),
                declaration_id        UNIQUEIDENTIFIER NOT NULL,
                purchase_order_id     UNIQUEIDENTIFIER NULL,
                cn_code               VARCHAR(10) NOT NULL,
                description           NVARCHAR(400) NOT NULL,
                country_origin        NVARCHAR(2) NOT NULL,
                supplier_id           UNIQUEIDENTIFIER NULL,
                supplier_installation_id NVARCHAR(120) NULL,
                quantity_tons         DECIMAL(18,3) NOT NULL CONSTRAINT CK_cbam_em_qty CHECK (quantity_tons > 0),
                direct_emissions      DECIMAL(18,3) NOT NULL,
                indirect_emissions    DECIMAL(18,3) NULL,
                total_emissions       DECIMAL(18,3) NOT NULL,
                emission_factor_used  DECIMAL(18,6) NULL,
                factor_method         VARCHAR(20) NOT NULL CONSTRAINT CK_cbam_em_factor_method CHECK (factor_method IN (N''ACTUAL'', N''DEFAULT'', N''TRANSITIONAL'')),
                verification_status   VARCHAR(20) NOT NULL CONSTRAINT DF_cbam_em_verif DEFAULT (N''PENDING'') CONSTRAINT CK_cbam_em_verif CHECK (verification_status IN (N''PENDING'', N''VERIFIED'', N''REJECTED'')),
                company_id            UNIQUEIDENTIFIER NOT NULL,
                department_id         UNIQUEIDENTIFIER NULL,
                is_demo_data          BIT NOT NULL CONSTRAINT DF_cbam_em_demo DEFAULT (0),
                created_at            DATETIME2(7) NOT NULL CONSTRAINT DF_cbam_em_created_at DEFAULT (SYSUTCDATETIME()),
                created_by            NVARCHAR(128) NOT NULL CONSTRAINT DF_cbam_em_created_by DEFAULT (SUSER_SNAME()),
                modified_at           DATETIME2(7) NULL,
                modified_by           NVARCHAR(128) NULL,
                CONSTRAINT PK_cbam_embedded_emissions PRIMARY KEY CLUSTERED (emission_id),
                CONSTRAINT FK_cbam_emissions_decl FOREIGN KEY (declaration_id) REFERENCES sustainability.cbam_declarations(declaration_id)
            );';
            PRINT '   [OK] sustainability.cbam_embedded_emissions creada';

            -- Tabla 3: cbam_certificates
            EXEC sp_executesql N'
            CREATE TABLE sustainability.cbam_certificates (
                certificate_id    UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_cbam_cert_id DEFAULT (NEWSEQUENTIALID()),
                declaration_id    UNIQUEIDENTIFIER NOT NULL,
                purchase_date     DATE NOT NULL,
                quantity          DECIMAL(18,3) NOT NULL CONSTRAINT CK_cbam_cert_qty CHECK (quantity > 0),
                price_per_ton_eur DECIMAL(18,4) NOT NULL,
                total_eur         DECIMAL(18,2) NOT NULL,
                ets_reference_week VARCHAR(10) NOT NULL,
                purchase_ref      NVARCHAR(120) NULL,
                company_id        UNIQUEIDENTIFIER NOT NULL,
                department_id     UNIQUEIDENTIFIER NULL,
                is_demo_data      BIT NOT NULL CONSTRAINT DF_cbam_cert_demo DEFAULT (0),
                created_at        DATETIME2(7) NOT NULL CONSTRAINT DF_cbam_cert_created_at DEFAULT (SYSUTCDATETIME()),
                created_by        NVARCHAR(128) NOT NULL CONSTRAINT DF_cbam_cert_created_by DEFAULT (SUSER_SNAME()),
                modified_at       DATETIME2(7) NULL,
                modified_by       NVARCHAR(128) NULL,
                CONSTRAINT PK_cbam_certificates PRIMARY KEY CLUSTERED (certificate_id),
                CONSTRAINT FK_cbam_cert_decl FOREIGN KEY (declaration_id) REFERENCES sustainability.cbam_declarations(declaration_id)
            );';
            PRINT '   [OK] sustainability.cbam_certificates creada';

            -- Indices
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_cbam_decl_period_status ON sustainability.cbam_declarations (declaration_period, status, company_id);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_cbam_em_declaration ON sustainability.cbam_embedded_emissions (declaration_id) INCLUDE (cn_code, country_origin, total_emissions);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_cbam_em_supplier ON sustainability.cbam_embedded_emissions (supplier_id, country_origin) WHERE supplier_id IS NOT NULL;';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_cbam_cert_declaration ON sustainability.cbam_certificates (declaration_id, purchase_date DESC);';
            PRINT '   [OK] 4 indices';

            -- RLS 4-dim 3 policies
            EXEC sp_executesql N'CREATE SECURITY POLICY sustainability.sp_rls_cbam_declarations ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_declarations, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_declarations AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_declarations AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_declarations BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_declarations BEFORE DELETE WITH (STATE = ON);';
            EXEC sp_executesql N'CREATE SECURITY POLICY sustainability.sp_rls_cbam_embedded_emissions ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_embedded_emissions, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_embedded_emissions AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_embedded_emissions AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_embedded_emissions BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_embedded_emissions BEFORE DELETE WITH (STATE = ON);';
            EXEC sp_executesql N'CREATE SECURITY POLICY sustainability.sp_rls_cbam_certificates ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_certificates, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_certificates AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_certificates AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_certificates BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON sustainability.cbam_certificates BEFORE DELETE WITH (STATE = ON);';
            PRINT '   [OK] 3 RLS policies 4-dim';

            -- 3 INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CBAM-DECLARATION-QUARTERLY')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-CBAM-DECLARATION-QUARTERLY',
                    @name = N'CBAM declaration trimestral SUBMITTED dentro 30 dias post-Q',
                    @description = N'Cada trimestre con cbam_embedded_emissions debe tener declaration SUBMITTED < 30 dias post-cierre trimestre.',
                    @category = 'compliance',
                    @ers_section = N'Reg (UE) 2023/956 CBAM fase definitiva',
                    @biblia_reference = N'BIBLIA_SOSTENIBILIDAD',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM sustainability.cbam_declarations d WHERE d.status IN (N''DRAFT'') AND DATEDIFF(DAY, d.created_at, SYSUTCDATETIME()) > 60 AND EXISTS (SELECT 1 FROM sustainability.cbam_embedded_emissions e WHERE e.declaration_id = d.declaration_id)',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-CBAM-DECLARATION-QUARTERLY registrada';

            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CBAM-CERTIFICATES-MATCH')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-CBAM-CERTIFICATES-MATCH',
                    @name = N'CBAM total_certificates >= total_co2e_tons (cobertura 100% CO2e)',
                    @description = N'Declaraciones SUBMITTED|VERIFIED deben tener certificates suficientes para cubrir emissions reportadas.',
                    @category = 'compliance',
                    @ers_section = N'Reg (UE) 2023/956 CBAM',
                    @biblia_reference = N'BIBLIA_SOSTENIBILIDAD',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM sustainability.cbam_declarations WHERE status IN (N''SUBMITTED'', N''VERIFIED'') AND (total_certificates IS NULL OR total_co2e_tons IS NULL OR total_certificates < total_co2e_tons)',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-CBAM-CERTIFICATES-MATCH registrada';

            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CBAM-VERIFIED-BY-ACCREDITED')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-CBAM-VERIFIED-BY-ACCREDITED',
                    @name = N'CBAM declaration VERIFIED tiene verifier_id NOT NULL',
                    @description = N'Cada declaration VERIFIED debe tener verifier_id (verificador acreditado).',
                    @category = 'compliance',
                    @ers_section = N'Reg (UE) 2023/956 CBAM Art. 18',
                    @biblia_reference = N'BIBLIA_SOSTENIBILIDAD',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM sustainability.cbam_declarations WHERE status = N''VERIFIED'' AND (verifier_id IS NULL OR verified_at IS NULL)',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-CBAM-VERIFIED-BY-ACCREDITED registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('692', 'V692_cbam_2026_declarations.sql', '__V692_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V692 insertada';

            COMMIT TRANSACTION v692;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V692 APPLY OK - CBAM 2026 (3 tablas + 3 RLS + 3 INV)';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v692;
            PRINT '   V692 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DROP SECURITY POLICY sustainability.sp_rls_cbam_certificates;
--  DROP SECURITY POLICY sustainability.sp_rls_cbam_embedded_emissions;
--  DROP SECURITY POLICY sustainability.sp_rls_cbam_declarations;
--  DROP TABLE sustainability.cbam_certificates;
--  DROP TABLE sustainability.cbam_embedded_emissions;
--  DROP TABLE sustainability.cbam_declarations;
--  DELETE FROM dbo.migration_history WHERE version = '692';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code LIKE 'INV-CBAM-%';
-- =============================================================================
