#!/usr/bin/env bash
set -euo pipefail

PUBLIC_URL="${HAPI_PUBLIC_URL:-https://8.155.0.58.sslip.io}"
LOCAL_URL="${HAPI_API_URL:-http://127.0.0.1:13006}"
LOCAL_PROXY_PID_FILE="${HOME}/.hapi/local-https-proxy.pid"
PUBLIC_HOST="$(node -p "new URL(process.argv[1]).hostname" "${PUBLIC_URL}")"
PUBLIC_PORT="$(node -p "new URL(process.argv[1]).port || (new URL(process.argv[1]).protocol === 'https:' ? '443' : '80')" "${PUBLIC_URL}")"

echo "[1/6] local dns"
dscacheutil -q host -a name "${PUBLIC_HOST}" | sed -n '1,6p' || true

echo "[2/6] local proxy pid"
if [[ -f "${LOCAL_PROXY_PID_FILE}" ]]; then
    cat "${LOCAL_PROXY_PID_FILE}"
else
    echo "not running"
fi

echo "[3/6] local proxy health"
curl -fsS "${LOCAL_URL}/health" | sed -n '1,2p'

echo "[4/6] public health via node"
node -e "fetch(process.argv[1] + '/health').then(async (r) => { console.log(r.status); console.log(await r.text()); }).catch((err) => { console.error(err); process.exit(1); });" "${PUBLIC_URL}"

echo "[5/6] public auth probe via node"
if [[ -z "${CLI_API_TOKEN:-}" ]]; then
    echo "CLI_API_TOKEN not set"
    exit 1
fi
node -e "fetch(process.argv[1] + '/api/auth', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ accessToken: process.env.CLI_API_TOKEN }) }).then(async (r) => { console.log(r.status); console.log(await r.text()); }).catch((err) => { console.error(err); process.exit(1); });" "${PUBLIC_URL}"

echo "[6/6] server cert summary"
cert_pem="$(
    echo | openssl s_client -connect "${PUBLIC_HOST}:${PUBLIC_PORT}" -servername "${PUBLIC_HOST}" 2>/dev/null | \
        awk 'BEGIN{capture=0} /BEGIN CERTIFICATE/{capture=1} capture{print} /END CERTIFICATE/{exit}'
)"

if [[ -n "${cert_pem}" ]]; then
    printf '%s\n' "${cert_pem}" | openssl x509 -noout -subject -issuer -dates
else
    echo "cert summary unavailable"
fi

echo "healthcheck ok"
