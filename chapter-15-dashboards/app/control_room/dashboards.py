"""The two screens of the control room, written as code.

1. Control room: is the bank open, are customers happy, what is the model
   doing, is a release in progress, are the robots (Ch 12-13) working, what's firing.
2. Platform & cost: how full is the cluster, roughly what does it cost per hour,
   and what does one thousand fraud checks cost (the unit cost).

Every number answers a question someone on call would ask. If a panel can't
say which question it answers, it doesn't belong here.
"""

from __future__ import annotations

from .grafana import (
    Row,
    constant_var,
    dashboard,
    q,
    query_var,
    stat,
    table,
    text,
    timeseries,
)

# Chapter 11's SLO: 99.5% of /predict calls succeed, answered in under 0.3 s.
SLO_ERROR_RATIO = 0.005
SLO_LATENCY_S = 0.3
# Practice price (*): t3.medium on-demand, us-east-1, per hour. Change it at the top of the
# dashboard; check the AWS Pricing Calculator for your region.
NODE_PRICE_PER_HOUR = "0.0416"

API = 'job=~"$job",route="/predict"'
NS = 'namespace="zero2ai"'
RUNBOOK = "https://github.com/Here2ServeU/zero-2-ai-systems-engineer/blob/main/chapter-15-dashboards/docs/runbook.md"


def _ratio(num: str, den: str) -> str:
    return f"({num}) / clamp_min({den}, 1e-9)"


ERRORS_5M = _ratio(
    f'sum(rate(http_requests_total{{{API},status=~"5.."}}[5m]))',
    f"sum(rate(http_requests_total{{{API}}}[5m]))",
)
P95 = (
    "histogram_quantile(0.95, sum by (le) "
    f"(rate(http_request_duration_seconds_bucket{{{API}}}[5m])))"
)
FRAUD_SHARE = _ratio(
    'sum(rate(fraud_predictions_total{job=~"$job",label="FRAUD"}[5m]))',
    'sum(rate(fraud_predictions_total{job=~"$job"}[5m]))',
)


def control_room() -> dict:
    now = Row(
        "Right now: is the bank open?",
        [
            stat(
                "Copies up",
                q('sum(up{job=~"$job"})'),
                thresholds=[(None, "red"), (1, "orange"), (2, "green")],
                description="Fraud API copies Prometheus can reach. 0 = the bank is closed.",
            ),
            stat(
                "Fraud checks / s", q(f"sum(rate(http_requests_total{{{API}}}[5m]))"), unit="reqps"
            ),
            stat(
                "Errors (5 min)",
                q(ERRORS_5M),
                unit="percentunit",
                thresholds=[
                    (None, "green"),
                    (SLO_ERROR_RATIO, "orange"),
                    (2 * SLO_ERROR_RATIO, "red"),
                ],
                description=f"SLO: at most {SLO_ERROR_RATIO:.1%} of /predict calls may fail.",
            ),
            stat(
                "p95 answer time",
                q(P95),
                unit="s",
                thresholds=[
                    (None, "green"),
                    (SLO_LATENCY_S * 0.8, "orange"),
                    (SLO_LATENCY_S, "red"),
                ],
                description=f"SLO line: {SLO_LATENCY_S} s.",
            ),
            stat(
                "Flagged as fraud",
                q(FRAUD_SHARE),
                unit="percentunit",
                thresholds=[(None, "green"), (0.1, "orange"), (0.2, "red")],
                description="A sudden jump: an attack, or the model drifted (Chapter 13).",
            ),
            stat(
                "Alerts firing",
                q('count(ALERTS{alertstate="firing",alertname!="Watchdog"}) or vector(0)'),
                thresholds=[(None, "green"), (1, "red")],
                links=[{"title": "Runbook", "url": RUNBOOK}],
            ),
        ],
    )
    customers = Row(
        "Customers: the golden signals",
        [
            timeseries(
                "Traffic by answer",
                q(f"sum by (status) (rate(http_requests_total{{{API}}}[1m]))", "{{status}}"),
                unit="reqps",
                width=8,
            ),
            timeseries(
                "Answer time",
                *(
                    q(
                        f"histogram_quantile({p}, sum by (le) "
                        f"(rate(http_request_duration_seconds_bucket{{{API}}}[5m])))",
                        f"p{int(p * 100)}",
                    )
                    for p in (0.5, 0.95, 0.99)
                ),
                q(f"vector({SLO_LATENCY_S})", "SLO line"),
                unit="s",
                width=8,
            ),
            timeseries(
                "Error ratio vs the SLO",
                q(ERRORS_5M, "errors"),
                q(f"vector({SLO_ERROR_RATIO})", "SLO line"),
                unit="percentunit",
                width=8,
            ),
        ],
    )
    model = Row(
        "The model",
        [
            timeseries(
                "Decisions per second",
                q('sum by (label) (rate(fraud_predictions_total{job=~"$job"}[5m]))', "{{label}}"),
                unit="reqps",
                width=8,
            ),
            timeseries(
                "Share flagged as fraud", q(FRAUD_SHARE, "fraud share"), unit="percentunit", width=8
            ),
            table(
                "Which model is serving",
                q('max by (job, model_version, app_version) (fraud_model_info{job=~"$job"})'),
                width=8,
                description="One row per running version. Two rows = a release is in progress.",
            ),
        ],
    )
    releases = Row(
        "Releases (Chapter 14)",
        [
            timeseries(
                "Traffic: stable vs canary",
                q(f'sum by (role) (rate(http_requests_total{{{API},role!=""}}[1m]))', "{{role}}"),
                unit="reqps",
                width=8,
            ),
            timeseries(
                "Errors: stable vs canary",
                q(
                    _ratio(
                        f'sum by (role) (rate(http_requests_total{{{API},role!="",status=~"5.."}}[1m]))',
                        f'sum by (role) (rate(http_requests_total{{{API},role!=""}}[1m]))',
                    ),
                    "{{role}}",
                ),
                unit="percentunit",
                width=8,
            ),
            table(
                "Rollouts and their last analysis",
                q(
                    f"max by (name, phase) (rollout_info{{{NS}}}) or max by (name, phase) (analysis_run_info{{{NS}}})"
                ),
                width=8,
            ),
        ],
    )
    robots = Row(
        "Robots at work (Chapters 12-13)",
        [
            table(
                "Hours since each scheduled job last succeeded",
                q(
                    f"(time() - max by (cronjob) (kube_cronjob_status_last_successful_time{{{NS}}})) / 3600"
                ),
                width=12,
                description="retrain should be under 168 h (weekly); aiops under 0.1 h.",
            ),
            table(
                "Failed job runs (kept until cleaned up)",
                q(f"sum by (job_name) (kube_job_status_failed{{{NS}}}) > 0"),
                width=12,
                description="retrain-*: a model was rejected by a gate (Ch 13 runbook). aiops-*: the guard failed.",
            ),
        ],
    )
    firing = Row(
        "What's firing",
        [
            table(
                "Alerts firing now",
                q('ALERTS{alertstate="firing",alertname!="Watchdog"}'),
                width=16,
                links=[{"title": "Runbook", "url": RUNBOOK}],
            ),
            text(
                "On your laptop",
                "The **Releases** and **Robots** rows fill in on the cluster (Stage 3): "
                "they read Argo Rollouts and Kubernetes, which don't run on your laptop.",
                width=8,
            ),
        ],
    )
    return dashboard(
        "zero2ai-control-room",
        "Zero2AI Control Room",
        [now, customers, model, releases, robots, firing],
        description="The whole Fraud-Check Bank on one screen. Generated by chapter-15-dashboards/app; "
        "edit the code, not this screen.",
        variables=[query_var("job", "Fraud API", "label_values(http_requests_total, job)")],
        links=[{"title": "Platform & cost", "url": "/d/zero2ai-platform-cost", "type": "link"}],
    )


def platform_cost() -> dict:
    cpu_req = 'sum(kube_pod_container_resource_requests{resource="cpu"})'
    cpu_alloc = 'sum(kube_node_status_allocatable{resource="cpu"})'
    mem_req = 'sum(kube_pod_container_resource_requests{resource="memory"})'
    mem_alloc = 'sum(kube_node_status_allocatable{resource="memory"})'
    nodes_cost = "count(kube_node_info) * $node_price"
    share = f"scalar({cpu_alloc})"
    app_cost = f'(sum(kube_pod_container_resource_requests{{resource="cpu",{NS}}}) / {share}) * scalar({nodes_cost})'
    capacity = Row(
        "Capacity: how full is the cluster?",
        [
            stat("Nodes", q("count(kube_node_info)"), width=4),
            stat(
                "CPU booked",
                q(f"{cpu_req} / {cpu_alloc}"),
                unit="percentunit",
                width=4,
                thresholds=[(None, "green"), (0.7, "orange"), (0.85, "red")],
                description="Requests / allocatable. Above ~85% new pods wait for the autoscaler.",
            ),
            stat(
                "Memory booked",
                q(f"{mem_req} / {mem_alloc}"),
                unit="percentunit",
                width=4,
                thresholds=[(None, "green"), (0.7, "orange"), (0.85, "red")],
            ),
            timeseries(
                "CPU actually used, by namespace",
                q(
                    'sum by (namespace) (rate(container_cpu_usage_seconds_total{container!=""}[5m]))',
                    "{{namespace}}",
                ),
                unit="short",
                width=12,
                description="Cores. Compare with what each namespace books.",
            ),
        ],
    )
    cost = Row(
        "Cost (estimate from CPU bookings x node price)",
        [
            stat("Cluster nodes, per hour", q(nodes_cost), unit="currencyUSD", width=6),
            stat(
                "Fraud-Check Bank apps, per hour",
                q(app_cost),
                unit="currencyUSD",
                width=6,
                description="Share of booked CPU in namespace zero2ai x the nodes' price.",
            ),
            stat(
                "Cost per 1,000 fraud checks",
                q(
                    f"({app_cost}) / clamp_min(sum(increase(fraud_predictions_total[1h])) / 1000, 1e-9)"
                ),
                unit="currencyUSD",
                width=6,
                description="The unit cost. Falls when traffic grows on the same pods; rises with idle capacity.",
            ),
            stat(
                "Booked but idle CPU",
                q(
                    f'1 - sum(rate(container_cpu_usage_seconds_total{{container!=""}}[5m])) / {cpu_req}'
                ),
                unit="percentunit",
                width=6,
                thresholds=[(None, "green"), (0.6, "orange"), (0.8, "red")],
                description="High = requests are bigger than needed: money paid for nothing.",
            ),
            timeseries(
                "Estimated cost per hour, by namespace",
                q(
                    f'sum by (namespace) (kube_pod_container_resource_requests{{resource="cpu"}}) / {share} * scalar({nodes_cost})',
                    "{{namespace}}",
                ),
                unit="currencyUSD",
                width=16,
            ),
            text(
                "How good is this estimate?",
                "It splits the **node** price by **booked CPU**. It leaves out the control plane, load "
                "balancers, NAT, storage and data transfer. The AWS bill (Cost Explorer, tag `Project=zero2ai`) "
                "is the truth; **OpenCost** does this per pod with real prices (see Stage 4).",
                width=8,
                height=7,
            ),
        ],
    )
    opencost = Row(
        "Real prices (OpenCost, Stage 4)",
        [
            stat(
                "Nodes per hour, list price",
                q("sum(node_total_hourly_cost)"),
                unit="currencyUSD",
                width=6,
                description="OpenCost reads each node's instance type and the cloud's public price list.",
            ),
            stat(
                "Fraud-Check Bank apps per hour",
                q(
                    f"sum(container_cpu_allocation{{{NS}}} * on(node) group_left() node_cpu_hourly_cost)"
                    f" + sum(container_memory_allocation_bytes{{{NS}}} / 1024^3 * on(node) group_left() node_ram_hourly_cost)"
                ),
                unit="currencyUSD",
                width=6,
                description="CPU and memory allocated to namespace zero2ai, at each node's real price.",
            ),
            text(
                "Empty until Stage 4",
                "These two numbers come from **OpenCost** (`make harden` installs it). "
                "Compare them with the estimate above: how far off was CPU-bookings x one price?",
                width=12,
            ),
        ],
    )
    observability = Row(
        "The cost of watching",
        [
            timeseries(
                "Time series Prometheus keeps in memory",
                q("prometheus_tsdb_head_series"),
                width=12,
                description="Grows with labels x pods. A label with user IDs would explode this.",
            ),
            timeseries("Scrape targets up", q("sum by (job) (up)", "{{job}}"), width=12),
        ],
    )
    return dashboard(
        "zero2ai-platform-cost",
        "Zero2AI Platform & Cost",
        [capacity, cost, opencost, observability],
        description="How full is the cluster, and what does a fraud check cost? Estimates; the bill is the truth.",
        variables=[constant_var("node_price", "Node price per hour (USD)*", NODE_PRICE_PER_HOUR)],
        links=[{"title": "Control room", "url": "/d/zero2ai-control-room", "type": "link"}],
    )


ALL = {"control-room": control_room, "platform-cost": platform_cost}
