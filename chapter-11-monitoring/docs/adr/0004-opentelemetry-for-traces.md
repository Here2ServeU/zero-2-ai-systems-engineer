# ADR 0004: OpenTelemetry for traces, off unless configured

**Status:** Accepted · **Chapter:** 11

## Decision
The app uses the OpenTelemetry SDK and Flask instrumentation, exporting OTLP over HTTP **only
when `OTEL_EXPORTER_OTLP_ENDPOINT` is set**. Stage 1 sends traces to Jaeger. Health, readiness and
metrics calls are excluded.

## Why
OTLP is vendor-neutral: the same code can send to Jaeger, AWS X-Ray (through the ADOT
collector), Azure Monitor, or Google Cloud Trace.

## Consequences
- The cloud stages don't deploy a trace backend (cost and scope); the swap tables show where
  traces would go. Metrics and SLOs are the cloud focus.
