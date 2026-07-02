# Observability metrics module — GAP 4 AlertManager integration
# PaverBD — 2026-06-30
from prometheus_client import Counter, Histogram, Gauge
import time
from functools import wraps

# ─── Existing metrics ──────────────────────────────────────────────────────
http_request_duration_seconds = Histogram(
    'http_request_duration_seconds',
    'HTTP request latency',
    ['endpoint', 'method', 'status']
)

db_query_duration_ms = Histogram(
    'db_query_duration_ms',
    'Database query latency',
    ['query_type']
)

worker_queue_depth = Gauge(
    'worker_queue_depth',
    'Worker queue depth',
    ['worker_name']
)

errors_total = Counter(
    'errors_total',
    'Total errors',
    ['endpoint', 'status_code']
)

# ─── GAP 4: AlertManager metrics ───────────────────────────────────────────
# These gauges are updated by health_monitor_loop and read by AlertManager

cpu_usage_percent = Gauge(
    'paverbd_cpu_usage_percent',
    'Host CPU usage percentage (0-100)',
)

memory_usage_percent = Gauge(
    'paverbd_memory_usage_percent',
    'Host memory usage percentage (0-100)',
)

latency_p99_ms = Gauge(
    'paverbd_latency_p99_ms',
    'Backend response latency p99 in milliseconds',
)

rls_fail_closed_violated = Counter(
    'paverbd_rls_fail_closed_violations_total',
    'Number of RLS fail-closed policy violations detected',
)

alerts_fired_total = Counter(
    'paverbd_alerts_fired_total',
    'Total alert rules fired',
    ['rule_name', 'severity'],
)

alert_emails_sent_total = Counter(
    'paverbd_alert_emails_sent_total',
    'Total alert emails sent successfully',
    ['rule_name'],
)


def record_alert_fired(rule_name: str, severity: str, email_sent: bool) -> None:
    """Called by AlertManager to update Prometheus counters."""
    alerts_fired_total.labels(rule_name=rule_name, severity=severity).inc()
    if email_sent:
        alert_emails_sent_total.labels(rule_name=rule_name).inc()


def track_endpoint_latency(func):
    @wraps(func)
    async def wrapper(*args, **kwargs):
        start = time.time()
        try:
            result = await func(*args, **kwargs)
            return result
        finally:
            duration = time.time() - start
            latency_p99_ms.set(duration * 1000)
    return wrapper
