"""Gunicorn: the production web server that runs the Flask app.

Flask's built-in server (Chapter 06) is for development only. Gunicorn runs
several worker processes and shuts down gracefully when the platform asks.
"""

import os

bind = f"0.0.0.0:{os.environ.get('PORT', '8000')}"
workers = int(os.environ.get("WEB_CONCURRENCY", "2"))
threads = 2
timeout = 30
graceful_timeout = 20  # finish in-flight requests on SIGTERM
keepalive = 5
accesslog = None  # the app writes its own JSON request logs
errorlog = "-"
wsgi_app = "fraud_api:create_app()"
