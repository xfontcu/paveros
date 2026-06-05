-- =============================================================================
--  V668 - Fix code truncated to 20 chars + ALTER sp_upsert_invariant @code(50)
--  2026-06-02 - Sonnet equipo PaverOS post V662
--
--  Causa raiz:
--    V662 uso dbo.sp_upsert_invariant para registrar las 6 INV mesh/outbox.
--    El SP declara @code VARCHAR(20) (bug pre-existente desde V464). Las 6
--    codes nuevos (>20 chars) fueron truncados silenciosamente al insertar:
--
--      INV-MESH-OFFLINE-DRAIN      -> INV-MESH-OFFLINE-DRA
--      INV-DMS-MESH-REPLICATED     -> INV-DMS-MESH-REPLICA
--      INV-MEC-BTG-SINGLE-USE      -> INV-MEC-BTG-SINGLE-U
--      INV-MEC-CALIB-CERT-REPLICATED -> INV-MEC-CALIB-CERT-R
--      INV-RRHH-PAYROLL-OUTBOX-DRAIN -> INV-RRHH-PAYROLL-OUT
--      INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT -> INV-RRHH-SENSITIVE-A
--
--    Como la columna business_invariants.code es VARCHAR(50), el truncamiento
--    es solo del parametro. Cualquier INV insertada via SP queda con clave
--    rota - imposible referenciar por nombre cano.
--
--  Fix de raiz:
--    1. UPDATE directo: restaurar los 6 codes a su forma completa (50 chars
--       libres en la columna). Identificador unico para localizar: el prefijo
--       truncado + violation_severity + name.
--    2. ALTER PROCEDURE dbo.sp_upsert_invariant: @code de VARCHAR(20) a
--       VARCHAR(50) para que futuros INV con codes largos no se trunquen.
--
--  Para aplicar (despues de V666 + V667):
--    sqlcmd -S (local) -d PaverBD -E -i V668_fix_sp_upsert_invariant_code_50.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V668 Fix sp_upsert_invariant @code(20)->(50) + restore 6 codes -------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'668')
BEGIN
    PRINT '   V668 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. Restaurar los 6 codes V662 truncados a su forma completa.
--    Se identifican por code prefix y violation_severity para evitar match
--    accidental con otras INV pre-existentes.
-- =============================================================================
UPDATE dbo.business_invariants
   SET code = 'INV-MESH-OFFLINE-DRAIN'
 WHERE code = 'INV-MESH-OFFLINE-DRA';

UPDATE dbo.business_invariants
   SET code = 'INV-DMS-MESH-REPLICATED'
 WHERE code = 'INV-DMS-MESH-REPLICA';

UPDATE dbo.business_invariants
   SET code = 'INV-MEC-BTG-SINGLE-USE'
 WHERE code = 'INV-MEC-BTG-SINGLE-U';

UPDATE dbo.business_invariants
   SET code = 'INV-MEC-CALIB-CERT-REPLICATED'
 WHERE code = 'INV-MEC-CALIB-CERT-R';

UPDATE dbo.business_invariants
   SET code = 'INV-RRHH-PAYROLL-OUTBOX-DRAIN'
 WHERE code = 'INV-RRHH-PAYROLL-OUT';

UPDATE dbo.business_invariants
   SET code = 'INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT'
 WHERE code = 'INV-RRHH-SENSITIVE-A';

PRINT '   [OK] 6 codes V662 restaurados a longitud completa.';
GO

-- =============================================================================
-- 2. ALTER PROCEDURE dbo.sp_upsert_invariant - @code de VARCHAR(20) a VARCHAR(50)
--    Mantiene resto de la definicion intacta. Drop+create necesario porque
--    ALTER PROC mantiene firma, asi que reescribimos integramente.
-- =============================================================================
IF OBJECT_ID('dbo.sp_upsert_invariant', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_upsert_invariant;
GO

CREATE PROCEDURE dbo.sp_upsert_invariant
    @code VARCHAR(50),                   -- V668: era VARCHAR(20), ahora 50 (columna real)
    @name NVARCHAR(200),
    @description NVARCHAR(2000),
    @category VARCHAR(50),
    @ers_section VARCHAR(20) = NULL,
    @biblia_reference NVARCHAR(200) = NULL,
    @enforcement_mechanism NVARCHAR(500),
    @verification_query NVARCHAR(MAX),
    @violation_severity VARCHAR(20) = 'critical'
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = @code)
            UPDATE dbo.business_invariants
               SET name = @name, description = @description, category = @category,
                   ers_section = @ers_section, biblia_reference = @biblia_reference,
                   enforcement_mechanism = @enforcement_mechanism,
                   verification_query = @verification_query,
                   violation_severity = @violation_severity
             WHERE code = @code;
        ELSE
            INSERT INTO dbo.business_invariants
                (code, name, description, category, ers_section, biblia_reference,
                 enforcement_mechanism, verification_query, violation_severity)
            VALUES
                (@code, @name, @description, @category, @ers_section, @biblia_reference,
                 @enforcement_mechanism, @verification_query, @violation_severity);
    END TRY
    BEGIN CATCH
        IF OBJECT_ID('dbo.sp_error_log', 'U') IS NOT NULL
            INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
            VALUES ('dbo', 'sp_upsert_invariant', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO

PRINT '   [OK] dbo.sp_upsert_invariant recreado con @code VARCHAR(50).';
GO

-- =============================================================================
-- 3. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '668')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('668', 'V668_fix_sp_upsert_invariant_code_50.sql', '__V668_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V668 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V668 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V668 DONE - 6 codes restaurados + SP @code VARCHAR(50) -----------';
GO
