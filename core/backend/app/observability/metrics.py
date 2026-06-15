# Observability metrics module
from prometheus_client import Counter, Histogram, Gauge
import time
from functools import wraps

# Metrics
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

def track_endpoint_latency(func):
    @wraps(func)
    async def wrapper(*args, **kwargs):
        start = time.time()
        try:
            result = await func(*args, **kwargs)
            return result
        finally:
            duration = time.time() - start
            # Note: would track metrics here
            pass
    return wrapper
