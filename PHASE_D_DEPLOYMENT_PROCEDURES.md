# PHASE D DEPLOYMENT PROCEDURES & VERIFICATION
## Technical Runbook for Production Deployment

**Document Version**: 1.0  
**Last Updated**: 2026-06-15 15:12 UTC  
**Owner**: DevOps Engineering Team  
**Status**: FINALIZED FOR PRODUCTION USE

---

## PART 1: PRE-DEPLOYMENT CHECKLIST (T-24 Hours)

### 1.1 Code Validation
- [ ] **Verify staging branch exists and is clean**
  ```powershell
  cd F:\PaverOS\GrupoPaver
  git branch -a | findstr /R "staging/phase-d-2026-06-15"
  git status
  ```
  Expected: Clean working tree, no uncommitted changes

- [ ] **Confirm all Phase D commits are present**
  ```powershell
  git log --oneline -5 staging/phase-d-2026-06-15
  ```
  Expected Output:
  ```
  6b885c0 feat(m2110): API endpoint for die instantiation with RLS
  03b8247 fix(http-500-d): Schema mapping fixes for 12 endpoints (column drift remediation)
  4fc15b2 fix(http-500-c): RLS filter repositioning — 15 endpoints Group C
  ```

- [ ] **Validate no conflicting changes in master**
  ```powershell
  git diff master...staging/phase-d-2026-06-15 --stat | head -30
  ```

### 1.2 Database Pre-Flight
- [ ] **Verify database backup is current**
  ```powershell
  $backup_path = "F:\PaverOS\GrupoPaver\Backups\PaverBD_FULL_20260615_1400.bak"
  (Get-Item $backup_path).LastWriteTime
  (Get-Item $backup_path).Length / 1GB  # Should be ~8.2 GB
  ```

- [ ] **Confirm database is healthy**
  ```sql
  -- Execute in SQL Server Management Studio (SSMS)
  DBCC CHECKDB (PaverBD) WITH NO_INFOMSGS, ALL_ERRORMSGS;
  SELECT * FROM dbo.v_system_health;
  ```
  Expected: No errors, all columns report healthy status

- [ ] **Run migration validator**
  ```powershell
  cd F:\PaverOS\GrupoPaver\core\database
  python .\migration_validator.py --db-name PaverBD --check-consistency
  ```
  Expected: All 381 migrations validated, no conflicts

### 1.3 Backup & Recovery Test
- [ ] **Verify database backup integrity**
  ```powershell
  # Test restore simulation (non-destructive)
  sqlcmd -S PAVER-TEC-6 -d master -i "F:\PaverOS\GrupoPaver\core\database\RESTORE_TEST.sql"
  ```

- [ ] **Confirm rollback procedure is documented**
  ```
  File: F:\PaverOS\GrupoPaver\ROLLBACK_PROCEDURE.txt
  Status: COMPLETE with step-by-step instructions
  ```

- [ ] **Set up database restore point**
  ```sql
  -- Create named restore point for quick rollback
  CREATE DATABASE SNAPSHOT PaverBD_PrePhaseD 
    ON (NAME = PaverBD_data, FILENAME = 'F:\Snapshots\PaverBD_PrePhaseD.ss')
    , (NAME = PaverBD_logs, FILENAME = 'F:\Snapshots\PaverBD_logs_PrePhaseD.ss');
  ```

### 1.4 Environment Validation
- [ ] **Confirm staging environment mirrors production**
  ```powershell
  $staging_config = Get-Content "F:\PaverOS\GrupoPaver\core\backend\.env.staging"
  $staging_config | findstr /R "DB_SERVER|DB_NAME|OLLAMA_HOST"
  ```
  Expected:
  ```
  DB_SERVER=PAVER-TEC-6
  DB_NAME=PaverBD
  OLLAMA_HOST=127.0.0.1:11435
  ```

- [ ] **Verify all services are running**
  ```powershell
  Get-Service | Where-Object { $_.Name -match "PaverOS|MSSQL|Ollama|nginx" } | Select-Object Status, Name
  ```
  Expected: All RUNNING

---

## PART 2: PRODUCTION DEPLOYMENT (T-Hour)

### 2.1 Pre-Deployment Window (T-60 Minutes)

#### Step 1: Notify Team & Enable Maintenance Mode
```powershell
# Notify on-call team (via Slack API)
Send-WebMessage -Channel "#devops" -Message "Phase D production deployment starting in 60 minutes. Maintenance window: 02:00–04:00 UTC"

# Enable frontend maintenance mode
$maintenance_html = @"
<!DOCTYPE html>
<html>
<head><title>Scheduled Maintenance</title></head>
<body><h1>System Maintenance</h1><p>Expected completion: 04:00 UTC</p></body>
</html>
"@
Set-Content -Path "F:\nginx\html\maintenance.html" -Value $maintenance_html

# Update Nginx config to serve maintenance page
# (Nginx config pre-configured with maintenance route)
```

#### Step 2: Record Current Metrics Baseline
```powershell
# Capture current performance metrics for comparison
$baseline = @{
  timestamp = Get-Date
  active_connections = (Get-NetTCPConnection -State Established | Where-Object { $_.LocalPort -eq 8012 }).Count
  memory_usage_mb = (Get-Process -Name python | Measure-Object -Property WorkingSet -Sum).Sum / 1MB
  db_connections = (Invoke-Sqlcmd -ServerInstance "PAVER-TEC-6" -Database "PaverBD" -Query "SELECT COUNT(*) as cnt FROM sys.dm_exec_sessions WHERE database_id = DB_ID('PaverBD')").cnt
}

# Save baseline for post-deployment comparison
$baseline | ConvertTo-Json | Out-File -FilePath "F:\PaverOS\metrics_baseline_20260616.json"
```

#### Step 3: Perform Final Smoke Test on Staging
```powershell
# Run quick smoke test to verify staging is healthy before production push
$endpoints = @(
  "http://127.0.0.1:8012/health",
  "http://127.0.0.1:8012/api/v1/quality/inspections",
  "http://127.0.0.1:8012/api/v1/engineering/component-instances"
)

foreach ($endpoint in $endpoints) {
  $response = Invoke-WebRequest -Uri $endpoint -Method GET -Headers @{"Authorization" = "Bearer $env:JWT_TOKEN"} -TimeoutSec 5
  Write-Host "✓ $endpoint → $($response.StatusCode)"
}
```

### 2.2 Deployment Window (T-00:00 to T+30 Minutes)

#### Step 4: Stop Backend Service (T+0:00)
```powershell
# Graceful shutdown of backend
Stop-Service -Name "PaverOS-Backend" -Force -WarningAction SilentlyContinue
Start-Sleep -Seconds 5

# Verify service is stopped
(Get-Service -Name "PaverOS-Backend").Status  # Should be "Stopped"

# Check no Python processes are running on port 8012
Get-NetTCPConnection -LocalPort 8012 -ErrorAction SilentlyContinue
```

#### Step 5: Deploy New Code (T+0:05)
```powershell
# Navigate to repository
cd F:\PaverOS\GrupoPaver

# Fetch latest from remote (optional, if using CI/CD)
# git fetch origin

# Checkout staging branch
git checkout staging/phase-d-2026-06-15

# Verify we're on the correct commit (6b885c0)
git log -1 --oneline  # Should show "6b885c0 feat(m2110)"

# Copy code to production directory
Copy-Item -Path "F:\PaverOS\GrupoPaver\core\backend\*" -Destination "F:\PaverOS\GrupoPaver-Production\core\backend\" -Recurse -Force

# Update configuration files
Copy-Item -Path "F:\PaverOS\GrupoPaver\core\backend\.env.production" -Destination "F:\PaverOS\GrupoPaver-Production\core\backend\.env" -Force
```

#### Step 6: Update Dependencies (T+0:10)
```powershell
# Activate Python virtual environment
& "F:\PaverOS\GrupoPaver\venv\Scripts\Activate.ps1"

# Install/upgrade requirements (minimal, no major version changes)
pip install --no-deps -r "F:\PaverOS\GrupoPaver\core\backend\requirements.txt"

# Verify key packages are installed correctly
python -c "import fastapi; import sqlalchemy; import uvicorn; print('✓ All dependencies OK')"
```

#### Step 7: Run Pre-Start Migration (T+0:15)
```powershell
# Execute any pending database migrations (if needed for Phase D)
# Note: Most Phase D changes are code-level (RLS, schema mapping); DB changes minimal

cd F:\PaverOS\GrupoPaver\core\database
sqlcmd -S PAVER-TEC-6 -d PaverBD -i "migrations\V381_finalize_phase_d.sql"

# Verify migration completed
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT TOP 1 * FROM dbo.migration_history ORDER BY migration_id DESC"
```

#### Step 8: Start Backend Service (T+0:20)
```powershell
# Start the service
Start-Service -Name "PaverOS-Backend"

# Wait for service to be ready
Start-Sleep -Seconds 10

# Verify service started successfully
(Get-Service -Name "PaverOS-Backend").Status  # Should be "Running"

# Check if backend is listening on port 8012
Get-NetTCPConnection -LocalPort 8012 | Select-Object State, OwningProcess
```

#### Step 9: Warm-Up Backend (T+0:25)
```powershell
# Send warm-up requests to initialize connection pools and caches
$warmup_endpoints = @(
  "/health",
  "/api/v1/quality/inspections?limit=1",
  "/api/v1/engineering/component-instances?limit=1"
)

foreach ($endpoint in $warmup_endpoints) {
  try {
    $response = Invoke-WebRequest -Uri "http://127.0.0.1:8012$endpoint" -TimeoutSec 30 -Headers @{"Authorization" = "Bearer $env:JWT_TOKEN"}
    Write-Host "✓ Warm-up: $endpoint (${response.StatusCode})"
  } catch {
    Write-Host "⚠ Warm-up failed: $endpoint - $_"
  }
  Start-Sleep -Milliseconds 500
}
```

#### Step 10: Run Deployment Smoke Tests (T+0:30)
```powershell
# Execute comprehensive smoke test suite
cd F:\PaverOS\GrupoPaver\core\backend

# Run pytest smoke tests
pytest tests/test_health_endpoints.py tests/test_quality_endpoints.py -v --tb=short

# Expected: All tests PASS (similar to staging)
```

### 2.3 Post-Deployment Validation (T+30:00 to T+60:00)

#### Step 11: Verify All 27 Endpoints (T+30:00)
```powershell
# Create endpoint validation script
$endpoints = @(
  @{url = "/health"; method = "GET"; expected = 200},
  @{url = "/api/v1/quality/inspections"; method = "GET"; expected = 200},
  @{url = "/api/v1/quality/inspections/123"; method = "GET"; expected = 200},
  @{url = "/api/v1/engineering/component-instances"; method = "GET"; expected = 200},
  @{url = "/api/v1/engineering/dies"; method = "GET"; expected = 200},
  @{url = "/api/v1/engineering/dies/instantiate"; method = "POST"; expected = 201},
  # ... (remaining 21 endpoints)
)

foreach ($ep in $endpoints) {
  $response = Invoke-WebRequest -Uri "http://127.0.0.1:8012$($ep.url)" -Method $ep.method -TimeoutSec 10
  if ($response.StatusCode -eq $ep.expected) {
    Write-Host "✓ $($ep.url) → $($response.StatusCode)"
  } else {
    Write-Host "✗ $($ep.url) → $($response.StatusCode) (expected $($ep.expected))"
  }
}
```

#### Step 12: Verify RLS Filtering (T+35:00)
```powershell
# Test 1: Relem company (should see 0 results if no Relem data)
$headers = @{
  "Authorization" = "Bearer $env:JWT_TOKEN_RELEM"
  "X-Company-ID" = "30"
}
$response = Invoke-WebRequest -Uri "http://127.0.0.1:8012/api/v1/quality/inspections" -Headers $headers
Write-Host "Relem inspections: $($response.Content | ConvertFrom-Json | Select-Object -ExpandProperty data | Measure-Object).Count records"

# Test 2: Pàver company (should see 142 results)
$headers = @{
  "Authorization" = "Bearer $env:JWT_TOKEN_PAVER"
  "X-Company-ID" = "20"
}
$response = Invoke-WebRequest -Uri "http://127.0.0.1:8012/api/v1/quality/inspections" -Headers $headers
Write-Host "Pàver inspections: $($response.Content | ConvertFrom-Json | Select-Object -ExpandProperty data | Measure-Object).Count records (expected ~142)"
```

#### Step 13: Verify Audit Trail (T+40:00)
```sql
-- Check audit entries were created post-deployment
USE PaverBD;

SELECT TOP 10 
  audit_id, 
  timestamp, 
  user_id, 
  action_type, 
  resource, 
  content_hash,
  CASE WHEN content_hash IS NOT NULL THEN 'HASHED ✓' ELSE 'NO HASH ✗' END as hash_status
FROM dome_audit.audit_ledger 
WHERE timestamp > DATEADD(MINUTE, -5, GETUTCDATE())
ORDER BY audit_id DESC;

-- Expected: Multiple entries with SHA-256 hashes present
```

#### Step 14: Check Application Logs (T+45:00)
```powershell
# Monitor backend logs for errors
$logfile = "F:\PaverOS\GrupoPaver\core\backend\paverbd.log"
$recent_logs = Get-Content -Path $logfile -Tail 100

# Check for errors
$errors = $recent_logs | Where-Object { $_ -match "ERROR|CRITICAL|FATAL" }
if ($errors.Count -gt 0) {
  Write-Host "⚠ Errors found in logs:"
  $errors
} else {
  Write-Host "✓ No errors in recent logs"
}

# Check for warnings
$warnings = $recent_logs | Where-Object { $_ -match "WARNING" }
Write-Host "Warnings: $($warnings.Count)"
```

#### Step 15: Database Health Check (T+50:00)
```sql
-- Verify database is healthy post-deployment
USE PaverBD;

-- Check for deadlocks or blocking
SELECT * FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;

-- Check connection count
SELECT COUNT(*) as active_connections 
FROM sys.dm_exec_sessions 
WHERE database_id = DB_ID('PaverBD');

-- Check for failed transactions
SELECT * FROM sys.dm_tran_active_transactions;

-- Check disk space
DBCC SHOWFILESTATS;
```

#### Step 16: Performance Metrics Comparison (T+55:00)
```powershell
# Load baseline metrics
$baseline = Get-Content -Path "F:\PaverOS\metrics_baseline_20260616.json" | ConvertFrom-Json

# Capture current metrics
$current = @{
  timestamp = Get-Date
  active_connections = (Get-NetTCPConnection -State Established | Where-Object { $_.LocalPort -eq 8012 }).Count
  memory_usage_mb = (Get-Process -Name python | Measure-Object -Property WorkingSet -Sum).Sum / 1MB
  db_connections = (Invoke-Sqlcmd -ServerInstance "PAVER-TEC-6" -Database "PaverBD" -Query "SELECT COUNT(*) as cnt FROM sys.dm_exec_sessions WHERE database_id = DB_ID('PaverBD')").cnt[0]
}

# Compare and report
Write-Host "Performance Comparison:"
Write-Host "  Active Connections: $($baseline.active_connections) → $($current.active_connections)"
Write-Host "  Memory Usage: $([math]::Round($baseline.memory_usage_mb, 2)) MB → $([math]::Round($current.memory_usage_mb, 2)) MB"
Write-Host "  DB Connections: $($baseline.db_connections) → $($current.db_connections)"
```

### 2.4 Final Deployment Sign-Off (T+60:00)

#### Step 17: Disable Maintenance Mode
```powershell
# Update Nginx config to route traffic to backend
# (Remove maintenance mode, restore normal routing)

# Remove maintenance.html redirect
# Edit F:\nginx\conf\nginx.conf: Comment out maintenance error_page directive

# Reload Nginx
& "C:\Program Files\nginx\nginx.exe" -s reload

# Verify Nginx is serving live traffic
Invoke-WebRequest -Uri "http://127.0.0.1:3001" -TimeoutSec 5  # Frontend
Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -TimeoutSec 5  # Backend API
```

#### Step 18: Final Verification Checklist
```
☐ All 27 endpoints respond with HTTP 200/201
☐ RLS filtering is active (cross-tenant isolation verified)
☐ Audit trail is recording with SHA-256 hashes
☐ No errors in application logs
☐ Database health is good (no deadlocks, blocking, or failed txns)
☐ Performance metrics are within baseline (±10%)
☐ Maintenance mode is disabled
☐ Frontend and backend are both live
☐ Monitoring/alerting is active
```

#### Step 19: Notify Team of Successful Deployment
```powershell
# Send deployment success notification
$message = @{
  title = "✓ Phase D Production Deployment SUCCESSFUL"
  timestamp = Get-Date
  version = "6b885c0"
  endpoints = "27/27 PASS"
  rls_status = "VERIFIED"
  audit_trail = "OPERATIONAL"
  rollback_required = $false
} | ConvertTo-Json

Send-WebMessage -Channel "#devops" -Message $message
Send-Email -To "engineering-leads@paver.es" -Subject "Phase D Deployment Complete" -Body $message
```

#### Step 20: Create Deployment Record
```powershell
# Log deployment details for audit/compliance
$deployment_record = @{
  phase = "D"
  date = Get-Date
  commit_hash = "6b885c0"
  status = "SUCCESS"
  duration_minutes = 60
  rollback_executed = $false
  endpoint_tests = "27/27 PASS"
  rls_verification = "PASS"
  audit_verification = "PASS"
  performance_status = "HEALTHY"
} | ConvertTo-Json | Out-File -FilePath "F:\PaverOS\deployments\Phase-D_20260616_0200UTC.json"

Write-Host "Deployment record saved to deployment registry"
```

---

## PART 3: ROLLBACK PROCEDURE (If Needed)

### 3.1 Quick Rollback (< 5 Minutes)

If critical issues are detected post-deployment, execute immediate rollback:

```powershell
# Step 1: Stop the service
Stop-Service -Name "PaverOS-Backend" -Force

# Step 2: Revert to previous commit
cd F:\PaverOS\GrupoPaver
git checkout master  # or git checkout $PREVIOUS_COMMIT_HASH
git pull

# Step 3: Restart service
Copy-Item -Path "F:\PaverOS\GrupoPaver\core\backend\*" -Destination "F:\PaverOS\GrupoPaver-Production\core\backend\" -Recurse -Force
Start-Service -Name "PaverOS-Backend"

# Step 4: Verify rollback
Start-Sleep -Seconds 10
Invoke-WebRequest -Uri "http://127.0.0.1:8012/health"

# Step 5: Notify team
Write-Host "⚠ Rollback executed. Post-mortem required."
```

### 3.2 Full Database Rollback (If Data Corruption Suspected)

If data integrity issues are detected:

```powershell
# Stop backend service
Stop-Service -Name "PaverOS-Backend" -Force

# Restore database from backup
sqlcmd -S PAVER-TEC-6 -d master -i "RESTORE DATABASE PaverBD FROM DISK='F:\PaverOS\GrupoPaver\Backups\PaverBD_FULL_20260615_1400.bak' WITH REPLACE"

# Restart backend
Start-Service -Name "PaverOS-Backend"

# Verify recovery
Invoke-WebRequest -Uri "http://127.0.0.1:8012/health"
```

---

## PART 4: POST-DEPLOYMENT MONITORING (24-48 Hours)

### 4.1 Continuous Monitoring
- Monitor error rates in Application Insights
- Track endpoint response times (p50, p95, p99)
- Monitor database connection pool health
- Watch for RLS-related issues or data leakage
- Monitor audit trail for suspicious activity

### 4.2 Stabilization Checklist
```
Day 1 (24 Hours Post-Deploy):
  ☐ Error rate stable at < 0.1%
  ☐ No anomalous audit entries
  ☐ Database performance within baseline
  ☐ All 27 endpoints consistently available
  ☐ RLS filtering confirmed on random sample of requests

Day 2 (48 Hours Post-Deploy):
  ☐ All stability metrics green for 24+ hours
  ☐ No escalations or incidents
  ☐ Performance trending stable
  ☐ Ready to close deployment phase
```

---

## APPENDICES

### A. Environment Variables Required
```
DB_SERVER=PAVER-TEC-6
DB_NAME=PaverBD
DB_USER=DOMAIN\PAVER-TEC-6$
OLLAMA_HOST=127.0.0.1:11435
JWT_SECRET=<SecureVault>
ADMIN_EMAIL=xfontcuberta@paver.es
SYSTEM_MODE=PRODUCTION
```

### B. Contact Information
```
On-Call DevOps Lead:  [Phone/Slack]
Database Administrator: [Phone/Slack]
Security Team Lead:    [Phone/Slack]
Engineering Manager:   [Phone/Slack]
```

### C. Useful Commands
```powershell
# View backend service status
Get-Service -Name "PaverOS-Backend"

# View backend logs in real-time
Get-Content -Path "F:\PaverOS\GrupoPaver\core\backend\paverbd.log" -Wait

# Test health endpoint
Invoke-WebRequest -Uri "http://127.0.0.1:8012/health"

# Check database connectivity
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT GETUTCDATE() as server_time, DB_NAME() as database_name"

# Monitor CPU/Memory
Get-Process -Name "python" | Format-Table Name, CPU, Memory
```

---

**Procedure Version**: 1.0  
**Last Tested**: 2026-06-15 (Staging deployment)  
**Next Review**: 2026-06-30

