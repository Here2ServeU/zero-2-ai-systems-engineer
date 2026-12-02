"""Every metric the course's dashboards may use, and who produces it.

A dashboard that asks for a metric nobody produces shows "No data" forever,
and nobody notices until the night it matters. The tests check every query
against this list, so a typo fails `make check` instead.
"""

METRICS: dict[str, str] = {
    # Chapter 11's fraud API (also Chapter 14's fraud-live)
    "http_requests_total": "fraud API (Ch 11)",
    "http_request_duration_seconds_bucket": "fraud API (Ch 11)",
    "http_request_duration_seconds_count": "fraud API (Ch 11)",
    "http_request_duration_seconds_sum": "fraud API (Ch 11)",
    "fraud_predictions_total": "fraud API (Ch 11)",
    "fraud_model_info": "fraud API (Ch 11)",
    # Chapter 11's SLO recording rules
    "sli:predict_errors:ratio_rate5m": "SLO rules (Ch 11)",
    "sli:predict_errors:ratio_rate30m": "SLO rules (Ch 11)",
    "sli:predict_slow:ratio_rate5m": "SLO rules (Ch 11)",
    # Prometheus itself
    "up": "Prometheus",
    "ALERTS": "Prometheus",
    "prometheus_tsdb_head_series": "Prometheus",
    # kube-state-metrics (Chapter 10 platform)
    "kube_deployment_status_replicas_available": "kube-state-metrics",
    "kube_deployment_spec_replicas": "kube-state-metrics",
    "kube_job_status_failed": "kube-state-metrics",
    "kube_job_status_succeeded": "kube-state-metrics",
    "kube_cronjob_status_last_successful_time": "kube-state-metrics",
    "kube_node_info": "kube-state-metrics",
    "kube_node_status_allocatable": "kube-state-metrics",
    "kube_pod_container_resource_requests": "kube-state-metrics",
    # cAdvisor via the kubelet (Chapter 10 platform)
    "container_cpu_usage_seconds_total": "cAdvisor",
    "container_memory_working_set_bytes": "cAdvisor",
    # OpenCost (Chapter 15, Stage 4): real list prices per node, allocations per container
    "node_total_hourly_cost": "OpenCost (Ch 15 Stage 4)",
    "node_cpu_hourly_cost": "OpenCost (Ch 15 Stage 4)",
    "node_ram_hourly_cost": "OpenCost (Ch 15 Stage 4)",
    "container_cpu_allocation": "OpenCost (Ch 15 Stage 4)",
    "container_memory_allocation_bytes": "OpenCost (Ch 15 Stage 4)",
    # Argo Rollouts controller (Chapter 14)
    "rollout_info": "Argo Rollouts (Ch 14)",
    "analysis_run_info": "Argo Rollouts (Ch 14)",
}

# Words inside PromQL that look like metric names but aren't.
PROMQL_WORDS = {
    "sum",
    "rate",
    "increase",
    "avg",
    "max",
    "min",
    "count",
    "by",
    "without",
    "on",
    "ignoring",
    "group_left",
    "group_right",
    "histogram_quantile",
    "clamp_min",
    "clamp_max",
    "vector",
    "time",
    "or",
    "and",
    "unless",
    "bool",
    "label_replace",
    "topk",
    "bottomk",
    "scalar",
    "absent",
    "le",
    "offset",
    "sort_desc",
    "avg_over_time",
    "max_over_time",
    "changes",
    "count_by",
    "abs",
    "round",
    "irate",
    "delta",
    "deriv",
}
