// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {MockERC20} from "../mocks/MockERC20.sol";
import {MockRewardStreaming} from "../mocks/MockRewardStreaming.sol";

/// @title HalmosRewardStreaming
/// @notice Symbolic verification of Synthetix-style reward streaming math.
/// @dev Proves key safety properties of the reward distribution mechanism:
///      - Rewards are distributed proportionally to share holdings
///      - rewardPerToken is monotonically non-decreasing
///      - Claimed rewards never exceed notified rewards (conservation)
contract HalmosRewardStreaming is Test {
    MockRewardStreaming public streaming;
    MockERC20 public rewardToken;

    uint256 constant REWARD_DURATION = 7 days;
    uint256 constant REWARD_RATE_PRECISION = 1e18;
    uint256 constant ACC_REWARD_PRECISION = 1e36;

    function setUp() public {
        vm.warp(1_700_000_000);
        rewardToken = new MockERC20("Reward", "RWD", 8);
        streaming = new MockRewardStreaming(address(rewardToken), REWARD_DURATION);
    }

    /// @notice rewardPerToken never decreases as time advances.
    ///         This ensures users can never lose already-earned rewards.
    function check_rewardPerTokenNonDecreasing(uint256 supply, uint256 rewardAmount, uint256 timeDelta) public {
        vm.assume(supply > 0 && supply <= type(uint96).max);
        vm.assume(rewardAmount > 0 && rewardAmount <= type(uint96).max);
        vm.assume(timeDelta > 0 && timeDelta <= 30 days);

        // Setup: mint shares and start reward stream
        address user = address(0xA11CE);
        streaming.mintShares(user, supply);
        rewardToken.mint(address(streaming), rewardAmount);
        streaming.notifyReward(rewardAmount);

        uint256 rpt1 = streaming.currentRewardPerToken();

        vm.warp(block.timestamp + timeDelta);

        uint256 rpt2 = streaming.currentRewardPerToken();

        assert(rpt2 >= rpt1);
    }

    /// @notice earned(user) never decreases as time advances (with no share changes).
    ///         Users' pending rewards only grow while they hold shares.
    function check_earnedNonDecreasing(uint256 supply, uint256 rewardAmount, uint256 timeDelta) public {
        vm.assume(supply > 0 && supply <= type(uint96).max);
        vm.assume(rewardAmount > 0 && rewardAmount <= type(uint96).max);
        vm.assume(timeDelta > 0 && timeDelta <= 30 days);

        address user = address(0xA11CE);
        streaming.mintShares(user, supply);
        rewardToken.mint(address(streaming), rewardAmount);
        streaming.notifyReward(rewardAmount);

        uint256 earned1 = streaming.earned(user);

        vm.warp(block.timestamp + timeDelta);

        uint256 earned2 = streaming.earned(user);

        assert(earned2 >= earned1);
    }

    /// @notice After full reward period elapses, total earned across all users does not
    ///         exceed the notified reward amount. Prevents reward inflation.
    function check_totalEarnedDoesNotExceedNotified(uint256 shares1, uint256 shares2, uint256 rewardAmount) public {
        vm.assume(shares1 > 0 && shares1 <= type(uint96).max);
        vm.assume(shares2 > 0 && shares2 <= type(uint96).max);
        vm.assume(rewardAmount > 0 && rewardAmount <= type(uint96).max);

        address user1 = address(0xA11CE);
        address user2 = address(0xB0B);

        streaming.mintShares(user1, shares1);
        streaming.mintShares(user2, shares2);
        rewardToken.mint(address(streaming), rewardAmount);
        streaming.notifyReward(rewardAmount);

        // Wait for full period to complete
        vm.warp(block.timestamp + REWARD_DURATION + 1);

        uint256 earned1 = streaming.earned(user1);
        uint256 earned2 = streaming.earned(user2);

        assert(earned1 + earned2 <= rewardAmount);
    }

    /// @notice Proportional distribution: user with X% of shares earns ~X% of rewards.
    ///         Uses a concrete 50/50 split to verify exact proportionality.
    function check_equalSharesEqualRewards(uint256 rewardAmount) public {
        vm.assume(rewardAmount > 1e4 && rewardAmount <= type(uint96).max);

        address user1 = address(0xA11CE);
        address user2 = address(0xB0B);
        uint256 shares = 1_000e18;

        streaming.mintShares(user1, shares);
        streaming.mintShares(user2, shares);
        rewardToken.mint(address(streaming), rewardAmount);
        streaming.notifyReward(rewardAmount);

        vm.warp(block.timestamp + REWARD_DURATION + 1);

        uint256 earned1 = streaming.earned(user1);
        uint256 earned2 = streaming.earned(user2);

        // Equal shares should earn equal rewards (exact equality due to symmetric setup)
        assert(earned1 == earned2);
    }

    /// @notice _notifyReward correctly extends an active stream by adding leftover + new amount.
    ///         The new rate * duration should account for all remaining + new rewards.
    function check_notifyRewardExtension(uint256 amount1, uint256 amount2, uint256 elapsed) public {
        vm.assume(amount1 > 0 && amount1 <= type(uint96).max);
        vm.assume(amount2 > 0 && amount2 <= type(uint96).max);
        vm.assume(elapsed > 0 && elapsed < REWARD_DURATION);

        address user = address(0xA11CE);
        streaming.mintShares(user, 1_000e18);

        // First notification
        rewardToken.mint(address(streaming), amount1);
        streaming.notifyReward(amount1);

        uint256 rate1 = streaming.rewardRate();

        // Advance partially through the period
        vm.warp(block.timestamp + elapsed);

        // Second notification
        rewardToken.mint(address(streaming), amount2);
        streaming.notifyReward(amount2);

        uint256 rate2 = streaming.rewardRate();
        uint256 remaining1 = rate1 * (REWARD_DURATION - elapsed) / REWARD_RATE_PRECISION;

        // New rate should distribute (leftover + amount2) over rewardDuration
        uint256 expectedRate = (remaining1 + amount2) * REWARD_RATE_PRECISION / REWARD_DURATION;

        assert(rate2 == expectedRate);
    }
}
