$conns = Get-NetTCPConnection -LocalPort 8003 -ErrorAction SilentlyContinue
$pids = $conns | Select-Object -ExpandProperty OwningProcess -Unique
foreach ($p in $pids) {
    Write-Output "Killing PID $p"
    taskkill /F /PID $p 2>$null
}
Start-Sleep -Seconds 8
try {
    $check = Get-NetTCPConnection -LocalPort 8003 -State Listen -ErrorAction Stop
    Write-Output "STILL LISTENING"
} catch {
    Write-Output "PORT FREE"
}
