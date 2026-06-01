# ErnVaultV2 Operations Guide

## emergencyExitProvider

## Signature

```solidity
function emergencyExitProvider(address provider) external
```

**Access:** `DEFAULT_ADMIN_ROLE` only.

## Required operational flow: harvest first, exit second (atomically)

> **Always batch `harvest(provider)` **before** `emergencyExitProvider(provider)` in the
> **same transaction** (multicall or multisig bundle). Do NOT submit them as two separate
> transactions.**

### Why

`withdrawAll()` returns principal + accrued yield as a single amount; the full recovered
balance is deposited into the HodlProvider and counted as its principal. This causes an
instantaneous jump in the vault's `totalAssets()` (and therefore share price), which a
searcher can frontrun — e.g. deposit right before the exit tx, redeem right after — to
steal yield from existing depositors.

Calling `harvest(provider)` first streams the accrued yield over `rewardDuration` (~7 days)
via the Synthetix-style streaming mechanism, so the emergency exit then only moves
principal and cannot be sandwiched for yield.

### Recommended batch

```solidity
// In a single multicall / multisig bundle (admin also holds HARVESTER_ROLE or delegates):
address[] memory toHarvest = new address[](1);
toHarvest[0] = provider;
vault.harvest(toHarvest, minRate, approvedRouter, swapData);
vault.emergencyExitProvider(provider);
```

If the underlying protocol is unresponsive and `harvest(provider)` would revert, call
`pauseProvider(provider)` first and retry the exit once the protocol recovers. If the
protocol will never recover, the yield-jump loss is accepted as the cost of rescuing
principal — exit without a preceding harvest in this case.

See [ERN-604] for the vulnerability context ([M-02] Emergency exit allows frontrunning
of yield theft via `provider.withdrawAll`).
## Vault bootstrap: minimal initial seeding

## Summary

> **Every vault must be deployed with a minimal permanent seed deposit (held by the deployer
> / governance and never withdrawn) so `totalSupply` can never reach 0 while a reward stream
> is active.**

A seed of a single whole unit of the underlying (e.g. 1 USDC for a USDC vault) is sufficient.
The seed shares must be held by an address that will not withdraw them for the lifetime of
the vault (typically the deployer EOA burning the shares by sending them to a dead address,
or a governance multisig committed to never redeeming them).

## Why

`RewardStreaming._rewardPerToken()` freezes when `totalSupply == 0` — rewards continue to
"stream" wall-clock time but accrue to nobody, because there are no shares to distribute
them across. Two failure modes follow:

1. **Mid-stream drain.** A harvest starts a 7-day stream. If every depositor withdraws at
   hour 1, the remaining ~6 days of rewards accrue to a zero-supply vault and are lost.
2. **Stream expires during zero supply.** Once `block.timestamp >= periodFinish`, the next
   `_notifyReward()` computes `leftover = 0` and the stranded tokens are excluded from the
   new stream. Recovery is not possible: `_rewardToken` is a protected token and `rescue()`
   refuses to move it.

Seeding the vault with a permanent minimal deposit guarantees `totalSupply > 0` for the
lifetime of the contract, so `_rewardPerToken()` always progresses and no reward tokens
can be stranded.

## Recommended deployment procedure

```solidity
// 1. Deploy and initialize the vault normally.
vault.initialize(...);

// 2. Seed with a minimal deposit from the deployer (approve first).
IERC20(asset).approve(address(vault), SEED_AMOUNT); // e.g. 1 USDC = 1e6
uint256 seedShares = vault.deposit(SEED_AMOUNT, address(deployer));

// 3. Lock the seed shares permanently. Either:
//    a) Transfer to a burn address (e.g. address(0xdead)), or
//    b) Keep them in a multisig that is committed to never calling withdraw/redeem.
vault.transfer(address(0xdead), seedShares);

// 4. Only now grant HARVESTER_ROLE and begin normal operations.
```

Performing the seed **before** the first `harvest()` also protects the first reward stream
(the shares backing the seed absorb rewards that would otherwise strand).

## Operational note

Beyond initial seeding, operators should avoid actions that would drain the vault to zero
supply while a stream is open — e.g. a governance-driven mass exit should be scheduled to
complete either before the current `periodFinish` or after it, not partway through. A
permanent seed makes this a soft constraint rather than a hard one.

See [ERN-616] for the vulnerability context ([L-27] Rewards lost when `totalSupply` is zero
during an active reward stream) and PR [#541](https://github.com/ernorg/monorepo/pull/541)
for the precedent of documenting an operational mitigation in lieu of a contract change.

## unpauseProvider
How-to reference for operator-facing functions on `ErnVaultV2`, `Provider`, and
`UniswapV3TwapSwapRouter`. Covers signatures, parameters, side effects, revert
conditions, and operational guidance.

---

## Vault — `initialize`

```solidity
function initialize(
    address asset_,
    address rewardToken_,
    address swapRouter_,
    address[] memory providers_,
    uint256[] memory allocations_,
    uint256 rewardDuration_,
    uint16 protocolFeeBps_,
    address feeRecipient_,
    address owner_,
    address governanceTimelock_,
    string memory name_,
    string memory symbol_
) external initializer
```

**Access:** Callable once on the proxy, immediately after deployment.

| Parameter | Notes |
|---|---|
| `name_` / `symbol_` | ERC20 name and symbol for the vault share token. Must be non-empty (reverts with `EmptyString`). Required for compatibility with tokens that don't expose `symbol()`/`name()` at construction time — see [ERN-591](https://linear.app/ern-app/issue/ERN-591). |
| `providers_` | Ordered list. **Last entry must be the HodlProvider.** |
| `allocations_` | BPS array. May be shorter than `providers_`; missing trailing entries are treated as `0`. Must sum to `BPS_BASE` (10,000). |
| `protocolFeeBps_` | Capped at `MAX_PROTOCOL_FEE_BPS` (2,000 = 20%). |

Use `"Ern Vault V2 USDC-WBTC"` / `"ernV2-USDC-WBTC"` style conventions for name/symbol.

---

## Vault — `unpauseProvider`

```solidity
function unpauseProvider(address provider, uint256[] calldata newRatios) external
```

**Access:** `DEFAULT_ADMIN_ROLE` only.

| Parameter | Description |
|---|---|
| `provider` | Provider address to unpause. Must be in `Paused` status. |
| `newRatios` | New target allocations in BPS. Must sum to `BPS_BASE`. Array length should match the non-hodl provider count; HodlProvider absorbs the remainder. |

### Behavior

1. Validates the provider is registered and currently `Paused`
2. Sets status to `Active`
3. Re-approves the asset token for the provider (`forceApprove` to `type(uint256).max`)
4. Calls `_setRebalanceTargets(newRatios)` to set the new target allocations

The ratios only move **target allocations for new deposits**. Existing funds in
providers are NOT moved — use `rebalance()` or `moveFunds()` afterwards if
redistribution is needed.

### Example

```solidity
// Restore 60/40 split (3 providers: A, B, Hodl)
uint256[] memory ratios = new uint256[](2);
ratios[0] = 6000;
ratios[1] = 4000;
vault.unpauseProvider(address(providerA), ratios);
```

### Reverts

| Error | Condition |
|---|---|
| `InvalidProvider` | Address is not a registered provider |
| `ProviderNotPaused` | Provider is Active or Exited (not Paused) |
| `RebalanceCooldown` | A rebalance occurred within the cooldown window (see [constraints](constraints.md#rebalance-cooldown)) |
| `InvalidAllocations` | Ratios do not sum to BPS_BASE, or assign non-zero to an inactive provider |

Fixes [ERN-622](https://linear.app/ern-app/issue/ERN-622) (M-09).

---

## Vault — `setRebalanceCooldown`

```solidity
function setRebalanceCooldown(uint256 cooldown) external
```

**Access:** `GUARDRAILS_ROLE` only.

The cooldown must satisfy `MIN_REBALANCE_COOLDOWN (24h) <= cooldown <= MAX_REBALANCE_COOLDOWN (30 days)`.
The upper bound prevents an admin from bricking rebalance operations by setting an
arbitrarily long cooldown — see [ERN-572](https://linear.app/ern-app/issue/ERN-572) (L-10).

Reverts with `InvalidCooldown` if outside the allowed band.

---

## AaveV3Provider — `claimRewards`

```solidity
function claimRewards(address rewardsController) external
```

**Access:** Vault's `HARVESTER_ROLE` or `DEFAULT_ADMIN_ROLE` (enforced via `onlyHarvester`).

| Parameter | Description |
|---|---|
| `rewardsController` | Address of the Aave V3 `RewardsController` on the target chain. |

### Behavior

1. Builds an `assets` array containing the provider's receipt token (aUSDC, spUSDC, etc.)
2. Calls `RewardsController.claimAllRewards(assets, address(this))` — all unclaimed
   incentive tokens (AAVE, OP, ARB, etc.) land on the provider contract
3. Emits `AaveRewardsClaimed(rewardsController)`

Claimed tokens **stay on the provider**. The admin recovers them via
`provider.rescue(token, recipient, amount)` (DEFAULT_ADMIN_ROLE), swaps off-chain,
and feeds the proceeds back to the vault as extra yield in a subsequent harvest.

Addresses [ERN-614](https://linear.app/ern-app/issue/ERN-614) (M-03).

---

## Provider (base) — `claimMerkl`

```solidity
function claimMerkl(
    address distributor,
    address[] calldata tokens,
    uint256[] calldata amounts,
    bytes32[][] calldata proofs
) external
```

**Access:** `onlyHarvester` (Vault's `HARVESTER_ROLE` or `DEFAULT_ADMIN_ROLE`).

Claims Merkl distributor rewards (e.g. MORPHO, CRV, CVX) that sit outside the
vault's share appreciation. Claimed tokens stay on the provider and are
rescued off-chain (same pattern as `claimRewards`).

| Parameter | Description |
|---|---|
| `distributor` | Merkl Distributor contract on the target chain |
| `tokens` | Reward token addresses to claim |
| `amounts` | Cumulative claimable amounts per token (Merkl tracks deltas internally) |
| `proofs` | Merkle proofs for each `(user=provider, token, amount)` tuple |

Reverts with `ArrayLengthMismatch` if the three arrays are not equal length.

Addresses [ERN-619](https://linear.app/ern-app/issue/ERN-619) (M-07).

---

## UniswapV3TwapSwapRouter — `setTwapWindow` / `setMaxDeviationBps`

Both are `onlyOwner` on the router. They replace what used to be immutable
constructor-only parameters, so the TWAP floor can adapt to changing market
conditions without redeployment.

```solidity
function setTwapWindow(uint32 newWindow) external
function setMaxDeviationBps(uint16 newMaxDeviationBps) external
```

| Setter | Bounds |
|---|---|
| `setTwapWindow` | `newWindow >= MIN_TWAP_WINDOW (1800s / 30 min)`. Reverts `InvalidTwapWindow`. |
| `setMaxDeviationBps` | `0 < newMaxDeviationBps < BPS_BASE (10_000)`. Reverts `InvalidMaxDeviation`. |

Both emit a `*Updated(old, new)` event on success.

Fixes [ERN-599](https://linear.app/ern-app/issue/ERN-599) (L-23).

---

## UniswapV3TwapSwapRouter — `setTwapPool`

```solidity
function setTwapPool(address tokenA, address tokenB, address pool) external
```

**Access:** `onlyOwner`.

Registers a Uniswap V3 pool as the TWAP oracle for a token pair. The pool is
validated on two axes:

1. **Token ordering** — the pool's `token0`/`token1` must match the provided pair
   (in either order). Reverts `PoolNotSet` on mismatch.
2. **Factory provenance** — the pool's `fee()` is looked up in the Uniswap V3
   factory; the returned address must equal the supplied pool. Reverts
   `PoolNotFromFactory` otherwise. This prevents registering attacker-deployed
   pool contracts — see [ERN-573](https://linear.app/ern-app/issue/ERN-573) (L-11).

Order-independent: `getTwapPool(A, B)` and `getTwapPool(B, A)` return the same pool.

---

## Vault — `harvest` (operational note)

```solidity
function harvest(address[] calldata providers, uint256 minRate, address router, bytes calldata swapData) external
```

Behavior is documented in [README.md#harvest-flow](./README.md#harvest-flow), but
there's one operational detail worth calling out: the per-provider `harvest()`
call is wrapped in `try/catch`. A revert inside a single provider's harvest path
(e.g. an Aave pool pause, a broken ERC4626 vault) does **not** block the
aggregate harvest — the bad provider yields 0 and the rest continue.

Addresses [ERN-601](https://linear.app/ern-app/issue/ERN-601) (L-24).

If all listed providers fail (and therefore `totalYield == 0`), the function
returns silently without swapping or notifying rewards.
