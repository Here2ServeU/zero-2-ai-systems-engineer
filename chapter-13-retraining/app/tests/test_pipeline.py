"""The whole story against a temporary MLflow: bootstrap, calm, storm, gates, approval, rollback."""

import json

import mlflow
import pytest
from mlflow.tracking import MlflowClient

from retrain import models, pipeline, registry

NAME = "FraudTest"


@pytest.fixture()
def tracking(tmp_path, monkeypatch):
    uri = f"sqlite:///{tmp_path}/mlflow.db"
    mlflow.set_tracking_uri(uri)
    monkeypatch.setenv("MLFLOW_TRACKING_URI", uri)
    monkeypatch.setenv("MODEL_NAME", NAME)
    monkeypatch.chdir(tmp_path)  # artifacts land in tmp_path/mlruns
    for var in ("FORCE_RETRAIN", "PROMOTE_MODE", "MIN_RECALL", "CURRENT_DATA"):
        monkeypatch.delenv(var, raising=False)
    yield MlflowClient()
    mlflow.set_tracking_uri(None)


def run_with(monkeypatch, **env):
    for k, v in env.items():
        monkeypatch.setenv(k, v)
    code, summary = pipeline.run(pipeline.settings())
    for k in env:
        monkeypatch.delenv(k)
    return code, summary


def alias(client, name):
    mv = registry.version_for(client, NAME, name)
    return str(mv.version) if mv else None


def test_the_weather_station_story(tracking, monkeypatch, capsys):
    client = tracking
    # 1. First run ever: train on the reference world and make it champion.
    code, s = run_with(monkeypatch, CURRENT_DATA="synthetic:baseline")
    assert (code, s["decision"], s["trigger"]) == (0, "promoted", "bootstrap")
    assert alias(client, "champion") == "1"
    v1 = client.get_model_version(NAME, "1")
    assert v1.tags["training_data"] == "synthetic:baseline"
    assert len(v1.tags["data_fingerprint"]) == 16

    # 2. A calm week: nothing to do.
    code, s = run_with(monkeypatch, CURRENT_DATA="synthetic:baseline")
    assert (code, s["decision"]) == (0, "no_drift")

    # 3. A stormy week, but the bar is set impossibly high: rejected, champion untouched.
    code, s = run_with(monkeypatch, CURRENT_DATA="synthetic:shifted", MIN_RECALL="0.99")
    assert (code, s["decision"]) == (pipeline.EXIT_REJECTED, "rejected")
    assert "recall_floor" in s["reason"]
    assert alias(client, "champion") == "1"

    # 4. Stage 4 mode: a passing model waits for a human.
    code, s = run_with(monkeypatch, CURRENT_DATA="synthetic:shifted", PROMOTE_MODE="approve")
    assert (code, s["decision"], s["alias"]) == (0, "awaiting_approval", "candidate")
    assert s["challenger"]["recall"] > s["champion"]["recall"]
    candidate = s["version"]
    assert alias(client, "champion") == "1"

    with pytest.raises(SystemExit, match="is not the candidate"):
        models.approve(client, NAME, "1")
    models.approve(client, NAME, candidate)
    assert (alias(client, "champion"), alias(client, "previous")) == (candidate, "1")
    assert alias(client, "candidate") is None

    # 5. Next week the new world is normal: compared against what the champion learned.
    code, s = run_with(monkeypatch, CURRENT_DATA="synthetic:shifted")
    assert s["decision"] == "no_drift"

    # 6. One command rolls back.
    models.main(["rollback"])
    assert (alias(client, "champion"), alias(client, "previous")) == ("1", candidate)
    models.main(["status"])
    assert "champion   v1" in capsys.readouterr().out

    # The audit trail: every run has a decision tag and the drift report is attached.
    runs = mlflow.search_runs(experiment_names=[pipeline.EXPERIMENT])
    assert set(runs["tags.decision"]) == {"promoted", "no_drift", "rejected", "awaiting_approval"}
    storm = runs[runs["tags.decision"] == "rejected"].iloc[0]
    files = [f.path for f in client.list_artifacts(storm["run_id"])]
    assert {"drift_report.json", "gates.json"} <= set(files)


def test_forced_retrain_without_drift(tracking, monkeypatch):
    run_with(monkeypatch, CURRENT_DATA="synthetic:baseline")
    code, s = run_with(monkeypatch, CURRENT_DATA="synthetic:baseline", FORCE_RETRAIN="true")
    assert (code, s["trigger"], s["decision"]) == (0, "forced", "promoted")


def test_main_prints_one_json_line_and_exit_codes(tracking, monkeypatch, capsys):
    monkeypatch.setenv("CURRENT_DATA", "synthetic:baseline")
    assert pipeline.main() == 0
    assert json.loads(capsys.readouterr().out)["decision"] == "promoted"

    monkeypatch.setenv("PROMOTE_MODE", "sometimes")
    assert pipeline.main() == pipeline.EXIT_ERROR
    assert "PROMOTE_MODE" in json.loads(capsys.readouterr().out)["error"]


def test_rollback_with_nothing_to_roll_back_to(tracking):
    with pytest.raises(SystemExit, match="nothing to roll back"):
        models.main(["rollback"])
    assert models.main(["dance"]) == 1
