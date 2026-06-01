# Transak On/Off Ramp Integration

## Overview

Transak is integrated as a **Redirect Link** provider: our backend fetches a quote and generates a one-time `widgetUrl`, then the user is redirected to Transak's hosted widget to complete KYC and payment. This is the same pattern used for MoonPay (signed widget URLs), but with different API mechanics.

Provider ID: `transak`

## API Endpoints

| Environment | Partner API base                | Gateway API base                        | Widget base                        |
|-------------|--------------------------------|-----------------------------------------|------------------------------------|
| Staging     | `https://api-stg.transak.com`  | `https://api-gateway-stg.transak.com`   | `https://global-stg.transak.com`   |
| Production  | `https://api.transak.com`      | `https://api-gateway.transak.com`       | `https://global.transak.com`       |

## Environment Variables

| Variable                  | Required | Description                                                        |
|---------------------------|----------|--------------------------------------------------------------------|
| `TRANSAK_API_KEY`         | Yes      | Partner API key from Transak dashboard                             |
| `TRANSAK_API_SECRET`      | Yes      | API secret for generating Partner Access Token                     |
| `TRANSAK_REFERRER_DOMAIN` | Yes      | Domain passed to widget URL (e.g., `app.ern.com`)                  |

## Authentication

Transak uses two levels of auth:

1. **API Key** (`TRANSAK_API_KEY`) -- passed as query param for public APIs (quotes, countries, fiat currencies).
2. **Partner Access Token** -- a JWT obtained via the Refresh Access Token API, required for privileged operations (Create Widget URL, Get Order By ID).

### Refresh Access Token

```
POST {partner_api}/partners/api/v2/refresh-token
Headers: api-secret: {TRANSAK_API_SECRET}
Body:    { "apiKey": "{TRANSAK_API_KEY}" }

Response: { "data": { "accessToken": "eyJ...", "expiresAt": 1729775825 } }
```

The token is valid for **7 days**. We cache it in `Rails.cache` with a 6-day TTL to avoid unnecessary re-fetching. Implementation: `Transak::AccessTokenService`.

## Services

### 1. AccessTokenService

Fetches and caches the Partner Access Token.

- Cache key: `transak_access_token`
- TTL: 6 days (token expires in 7)
- Returns: `success(access_token:)` or `failure(error:)`

### 2. FetchQuoteService

Fetches a price quote and generates a widget URL for the user.

**Step 1: Get Quote** (public)

```
GET {gateway_api}/api/v2/lookup/quotes
Params: apiKey, fiatCurrency, cryptoCurrency, isBuyOrSell (BUY|SELL),
        network (arbitrum), paymentMethod, fiatAmount
```

Response includes: `quoteId`, `conversionPrice`, `cryptoAmount`, `fiatAmount`, `totalFee`, `feeBreakdown[]`.

**Step 2: Create Widget URL** (authenticated)

```
POST {gateway_api}/api/v2/auth/session
Headers: access-token: {partner_access_token}
Body: {
  "widgetParams": {
    "apiKey": "{TRANSAK_API_KEY}",
    "referrerDomain": "{TRANSAK_REFERRER_DOMAIN}",
    "cryptoCurrencyCode": "USDC",
    "fiatCurrency": "EUR",
    "fiatAmount": 100,
    "walletAddress": "0x...",
    "network": "arbitrum",
    "productsAvailed": "BUY",
    "redirectURL": "https://app.ern.com/swaps?tab=buy_sell&trade=buy",
    "disableWalletAddressForm": true,
    "hideExchangeScreen": true,
    "themeColor": "#7d01ff"
  }
}

Response: { "data": { "widgetUrl": "https://global.transak.com?apiKey=...&sessionId=..." } }
```

The `widgetUrl` contains a one-time `sessionId`. Each session can only be used once.

**Normalized output** matches the MoonPay quote shape:

```ruby
{
  id: "transak",
  name: "Transak",
  logo_src: "/images/transak.png",
  href: widget_url,
  amount_in: 100.0,
  amount_out: 98.5,
  amount_out_in_fiat: 98.5,
  crypto: { symbol: "USDC", name: "USD Coin", address: "0x...", decimals: 6 },
  fiat: { symbol: "EUR", name: "Euro" },
  network_fee: 0.0,
  payment_method: "card",
  provider_fee: 1.5,
  receiver: { address: "0x..." }
}
```

### 3. FetchLimitsService

Extracts min/max amounts from the Get Fiat Currencies API.

```
GET {partner_api}/api/v2/currencies/fiat-currencies
Params: apiKey
```

Finds the matching fiat currency entry and extracts `minAmount` / `maxAmount` for the relevant payment method. Returns `min_buy_amount`, `max_buy_amount`, `min_sell_amount`, `max_sell_amount`.

### 4. FetchCountriesService

Lists supported countries.

```
GET {partner_api}/api/v2/countries
(No auth required)
```

Response: `{ "response": [{ "alpha2": "PT", "name": "Portugal", "isAllowed": true, ... }] }`

Filters `isAllowed == true`, maps to `{ code:, name: }`, sorts alphabetically.

### 5. FetchPaymentMethodsService

Extracts payment methods from the Get Fiat Currencies API.

```
GET {partner_api}/api/v2/currencies/fiat-currencies
Params: apiKey
```

Finds the fiat currency matching the requested `currency_code`, extracts `paymentOptions`, and normalizes IDs to our internal format.

### 6. VerifyTransactionService

Verifies an order after the user returns from Transak's widget.

```
GET {partner_api}/partners/api/v2/order/{orderId}
Headers: access-token: {partner_access_token}
```

Response includes: `status`, `fiatCurrency`, `cryptoCurrency`, `fiatAmount`, `cryptoAmount`, `walletAddress`, `transactionHash`.

Maps to the same result shape as MoonPay's verify_transaction.

## Payment Method Mapping

| Our internal ID  | Transak ID             |
|------------------|------------------------|
| `card`           | `credit_debit_card`    |
| `sepa`           | `sepa_bank_transfer`   |
| `bank_transfer`  | `gbp_bank_transfer`    |
| `pix`            | `pix`                  |

## Widget Query Parameters

Key parameters passed via `widgetParams` when creating the widget URL:

| Parameter                  | Description                                                |
|----------------------------|------------------------------------------------------------|
| `apiKey`                   | Partner API key (required)                                 |
| `referrerDomain`           | Domain for tracking (required)                             |
| `productsAvailed`          | `BUY`, `SELL`, or `BUY,SELL`                               |
| `cryptoCurrencyCode`       | e.g., `USDC` -- locks crypto selection                     |
| `fiatCurrency`             | e.g., `EUR` -- locks fiat selection                        |
| `fiatAmount`               | Pre-filled amount (user cannot change with `hideExchangeScreen`) |
| `network`                  | e.g., `arbitrum`                                           |
| `walletAddress`            | Destination wallet for purchased crypto                    |
| `disableWalletAddressForm` | `true` -- prevents user from changing wallet               |
| `hideExchangeScreen`       | `true` -- skips the exchange screen                        |
| `redirectURL`              | URL to redirect back after completion                      |
| `themeColor`               | Hex color for widget branding (e.g., `#7d01ff`)           |
| `paymentMethod`            | Pre-select payment method                                  |
| `email`                    | Pre-fill user email (optional)                             |

## Redirect Flow

```
1. User selects amount, currency, payment method on our frontend
2. Frontend calls POST /api/ramps/quotes
3. Backend fetches quote from Transak (public API)
4. Backend generates widget URL via Create Widget URL API (authenticated)
5. Frontend shows quote with "Buy via Transak" link (href = widgetUrl)
6. User clicks link → redirected to Transak widget (new tab)
7. User completes KYC + payment on Transak
8. Transak redirects back to our redirectURL with orderId in query params
9. Frontend calls POST /api/ramps/verify_transaction with orderId
10. Backend verifies order via Get Order By ID API (authenticated)
11. Frontend shows transaction status
```

## Differences from MoonPay

| Aspect                | MoonPay                                     | Transak                                              |
|-----------------------|---------------------------------------------|------------------------------------------------------|
| Widget URL auth       | HMAC-SHA256 signature over query string     | Partner Access Token + Create Widget URL API          |
| Quote API             | `GET /v3/currencies/{code}/buy_quote`       | `GET /api/v2/lookup/quotes`                           |
| Quote auth            | API key as query param                      | API key as query param (public)                       |
| Countries             | `GET /v3/countries`                         | `GET /api/v2/countries`                               |
| Limits                | `GET /v3/currencies/{code}/limits`          | Extracted from Get Fiat Currencies API                |
| Payment methods       | `GET /v4/payment_method/config`             | Extracted from Get Fiat Currencies API                |
| KYC badges            | `GET /v3/customers/badges` (by wallet)      | Not available (skip, return `id_verified: false`)     |
| Transaction verify    | `GET /v3/sell_transactions/{id}` (API key)  | `GET /partners/api/v2/order/{id}` (Access Token)     |
| Session management    | Stateless signed URLs                       | One-time `sessionId` (cannot reuse)                   |
| Sell flow             | Separate sell widget URL                    | Same widget with `productsAvailed=SELL`               |

## Transak Order Statuses

| Status                          | Description                                    |
|---------------------------------|------------------------------------------------|
| `AWAITING_PAYMENT_FROM_USER`    | Order created, waiting for payment             |
| `PAYMENT_DONE_MARKED_BY_USER`   | User confirmed payment (bank transfer)         |
| `PROCESSING`                    | Payment confirmed by Transak                   |
| `PENDING_DELIVERY_FROM_TRANSAK` | Crypto delivery in progress                    |
| `COMPLETED`                     | Crypto delivered to wallet                     |
| `CANCELLED`                     | Order cancelled                                |
| `FAILED`                        | Order failed                                   |
| `REFUNDED`                      | Order refunded                                 |
| `EXPIRED`                       | Order expired                                  |
