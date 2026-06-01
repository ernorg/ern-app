// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

/// @title IRewardsController
/// @notice Minimal interface for Aave V3 RewardsController
interface IRewardsController {
    /// @notice Claims all accrued rewards for the caller across the given assets.
    /// @param assets Array of aToken/debt-token addresses to claim rewards for
    /// @param to     Recipient of the claimed reward tokens
    /// @return rewardsList   Addresses of each reward token claimed
    /// @return claimedAmounts Amounts claimed for each reward token
    function claimAllRewards(address[] calldata assets, address to)
        external
        returns (address[] memory rewardsList, uint256[] memory claimedAmounts);
}
