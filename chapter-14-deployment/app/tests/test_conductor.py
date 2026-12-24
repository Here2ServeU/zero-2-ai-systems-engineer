import json

from kitchen import conductor
from kitchen.analysis import Measurement

HEALTHY = Measurement(200, 0, 0.04)
BROKEN = Measurement(200, 40, 0.04)
QUIET = Measurement(3, 0, 0.04)


def kitchen(measurements, smoke=True):
    weights, lines = [], []
    feed = iter(measurements)
    k = conductor.Kitchen(
        set_weight=weights.append,
        measure=lambda: next(feed),
        wait=lambda _s: None,
        smoke=lambda: smoke,
        log=lines.append,
    )
    return k, weights, lines


def test_a_good_release_walks_every_step_to_100():
    k, weights, _ = kitchen([HEALTHY] * 3)
    code, summary = conductor.canary(k)
    assert code == conductor.EXIT_PROMOTED
    assert weights == [10, 25, 50, 100]
    assert summary == {"decision": "promoted", "steps": [10, 25, 50, 100]}


def test_a_broken_release_stops_at_the_first_step_and_rolls_back():
    k, weights, lines = kitchen([BROKEN])
    code, summary = conductor.canary(k)
    assert code == conductor.EXIT_ROLLED_BACK
    assert weights == [10, 0]  # only 10% of customers ever saw it
    assert summary["failed_at"] == 10
    assert any("ROLLED BACK" in line for line in lines)


def test_breaking_later_still_rolls_back():
    k, weights, _ = kitchen([HEALTHY, HEALTHY, BROKEN])
    code, _ = conductor.canary(k)
    assert (code, weights) == (conductor.EXIT_ROLLED_BACK, [10, 25, 50, 0])


def test_too_little_traffic_pauses_instead_of_guessing():
    k, weights, _ = kitchen([QUIET, QUIET, QUIET])
    code, summary = conductor.canary(k)
    assert code == conductor.EXIT_PAUSED
    assert weights == [10]  # holds where it is
    assert summary == {"decision": "paused", "at": 10}


def test_one_quiet_check_then_traffic_carries_on():
    k, weights, _ = kitchen([QUIET, HEALTHY, HEALTHY, HEALTHY])
    assert conductor.canary(k)[0] == conductor.EXIT_PROMOTED


def test_bluegreen_switch_and_switch_back():
    k, weights, _ = kitchen([HEALTHY])
    assert conductor.bluegreen(k)[0] == conductor.EXIT_PROMOTED
    assert weights == [0, 100]

    k, weights, _ = kitchen([BROKEN])
    code, summary = conductor.bluegreen(k)
    assert (code, weights, summary["failed_at"]) == (
        conductor.EXIT_ROLLED_BACK,
        [0, 100, 0],
        "after_switch",
    )


def test_bluegreen_green_that_fails_its_own_test_never_gets_customers():
    k, weights, _ = kitchen([], smoke=False)
    code, summary = conductor.bluegreen(k)
    assert (code, weights, summary["failed_at"]) == (conductor.EXIT_ROLLED_BACK, [0], "preview")


def test_each_step_waits_at_least_as_long_as_it_measures(monkeypatch):
    monkeypatch.delenv("STEP_SECONDS", raising=False)
    asked = {}
    monkeypatch.setattr(conductor.prom, "measure", lambda *_a, **kw: asked.update(kw))
    k = conductor._laptop_kitchen()
    k.measure()
    assert asked["window"] == f"{conductor.WINDOW_SECONDS}s"
    assert k.step_seconds >= conductor.WINDOW_SECONDS


def test_main_reset_writes_an_all_stable_config(tmp_path, monkeypatch, capsys):
    conf = tmp_path / "nginx.conf"
    monkeypatch.setenv("ROUTER_CONF", str(conf))
    monkeypatch.setenv("RELOAD_CMD", "true")
    assert conductor.main(["reset"]) == 0
    assert "Canary share: 0%" in conf.read_text()
    assert conductor.main(["dance"]) == 2


def test_main_rolls_back_when_prometheus_is_unreachable(tmp_path, monkeypatch, capsys):
    conf = tmp_path / "nginx.conf"
    monkeypatch.setenv("ROUTER_CONF", str(conf))
    monkeypatch.setenv("PROMETHEUS_URL", "http://127.0.0.1:9")
    monkeypatch.setenv("STEP_SECONDS", "0")
    assert conductor.main(["canary"]) == conductor.EXIT_ROLLED_BACK
    assert "Canary share: 0%" in conf.read_text()
    assert "Rolled back to be safe" in capsys.readouterr().out


def test_main_prints_a_json_summary(tmp_path, monkeypatch, capsys):
    monkeypatch.setenv("ROUTER_CONF", str(tmp_path / "nginx.conf"))
    monkeypatch.setattr(conductor.prom, "measure", lambda *a, **kw: HEALTHY)
    monkeypatch.setenv("STEP_SECONDS", "0")
    assert conductor.main(["canary"]) == 0
    assert json.loads(capsys.readouterr().out.strip().splitlines()[-1])["decision"] == "promoted"
