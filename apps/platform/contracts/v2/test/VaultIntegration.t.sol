// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";

/// @title VaultIntegrationTest
/// @notice End-to-end integration tests covering full lifecycle, multi-user scenarios,
///         frontrunning resistance, overlapping harvests, rebalance, and emergency exits.
///         Ref: docs/contracts/sequences.md — examples 9, 10, 11
contract VaultIntegrationTest is BaseTest {
    address internal hodl;

    function setUp() public override {
        super.setUp();
        address[] memory providers = vault.getProviders();
        hodl = providers[providers.length - 1];
    }

    function _netReward(uint256 gross) internal pure returns (uint256) {
        uint256 fee = gross * PROTOCOL_FEE_BPS / 10_000;
        return gross - fee;
    }

    // ==========================================================================
    // SCENARIO 1: Basic deposit → harvest → stream → claim
    // Ref: sequences.md Example 9, Day 0-8
    // ==========================================================================

    function test_scenario1_basicDepositHarvestStreamClaim() public {
        // Day 0, 09:00 — Alice deposits 5000 USDC
        _deposit(alice, 5_000e6);
        assertEq(vault.totalSupply(), 5_000e12, "totalSupply after alice deposit");
        assertEq(providerA.totalAssets(), 3_000e6, "providerA: 60% of 5000");
        assertEq(providerB.totalAssets(), 2_000e6, "providerB: 40% of 5000");
        assertEq(vault.rewardRate(), 0, "no rewards streaming yet");

        // Day 0, 15:00 — Bob deposits 5000 USDC
        _skipTime(6 hours);
        _deposit(bob, 5_000e6);
        assertEq(vault.totalSupply(), 10_000e12, "totalSupply after bob deposit");
        assertEq(providerA.totalAssets(), 6_000e6, "providerA: 60% of 10000");
        assertEq(providerB.totalAssets(), 4_000e6, "providerB: 40% of 10000");

        // Day 1, 00:00 — Harvest #1: 100 USDC yield from providerA
        _skipTime(9 hours);
        uint256 yield1 = 100e6;
        _simulateHarvest(yield1);
        uint256 net1 = _netReward(yield1); // 95e6
        assertGt(vault.rewardRate(), 0, "streaming started");

        // Day 8 — Full stream completes
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // Both had equal shares for the full stream period
        // Alice was in for 6h extra before Bob, but reward streaming started at Day 1
        // During the 7-day stream period, both had 5000 shares each → 50/50 split
        assertApproxEqAbs(aliceEarned + bobEarned, net1, 200, "total rewards conserved");
        assertApproxEqRel(aliceEarned, bobEarned, 0.01e18, "equal shares earn equal rewards");

        // Both claim
        vm.prank(alice);
        uint256 aliceClaimed = vault.claimRewards();
        vm.prank(bob);
        uint256 bobClaimed = vault.claimRewards();

        assertEq(aliceClaimed, aliceEarned, "alice claim matches earned");
        assertEq(bobClaimed, bobEarned, "bob claim matches earned");
        assertEq(vault.earned(alice), 0, "alice earned reset");
        assertEq(vault.earned(bob), 0, "bob earned reset");
    }

    // ==========================================================================
    // SCENARIO 2: Frontrunning attempt — deposit before harvest, immediate withdraw
    // Ref: sequences.md Example 10
    // ==========================================================================

    function test_scenario2_frontrunningAttemptFails() public {
        // Day 0 — Alice deposits 1000 USDC
        _deposit(alice, 1_000e6);

        // 24 hours of yield accrues
        _skipTime(1 days);
        uint256 yield = 50e6;
        usdc.mint(address(providerA), yield);
        providerA.simulateYield(yield);

        // Bob deposits 1000 USDC right before harvest (frontrun attempt)
        _deposit(bob, 1_000e6);

        // Harvest happens immediately
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        uint256 net = _netReward(yield);

        // Bob immediately withdraws via redeem (all shares)
        uint256 bobEarnedImmediately = vault.earned(bob);
        assertLt(bobEarnedImmediately, 100, "frontrunner earns near-zero immediately");

        uint256 bobShares = vault.balanceOf(bob);
        uint256 bobAssets = _redeem(bob, bobShares);
        // Bob deposited when share price was inflated by unrealized yield in providerA.
        // After harvest, yield leaves the providers (sent to router → WBTC), so share price
        // drops back. Bob's shares are now worth less USDC than he paid. In production,
        // yield-to-TVL ratio is tiny, making this effect negligible.
        assertGt(bobAssets, 900e6, "bob gets back most of principal");
        assertLe(bobAssets, 1_000e6, "bob does not profit on principal");

        // Bob claims whatever tiny reward he accrued
        vm.prank(bob);
        uint256 bobClaimed = vault.claimRewards();
        assertLt(bobClaimed, 100, "bob's total claim is negligible");

        // Wait for full stream to complete
        _skipTime(7 days);

        // Alice gets essentially all the rewards
        uint256 aliceEarned = vault.earned(alice);
        assertApproxEqAbs(aliceEarned, net - bobClaimed, 200, "alice gets nearly all rewards");
        assertGt(aliceEarned, net * 99 / 100, "alice gets >99% of net rewards");
    }

    // ==========================================================================
    // SCENARIO 3: Mid-stream withdrawal — fair proportional distribution
    // Ref: sequences.md Example 9, Day 3-7
    // ==========================================================================

    function test_scenario3_midStreamWithdrawal_fairDistribution() public {
        // Setup: Alice and Bob each deposit 5000 USDC
        _deposit(alice, 5_000e6);
        _deposit(bob, 5_000e6);

        // Harvest 100 USDC yield
        _simulateHarvest(100e6);
        uint256 net = _netReward(100e6); // 95e6

        // Day 3.5 — Midway through stream, Alice withdraws 2500 USDC (half her position)
        _skipTime(3.5 days);

        uint256 aliceEarnedAtMid = vault.earned(alice);
        uint256 bobEarnedAtMid = vault.earned(bob);

        // At midpoint, equal shares → equal earnings
        assertApproxEqRel(aliceEarnedAtMid, bobEarnedAtMid, 0.01e18, "equal earnings at midpoint");

        // Alice withdraws half with claim
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vm.prank(alice);
        vault.withdrawWithOpts(2_500e6, opts);

        uint256 aliceWbtcAfterWithdraw = wbtc.balanceOf(alice);
        assertApproxEqAbs(aliceWbtcAfterWithdraw, aliceEarnedAtMid, 100, "alice claimed mid-stream rewards");

        // Day 7 — Stream completes
        _skipTime(3.5 days);

        uint256 aliceFinalEarned = vault.earned(alice);
        uint256 bobFinalEarned = vault.earned(bob);

        // Second half: Alice has 2500 shares, Bob has 5000 shares → 1:2 ratio
        // Alice gets 1/3 of second half, Bob gets 2/3
        uint256 secondHalfTotal = aliceFinalEarned + bobFinalEarned - bobEarnedAtMid;
        assertApproxEqRel(
            bobFinalEarned - bobEarnedAtMid, secondHalfTotal * 2 / 3, 0.02e18, "bob gets 2/3 of second half"
        );

        // Total rewards conserved
        uint256 totalDistributed = aliceWbtcAfterWithdraw + aliceFinalEarned + bobFinalEarned;
        assertApproxEqAbs(totalDistributed, net, 500, "total rewards conserved");
    }

    // ==========================================================================
    // SCENARIO 4: Overlapping harvests — steady-state convergence
    // Ref: sequences.md Example 11
    // ==========================================================================

    function test_scenario4_overlappingHarvests_convergence() public {
        _deposit(alice, 10_000e6);
        uint256 dailyYield = 10e6; // 10 USDC/day

        uint256[] memory rates = new uint256[](14);

        for (uint256 day; day < 14; day++) {
            _skipTime(1 days);
            _simulateHarvest(dailyYield);
            rates[day] = vault.rewardRate();
        }

        // After 7+ days of daily harvests, the rate should stabilize
        // Check that the rate changes between days 10-13 are smaller than between days 1-4
        uint256 earlyVolatility;
        uint256 lateVolatility;

        for (uint256 i = 1; i < 4; i++) {
            earlyVolatility += rates[i] > rates[i - 1] ? rates[i] - rates[i - 1] : rates[i - 1] - rates[i];
        }
        for (uint256 i = 11; i < 14; i++) {
            lateVolatility += rates[i] > rates[i - 1] ? rates[i] - rates[i - 1] : rates[i - 1] - rates[i];
        }

        assertLt(lateVolatility, earlyVolatility, "rate volatility decreases over time (convergence)");

        // Verify that rate is meaningful after convergence
        assertGt(rates[13], 0, "rate is non-zero after convergence");

        // Let the final stream complete (7 days after last harvest)
        _skipTime(7 days);
        uint256 earned = vault.earned(alice);

        // Total harvested: 14 * 10e6 = 140e6, net after fee = 133e6
        // After waiting a full rewardDuration past the last harvest, all rewards should
        // have fully vested. Allow small rounding tolerance.
        assertApproxEqAbs(earned, _netReward(140e6), 2000, "all rewards fully vested after final stream");
    }

    // ==========================================================================
    // SCENARIO 5: Multi-user lifecycle — Alice, Bob, Charlie with staggered actions
    // Ref: sequences.md Example 9 (full)
    // ==========================================================================

    function test_scenario5_multiUserLifecycle() public {
        // Day 0, 09:00 — Alice deposits 5000 USDC
        _deposit(alice, 5_000e6);

        // Day 0, 15:00 — Bob deposits 5000 USDC
        _skipTime(6 hours);
        _deposit(bob, 5_000e6);

        // Day 1, 00:00 — Harvest #1
        _skipTime(9 hours);
        _simulateHarvest(50e6);
        uint256 net1 = _netReward(50e6); // 47.5e6

        // Day 2, 00:00 — Harvest #2 (overlapping)
        _skipTime(1 days);
        _simulateHarvest(50e6);
        uint256 net2 = _netReward(50e6);

        // Day 2, 12:00 — Charlie deposits 10000 USDC
        _skipTime(12 hours);
        uint256 charlieEarnedBefore = vault.earned(charlie);
        assertEq(charlieEarnedBefore, 0, "charlie has no rewards before deposit");
        _deposit(charlie, 10_000e6);

        // totalSupply: 20,000 shares. Alice: 5k, Bob: 5k, Charlie: 10k
        assertEq(vault.totalSupply(), 20_000e12, "total supply after charlie");

        // Day 3, 12:00 — Alice withdraws 2500 USDC with claim
        _skipTime(1 days);
        uint256 aliceEarnedBeforeWithdraw = vault.earned(alice);
        assertGt(aliceEarnedBeforeWithdraw, 0, "alice has earned rewards");

        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vm.prank(alice);
        vault.withdrawWithOpts(2_500e6, opts);

        uint256 aliceWbtcAfterFirstClaim = wbtc.balanceOf(alice);
        assertGt(aliceWbtcAfterFirstClaim, 0, "alice claimed WBTC on withdraw");

        // Day 4 — Asset manager sets targets to 50/50
        _skipTime(12 hours);
        uint256[] memory newRatios = new uint256[](2);
        newRatios[0] = 5000;
        newRatios[1] = 5000;

        // Rewards unaffected by target change
        uint256 aliceBeforeTargetChange = vault.earned(alice);
        assertGt(aliceBeforeTargetChange, 0, "alice has accrued rewards before target change");

        vm.prank(owner);
        vault.setRebalanceTargets(newRatios);

        uint256 aliceAfterTargetChange = vault.earned(alice);
        assertEq(aliceAfterTargetChange, aliceBeforeTargetChange, "alice rewards unchanged by target change");

        // Day 5 — Asset manager moves funds
        _skipTime(1 days);
        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 0, toIndex: 1, amount: 500e6});
        vm.prank(owner);
        vault.moveFunds(movements);

        // Day 7 — Bob claims
        _skipTime(2 days);
        vm.prank(bob);
        uint256 bobClaim = vault.claimRewards();
        assertGt(bobClaim, 0, "bob claimed rewards");

        // Day 10 — All remaining users claim (Bob claims again for post-Day-7 accrual)
        _skipTime(3 days);
        vm.prank(alice);
        uint256 aliceFinalClaim = vault.claimRewards();
        vm.prank(bob);
        uint256 bobFinalClaim = vault.claimRewards();
        vm.prank(charlie);
        uint256 charlieClaim = vault.claimRewards();

        // Validate: everyone earned, proportional to shares * time
        uint256 totalDistributed = aliceWbtcAfterFirstClaim + aliceFinalClaim + bobClaim + bobFinalClaim + charlieClaim;
        assertGt(totalDistributed, 0, "total distributed > 0");

        // Charlie deposited later and with more shares (10k) → should earn more than Bob in later period
        // but less than combined Alice + Bob who were in from the start
        assertGt(charlieClaim, 0, "charlie earned rewards");

        // Alice and Bob were in from Day 0, Charlie from Day 2.5
        // Alice withdrew half at Day 3.5
        // Bob had full 5k throughout → bob should earn meaningfully
        assertGt(bobClaim + bobFinalClaim, 0, "bob earned rewards across both claims");
    }

    // ==========================================================================
    // SCENARIO 6: Rebalance under normal conditions
    // ==========================================================================

    function test_scenario6_rebalanceUnderNormalConditions() public {
        // Multiple users deposit
        _deposit(alice, 10_000e6);
        _deposit(bob, 5_000e6);

        uint256 totalDeposited = 15_000e6;
        assertEq(providerA.totalDeposited(), totalDeposited * 6000 / 10_000, "providerA: 60%");
        assertEq(providerB.totalDeposited(), totalDeposited * 4000 / 10_000, "providerB: 40%");

        // Start reward stream
        _simulateHarvest(150e6);
        _skipTime(2 days);

        // Snapshot rewards before rebalance
        uint256 aliceEarnedBefore = vault.earned(alice);
        uint256 bobEarnedBefore = vault.earned(bob);
        uint256 totalAssetsBefore = vault.totalAssets();
        uint256 totalSupplyBefore = vault.totalSupply();

        // Asset manager rebalances to 50/50
        uint256[] memory newRatios = new uint256[](2);
        newRatios[0] = 5000;
        newRatios[1] = 5000;
        vm.prank(owner);
        vault.rebalance(newRatios);

        // Invariants: totalAssets, totalSupply, and earned rewards unchanged
        assertEq(vault.totalAssets(), totalAssetsBefore, "totalAssets preserved");
        assertEq(vault.totalSupply(), totalSupplyBefore, "totalSupply preserved");
        assertEq(vault.earned(alice), aliceEarnedBefore, "alice rewards unchanged");
        assertEq(vault.earned(bob), bobEarnedBefore, "bob rewards unchanged");

        // New allocation matches targets
        assertEq(providerA.totalDeposited(), totalDeposited * 5000 / 10_000, "providerA: 50%");
        assertEq(providerB.totalDeposited(), totalDeposited * 5000 / 10_000, "providerB: 50%");

        // New deposits follow new ratios
        _deposit(charlie, 10_000e6);
        assertEq(
            providerA.totalDeposited(), totalDeposited * 5000 / 10_000 + 5_000e6, "new deposit to providerA at 50%"
        );
        assertEq(
            providerB.totalDeposited(), totalDeposited * 5000 / 10_000 + 5_000e6, "new deposit to providerB at 50%"
        );

        // Withdrawals work after rebalance
        _skipTime(5 days);
        uint256 aliceAssets = _redeem(alice, vault.balanceOf(alice));
        assertApproxEqAbs(aliceAssets, 10_000e6, 2, "alice can withdraw full deposit");

        // Rewards are still claimable after rebalance + withdrawal
        vm.prank(bob);
        uint256 bobRewards = vault.claimRewards();
        assertGt(bobRewards, 0, "bob can claim rewards after rebalance");
    }

    // ==========================================================================
    // SCENARIO 7: Emergency exit with partial recovery + pro-rata loss
    // ==========================================================================

    function test_scenario7_emergencyExit_partialRecovery_proRataLoss() public {
        // 3 users deposit: Alice 5000, Bob 3000, Charlie 2000
        _deposit(alice, 5_000e6);
        _deposit(bob, 3_000e6);
        _deposit(charlie, 2_000e6);

        // Total: 10,000 USDC. providerA: 6000 (60%), providerB: 4000 (40%)
        assertEq(vault.totalAssets(), 10_000e6, "total assets");

        // Start reward stream
        _simulateHarvest(100e6);
        _skipTime(3 days);

        // ProviderA is exploited — 50% of its assets lost
        providerA.simulateLoss(3_000e6);

        // Emergency exit providerA
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // After exit: providerA drained, hodl has recovered 3000, providerB has 4000
        assertEq(providerA.totalAssets(), 0, "providerA drained");
        assertEq(IProvider(hodl).totalAssets(), 3_000e6, "hodl has recovered funds");
        assertEq(providerB.totalAssets(), 4_000e6, "providerB unchanged");
        assertEq(vault.totalAssets(), 7_000e6, "totalAssets reflects 30% loss");

        // Share price dropped — everyone takes the same haircut
        uint256 aliceRedeemable = vault.previewRedeem(vault.balanceOf(alice));
        uint256 bobRedeemable = vault.previewRedeem(vault.balanceOf(bob));
        uint256 charlieRedeemable = vault.previewRedeem(vault.balanceOf(charlie));

        // Each user gets 70% of their deposit (30% loss, socialized pro-rata)
        assertApproxEqAbs(aliceRedeemable, 3_500e6, 2, "alice: 70% of 5000");
        assertApproxEqAbs(bobRedeemable, 2_100e6, 2, "bob: 70% of 3000");
        assertApproxEqAbs(charlieRedeemable, 1_400e6, 2, "charlie: 70% of 2000");

        // All users can withdraw — no first-mover advantage
        uint256 aliceOut = _redeem(alice, vault.balanceOf(alice));
        uint256 bobOut = _redeem(bob, vault.balanceOf(bob));
        uint256 charlieOut = _redeem(charlie, vault.balanceOf(charlie));

        assertApproxEqAbs(aliceOut + bobOut + charlieOut, 7_000e6, 3, "total withdrawals = remaining assets");

        // Rewards earned before the exit are still claimable
        // (they were already accrued in WBTC, independent of USDC loss)
        vm.prank(alice);
        uint256 aliceRewards = vault.claimRewards();
        vm.prank(bob);
        uint256 bobRewards = vault.claimRewards();
        vm.prank(charlie);
        uint256 charlieRewards = vault.claimRewards();

        uint256 totalRewardsClaimed = aliceRewards + bobRewards + charlieRewards;
        assertGt(totalRewardsClaimed, 0, "rewards from before exit are claimable");

        // Vault is empty
        assertEq(vault.totalSupply(), 0, "no shares left");
        assertApproxEqAbs(vault.totalAssets(), 0, 3, "vault drained");
    }

    // ==========================================================================
    // SCENARIO 8: Full lifecycle with harvest → rebalance → emergency in sequence
    // ==========================================================================

    function test_scenario8_fullLifecycle_harvestRebalanceEmergency() public {
        // Phase 1: Deposits
        _deposit(alice, 20_000e6);
        _deposit(bob, 10_000e6);
        // providerA: 18,000 (60%), providerB: 12,000 (40%)

        // Phase 2: Multiple harvests over several days
        _skipTime(1 days);
        _simulateHarvest(200e6);
        _skipTime(1 days);
        _simulateHarvest(200e6);

        // Phase 3: Charlie enters mid-stream
        _skipTime(12 hours);
        _deposit(charlie, 15_000e6);

        // Phase 4: Rebalance to 50/50
        _skipTime(12 hours);
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;
        vm.prank(owner);
        vault.rebalance(ratios);

        uint256 totalAfterRebalance = vault.totalAssets();
        assertEq(totalAfterRebalance, 45_000e6, "totalAssets preserved after rebalance");

        // Phase 5: More harvests after rebalance
        _skipTime(1 days);
        _simulateHarvest(300e6);

        // Phase 6: ProviderB exploit — 20% loss
        _skipTime(2 days);
        uint256 providerBAssets = providerB.totalDeposited();
        uint256 lossAmount = providerBAssets * 2000 / 10_000; // 20% loss
        providerB.simulateLoss(lossAmount);

        // Pause then exit
        vm.startPrank(owner);
        vault.pauseProvider(address(providerB));

        // While paused, verify deposits still work (route to providerA + hodl)
        vm.stopPrank();
        usdc.mint(alice, 5_000e6);
        vm.prank(alice);
        usdc.approve(address(vault), type(uint256).max);
        _deposit(alice, 5_000e6);

        // Now exit providerB
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerB));

        // Phase 7: All users withdraw
        _skipTime(7 days); // let remaining streams finish

        // Claim rewards
        vm.prank(alice);
        uint256 aliceRewards = vault.claimRewards();
        vm.prank(bob);
        uint256 bobRewards = vault.claimRewards();
        vm.prank(charlie);
        uint256 charlieRewards = vault.claimRewards();

        assertGt(aliceRewards + bobRewards + charlieRewards, 0, "rewards distributed");

        // Redeem all
        _redeem(alice, vault.balanceOf(alice));
        _redeem(bob, vault.balanceOf(bob));
        _redeem(charlie, vault.balanceOf(charlie));

        assertEq(vault.totalSupply(), 0, "all shares redeemed");
        assertApproxEqAbs(vault.totalAssets(), 0, 3, "vault empty");
    }

    // ==========================================================================
    // SCENARIO 9: Deposit → harvest → transfer shares → claim
    // Verifies reward accounting follows share transfers
    // ==========================================================================

    function test_scenario9_shareTransfer_rewardsFollowOwnership() public {
        _deposit(alice, 10_000e6);

        // Harvest and let half the stream elapse
        _simulateHarvest(100e6);
        uint256 net = _netReward(100e6);
        _skipTime(3.5 days);

        uint256 aliceEarnedBeforeTransfer = vault.earned(alice);

        // Alice transfers half her shares to Bob
        uint256 halfShares = vault.balanceOf(alice) / 2;
        vm.prank(alice);
        vault.transfer(bob, halfShares);

        // Let remaining 3.5 days pass
        _skipTime(3.5 days);

        uint256 aliceFinal = vault.earned(alice);
        uint256 bobFinal = vault.earned(bob);

        // Alice earned full rewards for first half, half rewards for second half
        // Bob earned nothing for first half, half rewards for second half
        assertGt(aliceFinal, bobFinal, "alice earned more (was in longer)");
        assertGt(bobFinal, 0, "bob earned from transferred shares");

        // Total conserved
        assertApproxEqAbs(aliceFinal + bobFinal, net, 500, "total rewards conserved after transfer");
    }

    // ==========================================================================
    // SCENARIO 10: Multiple users with overlapping harvests and staggered exits
    // ==========================================================================

    function test_scenario10_staggeredExits_overlappingHarvests() public {
        // Day 0: All three deposit
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _deposit(charlie, 10_000e6);

        // Day 1: First harvest
        _skipTime(1 days);
        _simulateHarvest(150e6);

        // Day 3: Alice exits completely
        _skipTime(2 days);
        uint256 aliceEarnedBeforeExit = vault.earned(alice);
        _redeemWithOpts(alice, vault.balanceOf(alice), true);
        uint256 aliceWbtc = wbtc.balanceOf(alice);
        assertApproxEqAbs(aliceWbtc, aliceEarnedBeforeExit, 100, "alice claimed on exit");

        // Day 4: Second harvest (only Bob and Charlie in vault)
        _skipTime(1 days);
        _simulateHarvest(150e6);

        // Day 6: Bob exits
        _skipTime(2 days);
        _redeemWithOpts(bob, vault.balanceOf(bob), true);
        uint256 bobWbtc = wbtc.balanceOf(bob);
        assertGt(bobWbtc, aliceWbtc, "bob earned more (was in for both harvests)");

        // Day 14: Charlie exits (sole survivor)
        _skipTime(8 days);
        _redeemWithOpts(charlie, vault.balanceOf(charlie), true);
        uint256 charlieWbtc = wbtc.balanceOf(charlie);
        assertGt(charlieWbtc, bobWbtc, "charlie earned most (was in longest)");

        // Conservation: total WBTC distributed ≤ total net harvested
        uint256 totalNet = _netReward(150e6) + _netReward(150e6);
        assertLe(aliceWbtc + bobWbtc + charlieWbtc, totalNet + 500, "total not exceeding harvested");
    }

    // ==========================================================================
    // SCENARIO 11: Emergency exit during active stream, then new deposits resume
    // ==========================================================================

    function test_scenario11_emergencyExitDuringStream_newDepositsResume() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);

        // Start stream
        _simulateHarvest(200e6);
        _skipTime(2 days);

        // Emergency exit providerA (full recovery)
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Rewards should still be streaming (they're in WBTC, not affected by USDC movements)
        uint256 rateDuring = vault.rewardRate();
        assertGt(rateDuring, 0, "reward stream continues after emergency exit");

        // New user deposits after emergency
        _deposit(charlie, 10_000e6);

        // Charlie's deposit goes to remaining active providers (providerB + hodl)
        assertEq(providerA.totalAssets(), 0, "exited provider empty");
        assertGt(IProvider(hodl).totalAssets(), 0, "hodl received funds");

        // Stream finishes
        _skipTime(7 days);

        // All three can claim rewards
        vm.prank(alice);
        uint256 aliceR = vault.claimRewards();
        vm.prank(bob);
        uint256 bobR = vault.claimRewards();
        vm.prank(charlie);
        uint256 charlieR = vault.claimRewards();

        assertGt(aliceR, 0, "alice earned rewards");
        assertGt(bobR, 0, "bob earned rewards");
        assertGt(charlieR, 0, "charlie earned rewards after emergency");

        // Alice and Bob should earn more than Charlie (they were in from the start)
        assertGt(aliceR, charlieR, "alice earned more than charlie");
    }

    // ==========================================================================
    // SCENARIO 12: Rebalance with moveFunds (surgical) between harvests
    // ==========================================================================

    function test_scenario12_moveFunds_betweenHarvests() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        // First harvest
        _simulateHarvest(100e6);
        _skipTime(1 days);

        // Asset manager changes targets to 50/50 (soft steer)
        uint256[] memory newRatios = new uint256[](2);
        newRatios[0] = 5000;
        newRatios[1] = 5000;
        vm.prank(owner);
        vault.setRebalanceTargets(newRatios);

        // Move funds surgically
        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 0, toIndex: 1, amount: 1_000e6});
        vm.prank(owner);
        vault.moveFunds(movements);

        assertEq(providerA.totalDeposited(), 5_000e6, "providerA at target");
        assertEq(providerB.totalDeposited(), 5_000e6, "providerB at target");

        // Second harvest (from providerA and providerB)
        _skipTime(1 days);
        usdc.mint(address(providerA), 50e6);
        providerA.simulateYield(50e6);
        usdc.mint(address(providerB), 30e6);
        providerB.simulateYield(30e6);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // Stream continues — both harvests contribute
        _skipTime(7 days);
        uint256 earned = vault.earned(alice);
        uint256 totalNet = _netReward(100e6) + _netReward(80e6);
        assertApproxEqAbs(earned, totalNet, 1000, "alice earns from both harvests");
    }

    // ==========================================================================
    // FUZZ: Conservation property across complex multi-user scenario
    // ==========================================================================

    function testFuzz_conservation_multiUser(
        uint256 aliceDeposit,
        uint256 bobDeposit,
        uint256 charlieDeposit,
        uint256 harvestAmount,
        uint256 aliceWithdrawTime,
        uint256 bobWithdrawTime
    ) public {
        aliceDeposit = bound(aliceDeposit, 100e6, INITIAL_BALANCE);
        bobDeposit = bound(bobDeposit, 100e6, INITIAL_BALANCE);
        charlieDeposit = bound(charlieDeposit, 100e6, INITIAL_BALANCE);
        harvestAmount = bound(harvestAmount, 1e4, 10e8);
        aliceWithdrawTime = bound(aliceWithdrawTime, 0, 7 days);
        bobWithdrawTime = bound(bobWithdrawTime, 0, 7 days);

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);
        _deposit(charlie, charlieDeposit);

        _simulateHarvest(harvestAmount);
        uint256 net = _netReward(harvestAmount);

        // Alice withdraws at some point
        _skipTime(aliceWithdrawTime);
        uint256 aliceAssets = vault.convertToAssets(vault.balanceOf(alice));
        if (aliceAssets > 0) {
            _withdraw(alice, aliceAssets);
        }

        // Bob withdraws at some point (potentially later)
        if (bobWithdrawTime > aliceWithdrawTime) {
            _skipTime(bobWithdrawTime - aliceWithdrawTime);
        }
        uint256 bobAssets = vault.convertToAssets(vault.balanceOf(bob));
        if (bobAssets > 0) {
            _withdraw(bob, bobAssets);
        }

        // Wait for stream to finish
        _skipTime(7 days);

        // Total earned must not exceed net rewards
        uint256 totalEarned = vault.earned(alice) + vault.earned(bob) + vault.earned(charlie);
        assertLe(totalEarned, net, "total earned <= net rewards");
    }

    // ==========================================================================
    // FUZZ: Emergency exit + pro-rata loss
    // ==========================================================================

    function testFuzz_emergencyExit_proRataLoss(uint256 aliceDeposit, uint256 bobDeposit, uint256 lossBps) public {
        aliceDeposit = bound(aliceDeposit, 100e6, INITIAL_BALANCE / 2);
        bobDeposit = bound(bobDeposit, 100e6, INITIAL_BALANCE / 2);
        lossBps = bound(lossBps, 0, 10_000);

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);

        uint256 totalDeposited = aliceDeposit + bobDeposit;
        uint256 providerAAssets = providerA.totalAssets();
        uint256 lossAmount = providerAAssets * lossBps / 10_000;

        if (lossAmount > 0) {
            providerA.simulateLoss(lossAmount);
        }

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        uint256 expectedTotal = totalDeposited - lossAmount;
        assertApproxEqAbs(vault.totalAssets(), expectedTotal, 2, "totalAssets reflects loss");

        // Both users can redeem, and no one gets more than their fair share
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 bobShares = vault.balanceOf(bob);

        if (aliceShares > 0) {
            uint256 aliceOut = _redeem(alice, aliceShares);
            uint256 expectedAlice = expectedTotal * aliceDeposit / totalDeposited;
            assertApproxEqAbs(aliceOut, expectedAlice, 2, "alice pro-rata");
        }

        if (bobShares > 0) {
            uint256 bobOut = _redeem(bob, bobShares);
            uint256 expectedBob = expectedTotal * bobDeposit / totalDeposited;
            assertApproxEqAbs(bobOut, expectedBob, 2, "bob pro-rata");
        }

        // Vault is empty
        assertEq(vault.totalSupply(), 0, "no shares left");
        assertApproxEqAbs(vault.totalAssets(), 0, 2, "vault drained");
    }
}
