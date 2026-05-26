<#
.SYNOPSIS
    PaverBD Monthly Restore Test v1.0
.DESCRIPTION
    Restaura el ultimo backup FULL a una BD de prueba, valida integridad
    y genera un informe. Disennado para ejecutarse manualmente o via Task Scheduler.

    Pasos:
      1. Localiza el ultimo .bak en F:\PaverBD\production\backups
      2. Restaura como PaverBD_RestoreTest con MOVE a ubicacion temporal
      3. Ejecuta DBCC CHECKDB
      4. Cuenta tablas, vistas, SPs y datos criticos
      5. Compara con produccion
      6. Genera informe en F:\PaverBD\production\logs\restore_test_YYYYMMDD.log
      7. Limpia la BD de prueba
.PARAMETER WhatIf
    Modo simulacion: muestra lo que haria sin ejecutar nada.
.NOTES
    Requiere: sqlcmd, Windows Auth con sysadmin en PAVER-TEC-6.
    v1.0 — 2026-04-06
#>

param(
    [switch]$WhatIf
)

$ErrorActionPreference = "Continue"
$Host.UI.RawUI.WindowTitle = "PaverBD Restore Test v1.0"

# ============================================================
# CONFIGURACION
# ============================================================
$Server          = "PAVER-TEC-6"
$ProdDB          = "PaverBD"
$TestDB          = "PaverBD_RestoreTest"
$BackupDir       = "F:\PaverBD\production\backups"
$LogDir          = "F:\PaverBD\production\logs"
$TempDataDir     = "F:\PaverBD\production\backups\restore_test"
$DateStamp       = Get-Date -Format "yyyyMMdd"
$LogFile         = Join-Path $LogDir "restore_test_$DateStamp.log"
$StartTime       = Get-Date

# Tablas criticas a verificar (schema.table)
$CriticalTables = @(
    "box00_adn.companies",
    "box00_adn.staff",
    "engineering.dies",
    "maintenance.work_orders",
    "production.production_orders",
    "dome_iam.roles"
)

# Contadores
$TotalChecks   = 0
$PassedChecks  = 0
$FailedChecks  = 0
$WarningChecks = 0

# ============================================================
# FUNCIONES AUXILIARES
# ============================================================
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "$ts [$Level] $Message"
    Add-Content -Path $LogFile -Value $line -ErrorAction SilentlyContinue

    switch ($Level) {
        "PASS"    { Write-Host "  [PASS] $Message" -ForegroundColor Green }
        "FAIL"    { Write-Host "  [FAIL] $Message" -ForegroundColor Red }
        "WARN"    { Write-Host "  [WARN] $Message" -ForegroundColor Yellow }
        "INFO"    { Write-Host "  [INFO] $Message" -ForegroundColor Cyan }
        "STEP"    { Write-Host "`n>>> $Message" -ForegroundColor White }
        default   { Write-Host "  $Message" -ForegroundColor Gray }
    }
}

function Add-Result {
    param([string]$Name, [bool]$Passed, [string]$Detail = "")
    $script:TotalChecks++
    if ($Passed) {
        $script:PassedChecks++
        Write-Log "$Name — $Detail" "PASS"
    } else {
        $script:FailedChecks++
        Write-Log "$Name — $Detail" "FAIL"
    }
}

function Add-Warning {
    param([string]$Name, [string]$Detail = "")
    $script:TotalChecks++
    $script:WarningChecks++
    Write-Log "$Name — $Detail" "WARN"
}

function Invoke-Sql {
    param(
        [string]$Query,
        [string]$Database = $ProdDB,
        [int]$Timeout = 300
    )
    $result = sqlcmd -S $Server -d $Database -h -1 -W -Q "SET NOCOUNT ON; $Query" -t $Timeout 2>&1
    return $result
}

function Parse-SqlInt($raw) {
    $str = if ($raw -is [array]) { ($raw | Where-Object { $_ -match '^\s*\d+\s*$' } | Select-Object -First 1) } else { "$raw" }
    if ("$str".Trim() -match '^\d+$') { return [int]$Matches[0] }
    return -1
}

# ============================================================
# HEADER
# ============================================================
Write-Host ""
Write-Host "  ====================================================" -ForegroundColor Cyan
Write-Host "   PaverBD Monthly Restore Test v1.0" -ForegroundColor Cyan
Write-Host "   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host "   Servidor: $Server | BD Produccion: $ProdDB" -ForegroundColor Cyan
if ($WhatIf) {
    Write-Host "   *** MODO SIMULACION (WhatIf) ***" -ForegroundColor Yellow
}
Write-Host "  ====================================================" -ForegroundColor Cyan
Write-Host ""

# Crear directorio de logs si no existe
if (-not (Test-Path $LogDir)) { New-Item -Path $LogDir -ItemType Directory -Force | Out-Null }

# Iniciar log
Set-Content -Path $LogFile -Value "============================================" -Encoding UTF8
Add-Content -Path $LogFile -Value "PaverBD Monthly Restore Test — $DateStamp"
Add-Content -Path $LogFile -Value "Servidor: $Server | BD: $ProdDB"
Add-Content -Path $LogFile -Value "Inicio: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
if ($WhatIf) { Add-Content -Path $LogFile -Value "MODO: WhatIf (simulacion)" }
Add-Content -Path $LogFile -Value "============================================"
Add-Content -Path $LogFile -Value ""

# ============================================================
# PASO 1: Localizar ultimo backup FULL
# ============================================================
Write-Log "PASO 1: Localizando ultimo backup FULL" "STEP"

$latestBak = Get-ChildItem -Path $BackupDir -Filter "*.bak" -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $latestBak) {
    Write-Log "No se encontro ningun archivo .bak en $BackupDir" "FAIL"
    Write-Log "Abortando test de restauracion." "INFO"
    Add-Content -Path $LogFile -Value "`nRESULTADO FINAL: FAIL — Sin backup disponible"
    exit 1
}

$bakSizeMB = [math]::Round($latestBak.Length / 1MB, 1)
$bakAge = [math]::Round(((Get-Date) - $latestBak.LastWriteTime).TotalHours, 1)
Write-Log "Backup: $($latestBak.Name) ($bakSizeMB MB, hace ${bakAge}h)" "INFO"
Add-Result "Backup encontrado" $true "$($latestBak.Name) — $bakSizeMB MB, antigueedad ${bakAge}h"

if ($bakAge -gt 48) {
    Add-Warning "Antigueedad del backup" "El backup tiene ${bakAge}h (>48h). Verificar SQL Agent Jobs."
}

if ($WhatIf) {
    Write-Log "WhatIf: Se restauraria $($latestBak.FullName) como $TestDB" "INFO"
    Write-Log "WhatIf: Se usaria $TempDataDir para archivos MDF/LDF" "INFO"
    Write-Log "WhatIf: Se ejecutarian DBCC CHECKDB, conteos y comparaciones" "INFO"
    Write-Log "WhatIf: Se eliminaria $TestDB al finalizar" "INFO"
    Write-Host "`n  Modo simulacion completado. Sin cambios realizados." -ForegroundColor Yellow
    exit 0
}

# ============================================================
# PASO 2: Preparar y restaurar
# ============================================================
Write-Log "PASO 2: Restaurando backup a $TestDB" "STEP"

# Crear directorio temporal para archivos de la BD de prueba
if (-not (Test-Path $TempDataDir)) {
    New-Item -Path $TempDataDir -ItemType Directory -Force | Out-Null
    Write-Log "Directorio temporal creado: $TempDataDir" "INFO"
}

# Eliminar BD de prueba si ya existe (de un test anterior fallido)
$existsCheck = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM sys.databases WHERE name = '$TestDB'" "master")
if ($existsCheck -gt 0) {
    Write-Log "Eliminando BD de prueba preexistente..." "INFO"
    Invoke-Sql "ALTER DATABASE [$TestDB] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [$TestDB]" "master" | Out-Null
    Start-Sleep -Seconds 2
}

# Obtener nombres logicos del backup con RESTORE FILELISTONLY
Write-Log "Leyendo estructura del backup..." "INFO"
$fileListSql = "RESTORE FILELISTONLY FROM DISK = N'$($latestBak.FullName)'"
$fileListRaw = sqlcmd -S $Server -d master -Q "$fileListSql" -s "|" -W -h 0 2>&1

$dataLogicalName = ""
$logLogicalName  = ""

foreach ($line in $fileListRaw) {
    $trimmed = "$line".Trim()
    if ($trimmed -match '^\s*(\S+)\s*\|') {
        $parts = $trimmed -split '\|'
        $logName = $parts[0].Trim()
        $type = if ($parts.Count -gt 2) { $parts[2].Trim() } else { "" }
        if ($type -eq "D" -and -not $dataLogicalName) {
            $dataLogicalName = $logName
        } elseif ($type -eq "L" -and -not $logLogicalName) {
            $logLogicalName = $logName
        }
    }
}

# Fallback: nombres estandar de SQL Server
if (-not $dataLogicalName) { $dataLogicalName = "PaverBD" }
if (-not $logLogicalName)  { $logLogicalName  = "PaverBD_log" }

Write-Log "Logical names: Data='$dataLogicalName', Log='$logLogicalName'" "INFO"

# Construir RESTORE con MOVE
$restoreSql = @"
RESTORE DATABASE [$TestDB]
FROM DISK = N'$($latestBak.FullName)'
WITH
    MOVE N'$dataLogicalName' TO N'$TempDataDir\${TestDB}.mdf',
    MOVE N'$logLogicalName'  TO N'$TempDataDir\${TestDB}_log.ldf',
    REPLACE,
    STATS = 10;
"@

Write-Log "Ejecutando RESTORE DATABASE (puede tardar varios minutos)..." "INFO"
$restoreStart = Get-Date
$restoreOutput = sqlcmd -S $Server -d master -Q $restoreSql -t 1800 2>&1
$restoreElapsed = [math]::Round(((Get-Date) - $restoreStart).TotalSeconds, 1)

# Verificar que la BD de prueba existe
$testExists = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM sys.databases WHERE name = '$TestDB'" "master")

if ($testExists -gt 0) {
    Add-Result "Restauracion completada" $true "en ${restoreElapsed}s"

    # Cambiar a SIMPLE recovery model
    Invoke-Sql "ALTER DATABASE [$TestDB] SET RECOVERY SIMPLE" "master" | Out-Null
    Write-Log "Recovery model cambiado a SIMPLE" "INFO"
} else {
    Add-Result "Restauracion completada" $false "RESTORE fallo tras ${restoreElapsed}s"
    foreach ($line in $restoreOutput) {
        $trimmed = "$line".Trim()
        if ($trimmed -and $trimmed -notmatch '^\s*$') {
            Write-Log "  sqlcmd: $trimmed" "INFO"
        }
    }
    Write-Log "Abortando — no se puede continuar sin BD de prueba." "FAIL"
    Add-Content -Path $LogFile -Value "`nRESULTADO FINAL: FAIL — Restauracion fallida"
    exit 1
}

# ============================================================
# PASO 3: DBCC CHECKDB
# ============================================================
Write-Log "PASO 3: Ejecutando DBCC CHECKDB" "STEP"

$dbccStart = Get-Date
$dbccOutput = sqlcmd -S $Server -d $TestDB -Q "DBCC CHECKDB('$TestDB') WITH NO_INFOMSGS" -t 600 2>&1
$dbccElapsed = [math]::Round(((Get-Date) - $dbccStart).TotalSeconds, 1)

$dbccErrors = @()
foreach ($line in $dbccOutput) {
    $trimmed = "$line".Trim()
    if ($trimmed -match "error|corrupt|inconsisten" -and $trimmed -notmatch "0 errors") {
        $dbccErrors += $trimmed
    }
}

if ($dbccErrors.Count -eq 0) {
    Add-Result "DBCC CHECKDB" $true "0 errores (${dbccElapsed}s)"
} else {
    Add-Result "DBCC CHECKDB" $false "$($dbccErrors.Count) errores encontrados (${dbccElapsed}s)"
    foreach ($err in $dbccErrors) { Write-Log "  DBCC: $err" "FAIL" }
}

# ============================================================
# PASO 4: Conteos estructurales
# ============================================================
Write-Log "PASO 4: Validando estructura de la BD restaurada" "STEP"

# Contar en BD de prueba
$testTables = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM [$TestDB].sys.tables WHERE type = 'U'" "master")
$testViews  = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM [$TestDB].sys.views" "master")
$testSPs    = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM [$TestDB].sys.procedures" "master")
$testSchemas = Parse-SqlInt (Invoke-Sql "SELECT COUNT(DISTINCT SCHEMA_NAME(schema_id)) FROM [$TestDB].sys.tables WHERE type = 'U'" "master")

# Contar en produccion
$prodTables = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM sys.tables WHERE type = 'U'" $ProdDB)
$prodViews  = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM sys.views" $ProdDB)
$prodSPs    = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM sys.procedures" $ProdDB)

Write-Log "BD Restaurada: $testTables tablas, $testViews vistas, $testSPs SPs, $testSchemas schemas" "INFO"
Write-Log "BD Produccion: $prodTables tablas, $prodViews vistas, $prodSPs SPs" "INFO"

# Validar tablas
if ($testTables -ge 500 -and $testTables -eq $prodTables) {
    Add-Result "Conteo tablas" $true "$testTables tablas (coincide con produccion)"
} elseif ($testTables -ge 500) {
    $diff = $prodTables - $testTables
    if ([math]::Abs($diff) -le 5) {
        Add-Warning "Conteo tablas" "$testTables vs $prodTables en produccion (diferencia: $diff)"
    } else {
        Add-Result "Conteo tablas" $false "$testTables vs $prodTables en produccion (diferencia: $diff)"
    }
} else {
    Add-Result "Conteo tablas" $false "Solo $testTables tablas (esperadas ~576)"
}

# Validar vistas
if ($testViews -eq $prodViews) {
    Add-Result "Conteo vistas" $true "$testViews vistas (coincide)"
} else {
    $diff = $prodViews - $testViews
    if ([math]::Abs($diff) -le 3) {
        Add-Warning "Conteo vistas" "$testViews vs $prodViews (diferencia: $diff)"
    } else {
        Add-Result "Conteo vistas" $false "$testViews vs $prodViews (diferencia: $diff)"
    }
}

# Validar SPs
if ($testSPs -eq $prodSPs) {
    Add-Result "Conteo SPs" $true "$testSPs SPs (coincide)"
} else {
    $diff = $prodSPs - $testSPs
    if ([math]::Abs($diff) -le 2) {
        Add-Warning "Conteo SPs" "$testSPs vs $prodSPs (diferencia: $diff)"
    } else {
        Add-Result "Conteo SPs" $false "$testSPs vs $prodSPs (diferencia: $diff)"
    }
}

# ============================================================
# PASO 5: Verificacion de datos criticos
# ============================================================
Write-Log "PASO 5: Verificando datos en tablas criticas" "STEP"

foreach ($table in $CriticalTables) {
    try {
        $testCount = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM [$TestDB].$table" "master")
        $prodCount = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM $table" $ProdDB)

        if ($testCount -lt 0 -or $prodCount -lt 0) {
            Add-Warning "$table" "No se pudo leer (test=$testCount, prod=$prodCount)"
            continue
        }

        if ($testCount -eq $prodCount) {
            Add-Result "$table" $true "$testCount filas (coincide)"
        } elseif ($prodCount -gt 0 -and $testCount -gt 0) {
            $pct = [math]::Round(($testCount / $prodCount) * 100, 1)
            if ($pct -ge 95) {
                Add-Warning "$table" "$testCount vs $prodCount ($pct% — posible insert reciente)"
            } else {
                Add-Result "$table" $false "$testCount vs $prodCount ($pct%)"
            }
        } else {
            Add-Result "$table" ($testCount -ge 0) "test=$testCount, prod=$prodCount"
        }
    } catch {
        Add-Warning "$table" "Error al consultar: $($_.Exception.Message)"
    }
}

# ============================================================
# PASO 6: Verificacion de particiones
# ============================================================
Write-Log "PASO 6: Verificando partition functions" "STEP"

$testPartitions = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM [$TestDB].sys.partition_functions" "master")
$prodPartitions = Parse-SqlInt (Invoke-Sql "SELECT COUNT(*) FROM sys.partition_functions" $ProdDB)

if ($testPartitions -eq $prodPartitions) {
    Add-Result "Partition Functions" $true "$testPartitions funciones (coincide)"
} else {
    Add-Warning "Partition Functions" "$testPartitions vs $prodPartitions en produccion"
}

# ============================================================
# PASO 7: Generar resumen
# ============================================================
Write-Log "PASO 7: Generando resumen final" "STEP"

$elapsed = [math]::Round(((Get-Date) - $StartTime).TotalSeconds, 1)
$overallResult = if ($FailedChecks -eq 0) { "PASS" } else { "FAIL" }
$dataPct = if ($prodTables -gt 0) { [math]::Round(($testTables / $prodTables) * 100, 1) } else { 0 }

Add-Content -Path $LogFile -Value ""
Add-Content -Path $LogFile -Value "============================================"
Add-Content -Path $LogFile -Value "RESUMEN"
Add-Content -Path $LogFile -Value "============================================"
Add-Content -Path $LogFile -Value "Resultado:       $overallResult"
Add-Content -Path $LogFile -Value "Checks total:    $TotalChecks"
Add-Content -Path $LogFile -Value "  PASS:          $PassedChecks"
Add-Content -Path $LogFile -Value "  FAIL:          $FailedChecks"
Add-Content -Path $LogFile -Value "  WARN:          $WarningChecks"
Add-Content -Path $LogFile -Value "Backup:          $($latestBak.Name) ($bakSizeMB MB)"
Add-Content -Path $LogFile -Value "Backup edad:     ${bakAge}h"
Add-Content -Path $LogFile -Value "Tablas test:     $testTables"
Add-Content -Path $LogFile -Value "Tablas prod:     $prodTables"
Add-Content -Path $LogFile -Value "Match datos:     ${dataPct}%"
Add-Content -Path $LogFile -Value "Tiempo total:    ${elapsed}s"
Add-Content -Path $LogFile -Value "Fin:             $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Add-Content -Path $LogFile -Value "============================================"

# ============================================================
# PASO 8: Limpieza
# ============================================================
Write-Log "PASO 8: Limpiando BD de prueba" "STEP"

try {
    Invoke-Sql "ALTER DATABASE [$TestDB] SET SINGLE_USER WITH ROLLBACK IMMEDIATE" "master" | Out-Null
    Start-Sleep -Seconds 1
    Invoke-Sql "DROP DATABASE [$TestDB]" "master" | Out-Null
    Write-Log "$TestDB eliminada correctamente" "PASS"

    # Limpiar archivos temporales residuales
    if (Test-Path $TempDataDir) {
        $residual = Get-ChildItem -Path $TempDataDir -Filter "PaverBD_RestoreTest*" -ErrorAction SilentlyContinue
        foreach ($f in $residual) {
            Remove-Item $f.FullName -Force -ErrorAction SilentlyContinue
        }
    }
} catch {
    Write-Log "Error al limpiar $TestDB: $($_.Exception.Message)" "WARN"
    Write-Log "Ejecutar manualmente: DROP DATABASE [$TestDB]" "INFO"
}

# ============================================================
# RESULTADO FINAL
# ============================================================
Write-Host ""
Write-Host "  ====================================================" -ForegroundColor Cyan
$resultColor = if ($overallResult -eq "PASS") { "Green" } else { "Red" }
Write-Host "   RESULTADO: $overallResult" -ForegroundColor $resultColor
Write-Host "   Checks: $PassedChecks PASS, $FailedChecks FAIL, $WarningChecks WARN" -ForegroundColor $resultColor
Write-Host "   Tablas: $testTables/$prodTables | Datos: ${dataPct}%" -ForegroundColor Cyan
Write-Host "   Tiempo: ${elapsed}s | Log: $LogFile" -ForegroundColor Cyan
Write-Host "  ====================================================" -ForegroundColor Cyan
Write-Host ""

if ($overallResult -eq "PASS") {
    Write-Host "  Backup verificado correctamente. Restauracion OK." -ForegroundColor Green
} else {
    Write-Host "  ATENCION: El test de restauracion encontro $FailedChecks fallos." -ForegroundColor Red
    Write-Host "  Revisar el log: $LogFile" -ForegroundColor Yellow
}

# Exit code para Task Scheduler / automatizacion
exit $(if ($overallResult -eq "PASS") { 0 } else { 1 })
