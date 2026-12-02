"""One retraining run: check the weather, retrain if it changed, promote only through the gates.

    python -m retrain.pipeline

Settings come from environment variables (so a CronJob can set them):

  MLFLOW_TRACKING_URI   where runs and models are recorded      (default: ./mlruns, a folder)
  MODEL_NAME            registered model name                   (FraudDetectionModel)
  REFERENCE_DATA        data for the very first model           (synthetic:baseline)
  CURRENT_DATA          recent labelled transactions            (synthetic:shifted)
  FORCE_RETRAIN         retrain even without drift              (false)
  PROMOTE_MODE          auto: passing models become champion    (auto)
                        approve: they become candidate; a human runs `make approve`
  PSI_WATCH, PSI_DRIFT  drift thresholds                        (0.1, 0.2)
  MIN_RECALL, MIN_PRECISION                                     (0.70, 0.30)

It prints one JSON line (the audit record) and exits with:
  0  nothing to do, promoted, or waiting for approval
  2  a new model was trained but REJECTED by a gate (the old champion keeps serving)
  1  something broke (bad data source, MLflow unreachable, ...)
"""

from __future__ import annotations

import json
import os
import sys
import tempfile
from pathlib import Path

import mlflow
from mlflow.models import infer_signature
from mlflow.tracking import MlflowClient

from . import data, drift, gates, registry, train

EXPERIMENT = "fraud-retraining"
EXIT_OK, EXIT_ERROR, EXIT_REJECTED = 0, 1, 2
# The only non-standard type inside a decision tree. Reviewed: it's sklearn's own node table.
SKOPS_TRUSTED = ["sklearn.tree._tree.Tree"]


def _env(name: str, default: str) -> str:
    return os.environ.get(name, default).strip() or default


def _flag(name: str) -> bool:
    return _env(name, "false").lower() in {"1", "true", "yes"}


def settings() -> dict:
    mode = _env("PROMOTE_MODE", "auto")
    if mode not in {"auto", "approve"}:
        raise ValueError(f"PROMOTE_MODE must be auto or approve, got {mode!r}")
    return {
        "model_name": _env("MODEL_NAME", "FraudDetectionModel"),
        "reference": _env("REFERENCE_DATA", "synthetic:baseline"),
        "current": _env("CURRENT_DATA", "synthetic:shifted"),
        "force": _flag("FORCE_RETRAIN"),
        "mode": mode,
        "thresholds": gates.Thresholds(
            min_recall=float(_env("MIN_RECALL", "0.70")),
            min_precision=float(_env("MIN_PRECISION", "0.30")),
        ),
        "psi_watch": float(_env("PSI_WATCH", "0.1")),
        "psi_drift": float(_env("PSI_DRIFT", "0.2")),
        "git_sha": _env("GIT_SHA", "unknown"),
    }


def _log_json(obj, filename: str) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / filename
        path.write_text(json.dumps(obj, indent=2, default=str))
        mlflow.log_artifact(str(path))


def run(cfg: dict) -> tuple[int, dict]:
    client = MlflowClient()
    name = cfg["model_name"]
    champion = registry.load_champion(client, name)
    # Compare today's data with what the CHAMPION learned from (recorded on its
    # version when it was registered), not with a fixed file: after a retrain,
    # the new world becomes the new normal. Seeds 7 and 8 = never the same rows.
    ref_source = (champion.trained_on if champion else "") or cfg["reference"]
    reference = data.load(ref_source, seed=7)
    current = data.load(cfg["current"], seed=8)

    mlflow.set_experiment(EXPERIMENT)
    with mlflow.start_run() as active:
        summary: dict = {"run_id": active.info.run_id, "model": name, "mode": cfg["mode"]}
        mlflow.set_tags({"git_sha": cfg["git_sha"], "promote_mode": cfg["mode"]})
        mlflow.log_params({"reference_data": ref_source, "current_data": cfg["current"]})

        # 1. Check the weather (skipped for the very first model: nothing to compare).
        if champion is None:
            trigger, train_df, train_source = "bootstrap", reference, ref_source
        else:
            report = drift.check(
                reference, current, data.FEATURES, cfg["psi_watch"], cfg["psi_drift"]
            )
            _log_json(report.to_dict(), "drift_report.json")
            mlflow.log_metrics({f"psi_{f.feature}": f.psi for f in report.features})
            summary["drifted_features"] = report.drifted_features
            summary["champion_version"] = champion.version
            if not report.drifted and not cfg["force"]:
                mlflow.set_tags({"trigger": "schedule", "decision": "no_drift"})
                summary.update(decision="no_drift", reason="no feature reached PSI drift level")
                return EXIT_OK, summary
            trigger = "drift" if report.drifted else "forced"
            train_df, train_source = current, cfg["current"]
        mlflow.set_tag("trigger", trigger)
        summary["trigger"] = trigger

        # 2. Train a challenger and score it AND the champion on the same new rows.
        fingerprint = data.fingerprint(train_df)
        train_rows, test_rows = train.split(train_df)
        challenger = train.fit(train_rows)
        scores = train.evaluate(challenger, test_rows)
        champ_scores = train.evaluate(champion.model, test_rows) if champion else None
        mlflow.log_params({**train.PARAMS, "data_fingerprint": fingerprint, "rows": len(train_df)})
        mlflow.log_metrics({f"challenger_{k}": v for k, v in scores.items()})
        if champ_scores:
            mlflow.log_metrics({f"champion_{k}": v for k, v in champ_scores.items()})
        summary.update(challenger=scores, champion=champ_scores)

        # 3. The gates.
        checks = gates.data_gates(train_df, cfg["thresholds"]) + gates.model_gates(
            scores, champ_scores, cfg["thresholds"]
        )
        _log_json(gates.as_dicts(checks), "gates.json")
        summary["gates"] = {g.name: g.passed for g in checks}
        # Saved with skops, not pickle: loading a pickle can run any code hidden
        # in the file. skops refuses types it doesn't know unless we name them.
        example = test_rows[data.FEATURES].astype("float64")  # ints can't hold "missing"
        model_info = mlflow.sklearn.log_model(
            challenger,
            name="model",
            signature=infer_signature(example, challenger.predict(example)),
            input_example=example.head(2),
            skops_trusted_types=SKOPS_TRUSTED,
        )
        if not gates.all_passed(checks):
            failed = [f"{g.name}: {g.reason}" for g in checks if not g.passed]
            mlflow.set_tag("decision", "rejected")
            summary.update(decision="rejected", reason="; ".join(failed))
            return EXIT_REJECTED, summary

        # 4. Register, with lineage: which data, which code, which run.
        version = registry.register(
            model_info.model_uri,
            name,
            tags={
                "training_data": train_source,
                "data_fingerprint": fingerprint,
                "git_sha": cfg["git_sha"],
                "trigger": trigger,
                "recall": str(scores["recall"]),
                "precision": str(scores["precision"]),
            },
        )
        summary["version"] = version
        if cfg["mode"] == "approve" and champion is not None:
            registry.propose(client, name, version)
            mlflow.set_tag("decision", "awaiting_approval")
            summary.update(decision="awaiting_approval", alias=registry.CANDIDATE)
        else:
            previous = registry.promote(client, name, version)
            mlflow.set_tag("decision", "promoted")
            summary.update(decision="promoted", alias=registry.CHAMPION, previous=previous)
        return EXIT_OK, summary


def main() -> int:
    try:
        code, summary = run(settings())
    except Exception as exc:  # noqa: BLE001 - one clear line for the job log, then fail
        print(json.dumps({"decision": "error", "error": f"{type(exc).__name__}: {exc}"}))
        return EXIT_ERROR
    print(json.dumps(summary, default=str))
    return code


if __name__ == "__main__":
    sys.exit(main())
