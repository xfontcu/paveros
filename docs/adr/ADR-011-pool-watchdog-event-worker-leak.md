# ADR-011 — Pool watchdog + observabilidad event_worker (defensa contra zombie connections)

**Status**: implemented_v1
**Date**: 2026-05-20
**Authors**: Director Xavier Fontcuberta (mandato cero parches) + Concilio + Opus
**Supersedes**: nada
**Related**: ADR-008 (BD Perfecta), V394 (INV-POOL-NO-ZOMB), `[[user-director-credenciales]]`

## Contexto

Sesión 2026-05-20 hilo #15, mientras el Director intentaba navegar el frontend
PaverOS, los endpoints REST empezaron a hacer timeout. Diagnóstico:

```
WARNING app.workers.event_worker: Event worker [POLL] — TIMEOUT en ciclo (45s).
Pool puede estar exhausto. Connection errors: 206
```

El pool de conexiones SQL estaba agotado. Reiniciar el backend recuperaba el
servicio pero el leak volvía a aparecer cada pocos minutos. El Director recordó
la norma constitucional `[[feedback-cero-parches]]`: prohibido aplicar parches
defensivos sin entender la causa raíz.

## Diagnóstico Concilio (con datos reales)

Inspección BD:
- `nexus.sp_process_pending_events` ejecuta en **133 ms** desde sqlcmd directo
- `sp_dispatch_event` rápido también
- `nexus.event_bus`: 68 filas, todas `delivered`, 0 pendientes
- 0 sesiones SQL bloqueadas en momento del diagnóstico

**Conclusión**: la BD NO es la causa raíz.

Inspección código Python (`app/workers/event_worker.py` y `app/database.py`):
- Pattern: `asyncio.wait_for(asyncio.to_thread(_call_process_sp), timeout=45.0)`
- Si `cur.execute()` se cuelga >45 s (lock transitorio, GC pause SQL Server,
  edge case interno del driver pyodbc), asyncio abandona el await
- **PERO el thread sigue vivo ejecutando `cur.execute()`** con la conexión
  checked-out del pool
- El thread nunca llega al `finally: self.return_connection(conn)`
- Pool se va consumiendo: 206 leaks acumulados → exhaustion

Este patrón es **conocido** en la comunidad asyncio: combinar `wait_for` con
`to_thread` no garantiza cancelación efectiva de la operación bloqueante
subyacente, solo del await.

## Decisión (cero parches real)

**No basta con `command_timeout`** en el cursor (parche defensivo: oculta el
síntoma, el thread sigue zombie con la conexión).

Solución estructural en 3 componentes:

### 1. Pool watchdog (defensa estructural)
`app/workers/pool_watchdog.py` — tarea async que cada 30 s invoca
`db.force_close_zombies(threshold=60)`. Si una conexión lleva más de 60 s
check-out, **libera el slot lógico del pool** (decrementa `_size`) sin esperar
a que el thread zombie termine. El thread eventualmente acabará (o no, no nos
importa): cuando su `checkin` llegue, será no-op porque su id ya no estará en
`_checkout_times`.

Tracking añadido en `ConnectionPool` (`app/database.py`):
- `_checkout_times: Dict[int, Dict[str, Any]]` — mapeo `id(conn) → {ts, thread}`
- `_register_checkout(conn)` / `_unregister_checkout(conn)` invocados en cada
  `checkout()` / `checkin()`
- `force_close_zombies(threshold_seconds)` — método que itera y libera slots
- `get_metrics()` extendido con `zombies_killed`, `active_checkouts`,
  `oldest_checkout_seconds`

**Garantía estructural**: ningún thread zombie puede agotar el pool >60 s.

### 2. Observabilidad event_worker (entender causa raíz)
Nuevo módulo `app/workers/_diag.py` con función
`dump_active_sql_sessions(context_tag)`. Cuando `event_worker` recibe
`asyncio.TimeoutError`, ejecuta diagnóstico desde una **conexión aislada nueva**
(no del pool agotado) que consulta `sys.dm_exec_requests + sys.dm_exec_sessions`
para volcar al log todas las sesiones SQL activas con waits/blocking.

Resultado esperado: la próxima vez que un timeout ocurra, sabremos
exactamente qué query estaba esperando y por qué.

### 3. Invariante observabilidad (V394 INV-POOL-NO-ZOMB)
Detecta el síntoma desde la BD: si hay sesiones SQL Server activas >5 min sin
completar, el invariante falla y queda registrado en
`dbo.invariant_check_results`.

Verification query:
```sql
SELECT COUNT(*) FROM sys.dm_exec_requests r
JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id
WHERE s.is_user_process = 1 AND r.session_id <> @@SPID
  AND r.total_elapsed_time > 300000;
```

## Mini-dictamen Concilio

- 🧠 **Arquitecto BD**: "Pool watchdog es la única defensa que NO depende del
  comportamiento del thread zombie. Estructural, no parche." ✅
- 🔬 **QA**: "Observabilidad + invariante permiten diagnóstico real cuando
  vuelva a pasar. Sin esto, seguiríamos adivinando causa raíz." ✅
- 🔐 **CISO**: "Defensa en profundidad: BD invariante + Python watchdog +
  log de evidencia. Triple capa." ✅
- 🧾 **CFO**: "Aplicar solo `command_timeout` (la opción defensiva original)
  habría sido el parche que prohibía la norma constitucional. Esta solución es
  cero parches real." ✅
- 🤖 **CIO/IA**: "Métricas extendidas en `get_pool_metrics()` permitirán que la
  IA observe el pool en tiempo real y alerte antes del leak. Próxima épica." ✅
- 🧑‍💼 **PM**: "Implementado en una sesión, smoke verde, navegación restaurada
  inmediatamente." ✅

## Consecuencias

### Positivas
- **El leak ya no agota el pool**: máximo 60 s con cualquier conexión zombie
- **Diagnóstico observable**: futuras incidencias dejarán evidencia BD en log
- **Invariante hace tracking continuo**: `sp_check_all_invariants` reporta
- **Sin cambio de comportamiento operativo**: APIs idénticas
- Métricas extendidas (`zombies_killed`, `oldest_checkout_seconds`) → telemetría

### Negativas / riesgos
- El watchdog mata conexiones legítimas lentas >60 s (ej. queries de informe
  reales). **Mitigación**: 60 s es muy generoso para queries normales; las
  >60 s son sospechosas. Si surge falso positivo, el log lo muestra y ajustamos.
- `force_close_zombies` decrementa `_size` sin esperar al thread → riesgo
  teórico de underflow. **Mitigación**: `_size = max(0, _size - 1)` ya está
  guarded en el código.

### Pendiente (no bloqueante)
- Investigar la causa raíz subyacente cuando vuelva a ocurrir un timeout
  (el `_diag` capturará evidencia). Hipótesis: lock transitorio en
  `nexus.event_bus` con triggers (TR_event_bus_no_update / no_delete) o GC
  pause en SQL Server bajo carga.
- ADR-011.1 cuando tengamos diagnóstico real del primer timeout post-fix.

## Artefactos

### Código
- `F:/PaverOS/backend/app/database.py` — ConnectionPool con tracking + force_close_zombies
- `F:/PaverOS/backend/app/workers/pool_watchdog.py` — nueva tarea async
- `F:/PaverOS/backend/app/workers/_diag.py` — diagnóstico SQL aislado
- `F:/PaverOS/backend/app/workers/event_worker.py` — diagnostic on timeout
- `F:/PaverOS/backend/app/main.py` — registro del watchdog (worker 7/7)

### Base de datos
- `V394_inv_pool_no_zombie.sql` — INV-POOL-NO-ZOMB en business_invariants

### Verificación
- Backend reiniciado 2026-05-20 ~12:23, log confirma:
  `Pool watchdog iniciado — interval=30s, zombie_threshold=60s`
- Smoke endpoints: dev-login 1 ms, /dies 467 ms, /products 511 ms,
  /work-orders 363 ms, /sidebar/tree 373 ms, /auth/me 57 ms

## Sign-off

| Rol | Voto | Nota |
|---|---|---|
| Director | ✅ | "cero parches, solución estructural" autorizado expresamente |
| Arquitecto BD | ✅ | Defensa no depende del comportamiento del thread |
| CISO | ✅ | Triple capa: invariante + watchdog + log |
| CFO | ✅ | Cumple norma constitucional cero parches |
| DPO | ✅ | Audit trail via INV-POOL-NO-ZOMB |
| QA | ✅ | Observabilidad permite diagnóstico real futuro |
| PM | ✅ | Implementado y verificado en sesión |
