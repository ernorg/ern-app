# Loom Recording Script — On-Ramp / Off-Ramp

## Preparation
- Have the platform running locally or on staging
- Have a wallet connected with some USDC/USDT balance (for sell demo)
- Browser at `/swaps`

## Script

**[0:00–0:30] Intro**

This is a walkthrough of the on-ramp and off-ramp flow on the ern platform. Quick context — ern is a DeFi yield protocol where users deposit stablecoins like USDC or USDT, and those funds are allocated across money markets. The yield is harvested daily and immediately swapped to wBTC, so users earn Bitcoin yield on their stablecoin deposits.

To make it easy to get into and out of the protocol, we built an on-ramp and off-ramp directly into the platform. Users can buy stablecoins with fiat to deposit, or sell their crypto back to fiat when they want to cash out.

**[0:30–0:45] Navigating to the Swaps page**

When a user accesses ern's app and connects their wallet, they land on the Dashboard. From here they click Swaps in the sidebar. This is the Swaps page — there are two top-level tabs: Buy/Sell for fiat ramps, and Bridge for cross-chain swaps. Let's focus on Buy/Sell.

*Show the Dashboard briefly, then click Swaps in the sidebar.*

**[0:45–1:10] Buy flow — filling in the form**

The Buy tab is selected by default. The user's connected wallet address is shown at the top. They pick their country, fiat currency, and payment method. I'll type 100 euros as the amount.

*Type "100" in the amount field. Point out the country selector, fiat currency dropdown, and payment method section (showing Visa/Mastercard/Apple Pay logos and estimated time).*

**[1:10–1:40] Buy flow — comparing quotes**

As soon as an amount is entered, the platform fetches quotes from all integrated providers in parallel. We get results from MoonPay, Transak, and Coinbase — each showing how much USDC the user would receive for 100 euros. The rates differ slightly because each provider has its own fees and exchange rates. The user can compare and pick the best option.

*Point at each provider card. Highlight the provider logos, the crypto amounts, and that they differ slightly.*

**[1:40–2:05] Buy flow — selecting a provider and the redirect**

I'll select Transak. The 'Continue with Transak' button appears. When I click it, we show a transition screen — the ern logo transitioning to the Transak logo — giving the user a moment to understand they're about to leave the platform. During this time we also generate the redirect URL. Then they're taken to Transak's hosted checkout.

*Click "Continue with Transak". Show the redirect interstitial modal.*

**[2:05–2:25] Buy flow — provider checkout**

On Transak's side, the user completes KYC verification if it's their first time, enters payment details, and confirms the purchase. Once done, Transak redirects them back to our platform.

*If on staging with a real integration, show the Transak page briefly. Otherwise, narrate over the interstitial.*

**[2:25–2:45] Buy flow — confirmation**

Back on the platform, we verify the transaction and show a success notification with a link to track it. The crypto is delivered to the user's connected wallet, ready to deposit into the ern protocol.

*Show the success toast or describe it.*

**[2:45–3:15] Sell flow**

The sell flow works similarly. I switch to the Sell tab. Now the amount is in crypto — the user can select USDC, USDT, or wBTC as the asset to sell. This means they can sell their Bitcoin yield directly to fiat. They can type an amount or use the percentage buttons — 25%, 50%, 75%, or all of their balance. The platform fetches quotes showing how much fiat they'll receive from each provider.

*Switch to Sell tab. Show the asset selector with USDC, USDT, wBTC. Enter an amount or click 50%. Show quotes loading and the provider cards with fiat amounts.*

**[3:15–3:40] Sell flow — on-chain deposit**

After selecting a provider and completing their flow, there's one extra step for sells: the user sees a deposit confirmation with the provider's wallet address and needs to send the crypto on-chain. They click Send and confirm the transaction in their wallet. Once confirmed, the provider processes the fiat payout.

*Show or describe the deposit modal with the Send button.*

**[3:40–3:55] Outro**

That's the full on-ramp and off-ramp flow. The platform is provider-agnostic — we aggregate quotes from multiple providers and let users choose the best rate. This makes it seamless to move between fiat and the ern protocol.
