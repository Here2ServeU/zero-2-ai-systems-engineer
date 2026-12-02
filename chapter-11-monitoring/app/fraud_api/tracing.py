"""Traces: the story of ONE request, step by step, with timings.

Off unless OTEL_EXPORTER_OTLP_ENDPOINT is set (e.g. http://jaeger:4318 in
Stage 1). Uses OpenTelemetry, the vendor-neutral standard, so the same code
can send traces to Jaeger, AWS X-Ray (through the ADOT collector), Azure
Monitor or Google Cloud Trace.
"""

from __future__ import annotations

import os

from flask import Flask


def enable_tracing(app: Flask, service_name: str = "fraud-api") -> bool:
    if not os.environ.get("OTEL_EXPORTER_OTLP_ENDPOINT"):
        return False

    from opentelemetry import trace
    from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
    from opentelemetry.instrumentation.flask import FlaskInstrumentor
    from opentelemetry.sdk.resources import Resource
    from opentelemetry.sdk.trace import TracerProvider
    from opentelemetry.sdk.trace.export import BatchSpanProcessor

    resource = Resource.create({"service.name": os.environ.get("OTEL_SERVICE_NAME", service_name)})
    provider = TracerProvider(resource=resource)
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
    trace.set_tracer_provider(provider)
    FlaskInstrumentor().instrument_app(app, excluded_urls="health,ready,metrics")
    return True


def span(name: str):
    """A child span for one step inside a request (a no-op when tracing is off)."""
    from opentelemetry import trace

    return trace.get_tracer("fraud_api").start_as_current_span(name)
