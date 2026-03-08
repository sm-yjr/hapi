#!/usr/bin/env bash
set -euo pipefail

STATE_DIR="${HOME}/.hapi"
PID_FILE="${STATE_DIR}/local-https-proxy.pid"

if [[ ! -f "${PID_FILE}" ]]; then
    echo "local https proxy not running"
    exit 0
fi

proxy_pid="$(cat "${PID_FILE}")"
rm -f "${PID_FILE}"

if kill -0 "${proxy_pid}" >/dev/null 2>&1; then
    kill "${proxy_pid}" >/dev/null 2>&1 || true
    echo "stopped local https proxy: pid=${proxy_pid}"
else
    echo "stale pid removed: ${proxy_pid}"
fi
