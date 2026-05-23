# OpenTelemetry App Setup Plan (dev/data-pipelines-python)

This plan describes what the **application team** needs to do so telemetry shows up in the shared AWS Managed Grafana workspace.

## Current Infra Baseline

Terraform in `environments/dev/data-pipelines-python` now provides:

- ADOT sidecar container (`adot-collector`) in the ECS task definition
- OTLP receiver in sidecar on `4317` (gRPC) and `4318` (HTTP)
- Collector export pipeline:
  - traces -> AWS X-Ray
  - metrics -> CloudWatch EMF
- IAM permissions for telemetry export (`xray:*` write + CloudWatch Logs write)
- Default OTEL env vars injected into the app container when `enable_otel = true`

## App Team Checklist

## 1) Add OpenTelemetry dependencies (Python)

Install at least:

- `opentelemetry-api`
- `opentelemetry-sdk`
- `opentelemetry-exporter-otlp-proto-grpc`
- Framework instrumentation package(s), e.g.:
  - `opentelemetry-instrumentation-fastapi`
  - `opentelemetry-instrumentation-requests`
  - `opentelemetry-instrumentation-logging`

If you prefer auto-instrumentation, also add:

- `opentelemetry-distro`
- `opentelemetry-instrumentation`

## 2) Initialize tracing/metrics in app startup

At startup, ensure the app:

- creates a tracer provider
- sets `service.name` to `data-pipelines-python` (or matching service name)
- exports via OTLP using environment variables (no hardcoded endpoint)

## 3) Use the expected environment variables

Terraform injects defaults (unless overridden):

- `OTEL_SERVICE_NAME=data-pipelines-python`
- `OTEL_EXPORTER_OTLP_ENDPOINT=http://adot-collector:4317`
- `OTEL_EXPORTER_OTLP_PROTOCOL=grpc`
- `OTEL_TRACES_EXPORTER=otlp`
- `OTEL_METRICS_EXPORTER=otlp`
- `OTEL_LOGS_EXPORTER=none`
- `OTEL_RESOURCE_ATTRIBUTES=deployment.environment=dev,service.name=data-pipelines-python`

If app code already defines these, make sure values are consistent.

## 4) Instrument the right paths

Start with:

- inbound request handling
- outbound HTTP calls
- SQS polling/processing spans
- SFTP file processing spans
- critical job boundaries (`batch_start`, `batch_finish`, `job_error`)

Add key attributes to spans:

- `job.name`
- `vendor`
- `file.path` (non-sensitive)
- `sqs.message_id`
- `status` / `error.type`

## 5) Confirm telemetry flow in dev

After deployment:

1. Check ECS task has both containers running (`data-pipelines-python-dev` + `adot-collector`)
2. Check collector logs in CloudWatch log group `/ecs/data-pipelines-python-dev`
3. In X-Ray, verify service map/traces for `data-pipelines-python`
4. In Grafana (shared workspace), open X-Ray data source and query traces
5. In Grafana CloudWatch data source, verify EMF metrics under namespace `data-pipelines-python-otel`

## 6) Rollout strategy

- Phase 1: traces only (lower risk)
- Phase 2: add key business metrics
- Phase 3: add alerts/dashboards in Grafana

## 7) Common pitfalls

- OTLP endpoint mismatch (`localhost` vs `adot-collector`)
- Missing instrumentation init at app startup
- Overly high cardinality metric labels
- Duplicate env var definitions with conflicting values
- No traffic in dev (no spans generated)

## 8) Future enhancements (optional)

- Add Prometheus/AMP if you want PromQL-based metrics in Grafana
- Add OpenSearch data source for logs correlation
- Add explicit SLO dashboards and alerting policies
