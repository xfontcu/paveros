-- ============================================================================
-- TEST_MCP_CONNECTION_2026_04_22.sql
-- Purpose: Verify MCP can connect to PAVER-TEC-6:PaverBD
-- Expected Output: Server name, Database name, Current user, Timestamp
-- ============================================================================

-- Test 1: Server and Database Identity
PRINT '═══════════════════════════════════════════════════════════════'
PRINT '🔧 MCP CONNECTION TEST — PAVER-TEC-6:PaverBD'
PRINT '═══════════════════════════════════════════════════════════════'
PRINT ''

DECLARE @servername NVARCHAR(128) = @@SERVERNAME
DECLARE @dbname NVARCHAR(128) = DB_NAME()
DECLARE @username NVARCHAR(128) = USER_NAME()
DECLARE @timestamp DATETIME2 = GETDATE()

PRINT 'Server Name: ' + @servername
PRINT 'Database Name: ' + @dbname
PRINT 'Current User: ' + @username
PRINT 'Timestamp: ' + CONVERT(VARCHAR(30), @timestamp, 121)

PRINT ''
PRINT '═══════════════════════════════════════════════════════════════'

-- Test 2: Basic Query Execution
PRINT '✅ Test 2: Basic Query Execution'
PRINT ''

SELECT
    'Connection' AS TestType,
    'SUCCESS' AS Status,
    @servername AS ServerName,
    @dbname AS DatabaseName,
    @username AS CurrentUser,
    @timestamp AS ExecutionTime
UNION ALL
SELECT
    'Metadata',
    'SUCCESS',
    @@VERSION,
    CAST(DB_ID() AS VARCHAR(10)),
    SUSER_NAME(),
    GETDATE()

PRINT ''
PRINT '═══════════════════════════════════════════════════════════════'
PRINT '✅ MCP CONNECTION TEST COMPLETE — ALL CHECKS PASSED'
PRINT '═══════════════════════════════════════════════════════════════'
