"""Look at and move the registry labels by hand.

python -m retrain.models status
python -m retrain.models approve <version>   # candidate -> champion (Stage 4's human step)
python -m retrain.models rollback            # champion <-> previous
"""

from __future__ import annotations

import sys

from mlflow.tracking import MlflowClient

from . import registry
from .pipeline import _env


def status(client: MlflowClient, name: str) -> None:
    print(f"Model: {name}")
    for alias in (registry.CHAMPION, registry.CANDIDATE, registry.PREVIOUS):
        mv = registry.version_for(client, name, alias)
        if mv is None:
            print(f"  {alias:<10} -")
            continue
        t = mv.tags
        print(
            f"  {alias:<10} v{mv.version}  recall={t.get('recall', '?')} "
            f"precision={t.get('precision', '?')} trigger={t.get('trigger', '?')} "
            f"data={t.get('data_fingerprint', '?')} code={t.get('git_sha', '?')}"
        )


def approve(client: MlflowClient, name: str, version: str) -> None:
    candidate = registry.version_for(client, name, registry.CANDIDATE)
    if candidate is None or str(candidate.version) != str(version):
        have = f"v{candidate.version}" if candidate else "none"
        raise SystemExit(f"v{version} is not the candidate (candidate: {have}). Nothing changed.")
    previous = registry.promote(client, name, version)
    print(f"v{version} is now champion (previous: v{previous})")


def main(argv: list[str]) -> int:
    client = MlflowClient()
    name = _env("MODEL_NAME", "FraudDetectionModel")
    if argv[:1] == ["status"]:
        status(client, name)
    elif argv[:1] == ["approve"] and len(argv) == 2:
        approve(client, name, argv[1])
    elif argv[:1] == ["rollback"]:
        try:
            now, before = registry.rollback(client, name)
        except RuntimeError as exc:
            raise SystemExit(f"{exc}. Nothing changed.") from exc
        print(f"Rolled back: v{now} is champion again (v{before} is now previous)")
    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
