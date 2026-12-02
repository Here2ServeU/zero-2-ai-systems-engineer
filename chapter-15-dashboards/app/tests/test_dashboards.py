"""Dashboards are code, so they get tests like code."""

import json
import re
from pathlib import Path

import pytest

from control_room import build, catalog, dashboards
from control_room.grafana import DS, all_panels

BUILT = Path(__file__).resolve().parents[2] / "stage-2-cloud-ready" / "dashboards"
DASHES = {name: make() for name, make in dashboards.ALL.items()}
NAME = re.compile(r"[a-zA-Z_:][a-zA-Z0-9_:]*")


def metric_names(expr: str) -> set[str]:
    """Identifiers in a query that are metrics: not functions, keywords, labels or values."""
    expr = re.sub(r'"[^"]*"', '""', expr)  # drop label values
    expr = re.sub(r"\{[^}]*\}", "{}", expr)  # drop label matchers
    grouping = r"\b(by|without|on|ignoring|group_left|group_right)\s*\([^)]*\)"
    expr = re.sub(grouping, "", expr)  # drop grouping and matching labels
    expr = re.sub(r"\[[^\]]*\]", "[]", expr)  # drop ranges
    expr = re.sub(r"\$\w+", "", expr)  # drop dashboard variables
    expr = re.sub(r"(?<![\w:])\d+(\.\d+)?(e[-+]?\d+)?", "", expr)  # drop numbers like 1e-9
    words = set(NAME.findall(expr)) - catalog.PROMQL_WORDS
    return {w for w in words if w.lower() not in {"inf", "nan"}}


@pytest.mark.parametrize("name", DASHES)
def test_committed_json_is_up_to_date(name):
    assert (BUILT / f"{name}.json").read_text() == build.render(name), "run: make dashboards"


@pytest.mark.parametrize("name", DASHES)
def test_every_metric_is_one_the_course_produces(name):
    unknown = {
        (p["title"], m)
        for p in all_panels(DASHES[name])
        for t in p.get("targets", [])
        for m in metric_names(t["expr"])
        if m not in catalog.METRICS
    }
    assert not unknown, f"metrics nobody produces (typo?): {sorted(unknown)}"


def test_the_metric_finder_finds_metrics_and_ignores_the_rest():
    expr = (
        'sum by (le) (rate(http_request_duration_seconds_bucket{job=~"$job",route="/predict"}[5m]))'
    )
    assert metric_names(expr) == {"http_request_duration_seconds_bucket"}
    assert metric_names("vector(0.3)") == set()
    assert metric_names("count(kube_node_info) * $node_price") == {"kube_node_info"}


@pytest.mark.parametrize("name", DASHES)
def test_shape(name):
    d = DASHES[name]
    panels = all_panels(d)
    ids = [p["id"] for p in d["panels"]]
    assert len(ids) == len(set(ids)), "panel ids must be unique"
    assert d["editable"] is False, "Git is the source of truth"
    assert {"zero2ai", "chapter-15"} <= set(d["tags"])
    assert d["templating"]["list"][0]["name"] == "datasource"
    for p in panels:
        x, w = p["gridPos"]["x"], p["gridPos"]["w"]
        assert 0 <= x and x + w <= 24, f"{p['title']} falls off the screen"
        if p["type"] != "text":
            assert p["datasource"] == DS, f"{p['title']}: hard-coded data source"
            assert p["targets"], f"{p['title']}: no query"


def test_no_two_panels_overlap():
    for d in DASHES.values():
        cells = set()
        for p in all_panels(d):
            g = p["gridPos"]
            box = {
                (x, y)
                for x in range(g["x"], g["x"] + g["w"])
                for y in range(g["y"], g["y"] + g["h"])
            }
            assert not (cells & box), f"{p['title']} overlaps another panel"
            cells |= box


def test_uids_are_unique_and_stable():
    uids = [d["uid"] for d in DASHES.values()]
    assert uids == ["zero2ai-control-room", "zero2ai-platform-cost"]


def test_slo_numbers_match_chapter_11():
    assert (dashboards.SLO_ERROR_RATIO, dashboards.SLO_LATENCY_S) == (0.005, 0.3)
    errors = next(p for p in all_panels(DASHES["control-room"]) if p["title"] == "Errors (5 min)")
    steps = errors["fieldConfig"]["defaults"]["thresholds"]["steps"]
    assert [s["value"] for s in steps] == [None, 0.005, 0.01]


def test_promql_check_file_replaces_variables():
    rules = build.promql_rules()
    assert "$job" not in rules and "$node_price" not in rules
    assert rules.count("record: dashboard:query:") == len(build.queries())


def test_cli(tmp_path, capsys):
    assert build.main([str(tmp_path)]) == 0
    assert json.loads((tmp_path / "control-room.json").read_text())["uid"] == "zero2ai-control-room"
    assert build.main(["--promql-check", str(tmp_path / "q.yaml")]) == 0
    assert build.main([]) == 2
