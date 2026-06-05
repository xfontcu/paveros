-- =============================================================================
--  V713 - INV-FE-ZERO-TYPING (Sprint Pilar 2 Zero-Typing INFRA - guardarrail)
--
--  Norma constitucional Pilar 2 Zero-Typing (feedback_zero_typing_constitutional,
--  Director 2026-05-16): empleados NUNCA escriben texto libre, solo desde
--  tablas maestras / dropdown / QR / biometria / IoT.
--
--  Crea infraestructura para guardarrail automatico:
--    1) Schema ai (si no existe; ya existe en V416+)
--    2) Tabla ai.fe_zero_typing_history (audit del scanner)
--    3) INV-FE-ZERO-TYPING (medium) - violations > threshold => fail
--    4) TODO comentado: integrar D6.5 en sp_maint_daily (post-V712 baseline)
--
--  Threshold inicial: 50 (Sonnet YY detecto 210-240 violations; Z01-Z05 estan
--  refactoreando P0/P1; threshold 50 da margen para Q2 cleanup quirurgico).
--
--  Worker INV ejecuta:
--      python backend/scripts/invariants/INV-FE-ZERO-TYPING.py --threshold 50 --persist-db
--  cada noche (cron 03:15 UTC) y INSERTa en ai.fe_zero_typing_history.
--  La verification_query del INV lee la entrada mas reciente.
--
--  Pitfalls T-SQL aplicados (memoria feedback_sql_server_redaccion_scripts):
--    - 1 SECURITY POLICY por tabla (system-wide, ninguna aqui)
--    - EXEC sp_executesql N'...' en UNA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - TRY/CATCH + BEGIN TRAN/COMMIT por iteracion
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro en comentarios
--    - sp_upsert_invariant @code limite 50 chars (V668)
--
--  Author: Sonnet Z06 (Sprint Pilar 2 Zero-Typing INFRA)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V713 INV-FE-ZERO-TYPING guardarrail ---------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '713' AND success = 1)
BEGIN
    PRINT '   [SKIP] V713 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE SCHEMA ai (si no existe; ya existe V416+)';
    PRINT '      2) CREATE TABLE ai.fe_zero_typing_history';
    PRINT '         (check_id PK, checked_at, violation_count, threshold,';
    PRINT '          violations_list NVARCHAR(MAX) JSON, scanned_files)';
    PRINT '      3) IX_fe_zt_checked_at DESC (lectura ultimo run rapida)';
    PRINT '      4) INV-FE-ZERO-TYPING (medium, check_query)';
    PRINT '         verification_query: SELECT TOP 1 CASE WHEN violation_count >';
    PRINT '         threshold THEN 1 ELSE 0 END AS violations FROM';
    PRINT '         ai.fe_zero_typing_history ORDER BY checked_at DESC';
    PRINT '      5) Seed initial row (violation_count=0, marca CI never-run)';
    PRINT '      6) TODO comment para sp_maint_daily D6.5 (post-V712)';
END
ELSE
BEGIN
    -- v2 fix: NO BEGIN TRAN global. sp_upsert_invariant tiene TRY/CATCH propio.
    -- XACT_ABORT con sp_upsert_invariant en TRY anidado dooma trans (error 3930).
    -- Memoria feedback_no_global_tran_iteraciones_xact_abort.
    -- Cada operacion es idempotente individual.
    BEGIN TRY

        -- 1) Schema ai (esperado ya existir desde V416; idempotente)
        IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ai')
        BEGIN
            EXEC sp_executesql N'CREATE SCHEMA ai AUTHORIZATION dbo;';
            PRINT '   [OK] CREATE SCHEMA ai';
        END
        ELSE PRINT '   [SKIP] schema ai ya existe';

        -- 2) ai.fe_zero_typing_history
        IF OBJECT_ID('ai.fe_zero_typing_history', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE ai.fe_zero_typing_history ( check_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_fe_zt_history PRIMARY KEY, checked_at DATETIME2(3) NOT NULL CONSTRAINT DF_fe_zt_checked_at DEFAULT SYSUTCDATETIME(), violation_count INT NOT NULL CONSTRAINT DF_fe_zt_violation_count DEFAULT 0, threshold INT NOT NULL CONSTRAINT DF_fe_zt_threshold DEFAULT 50, violations_list NVARCHAR(MAX) NULL, scanned_files INT NOT NULL CONSTRAINT DF_fe_zt_scanned_files DEFAULT 0, executed_by NVARCHAR(200) NOT NULL CONSTRAINT DF_fe_zt_executed_by DEFAULT SUSER_SNAME(), is_demo_data BIT NOT NULL CONSTRAINT DF_fe_zt_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_fe_zt_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_fe_zt_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_fe_zt_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_fe_zt_modified_by DEFAULT SUSER_SNAME(), CONSTRAINT CK_fe_zt_violation_count CHECK (violation_count >= 0), CONSTRAINT CK_fe_zt_threshold CHECK (threshold >= 0), CONSTRAINT CK_fe_zt_scanned_files CHECK (scanned_files >= 0), CONSTRAINT CK_fe_zt_violations_list_json CHECK (violations_list IS NULL OR ISJSON(violations_list) = 1) );';
            PRINT '   [OK] CREATE TABLE ai.fe_zero_typing_history';

            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_fe_zt_checked_at ON ai.fe_zero_typing_history (checked_at DESC) INCLUDE (violation_count, threshold);';
            PRINT '   [OK] IX_fe_zt_checked_at';

            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Audit historico ejecuciones INV-FE-ZERO-TYPING. Worker noche escribe; verification_query lee TOP 1. V713.', @level0type = N'SCHEMA', @level0name = N'ai', @level1type = N'TABLE', @level1name = N'fe_zero_typing_history';
        END
        ELSE PRINT '   [SKIP] ai.fe_zero_typing_history ya existe';

        -- 3) Seed initial row (violation_count=0 placeholder hasta primer worker run)
        IF NOT EXISTS (SELECT 1 FROM ai.fe_zero_typing_history)
        BEGIN
            INSERT INTO ai.fe_zero_typing_history (violation_count, threshold, violations_list, scanned_files)
            VALUES (0, 50, N'[]', 0);
            PRINT '   [OK] seed initial row';
        END

        -- 4) INV-FE-ZERO-TYPING (medium)
        EXEC dbo.sp_upsert_invariant
            @code = 'INV-FE-ZERO-TYPING',
            @name = N'Frontend Zero-Typing violations bajo umbral',
            @description = N'V713: scanner nocturno (backend/scripts/invariants/INV-FE-ZERO-TYPING.py) cuenta <Input> antd y <input type="text"> en frontend src/ sin data-zerotyping-exempt ni excepcion. Worker INSERTa en ai.fe_zero_typing_history. Norma constitucional Pilar 2 Zero-Typing (Director 2026-05-16 feedback_zero_typing_constitutional). Threshold inicial 50 (Sonnet YY detecto 210-240, Z01-Z05 refactorean P0/P1).',
            @category = 'compliance',
            @ers_section = N'Constitucion PaverOS Pilar 2 Zero-Typing + IATF 16949 8.5.1.1 (control de errores operario)',
            @biblia_reference = N'feedback_zero_typing_constitutional + V713',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT TOP 1 CASE WHEN violation_count > threshold THEN 1 ELSE 0 END AS violations FROM ai.fe_zero_typing_history ORDER BY checked_at DESC',
            @violation_severity = 'medium';
        PRINT '   [OK] INV-FE-ZERO-TYPING registrada (medium, threshold 50)';

        -- 5) TODO post-V712: integrar D6.5 en sp_maint_daily
        --
        -- Cuando V714 implemente subroutines D1-D10, anadir D6.5 que ejecute
        -- el scanner Python via xp_cmdshell o via worker externo (preferido,
        -- xp_cmdshell esta deshabilitado por hardening V456+).
        --
        -- Patron worker externo (recomendado):
        --   - workers/inv_fe_zero_typing_runner.py (cron 03:15 UTC daily)
        --   - subprocess.run([python, "scripts/invariants/INV-FE-ZERO-TYPING.py",
        --                     "--threshold", "50", "--persist-db"])
        --   - exit_code != 0 -> escalar via ai.event_bus tipo "inv_violation"
        --
        -- NO se modifica V712.sp_maint_daily aqui (V712 baseline; V714 owner).
        PRINT '   [INFO] V714 owner: anadir D6.5 INV-FE-ZERO-TYPING al sp_maint_daily';

        -- 6) migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('713', 'V713_inv_fe_zero_typing.sql', '__V713_INV_FE_ZERO_TYPING__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V713 APPLY OK - ai.fe_zero_typing_history + INV-FE-ZERO-TYPING (medium, threshold 50)';
    END TRY
    BEGIN CATCH
        PRINT '   V713 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
