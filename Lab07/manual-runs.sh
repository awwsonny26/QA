#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p evidence
for scenario in nominal limited; do
  case "$scenario" in
    nominal) rate=36M; expected=0 ;;
    limited) rate=14M; expected=1 ;;
  esac
  printf '\n%s: %s\n' "$scenario" "$rate"
  iperf3 -s -1 -B 127.0.0.1 -p 5267 > "evidence/manual-$scenario-server.log" 2>&1 &
  server=$!
  sleep .25
  code=0
  python3 manual.py "$rate" "evidence/manual-$scenario" | tee "evidence/manual-$scenario.log" || code=$?
  wait "$server"
  test "$code" -eq "$expected"
done
