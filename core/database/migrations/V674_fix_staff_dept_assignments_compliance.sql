-- =============================================================================
--  V674 - Fix box00_adn.staff_department_assignments compliance gaps
--  2026-06-02 - Sonnet equipo PaverOS - cierre 4 INV violations residuales
--
--  Causa raiz:
--    V670_auth_3_capas_sprint1_base.sql (otro proceso paralelo) creo la tabla
--    box00_adn.staff_department_assignments con 4 violaciones BD Perfecta:
--
--      1. INV-RLS-BLOCK-COV: sin BLOCK predicate RLS (filter tampoco).
--      2. INV-NO-LOCAL-DEF (2 violations):
--           DF_sda_valid_from   = CONVERT([date],sysdatetime())  -- local
--           DF_sda_created_at   = sysdatetime()                  -- local
--      3. INV-AUTO-IS-DEMO-DEFAULT:
--           DF_sda_is_demo = ((1)) -- hardcoded, no usa fn_resolve_is_demo_from_session
--
--    NOTA: la tabla esta en schema box00_adn, que tradicionalmente queda
--    fuera del filtro INV-RLS-100 (S.name NOT IN ('sys','INFO_SCHEMA','master','box00_adn'))
--    pero INV-RLS-BLOCK-COV no excluye box00_adn -> aparece violacion.
--
--  Fix de raiz:
--    1. DROP DF_sda_valid_from + DF_sda_created_at -> recrear con SYSUTCDATETIME().
--    2. DROP DF_sda_is_demo -> recrear con dbo.fn_resolve_is_demo_from_session().
--    3. CREATE SECURITY POLICY box00_adn.rls_staff_department_assignments
--         con FILTER + BLOCK predicate fn_rls_company_and_demo.
--
--  Esta tabla fue creada hoy (2026-06-02 19:19) sin filas reales (verificado
--  antes de aplicar), asi que cambiar DEFAULTs es seguro - solo afecta inserts
--  futuros.
--
--  Para aplicar (despues de V672 + V670 auth_3_capas):
--    sqlcmd -S (local) -d PaverBD -E -i V674_fix_staff_dept_assignments_compliance.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V674 Fix box00_adn.staff_department_assignments compliance ----------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'674')
BEGIN
    PRINT '   V674 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- Pre-flight: verificar 0 filas (operacion segura)
DECLARE @rowcount BIGINT = (SELECT COUNT_BIG(*) FROM box00_adn.staff_department_assignments);
PRINT '   Filas actuales en tabla: ' + CAST(@rowcount AS VARCHAR(20));
IF @rowcount > 0
BEGIN
    PRINT '   [INFO] Tabla NO vacia; los cambios de DEFAULT solo afectaran nuevos INSERT, no filas existentes.';
END
GO

-- =============================================================================
-- 1. Fix DF_sda_valid_from: CONVERT(date,sysdatetime()) -> CONVERT(date,SYSUTCDATETIME())
-- =============================================================================
IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_sda_valid_from')
BEGIN
    ALTER TABLE box00_adn.staff_department_assignments DROP CONSTRAINT DF_sda_valid_from;
    ALTER TABLE box00_adn.staff_department_assignments
        ADD CONSTRAINT DF_sda_valid_from DEFAULT (CONVERT([date], SYSUTCDATETIME())) FOR valid_from;
    PRINT '   [OK] DF_sda_valid_from recreado con SYSUTCDATETIME().';
END
ELSE
    PRINT '   [SKIP] DF_sda_valid_from no existe.';
GO

-- =============================================================================
-- 2. Fix DF_sda_created_at: sysdatetime() -> SYSUTCDATETIME()
-- =============================================================================
IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_sda_created_at')
BEGIN
    ALTER TABLE box00_adn.staff_department_assignments DROP CONSTRAINT DF_sda_created_at;
    ALTER TABLE box00_adn.staff_department_assignments
        ADD CONSTRAINT DF_sda_created_at DEFAULT (SYSUTCDATETIME()) FOR created_at;
    PRINT '   [OK] DF_sda_created_at recreado con SYSUTCDATETIME().';
END
ELSE
    PRINT '   [SKIP] DF_sda_created_at no existe.';
GO

-- =============================================================================
-- 3. Fix DF_sda_is_demo: ((1)) -> dbo.fn_resolve_is_demo_from_session()
-- =============================================================================
IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_sda_is_demo')
BEGIN
    ALTER TABLE box00_adn.staff_department_assignments DROP CONSTRAINT DF_sda_is_demo;
    ALTER TABLE box00_adn.staff_department_assignments
        ADD CONSTRAINT DF_sda_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()) FOR is_demo_data;
    PRINT '   [OK] DF_sda_is_demo recreado con fn_resolve_is_demo_from_session().';
END
ELSE
    PRINT '   [SKIP] DF_sda_is_demo no existe.';
GO

-- =============================================================================
-- 4. Crear RLS policy: FILTER + BLOCK predicate
-- =============================================================================
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('box00_adn.staff_department_assignments')
   )
BEGIN
    DECLARE @sql_rls_sda NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY box00_adn.rls_staff_department_assignments
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON box00_adn.staff_department_assignments,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON box00_adn.staff_department_assignments AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON box00_adn.staff_department_assignments AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_sda;
    PRINT '   [OK] RLS policy box00_adn.rls_staff_department_assignments creada.';
END
ELSE
    PRINT '   [SKIP] RLS staff_department_assignments (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 5. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '674')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('674', 'V674_fix_staff_dept_assignments_compliance.sql', '__V674_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V674 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V674 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V674 DONE - 4 violations cerradas (RLS + 2 NO-LOCAL + AUTO-IS-DEMO)';
GO
