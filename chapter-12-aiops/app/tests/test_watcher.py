import json

import pytest

from aiops import watcher
from aiops.kube import LAST_ACTION
from aiops.watcher import load_config, run

CLIMB = [45, 47, 48, 52, 60, 72, 85, 91, 95, 98]
FLAT = [45, 46, 44, 45, 47, 46, 45, 44, 46, 45]


class FakeSource:
    def __init__(self, a, b):
        self.series = [a, b]

    def range(self, query, minutes=15, step=60):
        return self.series.pop(0)


class FakeKube:
    def __init__(self, hpa=None, deployment=None, paused=False):
        self._hpa, self._deployment, self._paused = hpa, deployment, paused
        self.patches, self.events = [], []

    def hpa(self, name):
        return self._hpa

    def deployment(self, name):
        return self._deployment

    def paused(self):
        return self._paused

    def set_hpa_min(self, name, replicas, note):
        self.patches.append(("hpa", replicas, note))
        return 200

    def set_replicas(self, name, replicas, note):
        self.patches.append(("deployment", replicas, note))
        return 200

    def event(self, deployment, reason, message, warning=False):
        self.events.append((reason, message))
        return 201


def cfg(**env):
    return load_config({"MODE": "act", **env})


def test_stable_signals_do_nothing():
    kube = FakeKube(deployment={"spec": {"replicas": 2}, "metadata": {}})
    record = run(cfg(), FakeSource(FLAT, FLAT), kube, now=1000)
    assert record["status"] == "STABLE" and kube.patches == [] and kube.events == []


def test_warning_scales_the_deployment_and_leaves_a_note():
    kube = FakeKube(deployment={"spec": {"replicas": 2}, "metadata": {}})
    record = run(cfg(), FakeSource(CLIMB, FLAT), kube, now=1000)
    assert record["decision"] == "act" and record["applied"] is True
    assert kube.patches == [("deployment", 3, "1000 raised 2->3")]
    assert kube.events[0][0] == "AIOpsAct"


def test_with_an_hpa_it_raises_min_replicas_instead():
    hpa = {"spec": {"minReplicas": 2, "maxReplicas": 6}, "metadata": {}}
    kube = FakeKube(hpa=hpa, deployment={"spec": {"replicas": 2}, "metadata": {}})
    run(cfg(), FakeSource(CLIMB, FLAT), kube, now=1000)
    assert kube.patches[0][:2] == ("hpa", 3)


def test_cooldown_is_read_from_the_note_left_last_time():
    hpa = {
        "spec": {"minReplicas": 3, "maxReplicas": 6},
        "metadata": {"annotations": {LAST_ACTION: "900 raised 2->3"}},
    }
    kube = FakeKube(hpa=hpa)
    record = run(cfg(), FakeSource(CLIMB, FLAT), kube, now=1000)
    assert record["decision"] == "skip" and kube.patches == []
    assert kube.events[0][0] == "AIOpsSkip"


def test_report_mode_never_patches():
    kube = FakeKube(deployment={"spec": {"replicas": 2}, "metadata": {}})
    record = run(load_config({"MODE": "report"}), FakeSource(CLIMB, FLAT), kube, now=1000)
    assert record["decision"] == "propose" and kube.patches == []


def test_outside_a_cluster_it_only_reports():
    record = run(cfg(), FakeSource(CLIMB, FLAT), kube=None, now=1000)
    assert record["decision"] == "propose" and "no Kubernetes access" in record["reason"]


def test_not_enough_data_is_not_an_emergency():
    record = run(cfg(), FakeSource([1, 2], [1, 2]), FakeKube(), now=1000)
    assert record["decision"] == "skip" and record["status"] == "STABLE"


def test_missing_target_is_reported_not_crashed():
    record = run(cfg(), FakeSource(CLIMB, FLAT), FakeKube(), now=1000)
    assert record["decision"] == "skip" and "cannot read" in record["reason"]


def test_old_allow_scale_setting_still_means_act():
    assert load_config({"ALLOW_SCALE": "true"}).policy.mode == "act"
    assert load_config({}).policy.mode == "report"


def test_bad_mode_is_refused():
    with pytest.raises(ValueError):
        load_config({"MODE": "yolo"})


def test_app_signals_and_custom_queries():
    c = load_config({"SIGNALS": "app", "SIGNAL_B_QUERY": "up", "SIGNAL_B_NAME": "Up"})
    assert c.queries["a"][0] == "Requests/s"
    assert c.queries["b"] == ("Up", "up")


def test_main_prints_one_json_line_and_fails_loudly_without_prometheus(capsys, monkeypatch):
    monkeypatch.setenv("PROMETHEUS_URL", "http://127.0.0.1:9")
    monkeypatch.setattr(watcher, "in_cluster", lambda: False)
    assert watcher.main() == 1
    assert "cannot read Prometheus" in json.loads(capsys.readouterr().out)["error"]
