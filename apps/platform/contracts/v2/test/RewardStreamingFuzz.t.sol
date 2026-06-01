// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {RewardStreaming} from "src/RewardStreaming.sol";
import {MockRewardStreaming} from "./mocks/MockRewardStreaming.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {sharesFromAssetAmount} from "./RewardStreamingTestUtils.sol";

/// @notice Fuzz test suite for RewardStreaming.
///         Explores reward amounts, durations, token decimals, multi-user splits,
///         and overlapping notifications to catch rounding errors and invariant violations.
contract RewardStreamingFuzzTest is Test {
    address public alice;
    address public bob;
    address public charlie;

    function setUp() public {
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        charlie = makeAddr("charlie");
    }

    // ========== HELPERS ==========

    /// @dev Max reward amount that avoids overflow in rewardRate * elapsed * ACC_REWARD_PRECISION.
    ///      Constraint: rewardAmount * 1e54 < 2^256 → rewardAmount < ~1.15e23.
    ///      We use 1e22 with headroom, capped per-decimal for realistic ranges.
    function _maxReward(uint8 decimals) internal pure returns (uint256) {
        uint256 perDecimal = 1_000_000 * (10 ** uint256(decimals));
        return perDecimal < 1e22 ? perDecimal : 1e22;
    }

    function _deploy(uint8 rewardDecimals, uint256 duration)
        internal
        returns (MockRewardStreaming streaming, MockERC20 reward)
    {
        reward = new MockERC20("Reward", "RWD", rewardDecimals);
        streaming = new MockRewardStreaming(address(reward), duration);
    }

    function _fundAndNotify(MockRewardStreaming streaming, MockERC20 reward, uint256 amount) internal {
        reward.mint(address(streaming), amount);
        streaming.notifyReward(amount);
    }

    function _mintFuzzUsers(
        MockRewardStreaming streaming,
        uint8 numUsers,
        uint8 assetDecimals,
        uint256 depositSeed,
        uint256 maxDeposit
    ) internal {
        for (uint256 i = 0; i < numUsers; i++) {
            address user = address(uint160(i + 1));
            uint256 rawDeposit = uint256(keccak256(abi.encodePacked(depositSeed, i)));
            uint256 depositAmount = bound(rawDeposit, 1, maxDeposit);
            streaming.mintShares(user, sharesFromAssetAmount(depositAmount, assetDecimals));
        }
    }

    function _claimFuzzUsers(MockRewardStreaming streaming, uint8 numUsers) internal returns (uint256 totalClaimed) {
        for (uint256 i = 0; i < numUsers; i++) {
            totalClaimed += streaming.claimRewards(address(uint160(i + 1)));
        }
    }

    // ========== SINGLE-USER FULL-STREAM RECOVERY ==========

    /// @notice With any decimals/duration/amount, a sole depositor should recover ~100% after full stream.
    function testFuzz_singleUser_fullRecovery(
        uint8 rewardDecimals,
        uint64 duration,
        uint256 rewardAmount,
        uint256 shares
    ) public {
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        duration = uint64(bound(duration, 1 hours, 30 days));
        rewardAmount = bound(rewardAmount, 1, _maxReward(rewardDecimals));
        shares = bound(shares, 1e18, 1e27);

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, duration);

        streaming.mintShares(alice, shares);
        _fundAndNotify(streaming, reward, rewardAmount);

        vm.warp(block.timestamp + duration);

        uint256 earned = streaming.earned(alice);
        assertLe(earned, rewardAmount, "earned exceeds notified");
        // Single user should recover at least 99.99% for any non-trivial amount
        if (rewardAmount > 100) {
            assertGe(earned, rewardAmount * 9999 / 10_000, "lost more than 0.01%");
        }
    }

    // ========== MULTI-USER PROPORTIONAL SPLIT ==========

    /// @notice Two users with fuzzed shares: sum of earned should never exceed reward.
    function testFuzz_twoUsers_noOverDistribution(
        uint8 rewardDecimals,
        uint64 duration,
        uint256 rewardAmount,
        uint256 aliceShares,
        uint256 bobShares
    ) public {
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        duration = uint64(bound(duration, 1 hours, 30 days));
        rewardAmount = bound(rewardAmount, 100, _maxReward(rewardDecimals));
        aliceShares = bound(aliceShares, 1e18, 1e27);
        bobShares = bound(bobShares, 1e18, 1e27);

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, duration);

        streaming.mintShares(alice, aliceShares);
        streaming.mintShares(bob, bobShares);
        _fundAndNotify(streaming, reward, rewardAmount);

        vm.warp(block.timestamp + duration);

        uint256 aliceEarned = streaming.earned(alice);
        uint256 bobEarned = streaming.earned(bob);

        // Hard invariant: never over-distribute
        assertLe(aliceEarned + bobEarned, rewardAmount, "over-distribution");

        // Soft invariant: should recover at least 99% for non-trivial amounts
        if (rewardAmount > 10_000) {
            assertGe(aliceEarned + bobEarned, rewardAmount * 99 / 100, "lost more than 1%");
        }
    }

    // ========== OVERLAPPING NOTIFICATIONS — NO REWARD LEAKAGE ==========

    /// @notice Multiple notifications over time: total claimed should converge to total notified.
    function testFuzz_overlappingNotifications_totalRecovery(
        uint8 rewardDecimals,
        uint64 duration,
        uint256 rewardPerNotify,
        uint256 notifyCount,
        uint256 intervalSeed
    ) public {
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        duration = uint64(bound(duration, 1 days, 14 days));
        rewardPerNotify = bound(rewardPerNotify, 10, _maxReward(rewardDecimals) / 10);
        notifyCount = bound(notifyCount, 2, 10);
        uint256 interval = bound(intervalSeed, 1 hours, duration);

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, duration);

        streaming.mintShares(alice, 1000e18);

        uint256 totalNotified;
        for (uint256 i = 0; i < notifyCount; i++) {
            _fundAndNotify(streaming, reward, rewardPerNotify);
            totalNotified += rewardPerNotify;
            vm.warp(block.timestamp + interval);
        }

        // Let the final stream fully expire
        vm.warp(block.timestamp + duration);

        uint256 earned = streaming.earned(alice);

        assertLe(earned, totalNotified, "over-distribution across notifications");
        // With overlapping streams, sole depositor should recover at least 99% of total
        if (totalNotified > 1000) {
            assertGe(earned, totalNotified * 99 / 100, "lost more than 1% across notifications");
        }
    }

    // ========== CLAIM-THEN-CONTINUE — NO DOUBLE-COUNTING ==========

    /// @notice Claiming mid-stream then continuing: total claimed should equal total reward.
    function testFuzz_claimMidStream_noDoubleCounting(
        uint8 rewardDecimals,
        uint64 duration,
        uint256 rewardAmount,
        uint256 claimTime
    ) public {
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        duration = uint64(bound(duration, 1 hours, 30 days));
        rewardAmount = bound(rewardAmount, 100, _maxReward(rewardDecimals));
        claimTime = bound(claimTime, 1, duration - 1);

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, duration);

        streaming.mintShares(alice, 1000e18);
        _fundAndNotify(streaming, reward, rewardAmount);

        // Claim partway through
        vm.warp(block.timestamp + claimTime);
        uint256 firstClaim = streaming.claimRewards(alice);

        // Claim remainder at end
        vm.warp(block.timestamp + (duration - claimTime));
        uint256 secondClaim = streaming.claimRewards(alice);

        uint256 totalClaimed = firstClaim + secondClaim;
        assertLe(totalClaimed, rewardAmount, "over-claim");
        // Two rounding events (one per claim)
        assertApproxEqAbs(totalClaimed, rewardAmount, 2, "total claim drift");
    }

    // ========== MULTI-USER CLAIM ORDERING — NO OVER-DISTRIBUTION ==========

    /// @notice Three users claiming at different times: total never exceeds reward.
    function testFuzz_threeUsers_staggeredClaims(
        uint256 rewardAmount,
        uint256 aliceShares,
        uint256 bobShares,
        uint256 charlieShares,
        uint256 aliceClaimTime,
        uint256 bobClaimTime
    ) public {
        uint256 duration = 7 days;
        rewardAmount = bound(rewardAmount, 1000, 100e8);
        aliceShares = bound(aliceShares, 1e18, 1e27);
        bobShares = bound(bobShares, 1e18, 1e27);
        charlieShares = bound(charlieShares, 1e18, 1e27);
        aliceClaimTime = bound(aliceClaimTime, 1, duration);
        bobClaimTime = bound(bobClaimTime, aliceClaimTime, duration);

        MockERC20 reward = new MockERC20("WBTC", "WBTC", 8);
        MockRewardStreaming streaming = new MockRewardStreaming(address(reward), duration);

        streaming.mintShares(alice, aliceShares);
        streaming.mintShares(bob, bobShares);
        streaming.mintShares(charlie, charlieShares);

        reward.mint(address(streaming), rewardAmount);
        streaming.notifyReward(rewardAmount);

        // Staggered claims, then everyone claims at end
        uint256 totalClaimed;

        vm.warp(block.timestamp + aliceClaimTime);
        totalClaimed += streaming.claimRewards(alice);

        vm.warp(block.timestamp + (bobClaimTime - aliceClaimTime));
        totalClaimed += streaming.claimRewards(bob);

        vm.warp(block.timestamp + (duration - bobClaimTime) + 1);
        totalClaimed += streaming.claimRewards(alice);
        totalClaimed += streaming.claimRewards(bob);
        totalClaimed += streaming.claimRewards(charlie);

        assertLe(totalClaimed, rewardAmount, "over-distribution with 3 users");
    }

    // ========== DEPOSIT/WITHDRAW MID-STREAM — ACCOUNTING CONSISTENCY ==========

    /// @notice User deposits and withdraws shares mid-stream; total earned should never exceed reward.
    function testFuzz_depositWithdrawMidStream(
        uint256 rewardAmount,
        uint256 initialShares,
        uint256 extraShares,
        uint256 depositTime,
        uint256 withdrawTime
    ) public {
        uint256 duration = 7 days;
        rewardAmount = bound(rewardAmount, 100, 100e8);
        initialShares = bound(initialShares, 1e18, 1e27);
        extraShares = bound(extraShares, 1e18, 1e27);
        depositTime = bound(depositTime, 1, duration / 2);
        withdrawTime = bound(withdrawTime, depositTime + 1, duration);

        MockERC20 reward = new MockERC20("WBTC", "WBTC", 8);
        MockRewardStreaming streaming = new MockRewardStreaming(address(reward), duration);

        streaming.mintShares(alice, initialShares);
        reward.mint(address(streaming), rewardAmount);
        streaming.notifyReward(rewardAmount);

        // Bob deposits mid-stream
        vm.warp(block.timestamp + depositTime);
        streaming.mintShares(bob, extraShares);

        // Bob withdraws later
        vm.warp(block.timestamp + (withdrawTime - depositTime));
        streaming.burnShares(bob, extraShares);

        // Stream finishes
        vm.warp(block.timestamp + (duration - withdrawTime) + 1);

        uint256 aliceEarned = streaming.earned(alice);
        uint256 bobEarned = streaming.earned(bob);

        assertLe(aliceEarned + bobEarned, rewardAmount, "over-distribution after deposit/withdraw");
    }

    // ========== EXTREME DECIMAL MISMATCH ==========

    /// @notice 6-decimal reward token (USDC-like) with large shares — precision holds.
    function testFuzz_lowDecimalReward_precision(uint256 rewardAmount, uint256 shares) public {
        rewardAmount = bound(rewardAmount, 1, 1_000_000e6); // up to 1M USDC
        shares = bound(shares, 1e18, 1e27);

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(6, 7 days);

        streaming.mintShares(alice, shares);
        _fundAndNotify(streaming, reward, rewardAmount);

        vm.warp(block.timestamp + 7 days);

        uint256 earned = streaming.earned(alice);
        assertLe(earned, rewardAmount);
        if (rewardAmount > 100) {
            assertGe(earned, rewardAmount * 9999 / 10_000, "precision loss with 6-decimal reward");
        }
    }

    /// @notice 8-decimal reward (WBTC) with tiny amounts — the hardest case for precision.
    function testFuzz_tinyWBTC_precision(uint256 rewardSats, uint64 duration) public {
        rewardSats = bound(rewardSats, 1, 10_000); // 0 to 0.0001 WBTC
        duration = uint64(bound(duration, 1 hours, 14 days));

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(8, duration);

        streaming.mintShares(alice, 1e27); // huge supply — worst case for per-token precision

        _fundAndNotify(streaming, reward, rewardSats);

        vm.warp(block.timestamp + duration);

        uint256 earned = streaming.earned(alice);
        assertLe(earned, rewardSats);
        // With ACC_REWARD_PRECISION=1e36, even 1 sat over 14 days with 1e27 supply should work
        uint256 tolerance = rewardSats > 100 ? rewardSats / 100 : 1; // <=1% drift, else 1 sat
        assertApproxEqAbs(earned, rewardSats, tolerance, "tiny WBTC precision drift too high");
    }

    // ========== RAPID-FIRE NOTIFICATIONS — ROUNDING ACCUMULATION ==========

    /// @notice Many small notifications: rounding errors should not accumulate beyond bounds.
    function testFuzz_manySmallNotifications(uint8 rewardDecimals, uint256 rewardPerNotify, uint8 notifyCount) public {
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        rewardPerNotify = bound(rewardPerNotify, 1, 1000 * (10 ** uint256(rewardDecimals)));
        notifyCount = uint8(bound(notifyCount, 5, 20));
        uint256 duration = 7 days;

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, duration);

        streaming.mintShares(alice, 1000e18);

        uint256 totalNotified;
        for (uint256 i = 0; i < notifyCount; i++) {
            _fundAndNotify(streaming, reward, rewardPerNotify);
            totalNotified += rewardPerNotify;
            // 1 hour between each notification
            vm.warp(block.timestamp + 1 hours);
        }

        vm.warp(block.timestamp + duration);

        uint256 earned = streaming.earned(alice);
        assertLe(earned, totalNotified, "over-distribution with many notifications");

        // Rounding loss per notification: at most duration seconds
        uint256 maxDust = uint256(notifyCount) * duration;
        assertApproxEqAbs(earned, totalNotified, maxDust > totalNotified ? totalNotified : maxDust);
    }

    // ========== ZERO-SUPPLY WINDOW — UNCLAIMABLE REWARDS ==========

    /// @notice Rewards streaming while totalSupply == 0 become unclaimable (stuck in contract).
    ///         This is a known property of the Synthetix accumulator pattern.
    ///         In practice the Vault only calls _notifyReward after a harvest, which requires depositors.
    function testFuzz_zeroSupplyWindow_lostRewards(uint256 rewardAmount, uint256 zeroWindow) public {
        uint256 duration = 7 days;
        rewardAmount = bound(rewardAmount, 1000, 100e8);
        zeroWindow = bound(zeroWindow, 1, duration - 1);

        MockERC20 reward = new MockERC20("WBTC", "WBTC", 8);
        MockRewardStreaming streaming = new MockRewardStreaming(address(reward), duration);

        reward.mint(address(streaming), rewardAmount);
        streaming.notifyReward(rewardAmount);

        // No depositors for `zeroWindow` seconds
        vm.warp(block.timestamp + zeroWindow);
        streaming.mintShares(alice, 1000e18);

        vm.warp(block.timestamp + (duration - zeroWindow));

        uint256 earned = streaming.earned(alice);
        uint256 expectedEarned = rewardAmount * (duration - zeroWindow) / duration;

        assertLe(earned, rewardAmount);
        assertApproxEqAbs(earned, expectedEarned, 2, "zero-supply window loss mismatch");
    }

    // ========== INVARIANT: rewardPerToken MONOTONICALLY NON-DECREASING ==========

    /// @notice rewardPerToken must never decrease across any sequence of operations:
    ///         notifications, time warps, mints, burns, claims.
    function testFuzz_rewardPerToken_monotonicallyNonDecreasing(
        uint256 rewardSeed,
        uint256 sharesSeed,
        uint256 timeSeed,
        bool doBurn
    ) public {
        uint256 rewardAmount1 = bound(rewardSeed, 100, 100e8);
        uint256 rewardAmount2 = bound(rewardSeed >> 128, 100, 100e8);
        uint256 shares1 = bound(sharesSeed, 1e18, 1e27);
        uint256 shares2 = bound(sharesSeed >> 128, 1e18, 1e27);
        uint256 time1 = bound(timeSeed, 0, 14 days);
        uint256 time2 = bound(timeSeed >> 64, 0, 14 days);
        uint256 time3 = bound(timeSeed >> 128, 0, 14 days);

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(8, 7 days);

        streaming.mintShares(alice, shares1);
        _fundAndNotify(streaming, reward, rewardAmount1);

        uint256 prevRpt = streaming.currentRewardPerToken();

        vm.warp(block.timestamp + time1);
        _assertRptNonDecreasing(streaming, prevRpt, "after time1");

        streaming.mintShares(bob, shares2);
        _assertRptNonDecreasing(streaming, prevRpt, "after mint");

        vm.warp(block.timestamp + time2);
        prevRpt = streaming.currentRewardPerToken();

        _fundAndNotify(streaming, reward, rewardAmount2);
        _assertRptNonDecreasing(streaming, prevRpt, "after second notify");
        prevRpt = streaming.currentRewardPerToken();

        if (doBurn) {
            streaming.burnShares(bob, shares2);
            _assertRptNonDecreasing(streaming, prevRpt, "after burn");
        }

        vm.warp(block.timestamp + time3);
        _assertRptNonDecreasing(streaming, prevRpt, "after time3");
        prevRpt = streaming.currentRewardPerToken();

        streaming.claimRewards(alice);
        _assertRptNonDecreasing(streaming, prevRpt, "after claim");
    }

    function _assertRptNonDecreasing(MockRewardStreaming s, uint256 prev, string memory label) internal view {
        uint256 curr = s.currentRewardPerToken();
        assertGe(curr, prev, string.concat("rpt decreased ", label));
    }

    // ========== INVARIANT: sum(accrued + claimed) <= sum(notified) ==========

    /// @notice The total rewards accrued by all users plus total claimed must never
    ///         exceed the total notified rewards. This is the fundamental conservation law.
    function testFuzz_totalAccruedPlusClaimed_neverExceedsNotified(
        uint256 rewardSeed,
        uint256 sharesSeed,
        uint256 timeSeed
    ) public {
        uint256 rewardAmount1 = bound(rewardSeed, 100, 100e8);
        uint256 rewardAmount2 = bound(rewardSeed >> 128, 100, 100e8);
        uint256 aliceShares = bound(sharesSeed, 1e18, 1e27);
        uint256 bobShares = bound(sharesSeed >> 64, 1e18, 1e27);
        uint256 charlieShares = bound(sharesSeed >> 128, 1e18, 1e27);
        uint256 time1 = bound(timeSeed, 1, 14 days);
        uint256 time2 = bound(timeSeed >> 64, 1, 14 days);
        uint256 time3 = bound(timeSeed >> 128, 1, 14 days);

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(8, 7 days);

        uint256 totalNotified;

        // Phase 1: Alice deposits, first notification
        streaming.mintShares(alice, aliceShares);
        _fundAndNotify(streaming, reward, rewardAmount1);
        totalNotified += rewardAmount1;

        vm.warp(block.timestamp + time1);

        // Phase 2: Bob and Charlie join, second notification
        streaming.mintShares(bob, bobShares);
        streaming.mintShares(charlie, charlieShares);
        _fundAndNotify(streaming, reward, rewardAmount2);
        totalNotified += rewardAmount2;

        vm.warp(block.timestamp + time2);

        // Alice claims mid-stream
        uint256 totalClaimed;
        totalClaimed += streaming.claimRewards(alice);

        vm.warp(block.timestamp + time3);

        // Everyone claims at end
        totalClaimed += streaming.claimRewards(alice);
        totalClaimed += streaming.claimRewards(bob);
        totalClaimed += streaming.claimRewards(charlie);

        // Remaining accrued (should be 0 after claims, but be safe)
        uint256 totalAccrued = streaming.earned(alice) + streaming.earned(bob) + streaming.earned(charlie);

        // The fundamental invariant: total accrued + total claimed <= total notified
        assertLe(totalAccrued + totalClaimed, totalNotified, "conservation violated: accrued + claimed > notified");
    }

    // ========== DECIMAL COMBINATION PROPERTIES ==========

    function testFuzz_decimalCombinations_noTruncation_conservation_completeness(
        uint8 assetDecimals,
        uint8 rewardDecimals,
        uint64 streamDuration,
        uint8 numUsers,
        uint256 depositSeed,
        uint256 rewardAmount
    ) public {
        assetDecimals = uint8(bound(assetDecimals, 6, 18));
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        streamDuration = uint64(bound(streamDuration, 1 hours, 30 days));
        numUsers = uint8(bound(numUsers, 1, 100));

        rewardAmount = bound(rewardAmount, 1, 10_000 * (10 ** uint256(rewardDecimals)));

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, streamDuration);

        _mintFuzzUsers(streaming, numUsers, assetDecimals, depositSeed, 1_000_000_000 * (10 ** uint256(assetDecimals)));

        _fundAndNotify(streaming, reward, rewardAmount);

        // Property 1: No truncation to zero.
        assertGt(streaming.rewardRate(), 0, "rewardRate truncated to zero");

        vm.warp(block.timestamp + streamDuration + 1);

        uint256 totalClaimed = _claimFuzzUsers(streaming, numUsers);

        // Property 2: Conservation.
        assertLe(totalClaimed, rewardAmount, "claimed exceeds streamed");

        uint256 unclaimedDust = rewardAmount - totalClaimed;

        // Property 3: Completeness (bounded rounding dust).
        assertLe(unclaimedDust, uint256(numUsers), "dust exceeds number of users");
    }

    function testFuzz_decimalCombinations_fairness_equalShares(
        uint8 rewardDecimals,
        uint8 assetDecimals,
        uint64 streamDuration,
        uint256 rewardAmount,
        uint256 assetAmount
    ) public {
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        assetDecimals = uint8(bound(assetDecimals, 6, 18));
        streamDuration = uint64(bound(streamDuration, 1 hours, 30 days));
        rewardAmount = bound(rewardAmount, 2, 10_000 * (10 ** uint256(rewardDecimals)));
        assetAmount = bound(assetAmount, 1, 1_000_000_000 * (10 ** uint256(assetDecimals)));

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, streamDuration);

        uint256 shares = sharesFromAssetAmount(assetAmount, assetDecimals);
        streaming.mintShares(alice, shares);
        streaming.mintShares(bob, shares);

        _fundAndNotify(streaming, reward, rewardAmount);
        vm.warp(block.timestamp + streamDuration + 1);

        uint256 aliceClaimed = streaming.claimRewards(alice);
        uint256 bobClaimed = streaming.claimRewards(bob);

        // Property 3: Fairness for equal shares/same timing.
        assertApproxEqAbs(aliceClaimed, bobClaimed, 1, "equal users received different rewards");
    }

    function testFuzz_decimalCombinations_claimable_monotonicBetweenClaims(
        uint8 rewardDecimals,
        uint8 assetDecimals,
        uint64 streamDuration,
        uint256 rewardAmount,
        uint256 assetAmount,
        uint32 t1,
        uint32 t2,
        uint32 t3
    ) public {
        rewardDecimals = uint8(bound(rewardDecimals, 6, 18));
        assetDecimals = uint8(bound(assetDecimals, 6, 18));
        streamDuration = uint64(bound(streamDuration, 1 hours, 30 days));
        rewardAmount = bound(rewardAmount, 1, 10_000 * (10 ** uint256(rewardDecimals)));
        assetAmount = bound(assetAmount, 1, 1_000_000_000 * (10 ** uint256(assetDecimals)));

        (MockRewardStreaming streaming, MockERC20 reward) = _deploy(rewardDecimals, streamDuration);

        streaming.mintShares(alice, sharesFromAssetAmount(assetAmount, assetDecimals));
        _fundAndNotify(streaming, reward, rewardAmount);

        uint256 dt1 = bound(uint256(t1), 0, streamDuration / 3);
        uint256 dt2 = bound(uint256(t2), 0, streamDuration / 3);
        uint256 dt3 = bound(uint256(t3), 0, streamDuration / 3);

        vm.warp(block.timestamp + dt1);
        uint256 c1 = streaming.earned(alice);

        vm.warp(block.timestamp + dt2);
        uint256 c2 = streaming.earned(alice);

        vm.warp(block.timestamp + dt3);
        uint256 c3 = streaming.earned(alice);

        // Property 5: claimable rewards never decrease between claims.
        assertGe(c2, c1, "claimable decreased from c1 to c2");
        assertGe(c3, c2, "claimable decreased from c2 to c3");
    }
}
