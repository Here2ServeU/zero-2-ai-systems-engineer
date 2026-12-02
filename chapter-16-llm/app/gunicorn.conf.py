"""gunicorn settings. One process with threads: LLM calls mostly wait on the network,
threads handle that well, and one process keeps the Prometheus counters in one place."""

bind = "0.0.0.0:8000"
workers = 1
threads = 16
timeout = 120          # a slow provider + retries can take a while; the gateway has its own deadline
graceful_timeout = 30
accesslog = None       # the app logs one JSON line per request (without the prompt)
control_socket_disable = True   # no admin socket: nothing to attack, and the disk is read-only
