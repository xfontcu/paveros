# feedback-arquitectura-serve-produccion-nginx-nssm

**Tipo**: feedback permanente
**Slug**: feedback-arquitectura-serve-produccion-nginx-nssm
**Fecha**: 2026-06-01
**Autor**: Experto SW Engineering (Caja 15) + Director

---

## Regla

Produccion PaverOS = **Nginx (HTTPS+HTTP/2) + uvicorn single-worker + NSSM Windows Services + watchdog reparado**.

- Backend: `uvicorn --host 127.0.0.1 --port 8012 --workers 1 --limit-concurrency 1000 --limit-max-requests 10000 --timeout-keep-alive 30 --no-server-header`
- `--workers 1` es OBLIGATORIO hasta implementar ADR-040 (dome_core.worker_leadership_lock), porque los 27 asyncio workers internos no tienen lock distribuido y con N>1 causarian race conditions (hash_chain_watchdog, embedding_queue duplicados, audit_ledger contention).
- Frontend: `npm run build` → `dist/` estatico servido por Nginx. NUNCA `npm run dev` ni Vite en produccion.
- Servicios Windows gestionados por NSSM 2.24 (binario en `F:\PaverOS\GrupoPaver\core\tooling\nssm.exe`).
- Watchdog: `F:\PaverOS\GrupoPaver\core\backend\scripts\maintenance\watchdog.py` via Task Scheduler (`F:\PaverOS\GrupoPaver\core\tooling\ops\start-watchdog.ps1`). Comprueba servicios Windows, NO procesos detached.
- boot.ps1 es idempotente: si servicios instalados → Start-Service; si NO → emite instruccion para Director.

## Why

**Incidente 2026-05-28 02:44** — watchdog.ps1 se congelo porque:
1. Monitorizaba puertos via `Invoke-WebRequest`. El backend devolvio HTTP 404 en `/health` (bug de ruta, no ausencia del proceso).
2. El watchdog interpreto 404 como DOWN e inicio backoff exponencial.
3. Tras 5 fallos consecutivos entro en rama `backoff > 3 → no reiniciar` quedando inactivo indefinidamente.
4. El proceso uvicorn era detached (Start-Process) sin supervisor real; al caer no tenia mecanismo de resurrection.

## How to apply

1. NUNCA arrancar `python -m uvicorn` directamente en produccion. Usar siempre `sc start PaverOS-Backend` o `Start-Service PaverOS-Backend`.
2. NUNCA arrancar `npm run dev` en produccion. El frontend es estatico en `dist/`.
3. Para instalar servicios (requiere Admin): `F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install.bat`
4. Para arrancar el sistema: `F:\PaverOS\boot.ps1`
5. Para smoke LAN desde cualquier maquina: `F:\PaverOS\GrupoPaver\core\tooling\smoke_lan.ps1`
6. Watchdog va en Task Scheduler (trigger AtStartup + restart 99x):
   - Programa: `powershell.exe -ExecutionPolicy Bypass -NonInteractive -File "F:\PaverOS\GrupoPaver\core\tooling\ops\start-watchdog.ps1"`
7. ADR-040 (pendiente): implementar `dome_core.worker_leadership_lock` (`sp_TryAcquireLock` SQL Server) para habilitar `--workers 4` y aprovechar los 16 cores fisicos del CPU.

## Archivos clave

- `F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install.bat` — instala PaverOS-Backend como NSSM service
- `F:\PaverOS\GrupoPaver\core\backend\scripts\maintenance\watchdog.py` — watchdog reparado (v2)
- `F:\PaverOS\GrupoPaver\core\tooling\ops\start-watchdog.ps1` — wrapper Task Scheduler
- `F:\PaverOS\GrupoPaver\core\tooling\smoke_lan.ps1` — smoke checks LAN
- `F:\PaverOS\boot.ps1` — arranque produccion v3
- `F:\PaverOS\GrupoPaver\core\tooling\nssm.exe` — NSSM 2.24 win64
