"""Gunicorn runs several workers; /metrics must add up all of them."""

import os
import subprocess
import sys
import textwrap


def test_metrics_from_two_processes_are_summed(tmp_path):
    script = textwrap.dedent(
        """
        import os, sys
        from fraud_api import metrics
        metrics.HTTP_REQUESTS.labels("GET", "/health", "200").inc(int(sys.argv[1]))
        """
    )
    env = {**os.environ, "PROMETHEUS_MULTIPROC_DIR": str(tmp_path), "PYTHONPATH": os.getcwd()}
    for count in ("2", "3"):  # two separate "workers"
        subprocess.run([sys.executable, "-c", script, count], env=env, check=True)  # noqa: S603

    reader = textwrap.dedent(
        """
        from fraud_api import metrics
        body, _ = metrics.render()
        print(body.decode())
        """
    )
    out = subprocess.run(  # noqa: S603
        [sys.executable, "-c", reader], env=env, check=True, capture_output=True, text=True
    ).stdout
    assert 'http_requests_total{method="GET",route="/health",status="200"} 5.0' in out
