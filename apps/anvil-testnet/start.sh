#!/bin/sh
set -eu

: "${PORT:?PORT is required (set by Render)}"
: "${FORK_URL:?FORK_URL must be set to a mainnet JSON-RPC URL}"

FORK_BLOCK_ARG=""
if [ -n "${FORK_BLOCK:-}" ]; then
  FORK_BLOCK_ARG="--fork-block-number ${FORK_BLOCK}"
fi

anvil \
  --host 127.0.0.1 \
  --port 8545 \
  --fork-url "${FORK_URL}" \
  --chain-id 31337 \
  --disable-code-size-limit \
  ${FORK_BLOCK_ARG} \
  &

ANVIL_PID=$!

i=0
while ! curl -sf -o /dev/null -X POST \
  -H "content-type: application/json" \
  -d '{"jsonrpc":"2.0","id":1,"method":"eth_chainId","params":[]}' \
  http://127.0.0.1:8545 2>/dev/null; do
  i=$((i + 1))
  if [ "$i" -gt 300 ]; then
    echo "anvil failed to start after 30s"
    kill "$ANVIL_PID" 2>/dev/null || true
    exit 1
  fi
  sleep 0.1
done

echo "anvil is ready (pid ${ANVIL_PID})"

echo "deploying v1 + v2 contracts..."
cd /contracts/v2
forge script script/QA.s.sol:QADeploy \
  --broadcast \
  --rpc-url http://127.0.0.1:8545 \
  --code-size-limit 99999 \
  -vvvv
echo "v1 + v2 contracts deployed"

# Switch from on-demand mining to interval mining for the running testnet
cast rpc --rpc-url http://127.0.0.1:8545 evm_setIntervalMining 10
echo "--- deployments.json ---"
cat deployments.json
echo ""

CORS_MAP_ENTRIES=""
if [ -n "${CORS_ORIGINS:-}" ]; then
  IFS=','
  for origin in $CORS_ORIGINS; do
    origin=$(echo "$origin" | tr -d ' ')
    if echo "$origin" | grep -qE '[;{}\$`"'"'"'\\]|^$'; then
      echo "ERROR: CORS_ORIGINS contains unsafe entry: ${origin}" >&2
      exit 1
    fi
    if ! echo "$origin" | grep -qE '^(\*|https?://[a-zA-Z0-9.*:_-]+)$'; then
      echo "ERROR: CORS_ORIGINS entry does not match allowed pattern: ${origin}" >&2
      exit 1
    fi
    CORS_MAP_ENTRIES="$(printf '%s    %s %s;\n' "$CORS_MAP_ENTRIES" "$origin" "$origin")"
  done
  unset IFS
fi

awk -v port="$PORT" -v cors="$CORS_MAP_ENTRIES" '
  { gsub(/__RENDER_PORT__/, port); gsub(/__CORS_ORIGINS__/, cors); print }
' /etc/nginx/nginx.conf > /tmp/nginx.conf

exec nginx -c /tmp/nginx.conf -g "daemon off;"
