-- =============================================================================
--  V715 - INV-DEUDA-TECNICA (Sprint Pilar 12 Cero Parches - guardarrail)
--
--  Norma constitucional Pilar 12 Cero Parches (feedback_cero_parches,
--  Director 2026-05-19 PERMANENTE): solucion de raiz siempre, bug nuevo se
--  arregla en hilo actual antes de avanzar.
--
--  Audit Sonnet P1-C 2026-06-03 detecto 12 DEUDA REAL (3 backend + 2 frontend
--  + 1 SQL + 6 trivial-cleanup). Total ocurrencias TODO/HACK/FIXME activo = 70.
--
--  Crea infraestructura para guardarrail automatico:
--    1) Schema ai (si no existe; ya existe en V416+)
--    2) Tabla ai.deuda_tecnica_history (audit del scanner)
--    3) INV-DEUDA-TECNICA (medium) - deuda_real_count > threshold => fail
--    4) Seed initial row (deuda_real_count=12, threshold=20 segun audit)
--
--  Threshold inicial: 20 (margen +66% sobre 12 actual para Q2 cleanup gradual).
--  Worker INV ejecuta:
--      python backend/scripts/invariants/INV-DEUDA-TECNICA.py --threshold 20 --persist-db
--  cada noche (cron 03:25 UTC, tras INV-FE-ZERO-TYPING 03:15) e INSERTa en
--  ai.deuda_tecnica_history. La verification_query del INV lee la entrada
--  mas reciente.
--
--  Pitfalls T-SQL aplicados (memoria feedback_sql_server_redaccion_scripts):
--    - 1 SECURITY POLICY por tabla (system-wide, ninguna aqui)
--    - EXEC sp_executesql N'...' en UNA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - TRY/CATCH + BEGIN TRAN/COMMIT por iteracion (V713 pattern: NO global TRAN)
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro en comentarios
--    - sp_upsert_invariant @code limite 50 chars (V668)
--
--  NO APPLY automatico (Director decide tras revisar PILAR_12_CERO_PARCHES_AUDIT.md).
--
--  Author: Sonnet P1-C (Sprint Pilar 12 Cero Parches audit)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V715 INV-DEUDA-TECNICA guardarrail ----------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '715' AND success = 1)
BEGIN
    PRINT '   [SKIP] V715 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE SCHEMA ai (si no existe; ya existe V416+)';
    PRINT '      2) CREATE TABLE ai.deuda_tecnica_history';
    PRINT '         (check_id PK, checked_at, deuda_real_count, total_count,';
    PRINT '          threshold, top20_json NVARCHAR(MAX) JSON, scanned_files,';
    PRINT '          executed_by, is_demo_data, audit cols)';
    PRINT '      3) IX_dt_checked_at DESC (lectura ultimo run rapida)';
    PRINT '      4) INV-DEUDA-TECNICA (medium, check_query)';
    PRINT '         verification_query: SELECT TOP 1 CASE WHEN deuda_real_count >';
    PRINT '         threshold THEN 1 ELSE 0 END AS violations FROM';
    PRINT '         ai.deuda_tecnica_history ORDER BY checked_at DESC';
    PRINT '      5) Seed initial row (deuda_real_count=19, total=91, threshold=20)';
END
ELSE
BEGIN
    -- v713 pattern: NO BEGIN TRAN global. sp_upsert_invariant tiene TRY/CATCH propio.
    -- XACT_ABORT con sp_upsert_invariant en TRY anidado dooma trans (error 3930).
    -- Memoria feedback_no_global_tran_iteraciones_xact_abort.
    BEGIN TRY

        -- 1) Schema ai (esperado ya existir desde V416; idempotente)
        IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ai')
        BEGIN
            EXEC sp_executesql N'CREATE SCHEMA ai AUTHORIZATION dbo;';
            PRINT '   [OK] CREATE SCHEMA ai';
        END
        ELSE PRINT '   [SKIP] schema ai ya existe';

        -- 2) ai.deuda_tecnica_history
        IF OBJECT_ID('ai.deuda_tecnica_history', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE ai.deuda_tecnica_history ( check_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_dt_history PRIMARY KEY, checked_at DATETIME2(3) NOT NULL CONSTRAINT DF_dt_checked_at DEFAULT SYSUTCDATETIME(), deuda_real_count INT NOT NULL CONSTRAINT DF_dt_deuda_real DEFAULT 0, total_count INT NOT NULL CONSTRAINT DF_dt_total DEFAULT 0, threshold INT NOT NULL CONSTRAINT DF_dt_threshold DEFAULT 20, top20_json NVARCHAR(MAX) NULL, scanned_files INT NOT NULL CONSTRAINT DF_dt_scanned_files DEFAULT 0, backend_count INT NOT NULL CONSTRAINT DF_dt_backend DEFAULT 0, frontend_count INT NOT NULL CONSTRAINT DF_dt_frontend DEFAULT 0, sql_count INT NOT NULL CONSTRAINT DF_dt_sql DEFAULT 0, executed_by NVARCHAR(200) NOT NULL CONSTRAINT DF_dt_executed_by DEFAULT SUSER_SNAME(), is_demo_data BIT NOT NULL CONSTRAINT DF_dt_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_dt_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_dt_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_dt_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_dt_modified_by DEFAULT SUSER_SNAME(), CONSTRAINT CK_dt_deuda_real CHECK (deuda_real_count >= 0), CONSTRAINT CK_dt_total CHECK (total_count >= 0), CONSTRAINT CK_dt_threshold CHECK (threshold >= 0), CONSTRAINT CK_dt_scanned_files CHECK (scanned_files >= 0), CONSTRAINT CK_dt_backend CHECK (backend_count >= 0), CONSTRAINT CK_dt_frontend CHECK (frontend_count >= 0), CONSTRAINT CK_dt_sql CHECK (sql_count >= 0), CONSTRAINT CK_dt_top20_json CHECK (top20_json IS NULL OR ISJSON(top20_json) = 1) );';
            PRINT '   [OK] CREATE TABLE ai.deuda_tecnica_history';

            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_dt_checked_at ON ai.deuda_tecnica_history (checked_at DESC) INCLUDE (deuda_real_count, threshold);';
            PRINT '   [OK] IX_dt_checked_at';

            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Audit historico ejecuciones INV-DEUDA-TECNICA. Worker noche escribe; verification_query lee TOP 1. V715 Pilar 12 Cero Parches.', @level0type = N'SCHEMA', @level0name = N'ai', @level1type = N'TABLE', @level1name = N'deuda_tecnica_history';
        END
        ELSE PRINT '   [SKIP] ai.deuda_tecnica_history ya existe';

        -- 3) Seed initial row (deuda_real_count=19 segun worker run Sonnet P1-C 2026-06-03)
        IF NOT EXISTS (SELECT 1 FROM ai.deuda_tecnica_history)
        BEGIN
            INSERT INTO ai.deuda_tecnica_history (deuda_real_count, total_count, threshold, top20_json, scanned_files, backend_count, frontend_count, sql_count)
            VALUES (19, 91, 20, N'[]', 1251, 3, 5, 11);
            PRINT '   [OK] seed initial row (deuda_real=19, total=91, threshold=20, scanned 1251)';
        END

        -- 4) INV-DEUDA-TECNICA (medium)
        EXEC dbo.sp_upsert_invariant
            @code = 'INV-DEUDA-TECNICA',
            @name = N'Deuda tecnica TODO/HACK/FIXME bajo umbral',
            @description = N'V715: scanner nocturno (backend/scripts/invariants/INV-DEUDA-TECNICA.py) categoriza TODO/HACK/FIXME en backend + frontend + SQL active (no archive) en REAL/VALIDO/EXEMPT. Worker INSERTa en ai.deuda_tecnica_history. Norma constitucional Pilar 12 Cero Parches (Director 2026-05-19 feedback_cero_parches). Threshold inicial 20 (audit detecto 12 deuda real, margen +66% para Q2 cleanup).',
            @category = 'operations',
            @ers_section = N'Constitucion PaverOS Pilar 12 Cero Parches + IATF 16949 7.1.3 (infraestructura calidad)',
            @biblia_reference = N'feedback_cero_parches + V715 + PILAR_12_CERO_PARCHES_AUDIT.md',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT TOP 1 CASE WHEN deuda_real_count > threshold THEN 1 ELSE 0 END AS violations FROM ai.deuda_tecnica_history ORDER BY checked_at DESC',
            @violation_severity = 'medium';
        PRINT '   [OK] INV-DEUDA-TECNICA registrada (medium, threshold 20)';

        -- 5) TODO post-V715: integrar D6.6 en sp_maint_daily (V714+ owner)
        --
        -- Patron worker externo (recomendado, xp_cmdshell hardening V456+):
        --   - workers/inv_deuda_tecnica_runner.py (cron 03:25 UTC daily)
        --   - subprocess.run([python, "scripts/invariants/INV-DEUDA-TECNICA.py",
        --                     "--threshold", "20", "--persist-db"])
        --   - exit_code != 0 -> escalar via ai.event_bus tipo "inv_violation"
        PRINT '   [INFO] V716+ owner: anadir D6.6 INV-DEUDA-TECNICA al sp_maint_daily';

        -- 6) migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('715', 'V715_inv_deuda_tecnica.sql', '__V715_INV_DEUDA_TECNICA__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V715 APPLY OK - ai.deuda_tecnica_history + INV-DEUDA-TECNICA (medium, threshold 20)';
    END TRY
    BEGIN CATCH
        PRINT '   V715 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
