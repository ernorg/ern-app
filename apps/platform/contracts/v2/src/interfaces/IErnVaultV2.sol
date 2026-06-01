// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC4626} from "@openzeppelin/contracts/interfaces/IERC4626.sol";

/// @title IErnVaultV2
/// @notice Interface for the Ern V2 Vault — a multi-provider yield aggregator with reward streaming.
/// @dev Extends IERC4626 for standard deposit/withdraw/redeem/mint, preview/max functions,
///      and standard ERC4626 Deposit/Withdraw events. ERC4626 accounting only
///      tracks the underlying asset side (`asset` / `totalAssets`). Yield is harvested into a separate
///      reward token and streamed via `claimRewards`, so that reward flow is outside ERC4626 share-price
///      accounting. This interface defines only the additional Ern-specific functions: Options struct for
///      opt-in reward claiming and provider ordering, streaming state, and admin operations.
///      NOTE: This ABI is subject to changes as the contract design evolves.
///
///      Architecture overview:
///        - The Vault accepts deposits of a single underlying asset (e.g. USDC).
///        - Deposits are distributed across immutable Providers (Aave, Spark, etc.).
///        - The Vault is the sole depositor in each Provider (enforced via `onlyVault`).
///        - Yield is periodically harvested from Providers, swapped to a reward token via a
///          configured swap router, and streamed to depositors over a configurable window
///          (eliminating frontrunning without lock periods).
///        - Shares are standard ERC20 — fully transferable. Reward accounting is updated
///          automatically on every transfer, mint, and burn.
///        - Vault is UUPS-upgradeable with upgrade authorization delegated to governance timelock.
///
///      Precision:
///        - `rewardRate` is stored scaled by REWARD_RATE_PRECISION (1e18) to avoid
///          truncation when streaming small reward amounts (e.g. WBTC with 8 decimals).
///        - `rewardPerToken` is stored scaled by ACC_REWARD_PRECISION (1e36) to handle
///          the full range of underlying decimals (6–18) without precision loss.
interface IErnVaultV2 is IERC4626 {
    // ========== STRUCTS ==========

    /// @notice Optional parameters for deposit/withdraw/redeem.
    ///         All fields default to zero-values (false / empty), so callers
    ///         only need to set what they care about.
    struct Options {
        bool claimRewards; // if true, claim pending streamed rewards atomically
        uint256[] providerRatios; // custom distribution ratios (must sum to BPS_BASE); empty = use targets
    }

    /// @notice Provider operational state
    /// @dev Active: normal operation, counted in totalAssets and all flows
    ///      Paused: skipped for deposits/withdrawals/rebalance, still counted in totalAssets (can be unpaused)
    ///      Exited: permanently disabled, skipped everywhere including totalAssets
    enum ProviderStatus {
        Active,
        Paused,
        Exited
    }

    /// @notice A single fund movement between two providers
    /// @param fromIndex Index of the source provider in the providers array
    /// @param toIndex Index of the destination provider in the providers array
    /// @param amount Amount of underlying to move
    struct AssetManagerMovement {
        uint256 fromIndex;
        uint256 toIndex;
        uint256 amount;
    }

    // ========== EVENTS ==========

    /// @notice Emitted when yield is harvested, swapped, and a new reward stream begins
    /// @param totalYield Total underlying yield harvested across providers
    /// @param rewardAmount Total reward tokens received from the swap
    /// @param protocolFee Protocol fee taken from reward tokens
    /// @param streamDuration Duration over which remaining rewards will be streamed
    event Harvest(uint256 totalYield, uint256 rewardAmount, uint256 protocolFee, uint256 streamDuration);

    /// @notice Emitted when target allocation ratios are updated (without moving funds)
    /// @param oldRatios Previous target ratios in basis points
    /// @param newRatios New target ratios in basis points
    event TargetsUpdated(uint256[] oldRatios, uint256[] newRatios);

    /// @notice Emitted when funds are moved between two specific providers
    /// @param fromIndex Index of the source provider in the providers array
    /// @param toIndex Index of the destination provider in the providers array
    /// @param amount Amount of underlying moved
    event FundsMoved(uint256 indexed fromIndex, uint256 indexed toIndex, uint256 amount);

    /// @notice Emitted when assets are rebalanced across providers to match target allocations
    /// @param oldAllocations Per-provider deposited amounts before rebalance
    /// @param newAllocations Per-provider deposited amounts after rebalance
    event Rebalanced(uint256[] oldAllocations, uint256[] newAllocations);

    /// @notice Emitted when the protocol fee is updated
    /// @param oldFeeBps Previous fee in basis points
    /// @param newFeeBps New fee in basis points
    event ProtocolFeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);

    /// @notice Emitted when the fee recipient is updated
    /// @param oldRecipient Previous fee recipient address
    /// @param newRecipient New fee recipient address
    event FeeRecipientUpdated(address indexed oldRecipient, address indexed newRecipient);

    /// @notice Emitted when asset manager guardrails are updated
    /// @param maxAllocationPerProvider Max allocation per provider in basis points (0 = disabled)
    /// @param rebalanceCooldown Min seconds between consecutive rebalances (0 = not yet set, >= 24h once configured)
    event GuardrailsUpdated(uint256 maxAllocationPerProvider, uint256 rebalanceCooldown);

    /// @notice Emitted when a swap router is approved
    /// @param router The approved router address
    event RouterApproved(address indexed router);

    /// @notice Emitted when a swap router is revoked
    /// @param router The revoked router address
    event RouterRevoked(address indexed router);

    /// @notice Emitted when a provider transitions from Active to Paused.
    ///         The provider is excluded from deposits/withdrawals/rebalance but still counted in totalAssets.
    /// @param provider The paused provider address
    event ProviderPaused(address indexed provider);

    /// @notice Emitted when a provider transitions from Paused back to Active.
    /// @param provider The unpaused provider address
    event ProviderUnpaused(address indexed provider);

    /// @notice Emitted when a provider is permanently exited (Active|Paused → Exited).
    ///         The provider is excluded from all vault operations including totalAssets.
    ///         Recovered assets are deposited into the HodlProvider.
    /// @param provider The exited provider address
    /// @param amountRecovered Amount of underlying tokens recovered and moved to HodlProvider
    event ProviderEmergencyExited(address indexed provider, uint256 amountRecovered);

    // ========== ERRORS ==========

    /// @notice Thrown when a zero amount is supplied where a positive value is required
    error ZeroAmount();
    /// @notice Thrown when an address parameter is the zero address
    error ZeroAddress();
    /// @notice Thrown when the caller's share balance is insufficient for the operation
    error InsufficientBalance();
    /// @notice Thrown when a provider address is not registered with the Vault
    error InvalidProvider();
    /// @notice Thrown when the protocol fee exceeds MAX_PROTOCOL_FEE_BPS (20%)
    error FeeTooHigh();
    /// @notice Thrown when reward duration is set to zero
    error InvalidRewardDuration();
    /// @notice Thrown when a provider appears more than once in an array (deployment or harvest)
    error DuplicateProvider();
    /// @notice Thrown when allocation ratios do not sum to BPS_BASE (10000)
    error InvalidAllocations();
    /// @notice Thrown when harvest is called by an address without HARVESTER_ROLE or DEFAULT_ADMIN_ROLE
    error NotHarvester();
    /// @notice Thrown when `minRate` is zero (slippage protection must always be set)
    error ZeroMinRate();
    /// @notice Thrown when the swap output during harvest is below the minimum implied by `minRate`
    error HarvestSlippage();
    /// @notice Thrown when rebalance is called but all providers are already at target allocation
    error NothingToRebalance();
    /// @notice Thrown when sum of totalDeposited across providers changes during rebalance (accounting invariant)
    error ConservationFailed();
    /// @notice Thrown when a proposed allocation ratio exceeds maxAllocationPerProvider
    error AllocationExceedsMax();
    /// @notice Thrown when rebalance is called before the cooldown period has elapsed
    error RebalanceCooldown();
    /// @notice Thrown when the cooldown is outside the allowed range [MIN_REBALANCE_COOLDOWN, MAX_REBALANCE_COOLDOWN]
    error InvalidCooldown();
    /// @notice Thrown when the router passed to harvest is not in the approved whitelist
    error RouterNotApproved();
    /// @notice Thrown when moveFunds does not reduce global drift from targets
    error DriftNotReduced();
    /// @notice Thrown when fromIndex equals toIndex in moveFunds
    error SameProvider();
    /// @notice Thrown when an index exceeds the provider array length
    error IndexOutOfBounds();
    /// @notice Thrown when a custom-ratio operation leaves any provider outside [target - margin, target + margin]
    error AllocationOutsideMargin(address provider);
    /// @notice Thrown when the allocation margin exceeds BPS_BASE
    error InvalidMargin();
    /// @notice Thrown when trying to pause a provider that is already paused or exited
    error ProviderAlreadyPaused();
    /// @notice Thrown when trying to unpause a provider that is not paused (or is exited)
    error ProviderNotPaused();
    /// @notice Thrown when trying to emergency exit an already-exited provider
    error ProviderAlreadyExited();
    /// @notice Thrown when trying to emergency exit the HodlProvider (last provider, cannot be exited)
    error CannotExitHodlProvider();
    /// @notice Thrown when asset and reward token are the same address
    error AssetEqualsRewardToken();
    /// @notice Thrown when trying to pause the HodlProvider (last provider, cannot be paused)
    error CannotPauseHodlProvider();
    /// @notice Thrown when shares are transferred to the vault itself (rewards would be stuck)
    error TransferToVault();
    /// @notice Thrown when an empty string is supplied where a non-empty value is required (e.g. name or symbol)
    error EmptyString();

    /// @notice Emitted when the allocation margin is updated
    event AllocationMarginUpdated(uint256 newMarginBps);

    // ========== CORE USER FUNCTIONS ==========

    /// @notice Deposit underlying assets into the Vault (shares go to msg.sender)
    /// @param assets Amount of underlying tokens to deposit
    /// @param opts Optional parameters (see Options struct)
    /// @return shares Amount of Vault shares minted
    function depositWithOpts(uint256 assets, Options calldata opts) external returns (uint256 shares);

    /// @notice Withdraw underlying assets from the Vault (burns msg.sender's shares)
    /// @param assets Amount of underlying tokens to withdraw
    /// @param opts Optional parameters (see Options struct)
    /// @return shares Amount of Vault shares burned
    function withdrawWithOpts(uint256 assets, Options calldata opts) external returns (uint256 shares);

    /// @notice Redeem Vault shares for underlying assets
    /// @param shares Amount of Vault shares to redeem
    /// @param opts Optional parameters (see Options struct)
    /// @return assets Amount of underlying tokens returned
    function redeemWithOpts(uint256 shares, Options calldata opts) external returns (uint256 assets);

    /// @notice Claim all pending streamed rewards for the caller
    /// @return rewards Amount of reward tokens claimed
    function claimRewards() external returns (uint256 rewards);

    // ========== VIEW FUNCTIONS ==========

    /// @notice The reward token distributed via streaming
    function rewardToken() external view returns (address);

    /// @notice Check whether a swap router is approved for use during harvest
    /// @param router The router address to check
    /// @return True if the router is approved
    function isApprovedRouter(address router) external view returns (bool);

    /// @notice Returns all currently approved swap router addresses
    /// @return Array of approved router addresses
    function getApprovedRouters() external view returns (address[] memory);

    /// @notice Governance timelock contract authorized to execute upgrades
    function governanceTimelock() external view returns (address);

    /// @notice Amount of streamed rewards currently claimable by a user
    /// @param user The user address
    /// @return rewards Claimable reward token amount
    function earned(address user) external view returns (uint256 rewards);

    /// @notice Returns the list of provider addresses (immutable after deployment)
    function getProviders() external view returns (address[] memory);

    /// @notice Accumulated reward per share (scaled by ACC_REWARD_PRECISION)
    function rewardPerToken() external view returns (uint256);

    // ========== ADMIN FUNCTIONS (AccessControl roles / timelock) ==========

    /// @notice Harvest yield from selected providers, swap to reward token via the specified
    ///         router, take protocol fee, and start/extend the reward stream.
    /// @param providers Providers to harvest in this call (must be known Vault providers)
    /// @param minRate Minimum acceptable swap rate (reward-token wei per underlying-token wei,
    ///               scaled by 1e18). The caller must account for price and decimal differences
    ///               off-chain. Reverts if `rewardOut < totalYield * minRate / 1e18`. Must be > 0.
    ///               Example — USDC (6 dec) → WBTC (8 dec) at $100k/BTC with 5% slippage:
    ///                 // Token units: 1 USDC buys 1 / 100_000 = 1e-5 WBTC
    ///                 // Wei units:   1e8 / (100_000 × 1e6) = 1e-3 WBTC-wei per USDC-wei
    ///                 scaledRate   = 1e8 * 1e18 / (100_000 * 1e6) = 1e15
    ///                 minRate      = scaledRate × 0.95 = 9.5e14
    /// @param router Approved swap router to use for this harvest (must be in the whitelist)
    /// @param swapData Implementation-specific swap parameters forwarded to the router
    function harvest(address[] calldata providers, uint256 minRate, address router, bytes calldata swapData) external;

    /// @notice Update the reward streaming duration. Takes effect on the next harvest only;
    ///         the current stream (if any) continues with its existing rate and periodFinish.
    /// @param newDuration New duration in seconds (must be > 0)
    function setRewardDuration(uint256 newDuration) external;

    /// @notice Update the protocol fee taken from harvested rewards
    /// @param newFeeBps New fee in basis points (must be <= 2000, i.e. 20%)
    function setProtocolFeeBps(uint16 newFeeBps) external;

    /// @notice Update the fee recipient address
    /// @param newRecipient New fee recipient (must not be zero address)
    function setFeeRecipient(address newRecipient) external;

    /// @notice Update target allocation ratios without moving any funds
    /// @dev New deposits and withdrawals will follow the new ratios immediately.
    ///      Enforces rebalanceCooldown and maxAllocationPerProvider. Updates lastRebalanceTimestamp.
    /// @param newRatios New allocation ratios in basis points (must sum to 10000, same length as providers)
    function setRebalanceTargets(uint256[] calldata newRatios) external;

    /// @notice Execute a batch of fund movements between providers. Reverts if global drift does not decrease.
    /// @dev No cooldown — can be called repeatedly after setRebalanceTargets to converge toward targets.
    ///      The drift invariant requires that the
    ///      sum of |actual_bps - target_bps| across all providers strictly decreases after all movements.
    /// @param movements Array of movements to execute (see AssetManagerMovement struct)
    function moveFunds(AssetManagerMovement[] calldata movements) external;

    /// @notice Atomically update target allocation ratios and rebalance assets across providers
    /// @dev Convenience wrapper: calls setRebalanceTargets then computes and executes the necessary
    ///      fund movements. Enforces cooldown.
    /// @param newRatios New allocation ratios in basis points (must sum to 10000, same length as providers)
    function rebalance(uint256[] calldata newRatios) external;

    /// @notice Update the maximum allocation per provider guardrail
    /// @dev Takes effect immediately. Set to 0 to disable.
    /// @param maxAlloc Max allocation per provider in basis points (0 = no cap, 10000 = 100% = effectively no cap)
    function setMaxAllocationPerProvider(uint16 maxAlloc) external;

    /// @notice Update the rebalance cooldown guardrail
    /// @dev Takes effect immediately. Must be >= MIN_REBALANCE_COOLDOWN (24 hours) and <= MAX_REBALANCE_COOLDOWN (30 days).
    ///      The cooldown defaults to 0 (disabled) at deployment; once set it cannot go below 24h.
    /// @param cooldown Seconds between consecutive rebalances (>= 24 hours and <= 30 days)
    function setRebalanceCooldown(uint256 cooldown) external;

    /// @notice Add a swap router to the approved whitelist (timelocked via GOVERNANCE_ROLE)
    /// @dev Requires GOVERNANCE_ROLE — must be executed through the governance timelock
    ///      (48h delay, same as upgrades). Only updates the whitelist mapping; ERC20
    ///      allowances are granted per-harvest (exact amount before swap, reset to zero after).
    /// @param router The router address to approve (must not be zero address)
    function approveRouter(address router) external;

    /// @notice Remove a swap router from the approved whitelist (instant, for emergency response)
    /// @dev Requires DEFAULT_ADMIN_ROLE — can be executed immediately without timelock delay,
    ///      allowing rapid response if a router is compromised. Only updates the whitelist
    ///      mapping. No standing ERC20 allowance exists to revoke — allowances are scoped
    ///      to individual harvest transactions.
    /// @param router The router address to revoke
    function revokeRouter(address router) external;

    /// @notice Set the allocation margin of error (bps). Enables custom-ratio routing via
    ///         Options.providerRatios when the resulting allocation stays within
    ///         [target - margin, target + margin] for all providers.
    /// @param marginBps Tolerance in basis points (e.g. 500 = 5%)
    function setAllocationMargin(uint16 marginBps) external;

    /// @notice Current allocation margin of error in basis points
    function allocationMargin() external view returns (uint16);

    // ========== EMERGENCY FUNCTIONS ==========

    /// @notice Pause a provider (Active → Paused).
    ///         A paused provider is excluded from deposit routing, withdrawal pulls, rebalance,
    ///         and drift computation, but is **still called by `totalAssets()`** so it continues
    ///         to contribute to the share price. This avoids an artificial share-price drop when
    ///         the underlying protocol is merely suspect but still responsive.
    ///         The paused provider's target allocation is transferred to the HodlProvider so that
    ///         new deposits route cleanly to remaining active providers.
    ///         Only Active providers can be paused — reverts with `ProviderAlreadyPaused` if the
    ///         provider is already Paused or Exited. The HodlProvider cannot be paused.
    /// @param provider The provider address to pause
    function pauseProvider(address provider) external;

    /// @notice Unpause a paused provider (Paused -> Active) and set new target allocations.
    ///         Requires new allocation ratios to prevent silent deposit misrouting after unpause.
    ///         Subject to rebalanceCooldown — reverts with `RebalanceCooldown` if a rebalance
    ///         occurred within the cooldown window.
    ///         Only Paused providers can be unpaused — reverts with `ProviderNotPaused` if the
    ///         provider is Active or Exited. Exited providers are permanent and cannot be restored.
    /// @param provider The provider address to unpause
    /// @param newRatios New target allocation ratios in BPS (must sum to BPS_BASE)
    function unpauseProvider(address provider, uint256[] calldata newRatios) external;

    /// @notice Emergency exit a provider (Active|Paused → Exited).
    ///         Calls `withdrawAll()` on the provider, deposits any recovered assets into the
    ///         HodlProvider (last provider), and transfers the exited provider's target allocation
    ///         to HodlProvider so ratios still sum to BPS_BASE.
    ///         The provider is permanently marked as Exited: it is excluded from **all** vault
    ///         operations including `totalAssets()`, so it can no longer brick the vault even if
    ///         the underlying protocol becomes unresponsive after exit.
    ///         Reverts if `withdrawAll()` fails — admin should `pauseProvider` first and retry
    ///         once the protocol recovers.
    ///         Reverts with `ProviderAlreadyExited` if the provider is already Exited.
    ///         Reverts with `CannotExitHodlProvider` for the HodlProvider (last provider).
    /// @dev Must be batched atomically after `harvest(provider)`.
    /// @param provider The provider address to emergency exit
    function emergencyExitProvider(address provider) external;

    /// @notice Returns the current operational status of a provider.
    /// @param provider The provider address to check
    /// @return The provider's ProviderStatus: Active (normal), Paused (temporarily frozen),
    ///         or Exited (permanently disabled)
    function providerStatus(address provider) external view returns (ProviderStatus);
}
