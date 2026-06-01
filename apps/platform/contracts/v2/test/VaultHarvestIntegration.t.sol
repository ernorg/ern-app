// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "../src/interfaces/IErnVaultV2.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract VaultHarvestIntegrationTest is BaseTest {
    /// @dev Full cycle: deposit -> time passes -> harvest -> time passes -> claim
    function test_fullCycle_depositHarvestClaim() public {
        // Day 0: Alice deposits
        _deposit(alice, 10_000e6);

        // Day 1: Yield accrues in providerA
        _skipTime(1 days);
        usdc.mint(address(providerA), 50e6);
        providerA.simulateYield(50e6);

        // Harvest (50e6 USDC → 50e6 WBTC at 1:1, 5% fee = 2.5e6 fee, 47.5e6 streamed)
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // Day 8: Full stream completes
        _skipTime(7 days);

        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 47_500_000, 100, "alice should earn ~47.5e6 WBTC");

        // Claim
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();
        assertEq(claimed, earned);
        assertEq(wbtc.balanceOf(alice), earned);
    }

    /// @dev Daily harvests over 14 days: verify steady-state convergence
    function test_dailyHarvests_convergence() public {
        _deposit(alice, 10_000e6);
        uint256 dailyYield = 10e6; // 10 USDC per day

        uint256 prevRate;
        for (uint256 day; day < 14; day++) {
            // Skip 1 day
            _skipTime(1 days);

            // Accrue yield
            usdc.mint(address(providerA), dailyYield);
            providerA.simulateYield(dailyYield);

            // Harvest
            address[] memory providers = new address[](1);
            providers[0] = address(providerA);
            vm.prank(harvester);
            vault.harvest(providers, 1e18, address(swapRouter), "");

            uint256 currentRate = vault.rewardRate();
            if (day >= 7) {
                // After 7 daily harvests, rate should be stabilizing
                // The rate change should be getting smaller
                if (prevRate > 0) {
                    uint256 rateDiff = currentRate > prevRate ? currentRate - prevRate : prevRate - currentRate;
                    // Rate should not change by more than 30% after convergence
                    assertLt(rateDiff * 100 / prevRate, 30, "rate should be converging");
                }
            }
            prevRate = currentRate;
        }

        // After 14 days, stream is near-continuous
        assertGt(vault.earned(alice), 0, "alice should have earned rewards");
    }

    /// @dev Frontrunning scenario: Alice deposits, Bob deposits right before harvest, Bob withdraws after
    function test_frontrunning_bobEarnsNearZero() public {
        // Alice deposits early
        _deposit(alice, 10_000e6);

        // Time passes, yield accrues
        _skipTime(1 days);
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        // Bob deposits right before harvest (frontrun attempt)
        _deposit(bob, 10_000e6);

        // Harvest happens
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // Bob immediately withdraws
        uint256 bobEarned = vault.earned(bob);

        // Bob's earned should be near-zero (streaming spreads rewards over 7 days)
        assertLt(bobEarned, 100, "frontrunner should earn near-zero");

        // Wait for full period
        _skipTime(7 days);

        // Alice should get ~75% of rewards (she was alone for half, shared for half)
        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarnedLater = vault.earned(bob);

        // Under min(deposited, assets), frontrunning is neutral. Both deposited the same
        // amount at the same price, and both hold for the full reward period, so they
        // earn approximately equal rewards.
        assertApproxEqAbs(aliceEarned, bobEarnedLater, 1, "frontrun neutral: both earn equal rewards");
    }

    /// @dev Selective harvest: harvest only the provider with significant yield
    function test_selectiveHarvest_skipLowYieldProvider() public {
        _deposit(alice, 10_000e6);

        // ProviderA: significant yield
        usdc.mint(address(providerA), 500e6);
        providerA.simulateYield(500e6);

        // ProviderB: tiny yield (not worth gas)
        usdc.mint(address(providerB), 1e4); // 0.01 USDC
        providerB.simulateYield(1e4);

        // Only harvest providerA
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // ProviderA harvested
        assertEq(providerA.totalAssets(), providerA.totalDeposited());

        // ProviderB untouched — yield still there
        assertGt(providerB.totalAssets(), providerB.totalDeposited());
        assertEq(providerB.totalAssets() - providerB.totalDeposited(), 1e4);

        // Rewards are streaming from providerA's yield only
        _skipTime(7 days);
        uint256 earned = vault.earned(alice);
        // 500e6 yield * 95% (after fee) = 475e6 net reward
        assertApproxEqAbs(earned, 475e6, 1000, "only providerA yield should be streamed");
    }

    /// @dev Multiple users with deposits, withdrawals, and harvests interleaved
    function test_multiUserLifecycle() public {
        // Day 0: Alice deposits
        _deposit(alice, 10_000e6);

        // Day 1: Harvest
        _skipTime(1 days);
        _simulateHarvest(1e8);

        // Day 2: Bob deposits
        _skipTime(1 days);
        _deposit(bob, 10_000e6);

        // Day 4: Alice withdraws half
        _skipTime(2 days);
        uint256 aliceEarnedBeforeWithdraw = vault.earned(alice);
        assertGt(aliceEarnedBeforeWithdraw, 0);

        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vm.prank(alice);
        vault.withdrawWithOpts(5_000e6, opts);

        uint256 aliceWbtcAfterWithdraw = wbtc.balanceOf(alice);
        assertGt(aliceWbtcAfterWithdraw, 0, "alice should have claimed rewards on withdraw");

        // Day 8: Stream finishes, second harvest
        _skipTime(4 days);
        _simulateHarvest(1e8);

        // Day 15: Both claim
        _skipTime(7 days);

        vm.prank(alice);
        uint256 aliceClaim = vault.claimRewards();

        vm.prank(bob);
        uint256 bobClaim = vault.claimRewards();

        assertGt(aliceClaim, 0, "alice should have rewards from second stream");
        assertGt(bobClaim, 0, "bob should have rewards");
    }

    /// @dev Verify that harvest with zero yield no-ops at the Provider level
    function test_harvest_allProvidersZeroYield_noops() public {
        _deposit(alice, 10_000e6);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // No streaming should have started
        assertEq(vault.rewardRate(), 0);
        assertEq(vault.periodFinish(), 0);
    }
}
