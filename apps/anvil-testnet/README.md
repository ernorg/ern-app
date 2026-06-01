# anvil-testnet

Anvil mainnet-fork RPC with V1 + V2 contracts pre-deployed. Runs on Render as a Docker service.

## What it does

1. Starts Anvil forking mainnet at `FORK_BLOCK` (or latest)
2. Deploys V1 contracts via `QA.s.sol` (two `Ern` vaults: USDC + USDT using real mainnet Aave + Uniswap V3)
3. Deploys V2 contracts via `QA.s.sol` (two `ErnVaultV2` vaults: USDC + USDT with mock providers)
4. Writes all deployed addresses to `deployments.json`
5. Proxies JSON-RPC through nginx with CORS support

Chain ID is `31337`.

## Environment variables

| Variable | Required | Description |
|---|---|---|
| `FORK_URL` | Yes | Mainnet archive RPC (Alchemy, Infura, etc.) |
| `FORK_BLOCK` | No | Pin a specific block number; defaults to latest |
| `CORS_ORIGINS` | No | Comma-separated allowed origins (e.g. `https://app.example.com,https://staging.example.com`) |

## Contract sources

Contracts live in `apps/platform/contracts/` (not vendored here). The Dockerfile copies `v1/src` and `v2/` at build time. The QA deploy script (`v2/script/QA.s.sol`) imports V1 via the `@v1/` remapping.

## Local usage

```sh
# Deploy on a local Anvil mainnet fork
./qa-deploy.sh

# Deploy the Dev script (local chain, mock tokens)
./anvil-deploy.sh
```

## Render deployment

1. Push the branch
2. In Render Dashboard: **New > Blueprint** > connect this repo
3. Set `FORK_URL` secret
4. Optionally set `FORK_BLOCK` and `CORS_ORIGINS`
5. Verify:
   ```sh
   curl https://SERVICE.onrender.com/health
   curl -X POST -H "content-type: application/json" \
     -d '{"jsonrpc":"2.0","id":1,"method":"eth_chainId","params":[]}' \
     https://SERVICE.onrender.com
   ```

State is ephemeral — redeploys reset the fork and re-deploy contracts.
