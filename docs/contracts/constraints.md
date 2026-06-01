# ErnVaultV2 Constraints

Behavioral and input constraints that are enforced on-chain. These are the
"why does this revert?" answers that operators need before scripting multisig
transactions.

---

## Rebalance Cooldown

A `rebalanceCooldown` (min 24h, max 30 days, configurable by `GUARDRAILS_ROLE`)
enforces a minimum interval between target allocation changes. This prevents
rapid-fire rebalancing that could be exploited for MEV extraction or used to
destabilize provider allocations.

Constants:

- `MIN_REBALANCE_COOLDOWN = 24 hours`
- `MAX_REBALANCE_COOLDOWN = 30 days` — upper cap added per [ERN-572](https://linear.app/ern-app/issue/ERN-572) (L-10) so the admin cannot brick rebalances by setting an arbitrarily long cooldown.

### Where it applies

The cooldown is enforced inside `_setRebalanceTargets()`, which is called by:

- `setRebalanceTargets()` — standalone target-setting by the asset manager
- `rebalance()` — target-setting + fund movements by the asset manager
- **`unpauseProvider()`** — unpausing a provider requires new allocation ratios,
  which go through `_setRebalanceTargets()` and are therefore subject to the
  cooldown

### Operational impact on unpause

If a rebalance occurred within the cooldown window, `unpauseProvider()` will
revert with `RebalanceCooldown`. The admin must wait for the cooldown to expire
before unpausing.

**This is intentional.** The alternative (bypassing cooldown for unpause)
would weaken the guardrail for all admin operations. Since pausing is an
emergency action and the provider can remain paused safely until the cooldown
expires, the constraint is acceptable.

**Workflow when cooldown is active:**

1. Pause the provider (immediate, no cooldown)
2. Wait for the cooldown window to pass
3. Unpause with the desired allocation ratios

If the situation is truly urgent, the `GUARDRAILS_ROLE` can reduce the
cooldown via `setRebalanceCooldown()` (floor is still 24h).

---

## Harvest is Best-Effort Per Provider

Inside `harvest()`, each `IProvider(provider).harvest(router)` call is wrapped
in `try/catch`. A revert inside a single provider's harvest path contributes
zero yield — the remaining providers continue, and the aggregate swap/notify
still runs if `totalYield > 0`.

Operational implications:

- A harvest transaction **never reverts because of one broken provider**. An
  Aave pool pause or a broken ERC4626 vault no longer bricks the whole
  harvest.
- If you intend to harvest a specific provider and it reverts internally, the
  yield for that cycle is lost (until the next harvest). Monitor the
  `Harvested(yieldAmount)` emissions per provider to detect this.
- If **all** listed providers fail, `totalYield == 0` and the function
  returns silently — no swap, no reward notification.

Addresses [ERN-601](https://linear.app/ern-app/issue/ERN-601) (L-24).

---

## TWAP Router Parameter Bounds

`UniswapV3TwapSwapRouter` exposes two `onlyOwner` setters introduced by
[ERN-599](https://linear.app/ern-app/issue/ERN-599) (L-23):

| Setter | Constraint | Error on violation |
|---|---|---|
| `setTwapWindow` | `window >= MIN_TWAP_WINDOW (1800s)` | `InvalidTwapWindow` |
| `setMaxDeviationBps` | `0 < bps < BPS_BASE (10_000)` | `InvalidMaxDeviation` |

The same bounds are enforced in the constructor.

---

## Non-Empty Name / Symbol on Initialize

`initialize()` reverts with `EmptyString` if either `name_` or `symbol_` is
empty. This is deliberate so that vault shares always have a human-readable
identifier for wallets / explorers.

Origin: [ERN-591](https://linear.app/ern-app/issue/ERN-591) (L-20). Some
"weird" ERC20s don't expose `symbol()` via the standard interface, so the
vault captures these strings at deploy time rather than reading them from the
underlying asset.

---

## Provider-Level Invariants

These are enforced by the `Provider` base contract and are worth knowing when
scripting admin operations:

- `_totalDeposited` is never written down silently on a loss (any write-down
  happens via an explicit admin path). A loss shows up as
  `totalAssets() < _totalDeposited`.
- `harvest()` returns `0` when `totalAssets() <= _totalDeposited` (the HWM
  gate), which is why lossy providers produce no yield until they fully
  recover.
- The vault's `totalAssets()` caps each provider's contribution at
  `min(deposited, assets)` so yield is invisible to the share price until the
  streaming mechanism releases it. This was shipped as part of the audit
  remediation.
