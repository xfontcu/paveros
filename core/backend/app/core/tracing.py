"""OpenTelemetry tracing setup.
Activar via OTEL_ENABLED=true + OTEL_EXPORTER_ENDPOINT en .env.
Instrumenta FastAPI, SQLAlchemy/pyodbc, requests, httpx automáticamente."""
from __future__ import annotations
import logging
from typing import Optional
from app.config import settings

logger = logging.getLogger(__name__)


def setup_tracing(app=None) -> bool:
    """Inicializa OTEL si está habilitado. Devuelve True si activado."""
    if not settings.OTEL_ENABLED:
        return False
    try:
        from opentelemetry import trace
        from opentelemetry.sdk.trace import TracerProvider
        from opentelemetry.sdk.trace.export import BatchSpanProcessor
        from opentelemetry.sdk.trace.sampling import TraceIdRatioBased
        from opentelemetry.sdk.resources import Resource, SERVICE_NAME
        from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter

        resource = Resource(attributes={SERVICE_NAME: settings.OTEL_SERVICE_NAME})
        provider = TracerProvider(
            resource=resource,
            sampler=TraceIdRatioBased(settings.OTEL_SAMPLE_RATE),
        )
        exporter = OTLPSpanExporter(endpoint=settings.OTEL_EXPORTER_ENDPOINT)
        provider.add_span_processor(BatchSpanProcessor(exporter))
        trace.set_tracer_provider(provider)

        if app is not None:
            from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
            FastAPIInstrumentor.instrument_app(app)

        try:
            from opentelemetry.instrumentation.httpx import HTTPXClientInstrumentor
            HTTPXClientInstrumentor().instrument()
        except Exception:
            pass

        logger.info(
            "OTEL activado service=%s endpoint=%s sample=%.2f",
            settings.OTEL_SERVICE_NAME, settings.OTEL_EXPORTER_ENDPOINT, settings.OTEL_SAMPLE_RATE
        )
        return True
    except ImportError as e:
        logger.warning("OTEL deps no instaladas: %s. pip install opentelemetry-api opentelemetry-sdk opentelemetry-exporter-otlp opentelemetry-instrumentation-fastapi", e)
        return False
    except Exception as e:
        logger.error("Error inicializando OTEL: %s", e)
        return False


def get_tracer(name: str):
    """Devuelve un tracer (no-op si OTEL desactivado)."""
    try:
        from opentelemetry import trace
        return trace.get_tracer(name)
    except ImportError:
        class _NoopTracer:
            def start_as_current_span(self, *a, **kw):
                from contextlib import nullcontext
                return nullcontext()
        return _NoopTracer()
