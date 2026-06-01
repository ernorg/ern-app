#!/usr/bin/env bash

export MNEMONIC="test test test test test test test test test test test junk"
export DEPLOYER="0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"

export FOUNDRY_PROFILE=deploy

RPC_URL="${RPC_URL:-http://localhost:8545}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTRACTS_DIR="$(cd "$SCRIPT_DIR/../platform/contracts/v2" && pwd)"
cd "$CONTRACTS_DIR" || exit 1

forge build || exit 1
cast rpc --rpc-url "$RPC_URL" anvil_reset || exit 1
sleep 0.2
forge script Dev \
  --rpc-url "$RPC_URL" \
  --broadcast \
  --mnemonics "$MNEMONIC" \
  --sender "$DEPLOYER" \
  || exit 1

# fast-forward time so listeners (e.g. bot) can be flushed
cast rpc --rpc-url "$RPC_URL" evm_increaseTime $((7 * 24 * 3600)) > /dev/null || exit 1
cast rpc --rpc-url "$RPC_URL" evm_mine > /dev/null || exit 1
