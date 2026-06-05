-- SMOKE TEST: ¿las 408 RLS bloquean reads o permiten acceso por defecto?
-- Ejecuta este script: si rows_visible > 0 en las tablas críticas, las RLS están OK
-- (predicate function permisivo). Si todas son 0, hay que rollback V290.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Smoke test RLS — backend lee filas reales? ===';

SELECT 'machines'    AS tabla, COUNT(*) AS rows_visible FROM master.machines
UNION ALL SELECT 'dies',        COUNT(*) FROM engineering.dies
UNION ALL SELECT 'staff',       COUNT(*) FROM box00_adn.staff
UNION ALL SELECT 'invoices',    COUNT(*) FROM commercial.invoices
UNION ALL SELECT 'work_orders', COUNT(*) FROM maintenance.work_orders
UNION ALL SELECT 'materials',   COUNT(*) FROM master.materials
UNION ALL SELECT 'suppliers',   COUNT(*) FROM master.suppliers;
GO

PRINT '';
PRINT '=== Predicate function (sample 1) ===';
SELECT TOP 1
    sp.name AS policy_name,
    OBJECT_SCHEMA_NAME(sp.object_id) AS policy_schema,
    m.definition AS predicate_body
FROM sys.security_policies sp
JOIN sys.security_predicates p ON p.object_id = sp.object_id
JOIN sys.sql_modules m ON m.object_id = p.predicate_function_id
WHERE sp.is_enabled = 1
ORDER BY sp.create_date DESC;
GO

PRINT '';
PRINT '=== Identidad y session context ===';
SELECT
    SYSTEM_USER AS connected_user,
    IS_SRVROLEMEMBER('sysadmin') AS is_sysadmin,
    CAST(SESSION_CONTEXT(N'company_id') AS NVARCHAR(50)) AS company_ctx,
    CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(50)) AS user_ctx;
GO

PRINT '';
PRINT '=== Total RLS policies y health dashboard ===';
SELECT
    (SELECT COUNT(*) FROM sys.security_policies WHERE is_enabled=1) AS rls_enabled,
    (SELECT COUNT(*) FROM sys.security_policies WHERE is_enabled=0) AS rls_disabled;
GO

-- Si dbo.v_db_health_dashboard existe (V302) sacarlo también
IF OBJECT_ID('dbo.v_db_health_dashboard') IS NOT NULL
BEGIN
    PRINT '';
    PRINT '=== v_db_health_dashboard ===';
    SELECT * FROM dbo.v_db_health_dashboard;
END
GO
