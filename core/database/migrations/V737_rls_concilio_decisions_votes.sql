-- =============================================================================
-- V737 - SECURITY POLICY RLS para concilio.decisions y concilio.votes
-- =============================================================================
-- Autor   : Sonnet-A / Oleada1-IATF-Critical (2026-06-05)
-- Req     : Forense 2026-06-05 - concilio.decisions + concilio.votes sin policy
-- Clausula: IATF 16949 §7.5.3 (control inf. documentada) + GDPR Art.25
--           ADR-005 (RLS multi-empresa)
-- Funcion usada:
--   dbo.fn_rls_company_and_demo(@company_id UNIQUEIDENTIFIER, @is_demo_data BIT)
--   Ambas tablas tienen company_id (UNIQUEIDENTIFIER) y is_demo_data (BIT).
-- VERIFICACION PRE:
--   concilio.decisions - 0 policies -> requiere CREATE
--   concilio.votes     - 0 policies -> requiere CREATE
-- PITFALLS aplicados:
--   1. 1 policy por tabla (norma T-SQL RLS)
--   2. NO GO dentro de TRY/CATCH
--   3. EXEC sp_executesql en 1 linea para DDL que requiere ser 1er statement
--   4. NO RETURN fuera de SP
-- NOTA CONCILIO.VOTES:
--   La columna company_id en votes es NULLABLE (IS_NULLABLE=YES).
--   La funcion fn_rls_company_and_demo acepta NULL en company_id via
--   SESSION_CONTEXT check. Sin embargo, un voto con company_id IS NULL
--   seria visible para todos, lo cual puede ser intencional para votos
--   de expertos sin empresa. Se mantiene el comportamiento de la funcion
--   sin modificacion: si company_id IS NULL, la condicion company_id =
--   SESSION_CONTEXT(...) es NULL (no truthy), y solo pasa si
--   SESSION_CONTEXT IS NULL (admin). Esto es correcto para el modelo
--   de votos de expertos IA sin company_id asignado.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

USE PaverBD;
GO

DECLARE @start  DATETIME2(7) = SYSUTCDATETIME();

PRINT N'================================================================';
PRINT N'V737 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'SECURITY POLICY RLS concilio.decisions + concilio.votes';
PRINT N'================================================================';

-- Verificar que fn_rls_company_and_demo existe
IF OBJECT_ID(N'dbo.fn_rls_company_and_demo', N'IF') IS NULL
BEGIN
    RAISERROR(N'ERROR: dbo.fn_rls_company_and_demo no existe. Abortar.', 16, 1);
    GOTO v737_end;
END

PRINT N'fn_rls_company_and_demo: OK';

-- Verificar columnas requeridas en concilio.decisions
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'concilio.decisions') AND name = N'company_id')
   OR NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'concilio.decisions') AND name = N'is_demo_data')
BEGIN
    RAISERROR(N'ERROR: concilio.decisions no tiene company_id o is_demo_data.', 16, 1);
    GOTO v737_end;
END

PRINT N'concilio.decisions columnas: OK';

-- Verificar columnas requeridas en concilio.votes
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'concilio.votes') AND name = N'company_id')
   OR NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'concilio.votes') AND name = N'is_demo_data')
BEGIN
    RAISERROR(N'ERROR: concilio.votes no tiene company_id o is_demo_data.', 16, 1);
    GOTO v737_end;
END

PRINT N'concilio.votes columnas: OK';

BEGIN TRY
    BEGIN TRAN;

    -- -------------------------------------------------------------------------
    -- POLICY 1: concilio.decisions
    -- -------------------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM sys.security_policies sp
        JOIN sys.security_predicates pred ON sp.object_id = pred.object_id
        WHERE pred.target_object_id = OBJECT_ID(N'concilio.decisions')
    )
    BEGIN
        EXEC sp_executesql N'CREATE SECURITY POLICY concilio.sp_rls_concilio_decisions ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.decisions, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.decisions AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.decisions AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.decisions BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.decisions BEFORE DELETE WITH (STATE = ON, SCHEMABINDING = ON)';
        PRINT N'sp_rls_concilio_decisions: CREADA (FILTER + BLOCK x4).';
    END
    ELSE
    BEGIN
        PRINT N'sp_rls_concilio_decisions: ya existe - saltando.';
    END

    -- -------------------------------------------------------------------------
    -- POLICY 2: concilio.votes
    -- -------------------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM sys.security_policies sp
        JOIN sys.security_predicates pred ON sp.object_id = pred.object_id
        WHERE pred.target_object_id = OBJECT_ID(N'concilio.votes')
    )
    BEGIN
        EXEC sp_executesql N'CREATE SECURITY POLICY concilio.sp_rls_concilio_votes ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.votes, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.votes AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.votes AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.votes BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON concilio.votes BEFORE DELETE WITH (STATE = ON, SCHEMABINDING = ON)';
        PRINT N'sp_rls_concilio_votes: CREADA (FILTER + BLOCK x4).';
    END
    ELSE
    BEGIN
        PRINT N'sp_rls_concilio_votes: ya existe - saltando.';
    END

    -- Registrar migracion
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '737')
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES ('737', 'V737_rls_concilio_decisions_votes.sql', 'V737-RLS-CONCILIO-DECISIONS-VOTES-OLEADA1', SUSER_SNAME(), SYSUTCDATETIME(), 1);
        PRINT N'migration_history: V737 registrado.';
    END

    COMMIT TRAN;
    PRINT N'V737 COMMIT OK.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'ERROR V737: ' + ERROR_MESSAGE();
    PRINT N'Numero: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
    PRINT N'Linea:  ' + CAST(ERROR_LINE() AS NVARCHAR(10));
    THROW;
END CATCH

-- POST-FLIGHT: verificar policies creadas
PRINT N'';
PRINT N'POST-FLIGHT - policies concilio:';
SELECT
    sp.name                         AS policy_name,
    OBJECT_SCHEMA_NAME(t.object_id) AS schema_name,
    t.name                          AS table_name,
    pred.predicate_type_desc        AS tipo,
    sp.is_enabled                   AS habilitada
FROM sys.security_policies sp
JOIN sys.security_predicates pred ON sp.object_id = pred.object_id
JOIN sys.objects t ON pred.target_object_id = t.object_id
WHERE OBJECT_SCHEMA_NAME(t.object_id) = N'concilio'
ORDER BY t.name, pred.predicate_type_desc;

v737_end:
PRINT N'================================================================';
PRINT N'V737 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'================================================================';
GO
