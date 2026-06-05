# =============================================================================
# 2026-06-05_oleada3_iatf_strategic_apply.ps1
# Aplicar Oleada 3 IATF Strategic: V745-V747
# Autor  : Sonnet-C / Oleada3-IATF-Strategic (2026-06-05)
# Ejecuta: Director (privilegiado) - NUNCA Claude Code directamente
# Req    : sqlcmd en PATH, instancia PaverBD accesible con Windows Auth
# Encoding: ASCII puro (sin tildes, sin eNes, sin caracteres especiales)
# =============================================================================
# Norma: feedback_powershell_ascii_puro_o_bom_utf8
# Norma: feedback_claude_code_sin_admin_separation_of_duties
# Norma: feedback_no_parar_sin_orden_explicita_director

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Server      = '(local)'
$Database    = 'PaverBD'
$MigDir      = 'F:\PaverOS\GrupoPaver\core\database\migrations'
$LogDir      = 'F:\PaverOS\GrupoPaver\Manteniment'
$LogFile     = Join-Path $LogDir ("2026-06-05_oleada3_apply_{0}.log" -f (Get-Date -Format 'HHmmss'))
$Migrations  = @('V745', 'V746', 'V747')

function Write-Log {
    param([string]$Msg, [string]$Level = 'INFO')
    $Line = "[{0}] [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Msg
    Write-Host $Line
    Add-Content -Path $LogFile -Value $Line -Encoding ASCII
}

function Invoke-Migration {
    param([string]$Version)
    $Pattern = Join-Path $MigDir "${Version}_*.sql"
    $Files   = Get-ChildItem -Path $Pattern -ErrorAction SilentlyContinue
    if ($Files.Count -eq 0) {
        Write-Log "SCRIPT NO ENCONTRADO: $Pattern" 'ERROR'
        return $false
    }
    $ScriptPath = $Files[0].FullName
    Write-Log "Aplicando $($Files[0].Name)"
    try {
        $Result = sqlcmd -S $Server -E -d $Database -i $ScriptPath -b 2>&1
        $ExitCode = $LASTEXITCODE
        if ($ExitCode -ne 0) {
            Write-Log "sqlcmd FALLO (exit=$ExitCode): $($Result -join ' | ')" 'ERROR'
            return $false
        }
        Write-Log "OK $Version" 'OK'
        return $true
    }
    catch {
        Write-Log "Excepcion aplicando ${Version}: $_" 'ERROR'
        return $false
    }
}

function Test-InvIronMountain {
    Write-Log "Verificando INV-DR-IRON-MOUNTAIN-FRESH post-V745..."
    $Query = @"
SELECT CASE WHEN EXISTS (
    SELECT 1 FROM dome_dr.offsite_custody
    WHERE shipped_at >= DATEADD(DAY, -90, SYSUTCDATETIME())
) THEN 0 ELSE 1 END AS violations;
"@
    $TmpFile = [System.IO.Path]::GetTempFileName() + ".sql"
    $Query | Out-File -FilePath $TmpFile -Encoding ASCII
    try {
        $Result = sqlcmd -S $Server -E -d $Database -i $TmpFile -h -1 2>&1
        $ExitCode = $LASTEXITCODE
        Remove-Item $TmpFile -ErrorAction SilentlyContinue
        $Value = ($Result | Where-Object { $_ -match '^\s*\d' } | Select-Object -First 1).Trim()
        if ($Value -eq '0') {
            Write-Log "INV-DR-IRON-MOUNTAIN-FRESH: VERDE (violations=0)" 'OK'
        }
        else {
            Write-Log "INV-DR-IRON-MOUNTAIN-FRESH: ROJA (violations=$Value). Ejecutar SP con dry_run=0." 'WARN'
            Write-Log "  Comando: DECLARE @id UNIQUEIDENTIFIER; EXEC dome_legal.sp_iron_mountain_prepare_quarterly_package @dry_run=0, @new_id=@id OUTPUT;" 'WARN'
        }
    }
    catch {
        Write-Log "Error verificando INV-DR-IRON-MOUNTAIN-FRESH: $_" 'WARN'
        Remove-Item $TmpFile -ErrorAction SilentlyContinue
    }
}

function Test-AegisJobDryRun {
    Write-Log "Verificando SP AEGIS rebuild dry-run post-V746..."
    $Query = @"
EXEC sp_set_session_context @key=N'user_security_level', @value=7, @read_only=0;
EXEC ops.sp_aegis_rebuild_fragmented_indexes @max_batch=5, @frag_threshold=30, @min_pages=100, @dry_run=1;
"@
    $TmpFile = [System.IO.Path]::GetTempFileName() + ".sql"
    $Query | Out-File -FilePath $TmpFile -Encoding ASCII
    try {
        $Result = sqlcmd -S $Server -E -d $Database -i $TmpFile -b 2>&1
        $ExitCode = $LASTEXITCODE
        Remove-Item $TmpFile -ErrorAction SilentlyContinue
        if ($ExitCode -ne 0) {
            Write-Log "AEGIS dry-run fallo (exit=$ExitCode): $($Result -join ' | ')" 'WARN'
        }
        else {
            Write-Log "AEGIS dry-run OK. Indices candidatos mostrados abajo:" 'OK'
            $Result | ForEach-Object { Write-Log "  $_" 'INFO' }
        }
    }
    catch {
        Write-Log "Error en AEGIS dry-run: $_" 'WARN'
        Remove-Item $TmpFile -ErrorAction SilentlyContinue
    }
}

function Test-Caja40InvStatus {
    Write-Log "Verificando INV-CAJA40-LESSONS-CAPTURE-ACTIVE post-V747..."
    $Query = @"
SELECT CASE WHEN EXISTS (
    SELECT 1 FROM ai.claude_session_log
    WHERE created_at >= DATEADD(HOUR, -4, SYSUTCDATETIME())
) THEN 0 ELSE 1 END AS violations;
"@
    $TmpFile = [System.IO.Path]::GetTempFileName() + ".sql"
    $Query | Out-File -FilePath $TmpFile -Encoding ASCII
    try {
        $Result = sqlcmd -S $Server -E -d $Database -i $TmpFile -h -1 2>&1
        $ExitCode = $LASTEXITCODE
        Remove-Item $TmpFile -ErrorAction SilentlyContinue
        $Value = ($Result | Where-Object { $_ -match '^\s*\d' } | Select-Object -First 1).Trim()
        if ($Value -eq '0') {
            Write-Log "INV-CAJA40-LESSONS-CAPTURE-ACTIVE: VERDE" 'OK'
        }
        else {
            Write-Log "INV-CAJA40-LESSONS-CAPTURE-ACTIVE: ROJA. Ejecutar SP cierre:" 'WARN'
            Write-Log "  EXEC ai.sp_close_session_to_log @dry_run=0;" 'WARN'
        }
    }
    catch {
        Write-Log "Error verificando INV-CAJA40: $_" 'WARN'
        Remove-Item $TmpFile -ErrorAction SilentlyContinue
    }
}

# =============================================================================
# MAIN
# =============================================================================
Write-Log "=== Oleada 3 IATF Strategic Apply: V745-V747 ==="
Write-Log "Server=$Server  DB=$Database  MigDir=$MigDir"

# Verificar MAX version antes de aplicar
$MaxVerQuery = "SELECT MAX(TRY_CAST(version AS INT)) FROM dbo.migration_history;"
$TmpMax = [System.IO.Path]::GetTempFileName() + ".sql"
$MaxVerQuery | Out-File -FilePath $TmpMax -Encoding ASCII
$MaxVerResult = sqlcmd -S $Server -E -d $Database -i $TmpMax -h -1 2>&1
Remove-Item $TmpMax -ErrorAction SilentlyContinue
$MaxVer = ($MaxVerResult | Where-Object { $_ -match '^\s*\d' } | Select-Object -First 1).Trim()
Write-Log "MAX version BD actual: V$MaxVer"

$Results   = @{}
$AllOk     = $true

foreach ($Version in $Migrations) {
    try {
        $Ok = Invoke-Migration -Version $Version
        $Results[$Version] = $Ok
        if (-not $Ok) { $AllOk = $false }
    }
    catch {
        $Results[$Version] = $false
        $AllOk = $false
        Write-Log "ERROR no controlado en ${Version}: $_" 'ERROR'
    }
}

# Post-verificaciones
Write-Log "--- Post-verificaciones ---"
if ($Results['V745'] -eq $true) {
    Test-InvIronMountain
}
if ($Results['V746'] -eq $true) {
    Test-AegisJobDryRun
}
if ($Results['V747'] -eq $true) {
    Test-Caja40InvStatus
}

# Resumen final
Write-Log "--- Resumen aplicacion ---"
foreach ($v in $Migrations) {
    $Estado = if ($Results[$v] -eq $true) { 'OK' } else { 'FALLO' }
    Write-Log "  $v : $Estado"
}

if ($AllOk) {
    Write-Log "Oleada 3 aplicada correctamente. V745-V747 activas en BD." 'OK'
}
else {
    Write-Log "Aplicacion con errores. Revisar log: $LogFile" 'ERROR'
    exit 1
}

Write-Log "Log completo en: $LogFile"
