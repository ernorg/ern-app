// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IProvider} from "src/interfaces/IProvider.sol";

/// @title VaultMinTotalAssets Tests
/// @notice Validates the min(deposited, assets) change in ErnVaultV2.totalAssets().
///
///         The vault now computes each provider's contribution as:
///             min(provider.totalDeposited(), provider.totalAssets())
///
///         Effects:
///           - Yield is invisible to share price (capped at deposited).
///           - Losses flow through immediately via min().
///           - The existing Synthetix-style reward stream is unchanged.
///
///         This file covers: core behavior, HWM/harvest gating, attack mitigation
///         (ERN-643/623/621/624/586/604/582), loss scenarios, and ERC4626 compliance.
contract VaultMinTotalAssetsTest is BaseTest {
    // ========================================================================
    //  CORE BEHAVIOR (tests 1-6)
    // ========================================================================

    /// @notice 1. Yield accrued in a provider does NOT inflate totalAssets.
    function test_totalAssets_excludesYield() public {
        _deposit(alice, 10_000e6);

        uint256 totalBefore = vault.totalAssets();
        assertEq(totalBefore, 10_000e6, "totalAssets must equal deposit");

        providerA.simulateYield(1_000e6);

        uint256 totalAfter = vault.totalAssets();
        assertEq(totalAfter, 10_000e6, "totalAssets must be unchanged after yield");
    }

    /// @notice 2. Loss in a provider is immediately reflected in totalAssets.
    function test_totalAssets_reflectsLoss() public {
        _deposit(alice, 10_000e6);

        providerA.simulateLoss(2_000e6);

        uint256 total = vault.totalAssets();
        assertEq(total, 8_000e6, "totalAssets must reflect loss");
    }

    /// @notice 3. Loss in one provider does not affect the other provider's contribution.
    ///         With 60/40 allocation: A gets 6000, B gets 4000. Loss of 1000 on A means
    ///         A.totalAssets()=5000, A.totalDeposited()=6000 => min=5000.
    ///         B is untouched: min(4000,4000)=4000. Total = 9000.
    function test_totalAssets_multipleProviders_isolatedLoss() public {
        _deposit(alice, 10_000e6);

        // Verify allocation split: A=6000, B=4000
        assertEq(providerA.totalDeposited(), 6_000e6, "providerA deposited");
        assertEq(providerB.totalDeposited(), 4_000e6, "providerB deposited");

        providerA.simulateLoss(1_000e6);

        // A: min(6000, 5000) = 5000
        // B: min(4000, 4000) = 4000
        uint256 total = vault.totalAssets();
        assertEq(total, 9_000e6, "totalAssets must reflect isolated loss correctly");
    }

    /// @notice 4. Share price does not change when yield accrues (stays flat between harvests).
    function test_sharePrice_flatBetweenHarvests() public {
        _deposit(alice, 10_000e6);

        uint256 priceBefore = vault.convertToAssets(1e12);

        providerA.simulateYield(1_000e6);

        uint256 priceAfter = vault.convertToAssets(1e12);
        assertEq(priceAfter, priceBefore, "share price must be flat when yield accrues");
    }

    /// @notice 5. Share price drops when a loss occurs.
    function test_sharePrice_dropsOnLoss() public {
        _deposit(alice, 10_000e6);

        uint256 priceBefore = vault.convertToAssets(1e12);

        providerA.simulateLoss(2_000e6);

        uint256 priceAfter = vault.convertToAssets(1e12);
        assertLt(priceAfter, priceBefore, "share price must drop on loss");
    }

    /// @notice 6. Share price recovers to original after loss + recovery.
    ///         Loss reduces min(dep, assets), but recovery brings assets back up to deposited,
    ///         restoring min(dep, assets) = deposited.
    function test_sharePrice_recoversAfterLossRecovery() public {
        _deposit(alice, 10_000e6);

        uint256 priceOriginal = vault.convertToAssets(1e12);

        providerA.simulateLoss(2_000e6);
        providerA.simulateYield(2_000e6);

        uint256 priceRecovered = vault.convertToAssets(1e12);
        assertApproxEqAbs(priceRecovered, priceOriginal, 1, "share price must recover within 1 wei");
    }

    // ========================================================================
    //  HWM / HARVEST GATING (tests 7-10)
    // ========================================================================

    /// @notice 7. Harvest returns 0 yield when provider is below its HWM (loss scenario).
    ///         Provider.harvest() yields = totalAssets - totalDeposited. After a loss,
    ///         totalAssets < totalDeposited, so harvest yields 0.
    function test_harvest_gatedByHWM() public {
        _deposit(alice, 10_000e6);

        providerA.simulateLoss(2_000e6);

        // Provider A: totalAssets = 4000, totalDeposited = 6000 => yield = 0
        vm.prank(address(vault));
        uint256 yield = IProvider(address(providerA)).harvest(address(swapRouter));
        assertEq(yield, 0, "harvest must return 0 when provider is below HWM");
    }

    /// @notice 8. Harvest resumes after full recovery + additional yield.
    ///         Loss of 2000, then gain of 2500 = 500 above HWM.
    function test_harvest_resumesAfterRecovery() public {
        _deposit(alice, 10_000e6);

        providerA.simulateLoss(2_000e6);
        // A: totalAssets = 4000, totalDeposited = 6000

        providerA.simulateYield(2_500e6);
        // A: totalAssets = 6500, totalDeposited = 6000 => yield = 500

        // Mint USDC to provider so it can actually transfer the yield
        usdc.mint(address(providerA), 500e6);

        vm.prank(address(vault));
        uint256 yield = IProvider(address(providerA)).harvest(address(swapRouter));
        assertEq(yield, 500e6, "harvest must return the yield above HWM");
    }

    /// @notice 9. Harvest returns 0 after partial recovery (still below HWM).
    function test_harvest_partialRecovery_stillGated() public {
        _deposit(alice, 10_000e6);

        providerA.simulateLoss(2_000e6);
        providerA.simulateYield(1_000e6);
        // A: totalAssets = 5000, totalDeposited = 6000 => yield = 0

        vm.prank(address(vault));
        uint256 yield = IProvider(address(providerA)).harvest(address(swapRouter));
        assertEq(yield, 0, "harvest must remain gated after partial recovery");
    }

    /// @notice 10. Loss in provider A does not gate harvest in provider B.
    function test_harvest_otherProviders_unaffected() public {
        _deposit(alice, 10_000e6);

        providerA.simulateLoss(2_000e6);
        providerB.simulateYield(500e6);

        // B: totalAssets = 4500, totalDeposited = 4000 => yield = 500
        usdc.mint(address(providerB), 500e6);

        vm.prank(address(vault));
        uint256 yieldB = IProvider(address(providerB)).harvest(address(swapRouter));
        assertEq(yieldB, 500e6, "providerB harvest must be unaffected by providerA loss");

        // A should still be gated
        vm.prank(address(vault));
        uint256 yieldA = IProvider(address(providerA)).harvest(address(swapRouter));
        assertEq(yieldA, 0, "providerA harvest must remain gated");
    }

    // ========================================================================
    //  ATTACK MITIGATION (tests 11-17)
    // ========================================================================

    /// @notice 11. ERN-643: Sandwich attack is neutralized. Alice deposits, yield accrues,
    ///         Alice redeems all before harvest. Under the new logic Alice gets back at
    ///         most her deposit (yield is invisible to share price).
    function test_ERN643_sandwichAttack_breakEven() public {
        uint256 aliceShares = _deposit(alice, 5_000e6);

        providerA.simulateYield(1_000e6);

        uint256 aliceGot = _redeem(alice, aliceShares);
        assertLe(aliceGot, 5_000e6, "Alice must not extract invisible yield via redeem");
    }

    /// @notice 12. ERN-623: Front-running a deposit with yield gives no free shares.
    ///         Bob deposits first, yield accrues, then Alice deposits. Alice should get
    ///         the same shares per USDC as if no yield existed.
    function test_ERN623_frontrunDeposit_noFreeYield() public {
        uint256 bobShares = _deposit(bob, 5_000e6);

        // Yield accrues — invisible to share price
        providerA.simulateYield(500e6);

        uint256 aliceShares = _deposit(alice, 5_000e6);

        // Alice and Bob deposited the same amount, so with flat share price
        // they must receive the same number of shares
        assertEq(aliceShares, bobShares, "Alice must get same shares as Bob (yield is invisible)");
    }

    /// @notice 13. ERN-621: Donation to provider is invisible to totalAssets.
    ///         simulateYield() inflates _balance (totalAssets) without affecting totalDeposited.
    ///         With min(deposited, assets), the donation is capped.
    function test_ERN621_donationToProvider_invisible() public {
        _deposit(alice, 10_000e6);

        uint256 totalBefore = vault.totalAssets();

        // Simulate a donation: increases provider's totalAssets but not totalDeposited
        providerA.simulateYield(5_000e6);

        uint256 totalAfter = vault.totalAssets();
        assertEq(totalAfter, totalBefore, "donation must be invisible to totalAssets");
    }

    /// @notice 14. ERN-624: Large yield does not inflate previewRedeem beyond withdrawable liquidity.
    function test_ERN624_withdrawalDoS_prevented() public {
        uint256 shares = _deposit(alice, 10_000e6);

        providerA.simulateYield(5_000e6);

        uint256 preview = vault.previewRedeem(shares);
        // With min(deposited, assets) the total is capped at deposited = 10_000e6
        // So previewRedeem should not exceed 10_000e6
        assertLe(preview, 10_000e6, "previewRedeem must not exceed withdrawable liquidity");

        // maxRedeem should also be bounded
        uint256 maxRedeemable = vault.maxRedeem(alice);
        uint256 maxRedeemPreview = vault.previewRedeem(maxRedeemable);
        assertLe(maxRedeemPreview, 10_000e6, "maxRedeem preview must not exceed liquidity");
    }

    /// @notice 15. ERN-586: No deposit discount. Alice and Bob deposit the same amount at
    ///         different times (with yield in between) and get the same shares.
    function test_ERN586_depositDiscount_closed() public {
        uint256 aliceShares = _deposit(alice, 5_000e6);

        providerA.simulateYield(1_000e6);

        uint256 bobShares = _deposit(bob, 5_000e6);

        assertEq(bobShares, aliceShares, "Bob must get same shares as Alice (no deposit discount)");
    }

    /// @notice 16. ERN-604: Emergency exit front-run is neutralized. Depositing just before
    ///         an emergency exit of a yielding provider does not give a price advantage.
    function test_ERN604_emergencyExitFrontrun_closed() public {
        _deposit(bob, 10_000e6);

        providerA.simulateYield(1_000e6);

        // Share price before Alice's entry
        uint256 priceBefore = vault.convertToAssets(1e12);

        // Alice deposits just before emergency exit
        uint256 aliceShares = _deposit(alice, 5_000e6);

        // Price should still be flat (yield is invisible)
        uint256 priceAfterDeposit = vault.convertToAssets(1e12);
        assertEq(priceAfterDeposit, priceBefore, "price must be flat before emergency exit");

        // Emergency exit providerA — moves funds to hodl
        // Need to mint USDC to providerA so it can transfer back
        usdc.mint(address(providerA), 1_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // After emergency exit, Alice entered at the fair (deposited-only) price.
        // The emergency exit via withdrawAll() captures yield as principal in HodlProvider,
        // which slightly bumps totalAssets. This is a known edge case (see docs/edge-cases).
        // Best practice: harvest before emergency exit to capture yield as reward token.
        // Alice's gain here is from the yield-to-principal conversion, NOT from frontrunning.
        uint256 aliceAssets = vault.convertToAssets(aliceShares);
        // Alice deposited 5000. She may gain a small share of the captured yield.
        // But the key point: she entered at the SAME price as Bob (no yield inflation
        // at deposit time), so her advantage is bounded by her pro-rata share of the
        // yield that was captured as principal during withdrawAll.
        uint256 maxExpectedGain = 1_000e6 * uint256(aliceShares) / vault.totalSupply(); // pro-rata
        assertLe(aliceAssets, 5_000e6 + maxExpectedGain + 1, "Alice gain bounded by pro-rata yield capture");
    }

    /// @notice 17. ERN-582: totalAssets is consistent with withdrawable liquidity.
    ///         Both should equal sum of min(deposited, assets) across active providers.
    function test_ERN582_withdrawableLiquidity_consistent() public {
        _deposit(alice, 10_000e6);

        providerA.simulateYield(2_000e6);

        uint256 totalAssets = vault.totalAssets();

        // Compute expected sum of min(deposited, assets) manually
        uint256 expectedA;
        {
            uint256 depA = providerA.totalDeposited();
            uint256 assA = providerA.totalAssets();
            expectedA = depA < assA ? depA : assA;
        }
        uint256 expectedB;
        {
            uint256 depB = providerB.totalDeposited();
            uint256 assB = providerB.totalAssets();
            expectedB = depB < assB ? depB : assB;
        }
        uint256 expectedHodl;
        {
            uint256 depH = hodlProviderContract.totalDeposited();
            uint256 assH = hodlProviderContract.totalAssets();
            expectedHodl = depH < assH ? depH : assH;
        }

        uint256 expectedTotal = expectedA + expectedB + expectedHodl;
        assertEq(totalAssets, expectedTotal, "totalAssets must equal sum of min(deposited, assets)");

        // maxWithdraw for the sole depositor (alice) should match totalAssets
        // (minus potential rounding, within 1 wei)
        uint256 maxW = vault.maxWithdraw(alice);
        assertApproxEqAbs(maxW, totalAssets, 1, "maxWithdraw must be consistent with totalAssets");
    }

    // ========================================================================
    //  LOSS SCENARIO TESTS (tests 18-22)
    // ========================================================================

    /// @notice 18. Depositing after a loss gives a fair (cheaper) entry price.
    ///         Alice deposited before loss, Bob deposits after. Bob gets more shares per USDC.
    function test_depositAfterLoss_fairPrice() public {
        uint256 aliceShares = _deposit(alice, 10_000e6);

        providerA.simulateLoss(2_000e6);
        // totalAssets = 8000, share price dropped

        uint256 bobShares = _deposit(bob, 10_000e6);

        // Bob enters at lower price => more shares for the same amount
        assertGt(bobShares, aliceShares, "Bob must get more shares at cheaper post-loss price");

        // Verify proportionality: Bob's shares / Alice's shares should be roughly
        // proportional to (total after Bob deposit) / (total before Bob deposit)
        // i.e. Bob gets ~10000/8000 * aliceShares = 1.25x
        uint256 expectedRatio = 10_000e6 * 1e18 / 8_000e6;
        uint256 actualRatio = bobShares * 1e18 / aliceShares;
        assertApproxEqRel(actualRatio, expectedRatio, 1e15, "share ratio must be proportional to price");
    }

    /// @notice 19. After a loss, redeeming shares gives proportional assets (loss shared pro-rata).
    function test_redeemAfterLoss_proportional() public {
        uint256 aliceShares = _deposit(alice, 5_000e6);
        uint256 bobShares = _deposit(bob, 5_000e6);

        // Both got same shares
        assertEq(aliceShares, bobShares, "equal deposit = equal shares");

        providerA.simulateLoss(2_000e6);
        // totalAssets = 8000, each has 50% of shares

        uint256 aliceGot = _redeem(alice, aliceShares);
        uint256 bobGot = _redeem(bob, bobShares);

        // Each should get ~4000 (50% of 8000)
        assertApproxEqAbs(aliceGot, 4_000e6, 1, "Alice must get ~4000 after loss");
        assertApproxEqAbs(bobGot, 4_000e6, 1, "Bob must get ~4000 after loss");

        // Total withdrawn should equal the vault's totalAssets pre-redemption
        assertApproxEqAbs(aliceGot + bobGot, 8_000e6, 2, "total withdrawn must be ~8000");
    }

    /// @notice 20. Mass exit during loss: each user gets a proportional share. No one drains more.
    function test_massExitDuringLoss_proRata() public {
        uint256 aliceShares = _deposit(alice, 5_000e6);
        uint256 bobShares = _deposit(bob, 3_000e6);
        uint256 charlieShares = _deposit(charlie, 2_000e6);

        // Total deposited = 10_000. Loss of 2000 => totalAssets = 8000
        providerA.simulateLoss(2_000e6);

        uint256 totalAssetsBefore = vault.totalAssets();
        assertEq(totalAssetsBefore, 8_000e6, "totalAssets after loss");

        // All redeem in sequence
        uint256 aliceGot = _redeem(alice, aliceShares);
        uint256 bobGot = _redeem(bob, bobShares);
        uint256 charlieGot = _redeem(charlie, charlieShares);

        // Proportional: Alice=50%, Bob=30%, Charlie=20% of 8000
        assertApproxEqAbs(aliceGot, 4_000e6, 2, "Alice gets 50% of 8000");
        assertApproxEqAbs(bobGot, 2_400e6, 2, "Bob gets 30% of 8000");
        assertApproxEqAbs(charlieGot, 1_600e6, 2, "Charlie gets 20% of 8000");

        // No one can drain more than their share
        assertLe(aliceGot + bobGot + charlieGot, 8_000e6 + 3, "total withdrawn must not exceed totalAssets");
    }

    /// @notice 21. Rebalancing after a loss conserves totalAssets.
    function test_rebalanceAfterLoss_conservesValue() public {
        _deposit(alice, 10_000e6);

        providerA.simulateLoss(1_000e6);

        uint256 totalBefore = vault.totalAssets();

        // Rebalance: swap allocations from 60/40 to 40/60
        uint256[] memory newRatios = new uint256[](2);
        newRatios[0] = 4000;
        newRatios[1] = 6000;
        vm.prank(owner);
        vault.rebalance(newRatios);

        uint256 totalAfter = vault.totalAssets();
        assertEq(totalAfter, totalBefore, "rebalance must conserve totalAssets");
    }

    /// @notice 22. Emergency exit after a loss cleans up the provider and preserves value.
    function test_emergencyExitAfterLoss_cleansUp() public {
        _deposit(alice, 10_000e6);

        // A has 6000 deposited, 6000 assets. Loss of 2000 => assets = 4000
        providerA.simulateLoss(2_000e6);

        uint256 totalBefore = vault.totalAssets();
        // A: min(6000, 4000) = 4000, B: min(4000, 4000) = 4000 => total = 8000
        assertEq(totalBefore, 8_000e6, "totalAssets before emergency exit");

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Provider A should be cleaned up
        assertEq(providerA.totalDeposited(), 0, "providerA totalDeposited must be 0 after exit");

        // totalAssets should reflect the recovered amount (4000 from A moved to hodl + 4000 from B)
        uint256 totalAfter = vault.totalAssets();
        assertEq(totalAfter, totalBefore, "totalAssets must be preserved after emergency exit");
    }

    // ========================================================================
    //  ERC4626 COMPLIANCE (tests 23-24)
    // ========================================================================

    /// @notice 23. previewRedeem must equal actual redeem, with and without yield.
    function test_ERC4626_previewRedeem_equals_redeem() public {
        uint256 shares = _deposit(alice, 10_000e6);

        // Without yield
        uint256 previewNoYield = vault.previewRedeem(shares);
        uint256 actualNoYield = _redeem(alice, shares);
        assertEq(actualNoYield, previewNoYield, "previewRedeem must match actual redeem (no yield)");

        // Deposit again for yield test
        shares = _deposit(alice, 10_000e6);
        providerA.simulateYield(1_000e6);

        // With yield (invisible to share price, so preview should still match actual)
        uint256 previewWithYield = vault.previewRedeem(shares);
        uint256 actualWithYield = _redeem(alice, shares);
        assertEq(actualWithYield, previewWithYield, "previewRedeem must match actual redeem (with yield)");
    }

    /// @notice 24. convertToShares(convertToAssets(x)) round-trips to within 1 share.
    function test_ERC4626_convertToAssets_roundTrip() public {
        _deposit(alice, 10_000e6);

        uint256 startShares = 1e12;
        uint256 assets = vault.convertToAssets(startShares);
        uint256 backToShares = vault.convertToShares(assets);

        assertApproxEqAbs(backToShares, startShares, 1, "round-trip must be within 1 share");
    }
}
