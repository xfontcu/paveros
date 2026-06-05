---
name: feedback-pool-connection-dedicated-waitfor
description: Workers Python que ejecutan WAITFOR (RECEIVE) Service Broker o cualquier query bloqueante de larga duración DEBEN usar conexión pyodbc dedicada fuera del pool compartido. Si pasan por el pool, monopolizan una conexión durante WAITFOR (20-30s típico), causan pool exhaustion + desincroniza contadores + cascada timeouts en otros workers.
metadata:
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

**Regla**: cualquier worker Python que ejecute consultas SQL Server bloqueantes de larga duración (`WAITFOR RECEIVE`, `WAITFOR DELAY > 5s`, polling continuo con timeouts grandes) DEBE usar `pyodbc.connect()` directo con conexión persistente del worker, NO pasar por el `db.execute_query()` del pool compartido.

**Why**: bug raíz forense mitocondrial 2026-05-28 (Sonnet inventario backend Bug 4 P0):

- `event_worker.py` ejecutaba `WAITFOR (RECEIVE TOP(1) ...), TIMEOUT 20000` vía `db.execute_query()` cada ciclo.
- Cada llamada hacía checkout del pool y mantenía la conexión bloqueada 20s.
- Workers concurrentes (speech, session_capture, embedding) NO podían obtener conexión.
- Contador interno del pool se desincronizaba: `available=0, total=1/80, checkouts=4159, recycled=19` (8h sin recycle real).
- Cascada: speech_worker timeout 15s < pool_checkout 30s → cancelaba checkout → desincronizaba más → log spam.

**El pool watchdog ADR-011 (V394 2026-05-20) mitigó pero no resolvió** porque los WAITFOR son legítimos (no zombies). La solución estructural es separar las queries bloqueantes del pool de queries cortas.

Fix V537/event_worker.py (commit ed15bbe):
```python
_dedicated_broker_conn: Optional[pyodbc.Connection] = None

def _get_broker_conn() -> pyodbc.Connection:
    global _dedicated_broker_conn
    if _dedicated_broker_conn is None:
        _dedicated_broker_conn = pyodbc.connect(settings.get_connection_string(), autocommit=True)
    return _dedicated_broker_conn

def _receive_from_broker() -> int:
    conn = _get_broker_conn()
    cur = conn.cursor()
    cur.execute("WAITFOR (RECEIVE TOP(1)...), TIMEOUT 20000;")
    ...
```

Resultado verificado: pool sano (20/80 vs 1/80 pre-fix) + 0 errores speech_worker en 14 min post-restart.

**How to apply**:

1. **Antes de añadir un worker nuevo** que vaya a hacer queries bloqueantes (WAITFOR/queue polling), preguntarme: *¿esta query puede tardar >5s manteniendo la conexión?* Si sí → conexión dedicada.

2. **Patrón connection dedicada** (replicar de event_worker.py):
   - Variable global `_dedicated_<worker>_conn: Optional[pyodbc.Connection] = None`
   - Función `_get_<worker>_conn()` que crea con `pyodbc.connect(settings.get_connection_string(), autocommit=True)` la primera vez
   - Try/except detecta connection lost → set conn=None → recrear próximo ciclo
   - Cleanup al shutdown (opcional pero recomendado): close si no None

3. **NO usar `db.execute_query()` ni `db.connection()` context manager** para estas queries — eso es el pool compartido.

4. **Alinear timeouts de wait_for**: si la query tiene timeout interno SQL T (ej. WAITFOR 20s), el `asyncio.wait_for(..., timeout=X)` debe tener X > T + buffer (mínimo 5s). El pool_checkout=30s también es timeout — todos los timeouts del worker deben ser > 30s o no pasar por pool.

5. **Workers candidatos** a aplicar este patrón en PaverOS (auditoría 2026-05-28):
   - ✅ event_worker (V537 aplicado)
   - 🟡 evaluar: cualquier futuro worker que use Service Broker `WAITFOR (RECEIVE...)`
   - 🟢 NO necesario: workers de polling rápido (`SELECT TOP 1 ...` <1s) usan pool normalmente

6. **Detección**: si telemetry_aggregator reporta `Pool metrics: available=0, total=1/80, checkouts=NNN, recycled=K` con N/K > 100 → algún worker está leakeando o monopolizando. Inspeccionar logs por workers con timeouts repetidos.

**Origen exacto**: forense Sonnet inventario backend 2026-05-28, audit `F:/PaverOS/audits/2026-05-28-mitocondrial-cierre.md` Bug 4 P0 + commit `ed15bbe`.

Conecta con: [[CONSTITUCION-PAVEROS-OPERATIVA]] (Filtro 6 workers separados), [[session_2026_05_28_marathon_bd_99pct]].
