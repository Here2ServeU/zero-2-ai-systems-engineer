#!/usr/bin/env bash
# Stage 1: run EXACTLY what the robot inspector runs, on your laptop, first.
# If this is green, the robot will be green too.
#
#   bash stage-1-local/check.sh          (or: make check)
#
# Required: python3 (3.12+), docker.  Optional (skipped if missing): gitleaks, actionlint, grype.
set -euo pipefail

CH09="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$CH09/.." && pwd)"
APP="$CH09/app"
VENV="$CH09/.venv"
IMAGE="zero2ai-fraud-api:ch09-local"

step() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
skip() { printf '   skipped: %s\n' "$*"; }

step "1/7 Python tools (in a private virtual environment)"
if [ ! -x "$VENV/bin/python" ]; then python3 -m venv "$VENV"; fi
"$VENV/bin/pip" install -q -r "$APP/requirements-dev.txt"

cd "$APP"
step "2/7 Lint: ruff check (bugs, security smells, import order)"
"$VENV/bin/ruff" check .

step "3/7 Format: ruff format --check (one style for everyone)"
"$VENV/bin/ruff" format --check .

step "4/7 Tests: pytest with coverage"
"$VENV/bin/pytest"

step "5/7 Dependencies: pip-audit (known vulnerabilities)"
"$VENV/bin/pip-audit" -r requirements.txt

step "6/7 Secrets and workflow files"
if command -v gitleaks >/dev/null; then gitleaks detect --source "$REPO" --no-banner --redact; else skip "gitleaks not installed (brew install gitleaks)"; fi
if command -v actionlint >/dev/null; then (cd "$REPO" && actionlint .github/workflows/ch09-*.yml); else skip "actionlint not installed (brew install actionlint)"; fi

step "7/7 Container: build the image (and scan it if grype is installed)"
if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
  docker build -q -t "$IMAGE" "$APP" >/dev/null
  echo "   built $IMAGE"
  if command -v grype >/dev/null; then grype "$IMAGE" --fail-on high; else skip "grype not installed (brew install grype)"; fi
else
  skip "docker is not running"
fi

printf '\n\033[32mStage 1 checks: GREEN\033[0m (the robot will run the same steps)\n'
