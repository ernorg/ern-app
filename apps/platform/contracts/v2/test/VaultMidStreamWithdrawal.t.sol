// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

/// @title VaultMidStreamWithdrawalTest
/// @notice Tests for withdrawal scenarios during an active reward stream.
///         Verifies reward conservation, proportional earnings, and correct
///         accounting when users exit mid-stream.
contract VaultMidStreamWithdrawalTest is BaseTest {
    function _netReward(uint256 gross) internal pure returns (uint256) {
        // Match the vault's fee deduction: fee = floor(gross * feeBps / 10_000), net = gross - fee
        uint256 fee = gross * PROTOCOL_FEE_BPS / 10_000;
        return gross - fee;
    }

    // ========== SINGLE USER MID-STREAM WITHDRAWAL ==========

    function test_midStream_partialWithdraw_rewardsPreserved() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 0.95 WBTC net
        _skipTime(3.5 days); // half the stream

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        // Withdraw half
        _withdraw(alice, 5_000e6);

        // Accrued rewards should be preserved
        assertGe(vault.earned(alice), earnedBefore - 1, "accrued rewards preserved after withdrawal");
    }

    function test_midStream_partialWithdraw_soleDepositor_earnsAll() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 earnedAtMidpoint = vault.earned(alice);

        // Withdraw half → alice has 5_000e12 shares now
        // But she's still the sole depositor → owns 100% of remaining supply
        _withdraw(alice, 5_000e6);

        // Let remaining 3.5 days pass
        _skipTime(3.5 days);

        uint256 earnedAtEnd = vault.earned(alice);
        uint256 secondHalfEarnings = earnedAtEnd - earnedAtMidpoint;

        // Sole depositor still earns all rewards regardless of share count reduction.
        // rewardPerToken increases faster (smaller totalSupply), but alice owns all shares.
        assertApproxEqRel(secondHalfEarnings, earnedAtMidpoint, 0.02e18, "sole depositor earns all rewards");
    }

    function test_midStream_partialWithdraw_twoUsers_reducedEarnings() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 aliceEarnedAtMidpoint = vault.earned(alice);

        // Alice withdraws half → alice has 5_000e12, bob has 10_000e12
        _withdraw(alice, 5_000e6);

        // Let remaining 3.5 days pass
        _skipTime(3.5 days);

        uint256 aliceEarnedAtEnd = vault.earned(alice);
        uint256 aliceSecondHalf = aliceEarnedAtEnd - aliceEarnedAtMidpoint;

        // First half: alice and bob split 50/50 → alice earns ~0.2375 WBTC
        // Second half: alice has 5k shares, bob has 10k → alice gets 1/3 of rewards
        // Second half total: ~0.475 WBTC → alice gets ~0.1583 WBTC
        // alice second half < alice first half
        assertLt(aliceSecondHalf, aliceEarnedAtMidpoint, "reduced share = reduced future earnings");
    }

    function test_midStream_fullWithdraw_rewardsStillClaimable() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 earnedBefore = vault.earned(alice);

        // Full withdraw
        _withdraw(alice, 10_000e6);

        assertEq(vault.balanceOf(alice), 0, "no shares left");
        assertGe(vault.earned(alice), earnedBefore - 1, "rewards preserved after full withdraw");

        // Claim should work even with 0 shares
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();
        assertGe(claimed, earnedBefore - 1, "can claim after full withdraw");
    }

    function test_midStream_fullWithdraw_noFutureRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 earnedBefore = vault.earned(alice);
        _withdraw(alice, 10_000e6);

        // Skip more time — alice earns nothing more
        _skipTime(3.5 days);
        uint256 earnedAfter = vault.earned(alice);

        assertApproxEqAbs(earnedAfter, earnedBefore, 1, "no new rewards with 0 shares");
    }

    // ========== TWO USERS MID-STREAM ==========

    function test_midStream_twoUsers_oneWithdraws() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);

        // After 3.5 days, alice withdraws all
        _skipTime(3.5 days);
        _withdraw(alice, 10_000e6);

        // Remaining 3.5 days, only bob earns
        _skipTime(3.5 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // First 3.5 days: split 50/50 → each ~0.2375 WBTC
        // Second 3.5 days: bob alone → ~0.475 WBTC
        // Alice total: ~0.2375
        // Bob total: ~0.2375 + 0.475 = ~0.7125
        assertApproxEqAbs(aliceEarned, 0.2375e8, 200, "alice earns for first half only");
        assertApproxEqAbs(bobEarned, 0.7125e8, 200, "bob earns for full period");

        // Total should equal net reward
        assertApproxEqAbs(aliceEarned + bobEarned, _netReward(1e8), 300, "total rewards conserved");
    }

    function test_midStream_twoUsers_bothWithdrawAtDifferentTimes() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);

        // Day 2: alice withdraws half
        _skipTime(2 days);
        _withdraw(alice, 5_000e6);

        // Day 5: bob withdraws half
        _skipTime(3 days);
        _withdraw(bob, 5_000e6);

        // Day 7: stream ends
        _skipTime(2 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // Bob should earn more than alice (bob had full shares for 5 days, alice for 2)
        // Alice has fewer shares in days 2-7, bob has fewer in days 5-7
        // Both should have positive earnings
        assertGt(aliceEarned, 0);
        assertGt(bobEarned, 0);

        // Total conserved
        assertApproxEqAbs(aliceEarned + bobEarned, _netReward(1e8), 500, "rewards conserved");
    }

    function test_midStream_withdrawAndRedeposit() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);

        // Withdraw at day 2
        _skipTime(2 days);
        uint256 earnedBeforeWithdraw = vault.earned(alice);
        _withdraw(alice, 5_000e6);

        // Re-deposit at day 4
        _skipTime(2 days);
        _deposit(alice, 5_000e6);

        // Full period ends
        _skipTime(3 days);

        uint256 totalEarned = vault.earned(alice);

        // Sole depositor keeps 100% ownership of supply throughout,
        // so total stream entitlement should remain ~full net reward (rounding only)
        assertApproxEqAbs(totalEarned, _netReward(1e8), 200, "sole depositor earns ~full stream");
        assertGt(totalEarned, earnedBeforeWithdraw, "re-deposit resumes earnings");
    }

    // ========== REWARD RATE INVARIANT ==========

    function test_midStream_rewardRate_unchangedByWithdrawal() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);

        _skipTime(2 days);

        uint256 rateBefore = vault.rewardRate();
        uint256 periodFinishBefore = vault.periodFinish();

        // Alice withdraws
        _withdraw(alice, 10_000e6);

        // Reward rate and period finish are NOT affected by withdrawals
        assertEq(vault.rewardRate(), rateBefore, "rewardRate unchanged by withdrawal");
        assertEq(vault.periodFinish(), periodFinishBefore, "periodFinish unchanged by withdrawal");
    }

    function test_midStream_rewardPerToken_acceleratesAfterWithdrawal() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);

        _skipTime(2 days);
        uint256 rptAtDay2 = vault.rewardPerToken();

        // Measure 1-day rpt increase BEFORE withdrawal (with 20k totalSupply)
        _skipTime(1 days);
        uint256 rptAtDay3_noWithdraw = vault.rewardPerToken();
        uint256 rptDeltaBefore = rptAtDay3_noWithdraw - rptAtDay2;

        // Reset to day 2 state by rolling back
        vm.warp(block.timestamp - 1 days);

        // Now withdraw alice at day 2 → totalSupply drops to 10k
        _withdraw(alice, 10_000e6);

        // Measure 1-day rpt increase AFTER withdrawal (with 10k totalSupply)
        _skipTime(1 days);
        uint256 rptAtDay3_withWithdraw = vault.rewardPerToken();
        uint256 rptDeltaAfter = rptAtDay3_withWithdraw - rptAtDay2;

        // rpt increases faster with lower totalSupply (same rewardRate / fewer shares)
        assertGt(rptDeltaAfter, rptDeltaBefore, "rpt accelerates after withdrawal reduces supply");
    }

    // ========== CLAIM DURING WITHDRAWAL ==========

    function test_midStream_withdrawWithClaim_atomicRewardAndAsset() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        uint256 usdcBefore = usdc.balanceOf(alice);
        uint256 wbtcBefore = wbtc.balanceOf(alice);

        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vm.prank(alice);
        vault.withdrawWithOpts(5_000e6, opts);

        assertEq(usdc.balanceOf(alice) - usdcBefore, 5_000e6, "received USDC");
        assertApproxEqAbs(wbtc.balanceOf(alice) - wbtcBefore, earnedBefore, 100, "received WBTC");
        assertEq(vault.earned(alice), 0, "earned reset after claim");
    }

    function test_midStream_redeemWithClaim() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 earnedBefore = vault.earned(alice);
        uint256 shares = vault.balanceOf(alice) / 2;

        uint256 wbtcBefore = wbtc.balanceOf(alice);

        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vm.prank(alice);
        vault.redeemWithOpts(shares, opts);

        assertApproxEqAbs(wbtc.balanceOf(alice) - wbtcBefore, earnedBefore, 100, "claimed during redeem");
    }

    // ========== OVERLAPPING HARVESTS + WITHDRAWAL ==========

    function test_midStream_withdrawBetweenOverlappingHarvests() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);

        // First harvest
        _simulateHarvest(1e8);

        // Day 2: alice withdraws
        _skipTime(2 days);
        _withdraw(alice, 10_000e6);

        // Day 3: second harvest (overlapping)
        _skipTime(1 days);
        _simulateHarvest(1e8);

        // Day 10: past both periods
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // Alice should earn from first harvest for 2 days only (shared with bob)
        // Bob earns from first harvest + second harvest for full periods
        assertGt(bobEarned, aliceEarned, "bob earns more (stayed in vault)");
        assertGt(aliceEarned, 0, "alice earned something from first harvest");
    }

    // ========== FUZZ TESTS ==========

    /// @notice Conservation: total rewards earned <= total streamed regardless of withdrawals
    function testFuzz_midStream_conservation(
        uint256 aliceDeposit,
        uint256 bobDeposit,
        uint256 harvestAmount,
        uint256 withdrawTime,
        uint256 aliceWithdrawPct
    ) public {
        aliceDeposit = bound(aliceDeposit, 100e6, INITIAL_BALANCE);
        bobDeposit = bound(bobDeposit, 100e6, INITIAL_BALANCE);
        harvestAmount = bound(harvestAmount, 1e4, 10e8);
        withdrawTime = bound(withdrawTime, 0, 7 days);
        aliceWithdrawPct = bound(aliceWithdrawPct, 0, 100);

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);
        _simulateHarvest(harvestAmount);

        uint256 netReward = _netReward(harvestAmount);

        // Alice withdraws some % at withdrawTime
        _skipTime(withdrawTime);
        if (aliceWithdrawPct > 0) {
            uint256 aliceAssets = vault.convertToAssets(vault.balanceOf(alice));
            uint256 toWithdraw = aliceAssets * aliceWithdrawPct / 100;
            if (toWithdraw > 0 && toWithdraw <= aliceAssets) {
                _withdraw(alice, toWithdraw);
            }
        }

        // Skip to end of stream
        _skipTime(7 days);

        uint256 totalEarned = vault.earned(alice) + vault.earned(bob);
        assertLe(totalEarned, netReward, "total earned must not exceed total streamed");
    }

    /// @notice Full withdrawal mid-stream: remaining users get more per share
    function testFuzz_midStream_fullWithdraw_boostsRemaining(
        uint256 aliceDeposit,
        uint256 bobDeposit,
        uint256 harvestAmount,
        uint256 withdrawTime
    ) public {
        aliceDeposit = bound(aliceDeposit, 100e6, INITIAL_BALANCE);
        bobDeposit = bound(bobDeposit, 100e6, INITIAL_BALANCE);
        harvestAmount = bound(harvestAmount, 1e4, 10e8);
        withdrawTime = bound(withdrawTime, 1, 6 days);

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);
        _simulateHarvest(harvestAmount);

        _skipTime(withdrawTime);

        // Alice exits completely
        uint256 aliceAssets = vault.convertToAssets(vault.balanceOf(alice));
        if (aliceAssets > 0) {
            _withdraw(alice, aliceAssets);
        }

        // After alice exits, bob should earn all remaining stream
        uint256 bobEarnedAtWithdraw = vault.earned(bob);
        _skipTime(7 days);
        uint256 bobEarnedAtEnd = vault.earned(bob);

        // Bob's post-withdrawal earnings should be > 0
        assertGt(bobEarnedAtEnd, bobEarnedAtWithdraw, "bob earns after alice exits");
    }
}
