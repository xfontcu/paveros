# ADR-040 — Singleton Workers via BD Lock para uvicorn Multi-Worker

**Status:** accepted
**Date:** 2026-06-01
**Concilio:** DBA Senior · SW Backend · Arquitecto Enjambre · Director Xavier Fontcuberta
**Migración BD:** V657
**Compliance:** SOC2 CC8.1 (gestión de cambios controlada)

---

## Contexto

PaverOS corre actualmente con `uvicorn --workers 1`. El servidor PAVER-TEC-6 dispone de 16 cores físicos, pero un solo proceso uvicorn solo puede saturar 1 core para lógica Python (GIL). El cuello de botella real en producción no es el cómputo Python sino la latencia I/O a SQL Server, lo que hace que `--workers N` proporcione ganancias reales de throughput sin contención de GIL.

El problema: en `startup_handler` de `main.py` se lanzan **27 workers asyncio** que escriben sobre tablas compartidas:

| Workers con riesgo de duplicación | Tabla/recurso afectado |
|---|---|
| `hash_chain_watchdog` | `nexus.audit_ledger` — hash chain, escrituras secuenciales |
| `embedding_worker` | `ai.embedding_queue` — dequeue + mark processed |
| `audit_anomaly_worker` | `ai.audit_anomalies` — LLM refinement exclusive |
| `event_worker` | `nexus.event_bus` — dequeue events |
| `claude_session_capture` | `ai.conversations`, `ai.messages` |
| `telemetry_aggregator`, `telemetry_inverse` | `ai.telemetry_*` — aggregation windows |
| Todos los demás | Schedulers con lógica "run if not run today" |

Con `--workers 4`, cada proceso arrancaría sus propios 27 workers → **108 instancias** compitiendo, con race conditions en escritura y duplicados en colas.

---

## Decisión

Implementar un **mecanismo de liderazgo singleton en BD** (tabla + 3 stored procedures en `dome_core`) que permite a cada worker asyncio elegir un único proceso líder entre todos los procesos uvicorn. Los procesos no-líderes arrancan en standby y promueven automáticamente si el líder cae dentro del TTL (default 90 s).

La BD es el coordinador de consenso porque:
- Ya es el bus compartido de todos los procesos uvicorn (Windows Auth, air-gapped).
- No requiere infraestructura adicional (Redis, ZooKeeper, etcd — no disponibles en entorno air-gapped).
- Isolation `SERIALIZABLE` + `UPDLOCK` + `HOLDLOCK` garantizan exactamente-un-líder sin race.

---

## Alternativas consideradas

| Alternativa | Motivo de rechazo |
|---|---|
| Redis Redlock | Requiere instancia Redis — no disponible en air-gapped. Añade dep externa. |
| SQL Server Application Locks (`sp_getapplock`) | Advisory, no sobrevive reconexión del pool sin cleanup explícito. Sin heartbeat nativo. |
| ZooKeeper / etcd leader election | Infraestructura pesada incompatible con ADR-025 enjambre air-gapped. |
| Kubernetes leader election | No aplica — Windows Server bare metal, sin orquestador. |
| Mantener `--workers 1` permanentemente | Desperdicia 15 de 16 cores; throughput limitado a ~400 req/s en escenarios I/O-bound. |
| Archivo de lock en disco | No funciona entre procesos en Windows sin restricciones de NTFS; no tiene TTL. |

---

## Implementación

### BD — V657 (`V657_worker_leadership_lock.sql`)

```sql
-- Tabla
dome_core.worker_leadership_lock (
    worker_name  VARCHAR(80)   PK,
    process_id   INT,
    host_name    NVARCHAR(128),
    acquired_at  DATETIME2,
    expires_at   DATETIME2,    -- acquired + TTL
    heartbeat_at DATETIME2,    -- renovado cada TTL/2
    is_active    BIT
)

-- SPs
dome_core.sp_TryAcquireWorkerLock   -- SERIALIZABLE + UPDLOCK + HOLDLOCK
dome_core.sp_HeartbeatWorkerLock    -- renueva expires_at + heartbeat_at
dome_core.sp_ReleaseWorkerLock      -- marca is_active=0 en shutdown limpio
```

Invariante `INV-WORKER-LOCK-STALE`: alerta si hay locks `is_active=1` con `expires_at < NOW()` por más de 5 minutos (proceso muerto sin release). `is_active=0` por defecto hasta primer despliegue multi-worker.

### Python — `backend/app/services/worker_leadership.py`

- `acquire_worker_leadership(worker_name, ttl_seconds=90)` — para `startup_handler`. Devuelve `True/False`. Si adquiere, lanza heartbeat task en background registrado en `_heartbeat_tasks` dict global.
- `release_all_worker_leadership()` — para `shutdown_handler`. Cancela todos los heartbeats y llama `sp_ReleaseWorkerLock` para cada lock adquirido.
- `worker_leadership(worker_name)` — `asynccontextmanager` para tests y uso puntual. Gestiona lock + heartbeat dentro del bloque.

### main.py — 27 workers envueltos

```python
# Patron en startup_handler (los 27 workers):
try:
    if await acquire_worker_leadership("event_worker"):
        t = asyncio.create_task(event_worker_loop(), name="nexus_event_worker")
        _worker_tasks.append(t)
        logger.info("Worker [event_worker] iniciado (lider pid=%d).", os.getpid())
    else:
        logger.info("Worker [event_worker] standby — lider en otro proceso.")
except Exception as e:
    logger.error("Worker [event_worker] no pudo iniciarse: %s", e)

# En shutdown_handler (antes de cerrar pool BD):
await release_all_worker_leadership()
```

**Workers declarados singleton (todos 27):** ninguno se ha identificado como paralelizable de forma segura. Se aplica política conservadora: todos singleton hasta análisis explícito. Ver sección "Paralelización futura" para criterios de excepción.

### service_install.bat — v3

Cambio `--workers 1` → `--workers 4`. Requiere que V657 esté aplicada antes de arrancar el servicio.

---

## Trade-offs

| Trade-off | Valor | Justificación |
|---|---|---|
| TTL por defecto | 90 s | Heartbeat cada 45 s deja margen 2x antes de expirar. Recuperación tras crash en <90 s. |
| Latencia heartbeat | 45 s | Elegido como TTL/2. Para workers críticos (hash_chain_watchdog, audit_anomaly) es aceptable; no hay SLA sub-segundo en background workers. |
| Recuperación tras crash líder | max 90 s | Proceso nuevo intenta `sp_TryAcquireWorkerLock` en startup; si lock expirado, lo reclama inmediatamente. En la práctica ~5-10 s si NSSM reinicia el servicio rápido. |
| Overhead BD por heartbeat | ~27 UPDATE/45s × N procesos = ~108 queries/45s | Negligible en SQL Server. Todas son UPDATE de 1 fila por PK. |
| Comportamiento con `--workers 1` | Idéntico a hoy | 1 proceso → siempre gana todos los locks → todos los workers activos. Sin cambio de comportamiento. |
| Fallo BD en startup | Asume no-leader, no arranca worker | Conservador. Evita workers duplicados ante incertidumbre. BD debe estar disponible para que el sistema funcione de todos modos. |

---

## Paralelización futura

Para declarar un worker como "paralelizable" (no necesita lock), debe cumplir todas:

1. Operación es **idempotente** (ejecutar N veces = resultado igual a 1 vez).
2. No escribe en tablas de cola o cadena (audit_ledger, embedding_queue, etc.).
3. Tiene análisis formal firmado por DBA + SW Backend.
4. Se documenta aquí como excepción con ADR propio o sección de este ADR.

Ningún worker actual cumple los 3 criterios verificados. Revisión planificada en Sprint H4.

---

## Flujo de elección de líder

```
Proceso A startup       Proceso B startup       Proceso C startup
      |                       |                       |
      v                       v                       v
sp_TryAcquire("event_worker") — SERIALIZABLE
      |                       |
  ROW no existe          Espera lock BD
      |                       |
  INSERT → return 1      Lee fila → pid=A, activo, no expirado → return 0
      |                       |                       |
  Lanza task          info "standby"          info "standby"
  Lanza heartbeat         (no task)               (no task)
      |
  Renueva cada 45s
      |
  Proceso A crash
      |
  heartbeat_at deja de renovarse
      |
  90s después: expires_at < NOW()
      |
  Proceso B startup_handler (retry/reinicio)
      v
  sp_TryAcquire: lock expirado → reclaim → return 1
      |
  Lanza task (nuevo líder)
```

---

## Prerrequisitos de despliegue

1. Aplicar migración V657:
   ```
   sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i F:\PaverOS\GrupoPaver\core\database\migrations\V657_worker_leadership_lock.sql
   ```
2. Verificar: `SELECT * FROM dome_core.worker_leadership_lock` — debe devolver 0 filas inicialmente.
3. Ejecutar `service_install.bat` como Administrador.
4. Verificar logs `F:\PaverOS\GrupoPaver\logs\backend-service.out.log`:
   - Exactamente 1 línea "Worker [X] iniciado (lider pid=...)" por worker.
   - 3 líneas "Worker [X] standby" × 27 workers para los 3 procesos no-líderes.
5. Activar `INV-WORKER-LOCK-STALE` en `dbo.business_invariants`:
   ```sql
   UPDATE dbo.business_invariants SET is_active=1 WHERE code='INV-WORKER-LOCK-STALE';
   ```

---

## Referencias

- [[paveros-arquitectura-enjambre-objetivo]] — ADR-025: enjambre Hub-Cajas air-gapped; BD como bus de coordinación inter-proceso.
- [[feedback-arquitectura-serve-produccion-nginx-nssm]] — ADR-039: Nginx → uvicorn 127.0.0.1:8012.
- ADR-011 Pool Watchdog — motivación original de no duplicar workers stateful.
- V657 `F:\PaverOS\GrupoPaver\core\database\migrations\V657_worker_leadership_lock.sql`
- `F:\PaverOS\GrupoPaver\core\backend\app\services\worker_leadership.py`
- `F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install.bat` (v3)
