$conns = Get-NetTCPConnection -LocalPort 8003 -ErrorAction SilentlyContinue
if ($conns) {
    $pids = $conns | Select-Object -ExpandProperty OwningProcess -Unique
    foreach ($p in $pids) {
        Write-Output "Killing PID $p"
        Stop-Process -Id $p -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 5
}
# Verify port is free
try {
    $check = Get-NetTCPConnection -LocalPort 8003 -ErrorAction Stop
    Write-Output "WARNING: Port 8003 still in use"
    $check | Format-Table
} catch {
    Write-Output "Port 8003 is free"
}
