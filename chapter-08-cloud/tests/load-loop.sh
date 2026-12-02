#!/usr/bin/env bash
# Sends one request every 0.2s for DURATION seconds and counts failures.
# Used to prove "a server died and nobody noticed".
#   tests/load-loop.sh http://localhost:8080 30
#   tests/load-loop.sh http://<alb-dns-name> 120
set -uo pipefail

BASE_URL="${1:?usage: load-loop.sh <base-url> [seconds]}"
DURATION="${2:-30}"

ok=0; fail=0
declare -A tellers=()
end=$(( $(date +%s) + DURATION ))

while [ "$(date +%s)" -lt "$end" ]; do
  headers=$(curl -s -o /dev/null -D - --max-time 5 "${BASE_URL}/health" || true)
  code=$(printf '%s' "$headers" | awk 'NR==1{print $2}')
  if [ "$code" = "200" ]; then
    ok=$((ok + 1))
    teller=$(printf '%s' "$headers" | awk 'tolower($1)=="x-teller:"{print $2}' | tr -d '\r')
    [ -n "$teller" ] && tellers["$teller"]=1
  else
    fail=$((fail + 1))
    echo "$(date +%T) request failed (status: ${code:-none})"
  fi
  sleep 0.2
done

total=$((ok + fail))
echo "----"
echo "requests: ${total}   ok: ${ok}   failed: ${fail}"
[ "${#tellers[@]}" -gt 0 ] && echo "different tellers that answered: ${#tellers[@]}"
if [ "$fail" -eq 0 ]; then
  echo "PASS: no visitor noticed anything"
else
  echo "FAIL: ${fail} visitors saw an error"
  exit 1
fi
