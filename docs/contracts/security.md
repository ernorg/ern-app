# Security & Guardrails

Security edge cases, asset manager guardrails, and mitigation strategies. See [README.md](./README.md) for the core spec.

---

## Asset Manager Guardrails

The asset manager is a multisig. These on-chain constraints limit damage from a compromised or misbehaving multisig.

| Parameter | Suggested Value | Purpose |
|-----------|----------------|---------|
| `maxAllocationPerProvider` | 70-80% (bps: 7000-8000) | Caps **target** allocations, not instantaneous actual allocations. Enforced in `setRebalanceTargets` (and `rebalance`). Note: `moveFunds` can temporarily push a provider's actual allocation above this cap if it reduces global drift — this is by design (the drift invariant prevents runaway concentration, and targets will pull it back via deposits/withdrawals). |
| `rebalanceCooldown` | 24 hours | Prevent rapid target changes and rebalances. Applied to `setRebalanceTargets`, `rebalance` (which calls `setRebalanceTargets` internally), and `unpauseProvider` (which now requires ratios and routes through `_setRebalanceTargets`). **Not** applied to `moveFunds` — surgical fund movements can be executed repeatedly after targets are set to converge toward them. |

Each guardrail is configurable independently via `GUARDRAILS_ROLE`:
- `setMaxAllocationPerProvider(uint256)` — 0 to disable
- `setRebalanceCooldown(uint256)` — must be between `MIN_REBALANCE_COOLDOWN` (24h) and `MAX_REBALANCE_COOLDOWN` (30 days). The upper cap ([ERN-572](https://linear.app/ern-app/issue/ERN-572) / L-10) prevents an admin from bricking rebalances by setting an arbitrarily long cooldown.

### Rebalance MEV Protection

Rebalance transactions from the multisig are visible in the mempool. An attacker could frontrun by manipulating the target lending pool.

Mitigations:
- Use Flashbots Protect (or equivalent) for multisig transactions
- For `rebalance()`: compute movements on-chain based on current vs target allocation — pass only target ratios, not absolute amounts
- For `moveFunds()`: absolute amounts are passed as calldata by design (surgical moves). The drift invariant limits what an attacker can exploit — any move must reduce global drift, constraining the attacker's ability to manipulate pool state profitably. Flashbots Protect remains the primary mitigation.

---

## Share Price Manipulation (Donation Attack)

The Vault is the sole depositor in each Provider. Since Providers use internal accounting (not ERC4626 share tokens), the classic donation attack surface is reduced but not eliminated — an attacker could still donate tokens directly to the underlying lending pool or to the Provider contract to inflate `totalAssets()`.

**Attack vector:** Attacker donates tokens directly to Provider, inflating `totalAssets()` without a corresponding deposit. Next Vault deposit/withdrawal uses a skewed asset calculation.

**Mitigations:**
1. **Internal accounting on Providers**: Providers track deposited amounts internally rather than relying solely on balance checks. `totalAssets()` should be based on protocol-reported balances (e.g. aToken balance) rather than raw token balance.
2. **Virtual shares offset on Vault** (primary): Following OpenZeppelin's `_decimalsOffset()` pattern, the Vault uses `DECIMALS_OFFSET = 6` in its ERC4626 share conversion math. This raises the cost of a donation attack by a factor of 10^6 — an attacker must donate ~$1M to steal $1, making the attack economically infeasible.

---

## MEV on Harvest Swaps

The `minRate` parameter on harvest swaps is set off-chain by the keeper. The contract enforces `minRate > 0` (cannot be zero), but a compromised keeper could set it very low and allow sandwich attacks. The swap router must also be in the approved whitelist (`approvedRouters`), limiting the attack surface.

**Mitigations:**
1. Router whitelist: only pre-approved swap routers can be used. `approveRouter` requires `GOVERNANCE_ROLE` (48h timelock — prevents a compromised admin from instantly whitelisting a malicious router). `revokeRouter` is instant via `DEFAULT_ADMIN_ROLE` for emergency response.
2. `minRate > 0` enforced on-chain — keeper must always specify slippage protection
3. Consider using private transaction pools for harvest calls
4. Future: contract-level minimum rate floor (e.g. TWAP-based) or on-chain rate computation

---

## Reentrancy

Multi-hop external calls during auto-claim flow:
```text
Vault._updateRewards() -> calculate accruedRewards
-> transfer reward token to user
-> (if reward token has callbacks like ERC777, reentrancy possible)
```

**Mitigations:**
1. CEI pattern everywhere: reset `accruedRewards[user] = 0` before external calls
2. `ReentrancyGuard` on all entry points (`deposit`, `withdraw`, `claimRewards`)
3. Since we control the reward token choice, prefer tokens without callbacks (standard ERC20)

---

## Withdrawal Liquidity Crunch

A Provider may have insufficient liquidity for withdrawal (e.g. Aave pool at high utilization).

**Approach:**
- Default: proportional withdrawal across all active Providers (weighted by each provider's deposited amount)
- With custom ratios (`providerRatios`): distribute withdrawal across providers by the specified ratios, then enforce the `allocationMargin` constraint
- Intermediate providers use `Math.Rounding.Ceil` and are clamped to `totalAssets()` so the last provider's `remaining` never exceeds its deposited cap ([ERN-618](https://linear.app/ern-app/issue/ERN-618) / M-06)
- If a provider cannot service the computed amount (e.g. Aave pool paused), its internal `withdraw` call reverts inside the loop and the whole transaction reverts (`WithdrawExceedsDeposited` or the provider-specific error). The `InsufficientBalance` post-loop check was removed during contract size optimization — the same failure now surfaces as a provider-level revert.
- The `allocationMargin` feature allows the frontend to route withdrawals to specific providers (e.g. avoid an illiquid one) while the contract enforces that the resulting allocation stays within bounds

---

## External Protocol Dependencies

### Aave Reserve Pause [L-04]

`AaveV3Provider` relies entirely on Aave V3's `pool.withdraw` to retrieve deposited assets. If Aave governance pauses the reserve for the underlying asset, both `_withdraw` and `_withdrawAll` will revert — including during `emergencyExitProvider`. Funds are not lost (aTokens remain), but withdrawals are blocked until Aave unpauses the reserve.

**Accepted risk.** This is inherent to any Aave V3 integration. Mitigations are operational:
- Monitor Aave governance proposals that could pause relevant reserves
- If a pause occurs, `pauseProvider` the affected AaveV3Provider to route new deposits elsewhere while waiting for Aave to unpause

---

## Rounding and Dust

Percentage-based splits across Providers produce rounding remainders on every operation.

**Approach:**
- Route dust (remainder after splitting) to the last Provider in the array
- Use `mulDiv` with explicit rounding direction:
  - Round down for shares minted (favor protocol)
  - Round up for assets required on withdrawal (favor protocol)
- Over many transactions, dust is negligible and naturally gets swept during rebalances

### Reward Streaming Precision

The reward token may have significantly fewer decimals than the share token (e.g. WBTC = 8 decimals, shares = 18 decimals). Naïve integer division in the Synthetix streaming pattern would truncate small per-second reward amounts to zero.

**Mitigations:**
- `rewardRate` is scaled by `REWARD_RATE_PRECISION` (1e18) to preserve sub-integer precision
- `rewardPerToken` accumulator is scaled by `ACC_REWARD_PRECISION` (1e36) to handle the full range of reward-decimal / share-decimal combinations (8 to 18 decimals)
- See the "Precision" section in [README.md](./README.md) for the math and worst-case verification

---

## Emergency Management

See [README.md](./README.md#emergency-management) for the architectural overview and
[operations.md](./operations.md) for the current function signatures. Note that
`unpauseProvider` now takes a mandatory `uint256[] calldata newRatios` parameter — see
[ERN-622](https://linear.app/ern-app/issue/ERN-622) (M-09) and [operations.md](./operations.md#vault--unpauseprovider).

### Key security properties:
- **Paused providers still count in `totalAssets()`** — prevents artificial share price drops when a provider is merely suspect but still responsive
- **Paused provider's allocation transfers to HodlProvider** — ensures new deposits route cleanly to active providers without breaking the BPS_BASE invariant
- **Paused providers enforce 0% allocation with no margin tolerance** — the drift check requires paused providers to hold exactly 0 deposited capital; operations that reduce a paused provider's balance are allowed, but any that leave it unchanged or increase it revert
- **Exited providers are excluded from `totalAssets()`** — prevents a permanently unresponsive provider from bricking the vault
- **HodlProvider cannot be paused or exited** — it is the safety net and must always be available
- **Emergency exit deposits recovered assets into HodlProvider** — recovered funds are immediately available and not redeployed to lending protocols

### Loss Socialization

**Decision: Pro-rata haircut.**

If a Provider is exploited and only partial funds are recovered:
- All users share the loss proportionally based on their share of total supply
- Example: if 60% of capital was in the exploited Provider and 50% was recovered, all users take a 30% haircut on principal

This is fairer than first-come-first-served (which creates panic withdrawals and penalizes slower users).

**Implementation approach:**
- After emergency exit, the Vault's `totalAssets()` naturally decreases (the recovered amount is less than what was deposited)
- Share price (assets per share) drops automatically
- All users redeeming shares get proportionally less
- No special accounting needed; the Vault's share price math handles it

---

## Reward Duration Changes Mid-Stream

If governance changes `rewardDuration` while a stream is active:
- Changes take effect only on the next harvest cycle
- The current stream continues with its original `rewardRate` and `periodFinish`
- Implementation: store new duration, apply it in `_notifyReward()` on next harvest

---

## Unharvested Yield is Invisible to Share Price

`totalAssets()` caps each provider's contribution at `min(provider.totalDeposited(), provider.totalAssets())`. As long as a provider has positive yield (`totalAssets > totalDeposited`), only the deposited portion flows into the vault's `totalAssets()`. Unharvested yield is therefore invisible to share price and reaches users exclusively through the reward-streaming path.

This change closes the following audit findings:

- [ERN-643](https://linear.app/ern-app/issue/ERN-643) — Harvest sandwich attack
- [ERN-623](https://linear.app/ern-app/issue/ERN-623) (H-01) — Reward sniping via mempool frontrunning
- [ERN-621](https://linear.app/ern-app/issue/ERN-621) (M-08) — Inflation attack variant
- [ERN-624](https://linear.app/ern-app/issue/ERN-624) (M-10) — Unharvested yield withdrawal DoS
- [ERN-586](https://linear.app/ern-app/issue/ERN-586) (L-17) — Depositors receive fewer shares when yield inflates totalAssets

### Properties

- **Share price is flat across harvest.** Before harvest, yield sits on the provider but is excluded from the vault's `totalAssets()`. After harvest, the yield is swapped to the reward token and streamed — `totalAssets()` does not jump.
- **Losses still flow through immediately.** When `provider.totalAssets() < provider.totalDeposited()`, the `min()` cap makes the loss visible right away. No deferred recognition.
- **Recovery is automatic via the HWM.** `_totalDeposited` is never silently written down. A lossy provider gates harvest (`harvest()` returns 0 while `totalAssets < _totalDeposited`) until it recovers past its high-water mark.
- **Virtual shares offset** (`DECIMALS_OFFSET = 6`) still hardens against donation/share-price inflation — makes a direct-to-provider donation 10^6× more expensive.

The archive has the discarded alternative designs that were considered before the `min(deposited, assets)` approach was chosen.

---

## Fee-on-Transfer Tokens

The Vault does **not** support fee-on-transfer (deflationary) tokens as the underlying asset. Every token movement in the vault (deposits, withdrawals, rebalances, emergency exits) transfers a nominal amount and expects the full amount to arrive. If the underlying asset charges a transfer fee, the received amount is less than expected and subsequent operations revert.

This is an accepted limitation, consistent with how Aave V3 and most ERC4626 vaults operate. The intended underlying assets (USDC, USDT) do not currently charge transfer fees. USDT has a dormant fee mechanism (`basisPointsRate`) that its owner could theoretically enable, but doing so would break most of DeFi — if it ever happens, the vault can be upgraded via UUPS to add a balance-check guard.

**Impact if a fee were enabled:** the vault is fully bricked — deposits, withdrawals, rebalances, and emergency exits all revert. `pauseProvider` still works (no token movement). No funds are lost (tokens remain in providers), but users cannot withdraw until either the fee is disabled or the vault is upgraded. See `VaultFeeOnTransfer.t.sol` for test coverage of this scenario.

---

## ERC4626Provider Scope

The `ERC4626Provider` is a concrete base implementation that targets only standard-compliant ERC4626 vaults and assumes vanilla `deposit`, `mint`, `withdraw`, and `redeem` semantics.

**Known incompatibility:** Yearn V3 vaults implement standard ERC4626 function signatures but default to `maxLoss=0`, causing `withdraw` and `redeem` to revert whenever any strategy loss has been realized. This affects user withdrawals, harvest, and emergency exit (`_withdrawAll`). Yearn V3 provides extended 4-parameter versions that accept a `maxLoss` tolerance, but these are inaccessible through OpenZeppelin's `IERC4626` interface.

**Mitigation:** Although `ERC4626Provider` can be deployed directly, it MUST only be used with ERC4626 vaults that adhere to standard semantics. Integrations with non-standard behavior (such as Yearn V3's `maxLoss=0` default) must go through a dedicated provider contract (e.g. a future `YearnV3Provider`) that implements the necessary vault-specific logic. This follows the "new provider = new deployment" design philosophy. See [L-29] ERN-625.

---

## Provider Exclusivity Enforcement

Each Provider enforces that only the authorized Vault can deposit:

```solidity
modifier onlyVault() {
    require(msg.sender == vault, OnlyVault());
    _;
}

function deposit(uint256 assets) external onlyVault {
    // ...
}
```

This prevents external actors from depositing into Providers and diluting the Vault's reward share during rebalances.

---

## Checklist

Pre-deployment security items:

- [x] Internal accounting on all Providers (`_totalDeposited` tracking)
- [x] ReentrancyGuard on all Vault entry points
- [x] CEI pattern in all reward transfer flows (`accruedRewards[user] = 0` before transfer)
- [x] On-chain minRate floor for harvest swaps — `UniswapV3TwapSwapRouter` computes the TWAP floor on-chain and applies `maxDeviationBps` tolerance; parameters are mutable under `onlyOwner` (ERN-599)
- [ ] Sanity check on Provider share price changes
- [x] Guardrail functions implemented (`setMaxAllocationPerProvider`, `setRebalanceCooldown`)
- [x] Emergency management implemented and tested (`pauseProvider`, `unpauseProvider`, `emergencyExitProvider`)
- [x] HodlProvider required as last provider (safety net for emergency exits)
- [x] Rounding direction verified in mulDiv calls (round down for mints, round up for withdrawals)
- [ ] Flashbots Protect or equivalent for multisig transactions
- [x] Event emissions for all state changes
- [x] Timelock on Vault upgrades (48h) — UUPS + TimelockController via GOVERNANCE_ROLE
- [x] Timelock on router approval (48h) — `approveRouter` requires GOVERNANCE_ROLE; `revokeRouter` instant for emergency
- [x] Provider `onlyVault` modifier on deposit/withdraw/harvest
- [x] Router whitelist for harvest swaps
- [x] Virtual shares offset (DECIMALS_OFFSET = 6) for donation attack protection
- [x] ERC-165 on Providers for deployment-time validation
- [x] Rescuable mixin on Vault and Providers (protected tokens excluded)
