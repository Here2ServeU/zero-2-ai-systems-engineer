"""The model registry in MLflow: which model version is serving, and moving that label safely.

Three labels (MLflow calls them *aliases*) on versions of one registered model:

- ``champion``  the version customers get today. Chapter 14 deploys this one.
- ``candidate`` passed every gate, waiting for a human to approve (Stage 4).
- ``previous``  the champion before the last promotion: one command to roll back.

Moving a label is instant and doesn't copy any files, so promotion and
rollback are both one small, auditable API call.
"""

from __future__ import annotations

from dataclasses import dataclass

import mlflow
from mlflow.exceptions import MlflowException
from mlflow.tracking import MlflowClient

CHAMPION, CANDIDATE, PREVIOUS = "champion", "candidate", "previous"


@dataclass
class Champion:
    version: str
    model: object
    trained_on: str  # data source the champion learned from (the drift reference)


def version_for(client: MlflowClient, name: str, alias: str):
    """The model version that has this alias, or None."""
    try:
        return client.get_model_version_by_alias(name, alias)
    except MlflowException:
        return None


def load_champion(client: MlflowClient, name: str) -> Champion | None:
    mv = version_for(client, name, CHAMPION)
    if mv is None:
        return None
    model = mlflow.sklearn.load_model(f"models:/{name}@{CHAMPION}")
    return Champion(str(mv.version), model, mv.tags.get("training_data", ""))


def register(model_uri: str, name: str, tags: dict[str, str]) -> str:
    mv = mlflow.register_model(model_uri, name, tags=tags)
    return str(mv.version)


def promote(client: MlflowClient, name: str, version: str) -> str | None:
    """Make ``version`` the champion; the old champion becomes ``previous``."""
    old = version_for(client, name, CHAMPION)
    if old is not None and str(old.version) == str(version):
        return str(old.version)
    if old is not None:
        client.set_registered_model_alias(name, PREVIOUS, old.version)
    client.set_registered_model_alias(name, CHAMPION, version)
    candidate = version_for(client, name, CANDIDATE)
    if candidate is not None and str(candidate.version) == str(version):
        client.delete_registered_model_alias(name, CANDIDATE)
    return str(old.version) if old is not None else None


def propose(client: MlflowClient, name: str, version: str) -> None:
    client.set_registered_model_alias(name, CANDIDATE, version)


def rollback(client: MlflowClient, name: str) -> tuple[str, str]:
    """Swap champion and previous. Returns (new champion, now previous)."""
    current = version_for(client, name, CHAMPION)
    previous = version_for(client, name, PREVIOUS)
    if current is None or previous is None:
        raise RuntimeError("nothing to roll back to: no 'previous' version yet")
    client.set_registered_model_alias(name, CHAMPION, previous.version)
    client.set_registered_model_alias(name, PREVIOUS, current.version)
    return str(previous.version), str(current.version)
