"""Gunicorn: the production web server that runs the Flask app.

Chapter 11 adds prometheus_client's multiprocess hooks: each worker process
writes its counters to files in PROMETHEUS_MULTIPROC_DIR, /metrics adds them
up, and a worker that exits is marked dead so its live gauges disappear.
"""

import os
import shutil

bind = f"0.0.0.0:{os.environ.get('PORT', '8000')}"
workers = int(os.environ.get("WEB_CONCURRENCY", "2"))
threads = 2
timeout = 30
graceful_timeout = 20  # finish in-flight requests on SIGTERM
keepalive = 5
accesslog = None  # the app writes its own JSON request logs
errorlog = "-"
wsgi_app = "fraud_api:create_app()"


def on_starting(server):
    """Start every run with an empty metrics folder (stale files = wrong numbers)."""
    path = os.environ.get("PROMETHEUS_MULTIPROC_DIR")
    if path:
        shutil.rmtree(path, ignore_errors=True)
        os.makedirs(path, exist_ok=True)


def child_exit(server, worker):
    if os.environ.get("PROMETHEUS_MULTIPROC_DIR"):
        from prometheus_client import multiprocess

        multiprocess.mark_process_dead(worker.pid)
