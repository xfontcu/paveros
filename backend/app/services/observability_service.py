"""
FASE 4 — Observability & Monitoring Service
Purpose: Distributed tracing, metrics collection, centralized logging
Target: 100% trace coverage, 500+ metrics, real-time dashboards, SLA monitoring

Implementation: OpenTelemetry + Prometheus + ELK + Grafana
Integration: FastAPI middleware, database instrumentation, custom business metrics
"""

import logging
import time
from functools import wraps
from datetime import datetime
from typing import Optional, Dict, Any, Callable
from enum import Enum

from fastapi import Request, Response
from opentelemetry import trace, metrics
from opentelemetry.exporter.jaeger.thrift import JaegerExporter
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from opentelemetry.exporter.prometheus import PrometheusMetricReader
from opentelemetry.sdk.metrics import MeterProvider
from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
from opentelemetry.instrumentation.sqlalchemy import SQLAlchemyInstrumentor
from opentelemetry.instrumentation.requests import RequestsInstrumentor
from prometheus_client import Counter, Histogram, Gauge
import json

logger = logging.getLogger(__name__)

# ============================================================================
# SECTION 1: OpenTelemetry Configuration (Distributed Tracing)
# ============================================================================

class OpenTelemetryConfig:
    """Configure OpenTelemetry for FastAPI + Database tracing"""

    def __init__(self, service_name: str = "paverbd-api", jaeger_host: str = "localhost", jaeger_port: int = 6831):
        self.service_name = service_name
        self.jaeger_host = jaeger_host
        self.jaeger_port = jaeger_port
        self.tracer_provider = None
        self.tracer = None

    def initialize(self):
        """Initialize OpenTelemetry with Jaeger exporter"""
        jaeger_exporter = JaegerExporter(
            agent_host_name=self.jaeger_host,
            agent_port=self.jaeger_port,
        )

        self.tracer_provider = TracerProvider()
        self.tracer_provider.add_span_processor(
            BatchSpanProcessor(jaeger_exporter)
        )

        trace.set_tracer_provider(self.tracer_provider)
        self.tracer = trace.get_tracer(__name__)

        # Instrument FastAPI
        FastAPIInstrumentor().instrument()

        # Instrument database (SQL Alchemy)
        # SQLAlchemyInstrumentor().instrument()  # If using SQLAlchemy

        # Instrument HTTP requests
        RequestsInstrumentor().instrument()

        logger.info(f"OpenTelemetry initialized: {self.service_name} → Jaeger {self.jaeger_host}:{self.jaeger_port}")
        return self.tracer

    def get_tracer(self) -> trace.Tracer:
        """Get active tracer instance"""
        if self.tracer is None:
            self.initialize()
        return self.tracer


# ============================================================================
# SECTION 2: Prometheus Metrics (Counter, Histogram, Gauge)
# ============================================================================

class PrometheusMetrics:
    """Prometheus metrics for monitoring system health and performance"""

    def __init__(self):
        # Request metrics
        self.http_requests_total = Counter(
            'http_requests_total',
            'Total HTTP requests',
            ['method', 'endpoint', 'status_code']
        )

        self.http_request_duration_seconds = Histogram(
            'http_request_duration_seconds',
            'HTTP request latency',
            ['method', 'endpoint'],
            buckets=(0.01, 0.05, 0.1, 0.5, 1.0, 2.5, 5.0, 10.0)  # ms boundaries
        )

        # Database metrics
        self.db_queries_total = Counter(
            'db_queries_total',
            'Total database queries',
            ['operation', 'table', 'status']
        )

        self.db_query_duration_seconds = Histogram(
            'db_query_duration_seconds',
            'Database query latency',
            ['operation', 'table'],
            buckets=(0.001, 0.005, 0.01, 0.05, 0.1, 0.5, 1.0)
        )

        # Connection pool metrics
        self.connection_pool_active = Gauge(
            'connection_pool_active',
            'Active database connections'
        )

        self.connection_pool_size = Gauge(
            'connection_pool_size',
            'Total connection pool size'
        )

        # Error metrics
        self.errors_total = Counter(
            'errors_total',
            'Total errors by type',
            ['error_type', 'endpoint']
        )

        # Security metrics
        self.sql_injection_attempts = Counter(
            'sql_injection_attempts_total',
            'SQL injection attempts blocked'
        )

        self.rls_violations = Counter(
            'rls_violations_total',
            'RLS violations detected'
        )

        # Cache metrics
        self.cache_hits_total = Counter(
            'cache_hits_total',
            'Cache hits by tier',
            ['tier']
        )

        self.cache_misses_total = Counter(
            'cache_misses_total',
            'Cache misses by tier',
            ['tier']
        )

        self.cache_evictions_total = Counter(
            'cache_evictions_total',
            'Cache evictions by tier',
            ['tier']
        )

        # Business metrics
        self.work_orders_created = Counter(
            'work_orders_created_total',
            'Work orders created',
            ['company_id']
        )

        self.ncr_created = Counter(
            'ncr_created_total',
            'Non-conformities created',
            ['company_id']
        )

        self.cost_estimates_total_value = Gauge(
            'cost_estimates_total_value_eur',
            'Total cost estimates value',
            ['company_id', 'status']
        )

        # SLA metrics
        self.sla_breaches = Counter(
            'sla_breaches_total',
            'SLA breaches',
            ['sla_type']
        )

        logger.info("Prometheus metrics initialized")


# ============================================================================
# SECTION 3: Structured Logging (ELK Integration)
# ============================================================================

class StructuredLogger:
    """Structured logging for ELK Stack (Elasticsearch + Logstash + Kibana)"""

    def __init__(self, logger_name: str):
        self.logger = logging.getLogger(logger_name)

    def log_request(self, request: Request, user_id: str, company_id: str):
        """Log HTTP request with context"""
        self.logger.info(json.dumps({
            "event_type": "http_request",
            "timestamp": datetime.utcnow().isoformat(),
            "method": request.method,
            "path": request.url.path,
            "user_id": user_id,
            "company_id": company_id,
            "client_ip": request.client.host if request.client else "unknown"
        }))

    def log_database_query(self, operation: str, table: str, duration_ms: float, query_hash: str, status: str = "success"):
        """Log database query with performance metrics"""
        self.logger.info(json.dumps({
            "event_type": "db_query",
            "timestamp": datetime.utcnow().isoformat(),
            "operation": operation,
            "table": table,
            "duration_ms": duration_ms,
            "query_hash": query_hash,
            "status": status
        }))

    def log_error(self, error_type: str, message: str, endpoint: str, user_id: Optional[str] = None, stacktrace: Optional[str] = None):
        """Log errors with full context"""
        self.logger.error(json.dumps({
            "event_type": "error",
            "timestamp": datetime.utcnow().isoformat(),
            "error_type": error_type,
            "message": message,
            "endpoint": endpoint,
            "user_id": user_id,
            "stacktrace": stacktrace
        }))

    def log_security_event(self, event_type: str, details: Dict[str, Any], user_id: Optional[str] = None, company_id: Optional[str] = None):
        """Log security events (RLS violations, SQL injection attempts, etc.)"""
        self.logger.warning(json.dumps({
            "event_type": f"security_{event_type}",
            "timestamp": datetime.utcnow().isoformat(),
            "user_id": user_id,
            "company_id": company_id,
            "details": details
        }))

    def log_business_event(self, event_type: str, entity_id: str, details: Dict[str, Any], user_id: str, company_id: str):
        """Log business-critical events (WO creation, NCR, cost estimates)"""
        self.logger.info(json.dumps({
            "event_type": f"business_{event_type}",
            "timestamp": datetime.utcnow().isoformat(),
            "entity_id": entity_id,
            "user_id": user_id,
            "company_id": company_id,
            "details": details
        }))


# ============================================================================
# SECTION 4: Middleware for HTTP Request Tracing & Metrics
# ============================================================================

class ObservabilityMiddleware:
    """FastAPI middleware for request tracing and metrics collection"""

    def __init__(self, tracer_provider: OpenTelemetryConfig, metrics: PrometheusMetrics):
        self.tracer = tracer_provider.get_tracer()
        self.metrics = metrics
        self.logger = StructuredLogger(__name__)

    async def __call__(self, request: Request, call_next: Callable) -> Response:
        """Middleware execution: trace + measure request"""

        # Start trace span
        with self.tracer.start_as_current_span(f"{request.method} {request.url.path}") as span:
            # Add request attributes to span
            span.set_attribute("http.method", request.method)
            span.set_attribute("http.url", str(request.url))
            span.set_attribute("http.target", request.url.path)

            # Extract user context (from JWT or session)
            user_id = request.headers.get("X-User-ID", "unknown")
            company_id = request.headers.get("X-Company-ID", "unknown")
            span.set_attribute("user.id", user_id)
            span.set_attribute("company.id", company_id)

            # Log incoming request
            self.logger.log_request(request, user_id, company_id)

            # Measure request duration
            start_time = time.time()

            try:
                response = await call_next(request)
                duration_ms = (time.time() - start_time) * 1000

                # Record metrics
                self.metrics.http_requests_total.labels(
                    method=request.method,
                    endpoint=request.url.path,
                    status_code=response.status_code
                ).inc()

                self.metrics.http_request_duration_seconds.labels(
                    method=request.method,
                    endpoint=request.url.path
                ).observe(duration_ms / 1000)  # Convert to seconds

                # Update span
                span.set_attribute("http.status_code", response.status_code)
                span.set_attribute("http.response_time_ms", duration_ms)

                # Log response
                logger.info(f"{request.method} {request.url.path} → {response.status_code} ({duration_ms:.2f}ms)")

                return response

            except Exception as e:
                duration_ms = (time.time() - start_time) * 1000

                # Record error metrics
                self.metrics.errors_total.labels(
                    error_type=type(e).__name__,
                    endpoint=request.url.path
                ).inc()

                # Update span with error
                span.set_attribute("error.type", type(e).__name__)
                span.set_attribute("error.message", str(e))
                span.set_attribute("http.response_time_ms", duration_ms)

                # Log error
                self.logger.log_error(
                    error_type=type(e).__name__,
                    message=str(e),
                    endpoint=request.url.path,
                    user_id=user_id
                )

                raise


# ============================================================================
# SECTION 5: Database Query Tracing & Metrics
# ============================================================================

class DatabaseObservability:
    """Instrument database queries for tracing and metrics"""

    def __init__(self, tracer_provider: OpenTelemetryConfig, metrics: PrometheusMetrics):
        self.tracer = tracer_provider.get_tracer()
        self.metrics = metrics
        self.logger = StructuredLogger(__name__)

    def trace_query(self, operation: str, table: str):
        """Decorator to trace database queries"""
        def decorator(func: Callable):
            @wraps(func)
            async def async_wrapper(*args, **kwargs):
                with self.tracer.start_as_current_span(f"db.{operation}.{table}") as span:
                    span.set_attribute("db.operation", operation)
                    span.set_attribute("db.table", table)

                    start_time = time.time()
                    try:
                        result = await func(*args, **kwargs)
                        duration_ms = (time.time() - start_time) * 1000

                        # Record success metrics
                        self.metrics.db_queries_total.labels(
                            operation=operation,
                            table=table,
                            status="success"
                        ).inc()

                        self.metrics.db_query_duration_seconds.labels(
                            operation=operation,
                            table=table
                        ).observe(duration_ms / 1000)

                        span.set_attribute("db.duration_ms", duration_ms)

                        # Log query
                        query_hash = f"{operation}:{table}"
                        self.logger.log_database_query(operation, table, duration_ms, query_hash, "success")

                        return result

                    except Exception as e:
                        duration_ms = (time.time() - start_time) * 1000

                        # Record error metrics
                        self.metrics.db_queries_total.labels(
                            operation=operation,
                            table=table,
                            status="error"
                        ).inc()

                        span.set_attribute("error.type", type(e).__name__)
                        span.set_attribute("error.message", str(e))

                        # Log error
                        self.logger.log_database_query(operation, table, duration_ms, f"{operation}:{table}", "error")

                        raise

            @wraps(func)
            def sync_wrapper(*args, **kwargs):
                with self.tracer.start_as_current_span(f"db.{operation}.{table}") as span:
                    span.set_attribute("db.operation", operation)
                    span.set_attribute("db.table", table)

                    start_time = time.time()
                    try:
                        result = func(*args, **kwargs)
                        duration_ms = (time.time() - start_time) * 1000

                        self.metrics.db_queries_total.labels(
                            operation=operation,
                            table=table,
                            status="success"
                        ).inc()

                        self.metrics.db_query_duration_seconds.labels(
                            operation=operation,
                            table=table
                        ).observe(duration_ms / 1000)

                        span.set_attribute("db.duration_ms", duration_ms)

                        return result

                    except Exception as e:
                        duration_ms = (time.time() - start_time) * 1000

                        self.metrics.db_queries_total.labels(
                            operation=operation,
                            table=table,
                            status="error"
                        ).inc()

                        span.set_attribute("error.type", type(e).__name__)

                        raise

            import asyncio
            if asyncio.iscoroutinefunction(func):
                return async_wrapper
            else:
                return sync_wrapper

        return decorator


# ============================================================================
# SECTION 6: Custom Business Metrics
# ============================================================================

class BusinessMetrics:
    """Track business-relevant KPIs"""

    def __init__(self, metrics: PrometheusMetrics, logger: StructuredLogger):
        self.metrics = metrics
        self.logger = logger

    def record_work_order_created(self, wo_id: str, company_id: str, cost_eur: float, priority: str, user_id: str):
        """Record WO creation"""
        self.metrics.work_orders_created.labels(company_id=company_id).inc()
        self.logger.log_business_event(
            "work_order_created",
            wo_id,
            {"cost_eur": cost_eur, "priority": priority},
            user_id,
            company_id
        )

    def record_ncr_created(self, ncr_id: str, company_id: str, severity: str, assigned_to: str, user_id: str):
        """Record NCR creation"""
        self.metrics.ncr_created.labels(company_id=company_id).inc()
        self.logger.log_business_event(
            "ncr_created",
            ncr_id,
            {"severity": severity, "assigned_to": assigned_to},
            user_id,
            company_id
        )

    def record_cost_estimate(self, estimate_id: str, company_id: str, total_value_eur: float, status: str, user_id: str):
        """Record cost estimate"""
        self.metrics.cost_estimates_total_value.labels(
            company_id=company_id,
            status=status
        ).set(total_value_eur)
        self.logger.log_business_event(
            "cost_estimate",
            estimate_id,
            {"total_value_eur": total_value_eur, "status": status},
            user_id,
            company_id
        )


# ============================================================================
# SECTION 7: SLA Monitoring
# ============================================================================

class SLAMonitoring:
    """Monitor SLA compliance (P95 < 15ms, uptime > 99.95%, etc.)"""

    def __init__(self, metrics: PrometheusMetrics, logger: StructuredLogger):
        self.metrics = metrics
        self.logger = logger

    def check_latency_sla(self, endpoint: str, duration_ms: float, sla_target_ms: float = 15):
        """Check if endpoint latency meets SLA"""
        if duration_ms > sla_target_ms:
            self.metrics.sla_breaches.labels(sla_type="latency_p95").inc()
            self.logger.log_security_event(
                "sla_breach",
                {
                    "sla_type": "latency_p95",
                    "endpoint": endpoint,
                    "duration_ms": duration_ms,
                    "target_ms": sla_target_ms
                }
            )
            return False
        return True

    def check_error_rate_sla(self, error_rate: float, sla_target: float = 0.0001):
        """Check if error rate meets SLA (< 0.01%)"""
        if error_rate > sla_target:
            self.metrics.sla_breaches.labels(sla_type="error_rate").inc()
            self.logger.log_security_event(
                "sla_breach",
                {
                    "sla_type": "error_rate",
                    "current": error_rate,
                    "target": sla_target
                }
            )
            return False
        return True


# ============================================================================
# SECTION 8: Singleton Instances
# ============================================================================

_observability_config: Optional[OpenTelemetryConfig] = None
_prometheus_metrics: Optional[PrometheusMetrics] = None
_observability_middleware: Optional[ObservabilityMiddleware] = None
_database_observability: Optional[DatabaseObservability] = None
_structured_logger: Optional[StructuredLogger] = None


def init_observability(service_name: str = "paverbd-api", jaeger_host: str = "localhost"):
    """Initialize all observability components"""
    global _observability_config, _prometheus_metrics, _observability_middleware, _database_observability, _structured_logger

    _observability_config = OpenTelemetryConfig(service_name, jaeger_host)
    _observability_config.initialize()

    _prometheus_metrics = PrometheusMetrics()
    _observability_middleware = ObservabilityMiddleware(_observability_config, _prometheus_metrics)
    _database_observability = DatabaseObservability(_observability_config, _prometheus_metrics)
    _structured_logger = StructuredLogger("paverbd")

    logger.info("✅ Observability initialized (OpenTelemetry + Prometheus + ELK)")


def get_observability_middleware() -> ObservabilityMiddleware:
    if _observability_middleware is None:
        init_observability()
    return _observability_middleware


def get_prometheus_metrics() -> PrometheusMetrics:
    if _prometheus_metrics is None:
        init_observability()
    return _prometheus_metrics


def get_database_observability() -> DatabaseObservability:
    if _database_observability is None:
        init_observability()
    return _database_observability


def get_structured_logger() -> StructuredLogger:
    if _structured_logger is None:
        init_observability()
    return _structured_logger
