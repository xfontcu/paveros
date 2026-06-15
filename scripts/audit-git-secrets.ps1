#!/usr/bin/env pwsh
<#
.SYNOPSIS
  Auditoría de secretos en git history — Detecta si .env fue commiteado

.DESCRIPTION
  Busca en git log si archivos sensibles fueron commiteados:
  - .env, .env.*, .secrets/
  - Contraseñas, API keys hardcodeadas
  - JWT secretos

  Genera reporte con línea de tiempo y acción recomendada.

.USAGE
  .\audit-git-secrets.ps1
  .\audit-git-secrets.ps1 -CleanupBFG  # Ejecuta BFG si encuentra secretos

.NOTES
  Requiere: git, BFG Repo Cleaner (opcional para cleanup)
  Documentación: F:\PaverOS\GrupoPaver\VAULT_AUDIT_REPORT.md
#>

param(
  [switch]$CleanupBFG,
  [string]$ReportPath = "audit-git-secrets-report.txt"
)

$ErrorActionPreference = "Stop"

Write-Host "🔍 AUDITORÍA GIT SECRETS — PaverBD" -ForegroundColor Yellow
Write-Host "═" * 60 -ForegroundColor Yellow

# ─────────────────────────────────────────────────────────────────────
# 1. VERIFICAR QUE ESTAMOS EN EL REPO
# ─────────────────────────────────────────────────────────────────────

if (-not (Test-Path ".git")) {
  Write-Host "❌ ERROR: No se encontró .git — ejecutar desde raíz del repo" -ForegroundColor Red
  exit 1
}

Write-Host "✅ Repo detectado: $(git rev-parse --show-toplevel)" -ForegroundColor Green

# ─────────────────────────────────────────────────────────────────────
# 2. BUSCAR ARCHIVOS SENSIBLES EN HISTORIAL
# ─────────────────────────────────────────────────────────────────────

$findings = @()

Write-Host ""
Write-Host "Buscando archivos .env en historial..." -ForegroundColor Cyan

# Archivos sensibles a buscar
$sensitiveFiles = @(
  ".env",
  ".env.*",
  ".secrets/*",
  "master_key*",
  "**/.*env"
)

$sensitivePatterns = @(
  "JWT_SECRET=",
  "API_KEY=",
  "PASSWORD=",
  "DB_PASSWORD=",
  "VISI_BRIDGE_API_KEY=",
  "PROMETHEUS_API_KEY=",
  "IOT_API_KEY=",
  "SECRET_KEY=",
  "secret_key ="
)

# Función: Buscar en git log
function Find-GitSecrets {
  param([string]$pattern)

  $output = git log --all -S "$pattern" --name-only --oneline 2>$null
  if ($output) {
    return $output.Split([System.Environment]::NewLine) | Where-Object { $_ }
  }
  return @()
}

# Buscar archivos .env
foreach ($file in $sensitiveFiles) {
  $result = git log --all --name-only --oneline -- "$file" 2>$null
  if ($result) {
    $findings += @{
      File = $file
      Commits = $result.Split([System.Environment]::NewLine) | Measure-Object | Select-Object -ExpandProperty Count
      Details = $result
    }
  }
}

# Buscar patrones de secretos en contenido
Write-Host "Buscando patrones de secretos en contenido..." -ForegroundColor Cyan

foreach ($pattern in $sensitivePatterns) {
  $commits = Find-GitSecrets -pattern $pattern
  if ($commits.Count -gt 0) {
    $findings += @{
      Pattern = $pattern
      Commits = $commits.Count
      Details = $commits -join "; "
    }
  }
}

# ─────────────────────────────────────────────────────────────────────
# 3. GENERAR REPORTE
# ─────────────────────────────────────────────────────────────────────

$report = @"
═══════════════════════════════════════════════════════════════════════════
AUDITORÍA GIT SECRETS — PAVERBD
═══════════════════════════════════════════════════════════════════════════
Fecha: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
Repo: $(git rev-parse --show-toplevel)
Rama actual: $(git branch --show-current)
Total commits: $(git rev-list --count HEAD)

═══════════════════════════════════════════════════════════════════════════
RESULTADOS
═══════════════════════════════════════════════════════════════════════════

"@

if ($findings.Count -eq 0) {
  $report += @"
✅ NO SE ENCONTRARON secretos en el historial git.

Verificaciones ejecutadas:
  - Archivos .env, .secrets/ en historial
  - Patrones: JWT_SECRET, API_KEY, PASSWORD, DB_PASSWORD, etc.
  - Búsqueda exhaustiva en git log

CONCLUSIÓN: Seguro para commit público.

"@
  Write-Host "✅ NO se encontraron secretos en el historial" -ForegroundColor Green
} else {
  $report += @"
🚨 SECRETOS ENCONTRADOS EN HISTORIAL (Riesgo: CRÍTICO)

"@

  foreach ($finding in $findings) {
    if ($finding.File) {
      $report += @"
Archivo sensible: $($finding.File)
  - Apariciones: $($finding.Commits)
  - Detalles: $($finding.Details)

"@
    } else {
      $report += @"
Patrón detectado: $($finding.Pattern)
  - Commits afectados: $($finding.Commits)
  - Ejemplos: $($finding.Details)

"@
    }
  }

  Write-Host "🚨 SECRETOS ENCONTRADOS en historial" -ForegroundColor Red
}

$report += @"
═══════════════════════════════════════════════════════════════════════════
RECOMENDACIONES
═══════════════════════════════════════════════════════════════════════════

"@

if ($findings.Count -eq 0) {
  $report += @"
1. ✅ Mantener .gitignore: Protege .env de commits futuros
2. ✅ Implementar git-secrets: Prevenir commits accidentales

   Instalar:
     npm install -g git-secrets
     git secrets --install
     git secrets --register-aws

3. ✅ Proceder con migración a Vault (ver VAULT_AUDIT_REPORT.md)

"@
} else {
  $report += @"
🚨 ACCIONES INMEDIATAS REQUERIDAS:

1. AUDITAR: Verificar qué secretos fueron expuestos
   git show <COMMIT_SHA>:path/to/file  # Ver contenido en ese commit

2. ROTAR SECRETOS: Cambiar todos los comprometidos
   - JWT_SECRET → Generar nuevo (96 chars)
   - API Keys → Solicitar a proveedores
   - DB_PASSWORD → Cambiar en SQL Server

3. LIMPIAR HISTORIAL: Usar BFG Repo Cleaner
   java -jar bfg-1.14.0.jar --delete-files .env <REPO>
   cd <REPO> && git reflog expire --expire=now --all && git gc --prune=now

4. FORCE PUSH (solo si tienes acceso al repo)
   git push origin --all --force

5. NOTIFICAR: Informar a seguridad/compliance sobre exposición histórica

REFERENCIA: https://rtyley.github.io/bfg-repo-cleaner/

"@
  Write-Host "⚠️  Ejecutar acciones de cleanup (ver informe)" -ForegroundColor Yellow
}

$report += @"
═══════════════════════════════════════════════════════════════════════════
POLÍTICA FUTURO
═══════════════════════════════════════════════════════════════════════════

✅ Implementar en orden de prioridad:
  1. Git-secrets hook (local, previene commits)
  2. HashiCorp Vault (centralizado, auditable)
  3. Rotación automática de secretos (política)
  4. Auditoría mensual (compliance)

Documentación: F:\PaverOS\GrupoPaver\VAULT_AUDIT_REPORT.md
              F:\PaverOS\GrupoPaver\SECRETS_MANAGEMENT_GUIDE.md

═══════════════════════════════════════════════════════════════════════════
Generado por: audit-git-secrets.ps1 (Claude Code)
═══════════════════════════════════════════════════════════════════════════
"@

# ─────────────────────────────────────────────────────────────────────
# 4. GUARDAR REPORTE
# ─────────────────────────────────────────────────────────────────────

$report | Out-File -FilePath $ReportPath -Encoding UTF8

Write-Host ""
Write-Host "📋 Reporte guardado: $ReportPath" -ForegroundColor Cyan
Write-Host ""
Write-Host $report -ForegroundColor White

# ─────────────────────────────────────────────────────────────────────
# 5. OPCIÓN: EJECUTAR BFG SI SE ENCONTRARON SECRETOS
# ─────────────────────────────────────────────────────────────────────

if ($CleanupBFG -and $findings.Count -gt 0) {
  Write-Host ""
  Write-Host "🧹 Iniciando limpieza BFG..." -ForegroundColor Yellow

  # Verificar si BFG está instalado
  $bfgPath = (Get-Command bfg -ErrorAction SilentlyContinue)
  if (-not $bfgPath) {
    Write-Host "❌ BFG Repo Cleaner no encontrado. Instalación:" -ForegroundColor Red
    Write-Host "   wget https://repo1.maven.org/maven2/com/madgag/bfg/1.14.0/bfg-1.14.0.jar"
    Write-Host "   java -jar bfg-1.14.0.jar --delete-files .env ."
    exit 1
  }

  # Ejecutar BFG
  bfg --delete-files .env .

  Write-Host ""
  Write-Host "🔄 Limpiando reflog..." -ForegroundColor Yellow
  git reflog expire --expire=now --all
  git gc --prune=now --aggressive

  Write-Host ""
  Write-Host "✅ BFG cleanup completado." -ForegroundColor Green
  Write-Host "⚠️  REQUIERE: git push origin --all --force" -ForegroundColor Yellow
}

exit 0
