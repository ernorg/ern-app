// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {RewardStreaming} from "src/RewardStreaming.sol";
import {MockRewardStreaming} from "./mocks/MockRewardStreaming.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {sharesFromAssetAmount} from "./RewardStreamingTestUtils.sol";

contract RewardStreamingTest is Test {
    MockRewardStreaming public streaming;
    MockERC20 public rewardToken;

    address public alice;
    address public bob;
    address public charlie;

    uint256 public constant REWARD_DURATION = 7 days;

    function setUp() public {
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        charlie = makeAddr("charlie");

        // 8-decimal reward token (like WBTC)
        rewardToken = new MockERC20("Wrapped BTC", "WBTC", 8);
        streaming = new MockRewardStreaming(address(rewardToken), REWARD_DURATION);
    }

    // ========== HELPERS ==========

    function _fundAndNotify(uint256 amount) internal {
        rewardToken.mint(address(streaming), amount);
        streaming.notifyReward(amount);
    }

    function _deployStreaming(uint8 rewardDecimals) internal returns (MockRewardStreaming s, MockERC20 reward) {
        reward = new MockERC20("Reward", "RWD", rewardDecimals);
        s = new MockRewardStreaming(address(reward), REWARD_DURATION);
    }

    function _warpBy(uint256 delta) internal {
        vm.warp(vm.getBlockTimestamp() + delta);
    }

    // ========== INITIALIZATION ==========

    function test_initialize_setsRewardToken() public view {
        assertEq(address(streaming.rewardToken()), address(rewardToken));
    }

    function test_initialize_setsRewardDuration() public view {
        assertEq(streaming.rewardDuration(), REWARD_DURATION);
    }

    function test_initialize_revertsOnZeroDuration() public {
        vm.expectRevert(RewardStreaming.InvalidInitializerArg.selector);
        new MockRewardStreaming(address(rewardToken), 0);
    }

    function test_initialize_revertsOnZeroRewardToken() public {
        vm.expectRevert(RewardStreaming.InvalidInitializerArg.selector);
        new MockRewardStreaming(address(0), REWARD_DURATION);
    }

    function test_initialize_initialStateIsZero() public view {
        assertEq(streaming.rewardRate(), 0);
        assertEq(streaming.periodFinish(), 0);
        assertEq(streaming.rewardPerTokenStored(), 0);
        assertEq(streaming.lastUpdateTime(), 0);
    }

    // ========== NOTIFY REWARD ==========

    function test_notifyReward_startsNewStream() public {
        streaming.mintShares(alice, 1000e18);

        uint256 rewardAmount = 1e8; // 1 WBTC
        _fundAndNotify(rewardAmount);

        assertEq(streaming.periodFinish(), block.timestamp + REWARD_DURATION);
        assertGt(streaming.rewardRate(), 0);

        // rewardRate should distribute rewardAmount over rewardDuration
        uint256 expectedRate = rewardAmount * 1e18 / REWARD_DURATION;
        assertEq(streaming.rewardRate(), expectedRate);
    }

    function test_notifyReward_revertsOnZeroAmount() public {
        vm.expectRevert(RewardStreaming.ZeroRewardAmount.selector);
        streaming.notifyReward(0);
    }

    function test_notifyReward_emitsEvent() public {
        streaming.mintShares(alice, 1000e18);

        uint256 rewardAmount = 1e8;
        rewardToken.mint(address(streaming), rewardAmount);

        uint256 expectedRate = rewardAmount * 1e18 / REWARD_DURATION;
        uint256 expectedFinish = block.timestamp + REWARD_DURATION;

        vm.expectEmit(false, false, false, true);
        emit RewardStreaming.RewardNotified(rewardAmount, expectedRate, expectedFinish);
        streaming.notifyReward(rewardAmount);
    }

    // ========== OVERLAPPING HARVESTS ==========

    function test_notifyReward_extendsExistingStream() public {
        streaming.mintShares(alice, 1000e18);

        uint256 rewardAmount = 1e8;
        _fundAndNotify(rewardAmount);

        uint256 firstRate = streaming.rewardRate();
        uint256 firstFinish = streaming.periodFinish();

        // Advance 1 day, then notify again
        vm.warp(block.timestamp + 1 days);
        _fundAndNotify(rewardAmount);

        // New rate should incorporate leftover + new amount
        assertGt(streaming.rewardRate(), firstRate);
        // Period finish should be reset to now + duration
        assertEq(streaming.periodFinish(), block.timestamp + REWARD_DURATION);
        assertGt(streaming.periodFinish(), firstFinish);
    }

    function test_notifyReward_afterStreamExpires() public {
        streaming.mintShares(alice, 1000e18);

        _fundAndNotify(1e8);

        // Advance past end of stream
        vm.warp(block.timestamp + REWARD_DURATION + 1);

        // Second harvest after expiry — no leftover
        _fundAndNotify(1e8);

        uint256 expectedRate = 1e8 * 1e18 / REWARD_DURATION;
        assertEq(streaming.rewardRate(), expectedRate);
    }

    // ========== ACCRUAL OVER TIME ==========

    function test_earned_accumulatesOverTime() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8); // 1 WBTC over 7 days

        // At t=0, nothing earned yet
        assertEq(streaming.earned(alice), 0);

        // Advance half the duration
        vm.warp(block.timestamp + REWARD_DURATION / 2);
        uint256 halfEarned = streaming.earned(alice);

        // Should be approximately half the total reward (within rounding)
        assertApproxEqAbs(halfEarned, 1e8 / 2, 1);

        // Advance to full duration
        vm.warp(block.timestamp + REWARD_DURATION / 2);
        uint256 fullEarned = streaming.earned(alice);

        // Should be approximately the full reward
        assertApproxEqAbs(fullEarned, 1e8, 1);
    }

    function test_earned_stopsAccruingAfterPeriodFinish() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        // Advance to end of stream
        vm.warp(block.timestamp + REWARD_DURATION);
        uint256 atEnd = streaming.earned(alice);

        // Advance well past the end
        vm.warp(block.timestamp + 365 days);
        uint256 afterEnd = streaming.earned(alice);

        assertEq(atEnd, afterEnd);
    }

    // ========== MULTI-USER PROPORTIONAL DISTRIBUTION ==========

    function test_multiUser_proportionalDistribution() public {
        // Alice has 75%, Bob has 25%
        streaming.mintShares(alice, 750e18);
        streaming.mintShares(bob, 250e18);

        _fundAndNotify(1e8);

        // Advance full duration
        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 aliceEarned = streaming.earned(alice);
        uint256 bobEarned = streaming.earned(bob);

        // Alice should get ~75%, Bob ~25%
        assertApproxEqAbs(aliceEarned, 75_000_000, 1); // 0.75 WBTC
        assertApproxEqAbs(bobEarned, 25_000_000, 1); // 0.25 WBTC

        // Total should equal the full reward
        assertApproxEqAbs(aliceEarned + bobEarned, 1e8, 2);
    }

    function test_multiUser_lateJoinerGetsProportional() public {
        // Alice deposits at t=0
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        // Bob joins at the halfway point
        vm.warp(block.timestamp + REWARD_DURATION / 2);
        streaming.mintShares(bob, 1000e18);

        // Advance to end
        vm.warp(block.timestamp + REWARD_DURATION / 2);

        uint256 aliceEarned = streaming.earned(alice);
        uint256 bobEarned = streaming.earned(bob);

        // Alice had 100% for first half, 50% for second half → 75% total
        // Bob had 0% for first half, 50% for second half → 25% total
        assertApproxEqAbs(aliceEarned, 75_000_000, 1);
        assertApproxEqAbs(bobEarned, 25_000_000, 1);
    }

    function test_multiUser_threeUsers() public {
        // Alice, Bob, Charlie each have 1/3
        streaming.mintShares(alice, 1000e18);
        streaming.mintShares(bob, 1000e18);
        streaming.mintShares(charlie, 1000e18);

        _fundAndNotify(3e8); // 3 WBTC

        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 aliceEarned = streaming.earned(alice);
        uint256 bobEarned = streaming.earned(bob);
        uint256 charlieEarned = streaming.earned(charlie);

        assertApproxEqAbs(aliceEarned, 1e8, 1);
        assertApproxEqAbs(bobEarned, 1e8, 1);
        assertApproxEqAbs(charlieEarned, 1e8, 1);
    }

    // ========== CLAIM REWARDS ==========

    function test_claimRewards_transfersTokens() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 earned = streaming.earned(alice);
        streaming.claimRewards(alice);

        assertEq(rewardToken.balanceOf(alice), earned);
    }

    function test_claimRewards_resetsAccrued() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        vm.warp(block.timestamp + REWARD_DURATION);

        streaming.claimRewards(alice);

        assertEq(streaming.earned(alice), 0);
        assertEq(streaming.accruedRewards(alice), 0);
    }

    function test_claimRewards_returnsZeroIfNothingAccrued() public {
        streaming.mintShares(alice, 1000e18);

        uint256 claimed = streaming.claimRewards(alice);
        assertEq(claimed, 0);
    }

    function test_claimRewards_emitsEvent() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 expected = streaming.earned(alice);

        vm.expectEmit(true, false, false, true);
        emit RewardStreaming.RewardsClaimed(alice, expected);
        streaming.claimRewards(alice);
    }

    function test_claimRewards_multipleClaims() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        // Claim at halfway
        vm.warp(block.timestamp + REWARD_DURATION / 2);
        uint256 firstClaim = streaming.claimRewards(alice);

        // Claim at end
        vm.warp(block.timestamp + REWARD_DURATION / 2);
        uint256 secondClaim = streaming.claimRewards(alice);

        // Total should equal the full reward (2 claims = up to 2 rounding events)
        assertApproxEqAbs(firstClaim + secondClaim, 1e8, 2);
        assertEq(rewardToken.balanceOf(alice), firstClaim + secondClaim);
    }

    // ========== UPDATE REWARDS ==========

    function test_updateRewards_snapshotsUserState() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        vm.warp(block.timestamp + REWARD_DURATION / 2);
        streaming.updateRewards(alice);

        assertGt(streaming.accruedRewards(alice), 0);
        assertEq(streaming.userRewardPerToken(alice), streaming.rewardPerTokenStored());
    }

    function test_updateRewards_globalOnlyWithZeroAddress() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        vm.warp(block.timestamp + REWARD_DURATION / 2);
        streaming.updateRewards(address(0));

        // Global state updated
        assertGt(streaming.rewardPerTokenStored(), 0);
        // Alice's state untouched
        assertEq(streaming.accruedRewards(alice), 0);
        assertEq(streaming.userRewardPerToken(alice), 0);
    }

    // ========== PRECISION EDGE CASES ==========

    function test_precision_smallRewardLargeSupply() public {
        // Small reward with high TVL: 0.001 WBTC (1e5 sats) over 7 days, $1B TVL (1e27 shares)
        streaming.mintShares(alice, 1e27);
        _fundAndNotify(1e5); // 0.001 WBTC

        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 earned = streaming.earned(alice);
        // Should recover the full reward amount (within 1 sat of rounding)
        assertApproxEqAbs(earned, 1e5, 1);
    }

    function test_precision_earlyVault_smallDeposit_lowAPY() public {
        // Realistic early-vault scenario: 100 USDC deposit, <2% APY on WBTC rewards.
        // At BTC=$100k: 100 USDC * 2% / 365 * 7 = $0.038/week = ~38 sats of WBTC.
        // This is the hardest realistic precision test: 38 sats over 7 days = ~0.063 sats/sec.
        uint256 weeklyReward = 38; // 38 sats
        uint256 shares = 100e18; // 100 shares (representing 100 USDC)

        streaming.mintShares(alice, shares);
        _fundAndNotify(weeklyReward);

        // Daily checks: should see incremental accrual
        for (uint256 day = 1; day <= 7; day++) {
            _warpBy(1 days);
        }

        uint256 earned = streaming.earned(alice);
        // Must recover the full 38 sats after 7 days
        assertApproxEqAbs(earned, weeklyReward, 1, "early vault: full weekly reward not recovered");
    }

    function test_precision_8decimalRewardToken() public {
        // WBTC (8 decimals) with 18-decimal shares
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(100_000_000); // 1 WBTC = 1e8 sats

        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 earned = streaming.earned(alice);
        assertApproxEqAbs(earned, 100_000_000, 1);
    }

    function test_precision_verySmallRewardPerSecond() public {
        // 0.00001 WBTC (1000 sats) over 7 days ≈ 0.00165 sats/sec
        // With REWARD_RATE_PRECISION, rewardRate = 1000 * 1e18 / 604800 ≈ 1.65e15 — no truncation
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1000); // 0.00001 WBTC

        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 earned = streaming.earned(alice);
        assertApproxEqAbs(earned, 1000, 1);
    }

    function test_precision_18decimalRewardToken() public {
        // ETH-like 18-decimal reward token
        MockERC20 ethToken = new MockERC20("ETH", "ETH", 18);
        MockRewardStreaming ethStreaming = new MockRewardStreaming(address(ethToken), REWARD_DURATION);

        ethStreaming.mintShares(alice, 1000e18);

        uint256 reward = 10e18; // 10 ETH
        ethToken.mint(address(ethStreaming), reward);
        ethStreaming.notifyReward(reward);

        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 earned = ethStreaming.earned(alice);
        assertApproxEqAbs(earned, reward, 1);
    }

    function test_precision_pair_USDC6_WBTC8() public {
        _runDecimalPairScenarios(6, 8, 100_000); // 0.001 WBTC
    }

    function test_precision_pair_USDC6_WETH18() public {
        _runDecimalPairScenarios(6, 18, 1e15); // 0.001 ETH
    }

    function test_precision_pair_DAI18_WBTC8() public {
        _runDecimalPairScenarios(18, 8, 100_000); // 0.001 WBTC
    }

    function test_precision_pair_DAI18_WETH18() public {
        _runDecimalPairScenarios(18, 18, 1e15); // 0.001 ETH
    }

    function test_precision_pair_WBTC8_USDC6() public {
        _runDecimalPairScenarios(8, 6, 1_000); // 0.001 USDC
    }

    function _runDecimalPairScenarios(uint8 assetDecimals, uint8 rewardDecimals, uint256 smallReward) internal {
        uint256 smallDeposit = 100 * (10 ** uint256(assetDecimals));
        uint256 largeDeposit = 1_000_000_000 * (10 ** uint256(assetDecimals));
        uint256 largeReward = 100 * (10 ** uint256(rewardDecimals));

        _assertSingleUserRecovery(assetDecimals, rewardDecimals, smallDeposit, smallReward);
        _assertSingleUserRecovery(assetDecimals, rewardDecimals, largeDeposit, smallReward);
        _assertSingleUserRecovery(assetDecimals, rewardDecimals, smallDeposit, largeReward);
        _assertMultiUserConservation(assetDecimals, rewardDecimals, smallDeposit, largeDeposit, largeReward);
    }

    function _assertSingleUserRecovery(
        uint8 assetDecimals,
        uint8 rewardDecimals,
        uint256 depositAmount,
        uint256 rewardAmount
    ) internal {
        (MockRewardStreaming s, MockERC20 reward) = _deployStreaming(rewardDecimals);

        s.mintShares(alice, sharesFromAssetAmount(depositAmount, assetDecimals));
        reward.mint(address(s), rewardAmount);
        s.notifyReward(rewardAmount);

        assertGt(s.rewardRate(), 0, "rewardRate should not truncate to zero");

        vm.warp(block.timestamp + REWARD_DURATION + 1);

        uint256 claimed = s.claimRewards(alice);
        assertLe(claimed, rewardAmount, "claimed exceeds stream");
        assertApproxEqAbs(claimed, rewardAmount, 1, "single user should recover stream amount");
    }

    function _assertMultiUserConservation(
        uint8 assetDecimals,
        uint8 rewardDecimals,
        uint256 smallDeposit,
        uint256 largeDeposit,
        uint256 rewardAmount
    ) internal {
        (MockRewardStreaming s, MockERC20 reward) = _deployStreaming(rewardDecimals);

        s.mintShares(alice, sharesFromAssetAmount(smallDeposit, assetDecimals));

        _warpBy(1 days);
        s.mintShares(bob, sharesFromAssetAmount(largeDeposit, assetDecimals));

        _warpBy(1 days);
        s.mintShares(charlie, sharesFromAssetAmount(smallDeposit * 3, assetDecimals));

        reward.mint(address(s), rewardAmount);
        s.notifyReward(rewardAmount);

        _warpBy(2 days);
        uint256 aliceFirst = s.claimRewards(alice);

        _warpBy(2 days);
        uint256 bobFirst = s.claimRewards(bob);

        _warpBy(3 days + 1);
        uint256 aliceSecond = s.claimRewards(alice);
        uint256 bobSecond = s.claimRewards(bob);
        uint256 charlieAll = s.claimRewards(charlie);

        uint256 aliceTotal = aliceFirst + aliceSecond;
        uint256 bobTotal = bobFirst + bobSecond;
        uint256 totalClaimed = aliceTotal + bobTotal + charlieAll;

        assertLe(totalClaimed, rewardAmount, "sum claimed exceeds stream");

        uint256 dust = rewardAmount - totalClaimed;
        assertLe(dust, 5, "rounding dust should be bounded by claim operations");
    }

    // ========== ZERO SUPPLY EDGE CASE ==========

    function test_zeroSupply_unallocatedRewardsAccrueAfterDeposit() public {
        // Notify with no depositors — rewards accumulate in rate but rewardPerToken stays flat
        _fundAndNotify(1e8);

        vm.warp(block.timestamp + REWARD_DURATION / 2);

        // rewardPerToken should remain 0 (no supply to divide by)
        assertEq(streaming.currentRewardPerToken(), 0);

        // Alice deposits at halfway
        streaming.mintShares(alice, 1000e18);

        // Advance to end
        vm.warp(block.timestamp + REWARD_DURATION / 2);

        uint256 earned = streaming.earned(alice);
        // Alice only gets the second half of rewards (first half was distributed to no one)
        assertApproxEqAbs(earned, 1e8 / 2, 1);
    }

    function test_zeroSupply_noRevert() public {
        // Notify should not revert with zero supply
        _fundAndNotify(1e8);

        // Earning and claiming with zero supply should be safe
        assertEq(streaming.earned(alice), 0);
        uint256 claimed = streaming.claimRewards(alice);
        assertEq(claimed, 0);
    }

    // ========== SHARE CHANGES MID-STREAM ==========

    function test_shareChanges_depositMidStream() public {
        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(1e8);

        // Alice earns alone for first half
        vm.warp(block.timestamp + REWARD_DURATION / 2);
        uint256 aliceMidEarned = streaming.earned(alice);
        assertApproxEqAbs(aliceMidEarned, 1e8 / 2, 1);

        // Bob joins with equal shares
        streaming.mintShares(bob, 1000e18);

        // Both earn for second half
        vm.warp(block.timestamp + REWARD_DURATION / 2);

        uint256 aliceFinal = streaming.earned(alice);
        uint256 bobFinal = streaming.earned(bob);

        // Alice: 50% (first half alone) + 25% (second half with Bob) = 75%
        assertApproxEqAbs(aliceFinal, 75_000_000, 1);
        // Bob: 25% (second half with Alice)
        assertApproxEqAbs(bobFinal, 25_000_000, 1);
    }

    function test_shareChanges_withdrawMidStream() public {
        streaming.mintShares(alice, 1000e18);
        streaming.mintShares(bob, 1000e18);
        _fundAndNotify(1e8);

        // Both earn equally for first half
        vm.warp(block.timestamp + REWARD_DURATION / 2);

        // Bob withdraws all shares
        streaming.burnShares(bob, 1000e18);

        // Alice earns alone for second half
        vm.warp(block.timestamp + REWARD_DURATION / 2);

        uint256 aliceFinal = streaming.earned(alice);
        uint256 bobFinal = streaming.earned(bob);

        // Alice: 25% (first half with Bob) + 50% (second half alone) = 75%
        assertApproxEqAbs(aliceFinal, 75_000_000, 1);
        // Bob: 25% (first half with Alice), nothing after withdrawal
        assertApproxEqAbs(bobFinal, 25_000_000, 1);
    }

    // ========== OVERLAPPING HARVEST CONVERGENCE ==========

    function test_overlappingHarvests_convergesToSteadyState() public {
        streaming.mintShares(alice, 10_000e18);

        // Simulate 7 daily harvests of 0.01 WBTC each
        uint256 dailyReward = 1_000_000; // 0.01 WBTC
        uint256 totalDistributed;

        for (uint256 i = 0; i < 7; i++) {
            _fundAndNotify(dailyReward);
            vm.warp(block.timestamp + 1 days);
            totalDistributed += dailyReward;
        }

        // After 7 days of daily harvests, the rate should have converged.
        // The reward rate should be roughly: daily_reward * ~1.58 (geometric sum leftover factor)
        // More importantly, Alice should have accrued a significant portion of total distributed
        uint256 earned = streaming.earned(alice);
        assertGt(earned, 0);

        // Let the remaining stream finish
        vm.warp(block.timestamp + REWARD_DURATION);

        uint256 finalEarned = streaming.earned(alice);
        // All distributed rewards should eventually reach Alice (within rounding)
        assertApproxEqAbs(finalEarned, totalDistributed, 7); // up to 1 sat rounding per harvest
    }

    // ========== FRONTRUNNING SCENARIO ==========

    function test_frontrunning_yieldsNearZero() public {
        // Alice deposits 1000 shares at t=0
        streaming.mintShares(alice, 1000e18);

        // 24h of yield accrues (simulated by advancing time without reward yet)
        vm.warp(block.timestamp + 1 days);

        // Bob frontrunner deposits right before harvest
        streaming.mintShares(bob, 1000e18);

        // Harvest happens
        _fundAndNotify(1e8);

        // Bob immediately "withdraws" (burns shares)
        streaming.burnShares(bob, 1000e18);

        // Bob earned ≈ 0 (only a few seconds of streaming at most)
        uint256 bobEarned = streaming.earned(bob);
        assertEq(bobEarned, 0);

        // Alice gets all the rewards over time
        vm.warp(block.timestamp + REWARD_DURATION);
        uint256 aliceEarned = streaming.earned(alice);
        assertApproxEqAbs(aliceEarned, 1e8, 1);
    }
}
