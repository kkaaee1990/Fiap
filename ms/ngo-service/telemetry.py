"""Observabilidade do serviço: métricas Prometheus, traces OpenTelemetry e logs correlacionados.

- /metrics expõe flask_http_request_total e flask_http_request_duration_seconds
  (nomes consultados pelos dashboards do Grafana). /health e /metrics ficam fora do SLI.
- Traces são enviados via OTLP/HTTP quando OTEL_EXPORTER_OTLP_ENDPOINT está definido
  (no Kubernetes: Grafana Alloy → Tempo e New Relic). Sem a variável, nada é enviado.
- Cada linha de log carrega trace_id/span_id para ir do log (Loki) direto ao trace (Tempo).
"""

import logging
import os

from opentelemetry.instrumentation.logging import LoggingInstrumentor
from prometheus_client import CollectorRegistry, GCCollector, PlatformCollector, ProcessCollector
from prometheus_flask_exporter import PrometheusMetrics

LOG_FORMAT = (
    "%(asctime)s %(levelname)s [trace_id=%(otelTraceID)s span_id=%(otelSpanID)s] "
    "%(name)s - %(message)s"
)
PROBE_PATHS = ["/health", "/metrics"]


def configure_logging(level=logging.INFO):
    """Configura o log raiz incluindo o trace_id/span_id do OpenTelemetry."""
    instrumentor = LoggingInstrumentor()
    if not instrumentor.is_instrumented_by_opentelemetry:
        instrumentor.instrument(set_logging_format=False)
    logging.basicConfig(level=level, format=LOG_FORMAT, force=True)


def tracing_enabled():
    return bool(
        os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT") or os.getenv("OTEL_EXPORTER_OTLP_TRACES_ENDPOINT")
    )


def init_telemetry(app, service_name, *, psycopg2=False, botocore=False):
    """Instrumenta a aplicação Flask. Chame antes de criar conexões com banco/AWS."""
    # Registry próprio por aplicação: evita métricas duplicadas quando o módulo é recarregado (testes)
    registry = CollectorRegistry()
    ProcessCollector(registry=registry)
    PlatformCollector(registry=registry)
    GCCollector(registry=registry)
    metrics = PrometheusMetrics(
        app,
        registry=registry,
        group_by="endpoint",
        excluded_paths=PROBE_PATHS,
    )

    if not tracing_enabled():
        logging.getLogger(__name__).info(
            "OpenTelemetry desativado (OTEL_EXPORTER_OTLP_ENDPOINT não definido)"
        )
        return metrics

    from opentelemetry import trace
    from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
    from opentelemetry.instrumentation.flask import FlaskInstrumentor
    from opentelemetry.sdk.resources import Resource
    from opentelemetry.sdk.trace import TracerProvider
    from opentelemetry.sdk.trace.export import BatchSpanProcessor

    if not isinstance(trace.get_tracer_provider(), TracerProvider):
        resource = Resource.create({"service.name": os.getenv("OTEL_SERVICE_NAME", service_name)})
        provider = TracerProvider(resource=resource)
        provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
        trace.set_tracer_provider(provider)

    FlaskInstrumentor().instrument_app(app, excluded_urls="/health,/metrics")

    if psycopg2:
        from opentelemetry.instrumentation.psycopg2 import Psycopg2Instrumentor

        instrumentor = Psycopg2Instrumentor()
        if not instrumentor.is_instrumented_by_opentelemetry:
            instrumentor.instrument()

    if botocore:
        from opentelemetry.instrumentation.botocore import BotocoreInstrumentor

        instrumentor = BotocoreInstrumentor()
        if not instrumentor.is_instrumented_by_opentelemetry:
            instrumentor.instrument()

    logging.getLogger(__name__).info(
        "OpenTelemetry ativo: traces para %s", os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT")
    )
    return metrics
