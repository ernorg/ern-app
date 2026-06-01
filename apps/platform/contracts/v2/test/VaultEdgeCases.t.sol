// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

/// @title VaultEdgeCasesTest
/// @notice Tests for edge cases: 0% allocation provider, dust accumulation,
///         rounding direction, and other boundary conditions.
contract VaultEdgeCasesTest is BaseTest {
    // ========== 0% ALLOCATION ==========

    function test_deposit_afterRebalanceTo100_0() public {
        _deposit(alice, 10_000e6);

        // Rebalance to 100/0 — all funds to providerA
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 10_000;
        ratios[1] = 0;
        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(providerA.totalDeposited(), 10_000e6);
        assertEq(providerB.totalDeposited(), 0);

        // Bob deposits — all should go to providerA (100% allocation)
        _deposit(bob, 5_000e6);

        assertEq(providerA.totalDeposited(), 15_000e6, "all new deposits to providerA");
        assertEq(providerB.totalDeposited(), 0, "providerB stays at 0");
    }

    function test_withdraw_afterRebalanceTo100_0() public {
        _deposit(alice, 10_000e6);

        // Rebalance to 100/0
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 10_000;
        ratios[1] = 0;
        vm.prank(owner);
        vault.rebalance(ratios);

        // Withdraw proportionally — everything from providerA
        uint256 providerABefore = providerA.totalDeposited();
        _withdraw(alice, 5_000e6);

        assertEq(providerABefore - providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 0, "providerB remains at 0");
    }

    function test_deposit_withZeroAllocationProvider_getsNothingRouted() public {
        _deposit(alice, 10_000e6);

        // Rebalance to 0/100
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 0;
        ratios[1] = 10_000;
        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(providerA.totalDeposited(), 0);
        assertEq(providerB.totalDeposited(), 10_000e6);

        // New deposit goes only to providerB
        _deposit(bob, 5_000e6);
        assertEq(providerA.totalDeposited(), 0, "zero-alloc provider stays at 0");
        assertEq(providerB.totalDeposited(), 15_000e6, "100% to providerB");
    }

    function test_withdraw_fromZeroAllocProvider_proportionalPull() public {
        _deposit(alice, 10_000e6);

        // Rebalance to 0/100 — providerA empty
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 0;
        ratios[1] = 10_000;
        vm.prank(owner);
        vault.rebalance(ratios);

        // Withdraw — proportional pull sees providerA has 0 deposited
        _withdraw(alice, 5_000e6);

        assertEq(providerA.totalDeposited(), 0);
        assertEq(providerB.totalDeposited(), 5_000e6);
    }

    function test_rebalance_fromZero_backToNonZero() public {
        _deposit(alice, 10_000e6);

        // First move everything to providerA
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 10_000;
        ratios[1] = 0;
        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(providerB.totalDeposited(), 0);

        // Redistribute back to 50/50
        ratios[0] = 5_000;
        ratios[1] = 5_000;
        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 5_000e6);
    }

    function test_harvest_withZeroAllocProvider() public {
        _deposit(alice, 10_000e6);

        // Rebalance to 100/0 — providerB at 0% allocation
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 10_000;
        ratios[1] = 0;
        vm.prank(owner);
        vault.rebalance(ratios);

        // Simulate residual yield on providerB (0% alloc) — should still be harvestable
        assertEq(providerB.totalDeposited(), 0);
        usdc.mint(address(providerB), 100e6);
        providerB.simulateYield(100e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerB);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        assertGt(vault.rewardRate(), 0, "harvest from 0%-alloc provider should work");
    }

    // ========== DUST / ROUNDING ACROSS OPERATIONS ==========

    function test_dust_multipleSmallDeposits() public {
        // Many small deposits — dust accumulates and is routed to last provider
        for (uint256 i; i < 10; ++i) {
            _deposit(alice, 1e6); // 1 USDC each
        }

        uint256 totalInProviders = providerA.totalAssets() + providerB.totalAssets();
        assertEq(totalInProviders, 10e6, "all deposited USDC accounted for");
        assertEq(usdc.balanceOf(address(vault)), 0, "no USDC stuck in vault");
    }

    function test_dust_oddAmountSplit() public {
        // 7 USDC: 60% = 4.2, 40% = 2.8
        // Integer math: providerA gets 4, providerB gets 7-4 = 3 (remainder)
        _deposit(alice, 7e6);

        uint256 a = providerA.totalAssets();
        uint256 b = providerB.totalAssets();
        assertEq(a + b, 7e6, "no dust lost");
        assertEq(usdc.balanceOf(address(vault)), 0);
    }

    function test_dust_primeNumberDeposit() public {
        // 17 USDC: 60% = 10.2, 40% = 6.8
        // providerA gets 10, providerB gets 17-10 = 7
        _deposit(alice, 17e6);

        assertEq(providerA.totalAssets() + providerB.totalAssets(), 17e6);
        assertEq(usdc.balanceOf(address(vault)), 0);
    }

    function test_dust_1Wei_deposit() public {
        // Minimum possible deposit (1 wei of USDC)
        usdc.mint(alice, 1);
        uint256 shares = _deposit(alice, 1);

        // Should mint shares (virtual offset protects against inflation)
        assertGt(shares, 0, "1 wei deposit should still mint shares");
        assertEq(vault.totalAssets(), 1);

        // Verify the depositor can withdraw their 1 wei back
        uint256 maxW = vault.maxWithdraw(alice);
        assertEq(maxW, 1, "1 wei should be withdrawable");

        uint256 balBefore = usdc.balanceOf(alice);
        _withdraw(alice, 1);
        assertEq(usdc.balanceOf(alice) - balBefore, 1, "alice should receive 1 wei back");
        assertEq(vault.balanceOf(alice), 0, "alice should have 0 shares after full withdraw");
    }

    function test_dust_withdrawRounding_favorsProtocol() public {
        // Deposit enough so shares aren't trivially equal
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);

        // Simulate loss to create non-integer ratio (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(3e6);

        // previewWithdraw rounds up → burns slightly more shares (favor protocol)
        // Must compute preview BEFORE the withdrawal to compare at the same state
        uint256 previewShares = vault.previewWithdraw(1e6);
        uint256 sharesBurned = _withdraw(alice, 1e6);
        assertEq(sharesBurned, previewShares, "actual matches preview");
    }

    // ========== ROUNDING DIRECTION VERIFICATION ==========

    function test_roundingDirection_depositRoundsDown() public {
        _deposit(alice, 10_000e6);

        // Simulate loss to create non-integer share price (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(7e6);

        // previewDeposit uses convertToShares which rounds down (floor)
        uint256 shares1 = vault.previewDeposit(100e6);
        uint256 shares2 = vault.convertToShares(100e6);
        assertEq(shares1, shares2, "previewDeposit == convertToShares (both round down)");

        // Verify rounding direction: shares * price <= deposit amount
        uint256 assetsBack = vault.convertToAssets(shares1);
        assertLe(assetsBack, 100e6, "roundtrip must not create free assets");
    }

    function test_roundingDirection_withdrawRoundsUp() public {
        _deposit(alice, 10_000e6);

        // Simulate loss to create non-integer share price (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(7e6);

        // previewWithdraw rounds up — more shares burned to withdraw same assets
        uint256 sharesForWithdraw = vault.previewWithdraw(100e6);
        uint256 sharesFromConvert = vault.convertToShares(100e6);

        // previewWithdraw should round UP (ceil), convertToShares rounds DOWN (floor)
        assertGe(sharesForWithdraw, sharesFromConvert, "previewWithdraw >= convertToShares");
    }

    function test_roundingDirection_mintRoundsUp() public {
        _deposit(alice, 10_000e6);

        // Simulate loss to create non-integer share price (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(7e6);

        // previewMint rounds up — user pays more assets for the same shares
        uint256 assetsForMint = vault.previewMint(1_000e12);
        uint256 assetsFromConvert = vault.convertToAssets(1_000e12);

        assertGe(assetsForMint, assetsFromConvert, "previewMint >= convertToAssets");
    }

    function test_roundingDirection_redeemRoundsDown() public {
        _deposit(alice, 10_000e6);

        // Simulate loss to create non-integer share price (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(7e6);

        // previewRedeem uses convertToAssets which rounds down
        uint256 assets1 = vault.previewRedeem(1_000e12);
        uint256 assets2 = vault.convertToAssets(1_000e12);
        assertEq(assets1, assets2, "previewRedeem == convertToAssets (both round down)");
    }

    function testFuzz_roundtrip_sharesNeverIncrease(uint256 depositAmount) public {
        depositAmount = bound(depositAmount, 1e6, 50_000e6);
        _deposit(alice, depositAmount);

        // Simulate small loss to make ratio non-trivial (loss IS visible under min(deposited, assets))
        // Use a loss proportional to deposit to avoid underflow on small deposits
        uint256 lossAmount = depositAmount * 6000 / 10_000 / 10; // ~6% of providerA's share
        if (lossAmount > 0) providerA.simulateLoss(lossAmount);

        // Roundtrip: assets -> shares -> assets should not increase
        uint256 shares = vault.convertToShares(depositAmount);
        if (shares == 0) return;
        uint256 assetsBack = vault.convertToAssets(shares);
        assertLe(assetsBack, depositAmount, "roundtrip must not create value");
    }

    function testFuzz_roundtrip_assetsNeverIncrease(uint256 shares) public {
        _deposit(alice, 50_000e6);
        shares = bound(shares, 1, vault.balanceOf(alice));

        // Simulate loss to make ratio non-trivial (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(13e6);

        // Roundtrip: shares -> assets -> shares should not increase
        uint256 assets = vault.convertToAssets(shares);
        if (assets == 0) return;
        uint256 sharesBack = vault.convertToShares(assets);
        assertLe(sharesBack, shares, "roundtrip must not create shares");
    }

    // ========== ZERO TOTAL SUPPLY EDGE CASES ==========

    function test_emptyVault_depositAfterFullWithdraw() public {
        // Deposit and fully withdraw
        _deposit(alice, 10_000e6);
        _withdraw(alice, 10_000e6);

        assertEq(vault.totalSupply(), 0);
        assertEq(vault.totalAssets(), 0);

        // Second deposit should work normally at 1:1e6 ratio
        uint256 shares = _deposit(bob, 5_000e6);
        assertEq(shares, 5_000e12, "1:1e6 ratio on empty vault");
    }

    function test_emptyVault_previewDeposit_nonZero() public view {
        // When vault is empty, previewDeposit should still return valid shares
        uint256 shares = vault.previewDeposit(1_000e6);
        assertEq(shares, 1_000e12, "empty vault: 1:1e6 ratio");
    }

    function test_emptyVault_totalAssets_zero() public view {
        assertEq(vault.totalAssets(), 0);
    }

    function test_emptyVault_earned_zero() public view {
        assertEq(vault.earned(alice), 0);
    }

    // ========== MULTIPLE OPERATIONS SAME BLOCK ==========

    function test_multipleDeposits_sameBlock() public {
        vm.startPrank(alice);
        vault.deposit(1_000e6, alice);
        vault.deposit(2_000e6, alice);
        vault.deposit(3_000e6, alice);
        vm.stopPrank();

        assertEq(vault.balanceOf(alice), 6_000e12);
        assertEq(vault.totalAssets(), 6_000e6);
    }

    function test_depositAndWithdraw_sameBlock() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(alice);
        vault.deposit(5_000e6, alice);
        vault.withdraw(5_000e6, alice, alice);
        vm.stopPrank();

        assertEq(vault.balanceOf(alice), 10_000e12, "net effect: unchanged");
    }

    // ========== LARGE VALUE OPERATIONS ==========

    function test_largeDeposit_1BillionUSDC() public {
        uint256 amount = 1_000_000_000e6; // 1B USDC
        usdc.mint(alice, amount);
        vm.prank(alice);
        usdc.approve(address(vault), amount);

        uint256 shares = _deposit(alice, amount);

        assertGt(shares, 0);
        assertEq(vault.totalAssets(), amount);
    }

    function test_tinyDeposit_afterLargeDeposit() public {
        // Large deposit first
        uint256 large = 1_000_000e6; // 1M USDC
        usdc.mint(alice, large);
        vm.prank(alice);
        usdc.approve(address(vault), large);
        _deposit(alice, large);

        // Tiny deposit should still get shares
        uint256 shares = _deposit(bob, 1e6); // 1 USDC
        assertGt(shares, 0, "tiny deposit should still mint shares");
    }

    // ========== PROVIDER ROUNDING ==========

    /// @notice When a provider returns 1 wei less than requested (Aave-style rounding),
    ///         the provider covers the gap from its yield surplus and the vault withdrawal
    ///         still succeeds for the full amount.
    function test_withdraw_succeedsWhenProviderRoundsDown1Wei() public {
        uint256 depositAmount = 10_000e6;
        _deposit(alice, depositAmount);

        // Simulate yield so the provider has surplus to cover the 1-wei gap
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        // Enable rounding — _withdraw will burn 1 wei per call
        providerA.setRoundDown(true);

        // Alice withdraws — vault pulls from providers, each transfer is 1 wei short
        // but the provider's yield surplus covers it
        uint256 withdrawAmount = 1_000e6;
        uint256 balBefore = usdc.balanceOf(alice);
        _withdraw(alice, withdrawAmount);
        uint256 balAfter = usdc.balanceOf(alice);

        assertEq(balAfter - balBefore, withdrawAmount, "alice should receive exact withdrawal amount");
    }

    // ========== ALLOCATION STATUS AFTER OPERATIONS ==========
}
