// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";

contract VaultHarvestTryCatchTest is BaseTest {
    /// @dev When one provider reverts, harvest should skip it and continue with others
    function test_harvest_skipsRevertingProvider() public {
        _deposit(alice, 10_000e6);

        // Yield in both providers
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);
        usdc.mint(address(providerB), 50e6);
        providerB.simulateYield(50e6);

        // Break providerA
        providerA.setBroken(true);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);

        // Should succeed — providerA is skipped, providerB is harvested
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // ProviderB should have been harvested (totalAssets == totalDeposited)
        assertEq(providerB.totalAssets(), providerB.totalDeposited(), "providerB should be harvested");

        // Rewards should be streaming from providerB's yield only (50e6 * 95% = 47.5e6)
        _skipTime(7 days);
        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 47_500_000, 1000, "should stream providerB yield only");
    }

    /// @dev When all providers revert, harvest should return with zero yield (no-op)
    function test_harvest_allProvidersBroken_noops() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);
        usdc.mint(address(providerB), 50e6);
        providerB.simulateYield(50e6);

        providerA.setBroken(true);
        providerB.setBroken(true);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);

        // Should succeed without reverting — totalYield == 0 triggers early return
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // No rewards streaming
        assertEq(vault.rewardRate(), 0);
    }

    /// @dev Healthy providers still work correctly after a broken one is skipped
    function test_harvest_brokenProviderDoesNotCorruptState() public {
        _deposit(alice, 10_000e6);

        // First harvest: both providers healthy
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);
        usdc.mint(address(providerB), 50e6);
        providerB.simulateYield(50e6);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        _skipTime(7 days);

        // Second harvest: providerA broken
        usdc.mint(address(providerB), 200e6);
        providerB.simulateYield(200e6);
        providerA.setBroken(true);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // providerB harvested correctly
        assertEq(providerB.totalAssets(), providerB.totalDeposited(), "providerB should be fully harvested");
    }
}
