// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

contract VaultRebalanceTest is BaseTest {
    // ========== HELPERS ==========

    function _rebalance(uint256 a, uint256 b) internal {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = a;
        ratios[1] = b;
        vm.prank(owner);
        vault.rebalance(ratios);
    }

    // ========== ACCESS CONTROL ==========

    function test_rebalance_onlyAdmin() public {
        _deposit(alice, 10_000e6);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        bytes32 role = vault.ASSET_MANAGER_ROLE();
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, role));
        vm.prank(alice);
        vault.rebalance(ratios);
    }

    // ========== Validation ==========

    function test_rebalance_reverts_wrongLength() public {
        _deposit(alice, 10_000e6);

        // Array longer than providers.length (3 = 2 user + 1 HodlProvider)
        uint256[] memory ratios = new uint256[](4);
        ratios[0] = 3000;
        ratios[1] = 3000;
        ratios[2] = 2000;
        ratios[3] = 2000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.rebalance(ratios);
    }

    function test_rebalance_reverts_wrongSum() public {
        _deposit(alice, 10_000e6);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 4000; // sum = 9000, not 10000

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.rebalance(ratios);
    }

    function test_rebalance_noDeposits_reverts() public {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.NothingToRebalance.selector);
        vault.rebalance(ratios);
    }

    // ========== Basic rebalance ==========

    function test_rebalance_alreadyAtTarget_noOp() public {
        _deposit(alice, 10_000e6);

        uint256 providerABefore = providerA.totalDeposited();
        uint256 providerBBefore = providerB.totalDeposited();

        // Rebalance with same ratios as constructor (60/40)
        _rebalance(6000, 4000);

        assertEq(providerA.totalDeposited(), providerABefore, "providerA unchanged");
        assertEq(providerB.totalDeposited(), providerBBefore, "providerB unchanged");
    }

    function test_rebalance_movesAssetsToMatchTarget() public {
        _deposit(alice, 10_000e6);

        // Initial: providerA=6000, providerB=4000 (60/40)
        assertEq(providerA.totalDeposited(), 6_000e6);
        assertEq(providerB.totalDeposited(), 4_000e6);

        _rebalance(5000, 5000);

        assertEq(providerA.totalDeposited(), 5_000e6, "providerA should be 5000");
        assertEq(providerB.totalDeposited(), 5_000e6, "providerB should be 5000");
    }

    function test_rebalance_updatesTargetAllocation() public {
        _deposit(alice, 10_000e6);
        _rebalance(5000, 5000);

        assertEq(vault.targetAllocation(address(providerA)), 5000);
        assertEq(vault.targetAllocation(address(providerB)), 5000);
    }

    function test_rebalance_emitsEvents() public {
        _deposit(alice, 10_000e6);

        // Full-length arrays (3 providers: 2 user + 1 HodlProvider)
        uint256[] memory oldRatios = new uint256[](3);
        oldRatios[0] = 6000;
        oldRatios[1] = 4000;
        oldRatios[2] = 0;

        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 5000;
        newRatios[1] = 5000;
        newRatios[2] = 0;

        uint256[] memory expectedOldAmounts = new uint256[](3);
        expectedOldAmounts[0] = 6_000e6;
        expectedOldAmounts[1] = 4_000e6;
        expectedOldAmounts[2] = 0;

        uint256[] memory expectedNewAmounts = new uint256[](3);
        expectedNewAmounts[0] = 5_000e6;
        expectedNewAmounts[1] = 5_000e6;
        expectedNewAmounts[2] = 0;

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        vm.prank(owner);
        // rebalance() emits TargetsUpdated then Rebalanced
        vm.expectEmit(false, false, false, true);
        emit IErnVaultV2.TargetsUpdated(oldRatios, newRatios);
        vm.expectEmit(false, false, false, true);
        emit IErnVaultV2.Rebalanced(expectedOldAmounts, expectedNewAmounts);
        vault.rebalance(ratios);
    }

    function test_rebalance_shiftToOneProvider() public {
        _deposit(alice, 10_000e6);
        _rebalance(10_000, 0);

        assertEq(providerA.totalDeposited(), 10_000e6, "all in providerA");
        assertEq(providerB.totalDeposited(), 0, "nothing in providerB");
    }

    function test_rebalance_shiftFromZeroToNonZero() public {
        _deposit(alice, 10_000e6);

        // Move everything to providerA
        _rebalance(10_000, 0);

        // Redistribute to 30/70
        _rebalance(3000, 7000);

        assertEq(providerA.totalDeposited(), 3_000e6, "providerA at 30%");
        assertEq(providerB.totalDeposited(), 7_000e6, "providerB at 70%");
    }

    // ========== Invariants ==========

    function test_rebalance_totalAssetsUnchanged() public {
        _deposit(alice, 10_000e6);

        uint256 totalBefore = vault.totalAssets();
        _rebalance(5000, 5000);

        assertEq(vault.totalAssets(), totalBefore, "total assets unchanged");
    }

    function test_rebalance_sharesUnchanged() public {
        _deposit(alice, 10_000e6);

        uint256 sharesBefore = vault.totalSupply();
        uint256 aliceSharesBefore = vault.balanceOf(alice);

        _rebalance(5000, 5000);

        assertEq(vault.totalSupply(), sharesBefore, "total supply unchanged");
        assertEq(vault.balanceOf(alice), aliceSharesBefore, "alice shares unchanged");
    }

    function test_rebalance_rewardsUnchanged() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 1 WBTC
        _skipTime(3 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0, "alice should have earned rewards");

        _rebalance(5000, 5000);

        assertEq(vault.earned(alice), earnedBefore, "alice rewards unchanged");
    }

    function test_rebalance_depositsAndWithdrawalsWorkAfter() public {
        _deposit(alice, 10_000e6);
        _rebalance(5000, 5000);

        // New deposit should go 50/50
        _deposit(bob, 10_000e6);
        assertEq(providerA.totalDeposited(), 10_000e6, "providerA has 50% of 20k");
        assertEq(providerB.totalDeposited(), 10_000e6, "providerB has 50% of 20k");

        // Withdrawal should still work
        _withdraw(alice, 5_000e6);
        uint256 totalAfter = providerA.totalDeposited() + providerB.totalDeposited();
        assertEq(totalAfter, 15_000e6, "total deposited after withdrawal");
    }

    // ========== Multi-depositor scenarios ==========

    function test_rebalance_multipleDepositors() public {
        _deposit(alice, 6_000e6);
        _deposit(bob, 4_000e6);

        assertEq(providerA.totalDeposited(), 6_000e6);
        assertEq(providerB.totalDeposited(), 4_000e6);

        _rebalance(4000, 6000);

        assertEq(providerA.totalDeposited(), 4_000e6);
        assertEq(providerB.totalDeposited(), 6_000e6);

        // Both users can still withdraw their full balance
        uint256 aliceAssets = vault.previewRedeem(vault.balanceOf(alice));
        uint256 bobAssets = vault.previewRedeem(vault.balanceOf(bob));
        assertApproxEqAbs(aliceAssets + bobAssets, 10_000e6, 2, "total redeemable matches deposits");
    }

    // ========== Dust / rounding ==========

    function test_rebalance_handlesRoundingDust() public {
        _deposit(alice, 10_001e6);
        _rebalance(3333, 6667);

        uint256 totalAfter = providerA.totalDeposited() + providerB.totalDeposited();
        assertEq(totalAfter, 10_001e6, "total deposited preserved with dust");
    }

    // ========== Consecutive rebalances ==========

    function test_rebalance_consecutiveRebalances() public {
        _deposit(alice, 10_000e6);

        // 60/40 → 50/50
        _rebalance(5000, 5000);
        assertEq(providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 5_000e6);

        // 50/50 → 80/20
        _rebalance(8000, 2000);
        assertEq(providerA.totalDeposited(), 8_000e6);
        assertEq(providerB.totalDeposited(), 2_000e6);

        // 80/20 → 20/80
        _rebalance(2000, 8000);
        assertEq(providerA.totalDeposited(), 2_000e6);
        assertEq(providerB.totalDeposited(), 8_000e6);
    }

    // ========== Fuzz ==========

    function testFuzz_rebalance_preservesTotalDeposited(uint256 depositAmount, uint256 ratioA) public {
        depositAmount = bound(depositAmount, 1e6, 50_000e6);
        ratioA = bound(ratioA, 0, 10_000);

        _deposit(alice, depositAmount);
        uint256 totalBefore = providerA.totalDeposited() + providerB.totalDeposited();

        _rebalance(ratioA, 10_000 - ratioA);

        uint256 totalAfter = providerA.totalDeposited() + providerB.totalDeposited();
        assertEq(totalAfter, totalBefore, "total deposited preserved");
    }

    // ========== Provider loss scenarios ==========

    function test_rebalance_succeedsWhenProviderHasLoss() public {
        _deposit(alice, 10_000e6);

        // Simulate a loss in providerA: 20% of its balance is lost
        // providerA.totalDeposited = 6000e6, but totalAssets drops to 4800e6
        providerA.simulateLoss(1_200e6);

        // Rebalance should succeed using min(totalDeposited, totalAssets) = 4800e6 for providerA
        // Total rebalanceable = 4800 + 4000 = 8800e6, rebalanced 50/50 = 4400 each
        _rebalance(5000, 5000);

        // simulateLoss only reduces totalAssets; totalDeposited is unchanged until
        // withdraw/deposit adjust it. Assert on totalAssets which reflects real balances.
        assertApproxEqAbs(providerA.totalAssets() + providerB.totalAssets(), 8_800e6, 1);
    }

    function test_rebalance_withLoss_movesCorrectAmounts() public {
        _deposit(alice, 10_000e6);

        // providerA has 6000 deposited but only 5000 available (1000 lost)
        providerA.simulateLoss(1_000e6);

        // total usable = min(6000, 5000) + min(4000, 4000) = 5000 + 4000 = 9000
        // 50/50 target: each should get 4500
        _rebalance(5000, 5000);

        // simulateLoss only reduces totalAssets; after rebalance each provider holds
        // 4500e6 in real assets. totalDeposited diverges from actual balances after a loss.
        assertApproxEqAbs(providerA.totalAssets(), 4_500e6, 1, "providerA assets near 50% of available");
        assertApproxEqAbs(providerB.totalAssets(), 4_500e6, 1, "providerB assets near 50% of available");
    }

    function testFuzz_rebalance_matchesTargetRatios(uint256 depositAmount, uint256 ratioA) public {
        depositAmount = bound(depositAmount, 100e6, 50_000e6);
        ratioA = bound(ratioA, 100, 9900); // avoid 0% or 100% for this test

        _deposit(alice, depositAmount);

        _rebalance(ratioA, 10_000 - ratioA);

        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 expectedA = (totalDeposited * ratioA) / 10_000;

        // Allow +-1 wei for rounding (last provider gets remainder)
        assertApproxEqAbs(providerA.totalDeposited(), expectedA, 1, "providerA matches target ratio");
    }

    function testFuzz_rebalance_sharesAndAssetsPreserved(uint256 depositAmount, uint256 ratioA) public {
        depositAmount = bound(depositAmount, 1e6, 50_000e6);
        ratioA = bound(ratioA, 0, 10_000);

        _deposit(alice, depositAmount);
        uint256 sharesBefore = vault.totalSupply();
        uint256 totalAssetsBefore = vault.totalAssets();

        _rebalance(ratioA, 10_000 - ratioA);

        assertEq(vault.totalSupply(), sharesBefore, "shares preserved");
        assertEq(vault.totalAssets(), totalAssetsBefore, "total assets preserved");
    }
}
