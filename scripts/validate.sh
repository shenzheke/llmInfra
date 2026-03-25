#!/usr/bin/env bash
set -euo pipefail

INGRESS_HOST="${INGRESS_HOST:-http://llm.lab.local}"

function req() {
  local key="$1"
  curl -s -o /tmp/resp.$$ -w "%{http_code}" \
    -H "Authorization: Bearer ${key}" \
    -H "Content-Type: application/json" \
    -d '{"prompt":"hello"}' \
    "${INGRESS_HOST}/v1/chat"
}

echo "[1/4] no key should be 401"
code=$(curl -s -o /tmp/resp.$$ -w "%{http_code}" -H "Content-Type: application/json" -d '{"prompt":"hello"}' "${INGRESS_HOST}/v1/chat")
echo "status=${code}"

echo "[2/4] invalid key should be 403"
code=$(req "invalid")
echo "status=${code}"

echo "[3/4] valid key should be 200"
code=$(req "key-a-basic")
echo "status=${code}"

echo "[4/4] burst limit test (expect some 429)"
for i in $(seq 1 30); do
  req "key-a-basic" >/dev/null &
done
wait

echo "done"
