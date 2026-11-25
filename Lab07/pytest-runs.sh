#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p evidence
pytest --version > evidence/pytest-version.txt
for scenario in nominal limited refused; do
  printf '\nPytest: %s\n' "$scenario"
  case "$scenario" in
    nominal) flags=(--rate=36M); expected=0 ;;
    limited) flags=(--rate=14M -k connection); expected=1 ;;
    refused) flags=(--rate=36M --no-server -k connection); expected=1 ;;
  esac
  code=0
  pytest -p no:cacheprovider -q -s --tb=short --run-id="$scenario" --junitxml="evidence/$scenario.xml" "${flags[@]}" | tee "evidence/pytest-$scenario.log" || code=$?
  printf '%s\n' "$code" > "evidence/pytest-$scenario.status"
  test "$code" -eq "$expected"
done
