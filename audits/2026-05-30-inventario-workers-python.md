# Inventario Workers Python PaverOS — 2026-05-30

**Total**: 19 workers asyncio activos
**Total ficheros workers**: 19 (excluye `_diag.py` y `__init__.py`)
**Documento operativo PGO** para Director + siguientes desarrolladores.

---

## Tabla resumen

| # | Worker | Archivo | Poll | Cumplimiento | Estado |
|---|---|---|---|---|---|
| 1 | Event Worker (NATS) | `event_worker.py` | continuo | ADR-005/ADR-011 | activo |
| 2 | Telemetry Aggregator | `telemetry_aggregator.py` | 30s | ADR-016 SSE | activo |
| 3 | VISI Watcher | `visi_watcher.py` | 5s | VISI 2025.2 | activo |
| 4 | Geometry Watcher | `geometry_watcher.py` | 30s | VISI + STL | activo |
| 5 | Reminder Worker | `reminder_worker.py` | 1h | knowledge.action_items | activo |
| 6 | Health Monitor | `health_monitor.py` | 30s | observabilidad | activo |
| 7 | Pool Watchdog | `pool_watchdog.py` | 60s | ADR-011 leak detection | activo |
| 8 | AI Warmup | `ai_warmup.py` | startup (1x) | ADR-012 precarga Ollama | one-shot |
| 9 | Embedding Worker | `embedding_worker.py` | 60s | paverbd-experts:7b vectores 3584-dim | activo |
| 10 | Predictions Worker | `predictions_worker.py` | 60s | ai.prediction_queue + Ollama | activo |
| 11 | Audit Anomaly Worker | `audit_anomaly_worker.py` | 5m | V443 LLM refinement | activo |
| 12 | Concilio Worker | `concilio_worker.py` | demand | V452 Concilio 9 expertos | activo |
| 13 | Speech Worker | `speech_worker.py` | demand | V501 Piper TTS BD habla | activo |
| 14 | VISI Trigger Worker | `visi_trigger_worker.py` | 5s | V510 hotkey VBA trigger | activo |
| 15 | Claude Session Capture | `claude_session_capture.py` | 30s | V512 corpus training futuro | activo |
| 16 | **EPI Expiry Notifier** | `epi_expiry_notifier.py` | 24h | ISO 45001 §8.1.2 + STN-21 + V594 | **nuevo 2026-05-30** |
| 17 | **Calibration Scheduler** | `calibration_scheduler.py` | 24h | ISO 17025 §6.4 + IATF 16949 §7.1.5 + V593 | **nuevo 2026-05-30** |
| 18 | **BCP Health Monitor** | `bcp_health_monitor.py` | 12h | ISO 22301 §8.4 + V590 | **nuevo 2026-05-30** |
| 19 | **Hash Chain Watchdog** | `hash_chain_watchdog.py` | 6h | SOC2 CC7.2 + ISO 27001 A.12.4 + V580/V585/V586 | **nuevo 2026-05-30** |

---

## Workers nuevos esta sesión 2026-05-30

### Worker 16 — EPI Expiry Notifier

**Propósito**: alerta proactiva caducidad EPI (Equipo Protección Individual).

**Lectura**: `safety.v_epi_expiry_alerts` (vista V594).

**Acciones**:
- `EXPIRED` → P0 action_item asignado supervisor PRL
- `EXPIRES_7D` → P1
- `EXPIRES_30D` → P2
- `NO_EXPIRY_SET` → P3 revisar configuración

**Cumplimiento normativo**:
- ISO 45001 §8.1.2 — gestión EPI con trazabilidad
- Reglamento UE 2016/425 — vigencia EPI cat II/III
- STN-21 — trazabilidad batch_number + en_norm

**Tests**: 4/4 PASS (`test_analytics_workers.py::TestEpiExpiryNotifier`)

### Worker 17 — Calibration Scheduler

**Propósito**: detectar instrumentos con calibración vencida/próxima.

**Lectura**: `quality.v_calibration_status` (vista V593).

**Acciones**:
- `OVERDUE` → P0 + marca `available_for_production = 0` instrumento
- `DUE_7D` → P1
- `DUE_30D` / `NEVER_CALIBRATED` → P2
- `INTERVAL_UNDEFINED` → P3

**Asignación**: lookup dept `METROLOGY` security_level más alto.

**Cumplimiento**:
- ISO 17025 §6.4 — instrumentos calibrados trazables a patrones
- IATF 16949 §7.1.5 — control medios de medición
- MSA Reference Manual 4th Ed. — Gauge R&R verdict registrado

**Tests**: 3/3 PASS (`test_analytics_workers.py::TestCalibrationScheduler`)

### Worker 18 — BCP Health Monitor

**Propósito**: detectar componentes críticos (wear_class A/B) bajo umbral stock.

**Lectura**: `engineering.v_bcp_critical_components` (vista V590).

**Algoritmo umbral**:
```
threshold = max(min_stock_level, lead_time_days × daily_consumption_12m × 1.5)
```

**Acciones**:
- `CRITICAL` (wear A + lead >30d) → P0
- `HIGH` (wear A + lead >14d) → P1
- `MEDIUM` → P2
- Asignación: dept `PURCHASING` security_level más alto

**Cumplimiento**:
- ISO 22301 §8.4 — Business Continuity Plan operativo
- IATF 16949 §6.1.2.3 — análisis riesgos cadena suministro
- Kraljic Matrix alineado V595

**Tests**: 4/4 PASS (`test_analytics_workers.py::TestBcpHealthMonitor`)

### Worker 19 — Hash Chain Watchdog (CRITICAL)

**Propósito**: integridad inmutable `dbo.audit_ledger` (cumplimiento auditoría).

**3 verificaciones**:
- **V1 NULL hashes**: filas con `current_hash IS NULL` en ventana 24h
- **V2 Chain breaks**: `previous_hash != LAG(current_hash)` over `audit_id`
- **V3 Hash mismatches**: SHA256 recalculado ≠ stored (muestra random 50)

**Acciones**:
- Cualquier violación → action_item **P0 CRITICAL** assigned Director L7
- NO repara automáticamente (cero parches: Director investiga + decide)
- Deduplicación: no duplica si ya hay action_item abierto mismo check_code

**Cumplimiento**:
- SOC2 CC7.2 — system monitoring of changes/anomalies
- ISO 27001 A.12.4 — logging and monitoring integrity
- GDPR Art. 5.1.f — integrity of processing

**ENVs**:
- `HASH_CHAIN_POLL_INTERVAL=21600` (6h default)
- `HASH_CHAIN_LOOKBACK_HOURS=24`

**Tests**: 4/4 PASS (`test_hash_chain_watchdog.py`)

---

## Gestión y observabilidad

### Inicio/parada
Todos los workers se inician en `app/main.py` startup_handler() con `WORKERS_ENABLED=true`.
Cancelación graceful en `shutdown_handler()`.

### Logs
- Estándar: `app.logger.workers.<worker_name>`
- Sin `str(e)` leakage (SEC-F1-03 compliance) — solo `logger.exception(...)` interno
- Métricas Grafana ADR-032

### Conexiones BD
- Workers que usan `WAITFOR DELAY` (event_worker) → conexión pyodbc dedicada (no pool) — ver [[feedback-pool-connection-dedicated-waitfor]]
- Resto → pool compartido vía `db.execute_query()`

### Backoff exponencial
Todos los workers nuevos implementan:
```python
MIN_BACKOFF = 60.0
MAX_BACKOFF = 900.0 o 1800.0
```
Tras error: `await asyncio.sleep(backoff); backoff = min(backoff * 2, MAX_BACKOFF)`.

### Healthcheck
`GET /api/v1/workers/health` retorna estado de los 19 workers.

---

## Próximos workers candidatos (no implementados aún)

Tareas Concilio NM/SEC pendientes futuras:

- **Federated learning aggregator** (ADR-036) — recibe weights de cajas, agrega, redistribuye
- **IoC propagator** (ADR-036) — distribuye threat intel cross-caja
- **PCF carbon batch** — calcula huella carbono semanal (ISO 14067 ADR-032)
- **Drill scheduler** — orquesta DR drill mensual (ADR-027/ADR-033)
- **Cosign rotation monitor** — alerta cert TDE próximo expiración (ADR-021/ADR-031)

---

## Cumplimiento check_invariants.py

Cada vista consumida por workers nuevos tiene invariante BD asociada (V598 pendiente apply):
- INV-EPI-EXPIRY-VIEW-OPS (Worker 16)
- INV-CALIBRATION-VIEW-OPS (Worker 17)
- INV-BCP-CRITICAL-VIEW-OPS (Worker 18)
- Audit_ledger integrity ya cubierto por INV-AUDIT-HASH-CHAIN existente (Worker 19 complementa)

---

## Referencias

- ADR-011 Pool watchdog event_worker leak
- ADR-012 AI warmup precarga Ollama
- ADR-016 Realtime semafórico SSE
- ADR-027 RTO/RPO Hub HA + BCP ISO 22301
- ADR-030 Hub Sync Service interno HA
- ADR-032 Métricas BD Grafana + Prometheus + Loki
- ADR-036 Mesh + Federated Learning + IoC
- [[feedback-pool-connection-dedicated-waitfor]]
