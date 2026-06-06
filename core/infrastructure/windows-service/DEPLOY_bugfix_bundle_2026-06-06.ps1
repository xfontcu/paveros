<#
.SYNOPSIS
    Despliegue + verificacion + rollback del LOTE DE FIXES BACKEND 2026-06-06.

    Despliega (reiniciando PaverOS-Backend para recargar el codigo):
      1. STT worker      : ORDER BY heard_at -> recorded_at  (columna real de speech.heard_audio)
      2. Logging UTF-8   : stdout/stderr a UTF-8 (cp1252 rompia con '->' en health_monitor)
      3. hash_chain      : action_items.source_id NULL -> check_code (la columna es NOT NULL)

    Commits:  0d59450 (STT)  +  b0cbf61 (cp1252 + hash_chain)
    Backup BD previo: F:\PaverOS\backups\PaverBD_before_bugfix_bundle_20260606.bak
    (concilio SP V720 y doble-prefijo ui/layouts YA estan desplegados; no requieren reinicio.)

.DESCRIPTION
    EJECUTAR EN POWERSHELL ELEVADO (Run as Administrator) — Restart-Service requiere admin.

    Despliegue normal:   .\DEPLOY_bugfix_bundle_2026-06-06.ps1
    Rollback (revertir): .\DEPLOY_bugfix_bundle_2026-06-06.ps1 -Rollback
    Ventana verif. logs: .\DEPLOY_bugfix_bundle_2026-06-06.ps1 -VerifySeconds 330   (>=300 cubre 1 ciclo STT)

.NOTES
    Verifica: servicio Running + /health 200 + ausencia de UnicodeEncodeError (cp1252) en la ventana.
    El error STT (heard_at) y hash_chain solo reaparecen en su ciclo de worker (~5 min / on-breach);
    usa -VerifySeconds 330 para confirmar STT en la misma corrida, o revisa el log despues.
#>
[CmdletBinding()]
param(
    [switch]$Rollback,
    [int]$VerifySeconds = 100
)

$ErrorActionPreference = 'Stop'

# ---- Config ---------------------------------------------------------------
$Svc      = 'PaverOS-Backend'
$Repo     = 'F:\PaverOS\GrupoPaver'
$VenvPy   = "$Repo\core\backend\.venv\Scripts\python.exe"
$LogOut   = "$Repo\logs\backend-service.out.log"
$HealthUrl= 'http://localhost:8012/health'
$Bak      = 'F:\PaverOS\backups\PaverBD_before_bugfix_bundle_20260606.bak'
$PreFixSha= '0d9eac7'   # commit ANTERIOR al lote (estado original de los 3 .py) para rollback

$Files = @(
    "$Repo\core\backend\app\workers\stt_worker.py",
    "$Repo\core\backend\app\logging_config.py",
    "$Repo\core\backend\app\workers\hash_chain_watchdog.py"
)
$RelFiles = @(
    'core/backend/app/workers/stt_worker.py',
    'core/backend/app/logging_config.py',
    'core/backend/app/workers/hash_chain_watchdog.py'
)

# ---- Helpers --------------------------------------------------------------
function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)
}

function Wait-Health([int]$TimeoutSec = 150) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 5
        try {
            $r = Invoke-WebRequest -Uri $HealthUrl -TimeoutSec 20 -UseBasicParsing
            if ($r.StatusCode -eq 200) { return $r.Content }
        } catch { }
    }
    return $null
}

function Restart-Backend {
    Write-Host "  Reiniciando servicio $Svc ..." -ForegroundColor Cyan
    Restart-Service $Svc -Force -ErrorAction Stop
    Write-Host "  Servicio reiniciado. Esperando a /health ..." -ForegroundColor Cyan
    $body = Wait-Health 150
    if (-not $body) {
        Write-Host "  [FALLO] /health NO responde 200 tras 150s. Estado: $((Get-Service $Svc).Status)" -ForegroundColor Red
        return $false
    }
    Write-Host "  [OK] /health 200" -ForegroundColor Green
    Write-Host "       $($body.Substring(0,[Math]::Min(220,$body.Length)))"
    return $true
}

# ---- 0. Elevacion ---------------------------------------------------------
if (-not (Test-Admin)) {
    Write-Host "ERROR: este script requiere PowerShell ELEVADO (Run as Administrator)." -ForegroundColor Red
    Write-Host "       Restart-Service sobre $Svc da 'Cannot open service' sin admin." -ForegroundColor Red
    exit 1
}

# ---- ROLLBACK -------------------------------------------------------------
if ($Rollback) {
    Write-Host "=== ROLLBACK lote bugfix 2026-06-06 ===" -ForegroundColor Yellow
    Write-Host "  Restaurando los 3 .py al estado previo ($PreFixSha) ..."
    Push-Location $Repo
    try {
        git checkout $PreFixSha -- $RelFiles
        if ($LASTEXITCODE -ne 0) { throw "git checkout fallo" }
        Write-Host "  [OK] ficheros restaurados (working tree). Commitea el rollback si lo mantienes:" -ForegroundColor Green
        Write-Host "       git commit -am 'rollback: lote bugfix backend 2026-06-06'"
    } finally { Pop-Location }
    if (Restart-Backend) {
        Write-Host "=== ROLLBACK COMPLETADO: backend en codigo previo, /health OK ===" -ForegroundColor Green
        exit 0
    } else {
        Write-Host "=== ROLLBACK: el backend NO levanto. Restaura BD desde $Bak y revisa logs. ===" -ForegroundColor Red
        exit 1
    }
}

# ---- DEPLOY ---------------------------------------------------------------
Write-Host "=== DESPLIEGUE lote bugfix backend 2026-06-06 ===" -ForegroundColor Cyan

# 1. Pre-flight: los 3 fixes deben estar en el codigo
Write-Host "1) Pre-flight: verificando que los 3 fixes estan en el codigo ..."
$okStt = Select-String -Path $Files[0] -Pattern 'ORDER BY recorded_at' -Quiet
$okCp  = Select-String -Path $Files[1] -Pattern 'reconfigure\(encoding="utf-8"' -Quiet
$okHc  = Select-String -Path $Files[2] -Pattern 'check_code, director_id' -Quiet
Write-Host "   STT recorded_at=$okStt | cp1252 utf-8=$okCp | hash_chain check_code=$okHc"
if (-not ($okStt -and $okCp -and $okHc)) {
    Write-Host "   ERROR: falta algun fix en el codigo (git pull?). Aborto." -ForegroundColor Red
    exit 1
}

# 2. py_compile (no arrancar con error de sintaxis)
Write-Host "2) py_compile de los 3 ficheros ..."
& $VenvPy -m py_compile @Files
if ($LASTEXITCODE -ne 0) { Write-Host "   ERROR: py_compile fallo. Aborto." -ForegroundColor Red; exit 1 }
Write-Host "   [OK] 0 errores de sintaxis" -ForegroundColor Green

# 3. Backup
if (Test-Path $Bak) {
    Write-Host "3) Backup previo presente: $([math]::Round((Get-Item $Bak).Length/1MB,0)) MB" -ForegroundColor Green
} else {
    Write-Host "3) AVISO: backup previo NO encontrado ($Bak)." -ForegroundColor Yellow
    $r = Read-Host "   Continuar sin backup? (s/N)"
    if ($r -ne 's') { Write-Host "   Abortado por el usuario." ; exit 1 }
}

# 4. Marca: posicion del log antes del reinicio (para leer solo lo nuevo)
$beforeLen = 0
if (Test-Path $LogOut) { $beforeLen = (Get-Item $LogOut).Length }

# 5. Reinicio
Write-Host "4) Reinicio para desplegar ..."
if (-not (Restart-Backend)) {
    Write-Host "   El backend NO levanto. Ejecuta el rollback:" -ForegroundColor Red
    Write-Host "      .\DEPLOY_bugfix_bundle_2026-06-06.ps1 -Rollback" -ForegroundColor Red
    exit 1
}

# 6. Verificacion de logs (ventana)
Write-Host "5) Verificando logs durante $VerifySeconds s (busca errores corregidos reapareciendo) ..."
Start-Sleep -Seconds $VerifySeconds
$newText = ''
if (Test-Path $LogOut) {
    $fs = [System.IO.File]::Open($LogOut,'Open','Read','ReadWrite')
    try {
        if ($beforeLen -le $fs.Length) { $fs.Seek($beforeLen,'Begin') | Out-Null } else { $fs.Seek(0,'Begin') | Out-Null }  # rotado -> desde 0
        $sr = New-Object System.IO.StreamReader($fs)
        $newText = $sr.ReadToEnd()
        $sr.Close()
    } finally { $fs.Close() }
}
$cp1252Bad = ($newText -match 'UnicodeEncodeError' -or $newText -match '--- Logging error ---')
$sttBad    = ($newText -match "columna '?heard_at'? no es" -or $newText -match 'heard_at.*no es v')
$hcBad     = ($newText -match "source_id.*NULL" -or $newText -match 'action_items.*NULL')
$concBad   = ($newText -match 'sp_get_experts_for_dispatch')

Write-Host ""
Write-Host "=== VEREDICTO ===" -ForegroundColor Cyan
Write-Host ("   servicio Running + /health 200 .... OK")
Write-Host ("   cp1252 logging (UTF-8) ........... " + $(if ($cp1252Bad) {'FALLO (UnicodeEncodeError presente)'} else {'OK (sin UnicodeEncodeError en la ventana)'})) -ForegroundColor $(if($cp1252Bad){'Red'}else{'Green'})
Write-Host ("   STT heard_at .................... " + $(if ($sttBad) {'FALLO (error heard_at presente)'} elseif ($newText -match 'stt_worker') {'OK (stt_worker sin error heard_at)'} else {'PENDIENTE (sin ciclo STT en la ventana; usa -VerifySeconds 330)'})) -ForegroundColor $(if($sttBad){'Red'}else{'Green'})
Write-Host ("   hash_chain source_id ............ " + $(if ($hcBad) {'FALLO (insert NULL presente)'} else {'OK (sin error de insert NULL; reverifica on-breach)'})) -ForegroundColor $(if($hcBad){'Red'}else{'Green'})
Write-Host ("   concilio sp_get_experts ......... " + $(if ($concBad) {'AVISO (worker aun referencia el SP missing?)'} else {'OK (sin error de SP missing)'})) -ForegroundColor $(if($concBad){'Yellow'}else{'Green'})
Write-Host ""
if ($cp1252Bad -or $sttBad -or $hcBad) {
    Write-Host "RESULTADO: algun fix NO se aplico correctamente. Considera -Rollback y revisa el log." -ForegroundColor Red
    exit 2
}
Write-Host "RESULTADO: lote desplegado y verificado en la ventana. Backend operativo." -ForegroundColor Green
Write-Host "(Para confirmar STT al 100% en esta corrida: re-ejecuta con -VerifySeconds 330.)"
exit 0
