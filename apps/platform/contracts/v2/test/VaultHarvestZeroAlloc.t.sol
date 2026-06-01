// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";

/// @title VaultHarvestZeroAllocTest
/// @notice Tests that yield can be harvested from providers rebalanced to 0% allocation.
///         After rebalancing a provider to 0%, its `totalDeposited` is 0 but `totalAssets`
///         may be > 0 if yield accrued before the rebalance. The harvest flow should still
///         collect this stranded yield and stream it to depositors.
contract VaultHarvestZeroAllocTest is BaseTest {
    // ========== HELPERS ==========

    function _rebalance(uint256 a, uint256 b) internal {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = a;
        ratios[1] = b;
        vm.prank(owner);
        vault.rebalance(ratios);
    }

    function _harvestProvider(address provider) internal {
        address[] memory providers = new address[](1);
        providers[0] = provider;
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    function _harvestBoth() internal {
        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    function _simulateYieldOn(address provider, uint256 amount) internal {
        usdc.mint(provider, amount);
        if (provider == address(providerA)) {
            providerA.simulateYield(amount);
        } else if (provider == address(providerB)) {
            providerB.simulateYield(amount);
        } else {
            revert("unknown provider");
        }
    }

    // ========== CORE SCENARIO ==========

    /// @dev Full lifecycle: deposit → yield accrues → rebalance to 0% → harvest stranded yield → claim
    function test_harvestFromZeroAllocProvider_fullCycle() public {
        // 1. Alice deposits 10,000 USDC → 60% providerA, 40% providerB
        _deposit(alice, 10_000e6);
        assertEq(providerA.totalDeposited(), 6_000e6);
        assertEq(providerB.totalDeposited(), 4_000e6);

        // 2. Yield accrues on providerA (100 USDC)
        _simulateYieldOn(address(providerA), 100e6);
        assertEq(providerA.totalAssets(), 6_100e6);
        assertEq(providerA.totalDeposited(), 6_000e6);

        // 3. Rebalance providerA to 0% — pulls deposited capital but leaves yield
        _rebalance(0, 10_000);
        assertEq(providerA.totalDeposited(), 0, "providerA deposited should be 0 after rebalance");
        assertEq(providerA.totalAssets(), 100e6, "providerA should still hold yield");
        assertEq(providerB.totalDeposited(), 10_000e6, "providerB gets all capital");

        // 4. Harvest providerA — should collect stranded yield
        _harvestProvider(address(providerA));

        // 5. Verify provider is fully drained
        assertEq(providerA.totalAssets(), 0, "providerA should be empty after harvest");
        assertEq(providerA.totalDeposited(), 0, "providerA deposited still 0");

        // 6. Verify reward streaming started
        assertGt(vault.rewardRate(), 0, "reward stream should be active");
        assertGt(vault.periodFinish(), block.timestamp, "period should extend into future");

        // 7. Wait for full stream and claim
        _skipTime(7 days);
        uint256 earned = vault.earned(alice);
        // 100e6 yield * 95% (5% fee) = 95e6 net at 1:1 swap rate
        assertApproxEqAbs(earned, 95e6, 100, "alice should earn ~95e6 WBTC");

        vm.prank(alice);
        uint256 claimed = vault.claimRewards();
        assertEq(claimed, earned, "claimed should match earned");
        assertEq(wbtc.balanceOf(alice), earned, "WBTC balance should match");
    }

    // ========== STATE VERIFICATION ==========

    /// @dev Verify exact state transitions during rebalance to 0%
    function test_rebalanceToZero_stateTransitions() public {
        _deposit(alice, 10_000e6);
        _simulateYieldOn(address(providerA), 50e6);

        // Before rebalance
        assertEq(providerA.totalDeposited(), 6_000e6);
        assertEq(providerA.totalAssets(), 6_050e6);
        uint256 yieldBefore = providerA.totalAssets() - providerA.totalDeposited();
        assertEq(yieldBefore, 50e6);

        // Rebalance to 0%
        _rebalance(0, 10_000);

        // After rebalance — deposited is 0 but yield remains
        assertEq(providerA.totalDeposited(), 0);
        uint256 yieldAfter = providerA.totalAssets() - providerA.totalDeposited();
        assertEq(yieldAfter, yieldBefore, "yield should be unchanged by rebalance");
    }

    /// @dev Verify harvest clears both totalAssets and totalDeposited to 0
    function test_harvestZeroAlloc_clearsProviderState() public {
        _deposit(alice, 10_000e6);
        _simulateYieldOn(address(providerA), 200e6);
        _rebalance(0, 10_000);

        // Pre-harvest
        assertEq(providerA.totalDeposited(), 0);
        assertEq(providerA.totalAssets(), 200e6);

        _harvestProvider(address(providerA));

        // Post-harvest: both should be 0
        assertEq(providerA.totalDeposited(), 0);
        assertEq(providerA.totalAssets(), 0);
    }

    // ========== MULTI-PROVIDER SCENARIOS ==========

    /// @dev Harvest both providers when one has 0% allocation
    function test_harvestBothProviders_oneAtZeroAlloc() public {
        _deposit(alice, 10_000e6);

        // Yield on both providers
        _simulateYieldOn(address(providerA), 100e6);
        _simulateYieldOn(address(providerB), 50e6);

        // Rebalance providerA to 0%
        _rebalance(0, 10_000);

        // providerA: 0 deposited, 100e6 yield
        // providerB: 10,000e6 deposited + 50e6 yield
        assertEq(providerA.totalAssets(), 100e6);
        assertEq(providerB.totalAssets(), 10_050e6);

        // Harvest both in one call
        _harvestBoth();

        // Both should be cleaned up
        assertEq(providerA.totalAssets(), 0, "providerA drained");
        assertEq(providerB.totalAssets(), providerB.totalDeposited(), "providerB yield harvested");

        // Streaming 150e6 total yield * 95% = 142.5e6 net
        _skipTime(7 days);
        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 142_500_000, 1000, "total streamed rewards");
    }

    /// @dev Harvest only the 0%-allocated provider, leaving the other untouched
    function test_selectiveHarvest_onlyZeroAllocProvider() public {
        _deposit(alice, 10_000e6);

        _simulateYieldOn(address(providerA), 80e6);
        _simulateYieldOn(address(providerB), 40e6);

        _rebalance(0, 10_000);

        // Only harvest providerA (the 0% one)
        _harvestProvider(address(providerA));

        // providerA: fully drained
        assertEq(providerA.totalAssets(), 0);

        // providerB: yield untouched
        assertEq(providerB.totalAssets() - providerB.totalDeposited(), 40e6, "providerB yield intact");
    }

    // ========== REWARD STREAMING INTEGRATION ==========

    /// @dev Verify streaming from 0%-alloc harvest integrates with existing streams
    function test_harvestZeroAlloc_overlapsExistingStream() public {
        _deposit(alice, 10_000e6);

        // First harvest from providerB (normal)
        _simulateYieldOn(address(providerB), 100e6);
        _harvestProvider(address(providerB));
        uint256 rateAfterFirst = vault.rewardRate();
        assertGt(rateAfterFirst, 0);

        // 3 days pass (mid-stream)
        _skipTime(3 days);

        // Now yield on providerA, rebalance it to 0%, then harvest
        _simulateYieldOn(address(providerA), 200e6);
        _rebalance(0, 10_000);
        _harvestProvider(address(providerA));

        // Rate should increase (leftover + new rewards)
        uint256 rateAfterSecond = vault.rewardRate();
        assertGt(rateAfterSecond, rateAfterFirst, "rate should increase with new harvest");

        // Period finish should be extended
        assertGt(vault.periodFinish(), block.timestamp + 6 days, "period should be ~7 days from now");
    }

    /// @dev Multiple users earn correctly from 0%-alloc provider harvest
    function test_multiUser_earnsFromZeroAllocHarvest() public {
        _deposit(alice, 6_000e6);
        _deposit(bob, 4_000e6);

        // Yield accrues on providerA
        _simulateYieldOn(address(providerA), 100e6);

        // Rebalance to 0% and harvest
        _rebalance(0, 10_000);
        _harvestProvider(address(providerA));

        // Wait for full stream
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // Alice: 60% of shares, Bob: 40% of shares
        // Net rewards: 100e6 * 95% = 95e6
        assertApproxEqAbs(aliceEarned + bobEarned, 95e6, 1000, "total earned matches net rewards");
        assertApproxEqRel(aliceEarned, 57e6, 0.01e18, "alice earns ~60%");
        assertApproxEqRel(bobEarned, 38e6, 0.01e18, "bob earns ~40%");
    }

    // ========== EDGE CASES ==========

    /// @dev Harvest is a no-op when 0%-alloc provider has no yield
    function test_harvestZeroAlloc_noYield_returnsZero() public {
        _deposit(alice, 10_000e6);

        // Rebalance to 0% without any yield
        _rebalance(0, 10_000);

        assertEq(providerA.totalDeposited(), 0);
        assertEq(providerA.totalAssets(), 0);

        // No yield to harvest: should no-op
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        assertEq(providerA.totalAssets(), 0);
    }

    /// @dev Yield accrues AFTER rebalance to 0% (e.g. protocol distributes rewards late)
    function test_harvestZeroAlloc_yieldAccruesAfterRebalance() public {
        _deposit(alice, 10_000e6);

        // Rebalance to 0% first (no yield yet)
        _rebalance(0, 10_000);
        assertEq(providerA.totalAssets(), 0);

        // Now yield appears (e.g. late reward distribution from protocol)
        _simulateYieldOn(address(providerA), 75e6);
        assertEq(providerA.totalAssets(), 75e6);
        assertEq(providerA.totalDeposited(), 0);

        // Harvest should still work
        _harvestProvider(address(providerA));
        assertEq(providerA.totalAssets(), 0, "provider drained");

        _skipTime(7 days);
        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 71_250_000, 1000, "75e6 * 95% = 71.25e6");
    }

    /// @dev Rebalance back from 0% after harvesting — provider accepts new deposits
    function test_rebalanceBackFromZero_afterHarvest() public {
        _deposit(alice, 10_000e6);
        _simulateYieldOn(address(providerA), 50e6);

        // Rebalance to 0%, harvest, then rebalance back
        _rebalance(0, 10_000);
        _harvestProvider(address(providerA));

        // Now redistribute: 50/50
        _rebalance(5000, 5000);

        assertEq(providerA.totalDeposited(), 5_000e6, "providerA accepts deposits again");
        assertEq(providerB.totalDeposited(), 5_000e6, "providerB has 50%");
    }

    /// @dev Consecutive rebalance-harvest cycles on the same provider
    function test_consecutiveRebalanceHarvestCycles() public {
        _deposit(alice, 10_000e6);

        // Cycle 1: yield → rebalance to 0% → harvest
        _simulateYieldOn(address(providerA), 100e6);
        _rebalance(0, 10_000);
        _harvestProvider(address(providerA));
        assertEq(providerA.totalAssets(), 0);

        // Rebalance back to 60/40
        _rebalance(6000, 4000);
        assertEq(providerA.totalDeposited(), 6_000e6);

        // Cycle 2: more yield → rebalance to 0% again → harvest
        _simulateYieldOn(address(providerA), 200e6);
        _rebalance(0, 10_000);
        _harvestProvider(address(providerA));
        assertEq(providerA.totalAssets(), 0, "drained after second cycle");

        // Verify streaming accumulated from both harvests
        // 100e6 + 200e6 = 300e6 total yield, 95% net = 285e6
        _skipTime(7 days);
        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 285e6, 1000, "rewards from both cycles should be streaming");
    }

    /// @dev Vault totalAssets is conserved through rebalance-to-zero (yield invisible under min)
    function test_vaultTotalAssets_conservedThroughRebalanceToZero() public {
        _deposit(alice, 10_000e6);
        _simulateYieldOn(address(providerA), 100e6);

        // Under min(deposited, assets), yield is invisible — totalAssets = totalDeposited
        uint256 totalBefore = vault.totalAssets();
        assertEq(totalBefore, 10_000e6, "10k deposited (yield invisible under min)");

        _rebalance(0, 10_000);

        // After rebalance: providerA deposited=0 → min(0,100)=0, providerB deposited=10k → min(10k,10k)=10k
        uint256 totalAfter = vault.totalAssets();
        assertEq(totalAfter, totalBefore, "totalAssets unchanged by rebalance");
    }

    /// @dev Deposits/withdrawals work after provider zeroed and harvested
    function test_depositsAndWithdrawals_afterZeroAllocHarvest() public {
        _deposit(alice, 10_000e6);
        _simulateYieldOn(address(providerA), 50e6);

        _rebalance(0, 10_000);
        _harvestProvider(address(providerA));

        // Bob deposits — should all go to providerB (100% allocation)
        _deposit(bob, 5_000e6);
        assertEq(providerA.totalDeposited(), 0, "nothing goes to 0% provider");
        assertEq(providerB.totalDeposited(), 15_000e6, "all to providerB");

        // Alice withdraws — should pull from providerB
        _withdraw(alice, 5_000e6);
        assertEq(providerB.totalDeposited(), 10_000e6, "withdrawn from providerB");
    }

    // ========== FUZZ ==========

    /// @dev Fuzz: arbitrary yield amounts on 0%-alloc provider are harvestable
    function testFuzz_harvestZeroAlloc(uint256 depositAmount, uint256 yieldAmount) public {
        depositAmount = bound(depositAmount, 1e6, 50_000e6);
        yieldAmount = bound(yieldAmount, 1e3, 10_000e6);

        _deposit(alice, depositAmount);

        // Simulate yield on providerA
        _simulateYieldOn(address(providerA), yieldAmount);

        // Rebalance to 0%
        _rebalance(0, 10_000);

        // Verify yield is still present
        assertEq(providerA.totalDeposited(), 0);
        assertEq(providerA.totalAssets(), yieldAmount);

        // Harvest should succeed
        _harvestProvider(address(providerA));

        // Provider fully drained
        assertEq(providerA.totalAssets(), 0, "provider drained");
        assertEq(providerA.totalDeposited(), 0);

        // Streaming started
        assertGt(vault.rewardRate(), 0, "rewards streaming");
    }

    /// @dev Fuzz: yield on 0%-alloc provider distributes proportionally to holders
    function testFuzz_rewardDistribution_zeroAllocHarvest(uint256 aliceDeposit, uint256 bobDeposit, uint256 yieldAmount)
        public
    {
        aliceDeposit = bound(aliceDeposit, 1e6, 50_000e6);
        bobDeposit = bound(bobDeposit, 1e6, 50_000e6);
        yieldAmount = bound(yieldAmount, 1e6, 10_000e6);

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);

        _simulateYieldOn(address(providerA), yieldAmount);
        _rebalance(0, 10_000);
        _harvestProvider(address(providerA));

        // Wait for full stream
        _skipTime(7 days + 1);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);
        uint256 totalEarned = aliceEarned + bobEarned;

        // Net rewards: yieldAmount * 95% (at 1:1 swap rate, 5% fee)
        uint256 expectedNet = yieldAmount * 9500 / 10_000;
        assertApproxEqAbs(totalEarned, expectedNet, 100, "total earned ~= net rewards");

        // Proportional distribution
        uint256 aliceShare = vault.balanceOf(alice);
        uint256 totalShares = vault.totalSupply();
        uint256 expectedAlice = expectedNet * aliceShare / totalShares;
        assertApproxEqAbs(aliceEarned, expectedAlice, 100, "alice earns proportional share");
    }
}
