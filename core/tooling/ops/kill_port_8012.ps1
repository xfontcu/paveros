
# Kill process using port 8012
$process = Get-NetTCPConnection -LocalPort 8012 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
if ($process) {
    $processId = $process.OwningProcess
    Write-Host "Killing process $processId using port 8012..."
    Stop-Process -Id $processId -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Write-Host "Process killed"
} else {
    Write-Host "No process using port 8012"
}

# Check port is free
$testConnection = Get-NetTCPConnection -LocalPort 8012 -State Listen -ErrorAction SilentlyContinue
if ($testConnection) {
    Write-Host "ERROR: Port 8012 still in use"
    exit 1
} else {
    Write-Host "Port 8012 is free"
    exit 0
}
