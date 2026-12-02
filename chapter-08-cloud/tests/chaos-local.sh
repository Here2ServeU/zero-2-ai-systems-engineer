#!/usr/bin/env bash
# Stage 1 chaos test: kill one teller while visitors keep arriving.
# Expected: the load loop reports 0 failures, and Docker restarts the teller.
set -euo pipefail
cd "$(dirname "$0")/../stage-1-local"

victim=$(docker compose ps -q fraud-api | head -n 1)
[ -n "$victim" ] || { echo "Nothing running. Run 'make local' first."; exit 1; }

bash ../tests/load-loop.sh http://localhost:8080 20 &
loop=$!

sleep 5
echo ">>> stopping teller ${victim:0:12}"
docker kill "$victim" >/dev/null

wait "$loop"
echo ">>> tellers running now: $(docker compose ps -q fraud-api | wc -l | tr -d ' ') of 3"
echo ">>> replacing the lost teller (an Auto Scaling group does this for you in AWS)"
docker compose up -d --scale fraud-api=3 >/dev/null 2>&1
echo ">>> tellers running now: $(docker compose ps -q fraud-api | wc -l | tr -d ' ') of 3"
