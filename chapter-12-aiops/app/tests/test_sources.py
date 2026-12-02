import json
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

from aiops.sources import PrometheusSource, kubernetes_queries


class FakePrometheus(BaseHTTPRequestHandler):
    def do_GET(self):
        body = {
            "data": {"result": [{"values": [[1, "1.5"], [2, "NaN"], [3, "2.25"], [4, "+Inf"]]}]}
        }
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps(body).encode())

    def log_message(self, *args):
        pass


def test_range_skips_gaps():
    server = HTTPServer(("127.0.0.1", 0), FakePrometheus)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        values = PrometheusSource(f"http://127.0.0.1:{server.server_port}").range("up")
    finally:
        server.shutdown()
    assert values == [1.5, 2.25]


def test_kubernetes_queries_only_match_the_target_pods():
    q = kubernetes_queries("zero2ai", "metrics-api")
    assert 'pod=~"metrics-api-[a-z0-9]+-[a-z0-9]+"' in q["a"][1]
    assert 'namespace="zero2ai"' in q["b"][1]
