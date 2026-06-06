-- ========================================================================
-- INSPECCIÓN COMPLETA PAVERBD — FASE 9 VALIDACIÓN MOLECULAR
-- 2026-05-06
-- ========================================================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @DBName NVARCHAR(128) = 'sonnet_prod';
DECLARE @ExecutionDateTime DATETIME2 = SYSDATETIME();

-- ========================================================================
-- SECCIÓN 1: INFORMACIÓN GENERAL BD
-- ========================================================================
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 1: INFORMACIÓN GENERAL                                  ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    @DBName AS [Database Name],
    DB_COMPATIBILITY_LEVEL(@DBName) AS [Compatibility Level],
    DATABASEPROPERTYEX(@DBName, 'Status') AS [Database Status],
    DATABASEPROPERTYEX(@DBName, 'Recovery') AS [Recovery Model],
    DATABASEPROPERTYEX(@DBName, 'IsEncrypted') AS [Is Encrypted],
    @ExecutionDateTime AS [Inspection Time UTC];

-- ========================================================================
-- SECCIÓN 2: ESTADÍSTICAS DE TABLAS
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 2: ESTADÍSTICAS DE TABLAS                              ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    SCHEMA_NAME(t.schema_id) AS [Schema],
    t.name AS [Table Name],
    (SELECT COUNT(*) FROM sys.columns WHERE object_id = t.object_id) AS [Column Count],
    (SELECT SUM(rows) FROM sys.partitions WHERE object_id = t.object_id AND index_id IN (0, 1)) AS [Row Count],
    CAST(SUM(p.rows) / 1024.0 / 1024.0 AS DECIMAL(10, 2)) AS [Size MB]
FROM sys.tables t
LEFT JOIN sys.partitions p ON t.object_id = p.object_id
WHERE t.is_ms_shipped = 0
GROUP BY SCHEMA_NAME(t.schema_id), t.name, t.object_id
ORDER BY [Size MB] DESC;

-- ========================================================================
-- SECCIÓN 3: INTEGRIDAD REFERENCIAL (FOREIGN KEYS)
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 3: INTEGRIDAD REFERENCIAL (FOREIGN KEYS)               ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    COUNT(*) AS [Total FK Constraints],
    SUM(CASE WHEN is_disabled = 0 THEN 1 ELSE 0 END) AS [Enabled],
    SUM(CASE WHEN is_disabled = 1 THEN 1 ELSE 0 END) AS [Disabled],
    SUM(CASE WHEN is_not_trusted = 1 THEN 1 ELSE 0 END) AS [Not Trusted]
FROM sys.foreign_keys
WHERE type_desc = 'FOREIGN_KEY_CONSTRAINT';

PRINT '';
PRINT '-- Detalle de FKs:';
SELECT TOP 100
    SCHEMA_NAME(fk.parent_object_id) AS [Parent Schema],
    OBJECT_NAME(fk.parent_object_id) AS [Parent Table],
    OBJECT_NAME(fk.referenced_object_id) AS [Referenced Table],
    fk.name AS [FK Name],
    CASE WHEN fk.is_disabled = 0 THEN 'Enabled' ELSE 'DISABLED' END AS [Status],
    CASE WHEN fk.is_not_trusted = 1 THEN 'NOT TRUSTED' ELSE 'Trusted' END AS [Trust]
FROM sys.foreign_keys fk
ORDER BY CASE WHEN fk.is_disabled = 1 THEN 0 ELSE 1 END;

-- ========================================================================
-- SECCIÓN 4: ÍNDICES Y PERFORMANCE
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 4: ÍNDICES Y FRAGMENTACIÓN                             ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT TOP 50
    SCHEMA_NAME(t.schema_id) AS [Schema],
    t.name AS [Table],
    i.name AS [Index Name],
    i.type_desc AS [Index Type],
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5, 2)) AS [Fragmentation %],
    ips.page_count AS [Pages],
    CASE
        WHEN ips.avg_fragmentation_in_percent < 10 THEN 'Good'
        WHEN ips.avg_fragmentation_in_percent < 30 THEN 'Medium'
        ELSE 'High'
    END AS [Status]
FROM sys.tables t
INNER JOIN sys.indexes i ON t.object_id = i.object_id
INNER JOIN sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
    ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE t.is_ms_shipped = 0 AND ips.page_count > 1000
ORDER BY ips.avg_fragmentation_in_percent DESC;

-- ========================================================================
-- SECCIÓN 5: SECURITY — ROLES Y PERMISOS
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 5: SECURITY — ROLES Y PERMISOS                         ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    COUNT(*) AS [Total Database Roles],
    SUM(CASE WHEN type_desc = 'DATABASE_ROLE' THEN 1 ELSE 0 END) AS [Custom Roles]
FROM sys.database_principals
WHERE type = 'R' AND is_fixed_role = 0;

PRINT '';
PRINT '-- Roles definidos:';
SELECT
    name AS [Role Name],
    type_desc AS [Type],
    create_date AS [Created]
FROM sys.database_principals
WHERE type = 'R' AND is_fixed_role = 0
ORDER BY create_date DESC;

PRINT '';
PRINT '-- Usuarios mapeados a roles:';
SELECT
    CAST(COUNT(*) AS INT) AS [Total Users],
    (SELECT COUNT(DISTINCT principal_id) FROM sys.database_role_members) AS [Users in Roles]
FROM sys.database_principals
WHERE type IN ('S', 'U', 'G');

-- ========================================================================
-- SECCIÓN 6: ROW LEVEL SECURITY (RLS)
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 6: ROW LEVEL SECURITY (RLS)                            ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    SCHEMA_NAME(t.schema_id) AS [Schema],
    t.name AS [Table],
    sp.name AS [Security Policy],
    spd.filter_predicate AS [Filter Predicate]
FROM sys.tables t
LEFT JOIN sys.security_policies sp ON sp.object_id = t.object_id
LEFT JOIN sys.security_policy_details spd ON sp.security_policy_id = spd.security_policy_id
WHERE sp.security_policy_id IS NOT NULL
ORDER BY sp.name;

-- ========================================================================
-- SECCIÓN 7: STORED PROCEDURES Y TRIGGERS
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 7: STORED PROCEDURES Y TRIGGERS                        ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    (SELECT COUNT(*) FROM sys.objects WHERE type = 'P' AND is_ms_shipped = 0) AS [Stored Procedures],
    (SELECT COUNT(*) FROM sys.objects WHERE type = 'TR' AND is_ms_shipped = 0) AS [Triggers],
    (SELECT COUNT(*) FROM sys.objects WHERE type = 'FN' AND is_ms_shipped = 0) AS [Functions];

PRINT '';
PRINT '-- Triggers (primeros 50):';
SELECT TOP 50
    SCHEMA_NAME(t.schema_id) AS [Schema],
    t.name AS [Parent Table],
    tr.name AS [Trigger Name],
    CASE WHEN tr.is_disabled = 0 THEN 'Enabled' ELSE 'DISABLED' END AS [Status],
    CASE WHEN tr.is_instead_of_trigger = 1 THEN 'INSTEAD OF' ELSE 'AFTER' END AS [Type]
FROM sys.triggers tr
INNER JOIN sys.tables t ON tr.parent_id = t.object_id
ORDER BY t.name;

-- ========================================================================
-- SECCIÓN 8: AUDITORÍA Y TRANSACCIONES RECIENTES
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 8: AUDITORÍA DE DATOS                                  ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

-- Buscar tabla de auditoría
SELECT TOP 1
    SCHEMA_NAME(t.schema_id) AS [Schema],
    t.name AS [Table],
    (SELECT COUNT(*) FROM sys.columns WHERE object_id = t.object_id) AS [Columns],
    (SELECT SUM(rows) FROM sys.partitions WHERE object_id = t.object_id AND index_id IN (0,1)) AS [Total Audit Records]
FROM sys.tables t
WHERE t.name LIKE '%audit%' OR t.name LIKE '%log%'
ORDER BY (SELECT SUM(rows) FROM sys.partitions WHERE object_id = t.object_id AND index_id IN (0,1)) DESC;

-- ========================================================================
-- SECCIÓN 9: CONEXIONES Y SESIONES ACTIVAS
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 9: CONEXIONES Y SESIONES ACTIVAS                       ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    COUNT(*) AS [Active Connections],
    COUNT(DISTINCT login_name) AS [Unique Logins],
    COUNT(DISTINCT program_name) AS [Programs],
    MIN(login_time) AS [Earliest Login],
    MAX(login_time) AS [Latest Login]
FROM sys.dm_exec_sessions
WHERE database_id = DB_ID(@DBName) AND status = 'running';

-- ========================================================================
-- SECCIÓN 10: ESTADÍSTICAS DE CRECIMIENTO Y SPACE
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 10: SPACE Y CRECIMIENTO                                ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    CAST(SUM(size) * 8.0 / 1024 AS DECIMAL(10, 2)) AS [Total Size MB],
    CAST(SUM(CASE WHEN type = 0 THEN size ELSE 0 END) * 8.0 / 1024 AS DECIMAL(10, 2)) AS [Data Size MB],
    CAST(SUM(CASE WHEN type = 1 THEN size ELSE 0 END) * 8.0 / 1024 AS DECIMAL(10, 2)) AS [Log Size MB]
FROM sys.database_files;

-- ========================================================================
-- SECCIÓN 11: ESQUEMAS Y OBJETOS
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 11: ESQUEMAS Y OBJETOS                                 ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

SELECT
    s.name AS [Schema],
    COUNT(*) AS [Object Count],
    SUM(CASE WHEN o.type = 'U' THEN 1 ELSE 0 END) AS [Tables],
    SUM(CASE WHEN o.type = 'V' THEN 1 ELSE 0 END) AS [Views],
    SUM(CASE WHEN o.type = 'P' THEN 1 ELSE 0 END) AS [Procedures],
    SUM(CASE WHEN o.type = 'FN' THEN 1 ELSE 0 END) AS [Functions],
    SUM(CASE WHEN o.type = 'TR' THEN 1 ELSE 0 END) AS [Triggers]
FROM sys.schemas s
LEFT JOIN sys.objects o ON s.schema_id = o.schema_id AND o.is_ms_shipped = 0
GROUP BY s.name
ORDER BY s.name;

-- ========================================================================
-- SECCIÓN 12: HEALTH CHECK RESUMEN
-- ========================================================================
PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ SECCIÓN 12: HEALTH CHECK RESUMEN                               ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

DECLARE @HealthScore INT = 100;
DECLARE @Issues NVARCHAR(MAX) = '';

-- Check FKs disabled
IF (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1) > 0
    SET @HealthScore = @HealthScore - 10;
    SET @Issues = @Issues + '⚠ Foreign keys disabled: ' + CAST((SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1) AS NVARCHAR(10)) + CHAR(10);

-- Check index fragmentation
IF (SELECT COUNT(*) FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') WHERE avg_fragmentation_in_percent > 30 AND page_count > 1000) > 0
    SET @HealthScore = @HealthScore - 5;
    SET @Issues = @Issues + '⚠ High index fragmentation detected' + CHAR(10);

-- Check untrustworthy FKs
IF (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1) > 0
    SET @HealthScore = @HealthScore - 10;
    SET @Issues = @Issues + '⚠ Untrustworthy FK constraints: ' + CAST((SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1) AS NVARCHAR(10)) + CHAR(10);

SELECT
    @HealthScore AS [Health Score (0-100)],
    CASE
        WHEN @HealthScore >= 90 THEN '✅ EXCELLENT'
        WHEN @HealthScore >= 80 THEN '🟢 GOOD'
        WHEN @HealthScore >= 70 THEN '🟡 FAIR'
        ELSE '🔴 POOR'
    END AS [Status],
    CASE WHEN @Issues = '' THEN 'No issues detected' ELSE @Issues END AS [Issues];

PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║ FIN DE INSPECCIÓN                                              ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
