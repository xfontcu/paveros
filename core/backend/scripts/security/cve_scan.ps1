#!/usr/bin/env pwsh
# ============================================================
# GAP 9 — CVE Scanning: pip-audit + bandit SCA report
# PaverOS Security Scanning Script
# Ejecutar: .\scripts\security\cve_scan.ps1
# Scheduled: weekly (Task Scheduler / CI)
# Output: F:\PaverOS\GrupoPaver\security\sca-reports\
# ============================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ── Paths ──────────────────────────────────────────────────
$BACKEND_ROOT   = "F:\PaverOS\GrupoPaver\core\backend"
$REPORT_DIR     = "F:\PaverOS\GrupoPaver\security\sca-reports"
$SCRIPTS_BIN    = "C:\Users\xfontcuberta\AppData\Local\Packages\PythonSoftwareFoundation.Python.3.11_qbz5n2kfra8p0\LocalCache\local-packages\Python311\Scripts"
$PIP_AUDIT      = "$SCRIPTS_BIN\pip-audit.exe"
$BANDIT         = "$SCRIPTS_BIN\bandit.exe"
$PYTHON         = "python"

$TIMESTAMP      = Get-Date -Format "yyyy-MM-dd_HHmmss"
$REPORT_SUBDIR  = "$REPORT_DIR\$TIMESTAMP"

# ── Verify tools ───────────────────────────────────────────
function Assert-Tool($path, $name) {
    if (-not (Test-Path $path)) {
        Write-Error "Tool not found: $name at $path. Run: pip install $name"
    }
}
Assert-Tool $PIP_AUDIT "pip-audit"
Assert-Tool $BANDIT    "bandit"

# ── Create output directory ────────────────────────────────
New-Item -ItemType Directory -Path $REPORT_SUBDIR -Force | Out-Null
Write-Host "[GAP9] CVE scan started — $TIMESTAMP" -ForegroundColor Cyan
Write-Host "[GAP9] Report directory: $REPORT_SUBDIR"

# ── 1. pip-audit — dependency vulnerability scan ───────────
Write-Host ""
Write-Host "[1/3] pip-audit — scanning requirements.txt ..." -ForegroundColor Yellow

$pipAuditJson = "$REPORT_SUBDIR\pip-audit.json"
$pipAuditTxt  = "$REPORT_SUBDIR\pip-audit.txt"

# JSON output (machine readable)
$auditExit = 0
try {
    & $PIP_AUDIT `
        -r "$BACKEND_ROOT\requirements.txt" `
        --format json `
        -o $pipAuditJson 2>&1 | Tee-Object -FilePath $pipAuditTxt
} catch {
    # pip-audit exits 1 when vulnerabilities found; that is expected
    $auditExit = $LASTEXITCODE
}
$auditExit = $LASTEXITCODE

# Parse results
$auditData       = Get-Content $pipAuditJson -Raw | ConvertFrom-Json
$vulnPackages    = $auditData.dependencies | Where-Object { $_.vulns.Count -gt 0 }
$totalVulns      = ($vulnPackages | ForEach-Object { $_.vulns.Count } | Measure-Object -Sum).Sum
$criticalCount   = 0

foreach ($pkg in $vulnPackages) {
    foreach ($v in $pkg.vulns) {
        $desc = $v.description.ToLower()
        if ($desc -match "critical|cvss.*9\.|cvss.*10\.") {
            $criticalCount++
        }
    }
}

Write-Host "[1/3] pip-audit done: $($vulnPackages.Count) packages with vulns, $totalVulns total, $criticalCount CRITICAL" -ForegroundColor $(if ($criticalCount -gt 0) { "Red" } else { "Green" })

# ── 2. bandit — static analysis ────────────────────────────
Write-Host ""
Write-Host "[2/3] bandit — static analysis of app/ ..." -ForegroundColor Yellow

$banditJson = "$REPORT_SUBDIR\bandit.json"
$banditTxt  = "$REPORT_SUBDIR\bandit.txt"

# Exclude demo/test files for HIGH severity count; full scan in output
$banditExit = 0
try {
    & $BANDIT `
        -r "$BACKEND_ROOT\app" `
        --format json `
        -o $banditJson `
        --severity-level medium `
        --confidence-level medium `
        2>&1 | Tee-Object -FilePath $banditTxt
} catch {
    $banditExit = $LASTEXITCODE
}
$banditExit = $LASTEXITCODE

$banditData   = Get-Content $banditJson -Raw | ConvertFrom-Json
$banditHigh   = $banditData.metrics._totals.'SEVERITY.HIGH'
$banditMedium = $banditData.metrics._totals.'SEVERITY.MEDIUM'
$banditLow    = $banditData.metrics._totals.'SEVERITY.LOW'
$linesScanned = $banditData.metrics._totals.loc

# Exclude issues from demo/_demo_ files from critical count
$highIssues       = $banditData.results | Where-Object { $_.issue_severity -eq "HIGH" }
$highProdIssues   = $highIssues | Where-Object { $_.filename -notmatch "_demo_" }
$highDemoOnly     = $highIssues.Count - $highProdIssues.Count

Write-Host "[2/3] bandit done — HIGH: $banditHigh (prod: $($highProdIssues.Count), demo-only: $highDemoOnly) | MEDIUM: $banditMedium | LOW: $banditLow | LOC: $linesScanned" -ForegroundColor $(if ($highProdIssues.Count -gt 0) { "Red" } else { "Green" })

# ── 3. Consolidated SCA report ─────────────────────────────
Write-Host ""
Write-Host "[3/3] Generating consolidated SCA report ..." -ForegroundColor Yellow

$reportFile = "$REPORT_SUBDIR\sca-report.json"
$exitStatus = "PASS"
if ($criticalCount -gt 0 -or $highProdIssues.Count -gt 0) {
    $exitStatus = "FAIL"
}

$scanResults = [ordered]@{
    scan_timestamp     = $TIMESTAMP
    status             = $exitStatus
    pip_audit          = [ordered]@{
        packages_with_vulns = $vulnPackages.Count
        total_vulns         = $totalVulns
        critical_count      = $criticalCount
        packages            = @(
            $vulnPackages | ForEach-Object {
                [ordered]@{
                    name    = $_.name
                    version = $_.version
                    vulns   = @($_.vulns | ForEach-Object {
                        [ordered]@{
                            id           = $_.id
                            cves         = @($_.aliases | Where-Object { $_ -like "CVE-*" })
                            fix_versions = $_.fix_versions
                        }
                    })
                }
            }
        )
    }
    bandit             = [ordered]@{
        lines_scanned      = $linesScanned
        high_total         = $banditHigh
        high_production    = $highProdIssues.Count
        high_demo_files    = $highDemoOnly
        medium             = $banditMedium
        low                = $banditLow
        high_prod_issues   = @(
            $highProdIssues | ForEach-Object {
                [ordered]@{
                    test_id    = $_.test_id
                    issue_text = $_.issue_text
                    filename   = $_.filename -replace [regex]::Escape("$BACKEND_ROOT\"), ""
                    line       = $_.line_number
                    confidence = $_.issue_confidence
                }
            }
        )
    }
    ci_integration     = $true
    report_dir         = $REPORT_SUBDIR
}

$scanResults | ConvertTo-Json -Depth 10 | Set-Content -Path $reportFile -Encoding UTF8

Write-Host ""
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host " SCA REPORT SUMMARY" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host " Status:          $exitStatus" -ForegroundColor $(if ($exitStatus -eq "PASS") { "Green" } else { "Red" })
Write-Host " Timestamp:       $TIMESTAMP"
Write-Host " pip-audit vulns: $totalVulns ($criticalCount CRITICAL)"
Write-Host " bandit HIGH:     $banditHigh total ($($highProdIssues.Count) in prod code)"
Write-Host " bandit MEDIUM:   $banditMedium"
Write-Host " LOC scanned:     $linesScanned"
Write-Host " Report:          $reportFile"
Write-Host "======================================="

# ── Gate: fail CI if CRITICAL vulns or HIGH in prod code ──
if ($exitStatus -eq "FAIL") {
    Write-Host ""
    Write-Host "[GAP9] SECURITY GATE FAILED — fix CRITICAL/HIGH before merging." -ForegroundColor Red
    Write-Host "  - Upgrade PyJWT to 2.13.0+"
    Write-Host "  - Upgrade python-multipart to 0.0.31+"
    Write-Host "  - Upgrade python-dotenv to 1.2.2+"
    Write-Host "  - Upgrade starlette to 1.3.1+ (via fastapi upgrade)"
    exit 1
} else {
    Write-Host ""
    Write-Host "[GAP9] Security gate PASSED." -ForegroundColor Green
    exit 0
}
