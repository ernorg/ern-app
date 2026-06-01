// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

contract VaultGuardrailsTest is BaseTest {
    // ========== HELPERS ==========

    function _setGuardrails(uint16 maxAlloc, uint256 cooldown) internal {
        vm.startPrank(owner);
        vault.setMaxAllocationPerProvider(maxAlloc);
        if (cooldown > 0) vault.setRebalanceCooldown(cooldown);
        vm.stopPrank();
    }

    function _rebalance(uint256 a, uint256 b) internal {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = a;
        ratios[1] = b;
        vm.prank(owner);
        vault.rebalance(ratios);
    }

    function _rebalanceExpectRevert(uint256 a, uint256 b, bytes4 errorSelector) internal {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = a;
        ratios[1] = b;
        vm.prank(owner);
        vm.expectRevert(errorSelector);
        vault.rebalance(ratios);
    }

    bytes32 private _guardrailsRole;

    function setUp() public override {
        super.setUp();
        // Grant GUARDRAILS_ROLE to owner for test convenience
        _guardrailsRole = vault.GUARDRAILS_ROLE();
        vm.prank(owner);
        vault.grantRole(_guardrailsRole, owner);
    }

    // ====================================================================
    // setMaxAllocationPerProvider — ACCESS CONTROL
    // ====================================================================

    function test_setMaxAllocationPerProvider_onlyGuardrailsRole() public {
        bytes32 role = vault.GUARDRAILS_ROLE();
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, role));
        vm.prank(alice);
        vault.setMaxAllocationPerProvider(8000);
    }

    function test_setMaxAllocationPerProvider_assetManagerCannotSet() public {
        bytes32 guardrailsRole = vault.GUARDRAILS_ROLE();
        bytes32 amRole = vault.ASSET_MANAGER_ROLE();
        address assetManager = makeAddr("assetManager");

        vm.prank(owner);
        vault.grantRole(amRole, assetManager);

        vm.prank(assetManager);
        vm.expectRevert(
            abi.encodeWithSelector(
                IAccessControl.AccessControlUnauthorizedAccount.selector, assetManager, guardrailsRole
            )
        );
        vault.setMaxAllocationPerProvider(8000);
    }

    function test_setMaxAllocationPerProvider_harvesterCannotSet() public {
        bytes32 guardrailsRole = vault.GUARDRAILS_ROLE();
        vm.prank(harvester);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, harvester, guardrailsRole)
        );
        vault.setMaxAllocationPerProvider(8000);
    }

    // ====================================================================
    // setRebalanceCooldown — ACCESS CONTROL
    // ====================================================================

    function test_setRebalanceCooldown_onlyGuardrailsRole() public {
        bytes32 role = vault.GUARDRAILS_ROLE();
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, role));
        vm.prank(alice);
        vault.setRebalanceCooldown(1 days);
    }

    function test_setRebalanceCooldown_belowMinimum_reverts() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidCooldown.selector);
        vault.setRebalanceCooldown(24 hours - 1);
    }

    function test_setRebalanceCooldown_atMinimum_succeeds() public {
        vm.prank(owner);
        vault.setRebalanceCooldown(24 hours);
        assertEq(vault.rebalanceCooldown(), 24 hours);
    }

    function test_setRebalanceCooldown_atMaximum_succeeds() public {
        vm.prank(owner);
        vault.setRebalanceCooldown(30 days);
        assertEq(vault.rebalanceCooldown(), 30 days);
    }

    function test_setRebalanceCooldown_aboveMaximum_reverts() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidCooldown.selector);
        vault.setRebalanceCooldown(30 days + 1);
    }

    // ====================================================================
    // VALIDATION
    // ====================================================================

    function test_setMaxAllocationPerProvider_aboveBPS_reverts() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.setMaxAllocationPerProvider(10_001);
    }

    function test_setMaxAllocationPerProvider_lowValue_succeeds() public {
        // Even values below ceil(BPS_BASE / providerCount) are allowed;
        // rebalance will simply revert if no valid ratio set exists.
        vm.prank(owner);
        vault.setMaxAllocationPerProvider(1000);
        assertEq(vault.maxAllocationPerProvider(), 1000);
    }

    // ====================================================================
    // STATE UPDATES & EVENTS
    // ====================================================================

    function test_setGuardrails_updatesValues() public {
        _setGuardrails(8000, 1 days);

        assertEq(vault.maxAllocationPerProvider(), 8000);
        assertEq(vault.rebalanceCooldown(), 1 days);
    }

    function test_setMaxAllocationPerProvider_emitsEvent() public {
        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit IErnVaultV2.GuardrailsUpdated(8000, 0);
        vault.setMaxAllocationPerProvider(8000);
    }

    function test_setRebalanceCooldown_emitsEvent() public {
        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit IErnVaultV2.GuardrailsUpdated(0, 1 days);
        vault.setRebalanceCooldown(1 days);
    }

    function test_setGuardrails_takeEffectImmediately() public {
        _deposit(alice, 10_000e6);

        // Before guardrails: 90/10 rebalance works
        _rebalance(9000, 1000);

        // Set guardrails capping at 80%
        vm.prank(owner);
        vault.setMaxAllocationPerProvider(8000);

        // Now 90/10 should fail
        _rebalanceExpectRevert(9000, 1000, IErnVaultV2.AllocationExceedsMax.selector);
    }

    function test_setGuardrails_canUpdateMultipleTimes() public {
        vm.startPrank(owner);
        vault.setMaxAllocationPerProvider(8000);
        assertEq(vault.maxAllocationPerProvider(), 8000);

        vault.setMaxAllocationPerProvider(7000);
        vault.setRebalanceCooldown(2 days);
        vm.stopPrank();

        assertEq(vault.maxAllocationPerProvider(), 7000);
        assertEq(vault.rebalanceCooldown(), 2 days);
    }

    function test_setGuardrails_disableAlloc() public {
        _setGuardrails(8000, 1 days);
        _setGuardrails(0, 0); // cooldown stays at 1 day (min 24h, can't disable)

        assertEq(vault.maxAllocationPerProvider(), 0);
        assertEq(vault.rebalanceCooldown(), 1 days);
    }

    function test_setMaxAllocationPerProvider_at100Pct_effectivelyDisabled() public {
        _deposit(alice, 10_000e6);
        vm.prank(owner);
        vault.setMaxAllocationPerProvider(10_000);

        // 100% to one provider should work (cap is 100%)
        _rebalance(10_000, 0);
        assertEq(providerA.totalDeposited(), 10_000e6);
    }

    // ====================================================================
    // maxAllocationPerProvider — ENFORCEMENT ON REBALANCE
    // ====================================================================

    function test_rebalance_ratioExceedsMaxAlloc_reverts() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 0); // 80% cap

        _rebalanceExpectRevert(8500, 1500, IErnVaultV2.AllocationExceedsMax.selector);
    }

    function test_rebalance_ratioAtMaxAlloc_succeeds() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 0);

        _rebalance(8000, 2000);
        assertEq(providerA.totalDeposited(), 8_000e6);
        assertEq(providerB.totalDeposited(), 2_000e6);
    }

    function test_rebalance_ratioUnderMaxAlloc_succeeds() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 0);

        _rebalance(5000, 5000);
        assertEq(providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 5_000e6);
    }

    function test_rebalance_maxAllocBelowCurrentAllocation_grandfathered() public {
        _deposit(alice, 10_000e6);
        // Current is 60/40 from constructor

        // Set cap to 50% — existing 60% is grandfathered
        vm.prank(owner);
        vault.setMaxAllocationPerProvider(5000);

        // But next rebalance must comply — 60/40 would fail
        _rebalanceExpectRevert(6000, 4000, IErnVaultV2.AllocationExceedsMax.selector);

        // Compliant rebalance works
        _rebalance(5000, 5000);
        assertEq(providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 5_000e6);
    }

    function test_rebalance_maxAllocZero_noEnforcement() public {
        _deposit(alice, 10_000e6);
        // maxAllocationPerProvider defaults to 0 (disabled)

        _rebalance(10_000, 0); // 100% in one provider — fine
        assertEq(providerA.totalDeposited(), 10_000e6);
    }

    // ====================================================================
    // rebalanceCooldown — ENFORCEMENT
    // ====================================================================

    function test_rebalance_beforeCooldown_reverts() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(0, 1 days);

        _rebalance(5000, 5000);

        // Try to rebalance again immediately
        _rebalanceExpectRevert(6000, 4000, IErnVaultV2.RebalanceCooldown.selector);
    }

    function test_rebalance_afterCooldown_succeeds() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(0, 1 days);

        _rebalance(5000, 5000);
        _skipTime(1 days);
        _rebalance(6000, 4000);

        assertEq(providerA.totalDeposited(), 6_000e6);
    }

    function test_rebalance_exactlyAtCooldown_succeeds() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(0, 1 days);

        _rebalance(5000, 5000);

        // Warp to exactly cooldown boundary
        _skipTime(1 days);
        _rebalance(6000, 4000);
        assertEq(providerA.totalDeposited(), 6_000e6);
    }

    function test_rebalance_justBeforeCooldown_reverts() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(0, 1 days);

        _rebalance(5000, 5000);
        _skipTime(1 days - 1);

        _rebalanceExpectRevert(6000, 4000, IErnVaultV2.RebalanceCooldown.selector);
    }

    function test_rebalance_cooldownZero_noEnforcement() public {
        _deposit(alice, 10_000e6);
        // cooldown defaults to 0 (disabled)

        _rebalance(5000, 5000);
        _rebalance(6000, 4000);
        _rebalance(4000, 6000);

        assertEq(providerA.totalDeposited(), 4_000e6);
    }

    function test_rebalance_cooldownResetsOnEachRebalance() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(0, 1 days);

        _rebalance(5000, 5000);
        _skipTime(1 days);

        _rebalance(6000, 4000);
        // Cooldown resets — need to wait another full day
        _rebalanceExpectRevert(5000, 5000, IErnVaultV2.RebalanceCooldown.selector);

        _skipTime(1 days);
        _rebalance(5000, 5000);
        assertEq(providerA.totalDeposited(), 5_000e6);
    }

    // ====================================================================
    // COMBINED GUARDRAILS
    // ====================================================================

    function test_rebalance_allGuardrailsActive_passes() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 1 days); // 80% cap, 24h cooldown

        // 60/40 → 50/50: under 80% cap
        _rebalance(5000, 5000);
        assertEq(providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 5_000e6);
    }

    function test_rebalance_allGuardrails_cooldownBlocksFirst() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 1 days);

        _rebalance(5000, 5000);

        // Second rebalance: within alloc limits, but cooldown not elapsed
        _rebalanceExpectRevert(6000, 4000, IErnVaultV2.RebalanceCooldown.selector);
    }

    function test_rebalance_allGuardrails_allocBlocksAfterCooldown() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(7000, 1 days);

        _rebalance(5000, 5000);
        _skipTime(1 days);

        // Cooldown passed, but 90% exceeds 70% cap
        _rebalanceExpectRevert(9000, 1000, IErnVaultV2.AllocationExceedsMax.selector);
    }

    // ====================================================================
    // EXISTING REBALANCE BEHAVIOR — REGRESSION TESTS
    // ====================================================================

    function test_rebalance_withGuardrails_totalAssetsUnchanged() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 1 days);

        uint256 totalBefore = vault.totalAssets();
        _rebalance(5000, 5000);
        assertEq(vault.totalAssets(), totalBefore);
    }

    function test_rebalance_withGuardrails_sharesUnchanged() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 1 days);

        uint256 sharesBefore = vault.totalSupply();
        _rebalance(5000, 5000);
        assertEq(vault.totalSupply(), sharesBefore);
    }

    function test_rebalance_withGuardrails_rewardsUnchanged() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3 days);

        _setGuardrails(8000, 0);

        uint256 earnedBefore = vault.earned(alice);
        assertGt(earnedBefore, 0);

        _rebalance(5000, 5000);
        assertEq(vault.earned(alice), earnedBefore);
    }

    function test_rebalance_withGuardrails_emitsEvents() public {
        _deposit(alice, 10_000e6);
        _setGuardrails(8000, 0);

        // Full-length arrays (3 providers: 2 user + 1 HodlProvider)
        uint256[] memory oldRatios = new uint256[](3);
        oldRatios[0] = 6000;
        oldRatios[1] = 4000;
        oldRatios[2] = 0;

        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 5000;
        newRatios[1] = 5000;
        newRatios[2] = 0;

        uint256[] memory expectedOld = new uint256[](3);
        expectedOld[0] = 6_000e6;
        expectedOld[1] = 4_000e6;
        expectedOld[2] = 0;

        uint256[] memory expectedNew = new uint256[](3);
        expectedNew[0] = 5_000e6;
        expectedNew[1] = 5_000e6;
        expectedNew[2] = 0;

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        vm.prank(owner);
        vm.expectEmit(false, false, false, true);
        emit IErnVaultV2.TargetsUpdated(oldRatios, newRatios);
        vm.expectEmit(false, false, false, true);
        emit IErnVaultV2.Rebalanced(expectedOld, expectedNew);
        vault.rebalance(ratios);
    }

    function test_rebalance_withGuardrails_updatesLastRebalanceTimestamp() public {
        _deposit(alice, 10_000e6);

        assertEq(vault.lastRebalanceTimestamp(), 0);
        _rebalance(5000, 5000);
        assertEq(vault.lastRebalanceTimestamp(), vm.getBlockTimestamp());

        uint256 ts = vm.getBlockTimestamp();
        _skipTime(1 hours);
        _rebalance(6000, 4000);
        assertGt(vault.lastRebalanceTimestamp(), ts);
        assertEq(vault.lastRebalanceTimestamp(), vm.getBlockTimestamp());
    }

    // ====================================================================
    // FUZZ TESTS
    // ====================================================================

    function testFuzz_setMaxAllocationPerProvider_validRange(uint16 maxAlloc) public {
        maxAlloc = uint16(bound(uint256(maxAlloc), 0, 10_000));

        vm.prank(owner);
        vault.setMaxAllocationPerProvider(maxAlloc);
        assertEq(vault.maxAllocationPerProvider(), maxAlloc);
    }

    function testFuzz_maxAllocationPerProvider_enforcesCapOnRatios(uint16 maxAlloc, uint256 ratioA) public {
        maxAlloc = uint16(bound(uint256(maxAlloc), 1, 10_000));
        ratioA = bound(ratioA, 0, 10_000);

        _deposit(alice, 10_000e6);
        vm.prank(owner);
        vault.setMaxAllocationPerProvider(maxAlloc);

        uint256 ratioB = 10_000 - ratioA;

        if (ratioA <= maxAlloc && ratioB <= maxAlloc) {
            _rebalance(ratioA, ratioB);
            assertEq(vault.targetAllocation(address(providerA)), ratioA);
        } else {
            _rebalanceExpectRevert(ratioA, ratioB, IErnVaultV2.AllocationExceedsMax.selector);
        }
    }

    function testFuzz_rebalanceCooldown_enforcedWithRandomTiming(uint256 cooldown, uint256 waitTime) public {
        cooldown = bound(cooldown, 24 hours, 30 days);
        waitTime = bound(waitTime, 0, 60 days);

        _deposit(alice, 10_000e6);
        _setGuardrails(0, cooldown);

        _rebalance(5000, 5000);
        _skipTime(waitTime);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 6000;
        ratios[1] = 4000;

        if (waitTime >= cooldown) {
            vm.prank(owner);
            vault.rebalance(ratios);
            assertEq(providerA.totalDeposited(), 6_000e6);
        } else {
            vm.prank(owner);
            vm.expectRevert(IErnVaultV2.RebalanceCooldown.selector);
            vault.rebalance(ratios);
        }
    }

    // ====================================================================
    // INVARIANT-STYLE PROPERTY TESTS
    // ====================================================================

    function testFuzz_invariant_noProviderExceedsMaxAllocAfterRebalance(uint256 ratioA) public {
        uint16 maxAlloc = 7000;
        ratioA = bound(ratioA, 0, 10_000);
        uint256 ratioB = 10_000 - ratioA;

        _deposit(alice, 10_000e6);
        vm.prank(owner);
        vault.setMaxAllocationPerProvider(maxAlloc);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = ratioA;
        ratios[1] = ratioB;

        // If either ratio exceeds max, rebalance must revert
        if (ratioA > maxAlloc || ratioB > maxAlloc) {
            vm.prank(owner);
            vm.expectRevert(IErnVaultV2.AllocationExceedsMax.selector);
            vault.rebalance(ratios);
        } else {
            vm.prank(owner);
            vault.rebalance(ratios);

            // Verify the invariant holds: no provider exceeds cap in terms of target ratio
            assertLe(vault.targetAllocation(address(providerA)), maxAlloc);
            assertLe(vault.targetAllocation(address(providerB)), maxAlloc);
        }
    }

    function testFuzz_invariant_consecutiveRebalancesSeparatedByCooldown(uint256 wait1, uint256 wait2) public {
        uint256 cooldown = 1 days;
        wait1 = bound(wait1, 0, 3 days);
        wait2 = bound(wait2, 0, 3 days);

        _deposit(alice, 10_000e6);
        _setGuardrails(0, cooldown);

        _rebalance(5000, 5000);
        uint256 ts1 = vm.getBlockTimestamp();

        _skipTime(wait1);

        uint256[] memory ratios2 = new uint256[](2);
        ratios2[0] = 6000;
        ratios2[1] = 4000;

        if (wait1 >= cooldown) {
            vm.prank(owner);
            vault.rebalance(ratios2);
            uint256 ts2 = vm.getBlockTimestamp();

            // Property: ts2 - ts1 >= cooldown
            assertGe(ts2 - ts1, cooldown);

            _skipTime(wait2);

            uint256[] memory ratios3 = new uint256[](2);
            ratios3[0] = 5000;
            ratios3[1] = 5000;

            if (wait2 >= cooldown) {
                vm.prank(owner);
                vault.rebalance(ratios3);
                uint256 ts3 = vm.getBlockTimestamp();
                assertGe(ts3 - ts2, cooldown);
            } else {
                vm.prank(owner);
                vm.expectRevert(IErnVaultV2.RebalanceCooldown.selector);
                vault.rebalance(ratios3);
            }
        } else {
            vm.prank(owner);
            vm.expectRevert(IErnVaultV2.RebalanceCooldown.selector);
            vault.rebalance(ratios2);
        }
    }
}
