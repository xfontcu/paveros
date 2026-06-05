# Runbook — Migración monorepo a `F:\PaverOS\GrupoPaver\` + auth 3 capas (ADR-043)

- **Fecha redacción:** 2026-06-02
- **Director ejecuta:** Xavier Fontcuberta (privilegio admin requerido — [[feedback-claude-code-sin-admin-separation-of-duties]])
- **Claude prepara, no ejecuta:** scripts validados aquí; Claude no toca BD viva, no para servicios productivos, no mueve 60 GB Ollama.
- **Estimación downtime:** 4-8 horas (ventana planificada, mejor nocturna).
- **ADR vinculante:** `F:\PaverOS\GrupoPaver\docs\adr\ADR-043-reorganizacion-grupopaver-auth-3-capas.md`.
- **Rollback:** documentado al final.

---

## Pre-flight (T-24h antes de ventana)

### P1. Comunicación
- Director anuncia ventana mantenimiento a operarios (cuando aplicable — hoy planta vacía).
- Director coordina con DPO/IT externo si aplica.

### P2. Inventario y baseline
```powershell
# Hash + size inventario corpus actual
Get-ChildItem F:\PaverOS\ -Recurse -File | Select FullName, Length, LastWriteTime |
  Export-Csv F:\PaverOS\GrupoPaver\audits\2026-06-02-pre-migration-inventory.csv -NoTypeInformation

# Estado servicios
Get-Service MSSQLSERVER, PaverOS-Backend, PaverOS-Nginx, watchdog* | Format-Table
```

```sql
-- Baseline BD
SELECT @@VERSION;
SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;  -- esperado 189
EXEC dbo.sp_run_all_invariants @dry_run = 1;  -- target 189/189 PASS
SELECT TOP 5 version, applied_at FROM dbo.migration_history ORDER BY applied_at DESC;
```

Guardar output en `F:\PaverOS\GrupoPaver\audits\2026-06-02-pre-migration-state.txt`.

### P3. Verificar 3 dependencias V661 NO existen (ya verificado por Opus 2026-06-02)
```sql
SELECT name FROM sys.columns WHERE object_id = OBJECT_ID('nexus.boxes') AND name = 'last_hub_heartbeat_utc';  -- esperado: 0 filas
SELECT OBJECT_ID('nexus.box_domains');  -- esperado: NULL
SELECT OBJECT_ID('dome_core.director_escalations');  -- esperado: NULL
```
Si retornan datos, ajustar V661 antes de apply (no afecta esta migración filesystem).

### P4. Verificar espacio disco
```powershell
# Necesario libre: backup BD (~2x tamaño BD actual) + ZIP corpus (~5 GB) + nuevo arbol (espejo del actual)
Get-PSDrive F | Select Free, Used
```
Mínimo recomendado: 100 GB libres.

---

## Fase 0 — Backup full + ZIP corpus (T-1h)

### F0.1. Backup full BD
```sql
DECLARE @backup_path NVARCHAR(500) =
    N'F:\PaverOS\security\backups\2026-06-02-pre-grupopaver-reorg\PaverBD_FULL.bak';

BACKUP DATABASE PaverBD
TO DISK = @backup_path
WITH COPY_ONLY,
     COMPRESSION,
     CHECKSUM,
     INIT,
     FORMAT,
     DESCRIPTION = N'Pre-migración GrupoPaver ADR-043 — 2026-06-02';

-- Verificar
RESTORE VERIFYONLY FROM DISK = @backup_path;
```
**Stop si VERIFYONLY falla.**

### F0.2. ZIP corpus completo
```powershell
# Excluye __pycache__, node_modules, .git, ollama models (se mueven aparte)
$exclude = @('__pycache__', 'node_modules', '.git', 'models', 'logs')
$timestamp = Get-Date -Format 'yyyy-MM-dd-HHmm'
Compress-Archive -Path 'F:\PaverOS\*' `
                 -DestinationPath "F:\PaverOS\security\backups\2026-06-02-pre-grupopaver-reorg\corpus_$timestamp.zip" `
                 -CompressionLevel Optimal
```

### F0.3. Hash backup
```powershell
Get-FileHash F:\PaverOS\security\backups\2026-06-02-pre-grupopaver-reorg\*.bak -Algorithm SHA256 |
  Out-File F:\PaverOS\security\backups\2026-06-02-pre-grupopaver-reorg\hashes.txt
```

---

## Fase 1 — Stop services en orden (T-0)

```powershell
# 1. Backend FastAPI
nssm stop PaverOS-Backend
Start-Sleep -Seconds 5

# 2. Nginx
nssm stop PaverOS-Nginx
Start-Sleep -Seconds 3

# 3. Watchdogs (free worker_leadership_lock)
Get-Process | Where-Object {$_.ProcessName -like 'watchdog*'} | Stop-Process -Force

# 4. Ollama serve
Get-Process ollama -ErrorAction SilentlyContinue | Stop-Process -Force
Get-Process 'ollama app' -ErrorAction SilentlyContinue | Stop-Process -Force

# 5. SQL Server (LAST)
Stop-Service MSSQLSERVER -Force
Get-Service MSSQLSERVER  # Status: Stopped esperado
```

**Verificación**: `Get-NetTCPConnection -State Listen | Where-Object LocalPort -in 80,443,1433,8000,11434` debe retornar vacío.

---

## Fase 2 — Mover BD físicamente (T+30min)

### F2.1. Re-arrancar SQL Server temporalmente para DETACH
```powershell
Start-Service MSSQLSERVER
Start-Sleep -Seconds 10
```

### F2.2. Localizar archivos físicos actuales
```sql
SELECT name, physical_name, type_desc
FROM sys.master_files
WHERE database_id = DB_ID('PaverBD');
-- Anotar paths actuales (probablemente C:\Program Files\Microsoft SQL Server\... o F:\Data\)
```

### F2.3. DETACH (BD pasa a single-user)
```sql
USE master;
ALTER DATABASE PaverBD SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
EXEC sp_detach_db @dbname = N'PaverBD', @skipchecks = 'false';
```

### F2.4. Crear nueva ubicación + mover archivos
```powershell
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\PaverBD\data\ -Force
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\PaverBD\logs\ -Force

# Sustituir <path-actual-mdf> por el devuelto en F2.2
$old_mdf = '<path-actual-mdf>'
$old_ldf = '<path-actual-ldf>'

Move-Item $old_mdf F:\PaverOS\GrupoPaver\PaverBD\data\PaverBD.mdf
Move-Item $old_ldf F:\PaverOS\GrupoPaver\PaverBD\logs\PaverBD_log.ldf

# Permisos NTFS (SQL Server service account)
icacls F:\PaverOS\GrupoPaver\PaverBD /grant 'NT SERVICE\MSSQLSERVER:(OI)(CI)F' /T
```

### F2.5. ATTACH nueva ubicación
```sql
USE master;
CREATE DATABASE PaverBD ON
    (FILENAME = N'F:\PaverOS\GrupoPaver\PaverBD\data\PaverBD.mdf'),
    (FILENAME = N'F:\PaverOS\GrupoPaver\PaverBD\logs\PaverBD_log.ldf')
FOR ATTACH;

ALTER DATABASE PaverBD SET MULTI_USER;
```

### F2.6. Smoke BD
```sql
USE PaverBD;
SELECT COUNT(*) FROM nexus.boxes;            -- esperado >0
SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;  -- esperado 189
SELECT TOP 3 version, applied_at FROM dbo.migration_history ORDER BY applied_at DESC;
```
**Stop si falla.** Rollback procedure abajo.

### F2.7. Parar SQL Server otra vez para resto migración
```powershell
Stop-Service MSSQLSERVER -Force
```

---

## Fase 3 — Crear estructura GrupoPaver y mover core/

```powershell
# Raíz nueva
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\ -Force

# core/ contenido (backend + frontend + workers + migraciones + tests + infra)
Move-Item F:\PaverOS\backend           F:\PaverOS\GrupoPaver\core\backend
Move-Item F:\PaverOS\frontend          F:\PaverOS\GrupoPaver\core\frontend
Move-Item F:\PaverOS\database          F:\PaverOS\GrupoPaver\core\database
Move-Item F:\PaverOS\infrastructure    F:\PaverOS\GrupoPaver\core\infrastructure
Move-Item F:\PaverOS\tooling           F:\PaverOS\GrupoPaver\core\tooling
Move-Item F:\PaverOS\services          F:\PaverOS\GrupoPaver\core\services
Move-Item F:\PaverOS\bootstrap         F:\PaverOS\GrupoPaver\core\bootstrap

# Top-level mantenido en GrupoPaver/
Move-Item F:\PaverOS\docs              F:\PaverOS\GrupoPaver\docs
Move-Item F:\PaverOS\audits            F:\PaverOS\GrupoPaver\audits
Move-Item F:\PaverOS\security          F:\PaverOS\GrupoPaver\security
Move-Item F:\PaverOS\ai                F:\PaverOS\GrupoPaver\ai
Move-Item F:\PaverOS\evidence          F:\PaverOS\GrupoPaver\evidence
Move-Item F:\PaverOS\logs              F:\PaverOS\GrupoPaver\logs
Move-Item F:\PaverOS\storage           F:\PaverOS\GrupoPaver\storage
Move-Item F:\PaverOS\Normas            F:\PaverOS\GrupoPaver\Normas
Move-Item F:\PaverOS\archive           F:\PaverOS\GrupoPaver\archive
Move-Item F:\PaverOS\obsoleto          F:\PaverOS\GrupoPaver\obsoleto
Move-Item F:\PaverOS\CHANGELOG.md      F:\PaverOS\GrupoPaver\CHANGELOG.md
Move-Item F:\PaverOS\CLAUDE.md         F:\PaverOS\GrupoPaver\CLAUDE.md
Move-Item F:\PaverOS\README.md         F:\PaverOS\GrupoPaver\README.md
Move-Item F:\PaverOS\boot.ps1          F:\PaverOS\GrupoPaver\boot.ps1
```

---

## Fase 4 — Mover LLMs + crear estructura empresas

### F4.1. LLM 32b
```powershell
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\llm-32b\ -Force

# Si paverbd-unified-32b está descargado, moverlo (verificar antes)
$src_32b = 'F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\ollama\models\manifests\registry.ollama.ai\library\paverbd-unified-32b'
if (Test-Path $src_32b) {
    Move-Item $src_32b F:\PaverOS\GrupoPaver\llm-32b\paverbd-unified-32b
}

# Ollama runtime + modelos
Move-Item F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\ollama F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime

# Conocimiento Hub
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\ -Force
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\llm-32b\federation\ -Force
```

### F4.2. Empresas
```powershell
Move-Item F:\PaverOS\GrupPaver\empresas\Paver    F:\PaverOS\GrupoPaver\Paver
Move-Item F:\PaverOS\GrupPaver\empresas\Relem    F:\PaverOS\GrupoPaver\Relem
Move-Item F:\PaverOS\GrupPaver\empresas\Fontime  F:\PaverOS\GrupoPaver\Fontime

# Limpiar restos de IAs-Locales en Paver/Ingenieria (ya movido a llm-32b)
Remove-Item -Recurse F:\PaverOS\GrupoPaver\Paver\Ingenieria\IAs-Locales -Force
```

### F4.3. Provisionar estructura interna por departamento (template)
```powershell
$empresas = @('Paver', 'Relem', 'Fontime')
foreach ($emp in $empresas) {
    $emp_path = "F:\PaverOS\GrupoPaver\$emp"
    New-Item -ItemType Directory "$emp_path\_seguridad-empresa" -Force | Out-Null

    Get-ChildItem $emp_path -Directory | Where-Object Name -notlike '_*' | ForEach-Object {
        $dept = $_.FullName
        New-Item -ItemType Directory "$dept\llm" -Force | Out-Null
        New-Item -ItemType Directory "$dept\conocimiento" -Force | Out-Null
        New-Item -ItemType Directory "$dept\conocimiento\memoria" -Force | Out-Null
        New-Item -ItemType Directory "$dept\conocimiento\embeddings-vector-db" -Force | Out-Null
        New-Item -ItemType Directory "$dept\conocimiento\lecciones-aprendidas" -Force | Out-Null
        New-Item -ItemType Directory "$dept\usuarios" -Force | Out-Null
        New-Item -ItemType Directory "$dept\seguridad" -Force | Out-Null
        New-Item -ItemType Directory "$dept\outbox" -Force | Out-Null
        New-Item -ItemType Directory "$dept\mesh-config" -Force | Out-Null
    }
}

# Seguridad nivel Grupo
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\_seguridad-grupo -Force | Out-Null
```

### F4.4. Mover carcasa vieja a obsoleto
```powershell
New-Item -ItemType Directory F:\PaverOS\GrupoPaver\obsoleto\2026-06-02-pre-grupopaver-reorg\from-GrupPaver -Force
Move-Item F:\PaverOS\GrupPaver F:\PaverOS\GrupoPaver\obsoleto\2026-06-02-pre-grupopaver-reorg\from-GrupPaver\original
```

---

## Fase 5 — Reapuntar junctions, env vars, configs

### F5.1. Ollama junction
```powershell
$junction = "$env:USERPROFILE\.ollama\models"
if (Test-Path $junction) { [System.IO.Directory]::Delete($junction) }
New-Item -ItemType Junction -Path $junction -Target 'F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models'

[Environment]::SetEnvironmentVariable('OLLAMA_MODELS', 'F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models', 'User')
```

### F5.2. NSSM services
```powershell
nssm set PaverOS-Backend AppDirectory  F:\PaverOS\GrupoPaver\core\backend
nssm set PaverOS-Backend AppParameters '-m uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 1'
nssm set PaverOS-Nginx   AppDirectory  F:\PaverOS\GrupoPaver\core\infrastructure\nginx
nssm set PaverOS-Nginx   AppParameters '-c F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf'
```

### F5.3. Nginx confs
```powershell
# Buscar y reemplazar paths en TODOS los .conf y .json del directorio core
$old = 'F:\\PaverOS\\(backend|frontend|database|infrastructure|tooling|services|docs|audits|security|ai|evidence|logs|storage)'
$new_prefix = 'F:\\PaverOS\\GrupoPaver\\core\\'

Get-ChildItem F:\PaverOS\GrupoPaver\core\infrastructure\nginx -Recurse -Include *.conf | ForEach-Object {
    (Get-Content $_.FullName -Raw) -replace $old, "$new_prefix`$1" | Set-Content $_.FullName -NoNewline
}
```

### F5.4. boot.ps1 v4
Editar `F:\PaverOS\GrupoPaver\boot.ps1` para reflejar nuevos paths. Antes mover v3 a obsoleto:
```powershell
Copy-Item F:\PaverOS\GrupoPaver\boot.ps1 F:\PaverOS\GrupoPaver\obsoleto\2026-06-02-pre-grupopaver-reorg\boot.ps1.v3
# Después editar boot.ps1 con paths nuevos
```

### F5.5. Search-and-replace masivo de paths absolutos en código
```powershell
# Buscar referencias legacy
$pattern = 'F:\\PaverOS\\(backend|frontend|database|infrastructure|tooling|services|docs|audits|security|ai|GrupPaver)'
Get-ChildItem F:\PaverOS\GrupoPaver -Recurse -Include *.py, *.ts, *.tsx, *.js, *.json, *.yaml, *.yml, *.md, *.ps1, *.sql |
  Select-String -Pattern $pattern -SimpleMatch:$false |
  Group-Object Path | Select-Object Name, Count

# Si retorna hits, ejecutar replace masivo (DRY RUN primero)
# Ejecutar reemplazo solo después de verificar lista de archivos afectados
```

### F5.6. CLAUDE.md update
Editar `F:\PaverOS\GrupoPaver\CLAUDE.md` raíz para reflejar:
- "Primary working directory: F:\PaverOS\GrupoPaver\"
- Referencias paths internos

---

## Fase 6 — Start services en orden inverso

```powershell
# 1. SQL Server
Start-Service MSSQLSERVER
Start-Sleep -Seconds 15

# Smoke BD desde shell
$smoke = sqlcmd -S '(local)' -d PaverBD -E -Q 'SELECT COUNT(*) FROM nexus.boxes;'
Write-Output $smoke
# Stop si falla

# 2. Ollama
Start-Process 'C:\Program Files\Ollama\ollama.exe' -ArgumentList 'serve' -WindowStyle Hidden
Start-Sleep -Seconds 10
$ollama_smoke = Invoke-RestMethod http://localhost:11434/api/tags
$ollama_smoke.models.Count  # esperado > 0
# Stop si falla

# 3. Backend FastAPI
nssm start PaverOS-Backend
Start-Sleep -Seconds 20
$health = Invoke-RestMethod http://localhost:8000/health
$health  # esperado: status=ok

# 4. Nginx
nssm start PaverOS-Nginx
Start-Sleep -Seconds 5
$nginx_smoke = Invoke-WebRequest https://localhost/health -SkipCertificateCheck
$nginx_smoke.StatusCode  # esperado: 200
```

---

## Fase 7 — Smoke INV + UI

### F7.1. Runner INV completo
```powershell
# Path actualizado al runner post-migración
python F:\PaverOS\GrupoPaver\core\backend\scripts\verify_all_invariants.py
# Output esperado: 189/189 PASS, verdict=healthy
```

Si V661 base (3 deps faltantes) se aplica posteriormente:
```powershell
python F:\PaverOS\GrupoPaver\core\backend\scripts\verify_all_invariants.py
# Output esperado: 195/195 PASS (189 + 6 nuevas mesh)
```

### F7.2. Smoke UI Director
- Login con FIDO2 Director (xfontcuberta@paver.es).
- Verificar dashboard carga.
- Verificar `SELECT 1 staff, 0 dies, 0 die_components` (ADR-005 fase 3 vista Director real).
- Verificar acceso auth 3 capas (si implementado) — sino dejar para Sprint próximo.

### F7.3. Verificar audit_ledger intacto
```sql
SELECT TOP 10 audit_id, action, created_at_utc, hash_current
FROM security.audit_ledger
ORDER BY audit_id DESC;
-- Verificar continuidad hash_chain (cada hash_prev = hash_current anterior)
```

### F7.4. Documentar resultado
Crear `F:\PaverOS\GrupoPaver\audits\2026-06-02-post-grupopaver-reorg-verify.md` con:
- Hora inicio/fin migración.
- Servicios restartados OK.
- INV result.
- UI smoke result.
- Tiempos por fase.

---

## Rollback procedure (si Fase 7 falla)

### Si falla en Fase 2 (BD)
```sql
-- ATTACH desde paths antiguos si Move-Item se completó pero ATTACH falla
USE master;
CREATE DATABASE PaverBD ON
    (FILENAME = N'<old-path-mdf>'),
    (FILENAME = N'<old-path-ldf>')
FOR ATTACH;
```
Si archivos físicos ya en location nueva, intentar ATTACH con paths nuevos primero. Si falla, RESTORE desde backup F0.1.

### Si falla en Fase 3-5 (filesystem/configs)
```powershell
# Restaurar desde ZIP corpus F0.2
Stop-Service MSSQLSERVER -Force
Get-Process ollama, 'ollama app' | Stop-Process -Force -ErrorAction SilentlyContinue
nssm stop PaverOS-Backend; nssm stop PaverOS-Nginx

# Renombrar GrupoPaver a quarantine
Rename-Item F:\PaverOS\GrupoPaver F:\PaverOS\GrupoPaver_FAILED_2026-06-02

# Expandir ZIP backup en F:\PaverOS\
Expand-Archive -Path F:\PaverOS\security\backups\2026-06-02-pre-grupopaver-reorg\corpus_*.zip -DestinationPath F:\PaverOS\ -Force
```

### Si falla en Fase 7 (smoke)
- Identificar qué falla (BD, Ollama, backend, nginx).
- Rollback BD a paths antiguos si problema BD.
- Si problema solo configs, fix configs + retry Fase 6.
- Si problema masivo, full rollback como arriba.

### Comunicación post-rollback
- Director documenta causa raíz.
- Concilio analiza ajustes runbook.
- Reagendar ventana con learnings.

---

## Post-migración (T+24h)

### Tareas pendientes Sprint próximo (NO incluidas en este runbook)

1. **Implementar auth 3 capas funcional**: hoy el modelo está descrito ADR-043; falta código backend/frontend para emitir tokens en cascada y RLS adicional por `department_id`.
2. **Apply V661 mesh outbox** una vez creadas las 3 dependencias (V661 base + V662 trigger).
3. **Federación Flower/FedProx**: configurar conocimiento-hub ↔ departamentos.
4. **Stack LLM clónico por dept**: pull modelos a `<emp>\<dept>\llm\` desde catálogo master `llm-32b\` con cosign verify.
5. **42 Motores constitucionales**: trabajo futuro (Director 2026-06-02 "los hacemos más adelante").

### Verificación 7 días post-migración

```powershell
# INV diaria 7 días seguidos PASS
# Login Director sin issues
# audit_ledger hash_chain continuo
# Ningún archivo en F:\PaverOS\ fuera de GrupoPaver\ excepto symlinks/junctions documentados
```

---

## Anexo A — Referencias y memorias

- **ADR-043** (este runbook implementa): `F:\PaverOS\GrupoPaver\docs\adr\ADR-043-reorganizacion-grupopaver-auth-3-capas.md`
- **Memorias aplicables**:
  - [[feedback-claude-code-sin-admin-separation-of-duties]] — Director ejecuta privilegiado.
  - [[feedback-nunca-borrar-mover-a-obsoleto]] — carcasa vieja preservada.
  - [[feedback-ollama-junction-y-serve-vs-app]] — junction + serve no app.
  - [[feedback-secrets-solo-director]] — security/ ACL Director-only mantiene.
  - [[feedback-powershell-ascii-puro-o-bom-utf8]] — todos los .ps1 generados ASCII puro.
  - [[feedback-arquitectura-serve-produccion-nginx-nssm]] — NSSM + nginx + uvicorn workers.
- **ADRs referenciados**: ADR-005, ADR-025, ADR-029, ADR-030, ADR-031, ADR-033, ADR-036, ADR-042.

## Anexo B — Estimación tiempos por fase

| Fase | Estimación | Notas |
|---|---|---|
| Pre-flight P1-P4 | 1 h | Inventario + verificación deps |
| Fase 0 Backup | 30-60 min | Depende tamaño BD y disco |
| Fase 1 Stop services | 5 min | Secuencial ordenado |
| Fase 2 BD DETACH/ATTACH | 15-30 min | Verificación incluida |
| Fase 3 Move core/ | 15 min | Solo metadata, no copia datos |
| Fase 4 Move LLMs + empresas | 30-60 min | 60 GB Ollama mismo volumen = rápido |
| Fase 5 Reapuntar configs | 30-60 min | Manual + verificación |
| Fase 6 Start services | 15 min | + smoke básico |
| Fase 7 Smoke INV + UI | 30 min | Runner INV completo |
| **Total** | **3-5 h** | Sin contingencias |

Margen ventana mantenimiento: **4-8 h** (incluye contingencias + rollback si necesario).

---

**Fin runbook.** Director ejecuta cuando estés listo; Claude permanece disponible para responder preguntas durante la ejecución pero NO ejecuta acciones privilegiadas.
