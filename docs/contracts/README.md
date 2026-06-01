# Vault V2 Specification

Final consolidated spec for the Ern Vault V2 contracts. This document is the single source of truth for implementation.

For sequence diagrams, see [sequences.md](./sequences.md).
For security edge cases and guardrails, see [security.md](./security.md).
For discarded options and resolved discussions, see [archive.md](./archive.md).

---

## Terminology

| Term | Description |
|------|-------------|
| **Vault** | Top-level user-facing contract. Users deposit USDC, receive shares, earn streamed rewards. Manages allocation across Providers. (Previously called "MetaVault".) |
| **Provider** | Protocol-specific adapter wrapping a lending protocol (Aave, Spark, etc.). Minimal deposit/withdraw interface with harvest capability. Not ERC4626 — the Vault is the sole depositor, so no share token or multi-user accounting is needed. No streaming logic. (Previously called "SubVault".) |
| **Reward Token** | The token users earn (e.g. WBTC). Different from the deposit token (USDC). |
| **Harvester** | Authorized address (keeper/bot) that triggers yield harvesting via the Vault. Granted `HARVESTER_ROLE` via AccessControl on the Vault. The Vault then calls into each Provider's `harvest(recipient)` (Providers enforce `onlyVault`). |
| **Asset Manager** | Multisig that controls allocation ratios and triggers rebalances. |
| **HodlProvider** | A special Provider that simply holds the underlying asset without deploying to any lending protocol. Required as the last provider in every Vault — serves as a no-fail safety net for emergency exits and admin-directed fund movements. Paused/exited providers' allocations are transferred to it. |

---

## Architecture Overview

```text
Users
  │
  ▼
Vault (ERC4626 + Reward Streaming)
  ├── Allocation ratios (governance-controlled)
  ├── Reward streaming (Synthetix pattern, 7-day window)
  ├── User share accounting
  │
  ├──▶ Provider: Aave (lending adapter)
  │      └── Aave V3 Pool
  │
  ├──▶ Provider: Spark (lending adapter)
  │      └── Spark Protocol
  │
  ├──▶ Provider: ... (future, requires new Vault deployment)
  │
  └──▶ HodlProvider (idle-funds safety net, always last)
         └── Holds underlying directly (no lending protocol)
```

Key constraint: **Vault is the sole depositor in each Provider.** Enforced on-chain via `onlyVault` modifier on Provider `deposit()`. This eliminates the need for reward streaming at the Provider level.

---

## Core Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Streaming layer | **Vault only** | Vault is the sole Provider depositor, so no frontrunning risk at Provider level. Providers work like V1 (immediate). Streaming only needed where multiple users exist (Vault). |
| Provider set | **Immutable at deployment** | Adding a new provider (e.g. Morpho) requires deploying a new Vault. Users opt-in by migrating. Eliminates provider manipulation attack surface. |
| Upgradeability | **Hybrid** | Providers: immutable. Vault: upgradeable (UUPS + governance timelock). Vault never holds USDC directly; all capital sits in Providers. |
| Multi-reward tokens | **Separate deployments** | USDC->WBTC and USDC->ETH are separate Vault+Provider stacks. Complete risk isolation. |
| V1 migration | **Clean break** | Users withdraw from V1 and deposit into V2 manually. Frontend provides guided flow. |
| Auto-claim | **Opt-in flag** | `depositWithOpts()`, `withdrawWithOpts()`, and `redeemWithOpts()` accept an `Options` struct with a `claimRewards` flag. Frontend defaults to `true`. No forced auto-claim at contract level. |
| Withdrawal fallback | **Custom ratios or proportional** | Proportional withdrawal by default (weighted by each provider's deposited amount). Optional `providerRatios` in `Options` struct allow frontend to specify custom distribution ratios; the resulting allocation must stay within the configured `allocationMargin`. |
| Reward streaming duration | **7 days** | Eliminates frontrunning. Under daily harvests, converges to near-continuous flow within ~7 days. Configurable by governance. |
| Share transfers | **Enabled** | Standard ERC20 transfers. Reward accounting is updated automatically on every transfer via the `_update` override, so streaming rewards follow share ownership seamlessly. |
| Lock period / withdrawal fee | **Removed** | Streaming mechanism eliminates frontrunning incentive. No need for lock period or withdrawal fee. |

---

## Contract Hierarchy

```text
RewardStreaming (mixin / base)
├── Synthetix-style streaming logic (~20 lines of state + modifier)

Rescuable (mixin / base)
├── Token rescue for stuck tokens (excluding protected tokens)

Provider (lending adapter, immutable, ERC165)
├── deposit/withdraw to underlying lending protocol (vault-only, not ERC4626)
├── harvest: calculate yield, withdraw from protocol, send underlying to recipient (no swap)
├── onlyVault: only Vault can deposit/withdraw/harvest
├── No reward streaming, no per-user accounting, no share token
│
├── AaveV3Provider extends Provider
│   └── Aave V3: supply/withdraw aUSDC
├── SparkProvider extends AaveV3Provider
│   └── Spark Protocol (Aave V3 fork): supply/withdraw spTokens
├── HodlProvider extends Provider
│   └── Holds underlying directly (no lending protocol, safety net)
└── ... (one per supported protocol)

VaultRebalanceLib (external library)
├── Drift computation, target validation, movement execution

VaultEmergencyLib (external library)
├── Emergency exit logic (withdrawAll + deposit to HodlProvider)

Vault (ERC20 + ERC4626-like + RewardStreaming + AccessControl + UUPSUpgradeable + Rescuable)
├── User deposits/withdrawals (USDC)
├── Share minting/burning (standard ERC20, fully transferable)
├── Allocation ratio management
├── Reward streaming to users (Synthetix pattern)
├── Rebalance logic (setRebalanceTargets / moveFunds / rebalance)
├── Harvest: calls Providers, swaps via whitelisted router, streams rewards
├── Router whitelist for swap routers (EnumerableSet)
├── Provider set: fixed at deployment (immutable array, last must be HodlProvider)
├── Emergency management: pause/unpause/exit individual Providers
└── Interacts with Providers as sole depositor
```

---

## Provider Contract

Simple lending adapter with a minimal deposit/withdraw interface. Not ERC4626 — since the Vault is the sole depositor, there is no need for a share token, allowances, or multi-user accounting. Implements ERC-165 so the Vault can verify provider compliance at deployment. Extends `Rescuable` for stuck token recovery (underlying asset is protected).

### State

```solidity
address public immutable vault;           // authorized depositor (the Vault)
IERC20 internal immutable _asset;         // e.g. USDC
address public immutable harvester;       // stored but NOT used for authorization (harvest is onlyVault)
uint256 internal _totalDeposited;         // net underlying deposited by the Vault
// Protocol-specific state (aToken address, pool address, etc.)
```

> Note: The `harvester` immutable is set at construction and an `onlyHarvester` modifier is defined (allowing `vault || harvester`), but `harvest()` is guarded by `onlyVault` — the harvester address **cannot** call harvest in the current implementation. The field is stored for potential future use.

### Interface

```solidity
// View functions
function vault() external view returns (address);
function asset() external view returns (address);
function totalAssets() external view returns (uint256);
function totalDeposited() external view returns (uint256);

// Vault-only deposit/withdraw (no share token, no multi-user params)
function deposit(uint256 assets) external;
function withdraw(uint256 assets) external;
function withdrawAll() external returns (uint256 assets);

// Harvest — withdraw yield only, send underlying to recipient (no swap)
function harvest(address recipient) external returns (uint256 yieldAmount);
```

### Harvest Flow (Provider)

1. Calculate yield: `totalAssets() - totalDeposited()` (protocol-specific)
2. Withdraw yield from lending protocol
3. Transfer underlying (e.g. USDC) to `recipient` (typically the swap router, for gas efficiency)
4. Emit `Harvested(yieldAmount)`

The Provider does **not** swap to reward token. The Vault batches yield from multiple providers and performs a single DEX swap for better execution and lower gas. Sending yield directly to the swap router avoids an extra transfer hop through the Vault.

### Access Control

- `deposit()` / `withdraw()` / `withdrawAll()`: only callable by `vault` (`onlyVault`)
- `harvest()`: only callable by `vault` (`onlyVault`) — the Vault enforces `HARVESTER_ROLE` on the caller before delegating
- Rescue: authorized via the Vault's `DEFAULT_ADMIN_ROLE`
- No admin functions post-deployment (immutable)

### ERC4626Provider Limitations

The `ERC4626Provider` is a concrete contract that interacts with external vaults through OpenZeppelin's standard `IERC4626` interface (3-parameter `withdraw`/`redeem`). It is **not** a blanket adapter for every ERC4626-labeled vault.

**Current concrete implementation:** `ERC4626Provider` itself. Protocol-specific providers may inherit from it to add integrations or logic for particular ERC4626-compliant vaults.

**Non-standard vaults require dedicated providers.** For example, Yearn V3 vaults expose standard ERC4626 functions but default to `maxLoss=0`, causing withdrawals to revert on any realized strategy loss. Yearn V3 provides extended 4-parameter functions to tolerate losses, but these are not accessible through `IERC4626`. A `YearnV3Provider` would need to call these extended functions directly. See [L-29] ERN-625 for full details.

---

## Vault Contract

User-facing contract. Manages allocation, streaming, and user interactions.

### State

```solidity
// Constants
bytes32 public constant HARVESTER_ROLE = keccak256("HARVESTER_ROLE");
bytes32 public constant ASSET_MANAGER_ROLE = keccak256("ASSET_MANAGER_ROLE");
bytes32 public constant GOVERNANCE_ROLE = keccak256("GOVERNANCE_ROLE");
bytes32 public constant GUARDRAILS_ROLE = keccak256("GUARDRAILS_ROLE");
uint256 public constant BPS_BASE = 10_000;
uint256 public constant MAX_PROTOCOL_FEE_BPS = 2_000; // 20% cap
uint256 public constant MIN_REBALANCE_COOLDOWN = 24 hours;
uint8   public constant DECIMALS_OFFSET = 6;          // virtual shares for donation-attack protection

// Core storage (set during initialization, not Solidity immutables due to upgradeable pattern)
IERC20 private _asset;               // underlying deposit token (e.g. USDC)
uint8  private _underlyingDecimals;

// Provider management (immutable after deployment)
address[] private _providers;                          // fixed set of Provider addresses (last must be HodlProvider)
mapping(address => bool) private _isProvider;          // fast lookup
mapping(address => uint256) public targetAllocation;   // basis points per provider (must sum to 10000)

// Router whitelist (EnumerableSet for enumeration support)
EnumerableSet.AddressSet private _approvedRouterSet;   // swap routers approved for harvest

// Reward streaming (Synthetix pattern — inherited from RewardStreaming)
// IERC20 internal _rewardToken;
// uint256 public rewardRate;          // reward tokens per second, scaled by REWARD_RATE_PRECISION (1e18)
// uint256 public periodFinish;        // when current stream ends
// uint256 public rewardPerTokenStored; // cumulative rewards per share, scaled by ACC_REWARD_PRECISION (1e36)
// uint256 public lastUpdateTime;
// uint256 public rewardDuration;      // default 7 days, governance-configurable
// mapping(address => uint256) public userRewardPerToken;
// mapping(address => uint256) public accruedRewards;

// Precision constants (from RewardStreaming — see "Precision" section below)
// uint256 constant REWARD_RATE_PRECISION = 1e18;
// uint256 constant ACC_REWARD_PRECISION  = 1e36;

// Fees
uint256 public protocolFeeBps;      // protocol fee in bps (taken from harvested rewards)
address public feeRecipient;        // recipient of protocol fees
address public governanceTimelock;  // timelock contract granted GOVERNANCE_ROLE

// Asset manager guardrails
uint256 public maxAllocationPerProvider;  // e.g. 8000 (80%), 0 = disabled
uint256 public rebalanceCooldown;         // e.g. 24 hours, must be >= MIN_REBALANCE_COOLDOWN once set
uint256 public lastRebalanceTimestamp;

// Allocation margin
uint256 public allocationMargin;          // tolerance band (bps) for custom-ratio routing, 0 = disabled

// Emergency state
mapping(address => ProviderStatus) private _providerStatus;  // Active / Paused / Exited per provider
```

### Core Interface

```solidity
// Options struct for user operations.
// NOTE: adding/removing fields is ABI-breaking (structs are encoded as tuples).
struct Options {
    bool claimRewards;           // if true, claim pending streamed rewards atomically
    uint256[] providerRatios;    // custom distribution ratios (must sum to BPS_BASE); empty = default (targets for deposits, deposit-weighted for withdrawals)
}

// Provider operational state
enum ProviderStatus { Active, Paused, Exited }

// A single fund movement between two providers (used by moveFunds)
struct AssetManagerMovement {
    uint256 fromIndex;
    uint256 toIndex;
    uint256 amount;
}

// User operations (options-aware variants)
function depositWithOpts(uint256 assets, Options calldata opts) external returns (uint256 shares);
function withdrawWithOpts(uint256 assets, Options calldata opts) external returns (uint256 shares);
function redeemWithOpts(uint256 shares, Options calldata opts) external returns (uint256 assets);
function claimRewards() external returns (uint256 rewards);

// Standard ERC4626 entry points (no options — for integrations and composability)
function deposit(uint256 assets, address receiver) external returns (uint256 shares);
function mint(uint256 shares, address receiver) external returns (uint256 assets);
function withdraw(uint256 assets, address receiver, address owner) external returns (uint256 shares);
function redeem(uint256 shares, address receiver, address owner) external returns (uint256 assets);

// Harvester operations (HARVESTER_ROLE or DEFAULT_ADMIN_ROLE)
function harvest(address[] calldata providers, uint256 minRate, address router, bytes calldata swapData) external;

// Asset manager operations (ASSET_MANAGER_ROLE)
function setRebalanceTargets(uint256[] calldata newRatios) external;
function moveFunds(AssetManagerMovement[] calldata movements) external;
function rebalance(uint256[] calldata newRatios) external; // convenience: setRebalanceTargets + computed movements

// Governance (DEFAULT_ADMIN_ROLE)
function setRewardDuration(uint256 newDuration) external;
function setProtocolFeeBps(uint256 newFeeBps) external;
function setFeeRecipient(address newRecipient) external;
function revokeRouter(address router) external;  // instant (emergency)
function setAllocationMargin(uint256 marginBps) external;

// Governance (GOVERNANCE_ROLE — timelocked)
function approveRouter(address router) external;

// Guardrails (GUARDRAILS_ROLE)
function setMaxAllocationPerProvider(uint256 maxAlloc) external;
function setRebalanceCooldown(uint256 cooldown) external;

// Emergency (DEFAULT_ADMIN_ROLE)
function pauseProvider(address provider) external;
function unpauseProvider(address provider) external;
function emergencyExitProvider(address provider) external;

// View functions
function earned(address user) external view returns (uint256);
function rewardPerToken() external view returns (uint256);
function rewardToken() external view returns (address);
function isApprovedRouter(address router) external view returns (bool);
function getApprovedRouters() external view returns (address[] memory);
function getProviders() external view returns (address[] memory);
function governanceTimelock() external view returns (address);
function allocationMargin() external view returns (uint256);
function providerStatus(address provider) external view returns (ProviderStatus);
```

### Reward Streaming Math

On every user interaction (deposit, withdraw, transfer, claim), `_updateRewards` runs (triggered via the ERC20 `_update` override for mint/burn/transfer, and directly for claims):

```
elapsed = min(block.timestamp, periodFinish) - lastUpdateTime
rewardPerToken += rewardRate * elapsed * ACC_REWARD_PRECISION / (totalSupply * REWARD_RATE_PRECISION)
lastUpdateTime = block.timestamp

// Per user:
accruedRewards[user] += balanceOf(user) * (rewardPerToken - userRewardPerToken[user]) / ACC_REWARD_PRECISION
userRewardPerToken[user] = rewardPerToken
```

On harvest notification (Provider sends reward tokens to Vault):

```
if (block.timestamp < periodFinish):
    leftover = rewardRate * (periodFinish - block.timestamp) / REWARD_RATE_PRECISION
else:
    leftover = 0

rewardRate = (leftover + newRewards) * REWARD_RATE_PRECISION / rewardDuration
periodFinish = block.timestamp + rewardDuration
```

> **Operational requirement:** every vault must be deployed with a minimal permanent seed deposit so `totalSupply` can never reach 0 while a reward stream is active. If `totalSupply` hits 0 mid-stream, the remaining rewards accrue to nobody and cannot be recovered (the reward token is protected from rescue). See [operations.md](./operations.md#vault-bootstrap-minimal-initial-seeding) for the recommended bootstrap procedure and rationale ([L-27] / [ERN-616](https://linear.app/ern-app/issue/ERN-616)).

#### Precision

The reward token may have few decimals (e.g. WBTC = 8) while the underlying/shares may
have up to 18. Without sufficient scaling, integer division truncates small values to zero.

| Constant | Value | Applied to | Why |
|----------|-------|------------|-----|
| `REWARD_RATE_PRECISION` | 1e18 | `rewardRate` | Prevents truncation when streaming small reward amounts per second (e.g. 0.001 BTC over 7 days ≈ 0.16 sat/s without scaling) |
| `ACC_REWARD_PRECISION` | 1e36 | `rewardPerToken` | Handles the worst-case ratio of small-decimal rewards ÷ large-decimal total supply (e.g. 8-decimal WBTC rewards ÷ 18-decimal shares at high TVL) |

**Worst-case verification** (0.001 BTC over 7 days, $1B TVL, 18-decimal shares):
- `rewardRate` = `1e5 * 1e18 / 604800 ≈ 1.65e17` — no truncation
- `rewardPerToken` delta/s = `1.65e17 * 1e36 / (1e27 * 1e18) ≈ 1.65e8` — no truncation

### Deposit Flow

1. If `opts.claimRewards == true`: claim accrued rewards (calls `_updateRewards`, transfers reward tokens, emits `RewardsClaimed`)
2. Transfer USDC from user to Vault
3. Mint shares to user (triggers `_updateRewards` via ERC20 `_update` override)
4. Distribute USDC across active Providers:
   - If `opts.providerRatios` is provided: distribute by those ratios, then enforce `allocationMargin` (reverts if any provider drifts outside `[target - margin, target + margin]`)
   - If not provided: split by `targetAllocation` ratios (dust to last active provider)
5. Call `provider.deposit()` on each Provider
6. Emit ERC4626 `Deposit(caller, owner, assets, shares)`

### Withdrawal Flow

1. If `opts.claimRewards == true`: claim accrued rewards (calls `_updateRewards`, transfers reward tokens, emits `RewardsClaimed`)
2. Burn shares (triggers `_updateRewards` via ERC20 `_update` override)
3. Pull USDC from active Providers:
   - If `opts.providerRatios` is provided: pull by those ratios, then enforce `allocationMargin` (reverts if any provider drifts outside `[target - margin, target + margin]`)
   - If not provided: withdraw proportionally from all active Providers based on each provider's deposited amount (dust from last active provider)
4. Reverts if total pulled < requested amount (`InsufficientBalance`)
5. Transfer total withdrawn USDC to user
6. Emit ERC4626 `Withdraw(caller, receiver, owner, assets, shares)`

### Harvest Flow

The Vault's `harvest` function accepts a list of providers to harvest, a minimum swap rate for slippage protection, an approved swap router, and implementation-specific swap data. This allows harvesting a subset of providers (e.g. skip providers where accumulated yield doesn't justify the gas cost).

```solidity
function harvest(address[] calldata providers, uint256 minRate, address router, bytes calldata swapData) external;
```

Flow:

1. Validate caller has `HARVESTER_ROLE` or `DEFAULT_ADMIN_ROLE`, `minRate > 0`, and `router` is in the approved whitelist
2. For each provider in the list, call `provider.harvest(router)` — the Provider withdraws its yield (`totalAssets - totalDeposited`) from the lending protocol and transfers the underlying directly to the swap router (avoids an extra transfer through the Vault)
3. Vault calls `router.swap(...)` with the aggregated underlying yield — a **single DEX swap** to the reward token (e.g. USDC → WBTC) — batching into one swap gives better execution and lower gas vs per-provider swaps
4. Slippage check: `rewardOut >= totalYield * minRate / 1e18` (rate-based, not absolute minimum)
5. Vault takes protocol fee from the swapped reward tokens (capped at `MAX_PROTOCOL_FEE_BPS` = 20%)
6. Vault calls `_notifyReward(netRewards)` to update streaming state
7. Emit `Harvest(totalYield, totalRewardAmount, protocolFee, rewardDuration)`

### Rebalance Flow

Rebalancing is split into three functions: two independent primitives (`setRebalanceTargets` and `moveFunds`), plus a convenience wrapper (`rebalance`) that combines them.

#### `setRebalanceTargets(uint256[] calldata newRatios)`

Updates allocation targets without moving funds. New deposits and withdrawals will follow the new ratios immediately. Accepts shorter arrays — missing trailing entries are treated as 0.

1. Enforce cooldown: `block.timestamp >= lastRebalanceTimestamp + rebalanceCooldown` (skipped if cooldown is 0 or first call)
2. Validate new ratios: length <= providers, sum to `BPS_BASE`, no ratio exceeds `maxAllocationPerProvider`, inactive providers must have 0 allocation
3. Update `targetAllocation` storage for each provider
4. Update `lastRebalanceTimestamp`
5. Emit `TargetsUpdated(oldRatios, newRatios)`

This is the "soft steering" primitive. Use it when deposit/withdrawal flow is sufficient to converge allocation organically, or when you want to defer capital movement to a later time.

#### `moveFunds(AssetManagerMovement[] calldata movements)`

Executes a batch of fund movements between providers. Reverts if the aggregate effect does not reduce global drift from targets. No cooldown — can be called repeatedly after `setRebalanceTargets` to converge toward targets.

1. Validate each movement: `fromIndex != toIndex`, both are valid provider indices, `amount > 0`, `amount <= provider[fromIndex].totalDeposited()`, source is not exited, destination is active
2. Compute `totalDrift` before: `sum(|currentAlloc[i] - targetAlloc[i]|)` for all providers
3. Execute each movement: withdraw from `provider[fromIndex]`, deposit into `provider[toIndex]`
4. Emit `FundsMoved(fromIndex, toIndex, amount)` for each movement
5. Compute `totalDrift` after: same formula
6. Require: `totalDriftAfter < totalDriftBefore` (strict decrease)

**Drift invariant:** `totalDrift` is defined as the sum of absolute deviations between each provider's current allocation (in bps) and its target allocation. `moveFunds` requires this metric to strictly decrease. Note that individual providers _can_ temporarily overshoot their target (e.g. moving funds to a provider past its target is allowed if it reduces `totalDrift`).

#### `rebalance(uint256[] calldata newRatios)` (convenience)

Atomically sets new targets and moves all capital to match. Equivalent to `setRebalanceTargets(newRatios)` followed by the necessary fund movements to reach exact target allocation.

1. Call `setRebalanceTargets(newRatios)` (validates ratios, enforces cooldown, updates targets and timestamp)
2. Compute capital movements: current deposited amounts vs new target amounts (dust assigned to last active provider). All non-exited providers participate — paused providers can have funds withdrawn from them (their target is 0 after pause), but only active providers receive deposits.
3. Withdraw from over-allocated Providers
4. Deposit into under-allocated Providers
5. Verify conservation: total deposited after == total deposited before
6. Emit `Rebalanced(oldAllocations, newAllocations)`

---

## Allocation Margin (Custom Routing)

The Vault defines a configurable tolerance band (`allocationMargin`, in bps) within which allocations can deviate from targets. This enables routing single operations to a single Provider via custom `providerRatios`, saving gas by avoiding proportional splits.

```text
Target:  60% Aave / 40% Spark (±5% margin)
Bounds:  [55-65%] Aave / [35-45%] Spark

User deposits 100 USDC via depositWithOpts with providerRatios=[0, 10000]:
  If routing 100% to Spark keeps allocation within bounds → single Provider deposit (half gas)
  Otherwise → revert AllocationOutsideMargin
```

The margin check (`_checkAllocationDrift`) enforces the following rules on **all** providers after a custom-ratio operation:

1. **Within margin:** If a provider's post-operation drift is ≤ margin, it passes.
2. **Drift improvement:** If a provider is outside the margin band but its drift **strictly decreased** compared to before the operation, it passes. This allows corrective operations even when the vault is already imbalanced (e.g. after `setRebalanceTargets` without moving funds).
3. **Paused providers:** Must hold exactly 0 deposited capital (no margin tolerance). An operation that reduces a paused provider's balance is allowed, but one that leaves it unchanged or increases it reverts.
4. **Exited providers:** Skipped entirely (already drained).

When `allocationMargin = 0`, custom routing is allowed only if the resulting allocation exactly matches targets (zero drift) or strictly improves drift from the pre-operation state. Standard `deposit()`/`withdraw()` always use proportional routing and skip the margin check.

---

## Asset Manager Capabilities

The asset manager is a multisig. Expected cadence: rebalance ~monthly.

| Action | Allowed? |
|--------|----------|
| Change allocation targets (60/40 -> 80/20) | Yes (`setRebalanceTargets` — no fund movement) |
| Move funds between specific providers | Yes (`moveFunds` — must reduce global drift) |
| Change targets + move all capital atomically | Yes (`rebalance` — convenience wrapper) |
| Set a Provider to 0% allocation | Yes (Provider remains, can reactivate) |
| Set a Provider to 100% allocation | No (capped by `maxAllocationPerProvider`, e.g. 80%) |
| Add a new Provider | No (requires new Vault deployment) |
| Remove a Provider | No (requires new Vault deployment) |

---

## Fee Structure

```text
Harvest:
  Protocol fee: protocolFeeBps / 10000 of swapped reward tokens (taken before streaming)
  Capped at MAX_PROTOCOL_FEE_BPS (20%). Configurable by DEFAULT_ADMIN_ROLE.
  Fee sent to feeRecipient address (also configurable).
  Remainder: streamed to holders over rewardDuration

Withdrawal:
  No fee (streaming eliminates frontrunning incentive)
```

---

## Events

The Vault relies on standard ERC4626 `Deposit`/`Withdraw` events for deposit and withdrawal tracking.
Reward claims are covered by `RewardsClaimed` emitted from the `RewardStreaming` mixin's `_claimRewards`.
The Vault does **not** emit redundant wrappers around these — frontends should index the standard events
plus `RewardsClaimed` to reconstruct full user activity.

```solidity
// --- Inherited from ERC4626 ---
// event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);
// event Withdraw(address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares);

// --- From RewardStreaming mixin ---
// event RewardsClaimed(address indexed user, uint256 amount);
// event RewardNotified(uint256 amount, uint256 newRewardRate, uint256 periodFinish);

// --- Vault-specific ---
event Harvest(uint256 totalYield, uint256 rewardAmount, uint256 protocolFee, uint256 streamDuration);
event TargetsUpdated(uint256[] oldRatios, uint256[] newRatios);
event FundsMoved(uint256 indexed fromIndex, uint256 indexed toIndex, uint256 amount);
event Rebalanced(uint256[] oldAllocations, uint256[] newAllocations);
event ProtocolFeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);
event FeeRecipientUpdated(address indexed oldRecipient, address indexed newRecipient);
event GuardrailsUpdated(uint256 maxAllocationPerProvider, uint256 rebalanceCooldown);
event RouterApproved(address indexed router);
event RouterRevoked(address indexed router);
event AllocationMarginUpdated(uint256 newMarginBps);

// --- Emergency ---
event ProviderPaused(address indexed provider);
event ProviderUnpaused(address indexed provider);
event ProviderEmergencyExited(address indexed provider, uint256 amountRecovered);
```

---

## View Functions for UX

```solidity
// Trailing APY data
function rewardRate() external view returns (uint256);
function periodFinish() external view returns (uint256);
function rewardPerToken() external view returns (uint256);

// Reward and token info
function rewardToken() external view returns (address);
function earned(address user) external view returns (uint256);

// Provider queries
function getProviders() external view returns (address[] memory);
function providerStatus(address provider) external view returns (ProviderStatus);
// Per-provider data (totalAssets, totalDeposited, targetAllocation) available via
// direct IProvider calls and vault.targetAllocation(provider) — no aggregate view on-chain.

// Router info
function isApprovedRouter(address router) external view returns (bool);
function getApprovedRouters() external view returns (address[] memory);

// Governance
function governanceTimelock() external view returns (address);

// Allocation margin
function allocationMargin() external view returns (uint256);
```

---

## Emergency Management

Per-provider operational status allows governance to isolate compromised or suspect providers without affecting the rest of the Vault.

### Provider Status

Each provider has one of three states:

| Status | Deposits | Withdrawals | totalAssets | Rebalance | Reversible |
|--------|----------|-------------|-------------|-----------|------------|
| **Active** | Yes | Yes | Included | Yes | — |
| **Paused** | No | No | Included | No (but funds can be withdrawn from it during `rebalance`) | Yes (`unpauseProvider`) |
| **Exited** | No | No | Excluded | No | No (permanent) |

### `pauseProvider(address provider)` (DEFAULT_ADMIN_ROLE)

Transitions a provider from Active to Paused. The provider is excluded from deposit routing and withdrawal pulls, but is **still counted in `totalAssets()`** so the share price is not artificially affected. The paused provider's target allocation is transferred to the HodlProvider (set to 0) so that new deposits route cleanly to remaining active providers. Since the paused provider's target becomes 0, it naturally appears as over-allocated in drift computation — `moveFunds` can move funds away from it to reduce drift. The HodlProvider itself cannot be paused.

> **Note:** When custom `providerRatios` are used (via the `Options` struct), paused providers must have exactly 0 allocation — the margin tolerance does not apply to them.

### `unpauseProvider(address provider)` (DEFAULT_ADMIN_ROLE)

Transitions a provider from Paused back to Active. Only Paused providers can be unpaused — Exited providers are permanent. Note: the target allocation is NOT automatically restored from the HodlProvider; governance must call `setRebalanceTargets` to redistribute allocation after unpausing.

### `emergencyExitProvider(address provider)` (DEFAULT_ADMIN_ROLE)

Permanently exits a provider (Active or Paused → Exited):
1. Calls `withdrawAll()` on the provider
2. Deposits any recovered assets into the HodlProvider (last provider)
3. Transfers the exited provider's target allocation to the HodlProvider (allocation sum remains at BPS_BASE)
4. Marks provider as Exited — excluded from **all** vault operations including `totalAssets()`

The HodlProvider cannot be exited. Reverts if `withdrawAll()` fails — admin should `pauseProvider` first and retry once the underlying protocol recovers.

> **Operational requirement:** must be batched with `harvest(provider)` first in the same transaction to avoid yield-jump frontrunning. See [operations.md](./operations.md#emergencyexitprovider) for the recommended batch and rationale.

### Loss Socialization

**Decision: Pro-rata haircut.**

If a Provider is exploited and only partial funds are recovered, all users share the loss proportionally based on their share of total supply. The Vault's `totalAssets()` naturally decreases, share price drops, and all redemptions reflect the loss equally. No special accounting needed.

---

## Deployment Model

Each "product" is a fully independent deployment:

```text
Product 1: USDC -> WBTC
  Vault<WBTC>
  ├── AaveV3Provider
  ├── SparkProvider
  └── HodlProvider (always last — safety net)

Product 2: USDC -> ETH
  Vault<ETH>
  ├── AaveV3Provider
  ├── MorphoProvider
  └── HodlProvider (always last — safety net)

Product 3: USDC -> T-Bills Token
  Vault<TBILL>
  ├── SpecificProvider
  └── HodlProvider (always last — safety net)
```

Each vault has its own swap routing, slippage parameters, and harvester configuration. Complete risk isolation between products.
