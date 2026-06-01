# Archive: Discarded Options & Resolved Discussions

Options that were considered and rejected, and discussions that have been resolved. Kept for historical context. See [README.md](./README.md) for the final spec.

---

## Discarded: Double Streaming (Streaming at Provider Level)

**Original proposal:** Both Providers and the Vault have their own reward streamers. Providers stream rewards over 7 days, then the Vault streams again over 7 days. Total worst-case delay: ~14 days.

**Why discarded:** Since the Vault is the sole depositor in each Provider, there's no frontrunning risk at the Provider level. Only one "user" (the Vault) exists per Provider, so streaming there adds complexity and delay for zero security benefit. Streaming only needs to happen at the Vault level where multiple users exist.

**Final decision:** Providers have no streaming logic. They harvest, swap, and transfer reward tokens directly to the Vault. The Vault handles all streaming to end users.

---

## Discarded: Option B for MetaVault Reward Flow (Claim-and-Forward)

**Original proposal (Option B):** The Vault claims WBTC from Providers and forwards immediately to users. Streaming happens only at the Provider level. Simpler, but requires the Vault to track per-user reward accounting across multiple Providers.

**Why discarded:** Two reasons:
1. Without streaming at the Vault level, frontrunning at the Vault level is possible (deposit right before a Provider distributes rewards)
2. Tracking per-user accounting across multiple Providers adds complexity that streaming elegantly handles

**Final decision:** Option A was chosen (Vault has its own streamer), and then further simplified by removing Provider-level streaming entirely (see above).

---

## Discarded: Forced Auto-Claim on Every Transaction

**Original proposal:** Every deposit/withdraw automatically claims all accrued rewards, with no way to opt out. Same as V1 behavior. Rationale: keeps `accruedRewards` at zero, minimizing contract liability.

**Why discarded:** Inflexible. Forces a reward token transfer on every interaction, which may not always be desired (e.g. gas cost, tax events, user preference).

**Final decision:** Auto-claim is opt-in via a `claimRewards` boolean flag on `deposit()`, `withdraw()`, etc. The frontend defaults to `true`, achieving the same behavior as V1 but with flexibility for users/integrators who want different behavior.

---

## Discarded: Mutable Provider Set (Add/Remove Providers)

**Original proposal:** The Vault has `addSubVault()` and `removeSubVault()` functions, allowing governance to add or remove Providers post-deployment.

**Why discarded:**
- Attack surface: a compromised governance key could add a malicious Provider and drain funds
- User consent: users deposited trusting a specific set of Providers; changing the set changes the risk profile without consent
- Complexity: requires registry management, timelocks, notification systems
- Practical: if a new Provider offers better yield, a new Vault deployment lets users explicitly opt-in

**Final decision:** Provider set is immutable at deployment. Adding a new Provider means deploying a new Vault. Users migrate by withdrawing from old and depositing into new.

---

## Discarded: Upgradeable Providers

**Original proposal:** Make Providers upgradeable for bug fixes and protocol changes.

**Why discarded:** Providers are the core trust layer. They hold user capital directly. Upgradeability introduces risk of malicious upgrades. The contracts are simple enough (minimal lending adapters) that the attack surface is small and auditable.

**Final decision:** Providers are immutable. If a Provider needs updating, deploy a new one and a new Vault that references it.

---

## Discarded: Fully Immutable Vault

**Original proposal:** Make both Providers and Vault immutable.

**Why discarded:** The Vault has more complexity (allocation logic, streaming parameters, guardrails) and may need fixes. It never holds USDC directly (all capital sits in Providers), so the risk is lower. The 48h timelock gives users a window to withdraw if they disagree with an upgrade.

**Final decision:** Vault is upgradeable (UUPS + 48h timelock). Providers are immutable.

---

## Discarded: On-Chain Migration Contract (V1 -> V2)

**Original proposal:** Build a migration contract that atomically withdraws from V1 and deposits into V2.

**Why discarded:** Adds complexity for a one-time operation. V1 has relatively few users. The frontend can guide users through a simple withdraw + deposit flow.

**Final decision:** Clean break. No on-chain migration contract. Frontend provides guided flow.

---

## Discarded: Direct User Access to Providers

**Original proposal (in original spec):** Users can deposit directly into Providers, bypassing the Vault. The Vault is optional.

**Why discarded:** Conflicts with the "Vault is sole depositor" constraint. If external users can deposit into Providers, it complicates reward accounting and creates potential for reward dilution during rebalances.

**Final decision:** Providers enforce `authorizedDepositor` check. Only the Vault can deposit. Users interact only with the Vault.

---

## Discarded: ErnWithPendingQueue Pattern

**V1 alternative design** that was never deployed. Used delayed execution with a pending queue.

**How it worked:** Deposits went to a pending queue instead of immediately to Aave. Operations were batched and processed on harvest. Ensured fairness (contributions match returns).

**Why discarded:**
- Delayed execution: users wait for next harvest to have their deposit processed
- Capital inefficiency: pending deposits earn no yield until processed
- Complex state management: more bug surface
- Griefing potential: queue spam attacks
- Higher minimum amounts needed

**Final decision:** Reward streaming (Synthetix pattern) achieves the same fairness goal without delayed execution. Deposits are immediate and start earning proportional rewards right away.

---

## Discarded: Lock Period and Withdrawal Fee

**V1 approach:** 48-hour lock period on deposits, 0.1% withdrawal fee during lock period. Primary defense against frontrunning.

**Why discarded:** Reward streaming eliminates the frontrunning incentive entirely. A frontrunner who deposits before harvest and withdraws immediately after earns ~0 rewards (stream just started, near-zero elapsed time). No fee or lock needed.

**Final decision:** No lock period. No withdrawal fee. Streaming is the sole defense.

---

## Discarded: First-Come-First-Served Loss Socialization

**Alternative for emergency scenarios:** When a Provider is exploited, users who withdraw first get full value; later users get less.

**Why discarded:** Creates panic withdrawals, penalizes slower users (those offline, in different timezones, or less technically sophisticated). Fundamentally unfair.

**Final decision:** Pro-rata haircut. All users share losses proportionally. The Vault's share accounting handles this naturally (totalAssets drops, share price drops, all redemptions reflect the loss equally).

---

## Discarded: `harvestRebalanceGap` Parameter

**Original proposal:** Block rebalances involving a Provider if harvest occurred in the last N hours on that Provider. Prevents rebalancing away from a Provider right after a large harvest (which could "donate" pending stream rewards).

**Why discarded:** Since streaming only happens at the Vault level (not Provider level), this concern no longer applies. Harvest rewards are transferred immediately from Provider to Vault and fed into the Vault's streamer. Rebalancing Providers after harvest has no effect on reward distribution.

**Final decision:** Not needed. The simplified architecture (no Provider-level streaming) eliminates this edge case entirely.

---

## Resolved: Reward Duration Changes

**Question:** What happens if governance changes `REWARD_DURATION` while a stream is active?

**Resolution:** Changes take effect only on the next harvest cycle. The current stream continues with its original `rewardRate` and `periodFinish`. Implementation: store the new duration, apply it when `_notifyReward()` is called during the next harvest.

---

## Resolved: Harvest Caller

**Question:** Who triggers harvest? Permissioned keeper, anyone with MEV protection, or automated via Chainlink/Gelato?

**Resolution:** Permissioned keeper (same as V1). Authorized harvester addresses stored in a mapping. Keeper sets `minOut` for slippage protection. Consider adding on-chain minOut floor as additional safeguard.

---

## Resolved: Protocol Fee Recipient

**Question:** Treasury, fee splitter, or configurable?

**Resolution:** Configurable address, initially set to protocol treasury. It can be changed by governance.

---

## Resolved: Share Transferability

**Question:** Should Vault shares be transferable?

**Resolution:** Yes. Standard ERC20 transfers are enabled. Reward accounting is updated automatically on every transfer via the ERC20 `_update` override, so streaming rewards follow share ownership seamlessly. This was initially planned as non-transferable (same as V1), but was changed to support composability and secondary markets.

---

## Resolved: Deposit Caps

**Question:** Should there be maximum deposit limits?

**Resolution:** Not at launch. It can be added via Vault upgrade if needed. Provider-level caps are naturally enforced by the underlying protocol's limits.

---

## Discarded: On-Chain Migration Helper (Between Vault Versions)

**Original proposal:** A stateless helper contract for atomic migration between Vault versions: `migrate(oldVault, newVault, amount)` that atomically withdraws from old and deposits into new.

**Why discarded:** Same reasoning as V1 migration - adds complexity for a rare operation. The frontend can guide users through a simple withdraw + deposit flow. Provider set changes (the main reason for new Vault deployments) are infrequent.

---

## Resolved: `via_ir` Compiler Pipeline

**Original concern (ERN-427):** `forge test --via-ir` showed failures in reward precision and guardrail timestamp assertions, so we initially kept `via_ir` disabled.

**Re-evaluation (ERN-457):** Failures were caused by test assumptions under IR optimization, not production reward math drift:

- timestamp reads around `vm.warp` used `block.timestamp` and were affected by optimizer CSE behavior
- several precision/conservation tests relied on those warp patterns and became brittle under IR
- one guardrail fuzz test used a fixed 10% movement assumption instead of exact integer movement math

Tests were updated to use `vm.getBlockTimestamp()`-based warps where needed and to compare exact integer movement against exact integer limits.

**Final decision:** Enable `via_ir` in `apps/platform/contracts/v2/foundry.toml`. Contracts V2 test suite passes with `via_ir` enabled (`644 passed, 0 failed, 2 skipped`).

---

## Discarded: Withdrawal Provider Order Hints + Try/Catch

**Original design:** The `Options` struct contained an `address[] providerOrder` field. On withdrawal, the Vault would iterate over hinted providers in order, using try/catch per provider for resilience. If one provider reverted (e.g. liquidity crunch), the catch would skip it and continue to the next.

**Why discarded:**
- Try/catch on external calls is expensive and adds complexity
- The ordered hint system required the frontend to track provider addresses and liquidity state
- A simpler ratio-based approach achieves the same gas optimization goal

**Final decision:** Replaced with `uint256[] providerRatios` in the `Options` struct. Users can pass custom BPS ratios to route deposits/withdrawals to specific providers. The contract enforces that the resulting allocation stays within the `allocationMargin` band. No try/catch — if a provider reverts, the whole transaction reverts.

---

## Discarded: `maxRebalanceAmount` Guardrail

**Original design:** A `maxRebalanceAmount` parameter (in bps of TVL) would cap the total capital movement per `moveFunds` or `rebalance` call. Configurable via `GUARDRAILS_ROLE`.

**Why discarded:**
- The drift invariant on `moveFunds` already constrains movements to those that improve alignment with targets
- The rebalance cooldown prevents rapid repeated calls
- The per-call limit was redundant with the drift check and added gas overhead for validation
- Bundled multisig calls could exceed the per-call limit anyway, making it less effective than intended

**Final decision:** Removed. The drift invariant (`moveFunds` must reduce global drift) and rebalance cooldown provide sufficient protection against excessive fund movements.

---

## Superseded: Stored `harvester` Immutable on Provider

**Original design:** Each Provider stored an `address public immutable harvester` at
construction and exposed an `onlyHarvester` modifier allowing `vault || harvester`
to call harvest. The field was stored but never actually used for authorization
because `harvest()` itself was guarded by `onlyVault`.

**Why superseded:** The unused immutable was a deadweight storage slot / bytecode
cost and created confusion in the interface. It was removed; harvest authorization
flows strictly through the Vault (`onlyVault` on the provider, `HARVESTER_ROLE` /
`DEFAULT_ADMIN_ROLE` on the vault).

**Final decision:** No harvester-address immutable on Provider. The `onlyHarvester`
modifier still exists and is now used for Merkl/Aave reward claiming — it checks
roles on the Vault (`HARVESTER_ROLE || DEFAULT_ADMIN_ROLE`) directly.

---

## Superseded: `unpauseProvider(address)` (no ratios)

**Original design:** `unpauseProvider(address provider)` transitioned a provider
from Paused to Active without touching allocations. Governance was expected to
call `setRebalanceTargets()` afterwards to redistribute allocation.

**Why superseded:** Between unpause and the follow-up `setRebalanceTargets`,
deposits silently routed 100% to HodlProvider for up to 24h (blocked by
`rebalanceCooldown`). See [ERN-622](https://linear.app/ern-app/issue/ERN-622) (M-09).

**Final decision:** Signature is now `unpauseProvider(address provider, uint256[]
calldata newRatios)`. Ratios are mandatory and applied in the same transaction
via `_setRebalanceTargets`, which is itself subject to the rebalance cooldown.
See [operations.md](./operations.md#vault--unpauseprovider).

---

## Superseded: Immutable TWAP Router Parameters

**Original design:** `UniswapV3TwapSwapRouter` fixed `twapWindow` and
`maxDeviationBps` as `immutable` at construction. Any miscalibration required
redeploying the router (and re-registering every TWAP pool).

**Why superseded:** TWAP parameters need to track pool volatility and market
regime changes. See [ERN-599](https://linear.app/ern-app/issue/ERN-599) (L-23).

**Final decision:** Both fields are now mutable with `onlyOwner` setters
(`setTwapWindow`, `setMaxDeviationBps`). The same validation as the constructor
is enforced on each setter call. See [operations.md](./operations.md#uniswapv3twapswaprouter--settwapwindow--setmaxdeviationbps).

---

## Superseded: Sequential Harvest (No Per-Provider Try/Catch)

**Original design:** `harvest()` iterated providers and called
`IProvider(provider).harvest(router)` directly. A single provider reverting
(e.g. Aave pool paused) bricked the whole harvest transaction.

**Why superseded:** Single point of failure for a multi-provider vault. See
[ERN-601](https://linear.app/ern-app/issue/ERN-601) (L-24).

**Final decision:** Each per-provider harvest call is wrapped in `try/catch`;
failing providers contribute zero yield and the aggregate swap/notify continues.
See [constraints.md](./constraints.md#harvest-is-best-effort-per-provider).

---

## Superseded: No Name / Symbol on Initialize

**Original design:** The vault's ERC20 `name` and `symbol` were hardcoded in the
implementation contract (e.g. `"Ern Vault"` / `"ernV"`).

**Why superseded:** Multiple vault deployments need distinguishable share tokens,
and the hardcoded strings made explorer/wallet UX identical across products.
See [ERN-591](https://linear.app/ern-app/issue/ERN-591) (L-20).

**Final decision:** `initialize()` takes `string memory name_, string memory
symbol_` as the last two parameters; both must be non-empty (reverts
`EmptyString`). See [operations.md](./operations.md#vault--initialize).

---

## Superseded: Inline Merkl Swap + Redeposit

**Original design (M-07 / ERN-619 first draft):** `claimMerkl` on the Provider
base claimed Merkl rewards, swapped each reward token to the underlying via an
approved swap router, and redeposited the proceeds into the lending protocol —
creating harvestable yield in the regular `vault.harvest()` pipeline.

**Why superseded:** The on-chain swap path added significant bytecode and
increased attack surface (reward-token approvals, nested swap-router
interactions). The external rewards flow is infrequent and amenable to an
off-chain workflow.

**Final decision:** `claimMerkl` now just claims tokens — they remain on the
Provider for off-chain recovery via `rescue()`. Same approach is used for
Aave incentive rewards (`AaveV3Provider.claimRewards(rewardsController)`). The
operator swaps the tokens off-chain and seeds the proceeds back as extra yield.
See [operations.md](./operations.md#provider-base--claimmerkl).

---

## Superseded: "Unharvested Yield in Share Price" — Accepted Risk Stance

**Original stance (before the `min(deposited, assets)` change):** `totalAssets()` included unharvested yield from
every active provider. Depositors entering between harvests received fewer shares,
and those shares were worth slightly less after harvest. This was documented as an
acknowledged risk with a quantified impact (e.g. a 10,000 USDC deposit before
harvest lost ~1.37 USDC / 0.014%). The rationale was:

> Fixing this would require `totalAssets()` to use `totalDeposited()` instead of
> provider `totalAssets()`, which changes core ERC-4626 semantics and introduces
> risk for marginal benefit.

Mitigations relied on: (1) frequent automated harvests to shrink the window,
(2) reward streaming to dilute the sniping window, (3) the virtual shares offset.

**Why superseded:** The audit turned up concrete exploit variants whose combined
severity outweighed the "marginal benefit" framing:

- [ERN-643](https://linear.app/ern-app/issue/ERN-643) — Harvest sandwich
- [ERN-623](https://linear.app/ern-app/issue/ERN-623) (H-01) — Reward sniping via frontrun
- [ERN-621](https://linear.app/ern-app/issue/ERN-621) (M-08) — Inflation-attack variant
- [ERN-624](https://linear.app/ern-app/issue/ERN-624) (M-10) — Unharvested yield withdrawal DoS
- [ERN-586](https://linear.app/ern-app/issue/ERN-586) (L-17) — Depositor share dilution

**Final decision:** `totalAssets()` now caps each provider contribution at
`min(deposited, assets)`. Yield becomes invisible to share price and reaches
users only through the reward-streaming path. ERC-4626 semantics are preserved
at the vault level. See [security.md](./security.md#unharvested-yield-is-invisible-to-share-price).

---

## Superseded: Float-Rounding in `_pullFromProviders`

**Original design:** `_pullFromProviders` computed per-provider amounts with
`Math.mulDiv` (floor rounding) and assigned the `remaining` dust to the last
active provider. With 3+ providers of equal deposits, accumulated floor dust
could push the last provider's withdrawal above its `_totalDeposited`, bricking
the withdrawal with `WithdrawExceedsDeposited`.

**Why superseded:** Real-world DoS vector — see
[ERN-618](https://linear.app/ern-app/issue/ERN-618) (M-06).

**Final decision:** Intermediate providers now use `Math.Rounding.Ceil` and are
clamped to `totalAssets()`; the last provider's `remaining` is therefore always
≤ its deposited cap.
