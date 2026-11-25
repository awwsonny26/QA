#!/usr/bin/env bash
set -euo pipefail
test "${SSH_ORIGINAL_COMMAND:-}" = run-iperf
printf 'starting one-shot iperf3 on 127.0.0.1:5267\n'
exec timeout 15 stdbuf -oL iperf3 -s -1 -B 127.0.0.1 -p 5267
