# ========================================================================
# MOVE_OLLAMA_INSIDE_F_ADMIN.ps1
# ========================================================================
# Mover modelos Ollama (60 GB) DENTRO de F:
#   Origen:  F:\PaverOS\GrupoPaver\ai\ollama\models
#   Destino: F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\ollama\models
#
# Por que: ownership semantico de IAs locales pertenece a Paver/Ingenieria.
# Norma constitucional: "Dentro de la carpeta de ingenieria deben estar
# todas las IAs locales" (Director 2026-06-01).
#
# Operacion: Move-Item dentro del mismo volumen F: => INSTANTANEO (no copia).
#
# REQUIERE: ejecutar como Administrador (NSSM stop + setx machine scope).
#
# Director 2026-06-01.
# ========================================================================

[CmdletBinding()]
param(
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$src = 'F:\PaverOS\GrupoPaver\ai\ollama\models'
$dstParent = 'F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\ollama'
$dst = Join-Path $dstParent 'models'

function Step($n, $msg) { Write-Host ('[' + $n + '] ' + $msg) -ForegroundColor Cyan }
function Ok($msg)       { Write-Host ('    OK ' + $msg) -ForegroundColor Green }
function Warn($msg)     { Write-Host ('    WARN ' + $msg) -ForegroundColor Yellow }
function Die($msg)      { Write-Host ('    FAIL ' + $msg) -ForegroundColor Red; exit 1 }

Write-Host '========================================================================'
Write-Host ' MOVE Ollama models inside F:  ->  IAs-Locales (ownership Ingenieria)'
Write-Host '========================================================================'
if ($DryRun) { Write-Host ' DRY RUN (no se hacen cambios)' -ForegroundColor Yellow }
Write-Host ''

# ------------------------------------------------------------
Step 0 'Pre-check'
# ------------------------------------------------------------

if (-not (Test-Path $src)) { Die ("Origen no existe: " + $src) }
Ok ("Origen OK: " + $src)

$srcSize = (Get-ChildItem $src -Recurse -File | Measure-Object Length -Sum).Sum
$srcSizeGB = [math]::Round($srcSize / 1GB, 2)
Ok ("Tamano origen: " + $srcSizeGB + ' GB')

if (Test-Path $dst) {
    $dstSize = (Get-ChildItem $dst -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    Warn ("Destino ya existe con " + [math]::Round($dstSize/1GB,2) + ' GB - se hara merge')
}

# Verificar mismo volumen (debe ser F:)
$srcVol = (Split-Path $src -Qualifier)
$dstVol = (Split-Path $dst -Qualifier)
if ($srcVol -ne $dstVol) { Die ("Volumenes diferentes: " + $srcVol + ' vs ' + $dstVol + ' - Move-Item NO sera instantaneo') }
Ok ('Mismo volumen ' + $srcVol + ' - Move-Item sera instantaneo')

# ------------------------------------------------------------
Step 1 'Parar backend (NSSM) y Ollama'
# ------------------------------------------------------------

if (-not $DryRun) {
    $svc = Get-Service PaverOS-Backend -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq 'Running') {
        Stop-Service PaverOS-Backend -Force
        Ok 'PaverOS-Backend stopped'
    } else {
        Warn 'PaverOS-Backend not running'
    }

    Get-Process -Name 'ollama*' -ErrorAction SilentlyContinue | ForEach-Object {
        Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
        Ok ('Killed PID ' + $_.Id + ' (' + $_.Name + ')')
    }

    Start-Sleep -Seconds 2
    $listening = Get-NetTCPConnection -LocalPort 11434 -State Listen -ErrorAction SilentlyContinue
    if ($listening) { Die '11434 sigue listening - aborto para no corromper modelos' }
    Ok '11434 libre'
} else {
    Warn 'DryRun: no se paran servicios'
}

# ------------------------------------------------------------
Step 2 'Crear estructura destino + Move-Item'
# ------------------------------------------------------------

if (-not $DryRun) {
    if (-not (Test-Path $dstParent)) { New-Item -ItemType Directory -Path $dstParent -Force | Out-Null }

    if (Test-Path $dst) {
        # Merge: mover contenido item por item para no fallar en colision
        Get-ChildItem $src -Force | ForEach-Object {
            $target = Join-Path $dst $_.Name
            if (Test-Path $target) {
                Warn ('Existe ya en destino, sobreescribo: ' + $_.Name)
                Remove-Item $target -Recurse -Force
            }
            Move-Item $_.FullName $target -Force
        }
        # Quitar carpeta origen vacia
        if (-not (Get-ChildItem $src -Force -ErrorAction SilentlyContinue)) {
            Remove-Item $src -Force
        }
    } else {
        Move-Item $src $dst -Force
    }

    $newSize = (Get-ChildItem $dst -Recurse -File | Measure-Object Length -Sum).Sum
    $newSizeGB = [math]::Round($newSize / 1GB, 2)
    if ([math]::Abs($newSizeGB - $srcSizeGB) -gt 0.1) {
        Die ('Tamano post-move ' + $newSizeGB + ' GB != origen ' + $srcSizeGB + ' GB')
    }
    Ok ('Move OK - destino: ' + $newSizeGB + ' GB en ' + $dst)
}

# ------------------------------------------------------------
Step 3 'Actualizar env OLLAMA_MODELS (user + machine + process)'
# ------------------------------------------------------------

if (-not $DryRun) {
    [Environment]::SetEnvironmentVariable('OLLAMA_MODELS', $dst, 'User')
    [Environment]::SetEnvironmentVariable('OLLAMA_MODELS', $dst, 'Machine')
    $env:OLLAMA_MODELS = $dst
    Ok ('OLLAMA_MODELS = ' + $dst)
}

# ------------------------------------------------------------
Step 4 'Actualizar paths en archivos clave'
# ------------------------------------------------------------

$pathChanges = @{
    'F:\PaverOS\boot.ps1' = @{
        old = 'F:\PaverOS\GrupoPaver\ai\ollama\models'
        new = $dst
    }
    'F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install.bat' = @{
        old = 'F:\PaverOS\GrupoPaver\ai\ollama\models'
        new = $dst
    }
    'F:\PaverOS\GrupoPaver\core\tooling\ops\start.bat' = @{
        old = '%ROOT%\ollama\models'
        new = $dst
    }
}

foreach ($file in $pathChanges.Keys) {
    if (-not (Test-Path $file)) { Warn ('No existe: ' + $file); continue }
    if (-not $DryRun) {
        $content = Get-Content $file -Raw -Encoding UTF8
        $content = $content.Replace($pathChanges[$file].old, $pathChanges[$file].new)
        Set-Content $file $content -Encoding UTF8 -NoNewline
        Ok ('Actualizado: ' + $file)
    } else {
        Warn ('Dry-run skip: ' + $file)
    }
}

# Manifest enjambre caja-16-recambios (9 paths en JSON)
$manifest = 'F:\PaverOS\enjambre\paver\caja-16-recambios\modelos-ia\manifest.json'
if ((Test-Path $manifest) -and (-not $DryRun)) {
    $oldPath = 'F:/PaverOS/GrupoPaver/ai/ollama/models'
    $newPath = $dst.Replace('\', '/')
    $content = Get-Content $manifest -Raw -Encoding UTF8
    $content = $content.Replace($oldPath, $newPath)
    Set-Content $manifest $content -Encoding UTF8 -NoNewline
    Ok ('Manifest enjambre actualizado: ' + $manifest)
}

# ------------------------------------------------------------
Step 5 'Arrancar Ollama'
# ------------------------------------------------------------

if (-not $DryRun) {
    $ollamaExe = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
    if (-not (Test-Path $ollamaExe)) {
        Warn ('No encontrado: ' + $ollamaExe + ' - prueba con ollama del PATH')
        $ollamaExe = 'ollama'
    }
    Start-Process $ollamaExe -ArgumentList 'serve' -WindowStyle Hidden
    Start-Sleep -Seconds 4

    $listening = Get-NetTCPConnection -LocalPort 11434 -State Listen -ErrorAction SilentlyContinue
    if (-not $listening) { Die '11434 no esta listening tras start' }
    Ok '11434 listening'

    try {
        $list = & ollama list 2>&1
        Ok ('ollama list responde - ' + ($list -split "`n").Length + ' lineas')
    } catch {
        Warn ('ollama list fallo: ' + $_.Exception.Message)
    }
}

# ------------------------------------------------------------
Step 6 'Arrancar backend (NSSM)'
# ------------------------------------------------------------

if (-not $DryRun) {
    Start-Service PaverOS-Backend
    Start-Sleep -Seconds 6
    try {
        $h = Invoke-WebRequest 'http://127.0.0.1:8012/health' -UseBasicParsing -TimeoutSec 8
        Ok ('Backend health: ' + $h.Content)
    } catch {
        Die ('Backend health fallo: ' + $_.Exception.Message)
    }
}

# ------------------------------------------------------------
Step 7 'Smoke test IA endpoints'
# ------------------------------------------------------------

if (-not $DryRun) {
    try {
        $aih = Invoke-WebRequest 'http://127.0.0.1:8012/ai/health' -UseBasicParsing -TimeoutSec 8 -ErrorAction SilentlyContinue
        Ok ('/ai/health: ' + $aih.Content)
    } catch {
        Warn ('/ai/health no disponible (puede ser endpoint no creado) - revisar manualmente')
    }
}

Write-Host ''
Write-Host '========================================================================'
Write-Host ' MOVE COMPLETE'
Write-Host ' Modelos Ollama ahora en: ' -NoNewline
Write-Host $dst -ForegroundColor Green
Write-Host ' OLLAMA_MODELS env var actualizada en User + Machine'
Write-Host ' boot.ps1, service_install.bat, start.bat, manifest.json actualizados'
Write-Host ' Backend + Ollama operativos'
Write-Host '========================================================================'
Write-Host ''
Write-Host ' SIGUIENTE: verificacion mitocondrial completa' -ForegroundColor Cyan
Write-Host '   - Cargar los 8 modelos: ollama pull / ollama list' -ForegroundColor Gray
Write-Host '   - Smoke test ai_warmup worker en logs backend' -ForegroundColor Gray
Write-Host '   - Verificar mesh ADR-036 sync entre cajas y nuevo master' -ForegroundColor Gray
Write-Host '   - Editar GrupPaver/...IAs-Locales/README.md (registro post-move)' -ForegroundColor Gray
