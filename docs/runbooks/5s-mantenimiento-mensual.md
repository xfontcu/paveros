# Runbook: 5S Mantenimiento Mensual (Shitsuke — Mantener)

**Dominio**: Calidad / Estructura Monorepo  
**Norma**: 5S Toyota — Fase 5 Shitsuke (Disciplina y Mantenimiento)  
**Periodicidad**: Mensual (primer lunes de cada mes)  
**Responsable**: Director o Agente Claude Code con permiso de Director  
**ADR de referencia**: ADR-041  
**Ultima revision**: 2026-06-01  

---

## Prerequisites

- Acceso de escritura a `F:\PaverOS\`
- PowerShell 7+
- Acceso a `sqlcmd` (verificacion de estado BD)
- 30-60 minutos de ventana sin deploys activos

---

## Pasos

### Paso 1: Revision de la raiz del monorepo

Objetivo: detectar y reubicar cualquier fichero que haya aparecido en la raiz fuera de la lista canonica.

Lista canonica de ficheros permitidos en raiz:
- `README.md`
- `CLAUDE.md`
- `CHANGELOG.md`
- `boot.ps1`
- `.editorconfig`
- `.gitignore`
- `.pre-commit-config.yaml`
- `watchdog_task.xml`

Comando de revision:
```powershell
Get-ChildItem "F:\PaverOS\" -File | Where-Object {
    $_.Name -notin @(
        'README.md','CLAUDE.md','CHANGELOG.md','boot.ps1',
        '.editorconfig','.gitignore','.pre-commit-config.yaml','watchdog_task.xml'
    )
} | Select-Object Name, LastWriteTime, Length
```

Accion para cada fichero detectado:
- `.log` → mover a `F:\PaverOS\GrupoPaver\logs\`
- `.md` analisis/sesion → mover a `docs/concilio/` o `audits/YYYY/`
- `.md` ADR → mover a `docs/adr/`
- `.xml` tarea scheduler → conservar en raiz si es watchdog, si no → `infrastructure/windows-service/`
- `.txt` diagnostico → mover a `logs/` o eliminar si es transitorio
- Cualquier otro → evaluar y documentar decision antes de mover

Registrar en `CHANGELOG.md` cada movimiento realizado.

---

### Paso 2: Revision y rotacion de logs

Objetivo: comprimir logs con mas de 30 dias y mantener el directorio `logs/` bajo control.

Verificar tamano actual:
```powershell
$totalMB = (Get-ChildItem "F:\PaverOS\GrupoPaver\logs\" -Recurse -File | Measure-Object Length -Sum).Sum / 1MB
Write-Host "Total logs: $([math]::Round($totalMB, 2)) MB"
```

Comprimir logs con mas de 30 dias:
```powershell
$limite = (Get-Date).AddDays(-30)
$dest = "F:\PaverOS\archive\logs-$(Get-Date -Format 'yyyy-MM')"
New-Item -ItemType Directory -Force $dest | Out-Null

Get-ChildItem "F:\PaverOS\GrupoPaver\logs\" -Recurse -File |
    Where-Object { $_.LastWriteTime -lt $limite -and $_.Extension -eq '.log' } |
    ForEach-Object {
        Compress-Archive -Path $_.FullName -DestinationPath "$dest\$($_.Name).zip" -CompressionLevel Optimal
        Remove-Item $_.FullName -Force
        Write-Host "Archivado: $($_.Name)"
    }
```

Verificar que los logs activos de NSSM (backend-service, nginx-service) siguen presentes:
```powershell
@('backend-service.out.log','nginx-service.out.log') | ForEach-Object {
    $path = "F:\PaverOS\GrupoPaver\logs\$_"
    if (Test-Path $path) { Write-Host "OK: $_" } else { Write-Warning "AUSENTE: $_" }
}
```

---

### Paso 3: Archivado de auditorias antiguas

Objetivo: mover auditorias con mas de 1 anno a `archive/audits-YYYY.zip`.

Identificar auditorias antiguas:
```powershell
$anoCorte = (Get-Date).Year - 1
$dirAudits = "F:\PaverOS\GrupoPaver\audits\"
Get-ChildItem $dirAudits -Directory |
    Where-Object { $_.Name -match '^\d{4}$' -and [int]$_.Name -le $anoCorte } |
    ForEach-Object {
        $anoDir = $_.FullName
        $zipDest = "F:\PaverOS\archive\audits-$($_.Name).zip"
        if (-not (Test-Path $zipDest)) {
            Compress-Archive -Path "$anoDir\*" -DestinationPath $zipDest -CompressionLevel Optimal
            Write-Host "Comprimido: audits-$($_.Name).zip ($(
                [math]::Round((Get-Item $zipDest).Length / 1MB, 2)) MB)"
            # NO eliminar el directorio original hasta verificar el zip
            Write-Warning "Verificar zip antes de eliminar $anoDir manualmente"
        } else {
            Write-Host "Ya existe: $zipDest"
        }
    }
```

Verificacion del zip antes de eliminar directorio:
```powershell
# Ejecutar solo tras confirmar visualmente que el zip tiene el contenido correcto
# [System.IO.Compression.ZipFile]::OpenRead($zipDest).Entries | Measure-Object
```

---

### Paso 4: Revision de carpetas de alto crecimiento

Carpetas que tienden a crecer sin control:

| Carpeta | Criterio de revision | Accion si crece > umbral |
|---------|----------------------|--------------------------|
| `logs/` | > 500 MB | Ejecutar Paso 2 ahora |
| `storage/audio/` | > 2 GB | Archivar audio > 6 meses en `archive/` |
| `storage/visi/` | > 5 GB | Revisar con Director politica retencion |
| `database/backups/` | > 50 GB | Purgar backups > 90 dias (conservar ultimo de cada semana) |
| `evidence/` | > 50 carpetas | Revisar si alguna debe ir a `audits/` o `archive/` |

```powershell
@(
    'F:\PaverOS\logs',
    'F:\PaverOS\GrupoPaver\storage\audio',
    'F:\PaverOS\GrupoPaver\storage\visi',
    'F:\PaverOS\GrupoPaver\core\database\backups',
    'F:\PaverOS\evidence'
) | ForEach-Object {
    if (Test-Path $_) {
        $mb = (Get-ChildItem $_ -Recurse -File -ErrorAction SilentlyContinue |
               Measure-Object Length -Sum).Sum / 1MB
        Write-Host "$_ : $([math]::Round($mb, 0)) MB"
    }
}
```

---

### Paso 5: Verificacion del hook pre-commit

El hook `check-root-clutter` debe estar activo. Verificar:

```powershell
if (Test-Path "F:\PaverOS\.pre-commit-config.yaml") {
    $content = Get-Content "F:\PaverOS\.pre-commit-config.yaml" -Raw
    if ($content -match 'check-root-clutter') {
        Write-Host "Hook check-root-clutter: ACTIVO"
    } else {
        Write-Warning "Hook check-root-clutter: NO ENCONTRADO — revisar .pre-commit-config.yaml"
    }
} else {
    Write-Warning ".pre-commit-config.yaml ausente en raiz"
}
```

Si el hook no esta activo, anadir la entrada correspondiente segun la politica de `docs/STRUCTURE.md`.

---

### Paso 6: Verificacion STRUCTURE.md vs realidad

Comparar el arbol real con el documentado en `docs/STRUCTURE.md`:

```powershell
$carpetasEsperadas = @(
    '.claude','.github','.secrets','ai','archive','audits',
    'backend','bootstrap','database','docs','enjambre',
    'evidence','frontend','infrastructure','logs',
    'security','services','storage','tooling'
)
$carpetasEsperadas | ForEach-Object {
    $path = "F:\PaverOS\$_"
    if (Test-Path $path) {
        Write-Host "OK: $_"
    } else {
        Write-Warning "AUSENTE (esperada segun STRUCTURE.md): $_"
    }
}
```

Carpetas inesperadas en raiz:
```powershell
Get-ChildItem "F:\PaverOS\" -Directory |
    Where-Object { $_.Name -notin $carpetasEsperadas } |
    Select-Object Name, LastWriteTime
```

Documentar cualquier discrepancia y abrir ticket / nota en `CHANGELOG.md`.

---

## Verificacion final

Al terminar el ciclo mensual, confirmar:

- [ ] Raiz sin chatarra (solo archivos de la lista canonica)
- [ ] Logs > 30 dias comprimidos en `archive/logs-YYYY-MM/`
- [ ] Audits > 1 ano comprimidos en `archive/audits-YYYY.zip`
- [ ] Hook `check-root-clutter` activo en `.pre-commit-config.yaml`
- [ ] `docs/STRUCTURE.md` refleja la realidad del monorepo
- [ ] Tamano de carpetas criticas dentro de umbral
- [ ] Entrada en `CHANGELOG.md` con resumen del mantenimiento

Ejemplo entrada CHANGELOG:
```markdown
## [Mantenimiento 5S] — 2026-06-02
### Mantenimiento
- Rotacion logs: 23 ficheros comprimidos (145 MB → archive/logs-2026-05/)
- Raiz: ANALISIS_MITOCONDRIAL_2026_05_27.md movido a audits/2026/
- Raiz: watchdog.log movido a logs/
- STRUCTURE.md verificado: 19/19 carpetas presentes
```

---

## Rollback

Si alguna operacion falla o se mueve un fichero por error:

1. Identificar el fichero en `archive/` o su nueva ubicacion.
2. Moverlo manualmente a su ubicacion correcta.
3. Verificar que ningun proceso en ejecucion depende de la ruta anterior.
4. Documentar el error en `CHANGELOG.md`.

**Nunca eliminar ficheros permanentemente sin aprobacion del Director.**

---

*Runbook: 5s-mantenimiento-mensual.md — PaverOS 2026-06-01*
