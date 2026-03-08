#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
STATE_DIR="${HOME}/.hapi"
PID_FILE="${STATE_DIR}/local-https-proxy.pid"
LOG_FILE="${STATE_DIR}/local-https-proxy.log"
LISTEN_HOST="${HAPI_PROXY_LISTEN_HOST:-127.0.0.1}"
LISTEN_PORT="${HAPI_PROXY_LISTEN_PORT:-13006}"
UPSTREAM_URL="${HAPI_PROXY_UPSTREAM_URL:-https://8.155.0.58.sslip.io}"

mkdir -p "${STATE_DIR}"

if ! command -v node >/dev/null 2>&1; then
    echo "node not found"
    exit 1
fi

if [[ -f "${PID_FILE}" ]]; then
    existing_pid="$(cat "${PID_FILE}")"
    if kill -0 "${existing_pid}" >/dev/null 2>&1; then
        echo "local https proxy already running: pid=${existing_pid}"
        echo "HAPI_API_URL=http://${LISTEN_HOST}:${LISTEN_PORT}"
        exit 0
    fi
    rm -f "${PID_FILE}"
fi

proxy_pid="$(
    node - "${REPO_ROOT}/scripts/ops/hapi-local-proxy.mjs" "${LOG_FILE}" "${LISTEN_HOST}" "${LISTEN_PORT}" "${UPSTREAM_URL}" <<'NODE'
const { spawn } = require('node:child_process');
const fs = require('node:fs');

const [, , scriptPath, logFile, listenHost, listenPort, upstreamUrl] = process.argv;
const out = fs.openSync(logFile, 'a');
const child = spawn(process.execPath, [scriptPath], {
    detached: true,
    stdio: ['ignore', out, out],
    env: {
        ...process.env,
        HAPI_PROXY_LISTEN_HOST: listenHost,
        HAPI_PROXY_LISTEN_PORT: listenPort,
        HAPI_PROXY_UPSTREAM_URL: upstreamUrl,
    },
});

child.unref();
process.stdout.write(String(child.pid));
NODE
)"

echo "${proxy_pid}" > "${PID_FILE}"

for _ in {1..40}; do
    if curl -fsS "http://${LISTEN_HOST}:${LISTEN_PORT}/health" >/dev/null 2>&1; then
        echo "local https proxy started: pid=${proxy_pid}"
        echo "upstream: ${UPSTREAM_URL}"
        echo "set HAPI_API_URL=http://${LISTEN_HOST}:${LISTEN_PORT}"
        exit 0
    fi
    sleep 0.25
done

echo "local https proxy failed to start"
echo "log: ${LOG_FILE}"
exit 1
