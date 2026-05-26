# ============================================================================
# Export PaverBD a formato Parquet (abierto, longevidad 50+ años)
# Cierra obsesiones #12 Longevidad HW + #23 Arqueología
# ============================================================================
# Ejecutar mensual o anual. Genera archivos parquet en F:\PaverBD\archive\YYYY-MM\
# Cada tabla crítica se exporta independientemente para permitir restore selectivo.
#
# Requisitos:
#   - SQL Server con la herramienta bcp instalada
#   - Python 3.11+ con pandas + pyarrow (instalados en backend venv)
#
# Tablas críticas elegidas: las que el sistema necesita para reconstruirse en 2075.
# Excluye snapshot/cache, incluye constituyente.
# ============================================================================

param(
    [string]$Server = "PAVER-TEC-6",
    [string]$Database = "PaverBD",
    [string]$ArchiveRoot = "F:\PaverBD\archive",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$ts = Get-Date -Format "yyyy-MM-dd_HHmmss"
$year = Get-Date -Format "yyyy"
$month = Get-Date -Format "MM"
$destDir = Join-Path $ArchiveRoot "$year-$month"

if (-not $DryRun) {
    New-Item -ItemType Directory -Path $destDir -Force | Out-Null
}

# Tablas CONSTITUYENTES (sin estas, la BD no existe).
# Lista curada — añadir/quitar con cuidado.
$tables = @(
    # IDENTIDAD CORPORATIVA
    "box00_adn.companies",
    "box00_adn.departments",
    "box00_adn.staff",
    "box00_adn.staff_assignments",
    # GOBERNANZA
    "dome_core.system_state",
    "dome_core.cupula_scopes",
    "dome_iam.roles",
    "dome_iam.permissions",
    "dome_iam.role_permissions",
    # MAESTROS
    "master.machines",
    "master.materials",
    "master.coatings",
    "master.suppliers",
    "master.manufacturing_phase_types",
    "master.machine_rate_history",
    "master.pgo_expert_obsessions",
    # INGENIERÍA
    "engineering.dies",
    "engineering.die_components",
    "engineering.die_bom",
    "engineering.press_lines",
    "engineering.work_instructions",
    "engineering.work_instruction_versions",
    # MANTENIMIENTO / OPERACIONES
    "maintenance.work_orders",
    "maintenance.manufacturing_orders",
    "maintenance.audit_ledger",
    # PRODUCCIÓN
    "production.operator_machine_sessions",
    "production.checkout_reason_codes",
    # MATERIALES Y TRAZABILIDAD
    "materials.material_lots",
    "materials.material_lot_consumption",
    # CALIDAD
    "quality.vda_audit_summary",
    "quality.ppap_spc_evidence",
    # INVARIANTES Y AUDITORÍA (FUNDAMENTAL)
    "dbo.business_invariants",
    "dome_legal.audit_trail",
    # COMERCIAL CORE
    "commercial.client_orders",
    "commercial.invoices"
)

Write-Host "=== Export Parquet PaverBD ==="
Write-Host "Destino: $destDir"
Write-Host "Tablas: $($tables.Count)"
Write-Host ""

$summary = @()

foreach ($t in $tables) {
    $parts = $t -split '\.'
    $schema = $parts[0]
    $tableName = $parts[1]
    $csvFile = Join-Path $destDir "${schema}_${tableName}.csv"
    $parquetFile = Join-Path $destDir "${schema}_${tableName}.parquet"

    Write-Host "  → $t ... " -NoNewline

    if ($DryRun) {
        Write-Host "(dry-run skip)"
        continue
    }

    try {
        # 1. bcp out a CSV (formato widely-readable)
        $bcpCmd = "bcp `"$Database.$t`" out `"$csvFile`" -c -t , -T -S $Server"
        $bcpResult = Invoke-Expression $bcpCmd 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "ERR bcp"
            $summary += [PSCustomObject]@{Table=$t; Status="bcp_failed"; Rows=0; ParquetSize=0}
            continue
        }

        # 2. CSV → Parquet con pandas (formato columnar, compresión, schema)
        $pyScript = @"
import pandas as pd
df = pd.read_csv(r'$csvFile', header=None, low_memory=False)
df.to_parquet(r'$parquetFile', engine='pyarrow', compression='snappy', index=False)
print(f'rows={len(df)}, cols={len(df.columns)}')
"@
        $pyResult = python -c $pyScript 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "ERR python"
            $summary += [PSCustomObject]@{Table=$t; Status="parquet_failed"; Rows=0; ParquetSize=0}
            continue
        }

        # 3. Borrar CSV intermedio (parquet es la versión definitiva)
        Remove-Item $csvFile -ErrorAction SilentlyContinue

        $size = (Get-Item $parquetFile -ErrorAction SilentlyContinue).Length
        Write-Host "OK ($([math]::Round($size/1KB, 1))KB)"
        $summary += [PSCustomObject]@{Table=$t; Status="ok"; Rows=0; ParquetSize=$size}
    } catch {
        Write-Host "ERR: $_"
        $summary += [PSCustomObject]@{Table=$t; Status="exception"; Rows=0; ParquetSize=0}
    }
}

Write-Host ""
Write-Host "=== Resumen ==="
$summary | Format-Table -AutoSize

# Manifest legible por humanos en 2075
$manifest = @"
PaverBD Archive — $year-$month
Generated: $ts
Server: $Server
Database: $Database
Format: Apache Parquet (snappy compression)

Tables archived: $($summary.Count)
Successful:      $(($summary | Where-Object Status -eq 'ok').Count)
Failed:          $(($summary | Where-Object Status -ne 'ok').Count)

Restoration in 2075:
  1. Install duckdb / pandas / pyarrow (or whatever exists)
  2. df = pd.read_parquet('schema_table.parquet')
  3. df.to_sql('schema.table', engine)

Parquet is an open columnar format readable by any modern data tool.
This guarantees Compañero del Futuro can recover the data.
"@
$manifestFile = Join-Path $destDir "MANIFEST.txt"
if (-not $DryRun) {
    $manifest | Out-File -FilePath $manifestFile -Encoding UTF8
    Write-Host ""
    Write-Host "Manifest: $manifestFile"
}
Write-Host "Export completado: $destDir"
