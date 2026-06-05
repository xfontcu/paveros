# Integración maintenance_scheduler en main.py — Diff post-recovery

**Generado**: 2026-06-03 — Sonnet WW + Opus
**Aplicar**: tras V712 APPLY OK + recovery 823 confirmado
**Patrón espejo**: stt_worker integration (V710)

---

## Diff 1: Import line ~45 (junto a otros worker imports)

```python
# Buscar línea similar a:
from app.workers.stt_worker import stt_worker_loop                       # V710 BD escucha faster-whisper 2026-06-03

# Añadir DESPUÉS:
from app.workers.maintenance_scheduler import maintenance_scheduler_loop  # V712 BD Programa Mantenimiento 2026-06-03
```

---

## Diff 2: Worker registration en startup_event (~línea 460+, tras stt_worker)

Buscar bloque stt_worker (en main.py ~líneas 460-472) que tiene este shape:

```python
        # Worker 13b: STT Worker faster-whisper (V710, 2026-06-03) — ADR-040 singleton
        # ...
        try:
            if await acquire_worker_leadership("stt_worker"):
                t = asyncio.create_task(stt_worker_loop(), name="stt_worker")
                _worker_tasks.append(t)
                logger.info("Worker [stt_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [stt_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [stt_worker] no pudo iniciarse: %s", e)
```

Añadir DESPUÉS (bloque worker 13c):

```python
        # Worker 13c: Maintenance Scheduler (V712, T73, 2026-06-03) — ADR-040 + ADR-046
        # Ejecuta sp_maint_{daily,weekly,monthly,quarterly,annual} según horario.
        # Spec: F:\PaverOS\Manteniment\PROGRAMA_MANTENIMIENTO_PAVEROS.md
        # 5 INVs INV-MAINT-{DAILY|WEEKLY|MONTHLY|QUARTERLY|ANNUAL}-RECENT.
        try:
            if await acquire_worker_leadership("maintenance_scheduler"):
                t = asyncio.create_task(maintenance_scheduler_loop(), name="maintenance_scheduler")
                _worker_tasks.append(t)
                logger.info("Worker [maintenance_scheduler] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [maintenance_scheduler] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [maintenance_scheduler] no pudo iniciarse: %s", e)
```

---

## Diff 3: known_workers set (~línea 1076)

Buscar:

```python
        EXPECTED_WORKERS = {  # health_monitor cross-process check
            ...
            "speech_worker", "stt_worker", "visi_trigger_worker", ...
```

Añadir `"maintenance_scheduler"` al set. Posicion natural: tras "stt_worker".

```python
            "speech_worker", "stt_worker", "maintenance_scheduler", "visi_trigger_worker", ...
```

---

## Diff 4: Routes registration en `api/routes/__init__.py`

Buscar línea import line:

```python
from . import auth, dies, components, ..., stt
```

Añadir `maintenance`:

```python
from . import auth, dies, components, ..., stt, maintenance
```

Y en `__all__` list añadir `"maintenance"`.

---

## Verificación post-integración

```powershell
# 1. py_compile
F:\PaverOS\GrupoPaver\core\backend\.venv\Scripts\python.exe -m py_compile F:\PaverOS\GrupoPaver\core\backend\app\main.py

# 2. Import test
cd F:\PaverOS\GrupoPaver\core\backend
.venv\Scripts\python.exe -c "from app.main import app; print('OK app+maintenance')"

# 3. Restart backend
Restart-Service PaverOS-Backend -Force
Start-Sleep -Seconds 90

# 4. Verify worker registered
sqlcmd -S localhost -d PaverBD -E -Q "SELECT worker_name, process_id, heartbeat_at FROM dome_core.worker_leadership_lock WHERE worker_name = 'maintenance_scheduler'"
# Debe devolver 1 fila con heartbeat_at reciente

# 5. Verify routes
Invoke-WebRequest http://127.0.0.1:8012/api/v1/maintenance/history -UseBasicParsing
# Espera 401 (sin token) NO 404

# 6. INV verify
python F:\PaverOS\GrupoPaver\core\backend\scripts\invariants\verify_all_invariants.py
# Espera: 234 INVs (229 + 5 nuevas)
# Las 5 INV-MAINT-*-RECENT FAILan hasta primera ejecución worker (esperado las primeras 26h+)
```

---

## Pre-condiciones

- ✅ V712 SQL APPLIED (idempotente, safe en re-run)
- ✅ SQL Server up + PaverBD accesible
- ✅ dome_core.worker_leadership_lock existe (ADR-040)
- ✅ acquire_worker_leadership helper disponible en app.services.worker_leadership

## Post-condiciones

- ✅ Worker `maintenance_scheduler` corriendo + heartbeat
- ✅ 4 endpoints REST `/api/v1/maintenance/*` operativos
- ✅ 5 INVs registradas (FAIL inicialmente, PASS post primera ejecución worker)
- ⏳ Esperar primera ejecución diaria 03:00 → INV-MAINT-DAILY-RECENT PASS

## Roadmap V713-V717 (implementación real subroutines)

Cuando Director quiera implementación REAL (no stubs):
- V713 D1-D10 daily: REORGANIZE INDEX, UPDATE STATISTICS, DBCC PHYSICAL_ONLY, ...
- V714 W1-W10 weekly: DBCC FULL, REBUILD INDEX, RESTORE VERIFYONLY, ...
- V715 M1-M10 monthly: Iron Mountain trigger, Compliance dossier, ...
- V716 Q1-Q7 quarterly: DR drill, Pentest, ...
- V717 A1-A10 annual: Cert rotation, IATF audit, ...

Cada migración añade nuevas SPs nested + UPDATEs los main SPs para llamarlas.

---

**Status**: Diff redactado. Pendiente recovery + apply V712.
