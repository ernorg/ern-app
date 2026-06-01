#!/usr/bin/env bash
#
# Deploys QA vaults (V1 + V2) on an Anvil mainnet fork.
# Requires Anvil running with --fork-url pointing to mainnet.
#
set -euo pipefail

export MNEMONIC="test test test test test test test test test test test junk"
export DEPLOYER="0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"

RPC_URL="${RPC_URL:-http://localhost:8545}"
export FOUNDRY_PROFILE=deploy

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTRACTS_DIR="$(cd "$SCRIPT_DIR/../platform/contracts/v2" && pwd)"
cd "$CONTRACTS_DIR" || exit 1

forge build || exit 1

echo "==> Deploying QA contracts..."
DEPLOY_OUTPUT=$(forge script QADeploy \
  --rpc-url "$RPC_URL" \
  --broadcast \
  --mnemonics "$MNEMONIC" \
  --sender "$DEPLOYER" \
  --code-size-limit 99999 2>&1) || { echo "$DEPLOY_OUTPUT"; exit 1; }

echo "$DEPLOY_OUTPUT"

echo ""
echo "==> QA deploy complete. Addresses written to deployments.json"
