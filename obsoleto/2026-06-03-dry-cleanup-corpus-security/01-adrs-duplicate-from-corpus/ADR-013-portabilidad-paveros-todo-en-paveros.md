# ADR-013 — Portabilidad PaverOS: todo bajo `F:\PaverOS\`

**Status**: implemented_v1 (Fase A) / in_progress (Fase B) / pending (Fase C)
**Date**: 2026-05-20
**Authors**: Director Xavier Fontcuberta (mandato) + Concilio + Opus (ejecución autónoma)
**Supersedes**: nada
**Related**: ADR-002 (Big Bang `F:/PaverBD/` → `F:/PaverOS/`), ADR-011 (pool watchdog), ADR-012 (AI warmup)

## Contexto

Tras Big Bang ADR-002 (2026-05-18, `F:/PaverBD/` → `F:/PaverOS/`), quedaron fuera de `F:/PaverOS/`:

- 59.9 GB de modelos Ollama en `F:\PaverBD\production\ollama\models\`
- 22 GB de archivos físicos SQL Server (`.mdf`, `.ldf`) en `F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\`
- Sesiones bootstrap del corpus IA en `F:\PaverBD\production\ai\bootstrap\sessions\`
- Scripts legacy + audits + briefings en `F:\PaverBD\production\` (raíz)

El Director declaró el 2026-05-20:
> "Quiero que todo lo que tenga que ver con PaverOS esté en la carpeta de PaverOS, que si copio la carpeta de PaverOS en otro ordenador funcione todo exactamente igual, al menos mientras estemos desarrollando la BD. Luego por seguridad irá ligada a la IME de la placa base del servidor."

## Decisión

Migrar todo lo necesario para portabilidad a `F:\PaverOS\`. Tres fases:

- **Fase A — Inventario y diseño** (ejecutada 2026-05-20)
- **Fase B — Ejecución por dominios** (en curso 2026-05-20)
- **Fase C — Ligado a IME placa base** (cuando entre a producción)

## Inventario (Fase A)

| Componente | Ubicación origen | Tamaño | Destino |
|---|---|---|---|
| Modelos Ollama | `F:\PaverBD\production\ollama\models\` | 59.9 GB | `F:\PaverOS\GrupoPaver\ai\ollama\models\` |
| BD `.mdf`/`.ldf` (6 archivos) | `F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\` | ~22 GB | `F:\PaverOS\GrupoPaver\core\database\data\` |
| Bootstrap sesiones IA | `F:\PaverBD\production\ai\bootstrap\sessions\` | <1 MB | `F:\PaverOS\GrupoPaver\core\bootstrap\sessions\` ✅ |
| `.env` backend | `F:\PaverOS\GrupoPaver\core\backend\.env` | <2 KB | (ya dentro) |
| Memorias Claude | `C:\Users\xfontcuberta\.claude\projects\C--Users-xfontcuberta\memory\` | <10 MB | Espejo `F:\PaverOS\memory\claude-mirror\` (opcional) |
| `node_modules\` frontend | `F:\PaverOS\GrupoPaver\core\frontend\node_modules\` | ~1 GB | (regenerable con `npm install`) |
| Python venv backend | (varía) | ~500 MB | (regenerable con `pip install -r requirements.txt`) |

### Archivos físicos BD (detalle)

```
F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\
├── PaverBD_v27.mdf            7,880 MB   (primary data)
├── PaverBD_v27_log.ldf       14,472 MB   (transaction log)
├── PaverBD_Telemetry.ndf         64 MB   (secondary - telemetry)
├── PaverBD_Analytics.ndf         32 MB   (secondary - analytics)
├── PaverBD_AI.ndf                32 MB   (secondary - schema ai)
└── PaverBD_Archive.ndf           64 MB   (secondary - archive)
                              -------
                              ~22 GB total
```

### Modelos Ollama (8)

- `paverbd-experts:7b-v3.1` (PaverOS especializado)
- `paverbd-experts:7b`
- `paverbd-unified:72b` (modelo 72B análisis complejos)
- `paverbd-vision:11b` (visión industrial)
- `mistral:7b`
- `qwen2.5:72b`
- `qwen2.5-coder:7b` (chat AiPanel - OLLAMA_MODEL principal)
- `llama3.2-vision:latest`

Variable de entorno `OLLAMA_MODELS` ya configurada a `F:\PaverBD\production\ollama\models\`. **Cambia a `F:\PaverOS\GrupoPaver\ai\ollama\models\` tras la migración.**

## Plan Fase B — Ejecución

### B1. Modelos Ollama (~15-20 min)

1. `Stop-Service Ollama` (o `taskkill ollama.exe`)
2. `robocopy F:\PaverBD\production\ollama\models F:\PaverOS\GrupoPaver\ai\ollama\models /MIR /R:3 /W:5 /MT:8`
3. Verificar integridad: comparar `du` o conteo de archivos en ambos lados
4. `setx OLLAMA_MODELS "F:\PaverOS\GrupoPaver\ai\ollama\models" /M` (system-wide)
5. Reload env vars (logoff/logon o usar PowerShell `[Environment]::SetEnvironmentVariable`)
6. `Start-Service Ollama`
7. Smoke: `curl http://127.0.0.1:11434/api/tags` debe listar los 8 modelos
8. Warmup: el endpoint backend `ai_warmup_once` precargará `qwen2.5-coder:7b` y `paverbd-experts:7b`
9. Borrar origen (`F:\PaverBD\production\ollama\`) SOLO tras verificación 100%

### B2. Archivos físicos BD (~5-10 min downtime SQL Server)

**ADVERTENCIA**: la BD estará offline durante el move. Coordinar con el Director si hay procesos críticos.

1. Stop backend (libera conexiones del pool)
2. `mkdir F:\PaverOS\GrupoPaver\core\database\data` (crear destino)
3. SSMS / sqlcmd:
   ```sql
   USE master;
   ALTER DATABASE PaverBD SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
   EXEC sp_detach_db @dbname = N'PaverBD', @skipchecks = 'false';
   ```
4. Mover 6 archivos:
   ```powershell
   Move-Item 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\PaverBD_v27.mdf' 'F:\PaverOS\GrupoPaver\core\database\data\'
   Move-Item 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\PaverBD_v27_log.ldf' 'F:\PaverOS\GrupoPaver\core\database\data\'
   Move-Item 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\PaverBD_Telemetry.ndf' 'F:\PaverOS\GrupoPaver\core\database\data\'
   Move-Item 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\PaverBD_Analytics.ndf' 'F:\PaverOS\GrupoPaver\core\database\data\'
   Move-Item 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\PaverBD_AI.ndf' 'F:\PaverOS\GrupoPaver\core\database\data\'
   Move-Item 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\DATA\PaverBD_Archive.ndf' 'F:\PaverOS\GrupoPaver\core\database\data\'
   ```
5. ATTACH desde nueva ubicación:
   ```sql
   CREATE DATABASE PaverBD ON
       (FILENAME = N'F:\PaverOS\GrupoPaver\core\database\data\PaverBD_v27.mdf'),
       (FILENAME = N'F:\PaverOS\GrupoPaver\core\database\data\PaverBD_v27_log.ldf'),
       (FILENAME = N'F:\PaverOS\GrupoPaver\core\database\data\PaverBD_Telemetry.ndf'),
       (FILENAME = N'F:\PaverOS\GrupoPaver\core\database\data\PaverBD_Analytics.ndf'),
       (FILENAME = N'F:\PaverOS\GrupoPaver\core\database\data\PaverBD_AI.ndf'),
       (FILENAME = N'F:\PaverOS\GrupoPaver\core\database\data\PaverBD_Archive.ndf')
       FOR ATTACH;
   ALTER DATABASE PaverBD SET MULTI_USER;
   ```
6. Smoke: `SELECT COUNT(*) FROM box00_adn.staff WHERE id='006835F4-...'` debe responder
7. Run `EXEC dbo.sp_check_all_invariants` debe seguir 61/61 PASS
8. Start backend
9. Smoke endpoint `/health` debe responder
10. SOLO si todo OK: borrar archivos antiguos (ya no existen físicamente — move los desplaza)

### B3. boot.ps1 unificado

`F:\PaverOS\boot.ps1`:
```powershell
# Arranca todo PaverOS en orden con verificaciones
Write-Host "=== PaverOS boot ==="
# 1. Verificar SQL Server service
$sql = Get-Service -Name 'MSSQLSERVER' -ErrorAction SilentlyContinue
if ($sql.Status -ne 'Running') { Start-Service MSSQLSERVER }
# 2. Verificar Ollama
$ollama = Get-Process ollama -ErrorAction SilentlyContinue
if (-not $ollama) { Start-Process ollama -ArgumentList 'serve' -WindowStyle Hidden }
# 3. Arrancar backend
& F:\PaverOS\restart-backend.ps1
# 4. Arrancar frontend (Vite dev)
Start-Process cmd -ArgumentList '/c cd /d F:\PaverOS\frontend && npm run dev' -WindowStyle Minimized
Write-Host "=== PaverOS up ==="
```

## Fase C — IME placa base (futuro producción)

Cuando salga a producción real, `boot.ps1` verifica la IME (Intel Management Engine) del servidor:

```powershell
$ime = (Get-WmiObject -Class Win32_BaseBoard).SerialNumber
$expected = (Get-Content F:\PaverOS\.machine-id -ErrorAction SilentlyContinue)
if ($ime -ne $expected) { Write-Host "ERROR: hardware no autorizado"; exit 1 }
```

Detalles del ADR de producción quedan fuera del scope de hoy.

## Mini-dictamen Concilio

- 🧠 **Arquitecto BD**: detach/attach es la operación canónica para mover archivos físicos. No hay corrupción si se hace correctamente. **Hacer backup FULL antes** por si acaso.
- 🔐 **CISO**: portabilidad de desarrollo OK; producción requiere ligado hardware (Fase C). Documentar.
- 🧾 **CFO**: ahorro operativo: 1 carpeta = 1 clone = nuevo entorno dev en minutos. ROI alto.
- 📚 **DPO**: las cookies/credenciales del navegador NO son portables (cliente). El `.env` con `JWT_SECRET` SÍ debe migrarse pero NUNCA versionarse.
- 🔬 **QA**: smoke obligatorio post-cada-fase. Si algo falla en Fase B2 (BD), rollback con ATTACH desde ubicación original.
- 🤖 **CIO/IA**: tras mover Ollama, el primer warmup en startup tardará lo de siempre (8s) — luego cache. Funcional.
- 🧑‍💼 **PM**: aprobado, ejecución autónoma Fase B autorizada por Director 2026-05-20.

## Riesgos y mitigaciones

| Riesgo | Probabilidad | Mitigación |
|---|---|---|
| Robocopy Ollama falla (archivos corruptos) | Baja | Hash SHA256 origen vs destino post-move; `/MIR` con `/V` |
| BD detach falla por conexiones abiertas | Media | `ALTER DATABASE ... SET SINGLE_USER WITH ROLLBACK IMMEDIATE` antes |
| Mover archivo BD falla por permisos | Baja | Ejecutar como Administrator |
| BD attach falla (archivo corrupto en move) | Baja-Media | Backup FULL pre-detach; si attach falla → restore from backup |
| Frontend rompe tras restart backend | Baja | Solo dev-mode HMR, hard refresh basta |

## Verificación post-Fase B

```sql
-- B1 verify Ollama models migrated
-- (run from PowerShell):
-- (Get-ChildItem F:\PaverOS\GrupoPaver\ai\ollama\models -Recurse | Measure-Object Length -Sum).Sum / 1GB
-- → debe ser ~59.9 GB

-- B2 verify BD attached desde nueva ubicación
SELECT type_desc, physical_name FROM sys.master_files WHERE database_id = DB_ID('PaverBD');
-- → todos los physical_name deben empezar por 'F:\PaverOS\GrupoPaver\core\database\data\'

EXEC dbo.sp_check_all_invariants;
-- → debe devolver 61/61 PASS o 62/62 (si V392 invariante añadido al SP)
```

## Sign-off

| Rol | Voto | Nota |
|---|---|---|
| Director | ✅ | Mandato explícito 2026-05-20; autorización ejecución Fase A+B |
| Arquitecto BD | ✅ | Procedimiento detach/attach canónico |
| CISO | ✅ | Coherente con seguridad desarrollo; Fase C en producción |
| CFO | ✅ | ROI portabilidad alto |
| DPO | ✅ | Sin exposición datos sensibles |
| QA | ✅ | Smoke tests definidos |
| PM | ✅ | Fase A done, Fase B autorizada autónoma |

## Artefactos

- `F:\PaverOS\GrupoPaver\core\bootstrap\sessions\` (5 archivos copiados Fase A) ✅
- `F:\PaverOS\boot.ps1` (pendiente Fase B3)
- `F:\PaverOS\GrupoPaver\docs\adr\ADR-013-portabilidad-paveros-todo-en-paveros.md` (este doc)
- Migración log: `F:\PaverOS\GrupoPaver\docs\portability\fase-B-execution-2026-05-20.md` (a redactar)
