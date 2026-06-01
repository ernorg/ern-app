// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {RewardStreaming} from "src/RewardStreaming.sol";

/// @notice Test harness: ERC20 share token + RewardStreaming mixin.
///         Allows minting/burning shares to simulate Vault operations.
contract MockRewardStreaming is ERC20, RewardStreaming {
    constructor(address rewardToken_, uint256 rewardDuration_) ERC20("Mock Vault Shares", "mVS") {
        initialize(rewardToken_, rewardDuration_);
    }

    function initialize(address rewardToken_, uint256 rewardDuration_) public initializer {
        _initRewardStreaming(rewardToken_, rewardDuration_);
    }

    // ========== PUBLIC GETTERS ==========

    function rewardToken() public view returns (IERC20) {
        return _rewardToken;
    }

    // ========== ABSTRACT HOOK IMPLEMENTATIONS ==========

    function _streamingTotalSupply() internal view override returns (uint256) {
        return totalSupply();
    }

    function _streamingBalanceOf(address user) internal view override returns (uint256) {
        return balanceOf(user);
    }

    // ========== TEST HELPERS ==========

    /// @notice Mint shares to a user (simulates a deposit)
    function mintShares(address to, uint256 amount) external {
        _updateRewards(to);
        _mint(to, amount);
    }

    /// @notice Burn shares from a user (simulates a withdrawal)
    function burnShares(address from, uint256 amount) external {
        _updateRewards(from);
        _burn(from, amount);
    }

    /// @notice Notify new rewards (wrapper for _notifyReward)
    function notifyReward(uint256 amount) external {
        _notifyReward(amount);
    }

    /// @notice Claim rewards for a user (wrapper for _claimRewards)
    function claimRewards(address user) external returns (uint256) {
        return _claimRewards(user);
    }

    /// @notice View earned rewards for a user (wrapper for _earned)
    function earned(address user) external view returns (uint256) {
        return _earned(user);
    }

    /// @notice View current rewardPerToken (wrapper for _rewardPerToken)
    function currentRewardPerToken() external view returns (uint256) {
        return _rewardPerToken();
    }

    /// @notice Update rewards for a user (wrapper for _updateRewards)
    function updateRewards(address user) external {
        _updateRewards(user);
    }
}
