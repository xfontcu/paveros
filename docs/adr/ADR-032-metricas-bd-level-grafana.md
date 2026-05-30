# ADR-032 — Métricas BD-Level Grafana + Prometheus

- **Status:** `accepted`
- **Fecha:** 2026-05-30
- **Autor:** Opus 4.7 (Concilio Bloque C Experto 31 DBA + 32 DevOps + 11 IT Director)
- **Bibliografía**: Informe externo 2026-05-29 (Observabilidad 4/10 real) · ADR-030 Hub Sync · `concilio-46-expertos-enjambre.md`

---

## Contexto

Informe externo 2026-05-29 reclamaba observabilidad 6/10 PaverOS asumiendo Prom+Grafana+ELK desplegados. Mi análisis 2026-05-29 corrigió: NO están desplegados aún, realidad 4/10.

Concilio Bloque C 2026-05-29 Experto 31 DBA detectó gaps faltantes:
1. Slow query log (>500ms)
2. Lock contention monitoring (DEADLOCK_PRIORITY, WAITFOR)
3. Index fragmentation alerting (auto-rebuild >30%)
4. Connection pool saturation alerts
5. AG replication lag (Hub HA + cajas H4+)
6. Query Store insights cross-temporal

Sin esto: no detectamos degradación performance hasta que el Director se queja.

---

## Decisión — Stack observabilidad PaverOS

### Componentes

```
┌─────────────────────────────────────────────────────────┐
│  Prometheus (scraper + TSDB local)                       │
│  ├─ Scrape :8012/metrics (FastAPI app metrics)           │
│  ├─ Scrape :1433/sql_exporter (SQL Server custom)        │
│  ├─ Scrape :9100/node_exporter (host metrics)            │
│  └─ Retención: 90 días local + S3 backup mensual         │
└──────────────────┬──────────────────────────────────────┘
                   │
┌──────────────────▼──────────────────────────────────────┐
│  Grafana (dashboards)                                    │
│  ├─ Dashboard 1: BD Health (queries, locks, fragmentation)│
│  ├─ Dashboard 2: API Performance (latency p50/p95/p99)   │
│  ├─ Dashboard 3: AI Telemetry (inferencias/kWh, cache hit)│
│  ├─ Dashboard 4: Enjambre Cluster (16 cajas + Hub HA)    │
│  └─ Alerting: 24 reglas críticas con Slack/Email/SMS     │
└──────────────────┬──────────────────────────────────────┘
                   │
┌──────────────────▼──────────────────────────────────────┐
│  ELK ALTERNATIVA (Loki + Promtail, más ligero)           │
│  ├─ Logs estructurados JSON desde paverbd.log            │
│  ├─ Búsqueda full-text último 30 días                    │
│  └─ Correlación logs ↔ métricas Grafana                  │
└─────────────────────────────────────────────────────────┘
```

### Decisión Loki vs Elasticsearch

| Aspecto | ELK (Elasticsearch+Logstash+Kibana) | Loki+Promtail |
|---------|--------------------------------------|----------------|
| RAM mínima | 8 GB | 1 GB |
| Storage | 100GB/mes alto detalle | 10GB/mes etiquetado |
| Integración Grafana | Externa | Nativa |
| Coste | Alto | Bajo |
| **Decisión PaverOS** | descartado | **✅ adoptado** (alineado air-gap: footprint ligero por caja) |

### Métricas BD críticas (sql_exporter)

```yaml
# config/sql_exporter.yaml
queries:
  - name: paverbd_slow_queries_count
    query: |
      SELECT COUNT(*) AS slow_queries_5min
      FROM sys.dm_exec_query_stats
      WHERE last_execution_time > DATEADD(MINUTE, -5, SYSDATETIME())
        AND last_elapsed_time > 500000  -- 500ms
    interval: 60s

  - name: paverbd_lock_waits
    query: |
      SELECT wait_type, SUM(waiting_tasks_count) AS waiting
      FROM sys.dm_os_wait_stats
      WHERE wait_type IN ('LCK_M_S','LCK_M_X','LCK_M_IS','LCK_M_IX','LCK_M_U','PAGELATCH_*')
      GROUP BY wait_type
    interval: 30s

  - name: paverbd_index_fragmentation
    query: |
      SELECT
          OBJECT_SCHEMA_NAME(ips.object_id) + '.' + OBJECT_NAME(ips.object_id) AS table_name,
          si.name AS index_name,
          ips.avg_fragmentation_in_percent
      FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
      INNER JOIN sys.indexes si ON si.object_id = ips.object_id AND si.index_id = ips.index_id
      WHERE ips.avg_fragmentation_in_percent > 10 AND ips.page_count > 1000
    interval: 1h

  - name: paverbd_ag_replication_lag
    query: |
      SELECT
          ar.replica_server_name,
          drs.synchronization_health_desc,
          drs.log_send_queue_size,
          drs.redo_queue_size,
          DATEDIFF(SECOND, drs.last_commit_time, SYSDATETIME()) AS lag_seconds
      FROM sys.dm_hadr_database_replica_states drs
      INNER JOIN sys.availability_replicas ar ON ar.replica_id = drs.replica_id
      WHERE drs.is_primary_replica = 0
    interval: 10s

  - name: paverbd_connection_pool_usage
    query: |
      SELECT
          COUNT(*) AS total_connections,
          SUM(CASE WHEN status='running' THEN 1 ELSE 0 END) AS active,
          SUM(CASE WHEN status='sleeping' THEN 1 ELSE 0 END) AS idle
      FROM sys.dm_exec_sessions
      WHERE is_user_process = 1
    interval: 30s
```

### Alertas críticas Grafana

| # | Alerta | Umbral | Severidad | Notificación |
|---|--------|--------|-----------|--------------|
| 1 | Slow queries >500ms | >10/min | 🟡 warning | Slack #devops |
| 2 | Lock contention LCK_M_X | >5 simultáneos | 🟠 high | Slack + Email Director |
| 3 | Index fragmentation >30% | cualquier índice >1K páginas | 🟡 warning | Auto-rebuild scheduled |
| 4 | AG replication lag >60s | en caja específica | 🟠 high | Slack + dashboard alert |
| 5 | AG synchronization_health 'NOT_HEALTHY' | inmediato | 🔴 critical | SMS Director (GSM gateway ADR-026) |
| 6 | Connection pool >80% saturación | >56/70 conexiones | 🟠 high | Slack #devops |
| 7 | Connection pool >95% | inmediato | 🔴 critical | SMS Director |
| 8 | Disk space data files <10% | inmediato | 🔴 critical | SMS Director |
| 9 | Backup AES-256 V529 fail | inmediato | 🔴 critical | SMS + Slack |
| 10 | TDE certificate expiry <90d | semanal | 🟠 high | Email Director (2076-01-01 hoy lejos) |
| 11 | Hub Sync NATS broker down | inmediato | 🔴 critical | SMS Director |
| 12 | Hub Secondary failover triggered | inmediato | 🔴 critical | SMS Director + audit |
| 13 | Caja replication_lag > 5min | inmediato | 🟠 high | Slack + degraded badge UI |
| 14 | Caja heartbeat missing >2min | inmediato | 🟠 high | Slack |
| 15 | API p95 latency >2s | sostenido 5min | 🟡 warning | Slack #devops |
| 16 | API p99 latency >5s | sostenido 5min | 🟠 high | Slack + email |
| 17 | API 5XX error rate >1% | rolling 5min | 🟠 high | Slack |
| 18 | API 4XX error rate >10% | rolling 5min | 🟡 warning | Slack |
| 19 | AI model_version mismatch entre cajas | inmediato | 🟠 high | Slack |
| 20 | AI cache LRU hit rate <60% | rolling 1h | 🟡 warning | Slack #ai |
| 21 | AI inference latency p95 >10s | rolling 5min | 🟡 warning | Slack |
| 22 | Audit chain hash break | inmediato | 🔴 critical | SMS Director + auto-disable trigger |
| 23 | RLS leakage detected (canary query) | inmediato | 🔴 critical | SMS Director + lockdown |
| 24 | BCP drill failed (mensual lunes 02 AM) | post-drill | 🟠 high | Email Director + Concilio Hardware |

### Dashboards Grafana

**Dashboard 1 - BD Health** (target DBA):
- Slow queries timeline + heatmap
- Lock contention by wait_type
- Index fragmentation por tabla (top 20)
- Connection pool utilization
- DBCC CHECKDB last run + verdict
- Backup status (V529 chain unbroken)

**Dashboard 2 - API Performance** (target DevOps):
- Latency p50/p95/p99 por endpoint
- Throughput req/s por ruta
- Error rate (4XX, 5XX)
- Endpoint top-10 lentos

**Dashboard 3 - AI Telemetry** (target IA Local):
- Inferencias/min total
- Inferencias/kWh (ISO 14067 KPI)
- Cache LRU O6 hit rate
- Model version distribution cross-cajas
- Latency inference p95

**Dashboard 4 - Enjambre Cluster** (target Director):
- 16 cajas + Hub HA status verde/amarillo/rojo
- AG replication lag heatmap
- NATS broker queue depth
- Schema version por caja
- Drill mensual RTO/RPO measured

---

## Consecuencias

### Positivas
1. **Observabilidad 9/10** (vs 4/10 actual): closes informe externo gap
2. **Detección proactiva**: alertas antes que Director note degradación
3. **DBA decisions data-driven**: rebuild índices, particionado, etc.
4. **Drill BCP measurable**: RTO real vs SLA 60min
5. **Air-gap friendly**: stack todo dentro perimetro (Prom+Loki+Grafana)
6. **PGO**: siguiente DBA ve métricas inmediatamente sin onboarding

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Hardware Prometheus+Grafana+Loki = ~4GB RAM + 100GB disk | Acomodable en Hub primary (sobra hardware ADR-025) |
| Curva aprendizaje Grafana | Templates importables + docs operario |
| Alertas overload (24 reglas) | Severidad escalonada + horarios silencio (Director recibe SMS solo críticos) |
| 90 días retención Prometheus | Backup mensual a S3 (air-gap compatible vía sneakernet si necesario) |

---

## Plan implementación

### H2 (instalación)
1. ✅ ADR-032 (este archivo)
2. Docker compose Prometheus + Grafana + Loki en Hub primary
3. SQL exporter custom para 6 queries arriba
4. Import dashboards JSON (templates desde grafana.com adaptados)
5. Configurar 24 reglas alerting

### H3 POC
6. Validar alertas funcionan con 1 Hub + 1 caja
7. Drill cada severidad: ¿SMS crítico llega Director?
8. Tuneo umbrales empíricos vs SLA

### H4 escalado
9. Métricas cross-caja en Dashboard 4
10. Loki recoge logs 16 nodos

---

## Firma

**Director Xavier Fontcuberta** firma 2026-05-30.

**Concilio**: Experto 31 DBA · 32 DevOps · 11 IT Director · 30 Arquitecto SW.

**ADRs relacionados**: ADR-025 enjambre · ADR-026 DevOps Edge · ADR-027 RTO/RPO · ADR-030 Hub Sync · ADR-031 cert · V591 huella carbono.
