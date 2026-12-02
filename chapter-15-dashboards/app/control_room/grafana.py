"""A tiny Grafana dashboard builder: just enough to write dashboards as readable Python.

Why not click dashboards together in the UI? A clicked dashboard lives only in
one Grafana's database: no review, no history, lost when the pod restarts.
These functions produce the same JSON Grafana would save, from code you can
review in a pull request.
"""

from __future__ import annotations

from dataclasses import dataclass, field

DS = {"type": "prometheus", "uid": "${datasource}"}  # chosen by a dashboard variable
GRID_WIDTH = 24


@dataclass
class Panel:
    title: str
    kind: str  # timeseries | stat | table | text
    targets: list[dict] = field(default_factory=list)
    unit: str = "short"
    width: int = 8
    height: int = 7
    description: str = ""
    thresholds: list[tuple[float | None, str]] | None = None
    options: dict = field(default_factory=dict)
    links: list[dict] = field(default_factory=list)

    def exprs(self) -> list[str]:
        return [t["expr"] for t in self.targets]


def q(expr: str, legend: str = "") -> dict:
    return {"expr": expr, "legendFormat": legend or "__auto", "datasource": DS}


def timeseries(title: str, *targets: dict, unit: str = "short", **kw) -> Panel:
    return Panel(title, "timeseries", list(targets), unit=unit, **kw)


def stat(title: str, target: dict, unit: str = "short", **kw) -> Panel:
    kw.setdefault("width", 4)
    kw.setdefault("height", 4)
    return Panel(title, "stat", [target], unit=unit, **kw)


def table(title: str, target: dict, **kw) -> Panel:
    return Panel(title, "table", [{**target, "format": "table", "instant": True}], **kw)


def text(title: str, markdown: str, **kw) -> Panel:
    kw.setdefault("height", 4)
    return Panel(title, "text", options={"mode": "markdown", "content": markdown}, **kw)


@dataclass
class Row:
    title: str
    panels: list[Panel]


def _thresholds(steps: list[tuple[float | None, str]] | None) -> dict:
    steps = steps or [(None, "green")]
    return {"mode": "absolute", "steps": [{"value": v, "color": c} for v, c in steps]}


def _panel_json(p: Panel, pid: int, x: int, y: int) -> dict:
    out: dict = {
        "id": pid,
        "type": p.kind,
        "title": p.title,
        "description": p.description,
        "gridPos": {"x": x, "y": y, "w": p.width, "h": p.height},
    }
    if p.kind == "text":
        out["options"] = p.options
        return out
    out.update(
        datasource=DS,
        targets=[{**t, "refId": chr(ord("A") + i)} for i, t in enumerate(p.targets)],
        fieldConfig={
            "defaults": {"unit": p.unit, "thresholds": _thresholds(p.thresholds)},
            "overrides": [],
        },
        options=p.options,
    )
    if p.thresholds:
        out["fieldConfig"]["defaults"]["color"] = {"mode": "thresholds"}
    if p.links:
        out["links"] = p.links
    return out


def dashboard(
    uid: str,
    title: str,
    rows: list[Row],
    description: str,
    variables: list[dict] | None = None,
    links: list[dict] | None = None,
) -> dict:
    """Lay panels out left to right, wrapping at 24 columns, one section per row."""
    panels, pid, y = [], 1, 0
    for row in rows:
        panels.append(
            {
                "id": pid,
                "type": "row",
                "title": row.title,
                "collapsed": False,
                "gridPos": {"x": 0, "y": y, "w": GRID_WIDTH, "h": 1},
                "panels": [],
            }
        )
        pid, y, x, line_h = pid + 1, y + 1, 0, 0
        for p in row.panels:
            if x + p.width > GRID_WIDTH:
                x, y, line_h = 0, y + line_h, 0
            panels.append(_panel_json(p, pid, x, y))
            pid, x, line_h = pid + 1, x + p.width, max(line_h, p.height)
        y += line_h
    return {
        "uid": uid,
        "title": title,
        "description": description,
        "tags": ["zero2ai", "chapter-15"],
        "timezone": "browser",
        "schemaVersion": 39,
        "version": 1,
        "editable": False,  # Git is the source of truth: change the code, not the screen
        "graphTooltip": 1,  # shared crosshair: hover one chart, see the same moment on all
        "time": {"from": "now-1h", "to": "now"},
        "refresh": "30s",
        "templating": {"list": [_datasource_var(), *(variables or [])]},
        "links": links or [],
        "panels": panels,
    }


def _datasource_var() -> dict:
    return {
        "name": "datasource",
        "label": "Data source",
        "type": "datasource",
        "query": "prometheus",
        "current": {},
        "hide": 0,
    }


def query_var(name: str, label: str, query: str, include_all: bool = True) -> dict:
    return {
        "name": name,
        "label": label,
        "type": "query",
        "datasource": DS,
        "query": {"query": query, "refId": name},
        "refresh": 2,  # re-read when the time range changes
        "includeAll": include_all,
        "multi": include_all,
        "current": {},
        "sort": 1,
    }


def constant_var(name: str, label: str, value: str) -> dict:
    """A number people can change at the top of the dashboard (e.g. a price)."""
    return {
        "name": name,
        "label": label,
        "type": "textbox",
        "query": value,
        "current": {"text": value, "value": value},
        "hide": 0,
    }


def all_panels(d: dict) -> list[dict]:
    return [p for p in d["panels"] if p["type"] != "row"]
