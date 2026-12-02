import json

from aiops import demo, kube
from aiops.kube import LAST_ACTION, KubeClient


class FakeResponse:
    def __init__(self, status, body):
        self.status, self._body = status, body

    def read(self, *args):
        return json.dumps(self._body).encode()

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False


def client(tmp_path, monkeypatch, answers):
    (tmp_path / "token").write_text("secret-token\n")
    calls = []

    def fake_urlopen(req, context=None, timeout=None):
        calls.append(req)
        status, body = answers.pop(0)
        return FakeResponse(status, body)

    monkeypatch.setattr(kube.urllib.request, "urlopen", fake_urlopen)
    return KubeClient("zero2ai", sa_dir=str(tmp_path)), calls


def test_reads_use_the_service_account_token(tmp_path, monkeypatch):
    k, calls = client(tmp_path, monkeypatch, [(200, {"spec": {"minReplicas": 2}})])
    assert k.hpa("metrics-api")["spec"]["minReplicas"] == 2
    assert calls[0].get_header("Authorization") == "Bearer secret-token"
    assert calls[0].full_url.endswith("/namespaces/zero2ai/horizontalpodautoscalers/metrics-api")


def test_patch_sets_replicas_and_the_cooldown_note(tmp_path, monkeypatch):
    k, calls = client(tmp_path, monkeypatch, [(200, {})])
    assert k.set_replicas("metrics-api", 3, "1000 raised 2->3") == 200
    body = json.loads(calls[0].data)
    assert body["spec"]["replicas"] == 3
    assert body["metadata"]["annotations"][LAST_ACTION] == "1000 raised 2->3"
    assert calls[0].get_header("Content-type") == "application/merge-patch+json"


def test_kill_switch_reads_the_configmap(tmp_path, monkeypatch):
    k, _ = client(tmp_path, monkeypatch, [(200, {"data": {"paused": "true"}})])
    assert k.paused() is True


def test_event_is_an_audit_record_on_the_deployment(tmp_path, monkeypatch):
    k, calls = client(tmp_path, monkeypatch, [(201, {})])
    k.event("metrics-api", "AIOpsAct", "WARNING: CPU trend up -> act", warning=True)
    body = json.loads(calls[0].data)
    assert body["involvedObject"]["name"] == "metrics-api"
    assert body["type"] == "Warning" and body["source"]["component"] == "aiops-night-guard"


def test_demo_tells_the_whole_story(capsys):
    demo.main()
    out = capsys.readouterr().out
    assert "A quiet night" in out and "Status: STABLE" in out
    assert "needs a human" in out and "kill switch" in out
