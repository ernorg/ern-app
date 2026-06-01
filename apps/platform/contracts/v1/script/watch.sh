#!/usr/bin/env bash

# Watch for Solidity file changes and re-deploy to local anvil.
# Uses watchexec for efficient filesystem watching.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTRACTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Wait for anvil to be ready
echo "Waiting for anvil..."
until cast chain-id --rpc-url http://localhost:8545 &>/dev/null; do
  sleep 0.5
done
echo "Anvil is ready. Installing dependencies..."

forge soldeer install

echo "Running initial deploy..."

# Initial deploy
bash "$SCRIPT_DIR/anvil-deploy.sh"

echo ""
echo "Watching for changes in $CONTRACTS_DIR/{src,script,test}..."

# Watch and redeploy on changes.
# --restart: kill a running deploy if new changes arrive before it finishes.
exec watchexec \
  -w "$CONTRACTS_DIR/src" \
  -w "$CONTRACTS_DIR/script" \
  -w "$CONTRACTS_DIR/test" \
  -e sol \
  --restart \
  -- bash "$SCRIPT_DIR/anvil-deploy.sh"
