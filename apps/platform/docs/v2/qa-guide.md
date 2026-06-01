# V2 QA Guide

## Summary of Changes

V2 introduces a new vault architecture replacing the V1 Aave-only model:

- **ErnVaultV2** — ERC-4626 compatible vault behind a UUPS proxy (`ERC1967Proxy`). Supports multiple yield providers with configurable allocations, a swap router that converts underlying yield into wBTC rewards, and a governance timelock for admin operations.
- **Provider system** — Vaults accept an array of `IProvider` implementations (e.g. `HodlProvider`, third-party DeFi strategies). Allocations are expressed in basis points and can be updated on-chain.
- **Reward streaming** — Harvested yield is swapped to wBTC via an `ISwapRouter` and distributed to depositors over a configurable reward duration. Users claim accumulated wBTC independently of their deposit.
- **QASwapRouter** — A mock router used in QA/dev environments with a hardcoded stable→wBTC rate, funded via storage writes so harvest flows work end-to-end without external liquidity.
- **TimelockController** — OpenZeppelin governance timelock (48h delay in QA) controls vault upgrades and sensitive operations.
- **Admin deploy wizard** — Staff with the `deployer` role can deploy new V2 contracts directly from the admin panel (`/admin/contracts → Deploy V2 contract`). Contracts are created inactive and require explicit activation.
- **Role-based admin** — Four roles (`admin`, `deployer`, `copywriter`, `member`) gate access to different admin features. See [User Flows](#user-flows) for details.
- **Swaps page** — New `/swaps` route with two tabs: **Ramp** (buy/sell stables via MoonPay/Transak) and **Bridge** (wBTC → native BTC via Symbiosis + CEX links).

Both V1 and V2 vaults coexist: the QA deploy script creates two V1 vaults (Aave + Uniswap V3) and two V2 vaults (mock providers + mock swap router) for USDC and USDT.

---

## Environment Setup

### QA at Dev Environment (local)

All paths relative to `apps/platform`.

**Prerequisites:** Ruby 3.4, Bun, PostgreSQL, Doppler CLI, Foundry (`anvil`, `forge`, `cast`).

#### 1. Install dependencies

```bash
bundle install && bun install
doppler login && doppler setup
```

#### 2. Create and seed the database

```bash
bin/rails db:create db:migrate db:seed
```

#### 3. Install Foundry (if needed)

```bash
curl -L https://foundry.paradigm.xyz | bash && foundryup
```

Install Solidity dependencies:

```bash
cd contracts/v2 && forge soldeer install
```

#### 4. Start Anvil

In a separate terminal:

```bash
anvil --chain-id 31337
```

This starts a local chain at `http://127.0.0.1:8545` with chain ID `31337`. No mainnet fork is needed — the deploy script creates mock ERC20 tokens locally.

#### 5. Deploy QA contracts

Deploy V1 contracts first, then V2:

```bash
./apps/platform/contracts/v1/script/anvil-deploy.sh
./apps/platform/contracts/v2/script/anvil-deploy.sh
```

Each script:
1. Compiles contracts with `forge build`
2. Resets the Anvil state and runs the `Dev` Foundry script — deploys mock tokens, vaults with mock providers, and simulates deposits/harvests
3. Fast-forwards time by 7 days so listeners can flush

The V1 script also runs `wagmi:gen` to regenerate TypeScript bindings. The V2 script writes a `deployments.json` with all contract addresses — use those for `VITE_*` env vars in `.env.local`.

#### 6. Set up MetaMask

- Add a **Localhost 8545** network: RPC URL `http://127.0.0.1:8545`, Chain ID `31337`
- Import **Anvil account 0** (the deployer): private key `0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80`
- For additional test users, import account 1 (`USER_A`) or account 2 (`USER_B`) from the Anvil mnemonic `test test test test test test test test test test test junk`

#### 7. Start the app

```bash
bin/dev
```

Open `http://localhost:3000` and connect your wallet. Switch MetaMask to the Localhost network when prompted.

#### 8. Configure the app

The admin panel is now running. Feature flags (`frontend_v2`, `ramp_swaps_enabled`, `ramp_buy_enabled`, `bridge_enabled`) are already enabled by seeds — no manual config changes needed.

1. Open `http://localhost:3000/admin` → sign in with your Ern Google account
2. **Maintenance Tasks** (`/admin/maintenance_tasks`):
   - Run **ResetAnvilTestnetTask** (destroys stale data, re-seeds QA contracts with correct addresses and deploy blocks)
   - Run **SyncProviderAllocationsTask** (syncs on-chain provider allocations)
   - Run **BackfillTrailingApySnapshotsTask** (populates APY history for the UI)
4. **Contracts** (`/admin/contracts`) → click **Poll** on `ernUSDCV2` and `ernUSDTV2` to index on-chain events

---

### QA at QA Environment (hosted Anvil)

Visit [v2.ern.app](https://v2.ern.app) — the QA environment is pre-deployed and ready to use.

In MetaMask, add a custom network with RPC URL `https://testnet.next.ern.app` and chain ID `31337` to connect to the hosted Anvil instance.

---

## User Flows

### User (wallet holder)

#### Deposit into V2 Vaults

1. Connect wallet on the homepage
2. Navigate to a V2 vault (USDC or USDT)
3. Enter the amount to deposit
4. Approve the stablecoin spend (ERC-20 approval tx)
5. Confirm the deposit — the V2 deposit supports optional `claimRewards` (claim pending wBTC during deposit) via the deposit options

#### Withdraw from V2 Vaults

1. Navigate to the vault or portfolio page
2. Click withdraw and enter the amount
3. Confirm the withdrawal — follows the ERC-4626 `withdraw(amount, receiver, owner)` pattern
4. Stablecoins are returned to the wallet

#### Claim wBTC Rewards

1. From the dashboard or vault detail page, see accumulated wBTC rewards (read from `earned(address)` on-chain)
2. Click **Claim** — calls `claimYield` on the vault contract(s)
3. wBTC is transferred to the wallet
4. Combined claim is available from the withdraw card (claims from both USDC and USDT vaults at once)

#### Buy Stables with Money (On-ramp)

1. Navigate to `/swaps`
2. Select the **Ramp** tab → **Buy**
3. Choose the asset (USDC, USDT, or wBTC) and enter the amount
4. The app fetches quotes from ramp providers (MoonPay, Transak)
5. Follow the provider widget flow to complete the on-ramp from fiat

#### Bridge wBTC to BTC

1. Navigate to `/swaps`
2. Select the **Bridge** tab
3. Enter the amount of wBTC to bridge
4. Enter a valid native BTC address as the destination
5. The app fetches a quote via Symbiosis (or shows CEX links for Binance/Kraken as alternatives)
6. Approve + confirm the bridge transaction

---

### Admin

#### Navigate Contracts

- Go to `/admin/contracts` to see all deployed contracts (V1 and V2)
- Each contract card shows status (active/inactive), vault version, underlying asset, and key metrics

#### Interact with Contracts (on-chain)

- Go to `/admin/contracts` → select a contract → **Manage on-chain**
- Available actions include: **Harvest** (trigger yield harvest)
- Harvesting is **admin-only**; activate is available to admin and deployer roles

#### Interact with Contracts (off-chain)

- Go to `/admin/contracts` → select a contract
- Available actions include: **Poll** (index new on-chain events from the blockchain into the database), **Activate** / deactivate contracts
- Poll is available to admin and deployer roles

#### Manage Team Roles

- Go to `/admin/team`
- View all staff members and their current roles
- Click a team member to view their profile
- **Add Role** / **Remove Role** — assign or revoke `admin`, `deployer`, `copywriter`, or `member` roles
- Role management is **admin-only**

---

### Deployer

#### Deploy New V2 Contracts

1. Go to `/admin/contracts` → **Deploy V2 contract**
2. Follow the draft wizard:
   - Select underlying asset (USDC or USDT)
   - Configure providers and allocations
   - Set swap router address and governance timelock (defaults from `V2_SWAP_ROUTER_ADDRESS` and `V2_GOVERNANCE_TIMELOCK_ADDRESS` env vars)
   - Provide the deployment transaction hash
3. The app verifies the deployment on-chain (`verify_deployment!`)
4. The contract is created as **inactive** — an admin must explicitly activate it
5. Requires the `deployer` role (creating contracts is deployer-only)

---

### Copywriter

#### Manage Translations

1. Go to `/admin/translations`
2. Browse translation keys — all role-bearing users can view translations
3. Edit and translate values — requires `admin` or `copywriter` role
4. Changes are saved to the database and can trigger cache invalidation on the marketing site

---

### Member

#### Read-Only Admin Experience

- Members have access to the admin panel (any role grants access)
- Can view contracts, translations, and their own profile at `/admin/team/:id`
- Can manage their own alert subscriptions
- **Cannot** create/edit contracts, manage team roles, edit translations, or run maintenance tasks
- The sidebar hides admin-only sections (Team, Alerts, Configs, Audit, Testnet) from non-admin users
