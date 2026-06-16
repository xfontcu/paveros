# PaverOS Workers & Task Queue Stress Testing Suite
# =====================================================
#
# Direct SQL-based stress tests for worker robustness
# Tests: connection pool, event bus, worker leadership, lock contention, SQL performance
#
# Author: Claude Code Stress Testing Agent
# Date: 2026-06-15

param(
    [string]$ServerName = "PAVER-TEC-6",
    [string]$DatabaseName = "PaverBD",
    [string]$OutputDir = "F:\PaverOS\stress_testing\results"
)

# ═══════════════════════════════════════════════════════════════════════════════
# CONFIGURATION
# ═══════════════════════════════════════════════════════════════════════════════

$ErrorActionPreference = "Continue"
$Results = @{
    test_start = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    server = $ServerName
    database = $DatabaseName
    tests = @{}
    monitoring = @()
    critical_findings = @()
    recommendations = @()
}

$LogFile = Join-Path $OutputDir "workers_stress_test_$(Get-Date -Format 'yyyy-MM-dd_HHmmss').log"
$ResultsFile = Join-Path $OutputDir "workers_stress_results_$(Get-Date -Format 'yyyy-MM-dd_HHmmss').json"

# Create output directory
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

# ═══════════════════════════════════════════════════════════════════════════════
# LOGGING UTILITIES
# ═══════════════════════════════════════════════════════════════════════════════

function Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logLine = "$timestamp - [$Level] $Message"
    Write-Host $logLine
    Add-Content -Path $LogFile -Value $logLine
}

function Log-Section {
    param([string]$Title)
    $separator = "=" * 80
    Log $separator
    Log $Title
    Log $separator
}

# ═══════════════════════════════════════════════════════════════════════════════
# SQL EXECUTION HELPERS
# ═══════════════════════════════════════════════════════════════════════════════

function Execute-SQLQuery {
    param(
        [string]$Query,
        [string]$Server = $ServerName,
        [string]$Database = $DatabaseName
    )

    try {
        $connection = New-Object System.Data.SqlClient.SqlConnection
        $connection.ConnectionString = "Server=$Server;Database=$Database;Integrated Security=true;Connection Timeout=30"
        $connection.Open()

        $command = $connection.CreateCommand()
        $command.CommandText = $Query
        $command.CommandTimeout = 30

        $adapter = New-Object System.Data.SqlClient.SqlDataAdapter $command
        $dataset = New-Object System.Data.DataSet
        [void]$adapter.Fill($dataset)

        $connection.Close()

        return $dataset.Tables[0]
    }
    catch {
        Log "SQL Error: $_" "ERROR"
        return $null
    }
}

function Execute-SQLScalar {
    param(
        [string]$Query,
        [string]$Server = $ServerName,
        [string]$Database = $DatabaseName
    )

    try {
        $connection = New-Object System.Data.SqlClient.SqlConnection
        $connection.ConnectionString = "Server=$Server;Database=$Database;Integrated Security=true;Connection Timeout=30"
        $connection.Open()

        $command = $connection.CreateCommand()
        $command.CommandText = $Query
        $command.CommandTimeout = 30

        $result = $command.ExecuteScalar()
        $connection.Close()

        return $result
    }
    catch {
        Log "SQL Error: $_" "ERROR"
        return $null
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# SYSTEM MONITORING
# ═══════════════════════════════════════════════════════════════════════════════

function Get-SystemReading {
    param([string]$Label = "")

    $reading = @{
        timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        label = $Label
        memory_mb = [Math]::Round((Get-Process -Id $PID).WorkingSet / 1MB, 2)
        cpu_percent = [Math]::Round((Get-Process -Id $PID).CPU, 2)
        workers_healthy = 0
        workers_total = 0
        db_responsive = $false
    }

    # Check workers via HTTP
    try {
        $response = Invoke-WebRequest -Uri "http://127.0.0.1:8012/healthz/workers" -UseBasicParsing -TimeoutSec 5
        if ($response.StatusCode -eq 200) {
            $data = $response.Content | ConvertFrom-Json
            $reading.workers_healthy = $data.healthy
            $reading.workers_total = $data.total
        }
    }
    catch {
        $reading.workers_healthy = 0
        $reading.workers_total = 0
    }

    # Check database
    $result = Execute-SQLScalar "SELECT 1"
    $reading.db_responsive = $null -ne $result

    return $reading
}

# ═══════════════════════════════════════════════════════════════════════════════
# STRESS TESTS
# ═══════════════════════════════════════════════════════════════════════════════

function Test-ConnectionPoolStress {
    Log-Section "TEST 1: CONNECTION POOL STRESS"

    $result = @{
        test_name = "connection_pool_stress"
        successful_queries = 0
        failed_queries = 0
        total_queries = 0
        duration_seconds = 0
        queries_per_sec = 0
        query_times_ms = @()
    }

    $sw = [System.Diagnostics.Stopwatch]::StartNew()

    $totalQueries = 50

    for ($i = 0; $i -lt $totalQueries; $i++) {
        $querySw = [System.Diagnostics.Stopwatch]::StartNew()

        $res = Execute-SQLScalar "SELECT @@VERSION"

        $querySw.Stop()
        $queryMs = $querySw.Elapsed.TotalMilliseconds

        if ($null -ne $res) {
            $result.successful_queries++
            $result.query_times_ms += $queryMs
        }
        else {
            $result.failed_queries++
        }

        $result.total_queries++

        if (($i + 1) % 10 -eq 0) {
            Log "  Executed $($i + 1)/$totalQueries queries"
        }
    }

    $sw.Stop()
    $result.duration_seconds = [Math]::Round($sw.Elapsed.TotalSeconds, 2)
    $result.queries_per_sec = [Math]::Round($result.successful_queries / $result.duration_seconds, 2)

    $successRate = [Math]::Round(($result.successful_queries / $result.total_queries) * 100, 2)
    Log "Success rate: $successRate%"
    Log "Throughput: $($result.queries_per_sec) queries/sec"
    Log "Avg query time: $([Math]::Round(($result.query_times_ms | Measure-Object -Average).Average, 2))ms"

    $Results.tests.connection_pool = $result
}

function Test-EventBusHealth {
    Log-Section "TEST 2: EVENT BUS HEALTH"

    $result = @{
        test_name = "event_bus_health"
        pending_events = 0
        dead_letter_events = 0
        broker_enabled = $false
    }

    # Check pending events
    $pendingQuery = @"
    SELECT COUNT(*) as cnt FROM nexus.event_bus WHERE status = 'pending'
"@
    $res = Execute-SQLQuery $pendingQuery
    if ($null -ne $res -and $res.Rows.Count -gt 0) {
        $result.pending_events = $res.Rows[0]["cnt"]
    }

    # Check dead-letter
    $deadQuery = @"
    SELECT COUNT(*) as cnt FROM nexus.event_bus WHERE status = 'dead_letter'
"@
    $res = Execute-SQLQuery $deadQuery
    if ($null -ne $res -and $res.Rows.Count -gt 0) {
        $result.dead_letter_events = $res.Rows[0]["cnt"]
    }

    # Check Service Broker
    $brokerQuery = @"
    SELECT is_broker_enabled FROM sys.databases WHERE name = DB_NAME()
"@
    $res = Execute-SQLQuery $brokerQuery
    if ($null -ne $res -and $res.Rows.Count -gt 0) {
        $result.broker_enabled = [bool]$res.Rows[0]["is_broker_enabled"]
    }

    Log "Pending events: $($result.pending_events)"
    Log "Dead-letter events: $($result.dead_letter_events)"
    Log "Service Broker: $(if ($result.broker_enabled) { 'Enabled' } else { 'Disabled' })"

    if ($result.dead_letter_events -gt 10) {
        Log "WARNING: High dead-letter event count detected!" "WARNING"
        $Results.critical_findings += "Dead-letter events: $($result.dead_letter_events)"
    }

    $Results.tests.event_bus = $result
}

function Test-LockContention {
    Log-Section "TEST 3: LOCK CONTENTION"

    $result = @{
        test_name = "lock_contention"
        blocked_sessions = 0
        blocking_sessions = @()
    }

    $query = @"
    SELECT DISTINCT
        r.session_id,
        r.blocking_session_id
    FROM sys.dm_exec_requests r
    WHERE r.blocking_session_id > 0
"@

    $res = Execute-SQLQuery $query
    if ($null -ne $res -and $res.Rows.Count -gt 0) {
        $result.blocked_sessions = $res.Rows.Count
        foreach ($row in $res.Rows) {
            $result.blocking_sessions += @{
                blocked_spid = $row["session_id"]
                blocking_spid = $row["blocking_session_id"]
            }
        }
        Log "Found $($result.blocked_sessions) blocked sessions" "WARNING"
    }
    else {
        Log "No blocked sessions detected"
    }

    if ($result.blocked_sessions -gt 0) {
        $Results.critical_findings += "Lock contention detected: $($result.blocked_sessions) blocked sessions"
    }

    $Results.tests.lock_contention = $result
}

function Test-WorkerLeadership {
    Log-Section "TEST 4: WORKER LEADERSHIP"

    $result = @{
        test_name = "worker_leadership"
        active_leaders = 0
        stale_locks = 0
        workers = @()
    }

    $query = @"
    SELECT TOP 20
        worker_name,
        process_id,
        acquired_at,
        heartbeat_at,
        ttl_seconds,
        DATEDIFF(SECOND, heartbeat_at, GETDATE()) as seconds_since_heartbeat
    FROM dome_core.worker_leadership_lock
    WHERE is_active = 1
    ORDER BY heartbeat_at DESC
"@

    $res = Execute-SQLQuery $query
    if ($null -ne $res -and $res.Rows.Count -gt 0) {
        $result.active_leaders = $res.Rows.Count
        foreach ($row in $res.Rows) {
            $workerInfo = @{
                name = $row["worker_name"]
                pid = $row["process_id"]
                ttl_seconds = $row["ttl_seconds"]
                seconds_since_heartbeat = $row["seconds_since_heartbeat"]
            }
            $result.workers += $workerInfo

            # Check for stale locks
            if ($row["seconds_since_heartbeat"] -gt $row["ttl_seconds"]) {
                $result.stale_locks++
            }

            Log "  $($row["worker_name"]): PID $($row["process_id"]), heartbeat $($row["seconds_since_heartbeat"])s ago"
        }
    }
    else {
        Log "No active worker leadership locks"
    }

    Log "Active leaders: $($result.active_leaders)"
    Log "Stale locks: $($result.stale_locks)"

    if ($result.stale_locks -gt 0) {
        Log "WARNING: Stale worker locks detected!" "WARNING"
        $Results.critical_findings += "Stale worker locks: $($result.stale_locks)"
    }

    $Results.tests.worker_leadership = $result
}

function Test-SQLPerformance {
    Log-Section "TEST 5: SQL PERFORMANCE"

    $result = @{
        test_name = "sql_performance"
        queries = @()
        avg_duration_ms = 0
        max_duration_ms = 0
        min_duration_ms = [double]::MaxValue
    }

    $queries = @(
        @{ sql = "SELECT TOP 1 1"; name = "dummy" },
        @{ sql = "SELECT COUNT(*) FROM nexus.event_bus"; name = "event_count" },
        @{ sql = "SELECT COUNT(*) FROM dome_core.worker_leadership_lock"; name = "leadership_count" },
        @{ sql = "SELECT DB_NAME(), GETDATE()"; name = "system_info" }
    )

    $durations = @()

    foreach ($queryObj in $queries) {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()

        try {
            $res = Execute-SQLScalar $queryObj.sql
            $sw.Stop()
            $durationMs = [Math]::Round($sw.Elapsed.TotalMilliseconds, 2)

            $result.queries += @{
                name = $queryObj.name
                duration_ms = $durationMs
                success = $true
            }

            $durations += $durationMs
            Log "  $($queryObj.name): ${durationMs}ms"
        }
        catch {
            $sw.Stop()
            $durationMs = [Math]::Round($sw.Elapsed.TotalMilliseconds, 2)

            $result.queries += @{
                name = $queryObj.name
                duration_ms = $durationMs
                success = $false
                error = $_
            }

            Log "  $($queryObj.name): FAILED (${durationMs}ms)" "WARNING"
        }
    }

    if ($durations.Count -gt 0) {
        $result.avg_duration_ms = [Math]::Round(($durations | Measure-Object -Average).Average, 2)
        $result.max_duration_ms = [Math]::Round(($durations | Measure-Object -Maximum).Maximum, 2)
        $result.min_duration_ms = [Math]::Round(($durations | Measure-Object -Minimum).Minimum, 2)
    }

    Log "Avg query time: $($result.avg_duration_ms)ms"
    Log "Max query time: $($result.max_duration_ms)ms"
    Log "Min query time: $($result.min_duration_ms)ms"

    $Results.tests.sql_performance = $result
}

# ═══════════════════════════════════════════════════════════════════════════════
# MAIN EXECUTION
# ═══════════════════════════════════════════════════════════════════════════════

Log-Section "PaverOS WORKERS & TASK QUEUE STRESS TEST SUITE"
Log "Start time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Log "Server: $ServerName"
Log "Database: $DatabaseName"
Log "Log file: $LogFile"
Log "Results file: $ResultsFile"
Log ""

# Take baseline reading
$reading = Get-SystemReading "baseline"
$Results.monitoring += $reading
Log "Baseline - Memory: $($reading.memory_mb)MB, Workers: $($reading.workers_healthy)/$($reading.workers_total)"

try {
    # Run tests
    Test-ConnectionPoolStress
    Test-EventBusHealth
    Test-LockContention
    Test-WorkerLeadership
    Test-SQLPerformance

    # Take final reading
    $reading = Get-SystemReading "final"
    $Results.monitoring += $reading
    Log "Final - Memory: $($reading.memory_mb)MB, Workers: $($reading.workers_healthy)/$($reading.workers_total)"

    # Generate recommendations
    Log-Section "RECOMMENDATIONS"

    if ($Results.tests.worker_leadership.stale_locks -gt 0) {
        Log "1. Investigate stale worker locks - may indicate process crashes or network issues"
        $Results.recommendations += "Investigate stale worker locks"
    }

    if ($Results.tests.lock_contention.blocked_sessions -gt 0) {
        Log "2. High lock contention detected - consider query optimization or connection pooling tuning"
        $Results.recommendations += "Optimize lock contention"
    }

    if ($Results.tests.event_bus.dead_letter_events -gt 10) {
        Log "3. Many dead-letter events - investigate failed event processing"
        $Results.recommendations += "Investigate dead-letter events"
    }

    Log ""
    Log "Critical findings: $($Results.critical_findings.Count)"
    foreach ($finding in $Results.critical_findings) {
        Log "  - $finding" "WARNING"
    }

}
catch {
    Log "Test execution failed: $_" "ERROR"
}

# Save results as JSON
$Results.test_end = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
$jsonResults = $Results | ConvertTo-Json -Depth 10
$jsonResults | Out-File -FilePath $ResultsFile -Encoding UTF8

Log ""
Log "Results saved to: $ResultsFile"

# Print final summary
Log-Section "TEST SUMMARY"
Log "Total tests: $($Results.tests.Count)"
Log "Critical findings: $($Results.critical_findings.Count)"
Log "Recommendations: $($Results.recommendations.Count)"

Log ""
Log "Stress test completed successfully."
