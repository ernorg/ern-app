# Ramps (Buy / Sell) — local development

All paths below are from `apps/platform`.

The on/off-ramp UI lives on the **Swaps** page (`/swaps`): **Buy** and **Sell** tabs call `/api/ramps/*` and aggregate **MoonPay** and **Transak**.

**Prereqs:** Ruby 3.4, Bun, PostgreSQL, Doppler, a browser wallet (e.g. MetaMask) if you want to exercise the full flow.

## App

```bash
bundle install && bun install
doppler login && doppler setup
```

Select project **platform**, config **dev**, so ramp secrets (`MOONPAY_*`, `TRANSAK_*`) are injected when you run `bin/dev`.

## Database

```bash
bin/rails db:create db:migrate db:seed
```

## Enable the Swaps page

Seeds default **`ramp_swaps_enabled`** to **`false`**, so `/swaps` returns 404 until you turn it on.

1. Run the app (below) and open [http://localhost:3000/admin](http://localhost:3000/admin); sign in with your Ern Google account.
2. Go to **Configs** (`/admin/configs`).
3. Find **`ramp_swaps_enabled`** and set it to **`true`** (Enable).

Optional flags on the same page:

- **`ramp_buy_enabled`** / **`ramp_sell_enabled`** — hide Buy or Sell tabs (default on).
- **`bridge_enabled`** — Bridge tab on the same page (default on).

## Run the app

```bash
bin/dev
```

## Use the ramps UI

1. Open [http://localhost:3000/swaps](http://localhost:3000/swaps).
2. **Connect** a wallet when prompted so the app can pass a destination address to providers.
