// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {RewardStreaming} from "src/RewardStreaming.sol";
import {VmSafe} from "forge-std/Vm.sol";

/// @title VaultAutoClaimTest
/// @notice Tests for the auto-claim opt-in flag on deposit/withdraw/redeem (ERN-351).
///         Verifies that `claimRewards` in Options correctly controls whether accrued
///         rewards are transferred atomically or left accrued in the contract.
contract VaultAutoClaimTest is BaseTest {
    // ========== DEPOSIT: claimRewards = true ==========

    function test_deposit_claimTrue_transfersAccruedRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 1 WBTC → 0.95 WBTC after 5% fee
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0, "should have accrued rewards");

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        _depositWithOpts(alice, 5_000e6, true);

        uint256 wbtcAfter = wbtc.balanceOf(alice);
        assertApproxEqAbs(wbtcAfter - wbtcBefore, earnedBefore, 100, "should receive accrued WBTC");
        assertEq(vault.earned(alice), 0, "earned should reset to 0 after claim");
    }

    // ========== DEPOSIT: claimRewards = false ==========

    function test_deposit_claimFalse_noRewardTransfer() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0, "should have accrued rewards");

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        _depositWithOpts(alice, 5_000e6, false);

        assertEq(wbtc.balanceOf(alice), wbtcBefore, "no WBTC should be transferred");
        // Rewards stay accrued (snapshot updated on mint, but not claimed)
        assertGt(vault.earned(alice), 0, "rewards should still be accrued");
    }

    function test_deposit_claimFalse_rewardsPreserved() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        _depositWithOpts(alice, 5_000e6, false);

        // The earned amount should be preserved (snapshotted into rewards[alice])
        // It may differ slightly because the deposit triggers _update which snapshots
        uint256 earnedAfter = vault.earned(alice);
        assertApproxEqAbs(earnedAfter, earnedBefore, 100, "accrued rewards should be preserved");
    }

    // ========== WITHDRAW: claimRewards = true ==========

    function test_withdraw_claimTrue_receivesUsdcAndWbtc() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        uint256 usdcBefore = usdc.balanceOf(alice);
        uint256 wbtcBefore = wbtc.balanceOf(alice);
        _withdrawWithOpts(alice, 5_000e6, true);

        assertEq(usdc.balanceOf(alice) - usdcBefore, 5_000e6, "should receive USDC");
        assertApproxEqAbs(wbtc.balanceOf(alice) - wbtcBefore, earnedBefore, 100, "should receive WBTC");
        assertEq(vault.earned(alice), 0, "earned should reset after claim");
    }

    // ========== WITHDRAW: claimRewards = false ==========

    function test_withdraw_claimFalse_receivesOnlyUsdc() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        uint256 usdcBefore = usdc.balanceOf(alice);
        uint256 wbtcBefore = wbtc.balanceOf(alice);
        _withdrawWithOpts(alice, 5_000e6, false);

        assertEq(usdc.balanceOf(alice) - usdcBefore, 5_000e6, "should receive USDC");
        assertEq(wbtc.balanceOf(alice), wbtcBefore, "no WBTC should be transferred");
        assertGt(vault.earned(alice), 0, "WBTC should stay accrued");
    }

    // ========== REDEEM: claimRewards = true ==========

    function test_redeem_claimTrue_receivesAssetsAndRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        uint256 usdcBefore = usdc.balanceOf(alice);
        uint256 wbtcBefore = wbtc.balanceOf(alice);
        uint256 shares = vault.balanceOf(alice);
        _redeemWithOpts(alice, shares, true);

        assertGt(usdc.balanceOf(alice) - usdcBefore, 0, "should receive USDC");
        assertApproxEqAbs(wbtc.balanceOf(alice) - wbtcBefore, earnedBefore, 100, "should receive WBTC");
        assertEq(vault.earned(alice), 0, "earned should reset after claim");
    }

    // ========== REDEEM: claimRewards = false ==========

    function test_redeem_claimFalse_receivesOnlyAssets() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        uint256 shares = vault.balanceOf(alice);
        _redeemWithOpts(alice, shares, false);

        assertEq(wbtc.balanceOf(alice), wbtcBefore, "no WBTC should be transferred");
        // After full redeem (0 shares), rewards are still accrued from snapshot
        assertGt(vault.accruedRewards(alice), 0, "WBTC should stay accrued in rewards mapping");
    }

    // ========== STANDALONE claimRewards() ==========

    function test_claimRewards_transfersAllAccrued() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertEq(claimed, earnedBefore, "return value should match earned");
        assertEq(wbtc.balanceOf(alice) - wbtcBefore, earnedBefore, "should transfer all accrued WBTC");
        assertEq(vault.earned(alice), 0, "earned should be 0 after claim");
        assertEq(vault.accruedRewards(alice), 0, "rewards mapping should be 0");
    }

    function test_claimRewards_zeroAccrued_noop() public {
        _deposit(alice, 10_000e6);

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertEq(claimed, 0, "should return 0");
        assertEq(wbtc.balanceOf(alice), wbtcBefore, "no transfer on zero claim");
    }

    // ========== ACCUMULATION SEQUENCE ==========

    function test_sequence_depositFalse_depositFalse_claim() public {
        // First deposit, harvest, accrue
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 0.95 WBTC net
        _skipTime(7 days);

        uint256 earned1 = vault.earned(alice);
        assertGt(earned1, 0);

        // Second deposit with claim=false — rewards stay accrued
        _depositWithOpts(alice, 5_000e6, false);
        uint256 earnedAfterDeposit2 = vault.earned(alice);
        assertApproxEqAbs(earnedAfterDeposit2, earned1, 100, "rewards preserved after deposit(false)");

        // Second harvest and more time
        _simulateHarvest(0.5e8); // 0.475 WBTC net
        _skipTime(7 days);

        // Now alice has accumulated rewards from both periods
        uint256 totalEarned = vault.earned(alice);
        assertGt(totalEarned, earned1, "should have more rewards from second harvest");

        // Standalone claim gets everything
        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertApproxEqAbs(claimed, totalEarned, 100, "should claim all accumulated rewards");
        assertApproxEqAbs(wbtc.balanceOf(alice) - wbtcBefore, totalEarned, 100, "WBTC transferred");
        assertEq(vault.earned(alice), 0, "earned reset to 0");
    }

    // ========== EVENT VERIFICATION ==========

    function test_deposit_claimTrue_emitsRewardsClaimed() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);

        vm.prank(alice);
        vm.expectEmit(true, false, false, true);
        emit RewardStreaming.RewardsClaimed(alice, earnedBefore);
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vault.depositWithOpts(5_000e6, opts);
    }

    function test_deposit_claimFalse_noRewardsClaimedEvent() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        // When claimRewards=false, no RewardsClaimed event should fire
        vm.prank(alice);
        vm.recordLogs();
        IErnVaultV2.Options memory opts;
        opts.claimRewards = false;
        vault.depositWithOpts(5_000e6, opts);

        // Check that no RewardsClaimed event was emitted
        VmSafe.Log[] memory logs = vm.getRecordedLogs();
        bytes32 rewardsClaimedSig = keccak256("RewardsClaimed(address,uint256)");
        for (uint256 i; i < logs.length; ++i) {
            if (logs[i].topics.length == 0) continue;
            assertTrue(logs[i].topics[0] != rewardsClaimedSig, "RewardsClaimed should not be emitted");
        }
    }

    function test_withdraw_claimTrue_emitsRewardsClaimed() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);

        vm.prank(alice);
        vm.expectEmit(true, false, false, true);
        emit RewardStreaming.RewardsClaimed(alice, earnedBefore);
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vault.withdrawWithOpts(5_000e6, opts);
    }

    function test_withdraw_claimFalse_noRewardsClaimedEvent() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        vm.prank(alice);
        vm.recordLogs();
        IErnVaultV2.Options memory opts;
        opts.claimRewards = false;
        vault.withdrawWithOpts(5_000e6, opts);

        VmSafe.Log[] memory logs = vm.getRecordedLogs();
        bytes32 rewardsClaimedSig = keccak256("RewardsClaimed(address,uint256)");
        for (uint256 i; i < logs.length; ++i) {
            if (logs[i].topics.length == 0) continue;
            assertTrue(logs[i].topics[0] != rewardsClaimedSig, "RewardsClaimed should not be emitted");
        }
    }

    function test_redeem_claimTrue_emitsRewardsClaimed() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        uint256 shares = vault.balanceOf(alice);

        vm.prank(alice);
        vm.expectEmit(true, false, false, true);
        emit RewardStreaming.RewardsClaimed(alice, earnedBefore);
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vault.redeemWithOpts(shares, opts);
    }

    // ========== MULTI-USER SCENARIOS ==========

    function test_multiUser_claimFlagsIndependent() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);
        assertGt(aliceEarned, 0);
        assertGt(bobEarned, 0);

        // Alice claims with deposit, Bob doesn't
        uint256 aliceWbtcBefore = wbtc.balanceOf(alice);
        uint256 bobWbtcBefore = wbtc.balanceOf(bob);

        _depositWithOpts(alice, 1_000e6, true);
        _depositWithOpts(bob, 1_000e6, false);

        assertApproxEqAbs(wbtc.balanceOf(alice) - aliceWbtcBefore, aliceEarned, 100, "alice should claim");
        assertEq(wbtc.balanceOf(bob), bobWbtcBefore, "bob should not claim");
        assertEq(vault.earned(alice), 0, "alice earned reset");
        assertGt(vault.earned(bob), 0, "bob rewards preserved");
    }

    function test_claimRewards_afterRedeemAll_claimFalse() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        // Redeem all shares without claiming
        uint256 shares = vault.balanceOf(alice);
        _redeemWithOpts(alice, shares, false);
        assertEq(vault.balanceOf(alice), 0, "all shares redeemed");

        // Rewards are still claimable via standalone claimRewards()
        uint256 stillAccrued = vault.accruedRewards(alice);
        assertGt(stillAccrued, 0, "rewards preserved after full redeem");

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertEq(claimed, stillAccrued, "should claim all remaining rewards");
        assertEq(wbtc.balanceOf(alice) - wbtcBefore, stillAccrued, "WBTC transferred");
        assertEq(vault.accruedRewards(alice), 0, "rewards mapping zeroed");
    }

    // ========== EDGE CASES ==========

    function test_deposit_claimTrue_noAccruedRewards_noop() public {
        // Deposit with claim=true when there's nothing to claim (first deposit)
        uint256 wbtcBefore = wbtc.balanceOf(alice);
        _depositWithOpts(alice, 10_000e6, true);

        assertEq(wbtc.balanceOf(alice), wbtcBefore, "no transfer when nothing accrued");
    }

    function test_withdraw_claimTrue_noAccruedRewards_noop() public {
        _deposit(alice, 10_000e6);

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        _withdrawWithOpts(alice, 5_000e6, true);

        assertEq(wbtc.balanceOf(alice), wbtcBefore, "no transfer when nothing accrued");
    }
}

/// @title VaultAutoClaimFuzzTest
/// @notice Fuzz tests for auto-claim opt-in: total claimed never exceeds total earned.
contract VaultAutoClaimFuzzTest is BaseTest {
    function testFuzz_claimNeverExceedsEarned(
        uint256 depositAmount1,
        uint256 depositAmount2,
        uint256 harvestAmount,
        bool claimOnDeposit1,
        bool claimOnDeposit2,
        bool claimOnWithdraw
    ) public {
        // Bound inputs to reasonable ranges
        depositAmount1 = bound(depositAmount1, 1e6, 50_000e6);
        depositAmount2 = bound(depositAmount2, 1e6, 50_000e6);
        harvestAmount = bound(harvestAmount, 1e4, 10e8); // 0.0001 to 10 WBTC

        uint256 aliceWbtcStart = wbtc.balanceOf(alice);

        // Step 1: Initial deposit
        _depositWithOpts(alice, depositAmount1, claimOnDeposit1);

        // Step 2: Harvest and stream
        _simulateHarvest(harvestAmount);
        _skipTime(7 days);

        // Step 3: Second deposit (may or may not claim)
        _depositWithOpts(alice, depositAmount2, claimOnDeposit2);

        // Step 4: Partial withdraw (may or may not claim)
        uint256 withdrawAmount = vault.convertToAssets(vault.balanceOf(alice) / 2);
        if (withdrawAmount > 0) {
            _withdrawWithOpts(alice, withdrawAmount, claimOnWithdraw);
        }

        // Step 5: Final standalone claim
        vm.prank(alice);
        vault.claimRewards();

        uint256 totalClaimed = wbtc.balanceOf(alice) - aliceWbtcStart;

        // Net rewards streamed = harvestAmount - protocolFee
        uint256 protocolFee = harvestAmount * PROTOCOL_FEE_BPS / 10_000;
        uint256 totalStreamedRewards = harvestAmount - protocolFee;

        // Alice is the sole depositor, so she should earn all streamed rewards
        // Total claimed must never exceed total earned
        assertLe(totalClaimed, totalStreamedRewards + 100, "total claimed should never exceed total earned");
        // Should be approximately equal (within rounding tolerance)
        assertApproxEqAbs(totalClaimed, totalStreamedRewards, 1000, "should earn approximately all rewards");
    }

    function testFuzz_multiUserClaimSequences(
        uint256 aliceDeposit,
        uint256 bobDeposit,
        uint256 harvestAmount,
        bool aliceClaimsOnWithdraw,
        bool bobClaimsOnWithdraw
    ) public {
        aliceDeposit = bound(aliceDeposit, 1e6, 50_000e6);
        bobDeposit = bound(bobDeposit, 1e6, 50_000e6);
        harvestAmount = bound(harvestAmount, 1e4, 10e8);

        uint256 aliceWbtcStart = wbtc.balanceOf(alice);
        uint256 bobWbtcStart = wbtc.balanceOf(bob);

        // Both deposit
        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);

        // Harvest and stream
        _simulateHarvest(harvestAmount);
        _skipTime(7 days);

        // Both withdraw half with random claim flags
        uint256 aliceWithdraw = vault.convertToAssets(vault.balanceOf(alice) / 2);
        uint256 bobWithdraw = vault.convertToAssets(vault.balanceOf(bob) / 2);
        if (aliceWithdraw > 0) _withdrawWithOpts(alice, aliceWithdraw, aliceClaimsOnWithdraw);
        if (bobWithdraw > 0) _withdrawWithOpts(bob, bobWithdraw, bobClaimsOnWithdraw);

        // Both do standalone claim for any remaining
        vm.prank(alice);
        vault.claimRewards();
        vm.prank(bob);
        vault.claimRewards();

        uint256 totalClaimed = (wbtc.balanceOf(alice) - aliceWbtcStart) + (wbtc.balanceOf(bob) - bobWbtcStart);
        uint256 protocolFee = harvestAmount * PROTOCOL_FEE_BPS / 10_000;
        uint256 totalStreamedRewards = harvestAmount - protocolFee;

        // Total claimed by users must not exceed total streamed
        assertLe(totalClaimed, totalStreamedRewards + 100, "total claimed must not exceed total streamed");
        // All rewards should be accounted for (claimed + fee + still accruing to remaining shares)
        uint256 remainingEarned = vault.earned(alice) + vault.earned(bob);
        assertApproxEqAbs(
            totalClaimed + remainingEarned,
            totalStreamedRewards,
            1000,
            "claimed + remaining should equal total streamed"
        );
    }
}
