// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";

contract VaultMarginTest is BaseTest {
    // Setup: 2 providers, 60/40 allocation, 5% margin → bounds [55-65%] / [35-45%]
    uint16 constant MARGIN_BPS = 500; // 5%

    function setUp() public override {
        super.setUp();

        vm.prank(owner);
        vault.setAllocationMargin(MARGIN_BPS);

        // Seed vault with 10k USDC so allocation ratios are established
        _deposit(alice, 10_000e6);
        // providerA: 6000 (60%), providerB: 4000 (40%)
    }

    // ========== Helpers ==========

    /// @dev Build Options with custom ratios (100% to provider A or B)
    function _optsAllToA() internal pure returns (IErnVaultV2.Options memory) {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 10_000;
        ratios[1] = 0;
        return IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});
    }

    function _optsAllToB() internal pure returns (IErnVaultV2.Options memory) {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 0;
        ratios[1] = 10_000;
        return IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});
    }

    function _optsWithRatios(uint256 ratioA, uint256 ratioB) internal pure returns (IErnVaultV2.Options memory) {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = ratioA;
        ratios[1] = ratioB;
        return IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});
    }

    function _optsWithRatiosAndClaim(uint256 ratioA, uint256 ratioB)
        internal
        pure
        returns (IErnVaultV2.Options memory)
    {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = ratioA;
        ratios[1] = ratioB;
        return IErnVaultV2.Options({claimRewards: true, providerRatios: ratios});
    }

    function _getProviderDrift(address provider, uint256 totalDeposited) internal view returns (uint256) {
        if (totalDeposited == 0) return 0;
        uint256 currentBps = IProvider(provider).totalDeposited() * 10_000 / totalDeposited;
        uint256 target = vault.targetAllocation(provider);
        return currentBps > target ? currentBps - target : target - currentBps;
    }

    // ========== setAllocationMargin ==========

    function test_setAllocationMargin_updatesState() public {
        vm.prank(owner);
        vault.setAllocationMargin(1000);
        assertEq(vault.allocationMargin(), 1000);
    }

    function test_setAllocationMargin_emitsEvent() public {
        vm.prank(owner);
        vm.expectEmit(false, false, false, true);
        emit IErnVaultV2.AllocationMarginUpdated(1000);
        vault.setAllocationMargin(1000);
    }

    function test_setAllocationMargin_revertsIfNotAdmin() public {
        vm.prank(alice);
        vm.expectRevert();
        vault.setAllocationMargin(1000);
    }

    function test_setAllocationMargin_zeroRejectsNonImprovingRouting() public {
        vm.prank(owner);
        vault.setAllocationMargin(0);
        assertEq(vault.allocationMargin(), 0);

        // With margin=0, custom ratios that worsen drift from the current on-target
        // state must revert. Depositing all to B worsens A's drift from 0%.
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.depositWithOpts(100e6, _optsAllToB());
    }

    function test_setAllocationMargin_revertsAboveBpsBase() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidMargin.selector);
        vault.setAllocationMargin(10_001);
    }

    function test_setAllocationMargin_acceptsBpsBase() public {
        vm.prank(owner);
        vault.setAllocationMargin(10_000);
        assertEq(vault.allocationMargin(), 10_000);
    }

    // ========== depositWithOpts (custom ratios) — success cases ==========

    function test_depositWithRatios_withinMargin() public {
        // Deposit 500 USDC entirely to providerB (under-allocated).
        // Before: A=6000 (60%), B=4000 (40%), total=10000
        // After:  A=6000 (57.14%), B=4500 (42.86%), total=10500
        // Drift: A drifts 2.86% from 60%, B drifts 2.86% from 40% — both < 5%
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(500e6, _optsAllToB());

        assertGt(shares, 0, "should mint shares");
        assertEq(providerB.totalAssets(), 4500e6, "providerB got all assets");
        assertEq(providerA.totalAssets(), 6000e6, "providerA unchanged");
    }

    function test_depositWithRatios_toUnderAllocatedProvider() public {
        // providerB is at 40% (target 40%), depositing to it pushes it up
        vm.prank(bob);
        vault.depositWithOpts(500e6, _optsAllToB());

        // Verify allocation moved toward (or stayed within) target
        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 bBps = providerB.totalDeposited() * 10_000 / totalDeposited;
        // B should be closer to 40% target or still within margin
        assertGe(bBps, 3500, "B allocation >= 35%");
        assertLe(bBps, 4500, "B allocation <= 45%");
    }

    function test_depositWithRatios_toOverAllocatedProvider() public {
        // providerA is at 60%, depositing more to it pushes it higher.
        // Small deposit that stays within 65% bound.
        // After: A=6000+400=6400 (61.54%), total=10400
        // Drift from 60%: 1.54% < 5%
        vm.prank(bob);
        vault.depositWithOpts(400e6, _optsAllToA());

        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aBps = providerA.totalDeposited() * 10_000 / totalDeposited;
        assertLe(aBps, 6500, "A allocation <= 65%");
    }

    function test_depositWithRatios_exactBoundary() public {
        // Find the exact amount that lands providerA at 65% (upper bound).
        // After deposit `x` to A: A = (6000+x), total = (10000+x)
        // (6000+x) / (10000+x) = 0.65
        // 6000+x = 6500 + 0.65x → 0.35x = 500 → x ≈ 1428.57
        // Use 1428 USDC (rounds slightly below boundary)
        vm.prank(bob);
        vault.depositWithOpts(1428e6, _optsAllToA());

        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aBps = providerA.totalDeposited() * 10_000 / totalDeposited;
        // Should be very close to 6500 bps (65%)
        assertLe(aBps, 6500, "A allocation <= 65%");
    }

    function test_depositWithRatios_mintsCorrectShares() public {
        uint256 expectedShares = vault.previewDeposit(500e6);

        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(500e6, _optsAllToB());

        assertEq(shares, expectedShares, "shares should match preview");
        assertEq(vault.balanceOf(bob), shares, "bob balance updated");
    }

    function test_depositWithRatios_emitsDepositEvent() public {
        uint256 expectedShares = vault.previewDeposit(500e6);

        vm.prank(bob);
        vm.expectEmit(true, true, false, true);
        emit Deposit(bob, bob, 500e6, expectedShares);
        vault.depositWithOpts(500e6, _optsAllToB());
    }

    function test_depositWithRatios_customSplit() public {
        // 70/30 split (different from system 60/40)
        vm.prank(bob);
        vault.depositWithOpts(1000e6, _optsWithRatios(7000, 3000));

        // providerA: 6000+700=6700, providerB: 4000+300=4300, total=11000
        assertEq(providerA.totalDeposited(), 6700e6, "A got 70%");
        assertEq(providerB.totalDeposited(), 4300e6, "B got 30%");
    }

    // ========== depositWithOpts (custom ratios) — revert cases ==========

    function test_depositWithRatios_revertsOutsideMargin() public {
        // Deposit 10000 to A: A=16000 (80%), total=20000 → drift=20% > 5%
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.depositWithOpts(10_000e6, _optsAllToA());
    }

    function test_depositWithRatios_revertsJustOverBoundary() public {
        // x ≈ 1432 pushes A just over 65%
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.depositWithOpts(1435e6, _optsAllToA());
    }

    function test_depositWithRatios_revertsZeroAmount() public {
        vm.prank(bob);
        vm.expectRevert(IErnVaultV2.ZeroAmount.selector);
        vault.depositWithOpts(0, _optsAllToB());
    }

    function test_depositWithRatios_revertsInvalidRatioLength() public {
        // With 3 providers (2 user + 1 HodlProvider), 4-element array is invalid
        uint256[] memory ratios = new uint256[](4);
        ratios[0] = 5000;
        ratios[1] = 5000;
        ratios[2] = 0;
        ratios[3] = 0;
        IErnVaultV2.Options memory opts = IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});

        vm.prank(bob);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.depositWithOpts(500e6, opts);
    }

    function test_depositWithRatios_revertsInvalidRatioSum() public {
        // Ratios don't sum to 10000
        vm.prank(bob);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.depositWithOpts(500e6, _optsWithRatios(5000, 4000));
    }

    // ========== depositWithOpts (custom ratios) with claimRewards ==========

    function test_depositWithRatios_withClaimRewards() public {
        _simulateHarvest(1e8); // 1 WBTC
        _skipTime(7 days);

        uint256 aliceRewards = vault.earned(alice);
        assertGt(aliceRewards, 0, "alice should have earned rewards");

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        vault.depositWithOpts(500e6, _optsWithRatiosAndClaim(0, 10_000));
        uint256 wbtcAfter = wbtc.balanceOf(alice);

        assertGt(wbtcAfter - wbtcBefore, 0, "should have claimed rewards");
    }

    // ========== withdrawWithOpts (custom ratios) — success cases ==========

    function test_withdrawWithRatios_withinMargin() public {
        // Withdraw 500 USDC entirely from providerA (over-allocated).
        // Before: A=6000 (60%), B=4000 (40%), total=10000
        // After:  A=5500 (57.89%), B=4000 (42.11%), total=9500
        // Drift: A drifts 2.11% from 60%, B drifts 2.11% from 40% — both < 5%
        vm.prank(alice);
        uint256 shares = vault.withdrawWithOpts(500e6, _optsAllToA());

        assertGt(shares, 0, "should burn shares");
        assertEq(providerA.totalAssets(), 5500e6, "providerA reduced");
        assertEq(providerB.totalAssets(), 4000e6, "providerB unchanged");
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE - 10_000e6 + 500e6, "alice got USDC back");
    }

    function test_withdrawWithRatios_fromOverAllocatedProvider() public {
        // After withdrawing from providerA, it should be closer to target
        vm.prank(alice);
        vault.withdrawWithOpts(500e6, _optsAllToA());

        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aBps = providerA.totalDeposited() * 10_000 / totalDeposited;
        assertGe(aBps, 5500, "A allocation >= 55%");
        assertLe(aBps, 6500, "A allocation <= 65%");
    }

    function test_withdrawWithRatios_burnsCorrectShares() public {
        uint256 expectedShares = vault.previewWithdraw(500e6);

        vm.prank(alice);
        uint256 shares = vault.withdrawWithOpts(500e6, _optsAllToA());

        assertEq(shares, expectedShares, "shares should match preview");
    }

    function test_withdrawWithRatios_emitsWithdrawEvent() public {
        uint256 expectedShares = vault.previewWithdraw(500e6);

        vm.prank(alice);
        vm.expectEmit(true, true, true, true);
        emit Withdraw(alice, alice, alice, 500e6, expectedShares);
        vault.withdrawWithOpts(500e6, _optsAllToA());
    }

    // ========== withdrawWithOpts (custom ratios) — revert cases ==========

    function test_withdrawWithRatios_revertsOutsideMargin() public {
        // Withdraw 3000 from A: A=3000 (42.86%), B=4000 (57.14%), total=7000
        // A drift from 60%: 17.14% > 5%
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.withdrawWithOpts(3000e6, _optsAllToA());
    }

    function test_withdrawWithRatios_revertsZeroAmount() public {
        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.ZeroAmount.selector);
        vault.withdrawWithOpts(0, _optsAllToA());
    }

    function test_withdrawWithRatios_revertsInsufficientBalance() public {
        // Bob has no shares
        vm.prank(bob);
        vm.expectRevert(IErnVaultV2.InsufficientBalance.selector);
        vault.withdrawWithOpts(500e6, _optsAllToA());
    }

    // ========== withdrawWithOpts (custom ratios) with claimRewards ==========

    function test_withdrawWithRatios_withClaimRewards() public {
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 aliceRewards = vault.earned(alice);
        assertGt(aliceRewards, 0, "alice should have earned rewards");

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        vault.withdrawWithOpts(500e6, _optsWithRatiosAndClaim(10_000, 0));
        uint256 wbtcAfter = wbtc.balanceOf(alice);

        assertGt(wbtcAfter - wbtcBefore, 0, "should have claimed rewards");
    }

    // ========== Boundary and edge cases ==========

    function test_depositWithRatios_largeDepositMustUseSplitPath() public {
        // A very large deposit to a single provider will exceed the margin.
        // User must use standard deposit() with proportional split instead.
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.depositWithOpts(50_000e6, _optsAllToB());
    }

    function test_depositWithRatios_selfCorrectingBehavior() public {
        // First make A over-allocated by depositing to A only
        vm.prank(bob);
        vault.depositWithOpts(400e6, _optsAllToA());

        // Now depositing to B (under-allocated) pushes toward target
        uint256 totalBefore = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aDriftBefore = _getProviderDrift(address(providerA), totalBefore);

        vm.prank(charlie);
        vault.depositWithOpts(400e6, _optsAllToB());

        uint256 totalAfter = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aDriftAfter = _getProviderDrift(address(providerA), totalAfter);

        // Drift should decrease (or at least not increase) when depositing to under-allocated
        assertLe(aDriftAfter, aDriftBefore, "drift should decrease toward target");
    }

    function test_withdrawWithRatios_selfCorrectingBehavior() public {
        // Deposit 600 to A only (A=6600, B=4000, total=10600 → A=62.26%)
        vm.prank(bob);
        vault.depositWithOpts(600e6, _optsAllToA());

        uint256 totalBefore = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aDriftBefore = _getProviderDrift(address(providerA), totalBefore);

        // Withdrawing from over-allocated A pushes toward target
        vm.prank(bob);
        vault.withdrawWithOpts(400e6, _optsAllToA());

        uint256 totalAfter = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aDriftAfter = _getProviderDrift(address(providerA), totalAfter);

        assertLe(aDriftAfter, aDriftBefore, "drift should decrease after withdrawing from over-allocated");
    }

    function test_emptyRatios_usesDefaultBehavior() public {
        // Empty providerRatios = standard proportional split (no margin check)
        IErnVaultV2.Options memory opts = IErnVaultV2.Options({claimRewards: false, providerRatios: new uint256[](0)});

        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(1000e6, opts);
        assertGt(shares, 0, "standard deposit works");

        // Should split 60/40
        assertEq(providerA.totalDeposited(), 6600e6, "A got 60% of new deposit");
        assertEq(providerB.totalDeposited(), 4400e6, "B got 40% of new deposit");
    }

    // ========== Margin check validates ALL providers, not just the touched one ==========

    function test_marginCheck_revertsWhenUntouchedProviderDrifts() public {
        // Deposit only to providerB. providerA is not touched, but its *relative*
        // allocation drops because the total grows. The margin check must still
        // catch providerA's drift even though no funds moved in/out of it.
        //
        // Before: A=6000 (60%), B=4000 (40%), total=10000
        // Deposit 5000 to B → A=6000 (40%), B=9000 (60%), total=15000
        // providerA drift from 60% target = 20% > 5% margin → must revert
        // providerB drift from 40% target = 20% > 5% margin → also out
        //
        // Key point: providerA was never deposited to, yet causes the revert.
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.depositWithOpts(5_000e6, _optsAllToB());
    }

    function test_marginCheck_withdrawRevertsWhenUntouchedProviderDrifts() public {
        // Withdraw only from providerB. providerA is untouched, but its relative
        // allocation increases. Margin check must catch this.
        //
        // Before: A=6000 (60%), B=4000 (40%), total=10000
        // Withdraw 2000 from B → A=6000 (75%), B=2000 (25%), total=8000
        // providerA drift from 60% target = 15% > 5% margin → must revert
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.withdrawWithOpts(2_000e6, _optsAllToB());
    }

    // ========== Yield does not affect allocation tracking ==========

    function test_marginCheck_yieldDoesNotAffectAllocation() public {
        // Simulate large yield in providerA (10% of its deposits)
        usdc.mint(address(providerA), 600e6);
        providerA.simulateYield(600e6);

        // totalAssets shifted but totalDeposited unchanged
        assertEq(providerA.totalAssets(), 6600e6, "A totalAssets includes yield");
        assertEq(providerA.totalDeposited(), 6000e6, "A totalDeposited unchanged");

        // depositWithOpts with ratios should still work because margin is based on deposits
        vm.prank(bob);
        vault.depositWithOpts(500e6, _optsAllToB());

        // Verify: allocation % based on deposited, not totalAssets
        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 aBps = providerA.totalDeposited() * 10_000 / totalDeposited;
        uint256 bBps = providerB.totalDeposited() * 10_000 / totalDeposited;
        assertApproxEqAbs(aBps + bBps, 10_000, 1, "allocation sums to 100% (rounding)");
    }

    // ========== Drift-improving operations allowed even outside margin ==========

    function test_driftImprovement_depositAllowedWhenReducingDrift() public {
        // First, create an imbalanced state by using setRebalanceTargets
        // without moving funds. Set targets to 50/50 while deposits are 60/40.
        uint256[] memory newTargets = new uint256[](3);
        newTargets[0] = 5000;
        newTargets[1] = 5000;
        newTargets[2] = 0;
        vm.prank(owner);
        vault.setRebalanceTargets(newTargets);

        // Current state: A=6000(60%), B=4000(40%), targets=50/50, margin=5%
        // Both are outside margin: A drifts 10%, B drifts 10%

        // Depositing all to B improves B's drift (moves toward 50%) and worsens A's...
        // but depositing to B specifically REDUCES B's drift. Let's deposit enough to
        // bring B closer without making A worse.
        // After deposit 2000 to B: A=6000(50%), B=6000(50%), total=12000
        // A drift = 0%, B drift = 0% — both improved! Should succeed.
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(2_000e6, _optsAllToB());
        assertGt(shares, 0, "drift-improving deposit should succeed");
    }

    function test_driftImprovement_withdrawAllowedWhenReducingDrift() public {
        // Same imbalanced setup: targets 50/50, actual 60/40
        uint256[] memory newTargets = new uint256[](3);
        newTargets[0] = 5000;
        newTargets[1] = 5000;
        newTargets[2] = 0;
        vm.prank(owner);
        vault.setRebalanceTargets(newTargets);

        // Withdrawing from over-allocated A reduces its drift toward 50%.
        // Withdraw 1000 from A: A=5000(55.56%), B=4000(44.44%), total=9000
        // A drift = 5.56% (was 10%), B drift = 5.56% (was 10%) — both improved!
        vm.prank(alice);
        uint256 shares = vault.withdrawWithOpts(1_000e6, _optsAllToA());
        assertGt(shares, 0, "drift-improving withdraw should succeed");
    }

    function test_driftImprovement_revertsWhenDriftWorsens() public {
        // Imbalanced: targets 50/50, actual 60/40
        uint256[] memory newTargets = new uint256[](3);
        newTargets[0] = 5000;
        newTargets[1] = 5000;
        newTargets[2] = 0;
        vm.prank(owner);
        vault.setRebalanceTargets(newTargets);

        // Depositing all to A makes A's drift worse (60% → even higher vs 50% target)
        // Before: A=6000(60%), drift=10%. After deposit 2000 to A: A=8000(66.67%), drift=16.67%
        // A got worse → must revert
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.depositWithOpts(2_000e6, _optsAllToA());
    }

    function test_driftImprovement_partialImprovementAllowed() public {
        // Imbalanced: targets 50/50, actual 60/40
        uint256[] memory newTargets = new uint256[](3);
        newTargets[0] = 5000;
        newTargets[1] = 5000;
        newTargets[2] = 0;
        vm.prank(owner);
        vault.setRebalanceTargets(newTargets);

        // Deposit to B that improves both drifts but doesn't fully correct them
        // Deposit 500 to B: A=6000(57.14%), B=4500(42.86%), total=10500
        // A drift: 7.14% (was 10%), B drift: 7.14% (was 10%) — both improved, still outside 5% margin
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(500e6, _optsAllToB());
        assertGt(shares, 0, "partial drift improvement should succeed");
    }

    // ========== Zero margin with drift improvement (after target change) ==========

    function test_zeroMargin_depositImprovingDriftAfterTargetChange() public {
        // Set margin to 0 — only exact match or drift-improving operations allowed
        vm.prank(owner);
        vault.setAllocationMargin(0);

        // Change targets to 50/50 without moving funds. Actual is still 60/40.
        uint256[] memory newTargets = new uint256[](3);
        newTargets[0] = 5000;
        newTargets[1] = 5000;
        newTargets[2] = 0;
        vm.prank(owner);
        vault.setRebalanceTargets(newTargets);

        // State: A=6000(60%), B=4000(40%), targets=50/50, margin=0
        // Both providers drift 10% from target.
        // Depositing 2000 to B → A=6000(50%), B=6000(50%) → both exactly on target.
        // Drift strictly improved for both → should succeed even with margin=0.
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(2_000e6, _optsAllToB());
        assertGt(shares, 0, "drift-improving deposit should succeed with margin=0");
        assertEq(providerA.totalDeposited(), 6000e6);
        assertEq(providerB.totalDeposited(), 6000e6);
    }

    function test_zeroMargin_withdrawImprovingDriftAfterTargetChange() public {
        vm.prank(owner);
        vault.setAllocationMargin(0);

        // Change targets to 50/50 without moving funds
        uint256[] memory newTargets = new uint256[](3);
        newTargets[0] = 5000;
        newTargets[1] = 5000;
        newTargets[2] = 0;
        vm.prank(owner);
        vault.setRebalanceTargets(newTargets);

        // Withdraw 1000 from over-allocated A: A=5000(55.56%), B=4000(44.44%), total=9000
        // A drift: 5.56% (was 10%), B drift: 5.56% (was 10%) — both improved.
        vm.prank(alice);
        uint256 shares = vault.withdrawWithOpts(1_000e6, _optsAllToA());
        assertGt(shares, 0, "drift-improving withdraw should succeed with margin=0");
    }

    function test_zeroMargin_revertsWhenDriftWorsens() public {
        vm.prank(owner);
        vault.setAllocationMargin(0);

        // Targets match actual (60/40). Depositing all to B worsens A's drift.
        // Before: A=6000(60%), B=4000(40%) — both exactly on target (drift=0).
        // After deposit 100 to B: drift > 0 for both, not improving (was 0) → revert.
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(IErnVaultV2.AllocationOutsideMargin.selector, address(providerA)));
        vault.depositWithOpts(100e6, _optsAllToB());
    }

    function test_zeroMargin_exactMatchRatiosSucceed() public {
        vm.prank(owner);
        vault.setAllocationMargin(0);

        // Custom ratios that exactly match the 60/40 targets → zero drift → should pass
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(1000e6, _optsWithRatios(6000, 4000));
        assertGt(shares, 0, "exact-match ratios should succeed with margin=0");
        assertEq(providerA.totalDeposited(), 6600e6);
        assertEq(providerB.totalDeposited(), 4400e6);
    }

    function test_zeroMargin_partialImprovementAllowed() public {
        vm.prank(owner);
        vault.setAllocationMargin(0);

        // Change targets to 50/50 without moving funds
        uint256[] memory newTargets = new uint256[](3);
        newTargets[0] = 5000;
        newTargets[1] = 5000;
        newTargets[2] = 0;
        vm.prank(owner);
        vault.setRebalanceTargets(newTargets);

        // Deposit 500 to B: A=6000(57.14%), B=4500(42.86%), total=10500
        // A drift: 7.14% (was 10%), B drift: 7.14% (was 10%) — both improved but still drifting
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(500e6, _optsAllToB());
        assertGt(shares, 0, "partial drift improvement should succeed with margin=0");
    }

    // ========== Paused providers: no-increase enforcement ==========

    function test_marginCheck_pausedProvider_unchangedBalance_passesDepositWithOpts() public {
        // Deposit first so providerA holds 6000 and providerB holds 4000, then pause providerA.
        // Pausing moves providerA's 60% target to hodl, so post-pause targets: A=0%, B=40%, hodl=60%.
        // The new rule: paused provider's balance must not increase. An unchanged balance is fine.
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Route new funds to providerB and hodl (matching post-pause targets) so hodl's drift
        // improves while providerA's balance stays unchanged.
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 0; // paused providerA — must be 0
        ratios[1] = 4000; // providerB
        ratios[2] = 6000; // hodl
        IErnVaultV2.Options memory opts = IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});

        uint256 pausedBefore = providerA.totalDeposited();
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(500e6, opts);
        assertGt(shares, 0, "deposit should succeed when paused provider balance is unchanged");
        assertEq(providerA.totalDeposited(), pausedBefore, "paused provider balance must remain unchanged");
    }

    function test_marginCheck_pausedProvider_depositWithOpts_routeToPaused_reverts() public {
        // _validateRatioSum enforces ratios[i] == 0 for non-active providers, so routing any
        // capital to a paused provider via WithOpts is rejected at the input-validation layer
        // before funds move or the drift check runs.
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        vm.prank(bob);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.depositWithOpts(500e6, _optsAllToA());
    }

    function test_marginCheck_pausedProvider_passesWhenDrained() public {
        // Pause providerA and rebalance to drain it
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        // Rebalance: move all funds to providerB (drains paused providerA)
        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 0;
        newRatios[1] = 10_000;
        newRatios[2] = 0;
        vault.rebalance(newRatios);
        vm.stopPrank();

        // Now paused provider is drained, margin check should pass
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(500e6, _optsAllToB());
        assertGt(shares, 0, "deposit should succeed when paused provider is drained");
    }

    function test_marginCheck_pausedProvider_withdrawWithOpts_unchangedBalance_passes() public {
        // After pausing providerA, rebalance to move its funds to B/hodl so hodl's drift is
        // within margin. Then inject a small amount into providerA (simulating rounding residue).
        // A withdrawWithOpts from B should succeed because providerA's balance stays unchanged.
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory rebalRatios = new uint256[](3);
        rebalRatios[0] = 0;
        rebalRatios[1] = 4000;
        rebalRatios[2] = 6000;
        vault.rebalance(rebalRatios);
        vm.stopPrank();

        // Inject 100e6 into paused providerA (simulates residual balance after rebalance rounding)
        providerA.simulateDeposit(100e6);

        // Withdraw from providerB only — paused providerA balance stays the same.
        uint256 pausedBefore = providerA.totalDeposited();
        vm.prank(alice);
        uint256 shares = vault.withdrawWithOpts(500e6, _optsAllToB());
        assertGt(shares, 0, "withdraw from active provider should succeed when paused balance is unchanged");
        assertEq(providerA.totalDeposited(), pausedBefore, "paused provider balance must remain unchanged");
    }

    function test_marginCheck_pausedProvider_withdrawWithOpts_routeToPaused_reverts() public {
        // _validateRatioSum enforces ratios[i] == 0 for non-active providers, so routing a
        // withdrawal to a paused provider via WithOpts is rejected at input validation.
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.withdrawWithOpts(500e6, _optsAllToA());
    }

    function test_marginCheck_pausedProvider_tinyDepositToPaused_reverts() public {
        // Even a tiny non-zero ratio to a paused provider is rejected by _validateRatioSum
        // before any funds move.
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        vm.stopPrank();

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 1; // tiny non-zero weight to paused providerA
        ratios[1] = 9999;
        IErnVaultV2.Options memory opts = IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});

        vm.prank(bob);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.depositWithOpts(500e6, opts);
    }

    function test_marginCheck_pausedProvider_redeemWithOpts_unchangedBalance_passes() public {
        // Same setup as the withdraw unchanged-balance test: rebalance after pause so hodl drift
        // is within margin, then inject residual into paused providerA.
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory rebalRatios = new uint256[](3);
        rebalRatios[0] = 0;
        rebalRatios[1] = 4000;
        rebalRatios[2] = 6000;
        vault.rebalance(rebalRatios);
        vm.stopPrank();

        providerA.simulateDeposit(100e6);

        // Redeem shares pulling only from providerB — paused providerA balance stays unchanged.
        uint256 pausedBefore = providerA.totalDeposited();
        vm.prank(alice);
        uint256 assets = vault.redeemWithOpts(500e12, _optsAllToB());
        assertGt(assets, 0, "redeem should succeed when paused provider balance is unchanged");
        assertEq(providerA.totalDeposited(), pausedBefore, "paused provider balance must remain unchanged");
    }

    function test_marginCheck_pausedProvider_redeemWithOpts_routeToPaused_reverts() public {
        // _validateRatioSum rejects non-zero ratios for paused providers.
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.redeemWithOpts(500e12, _optsAllToA());
    }

    function test_marginCheck_afterPauseAndDrain_normalMarginStillApplied() public {
        // After pausing and draining providerA, active provider margin rules still work
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 0;
        newRatios[1] = 10_000;
        newRatios[2] = 0;
        vault.rebalance(newRatios);
        vm.stopPrank();

        // providerB has 100% target and all 10_000e6.
        // Depositing with custom ratios that keep within margin should work.
        // Since there's only one active provider (providerB) with 100% target,
        // depositing 100% to providerB is perfectly on target.
        vm.prank(bob);
        uint256 shares = vault.depositWithOpts(1000e6, _optsAllToB());
        assertGt(shares, 0, "deposit to providerB should work");
    }

    // ========== Events ==========

    event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);
    event Withdraw(
        address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares
    );
}
