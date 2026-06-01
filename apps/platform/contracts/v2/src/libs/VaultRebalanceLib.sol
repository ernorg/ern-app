// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

import {IErnVaultV2} from "../interfaces/IErnVaultV2.sol";
import {IProvider} from "../interfaces/IProvider.sol";

/// @title VaultRebalanceLib
/// @notice External library for ErnVaultV2 rebalance-related logic.
/// @dev Linked at deploy time and invoked via DELEGATECALL (standard Solidity library semantics).
///      Executes in the vault's context, so provider onlyVault modifiers see msg.sender as the vault.
///      The vault reads minimal state, passes it to the library, and writes results back.
///      Events are emitted from the vault (not the library) for correct address semantics.
library VaultRebalanceLib {
    uint256 internal constant BPS_BASE = 10_000;

    /// @notice Validate movements and compute drift before execution.
    /// @dev The vault calls this, then executes movements itself (to emit events from vault address),
    ///      then calls verifyDriftDecreased to verify drift decreased.
    /// @param movements Array of movements to validate
    /// @param providers Provider addresses (reads totalDeposited and totalAssets to cap at withdrawable balance)
    /// @param targets Per-provider target allocations in BPS
    /// @return driftBefore Total drift before movements
    function validateAndComputeDriftBefore(
        IErnVaultV2.AssetManagerMovement[] calldata movements,
        address[] memory providers,
        uint256[] memory targets
    ) external view returns (uint256 driftBefore) {
        uint256 movLen = movements.length;
        if (movLen == 0) revert IErnVaultV2.ZeroAmount();

        uint256 len = providers.length;

        // Use min(totalDeposited, totalAssets) so the validation and drift scoring
        // match the actual withdrawable amounts used by executeRebalance.
        uint256[] memory deposited = new uint256[](len);
        for (uint256 i; i < len;) {
            IProvider provider = IProvider(providers[i]);
            deposited[i] = Math.min(provider.totalDeposited(), provider.totalAssets());
            unchecked {
                ++i;
            }
        }

        // Compute drift before any mutations
        driftBefore = _computeTotalDrift(deposited, targets);

        // Validate each movement (track cumulative withdrawals per provider)
        for (uint256 i; i < movLen;) {
            uint256 fromIndex = movements[i].fromIndex;
            uint256 toIndex = movements[i].toIndex;
            uint256 amount = movements[i].amount;

            if (fromIndex >= len || toIndex >= len) revert IErnVaultV2.IndexOutOfBounds();
            if (fromIndex == toIndex) revert IErnVaultV2.SameProvider();
            if (amount == 0) revert IErnVaultV2.ZeroAmount();
            if (amount > deposited[fromIndex]) revert IErnVaultV2.InsufficientBalance();

            // Track cumulative effect so subsequent movements see updated balances
            deposited[fromIndex] -= amount;
            deposited[toIndex] += amount;
            unchecked {
                ++i;
            }
        }
    }

    /// @notice Compute drift after movements by reading current provider state.
    /// @dev Called after the vault has executed movements. Uses min(totalDeposited, totalAssets)
    ///      to match the balance basis used by validateAndComputeDriftBefore and executeRebalance.
    /// @param providers Provider addresses
    /// @param targets Per-provider target allocations in BPS
    /// @param driftBefore Drift before movements (must strictly decrease)
    function verifyDriftDecreased(address[] memory providers, uint256[] memory targets, uint256 driftBefore)
        external
        view
    {
        uint256 len = providers.length;
        uint256[] memory deposited = new uint256[](len);
        for (uint256 i; i < len;) {
            IProvider provider = IProvider(providers[i]);
            deposited[i] = Math.min(provider.totalDeposited(), provider.totalAssets());
            unchecked {
                ++i;
            }
        }
        uint256 driftAfter = _computeTotalDrift(deposited, targets);
        if (driftAfter >= driftBefore) revert IErnVaultV2.DriftNotReduced();
    }

    /// @notice Validate ratios, build old/new arrays, enforce cooldown — all in one call.
    /// @param newRatios New allocation ratios (may be shorter than providers; missing = 0)
    /// @param numProviders Number of providers in the vault
    /// @param currentTargets Current per-provider target allocations
    /// @param maxAllocationPerProvider Max per-provider allocation in BPS (0 = disabled)
    /// @param rebalanceCooldown_ Cooldown period in seconds (0 = disabled)
    /// @param lastRebalanceTimestamp_ Timestamp of last rebalance (0 = never)
    /// @return oldRatios Full-length array of previous ratios
    /// @return fullNewRatios Full-length array of new ratios
    function validateAndBuildTargets(
        uint256[] calldata newRatios,
        uint256 numProviders,
        uint256[] memory currentTargets,
        uint256 maxAllocationPerProvider,
        uint256 rebalanceCooldown_,
        uint256 lastRebalanceTimestamp_
    ) external view returns (uint256[] memory oldRatios, uint256[] memory fullNewRatios) {
        // Enforce cooldown
        if (
            rebalanceCooldown_ != 0 && lastRebalanceTimestamp_ != 0
                && block.timestamp - lastRebalanceTimestamp_ < rebalanceCooldown_
        ) {
            revert IErnVaultV2.RebalanceCooldown();
        }

        // Validate ratios
        if (newRatios.length > numProviders) revert IErnVaultV2.InvalidAllocations();
        uint256 maxAlloc = maxAllocationPerProvider;
        uint256 totalAlloc;
        for (uint256 i; i < numProviders;) {
            uint256 ratio = i < newRatios.length ? newRatios[i] : 0;
            if (maxAlloc > 0 && maxAlloc < BPS_BASE) {
                if (ratio > maxAlloc) revert IErnVaultV2.AllocationExceedsMax();
            }
            totalAlloc += ratio;
            unchecked {
                ++i;
            }
        }
        if (totalAlloc != BPS_BASE) revert IErnVaultV2.InvalidAllocations();

        // Build ratio arrays
        oldRatios = new uint256[](numProviders);
        fullNewRatios = new uint256[](numProviders);
        for (uint256 i; i < numProviders;) {
            oldRatios[i] = currentTargets[i];
            fullNewRatios[i] = i < newRatios.length ? newRatios[i] : 0;
            unchecked {
                ++i;
            }
        }
    }

    /// @notice Compute rebalance movements, execute them on providers, and verify conservation.
    /// @dev Single call that handles the full rebalance execution after targets have been set.
    ///      Events (Rebalanced) are emitted by the vault after this call returns.
    /// @param newRatios Target ratios
    /// @param providers Provider addresses
    /// @param isActive Participation flags (non-exited providers, including paused ones whose funds can be withdrawn)
    /// @return currentAmounts Pre-rebalance totalDeposited() values (for event)
    /// @return newAllocations Post-rebalance totalDeposited() values (for event)
    function executeRebalance(uint256[] calldata newRatios, address[] memory providers, bool[] memory isActive)
        external
        returns (uint256[] memory currentAmounts, uint256[] memory newAllocations)
    {
        uint256 len = providers.length;

        // Movement calculations use min(totalDeposited, totalAssets) to handle provider
        // losses: if the underlying protocol suffered a loss, totalDeposited may exceed
        // the actual recoverable amount, causing withdrawals to revert. Capping at
        // totalAssets ensures we never attempt to withdraw more than what is available.
        // The event records the true totalDeposited() values for off-chain consumers.
        // Conservation is verified via totalDeposited sums (exact accounting), not
        // totalAssets, to avoid false ConservationFailed reverts from protocol rounding.
        uint256 totalRebalanceable; // sum of min(totalDeposited, totalAssets) — for movements
        uint256 totalDepositedBefore; // sum of totalDeposited() — for conservation check
        uint256[] memory rebalanceable = new uint256[](len); // capped amounts for movements
        currentAmounts = new uint256[](len);
        for (uint256 i; i < len;) {
            if (isActive[i]) {
                uint256 deposited = IProvider(providers[i]).totalDeposited();
                uint256 available = IProvider(providers[i]).totalAssets();
                currentAmounts[i] = deposited;
                rebalanceable[i] = Math.min(deposited, available);
                totalRebalanceable += rebalanceable[i];
                totalDepositedBefore += deposited;
            }
            unchecked {
                ++i;
            }
        }
        if (totalRebalanceable == 0) revert IErnVaultV2.NothingToRebalance();

        // Compute movements using capped rebalanceable amounts (participating providers only)
        int256[] memory movements = _computeMovements(newRatios, rebalanceable, isActive, totalRebalanceable);

        // Withdraw from over-allocated providers first
        for (uint256 i; i < len;) {
            if (isActive[i] && movements[i] < 0) {
                IProvider(providers[i]).withdraw(uint256(-movements[i]));
            }
            unchecked {
                ++i;
            }
        }

        // Deposit into under-allocated providers
        for (uint256 i; i < len;) {
            if (isActive[i] && movements[i] > 0) {
                IProvider(providers[i]).deposit(uint256(movements[i]));
            }
            unchecked {
                ++i;
            }
        }

        // Verify conservation via totalDeposited sums. Since withdraw() decrements and
        // deposit() increments _totalDeposited by exact amounts, this check verifies no
        // accounting drift occurred in the vault's internal bookkeeping. Using totalDeposited
        // (not provider totalAssets) avoids false ConservationFailed reverts from protocol-level
        // rounding (e.g. Aave liquidityIndex).
        newAllocations = new uint256[](len);
        uint256 totalDepositedAfter;
        for (uint256 i; i < len;) {
            if (isActive[i]) {
                newAllocations[i] = IProvider(providers[i]).totalDeposited();
                totalDepositedAfter += newAllocations[i];
            }
            unchecked {
                ++i;
            }
        }
        if (totalDepositedAfter != totalDepositedBefore) revert IErnVaultV2.ConservationFailed();
    }

    /// @dev Compute signed movements for each provider.
    function _computeMovements(
        uint256[] calldata newRatios,
        uint256[] memory deposited,
        bool[] memory isActive,
        uint256 total
    ) internal pure returns (int256[] memory movements) {
        uint256 len = deposited.length;
        movements = new int256[](len);

        // Find last active provider with non-zero ratio for dust routing
        uint256 lastActive = len;
        for (uint256 i = len; i > 0;) {
            unchecked {
                --i;
            }
            uint256 r = i < newRatios.length ? newRatios[i] : 0;
            if (r > 0 && isActive[i]) {
                lastActive = i;
                break;
            }
        }

        uint256 allocated;
        for (uint256 i; i < len;) {
            if (isActive[i]) {
                uint256 ratio = i < newRatios.length ? newRatios[i] : 0;
                uint256 target;
                if (i == lastActive) {
                    target = total - allocated;
                } else {
                    target = Math.mulDiv(total, ratio, BPS_BASE);
                    allocated += target;
                }
                movements[i] = int256(target) - int256(deposited[i]);
            }
            unchecked {
                ++i;
            }
        }
    }

    /// @dev Compute total drift: sum of |actual_bps - target_bps| across all providers.
    function _computeTotalDrift(uint256[] memory deposited, uint256[] memory targets)
        internal
        pure
        returns (uint256 drift)
    {
        uint256 len = deposited.length;
        uint256 totalDeposited;

        for (uint256 i; i < len;) {
            totalDeposited += deposited[i];
            unchecked {
                ++i;
            }
        }

        if (totalDeposited == 0) return 0;

        for (uint256 i; i < len;) {
            uint256 actualBps = Math.mulDiv(deposited[i], BPS_BASE, totalDeposited);
            uint256 targetBps = targets[i];
            unchecked {
                drift += actualBps > targetBps ? actualBps - targetBps : targetBps - actualBps;
            }
            unchecked {
                ++i;
            }
        }
    }
}
