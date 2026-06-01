// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract VaultHarvestFuzzTest is BaseTest {
    /// @dev Fuzz harvest amounts and timing: rewardRate * remaining <= rewardToken.balanceOf(vault)
    function testFuzz_harvestSolvency(uint256 yieldAmount, uint256 elapsed) public {
        yieldAmount = bound(yieldAmount, 1e4, 1e15); // 0.01 USDC to 1B USDC
        elapsed = bound(elapsed, 0, 14 days);

        _deposit(alice, 10_000e6);
        _simulateHarvest(yieldAmount);

        _skipTime(elapsed);

        // Vault must always have enough reward tokens to cover streaming
        uint256 vaultRewardBalance = wbtc.balanceOf(address(vault));
        uint256 totalOwed = vault.earned(alice);
        assertGe(vaultRewardBalance, totalOwed, "vault should have enough rewards to pay earned");
    }

    /// @dev Fuzz sequences of harvests at random intervals: streaming math remains consistent
    function testFuzz_multiHarvestConsistency(uint256 yield1, uint256 yield2, uint256 gap) public {
        yield1 = bound(yield1, 1e4, 1e12);
        yield2 = bound(yield2, 1e4, 1e12);
        gap = bound(gap, 1, 14 days);

        _deposit(alice, 10_000e6);
        _simulateHarvest(yield1);
        _skipTime(gap);
        _simulateHarvest(yield2);

        // Wait for full stream to complete
        _skipTime(7 days);

        uint256 earned = vault.earned(alice);
        uint256 vaultBalance = wbtc.balanceOf(address(vault));
        assertGe(vaultBalance, earned, "vault solvency after multiple harvests");

        // Claim and verify
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();
        assertEq(claimed, earned, "claim should equal earned");
    }

    /// @dev Fuzz subset selection: harvesting different provider subsets produces correct totals
    function testFuzz_subsetHarvest(uint256 yieldA, uint256 yieldB, bool harvestA, bool harvestB) public {
        yieldA = bound(yieldA, 0, 1e12);
        yieldB = bound(yieldB, 0, 1e12);
        // At least one provider must be harvested
        vm.assume(harvestA || harvestB);

        _deposit(alice, 10_000e6);

        // Add yield to providers
        if (yieldA > 0) {
            usdc.mint(address(providerA), yieldA);
            providerA.simulateYield(yieldA);
        }
        if (yieldB > 0) {
            usdc.mint(address(providerB), yieldB);
            providerB.simulateYield(yieldB);
        }

        // Build provider list based on what we're harvesting
        uint256 count;
        if (harvestA) count++;
        if (harvestB) count++;

        address[] memory providers = new address[](count);
        uint256 idx;
        if (harvestA) {
            providers[idx++] = address(providerA);
        }
        if (harvestB) {
            providers[idx++] = address(providerB);
        }

        uint256 expectedTotalYield;
        if (harvestA) expectedTotalYield += yieldA;
        if (harvestB) expectedTotalYield += yieldB;

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // If harvested, provider should have no remaining yield
        if (harvestA) {
            assertEq(providerA.totalAssets(), providerA.totalDeposited(), "providerA yield harvested");
        } else {
            assertEq(providerA.totalAssets(), providerA.totalDeposited() + yieldA, "providerA yield untouched");
        }

        if (harvestB) {
            assertEq(providerB.totalAssets(), providerB.totalDeposited(), "providerB yield harvested");
        } else {
            assertEq(providerB.totalAssets(), providerB.totalDeposited() + yieldB, "providerB yield untouched");
        }
    }
}
