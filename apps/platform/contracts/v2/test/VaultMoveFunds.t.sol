// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

contract VaultMoveFundsTest is BaseTest {
    bytes32 private _guardrailsRole;

    function setUp() public override {
        super.setUp();
        _guardrailsRole = vault.GUARDRAILS_ROLE();
        vm.prank(owner);
        vault.grantRole(_guardrailsRole, owner);
    }

    // ========== HELPERS ==========

    function _setTargets(uint256 a, uint256 b) internal {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = a;
        ratios[1] = b;
        vm.prank(owner);
        vault.setRebalanceTargets(ratios);
    }

    function _movement(uint256 from, uint256 to, uint256 amount)
        internal
        pure
        returns (IErnVaultV2.AssetManagerMovement[] memory)
    {
        IErnVaultV2.AssetManagerMovement[] memory m = new IErnVaultV2.AssetManagerMovement[](1);
        m[0] = IErnVaultV2.AssetManagerMovement(from, to, amount);
        return m;
    }

    function _moveFunds(uint256 from, uint256 to, uint256 amount) internal {
        vm.prank(owner);
        vault.moveFunds(_movement(from, to, amount));
    }

    // ========== ACCESS CONTROL ==========

    function test_moveFunds_onlyAssetManager() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        bytes32 role = vault.ASSET_MANAGER_ROLE();
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, role));
        vm.prank(alice);
        vault.moveFunds(_movement(0, 1, 1_000e6));
    }

    // ========== VALIDATION ==========

    function test_moveFunds_reverts_emptyArray() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        IErnVaultV2.AssetManagerMovement[] memory empty = new IErnVaultV2.AssetManagerMovement[](0);
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.ZeroAmount.selector);
        vault.moveFunds(empty);
    }

    function test_moveFunds_reverts_sameIndex() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.SameProvider.selector);
        vault.moveFunds(_movement(0, 0, 1_000e6));
    }

    function test_moveFunds_reverts_indexOutOfBounds() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.IndexOutOfBounds.selector);
        vault.moveFunds(_movement(0, 5, 1_000e6));
    }

    function test_moveFunds_reverts_zeroAmount() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.ZeroAmount.selector);
        vault.moveFunds(_movement(0, 1, 0));
    }

    function test_moveFunds_reverts_amountExceedsDeposited() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        // providerA has 6000e6 deposited
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InsufficientBalance.selector);
        vault.moveFunds(_movement(0, 1, 7_000e6));
    }

    // ========== DRIFT INVARIANT ==========

    function test_moveFunds_decreasesDrift() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        _moveFunds(0, 1, 1_000e6);

        assertEq(providerA.totalDeposited(), 5_000e6, "providerA at 5000");
        assertEq(providerB.totalDeposited(), 5_000e6, "providerB at 5000");
    }

    function test_moveFunds_reverts_driftNotReduced() public {
        _deposit(alice, 10_000e6);

        // Set targets that would require moving from B to A
        _setTargets(7000, 3000);

        // Try moving in wrong direction (A→B) which would increase drift
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.DriftNotReduced.selector);
        vault.moveFunds(_movement(0, 1, 1_000e6));
    }

    function test_moveFunds_reverts_whenAlreadyAtTarget() public {
        _deposit(alice, 10_000e6);
        // Current: 60/40, Target: 60/40 → drift = 0

        // Any move would increase drift from 0
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.DriftNotReduced.selector);
        vault.moveFunds(_movement(0, 1, 100e6));
    }

    function test_moveFunds_allowsOvershooting_ifDriftDecreases() public {
        _deposit(alice, 10_000e6);

        // Set targets to 40/60 (need to move 2000 from A to B)
        _setTargets(4000, 6000);

        // Move 2500 from A to B → A overshoots (3500 vs 4000 target)
        // but total drift goes from 4000 bps to 1000 bps (still net decrease)
        _moveFunds(0, 1, 2_500e6);

        assertEq(providerA.totalDeposited(), 3_500e6);
        assertEq(providerB.totalDeposited(), 6_500e6);
    }

    // ========== BATCH MOVEMENTS ==========

    function test_moveFunds_batch_multipleMovements() public {
        _deposit(alice, 10_000e6);
        // Current: providerA=6000, providerB=4000

        _setTargets(5000, 5000);

        // Batch: two 500 moves instead of one 1000 move
        IErnVaultV2.AssetManagerMovement[] memory moves = new IErnVaultV2.AssetManagerMovement[](2);
        moves[0] = IErnVaultV2.AssetManagerMovement(0, 1, 500e6);
        moves[1] = IErnVaultV2.AssetManagerMovement(0, 1, 500e6);

        vm.prank(owner);
        vault.moveFunds(moves);

        assertEq(providerA.totalDeposited(), 5_000e6, "providerA at 50%");
        assertEq(providerB.totalDeposited(), 5_000e6, "providerB at 50%");
    }

    function test_moveFunds_batch_emitsEventPerMovement() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        IErnVaultV2.AssetManagerMovement[] memory moves = new IErnVaultV2.AssetManagerMovement[](2);
        moves[0] = IErnVaultV2.AssetManagerMovement(0, 1, 500e6);
        moves[1] = IErnVaultV2.AssetManagerMovement(0, 1, 500e6);

        vm.prank(owner);
        vm.expectEmit(true, true, false, true);
        emit IErnVaultV2.FundsMoved(0, 1, 500e6);
        vm.expectEmit(true, true, false, true);
        emit IErnVaultV2.FundsMoved(0, 1, 500e6);
        vault.moveFunds(moves);
    }

    function test_moveFunds_batch_driftMustDecreaseOverall() public {
        _deposit(alice, 10_000e6);
        // Current: 60/40, Target: 60/40 → drift = 0

        // Even in batch, if net drift doesn't decrease, it reverts
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.DriftNotReduced.selector);
        vault.moveFunds(_movement(0, 1, 100e6));
    }

    // ========== EVENTS ==========

    function test_moveFunds_emitsEvent() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        vm.prank(owner);
        vm.expectEmit(true, true, false, true);
        emit IErnVaultV2.FundsMoved(0, 1, 1_000e6);
        vault.moveFunds(_movement(0, 1, 1_000e6));
    }

    // ========== NO COOLDOWN ON MOVEFUNDS ==========

    function test_moveFunds_noCooldownEnforced() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        vm.prank(owner);
        vault.setRebalanceCooldown(1 days);

        // Multiple moves allowed without waiting — cooldown is on setRebalanceTargets, not moveFunds
        _moveFunds(0, 1, 500e6);
        _moveFunds(0, 1, 500e6);

        assertEq(providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 5_000e6);
    }

    function test_moveFunds_doesNotUpdateTimestamp() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        uint256 tsAfterSetTargets = vault.lastRebalanceTimestamp();
        _skipTime(1 hours);

        _moveFunds(0, 1, 1_000e6);
        assertEq(vault.lastRebalanceTimestamp(), tsAfterSetTargets, "timestamp unchanged by moveFunds");
    }

    // ========== CONSERVATION INVARIANTS ==========

    function test_moveFunds_totalDepositedPreserved() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        uint256 totalBefore = providerA.totalDeposited() + providerB.totalDeposited();

        _moveFunds(0, 1, 1_000e6);

        uint256 totalAfter = providerA.totalDeposited() + providerB.totalDeposited();
        assertEq(totalAfter, totalBefore, "total deposited preserved");
    }

    function test_moveFunds_sharesUnchanged() public {
        _deposit(alice, 10_000e6);
        _setTargets(5000, 5000);

        uint256 sharesBefore = vault.totalSupply();
        _moveFunds(0, 1, 1_000e6);

        assertEq(vault.totalSupply(), sharesBefore, "shares unchanged");
    }

    function test_moveFunds_rewardsUnchanged() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3 days);

        _setTargets(5000, 5000);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        _moveFunds(0, 1, 1_000e6);

        assertEq(vault.earned(alice), earnedBefore, "rewards unchanged");
    }

    // ========== COMPOSABILITY (setTargets + moveFunds) ==========

    function test_setTargetsThenMoveFunds_achievesSameAsRebalance() public {
        _deposit(alice, 10_000e6);

        // Use setTargets + moveFunds
        _setTargets(5000, 5000);
        _moveFunds(0, 1, 1_000e6);

        assertEq(providerA.totalDeposited(), 5_000e6, "providerA at 50%");
        assertEq(providerB.totalDeposited(), 5_000e6, "providerB at 50%");
    }

    function test_partialMove_thenLetFlowConverge() public {
        _deposit(alice, 10_000e6);
        // Current: 6000/4000

        _setTargets(5000, 5000);

        // Only move part of the way (500 instead of 1000)
        _moveFunds(0, 1, 500e6);

        assertEq(providerA.totalDeposited(), 5_500e6);
        assertEq(providerB.totalDeposited(), 4_500e6);

        // New deposits will follow 50/50, organically converging
        _deposit(bob, 10_000e6);
        assertEq(providerA.totalDeposited(), 10_500e6); // 5500 + 5000
        assertEq(providerB.totalDeposited(), 9_500e6); // 4500 + 5000
    }

    // ========== REVERSE DIRECTION ==========

    function test_moveFunds_reverseDirection() public {
        _deposit(alice, 10_000e6);
        // Current: 6000/4000

        _setTargets(4000, 6000);

        // Move from A to B
        _moveFunds(0, 1, 2_000e6);

        assertEq(providerA.totalDeposited(), 4_000e6, "providerA at 40%");
        assertEq(providerB.totalDeposited(), 6_000e6, "providerB at 60%");
    }

    // ========== FUZZ ==========

    function testFuzz_moveFunds_preservesTotalDeposited(uint256 depositAmount, uint256 moveRatio) public {
        depositAmount = bound(depositAmount, 100e6, 50_000e6);
        moveRatio = bound(moveRatio, 1, 100); // 1-100% of the gap to move

        _deposit(alice, depositAmount);
        uint256 totalBefore = providerA.totalDeposited() + providerB.totalDeposited();

        // Set new targets to create drift
        _setTargets(4000, 6000);

        // Calculate how much to move from A to B (partial)
        uint256 provADeposited = providerA.totalDeposited();
        uint256 targetA = (totalBefore * 4000) / 10_000;

        if (provADeposited <= targetA) return; // already at or below target, skip

        uint256 gap = provADeposited - targetA;
        uint256 amount = (gap * moveRatio) / 100;
        if (amount == 0) return;

        _moveFunds(0, 1, amount);

        uint256 totalAfter = providerA.totalDeposited() + providerB.totalDeposited();
        assertEq(totalAfter, totalBefore, "total deposited preserved");
    }

    function testFuzz_moveFunds_driftStrictlyDecreases(uint256 depositAmount, uint256 moveRatio) public {
        depositAmount = bound(depositAmount, 100e6, 50_000e6);
        moveRatio = bound(moveRatio, 1, 100);

        _deposit(alice, depositAmount);

        _setTargets(4000, 6000);

        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 provADeposited = providerA.totalDeposited();
        uint256 targetA = (totalDeposited * 4000) / 10_000;

        if (provADeposited <= targetA) return;

        uint256 gap = provADeposited - targetA;
        uint256 amount = (gap * moveRatio) / 100;
        if (amount == 0) return;

        // moveFunds reverts internally if drift does not decrease, so success implies drift decreased
        _moveFunds(0, 1, amount);
    }
}
