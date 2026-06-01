#!/usr/bin/env bash
#
# Deploys QA vaults on an Anvil mainnet fork, funds accounts, and simulates deposits.
# Requires Anvil running with --fork-url pointing to mainnet.
#
set -euo pipefail

export MNEMONIC="test test test test test test test test test test test junk"
export DEPLOYER="0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"
export USER_A="0x70997970C51812dc3A010C7d01b50e0d17dc79C8"
export USER_B="0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC"

RPC_URL="${RPC_URL:-http://localhost:8545}"
export FOUNDRY_PROFILE=deploy

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTRACTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$CONTRACTS_DIR" || exit 1

forge build || exit 1

# ---------- 1. Deploy contracts ----------
echo "==> Deploying QA contracts..."
DEPLOY_OUTPUT=$(forge script QADeploy \
  --rpc-url "$RPC_URL" \
  --broadcast \
  --mnemonics "$MNEMONIC" \
  --sender "$DEPLOYER" \
  --code-size-limit 99999 2>&1) || { echo "$DEPLOY_OUTPUT"; exit 1; }

echo "$DEPLOY_OUTPUT"

# Parse addresses from log output
USDC_VAULT=$(echo "$DEPLOY_OUTPUT" | grep "VITE_ERN_USDC_ADDRESS=" | awk '{print $NF}')
USDT_VAULT=$(echo "$DEPLOY_OUTPUT" | grep "VITE_ERN_USDT_ADDRESS=" | awk '{print $NF}')
if [[ -z "$USDC_VAULT" || -z "$USDT_VAULT" ]]; then
  echo "ERROR: Could not parse addresses from deploy output"
  exit 1
fi

echo ""
echo "==> Parsed addresses:"
echo "    USDC_VAULT=$USDC_VAULT"
echo "    USDT_VAULT=$USDT_VAULT"

# ---------- 2. Fund accounts via direct storage writes ----------
# USDC: balances mapping at slot 9 (FiatTokenProxy → FiatTokenV2_2)
# USDT: balances mapping at slot 2 (TetherToken)
USDC_TOKEN="0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48"
USDT_TOKEN="0xdAC17F958D2ee523a2206206994597C13D831ec7"

fund_account() {
  local token=$1 slot_index=$2 account=$3 amount=$4
  # keccak256(abi.encode(account, slot_index)) — standard Solidity mapping layout
  local slot
  slot=$(cast keccak "$(cast abi-encode "f(address,uint256)" "$account" "$slot_index")")
  local value
  value=$(cast to-uint256 "$amount")
  cast rpc anvil_setStorageAt "$token" "$slot" "$value" --rpc-url "$RPC_URL" > /dev/null
}

echo ""
echo "==> Funding accounts with USDC and USDT..."

fund_account "$USDC_TOKEN" 9 "$DEPLOYER" 200000000000   # 200k USDC
fund_account "$USDC_TOKEN" 9 "$USER_A"   100000000000   # 100k USDC
fund_account "$USDC_TOKEN" 9 "$USER_B"    50000000000   #  50k USDC

fund_account "$USDT_TOKEN" 2 "$DEPLOYER" 200000000000   # 200k USDT
fund_account "$USDT_TOKEN" 2 "$USER_A"   100000000000   # 100k USDT
fund_account "$USDT_TOKEN" 2 "$USER_B"    50000000000   #  50k USDT

echo "    Done."

echo ""
echo "==> QA deploy complete."
