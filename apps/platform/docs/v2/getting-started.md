# V2 local development

All paths from `apps/platform`.

**Prereqs:** Ruby 3.4, Bun, Postgres, Doppler, Foundry.

## App

```bash
bundle install && bun install
doppler login && doppler setup
```

## Database

```bash
bin/rails db:create db:migrate db:seed
```

## Foundry (`anvil`, `forge`, `cast`)

```bash
curl -L https://foundry.paradigm.xyz | bash && foundryup
```

Solidity deps (Soldeer; `anvil-deploy.sh` runs `forge build`, which needs this):

```bash
cd contracts/v2 && forge soldeer install
```

## Anvil

```bash
anvil
```

```bash
cd contracts/v2 && bash script/anvil-deploy.sh
```


### Run the app

```bash
bin/dev
```

### Admin

Open [http://localhost:3000/admin](http://localhost:3000/admin) and sign in with your Ern Google account.

1. **Turn on the v2 UI** — **Configs** (`/admin/configs`) → find `frontend_v2` → set to **Enable** / `true` (seeds default it off).

2. **Provider / APY data** — **Maintenance Tasks** (`/admin/maintenance_tasks`):
   - Run **SyncProviderAllocationsTask** (on-chain allocations).
   - Run **BackfillTrailingApySnapshotsTask** (historical APY snapshots for the UI).

3. **Index contract events** — **Contracts** (`/admin/contracts`) → click **Poll** for **`ernUSDCV2`** and **`ernUSDTV2`** so deposits and history populate.

## Setup wallet

Use **Anvil’s default account 0** (same key the deploy script uses):

- **Private key:** `0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80`
- **Address:** `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266`

In **MetaMask**: add a **Localhost** (or custom) network with **RPC URL** `http://127.0.0.1:8545` and **chain ID** `31337` (Anvil’s default). Import the account via the private key (local-only; never use this key elsewhere).


Then open [http://localhost:3000](http://localhost:3000) and **Connect**; switch MetaMask to the local network when prompted.