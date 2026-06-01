// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

contract VaultSetRebalanceTargetsTest is BaseTest {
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

    // ========== ACCESS CONTROL ==========

    function test_setRebalanceTargets_onlyAssetManager() public {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        bytes32 role = vault.ASSET_MANAGER_ROLE();
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, role));
        vm.prank(alice);
        vault.setRebalanceTargets(ratios);
    }

    // ========== VALIDATION ==========

    function test_setRebalanceTargets_reverts_wrongLength() public {
        // Array longer than providers.length (3 providers = 2 user + 1 HodlProvider)
        uint256[] memory ratios = new uint256[](4);
        ratios[0] = 3000;
        ratios[1] = 3000;
        ratios[2] = 2000;
        ratios[3] = 2000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.setRebalanceTargets(ratios);
    }

    function test_setRebalanceTargets_reverts_wrongSum() public {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 4000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.setRebalanceTargets(ratios);
    }

    function test_setRebalanceTargets_reverts_exceedsMaxAlloc() public {
        vm.prank(owner);
        vault.setMaxAllocationPerProvider(8000);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 9000;
        ratios[1] = 1000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.AllocationExceedsMax.selector);
        vault.setRebalanceTargets(ratios);
    }

    // ========== BASIC FUNCTIONALITY ==========

    function test_setRebalanceTargets_updatesStorage() public {
        _setTargets(5000, 5000);

        assertEq(vault.targetAllocation(address(providerA)), 5000);
        assertEq(vault.targetAllocation(address(providerB)), 5000);
    }

    function test_setRebalanceTargets_emitsEvent() public {
        _deposit(alice, 10_000e6);

        // Full-length arrays (3 providers: 2 user + 1 HodlProvider)
        uint256[] memory expectedOld = new uint256[](3);
        expectedOld[0] = 6000;
        expectedOld[1] = 4000;
        expectedOld[2] = 0;

        uint256[] memory expectedNew = new uint256[](3);
        expectedNew[0] = 5000;
        expectedNew[1] = 5000;
        expectedNew[2] = 0;

        // Caller passes shorter array (omits HodlProvider)
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        vm.prank(owner);
        vm.expectEmit(false, false, false, true);
        emit IErnVaultV2.TargetsUpdated(expectedOld, expectedNew);
        vault.setRebalanceTargets(ratios);
    }

    function test_setRebalanceTargets_doesNotMoveFunds() public {
        _deposit(alice, 10_000e6);

        uint256 providerABefore = providerA.totalDeposited();
        uint256 providerBBefore = providerB.totalDeposited();

        _setTargets(5000, 5000);

        assertEq(providerA.totalDeposited(), providerABefore, "providerA funds unchanged");
        assertEq(providerB.totalDeposited(), providerBBefore, "providerB funds unchanged");
    }

    function test_setRebalanceTargets_newDepositsFollowNewRatios() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        _setTargets(5000, 5000);

        // New deposit should follow 50/50
        _deposit(bob, 10_000e6);

        // providerA: 6000 + 5000 = 11000, providerB: 4000 + 5000 = 9000
        assertEq(providerA.totalDeposited(), 11_000e6, "providerA gets 50% of new deposit");
        assertEq(providerB.totalDeposited(), 9_000e6, "providerB gets 50% of new deposit");
    }

    // ========== COOLDOWN ==========

    function test_setRebalanceTargets_enforcesCooldown() public {
        vm.prank(owner);
        vault.setRebalanceCooldown(1 days);

        _setTargets(5000, 5000);

        // Second call should fail due to cooldown
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 7000;
        ratios[1] = 3000;
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.RebalanceCooldown.selector);
        vault.setRebalanceTargets(ratios);
    }

    function test_setRebalanceTargets_afterCooldown_succeeds() public {
        vm.prank(owner);
        vault.setRebalanceCooldown(1 days);

        _setTargets(5000, 5000);
        _skipTime(1 days);

        // Should succeed after cooldown
        _setTargets(7000, 3000);
        assertEq(vault.targetAllocation(address(providerA)), 7000);
    }

    function test_setRebalanceTargets_updatesTimestamp() public {
        assertEq(vault.lastRebalanceTimestamp(), 0);

        _setTargets(5000, 5000);

        assertEq(vault.lastRebalanceTimestamp(), block.timestamp, "timestamp updated");
    }

    function test_setRebalanceTargets_noCooldown_whenDisabled() public {
        // With cooldown = 0 (default), multiple calls are allowed
        _setTargets(5000, 5000);
        _setTargets(7000, 3000);
        _setTargets(3000, 7000);

        assertEq(vault.targetAllocation(address(providerA)), 3000);
        assertEq(vault.targetAllocation(address(providerB)), 7000);
    }

    // ========== CONSECUTIVE CALLS ==========

    function test_setRebalanceTargets_consecutiveCalls() public {
        _setTargets(5000, 5000);
        assertEq(vault.targetAllocation(address(providerA)), 5000);

        _setTargets(8000, 2000);
        assertEq(vault.targetAllocation(address(providerA)), 8000);

        _setTargets(2000, 8000);
        assertEq(vault.targetAllocation(address(providerA)), 2000);
    }

    // ========== SHARES / REWARDS INVARIANTS ==========

    function test_setRebalanceTargets_sharesUnchanged() public {
        _deposit(alice, 10_000e6);
        uint256 sharesBefore = vault.totalSupply();

        _setTargets(5000, 5000);

        assertEq(vault.totalSupply(), sharesBefore, "shares unchanged");
    }

    function test_setRebalanceTargets_rewardsUnchanged() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3 days);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        _setTargets(5000, 5000);

        assertEq(vault.earned(alice), earnedBefore, "rewards unchanged");
    }

    // ========== FUZZ ==========

    function testFuzz_setRebalanceTargets_validRatios(uint256 ratioA) public {
        ratioA = bound(ratioA, 0, 10_000);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = ratioA;
        ratios[1] = 10_000 - ratioA;

        vm.prank(owner);
        vault.setRebalanceTargets(ratios);

        assertEq(vault.targetAllocation(address(providerA)), ratioA);
        assertEq(vault.targetAllocation(address(providerB)), 10_000 - ratioA);
    }

    function testFuzz_setRebalanceTargets_noFundMovement(uint256 depositAmount, uint256 ratioA) public {
        depositAmount = bound(depositAmount, 1e6, 50_000e6);
        ratioA = bound(ratioA, 0, 10_000);

        _deposit(alice, depositAmount);

        uint256 depABefore = providerA.totalDeposited();
        uint256 depBBefore = providerB.totalDeposited();

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = ratioA;
        ratios[1] = 10_000 - ratioA;

        vm.prank(owner);
        vault.setRebalanceTargets(ratios);

        assertEq(providerA.totalDeposited(), depABefore, "providerA unchanged");
        assertEq(providerB.totalDeposited(), depBBefore, "providerB unchanged");
    }
}
