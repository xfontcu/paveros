# Set static IP for PaverBD network access
# Run as Administrator

$adapter = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.Name -match 'Wi-Fi|Ethernet|Red' } | Select-Object -First 1

if (-not $adapter) {
    Write-Host "No se encontro adaptador activo" -ForegroundColor Red
    exit 1
}

Write-Host "Adaptador: $($adapter.Name) ($($adapter.InterfaceDescription))" -ForegroundColor Cyan

# Get current config
$currentIP = Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 | Where-Object { $_.IPAddress -like '192.168.*' }
$gateway = Get-NetRoute -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1

if ($currentIP) {
    Write-Host "IP actual: $($currentIP.IPAddress) / $($currentIP.PrefixLength)" -ForegroundColor Yellow
}
if ($gateway) {
    Write-Host "Gateway: $($gateway.NextHop)" -ForegroundColor Yellow
}

$staticIP = "192.168.0.51"
$prefix = 24
$gw = if ($gateway) { $gateway.NextHop } else { "192.168.0.1" }
$dns = "8.8.8.8", "8.8.4.4"

Write-Host ""
Write-Host "Configurando IP fija: $staticIP / $prefix" -ForegroundColor Green
Write-Host "Gateway: $gw" -ForegroundColor Green
Write-Host "DNS: $($dns -join ', ')" -ForegroundColor Green

try {
    # Remove existing IP config
    Remove-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -Confirm:$false -ErrorAction SilentlyContinue
    Remove-NetRoute -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -Confirm:$false -ErrorAction SilentlyContinue

    # Set static IP
    New-NetIPAddress -InterfaceIndex $adapter.ifIndex -IPAddress $staticIP -PrefixLength $prefix -DefaultGateway $gw | Out-Null
    Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $dns

    Write-Host ""
    Write-Host "IP fija configurada correctamente." -ForegroundColor Green
    Write-Host "Otros ordenadores pueden acceder a: http://${staticIP}:3001" -ForegroundColor Cyan
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
    Write-Host "Asegurate de ejecutar como Administrador" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Pulsa cualquier tecla para cerrar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
