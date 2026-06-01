#!/usr/bin/env bash

export MNEMONIC="test test test test test test test test test test test junk"
export DEPLOYER="0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"

export FOUNDRY_PROFILE=deploy

# Change to contracts directory (script location)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTRACTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$CONTRACTS_DIR" || exit 1

forge build
cast rpc anvil_reset
sleep 0.2
forge script Dev \
  --rpc-url http://localhost:8545 \
  --broadcast \
  --mnemonics "$MNEMONIC" \
  --sender "$DEPLOYER"

# fast-forward time so listeners (e.g. bot) can be flushed
cast rpc evm_increaseTime $((7 * 24 * 3600)) > /dev/null
cast rpc evm_mine > /dev/null

# Run wagmi generate from project root
PROJECT_ROOT="$(cd "$CONTRACTS_DIR/.." && pwd)"
cd "$PROJECT_ROOT" && bun run wagmi:gen
