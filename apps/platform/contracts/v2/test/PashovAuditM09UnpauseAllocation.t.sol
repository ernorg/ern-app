// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";

/// @notice Tests for ERN-622 (M-09): unpauseProvider now requires new allocation ratios,
///         preventing silent deposit misrouting after unpause.
contract PashovAuditM09UnpauseAllocationTest is BaseTest {
    function _defaultRatios() internal pure returns (uint256[] memory ratios) {
        ratios = new uint256[](2);
        ratios[0] = 6000;
        ratios[1] = 4000;
    }

    // =========================================================================
    //  FIX PROOF: allocation restored after unpause
    // =========================================================================

    /// @notice unpauseProvider now restores allocation via the provided ratios.
    function test_M09_unpause_restoresAllocation() public {
        assertEq(vault.targetAllocation(address(providerA)), 6000);
        assertEq(vault.targetAllocation(address(hodlProviderContract)), 0);

        // Pause: allocation moves to hodl
        vm.prank(owner);
        vault.pauseProvider(address(providerA));
        assertEq(vault.targetAllocation(address(providerA)), 0, "A=0% after pause");
        assertEq(vault.targetAllocation(address(hodlProviderContract)), 6000, "Hodl absorbed 60%");

        // Unpause with ratios: allocation is restored
        vm.prank(owner);
        vault.unpauseProvider(address(providerA), _defaultRatios());

        assertEq(vault.targetAllocation(address(providerA)), 6000, "A restored to 60%");
        assertEq(vault.targetAllocation(address(hodlProviderContract)), 0, "Hodl back to 0%");
    }

    /// @notice Deposits after unpause route correctly to the restored provider.
    function test_M09_depositsAfterUnpause_routeCorrectly() public {
        _deposit(alice, 10_000e6);

        // Pause -> Unpause with ratios
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        vault.unpauseProvider(address(providerA), _defaultRatios());
        vm.stopPrank();

        // New deposit routes to A (60%) and B (40%) -- not to Hodl
        _deposit(bob, 10_000e6);

        assertEq(hodlProviderContract.totalDeposited(), 0, "Hodl should receive 0%");
        assertEq(providerA.totalDeposited(), 12_000e6, "A: 6000 + 6000 = 12000");
        assertEq(providerB.totalDeposited(), 8_000e6, "B: 4000 + 4000 = 8000");
    }

    /// @notice Unpause with different ratios than the original is allowed.
    function test_M09_unpause_withNewRatios() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        // Unpause with a different split: 50/50
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;
        vault.unpauseProvider(address(providerA), ratios);
        vm.stopPrank();

        assertEq(vault.targetAllocation(address(providerA)), 5000, "A at 50%");
        assertEq(vault.targetAllocation(address(providerB)), 5000, "B at 50%");

        // New deposit uses 50/50
        _deposit(bob, 10_000e6);
        assertEq(providerA.totalDeposited(), 6_000e6 + 5_000e6, "A: original 6k + 50% of 10k");
        assertEq(providerB.totalDeposited(), 4_000e6 + 5_000e6, "B: original 4k + 50% of 10k");
    }

    // =========================================================================
    //  COOLDOWN CONSTRAINT: unpause blocked when rebalanceCooldown active
    // =========================================================================

    /// @notice unpauseProvider is subject to rebalanceCooldown via _setRebalanceTargets.
    ///         If a rebalance occurred recently, unpause reverts until cooldown expires.
    function test_M09_unpause_blockedByCooldown() public {
        _deposit(alice, 10_000e6);

        // Enable 24h cooldown
        vm.startPrank(owner);
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);
        vault.setRebalanceCooldown(24 hours);
        vm.stopPrank();

        // Rebalance to set lastRebalanceTimestamp
        vm.prank(owner);
        vault.rebalance(_defaultRatios());

        // Pause
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Unpause immediately -- blocked by cooldown
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.RebalanceCooldown.selector);
        vault.unpauseProvider(address(providerA), _defaultRatios());
    }

    /// @notice After cooldown expires, unpause succeeds.
    function test_M09_unpause_succeedsAfterCooldown() public {
        _deposit(alice, 10_000e6);

        // Enable 24h cooldown
        vm.startPrank(owner);
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);
        vault.setRebalanceCooldown(24 hours);
        vm.stopPrank();

        // Rebalance then pause
        vm.startPrank(owner);
        vault.rebalance(_defaultRatios());
        vault.pauseProvider(address(providerA));
        vm.stopPrank();

        // Warp past cooldown
        _skipTime(24 hours + 1);

        // Unpause succeeds
        vm.prank(owner);
        vault.unpauseProvider(address(providerA), _defaultRatios());

        assertEq(vault.targetAllocation(address(providerA)), 6000, "A restored after cooldown");
    }

    // =========================================================================
    //  ACCESS CONTROL
    // =========================================================================

    /// @notice Non-admin cannot call unpauseProvider.
    function test_M09_unpause_reverts_nonAdmin() public {
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        vm.prank(alice);
        vm.expectRevert();
        vault.unpauseProvider(address(providerA), _defaultRatios());
    }

    /// @notice Invalid ratios (not summing to BPS_BASE) revert.
    function test_M09_unpause_reverts_invalidRatios() public {
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory badRatios = new uint256[](2);
        badRatios[0] = 5000;
        badRatios[1] = 3000; // Sum = 8000, not 10000

        vm.prank(owner);
        vm.expectRevert();
        vault.unpauseProvider(address(providerA), badRatios);
    }
}
