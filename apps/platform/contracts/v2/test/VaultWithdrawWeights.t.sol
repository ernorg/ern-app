// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";

/// @title VaultWithdrawWeightsTest
/// @notice Tests that default withdrawal routing uses actual withdrawable liquidity
///         (min(totalDeposited, totalAssets)) instead of totalDeposited alone.
///         Covers the bug described in ERN-512: asymmetric provider losses causing
///         default withdrawals to revert even when aggregate liquidity is sufficient.
contract VaultWithdrawWeightsTest is BaseTest {
    // ========== ASYMMETRIC LOSS: DEFAULT WITHDRAWAL ROUTES AROUND IMPAIRED PROVIDER ==========

    /// @dev Core bug scenario from ERN-512:
    ///      2 providers, each with 500 deposited. Provider A loses 100 (assets=400, deposited=500).
    ///      User withdraws 900. Old code: tries to pull 450 from A (proportional to deposited),
    ///      but A only has 400 → revert. Fixed: weights use min(deposited, assets), so
    ///      weights are [400, 500], total=900, A gets 400, B gets 500.
    function test_withdraw_afterAsymmetricLoss_succeeds() public {
        // Setup: deposit 1000 (60% to A = 600, 40% to B = 400)
        _deposit(alice, 1_000e6);

        // Simulate 200 loss in providerA: deposited=600, assets=400
        providerA.simulateLoss(200e6);

        assertEq(providerA.totalDeposited(), 600e6, "A deposited unchanged");
        assertEq(providerA.totalAssets(), 400e6, "A assets reflect loss");
        assertEq(providerB.totalDeposited(), 400e6, "B deposited unchanged");

        // Withdraw 800 — aggregate liquidity is 800 (400 + 400), should succeed
        // Old code would try: A gets mulDiv(800, 600, 1000) = 480 > 400 → revert
        // Fixed: A gets mulDiv(800, 400, 800) = 400, B gets remaining = 400
        uint256 aliceUsdcBefore = usdc.balanceOf(alice);
        _withdraw(alice, 800e6);

        assertEq(usdc.balanceOf(alice) - aliceUsdcBefore, 800e6, "alice receives full amount");
    }

    /// @dev Same scenario but with exact numbers from ERN-512 description.
    function test_withdraw_ern512_exactScenario() public {
        // We need 50/50 allocation for the exact scenario
        vm.prank(owner);
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 5000;
        ratios[1] = 5000;
        ratios[2] = 0;
        vault.setRebalanceTargets(ratios);

        // Deposit 1000: each provider gets 500
        _deposit(alice, 1_000e6);
        assertEq(providerA.totalDeposited(), 500e6);
        assertEq(providerB.totalDeposited(), 500e6);

        // Provider A loses 100: assets=400, deposited=500
        providerA.simulateLoss(100e6);

        // Withdraw 900 — should succeed with the fix
        uint256 aliceUsdcBefore = usdc.balanceOf(alice);
        _withdraw(alice, 900e6);

        assertEq(usdc.balanceOf(alice) - aliceUsdcBefore, 900e6, "900 withdrawn successfully");

        // Verify both providers fully drained
        assertEq(providerA.totalAssets(), 0, "A fully drained");
        assertEq(providerB.totalAssets(), 0, "B fully drained");
    }

    /// @dev Loss in one provider, withdraw total withdrawable amount
    function test_withdraw_afterLoss_fullWithdraw() public {
        _deposit(alice, 10_000e6);
        // A: deposited=6000, B: deposited=4000

        // 50% loss in A: assets=3000, deposited=6000
        providerA.simulateLoss(3_000e6);

        // Withdrawable liquidity: min(6000,3000) + min(4000,4000) = 3000 + 4000 = 7000
        uint256 maxW = vault.maxWithdraw(alice);
        assertEq(maxW, 7_000e6, "maxWithdraw reflects actual liquidity");

        // Withdraw the full withdrawable amount
        uint256 aliceUsdcBefore = usdc.balanceOf(alice);
        _withdraw(alice, 7_000e6);

        assertEq(usdc.balanceOf(alice) - aliceUsdcBefore, 7_000e6, "full withdrawal succeeds");
        assertEq(providerA.totalAssets(), 0, "A drained");
        assertEq(providerB.totalAssets(), 0, "B drained");
    }

    /// @dev Multiple users withdraw after asymmetric loss — no first-mover advantage
    function test_withdraw_afterLoss_multipleUsers_fair() public {
        _deposit(alice, 6_000e6);
        _deposit(bob, 4_000e6);
        // Total: 10000. A: 6000, B: 4000

        // Provider A loses 50%: assets=3000, deposited=6000
        providerA.simulateLoss(3_000e6);

        // Both can withdraw proportionally (share price reflects loss)
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 bobShares = vault.balanceOf(bob);

        uint256 aliceAssets = _redeem(alice, aliceShares);
        uint256 bobAssets = _redeem(bob, bobShares);

        // 7000 total withdrawable, alice had 60%, bob had 40%
        assertApproxEqAbs(aliceAssets, 4_200e6, 2, "alice gets 60% of remaining");
        assertApproxEqAbs(bobAssets, 2_800e6, 2, "bob gets 40% of remaining");
    }

    // ========== FUZZ: ASYMMETRIC LOSS WITHDRAWAL ==========

    function testFuzz_withdraw_afterAsymmetricLoss(uint256 depositAmount, uint256 lossBps) public {
        depositAmount = bound(depositAmount, 100e6, 50_000e6);
        lossBps = bound(lossBps, 1, 9999); // 0.01% to 99.99% loss

        _deposit(alice, depositAmount);

        uint256 providerADeposited = providerA.totalDeposited();
        uint256 lossAmount = (providerADeposited * lossBps) / 10_000;
        if (lossAmount == 0) lossAmount = 1; // at least 1 wei loss
        if (lossAmount > providerADeposited) lossAmount = providerADeposited;

        providerA.simulateLoss(lossAmount);

        // maxWithdraw should reflect actual liquidity
        uint256 maxW = vault.maxWithdraw(alice);
        assertGt(maxW, 0, "should be able to withdraw something");

        // Withdraw maxWithdraw should always succeed
        uint256 aliceUsdcBefore = usdc.balanceOf(alice);
        _withdraw(alice, maxW);

        assertEq(usdc.balanceOf(alice) - aliceUsdcBefore, maxW, "full maxWithdraw succeeds");
    }

    // ========== YIELD CASE: BEHAVIOR UNCHANGED ==========

    /// @dev When providers have yield (totalAssets > totalDeposited), weights should use
    ///      totalDeposited (the withdrawal cap), preserving existing behavior.
    function test_withdraw_afterYield_proportionalToDeposited() public {
        _deposit(alice, 10_000e6);
        // A: deposited=6000, B: deposited=4000

        // Add yield to A only: assets=16000, deposited=6000
        usdc.mint(address(providerA), 10_000e6);
        providerA.simulateYield(10_000e6);

        // Proportional withdrawal should still be based on deposited (60/40)
        uint256 providerABefore = providerA.totalDeposited();
        uint256 providerBBefore = providerB.totalDeposited();

        _withdraw(alice, 5_000e6);

        uint256 pulledFromA = providerABefore - providerA.totalDeposited();
        uint256 pulledFromB = providerBBefore - providerB.totalDeposited();

        assertEq(pulledFromA + pulledFromB, 5_000e6, "total pulled = requested");
        assertApproxEqAbs(pulledFromA, 3_000e6, 1, "~60% from A (by deposited weight)");
        assertApproxEqAbs(pulledFromB, 2_000e6, 1, "~40% from B (by deposited weight)");
    }

    // ========== REDEEM PATH ALSO FIXED ==========

    /// @dev Redeem path uses the same weights; verify it also handles losses.
    function test_redeem_afterAsymmetricLoss_succeeds() public {
        _deposit(alice, 10_000e6);

        // 50% loss in A: deposited=6000, assets=3000
        providerA.simulateLoss(3_000e6);

        // Redeem all shares — should succeed
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 aliceUsdcBefore = usdc.balanceOf(alice);
        uint256 assets = _redeem(alice, aliceShares);

        assertGt(assets, 0, "redeemed non-zero assets");
        assertEq(usdc.balanceOf(alice) - aliceUsdcBefore, assets, "received assets");
    }

    // ========== LOSS IN BOTH PROVIDERS ==========

    function test_withdraw_lossInBothProviders_succeeds() public {
        _deposit(alice, 10_000e6);
        // A: deposited=6000, B: deposited=4000

        // Both lose 50%
        providerA.simulateLoss(3_000e6); // A: assets=3000, deposited=6000
        providerB.simulateLoss(2_000e6); // B: assets=2000, deposited=4000

        // Withdrawable: 3000 + 2000 = 5000
        uint256 maxW = vault.maxWithdraw(alice);
        assertEq(maxW, 5_000e6, "maxWithdraw = sum of actual assets");

        _withdraw(alice, 5_000e6);

        assertEq(providerA.totalAssets(), 0, "A drained");
        assertEq(providerB.totalAssets(), 0, "B drained");
    }

    // ========== PARTIAL WITHDRAWAL AFTER LOSS ==========

    function test_withdraw_partialAfterLoss_proportional() public {
        _deposit(alice, 10_000e6);
        // A: deposited=6000, B: deposited=4000

        // A loses 50%: assets=3000, deposited=6000
        providerA.simulateLoss(3_000e6);

        // Partial withdrawal: 3500 (half of withdrawable 7000)
        // Weights: [min(6000,3000), min(4000,4000)] = [3000, 4000], total=7000
        // A gets mulDiv(3500, 3000, 7000) = 1500, B gets remaining = 2000
        uint256 providerAAssetsBefore = providerA.totalAssets();
        uint256 providerBAssetsBefore = providerB.totalAssets();

        _withdraw(alice, 3_500e6);

        uint256 pulledFromA = providerAAssetsBefore - providerA.totalAssets();
        uint256 pulledFromB = providerBAssetsBefore - providerB.totalAssets();

        assertEq(pulledFromA + pulledFromB, 3_500e6, "total pulled = requested");
        assertApproxEqAbs(pulledFromA, 1_500e6, 1, "A: proportional to actual assets");
        assertApproxEqAbs(pulledFromB, 2_000e6, 1, "B: proportional to actual assets");
    }
}
