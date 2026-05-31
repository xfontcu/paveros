# Grafana Dashboards PaverOS — ADR-032

## Setup Prometheus

```yaml
# prometheus.yml
scrape_configs:
  - job_name: 'paveros'
    static_configs:
      - targets: ['paveros-backend:8012']
    metrics_path: '/api/v1/metrics'
    scrape_interval: 15s
```

## Dashboards disponibles

- `dashboards/paveros-overview.json` — vista global PaverOS

## Métricas expuestas (`/api/v1/metrics`)

| Métrica | Tipo | Descripción |
|---|---|---|
| paveros_workers_active_total | gauge | Workers Python activos (26) |
| paveros_workers_failed_total | gauge | Workers fallidos startup |
| paveros_db_tables_total | gauge | Tablas usuario BD |
| paveros_db_fk_disabled_total | gauge | FKs deshabilitadas (debe 0) |
| paveros_db_fk_untrusted_total | gauge | FKs NOCHECK pending |
| paveros_invariants_active_total | gauge | Invariantes BD activas |
| paveros_invariants_critical_total | gauge | Invariantes severity=CRITICAL |
| paveros_invariants_violations_24h | gauge | Violaciones 24h |
| paveros_enjambre_cajas_total | gauge | Cajas enjambre folder |
| paveros_enjambre_cajas_complete_pct | gauge | % cajas con MANIFEST |
| paveros_audit_ledger_rows_total | counter | Total audit_ledger acumulado |

## Alertas recomendadas

```yaml
groups:
  - name: paveros_critical
    rules:
      - alert: PaverOS_FK_Disabled
        expr: paveros_db_fk_disabled_total > 0
        for: 5m
        labels: {severity: critical}
      - alert: PaverOS_Invariants_Violations
        expr: paveros_invariants_violations_24h > 5
        for: 1h
        labels: {severity: high}
      - alert: PaverOS_Workers_Below_25
        expr: paveros_workers_active_total < 25
        for: 5m
        labels: {severity: high}
      - alert: PaverOS_Audit_Stagnant
        expr: rate(paveros_audit_ledger_rows_total[10m]) == 0
        for: 30m
        labels: {severity: medium}
```

## Loki integration

```yaml
clients:
  - url: http://loki:3100/loki/api/v1/push
scrape_configs:
  - job_name: paveros
    static_configs:
      - labels:
          job: paveros
          __path__: /var/log/paveros/*.log
```

## Referencias

- ADR-032 Métricas BD-Level Grafana + Prometheus + Loki
- `/api/v1/metrics` endpoint backend
- `/api/v1/system/health/executive` (agregador JSON)
