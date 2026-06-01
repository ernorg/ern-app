// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

contract VaultWithdrawTest is BaseTest {
    // With DECIMALS_OFFSET=6, shares = assets * 1e6 at 1:1 price.

    function test_withdraw_basic() public {
        _deposit(alice, 10_000e6);
        uint256 sharesBurned = _withdraw(alice, 5_000e6);

        assertEq(sharesBurned, 5_000e12);
        assertEq(vault.balanceOf(alice), 5_000e12);
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE - 10_000e6 + 5_000e6);
        assertEq(vault.totalAssets(), 5_000e6);
    }

    function test_withdraw_all() public {
        _deposit(alice, 10_000e6);
        _withdraw(alice, 10_000e6);

        assertEq(vault.balanceOf(alice), 0);
        assertEq(vault.totalSupply(), 0);
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE);
    }

    function test_withdraw_zeroAmount_reverts() public {
        _deposit(alice, 10_000e6);
        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.ZeroAmount.selector);
        vault.withdraw(0, alice, alice);
    }

    function test_withdraw_insufficientBalance_reverts() public {
        _deposit(alice, 10_000e6);
        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.InsufficientBalance.selector);
        vault.withdraw(20_000e6, alice, alice);
    }

    function test_withdraw_afterYield_sharePriceUnchanged() public {
        _deposit(alice, 10_000e6);

        // Simulate 500 USDC of yield in providerA (< 10% of 6000)
        usdc.mint(address(providerA), 500e6);
        providerA.simulateYield(500e6);

        // Under min(deposited, assets), yield is invisible to share price
        assertEq(vault.totalAssets(), 10_000e6, "totalAssets capped at totalDeposited (yield invisible)");
        // 10_000e12 shares still worth 10_000e6 assets (yield invisible)
        assertApproxEqAbs(vault.convertToAssets(10_000e12), 10_000e6, 1);

        // Can withdraw the deposited amount without issue
        _withdraw(alice, 9_000e6);

        // Alice got her 9000 USDC back
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE - 10_000e6 + 9_000e6);
        // Remaining shares still have value (1000e6 worth)
        assertGt(vault.convertToAssets(vault.balanceOf(alice)), 0);
    }

    function test_withdraw_proportionalPull() public {
        _deposit(alice, 10_000e6);

        // ProviderA has 6000, providerB has 4000
        uint256 providerABefore = providerA.totalAssets();
        uint256 providerBBefore = providerB.totalAssets();

        _withdraw(alice, 5_000e6);

        uint256 providerAAfter = providerA.totalAssets();
        uint256 providerBAfter = providerB.totalAssets();

        uint256 pulledFromA = providerABefore - providerAAfter;
        uint256 pulledFromB = providerBBefore - providerBAfter;

        assertEq(pulledFromA + pulledFromB, 5_000e6, "total pulled should equal requested");
        // Pulled proportionally to holdings
        assertApproxEqAbs(pulledFromA, 3_000e6, 1, "~60% from providerA");
        assertApproxEqAbs(pulledFromB, 2_000e6, 1, "~40% from providerB");
    }

    function test_withdraw_withRatios_singleProvider() public {
        _deposit(alice, 10_000e6);

        // Enable margin for custom ratios
        vm.prank(owner);
        vault.setAllocationMargin(500);

        uint256 providerBBefore = providerB.totalAssets();

        // Withdraw 500 entirely from providerB via custom ratios
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 0;
        ratios[1] = 10_000;
        _withdrawWithRatios(alice, 500e6, ratios);
        uint256 providerBAfter = providerB.totalAssets();

        assertEq(providerBBefore - providerBAfter, 500e6, "should pull from specified provider");
    }

    function test_withdraw_withClaimRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        assertGt(vault.earned(alice), 0);

        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        vault.withdrawWithOpts(5_000e6, opts);

        assertGt(wbtc.balanceOf(alice) - wbtcBefore, 0, "should have claimed rewards");
    }

    function test_redeem_basic() public {
        _deposit(alice, 10_000e6);
        uint256 assets = _redeem(alice, 5_000e12);

        assertEq(assets, 5_000e6);
        assertEq(vault.balanceOf(alice), 5_000e12);
    }

    function test_redeem_afterYield() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);

        // Simulate small yield (within sanity check threshold)
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        // Under min(deposited, assets), yield is invisible — previewRedeem unchanged
        uint256 preview = vault.previewRedeem(5_000e12);
        assertEq(preview, 5_000e6, "shares worth same after yield (yield invisible)");

        // Redeem a small amount of shares — returns exactly deposited per share
        uint256 assets = _redeem(alice, 1_000e12);
        assertEq(assets, 1_000e6, "redeemed exactly deposited per share (yield invisible)");
    }

    // ========== ERC4626 standard entry points ==========

    function test_withdraw_ERC4626_standard() public {
        _deposit(alice, 10_000e6);

        vm.prank(alice);
        uint256 shares = vault.withdraw(5_000e6, alice, alice);
        assertEq(shares, 5_000e12);
    }

    function test_withdraw_ERC4626_differentReceiver() public {
        _deposit(alice, 10_000e6);

        uint256 bobUsdcBefore = usdc.balanceOf(bob);
        vm.prank(alice);
        vault.withdraw(5_000e6, bob, alice);

        assertEq(usdc.balanceOf(bob) - bobUsdcBefore, 5_000e6, "bob receives assets");
        assertEq(vault.balanceOf(alice), 5_000e12, "alice shares burned");
    }

    function test_withdraw_ERC4626_withAllowance() public {
        _deposit(alice, 10_000e6);

        vm.prank(alice);
        vault.approve(bob, type(uint256).max); // approve unlimited

        vm.prank(bob);
        vault.withdraw(5_000e6, bob, alice);

        assertEq(vault.balanceOf(alice), 5_000e12);
    }

    function test_withdraw_ERC4626_noAllowance_reverts() public {
        _deposit(alice, 10_000e6);

        uint256 requiredShares = vault.previewWithdraw(5_000e6);
        vm.prank(bob);
        vm.expectRevert(
            abi.encodeWithSignature("ERC20InsufficientAllowance(address,uint256,uint256)", bob, 0, requiredShares)
        );
        vault.withdraw(5_000e6, bob, alice);
    }

    function test_redeem_ERC4626_standard() public {
        _deposit(alice, 10_000e6);

        vm.prank(alice);
        uint256 assets = vault.redeem(5_000e12, alice, alice);
        assertEq(assets, 5_000e6);
    }

    function test_withdraw_afterLargeSkewedYield() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);

        // providerA deposited: 12,000 (60% of 20k), providerB deposited: 8,000 (40% of 20k)
        // Add 15,000 yield to providerA only → providerA totalAssets=27,000, totalDeposited=12,000
        usdc.mint(address(providerA), 15_000e6);
        providerA.simulateYield(15_000e6);

        // Under min(deposited, assets), yield is invisible to vault totalAssets
        assertEq(vault.totalAssets(), 20_000e6, "totalAssets capped at totalDeposited (yield invisible)");

        // Alice owns 50% of shares (10k out of 20k total supply), so maxWithdraw = 10k
        // Withdraw 10,000 USDC (alice's full share at 1:1 ratio)
        uint256 withdrawAmount = 10_000e6;

        uint256 aliceUsdcBefore = usdc.balanceOf(alice);
        uint256 sharesBurned = _withdraw(alice, withdrawAmount);

        assertGt(sharesBurned, 0, "should burn shares on withdrawal after yield");
        assertEq(usdc.balanceOf(alice) - aliceUsdcBefore, withdrawAmount, "alice should receive requested assets");
    }

    function test_withdraw_proportional_afterSkewedYield() public {
        _deposit(alice, 10_000e6);

        // providerA deposited: 6,000, providerB deposited: 4,000
        // Add 10,000 yield to providerA → providerA totalAssets=16,000 but totalDeposited=6,000
        usdc.mint(address(providerA), 10_000e6);
        providerA.simulateYield(10_000e6);

        // Proportional withdrawal based on deposits (60/40)
        uint256 aliceUsdcBefore = usdc.balanceOf(alice);
        _withdraw(alice, 5_000e6);

        assertEq(usdc.balanceOf(alice) - aliceUsdcBefore, 5_000e6, "should receive full amount");
        // Pulled proportionally: ~3000 from A, ~2000 from B
        assertApproxEqAbs(providerA.totalDeposited(), 3_000e6, 1, "A: ~60% pulled");
        assertApproxEqAbs(providerB.totalDeposited(), 2_000e6, 1, "B: ~40% pulled");
    }

    function test_withdraw_withinDeposited_afterYield_succeeds() public {
        _deposit(alice, 10_000e6);

        // Accrue large yield in providerA: totalAssets=16k, totalDeposited=6k
        usdc.mint(address(providerA), 10_000e6);
        providerA.simulateYield(10_000e6);

        // Withdraw up to totalDeposited works — proportional amounts stay within each provider's capacity
        // 10_000 * 6000/10000 = 6000 (exactly providerA's deposited), 10_000 * 4000/10000 = 4000
        _withdraw(alice, 10_000e6);

        assertEq(providerA.totalDeposited(), 0, "A fully drained");
        assertEq(providerB.totalDeposited(), 0, "B fully drained");
    }

    /// @dev Under min(deposited, assets), yield is invisible to vault.totalAssets().
    ///      vault.totalAssets() equals totalDeposited, so withdrawing totalAssets() succeeds.
    ///      Yield is only realised via harvest() → swap → reward stream → claimRewards().
    function test_withdraw_fullDeposited_afterYield_succeeds() public {
        _deposit(alice, 10_000e6);

        // Accrue 5k yield in providerA: provider.totalAssets=11k, but vault sees min(6k,11k)=6k
        usdc.mint(address(providerA), 5_000e6);
        providerA.simulateYield(5_000e6);

        // Under min(deposited, assets), vault.totalAssets() = totalDeposited = 10k
        uint256 maxAssets = vault.totalAssets();
        assertEq(maxAssets, 10_000e6, "totalAssets capped at totalDeposited (yield invisible)");

        // maxWithdraw equals totalDeposited — no inflation from yield
        uint256 maxW = vault.maxWithdraw(alice);
        assertApproxEqAbs(maxW, 10_000e6, 1, "maxWithdraw should equal totalDeposited (within rounding)");

        // Withdrawing totalAssets() succeeds since it equals totalDeposited
        vm.prank(alice);
        vault.withdraw(maxW, alice, alice);
    }

    function test_multipleUsersWithdraw() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 20_000e6);

        _withdraw(alice, 5_000e6);

        // Bob's shares unaffected
        assertEq(vault.balanceOf(bob), 20_000e12);
        assertEq(vault.totalAssets(), 25_000e6);
    }

    // ========== ZERO-ASSET GUARD ==========

    function test_redeem_dustShares_zeroAssets_reverts() public {
        // Deposit a small amount and then drain most assets via simulated loss to create a
        // dust scenario where previewRedeem(shares) rounds down to 0 for 1 share.
        _deposit(alice, 1e6); // 1 USDC → 1e6 * 1e6 = 1e12 shares at 1:1

        // Drain nearly all assets from both providers via simulated loss.
        // With totalSupply = 1e12 shares + 1e6 virtual, and totalAssets ≈ 0:
        // convertToAssets(1) = 1 * 1 / (1e12 + 1e6) = 0.
        providerA.simulateLoss(providerA.totalAssets());
        providerB.simulateLoss(providerB.totalAssets());

        // totalAssets is now 0, but alice still holds shares
        assertEq(vault.totalAssets(), 0, "totalAssets should be 0 after full loss");
        uint256 shares = vault.balanceOf(alice);
        assertGt(shares, 0, "alice should still hold shares");

        // previewRedeem returns 0 — any redeem attempt must revert with ZeroAmount
        assertEq(vault.previewRedeem(shares), 0, "previewRedeem should be 0 after full loss");

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.ZeroAmount.selector);
        vault.redeem(shares, alice, alice);
    }

    function test_redeem_dustShares_nonzeroAssets_succeeds() public {
        // Normal deposit: 10k USDC → 1e10 * 1e6 = 1e16 shares
        _deposit(alice, 10_000e6);
        uint256 shares = vault.balanceOf(alice);

        // Redeem half — should succeed without hitting the zero-asset guard
        uint256 half = shares / 2;
        assertGt(vault.previewRedeem(half), 0, "half shares should redeem non-zero assets");

        vm.prank(alice);
        uint256 assets = vault.redeem(half, alice, alice);
        assertGt(assets, 0, "should receive non-zero assets");
    }

    function test_maxRedeem_returnsZero_whenAllSharesMapToZeroAssets() public {
        _deposit(alice, 1e6);

        // Drain all provider assets to force previewRedeem → 0
        providerA.simulateLoss(providerA.totalAssets());
        providerB.simulateLoss(providerB.totalAssets());

        assertEq(vault.totalAssets(), 0);
        assertGt(vault.balanceOf(alice), 0, "alice has shares");
        assertEq(vault.previewRedeem(vault.balanceOf(alice)), 0, "all shares map to 0 assets");

        // maxRedeem must return 0 to prevent a call to redeem(maxRedeem()) from reverting
        assertEq(vault.maxRedeem(alice), 0, "maxRedeem should return 0 when previewRedeem is 0");
    }
}
