"""Turn the Helm-values SLO file into other formats.

    python stage-2-cloud-ready/render_rules.py         > stage-1-local/rules.generated.yaml   (plain Prometheus)
    python stage-2-cloud-ready/render_rules.py --gmp   > rules-gmp.yaml   (Google Managed Prometheus "Rules" resource)

One source of truth (slo-rules.yaml); the laptop Prometheus, promtool and the
cloud all run exactly the same rules.
"""

import pathlib
import sys

import yaml

SOURCE = pathlib.Path(__file__).with_name("slo-rules.yaml")


def main(argv: list[str]) -> int:
    values = yaml.safe_load(SOURCE.read_text())
    groups = values["prometheusRule"]["groups"]
    sys.stdout.write("# GENERATED from stage-2-cloud-ready/slo-rules.yaml. Do not edit.\n")
    if "--gmp" in argv:
        doc = {
            "apiVersion": "monitoring.googleapis.com/v1",
            "kind": "Rules",
            "metadata": {"name": "fraud-api-slo", "namespace": "zero2ai"},
            "spec": {"groups": groups},
        }
    else:
        doc = {"groups": groups}
    yaml.safe_dump(doc, sys.stdout, sort_keys=False, width=120)
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
