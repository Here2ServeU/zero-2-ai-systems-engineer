"""A tiny Kubernetes API client using the pod's own service account.

Only the calls the night guard needs, so it's easy to see exactly what RBAC
it must be given (stage-4-harden/values.yaml lists the same verbs):

  get/patch   horizontalpodautoscalers/<target>     read the ceiling, raise minReplicas
  get/patch   deployments/<target> and /scale       read/raise replicas, store the cooldown note
  get         configmaps/aiops-control              the human kill switch
  create      events                                the audit trail, visible in kubectl describe
"""

from __future__ import annotations

import datetime as dt
import json
import os
import ssl
import urllib.error
import urllib.request
import uuid

SA = "/var/run/secrets/kubernetes.io/serviceaccount"
API = "https://kubernetes.default.svc"
LAST_ACTION = "aiops.zero2ai.io/last-action"


class KubeClient:
    def __init__(self, namespace: str, api: str = API, sa_dir: str = SA):
        self.ns = namespace
        self.api = api
        with open(f"{sa_dir}/token") as f:
            self._token = f.read().strip()
        ca = f"{sa_dir}/ca.crt"
        self._ctx = ssl.create_default_context(cafile=ca if os.path.exists(ca) else None)

    def _call(self, method: str, path: str, body: dict | None = None, patch: bool = False):
        headers = {"Authorization": f"Bearer {self._token}", "Accept": "application/json"}
        if body is not None:
            headers["Content-Type"] = (
                "application/merge-patch+json" if patch else "application/json"
            )
        req = urllib.request.Request(  # noqa: S310 (in-cluster API address)
            self.api + path,
            method=method,
            data=json.dumps(body).encode() if body is not None else None,
            headers=headers,
        )
        try:
            with urllib.request.urlopen(req, context=self._ctx, timeout=20) as r:  # noqa: S310
                return r.status, json.load(r)
        except urllib.error.HTTPError as e:
            return e.code, {}

    # ---- reads
    def hpa(self, name: str) -> dict | None:
        status, obj = self._call(
            "GET", f"/apis/autoscaling/v2/namespaces/{self.ns}/horizontalpodautoscalers/{name}"
        )
        return obj if status == 200 else None

    def deployment(self, name: str) -> dict | None:
        status, obj = self._call("GET", f"/apis/apps/v1/namespaces/{self.ns}/deployments/{name}")
        return obj if status == 200 else None

    def paused(self) -> bool:
        status, obj = self._call("GET", f"/api/v1/namespaces/{self.ns}/configmaps/aiops-control")
        return status == 200 and str(obj.get("data", {}).get("paused", "")).lower() == "true"

    # ---- writes
    def set_hpa_min(self, name: str, replicas: int, note: str) -> int:
        body = {"metadata": {"annotations": {LAST_ACTION: note}}, "spec": {"minReplicas": replicas}}
        status, _ = self._call(
            "PATCH",
            f"/apis/autoscaling/v2/namespaces/{self.ns}/horizontalpodautoscalers/{name}",
            body,
            patch=True,
        )
        return status

    def set_replicas(self, name: str, replicas: int, note: str) -> int:
        body = {"metadata": {"annotations": {LAST_ACTION: note}}, "spec": {"replicas": replicas}}
        status, _ = self._call(
            "PATCH", f"/apis/apps/v1/namespaces/{self.ns}/deployments/{name}", body, patch=True
        )
        return status

    def event(self, deployment: str, reason: str, message: str, warning: bool = False) -> int:
        now = dt.datetime.now(dt.UTC).strftime("%Y-%m-%dT%H:%M:%SZ")
        body = {
            "metadata": {
                "name": f"{deployment}.aiops-{uuid.uuid4().hex[:10]}",
                "namespace": self.ns,
            },
            "involvedObject": {
                "kind": "Deployment",
                "name": deployment,
                "namespace": self.ns,
                "apiVersion": "apps/v1",
            },
            "reason": reason,
            "message": message[:1000],
            "type": "Warning" if warning else "Normal",
            "source": {"component": "aiops-night-guard"},
            "firstTimestamp": now,
            "lastTimestamp": now,
            "count": 1,
        }
        status, _ = self._call("POST", f"/api/v1/namespaces/{self.ns}/events", body)
        return status
