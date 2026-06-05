# =============================================================================
# 2026-06-05_oleada1_iatf_critical_apply.ps1
# Aplicar Oleada 1 IATF Critical: V735-V739
# Autor  : Sonnet-A / Oleada1-IATF-Critical (2026-06-05)
# Ejecuta: Director (privilegiado) - NUNCA Claude Code directamente
# Req    : sqlcmd en PATH, instancia PaverBD accesible con Windows Auth
# Encoding: UTF-8 con BOM (PS5.1 compatible)
# =============================================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Server      = '(local)'
$Database    = 'PaverBD'
$MigDir      = 'F:\PaverOS\GrupoPaver\core\database\migrations'
$BackupDir   = 'F:\PaverOS\backups'
$LogDir      = 'F:\PaverOS\GrupoPaver\Manteniment'
$LogFile     = Join-Path $LogDir ("2026-06-05_oleada1_apply_{0}.log" -f (Get-Date -Format 'HHmmss'))
$Migrations  = @('V735','V736','V737','V738','V739')

function Write-Log {
    param([string]$Msg, [string]$Level = 'INFO')
    $Line = "[{0}] [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Msg
    Write-Host $Line
    Add-Content -Path $LogFile -Value $Line -Encoding UTF8
}

function Invoke-Sqlcmd-Script {
    param([string]$ScriptPath)
    $result = sqlcmd -S $Server -E -d $Database -i $ScriptPath -b 2>&1
    return $result
}

function Invoke-Sqlcmd-Query {
    param([string]$Query)
    $result = sqlcmd -S $Server -E -d $Database -Q $Query -b 2>&1
    return $result
}

# =============================================================================
# INICIO
# =============================================================================
Write-Log "========================================================"
Write-Log "OLEADA 1 IATF CRITICAL - START"
Write-Log "Server: $Server  DB: $Database"
Write-Log "Log: $LogFile"
Write-Log "========================================================"

# Verificar que sqlcmd esta disponible
if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    Write-Log "ERROR: sqlcmd no encontrado en PATH. Abortar." "ERROR"
    exit 1
}

# =============================================================================
# PASO 1: COPY_ONLY BACKUP PRE-FLIGHT
# =============================================================================
Write-Log ""
Write-Log "--- PASO 1: BACKUP COPY_ONLY PRE-FLIGHT ---"

$BackupTs    = Get-Date -Format 'yyyyMMdd_HHmmss'
$BackupFile  = Join-Path $BackupDir ("PaverBD_before_V735_V739_{0}.bak" -f $BackupTs)

$BackupQuery = "BACKUP DATABASE [PaverBD] TO DISK = N'$BackupFile' WITH COPY_ONLY, COMPRESSION, STATS = 10, DESCRIPTION = N'V735-V739 Oleada1 IATF Critical pre-flight';"

Write-Log "Iniciando backup COPY_ONLY -> $BackupFile"
$bkResult = Invoke-Sqlcmd-Query -Query $BackupQuery
$bkOut = $bkResult | Out-String
Write-Log $bkOut

if ($LASTEXITCODE -ne 0) {
    Write-Log "ERROR: Backup COPY_ONLY fallo (exit $LASTEXITCODE). Abortar." "ERROR"
    exit 2
}
Write-Log "Backup COPY_ONLY: OK"

# =============================================================================
# PASO 2: BASELINE sp_check_all_invariants
# =============================================================================
Write-Log ""
Write-Log "--- PASO 2: BASELINE sp_check_all_invariants ---"

$BaselineQuery = "EXEC dbo.sp_check_all_invariants @verbose=1, @persist=0;"
$BaselineOut   = Invoke-Sqlcmd-Query -Query $BaselineQuery | Out-String
Write-Log "BASELINE RESULT:"
Write-Log $BaselineOut

# Extraer conteo Passed baseline
$BaselinePassed = 0
$BaselineTotal  = 0
if ($BaselineOut -match 'Total:\s+(\d+)') {
    $BaselineTotal = [int]$Matches[1]
}
if ($BaselineOut -match 'Passed:\s+(\d+)') {
    $BaselinePassed = [int]$Matches[1]
}
Write-Log "Baseline - Total: $BaselineTotal  Passed: $BaselinePassed"

# =============================================================================
# PASO 3: APLICAR MIGRACIONES V735-V739 UNA A UNA
# =============================================================================
Write-Log ""
Write-Log "--- PASO 3: APLICAR MIGRACIONES ---"

$AppliedOk  = @()
$AppliedErr = @()

foreach ($Ver in $Migrations) {
    # Buscar el fichero (puede haber sufijo como V735_*.sql)
    $SqlFile = Get-ChildItem -Path $MigDir -Filter "${Ver}_*.sql" | Select-Object -First 1

    if ($null -eq $SqlFile) {
        Write-Log "ERROR: No se encontro fichero para $Ver en $MigDir" "ERROR"
        $AppliedErr += $Ver
        continue
    }

    Write-Log ""
    Write-Log "Aplicando $Ver -> $($SqlFile.Name)"

    try {
        $MigOut = Invoke-Sqlcmd-Script -ScriptPath $SqlFile.FullName | Out-String

        if ($LASTEXITCODE -ne 0) {
            Write-Log ("FALLO {0} (exit {1}):`n{2}" -f $Ver, $LASTEXITCODE, $MigOut) "ERROR"
            $AppliedErr += $Ver
        } else {
            Write-Log ("OK {0}:`n{1}" -f $Ver, $MigOut)
            $AppliedOk += $Ver
        }
    } catch {
        Write-Log ("EXCEPCION {0} : {1}" -f $Ver, $_) "ERROR"
        $AppliedErr += $Ver
    }
}

# =============================================================================
# PASO 4: POST-FLIGHT sp_check_all_invariants
# =============================================================================
Write-Log ""
Write-Log "--- PASO 4: POST-FLIGHT sp_check_all_invariants ---"

$PostQuery  = "EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;"
$PostOut    = Invoke-Sqlcmd-Query -Query $PostQuery | Out-String
Write-Log "POST-FLIGHT RESULT:"
Write-Log $PostOut

$PostPassed = 0
$PostTotal  = 0
if ($PostOut -match 'Total:\s+(\d+)') {
    $PostTotal = [int]$Matches[1]
}
if ($PostOut -match 'Passed:\s+(\d+)') {
    $PostPassed = [int]$Matches[1]
}
Write-Log "Post-flight - Total: $PostTotal  Passed: $PostPassed"

# =============================================================================
# PASO 5: DELTA INV PASS ANTES / DESPUES
# =============================================================================
Write-Log ""
Write-Log "--- PASO 5: DELTA INV ---"

$DeltaPassed = $PostPassed - $BaselinePassed
$DeltaTotal  = $PostTotal  - $BaselineTotal

Write-Log "========================================================"
Write-Log "RESUMEN OLEADA 1 IATF CRITICAL"
Write-Log "========================================================"
Write-Log ("Baseline  : {0}/{1} PASS" -f $BaselinePassed, $BaselineTotal)
Write-Log ("Post-flight: {0}/{1} PASS" -f $PostPassed,    $PostTotal)
Write-Log ("Delta PASS : {0:+#;-#;0}" -f $DeltaPassed)
Write-Log ("Delta TOTAL: {0:+#;-#;0}" -f $DeltaTotal)
Write-Log ""

if ($AppliedOk.Count -gt 0) {
    Write-Log ("Migraciones OK  : {0}" -f ($AppliedOk -join ', '))
}
if ($AppliedErr.Count -gt 0) {
    Write-Log ("Migraciones FAIL: {0}" -f ($AppliedErr -join ', ')) "ERROR"
}

# Verificar estado especifico de los INV-IATF-R*
Write-Log ""
Write-Log "Estado INV-IATF-R* post-aplicacion:"
$IatfQuery = "SELECT code, name, is_active, CASE WHEN verification_query IS NULL THEN 'NULL' WHEN LTRIM(RTRIM(verification_query))='' THEN 'EMPTY' ELSE 'OK' END AS vq_estado FROM dbo.business_invariants WHERE code IN ('INV-IATF-R3-LOT-TRACE','INV-IATF-R9-ENG-SIGNOFF','INV-IATF-R13-PPAP-RETENTION','INV-IATF-R14-RUN-AT-RATE','INV-IATF-R18-8D-SPARE-LINK') ORDER BY code;"
$IatfOut = Invoke-Sqlcmd-Query -Query $IatfQuery | Out-String
Write-Log $IatfOut

# Estado hash chain
Write-Log "Estado hash chain post-V735:"
$HashQuery = "SELECT COUNT(*) AS null_hash_sin_exencion FROM dbo.audit_ledger al WHERE (al.current_hash IS NULL OR al.current_hash = '') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id);"
$HashOut = Invoke-Sqlcmd-Query -Query $HashQuery | Out-String
Write-Log $HashOut

# Estado policies concilio
Write-Log "Policies RLS concilio post-V737:"
$ConcilioQuery = "SELECT sp.name AS policy_name, OBJECT_SCHEMA_NAME(t.object_id) AS schema_name, t.name AS table_name, pred.predicate_type_desc FROM sys.security_policies sp JOIN sys.security_predicates pred ON sp.object_id=pred.object_id JOIN sys.objects t ON pred.target_object_id=t.object_id WHERE OBJECT_SCHEMA_NAME(t.object_id)='concilio' ORDER BY t.name, pred.predicate_type_desc;"
$ConcilioOut = Invoke-Sqlcmd-Query -Query $ConcilioQuery | Out-String
Write-Log $ConcilioOut

# Estado constraints v430
Write-Log "Constraints v430_softlock post-V738:"
$CkQuery = "SELECT OBJECT_SCHEMA_NAME(parent_object_id) AS schema_name, OBJECT_NAME(parent_object_id) AS table_name, name, is_disabled, is_not_trusted FROM sys.check_constraints WHERE name LIKE '%v430_softlock%';"
$CkOut = Invoke-Sqlcmd-Query -Query $CkQuery | Out-String
Write-Log $CkOut

Write-Log "========================================================"
if ($AppliedErr.Count -eq 0) {
    Write-Log "OLEADA 1 COMPLETADA OK - Revisar log: $LogFile"
} else {
    Write-Log "OLEADA 1 COMPLETADA CON ERRORES - Revisar log: $LogFile" "ERROR"
}
Write-Log "========================================================"

# Exit code segun resultado
if ($AppliedErr.Count -gt 0) { exit 3 } else { exit 0 }
