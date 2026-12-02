"""gunicorn settings. One process with threads: the front door mostly waits for the library,
threads handle that well, and one process keeps the Prometheus counters in one place."""

bind = "0.0.0.0:8000"
workers = 1
threads = 8
timeout = 90
graceful_timeout = 30
accesslog = None  # the app logs one JSON line per request (without the question)
control_socket_disable = True  # no admin socket: nothing to attack, and the disk is read-only
