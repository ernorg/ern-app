# On-Ramp / Off-Ramp UX Flow

## What is the ern Protocol

The ern protocol is a DeFi yield product. Users deposit stablecoins (USDC, USDT) into the protocol, which allocates those funds across one or more money markets. The yield generated from these allocations is harvested daily and immediately swapped to wBTC, which is then attributed to the depositor. In short: users earn Bitcoin yield on their stablecoin deposits.

## On-Ramp / Off-Ramp — Overview

To make it easy for users to enter and exit the protocol, the ern platform offers a built-in **on-ramp and off-ramp** service. This allows users to:

- **Buy** stablecoins (USDC, USDT) with fiat currency (credit card, SEPA, bank transfer, etc.) so they can deposit into the protocol.
- **Sell** stablecoins or wBTC back to fiat when they want to cash out.

The platform integrates with multiple on/off-ramp providers using a **Redirect Link** experience. The user enters their desired buy or sell details on ern (amount, currency, asset, payment method), and the platform fetches a quote from each provider. The user is then presented with a comparison of all available quotes and can follow a redirect link directly into the selected provider's checkout flow — with all the details they entered already pre-filled.

Users access this via the **Swaps** page (`/swaps`), which has two top-level tabs:

- **Buy / Sell** — fiat on-ramp and off-ramp (this document)
- **Bridge** — cross-chain token bridging from wBTC to BTC (separate flow)

---

## Buy Flow (Fiat → Crypto)

User wants to purchase stablecoins (USDC or USDT) using fiat currency.

![Buy Flow](ramp-buy-flow.png)

### Buy Flow — Screen States

**State 1: Empty form**
- Buy tab active, amount field empty
- Wallet address shown (connected wallet)
- Country defaults to user's locale
- Message: "Enter an amount to see quotes"

**State 2: Amount entered, loading quotes**
- Spinner with "Loading quotes..."
- Debounced 350ms after user stops typing

**State 3: Quotes loaded**
- Provider cards listed vertically
- Best rate shown first
- Each card: provider logo | crypto amount you receive
- Selected card expands to show "Continue with [Provider]" button

**State 4: Redirect interstitial**
- Modal overlay
- ern logo → arrow → Provider logo
- "Redirecting you to [Provider]..."
- Cancel button to abort

**State 5: Return from provider**
- Success toast notification
- Link to track transaction on provider's site

---

## Sell Flow (Crypto → Fiat)

User wants to sell stablecoins (USDC, USDT) or wBTC and receive fiat.

![Sell Flow](ramp-sell-flow.png)

### Sell Flow — Key Differences from Buy

- Supported assets: USDC, USDT, and wBTC (users can sell their Bitcoin yield directly to fiat)
- Amount input is in crypto (e.g., "100 USDC" or "0.05 wBTC") instead of fiat
- Percentage quick-select buttons (25%, 50%, 75%, Max) based on wallet balance
- Estimated network fee shown below amount
- After provider redirect return, a **deposit confirmation modal** appears with the provider's deposit address
- User must send an on-chain transfer to complete the sale

