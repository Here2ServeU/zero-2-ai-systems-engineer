#!/usr/bin/env bash
# Smoke test for the fraud API. Used by Stage 1 (laptop) and Stage 3 (cloud).
#   tests/smoke.sh http://localhost:5000
#   tests/smoke.sh http://54.1.2.3
# Waits up to WAIT_SECONDS for /health, then sends one prediction.
set -euo pipefail

BASE_URL="${1:?usage: smoke.sh <base-url>}"
WAIT_SECONDS="${WAIT_SECONDS:-300}"

echo "Waiting for ${BASE_URL}/health (up to ${WAIT_SECONDS}s)..."
deadline=$(( $(date +%s) + WAIT_SECONDS ))
until curl -fsS --max-time 5 "${BASE_URL}/health" >/dev/null 2>&1; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "FAIL: ${BASE_URL}/health did not answer in ${WAIT_SECONDS}s"
    exit 1
  fi
  sleep 5
done
echo "PASS: /health answered"

body='{"amount":950.0,"hour":3,"is_weekend":1,"amount_vs_avg":2.8,"is_large_txn":1,"is_late_night":1,"merch_txn_ct":4}'
response=$(curl -fsS --max-time 10 -X POST -H 'Content-Type: application/json' \
  -d "$body" "${BASE_URL}/predict")

if echo "$response" | grep -Eq '"label": ?"(FRAUD|LEGIT)"'; then
  echo "PASS: /predict answered: $response"
else
  echo "FAIL: unexpected /predict answer: $response"
  exit 1
fi
