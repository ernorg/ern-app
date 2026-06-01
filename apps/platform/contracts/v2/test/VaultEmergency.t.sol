// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "../src/interfaces/IErnVaultV2.sol";
import {IProvider} from "../src/interfaces/IProvider.sol";
import {MockProvider} from "./mocks/MockProvider.sol";

contract VaultEmergencyTest is BaseTest {
    address internal hodl;

    function setUp() public override {
        super.setUp();
        address[] memory providers = vault.getProviders();
        hodl = providers[providers.length - 1];
    }

    /// @dev Default 60/40 ratios to pass to unpauseProvider.
    function _defaultRatios() internal pure returns (uint256[] memory ratios) {
        ratios = new uint256[](2);
        ratios[0] = 6000;
        ratios[1] = 4000;
    }

    // ========== pauseProvider - ACCESS CONTROL ==========

    function test_pauseProvider_reverts_nonAdmin() public {
        vm.prank(alice);
        vm.expectRevert();
        vault.pauseProvider(address(providerA));
    }

    function test_pauseProvider_reverts_invalidProvider() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.pauseProvider(makeAddr("fake"));
    }

    function test_pauseProvider_reverts_alreadyPaused() public {
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        vm.expectRevert(IErnVaultV2.ProviderAlreadyPaused.selector);
        vault.pauseProvider(address(providerA));
        vm.stopPrank();
    }

    function test_pauseProvider_reverts_alreadyExited() public {
        _deposit(alice, 10_000e6);
        vm.startPrank(owner);
        vault.emergencyExitProvider(address(providerA));
        // emergency exit implicitly pauses, so pausing again reverts
        vm.expectRevert(IErnVaultV2.ProviderAlreadyPaused.selector);
        vault.pauseProvider(address(providerA));
        vm.stopPrank();
    }

    function test_pauseProvider_reverts_hodlProvider() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.CannotPauseHodlProvider.selector);
        vault.pauseProvider(hodl);
    }

    function test_pauseProvider_success() public {
        vm.prank(owner);
        vm.expectEmit(true, false, false, false);
        emit IErnVaultV2.ProviderPaused(address(providerA));
        vault.pauseProvider(address(providerA));

        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Paused));
        assertEq(uint8(vault.providerStatus(address(providerB))), uint8(IErnVaultV2.ProviderStatus.Active));
    }

    // ========== unpauseProvider - ACCESS CONTROL ==========

    function test_unpauseProvider_reverts_nonAdmin() public {
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        vm.prank(alice);
        vm.expectRevert();
        vault.unpauseProvider(address(providerA), _defaultRatios());
    }

    function test_unpauseProvider_reverts_notPaused() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.ProviderNotPaused.selector);
        vault.unpauseProvider(address(providerA), _defaultRatios());
    }

    function test_unpauseProvider_reverts_exited() public {
        _deposit(alice, 10_000e6);
        vm.startPrank(owner);
        vault.emergencyExitProvider(address(providerA));
        // Exited providers cannot be unpaused — ProviderNotPaused (status is Exited, not Paused)
        vm.expectRevert(IErnVaultV2.ProviderNotPaused.selector);
        vault.unpauseProvider(address(providerA), _defaultRatios());
        vm.stopPrank();
    }

    function test_unpauseProvider_success() public {
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Paused));

        vm.expectEmit(true, false, false, false);
        emit IErnVaultV2.ProviderUnpaused(address(providerA));
        vault.unpauseProvider(address(providerA), _defaultRatios());
        vm.stopPrank();

        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Active));
    }

    // ========== DEPOSITS BLOCKED WHEN ALL PAUSED ==========

    function test_deposit_whenAllPaused_routesToHodl() public {
        // Pause both active providers — their allocations transfer to HodlProvider
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        vault.pauseProvider(address(providerB));
        vm.stopPrank();

        // HodlProvider now has 100% allocation, deposits still work
        _deposit(alice, 10_000e6);

        assertEq(providerA.totalAssets(), 0, "paused providerA gets nothing");
        assertEq(providerB.totalAssets(), 0, "paused providerB gets nothing");
        assertEq(IProvider(hodl).totalAssets(), 10_000e6, "hodl gets everything");
    }

    // ========== DEPOSITS AFTER PAUSE ==========

    function test_deposit_afterPause_routesToActiveProviders() public {
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // providerA's 60% allocation moved to HodlProvider
        // Deposit routes: 40% to providerB, 60% to HodlProvider
        _deposit(alice, 10_000e6);

        assertEq(providerA.totalAssets(), 0, "paused provider should get nothing");
        assertEq(providerB.totalAssets(), 4_000e6, "providerB gets its 40%");
        assertEq(IProvider(hodl).totalAssets(), 6_000e6, "hodl gets paused allocation");
    }

    function test_deposit_afterPause_multipleDeposits() public {
        // First deposit before pause: 60/40 split
        _deposit(alice, 10_000e6);
        uint256 providerABefore = providerA.totalAssets(); // 6000
        uint256 providerBBefore = providerB.totalAssets(); // 4000

        // Pause providerA — its 60% allocation moves to HodlProvider
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Second deposit: 40% providerB + 60% HodlProvider
        _deposit(bob, 5_000e6);

        assertEq(providerA.totalAssets(), providerABefore, "paused provider unchanged");
        assertEq(providerB.totalAssets(), providerBBefore + 2_000e6, "providerB gets 40% of new deposit");
        assertEq(IProvider(hodl).totalAssets(), 3_000e6, "hodl gets 60% of new deposit");
    }

    function test_deposit_afterUnpause_routesNormally() public {
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        vault.unpauseProvider(address(providerA), _defaultRatios());
        vm.stopPrank();

        // After unpause with ratios, allocation is restored immediately
        _deposit(alice, 10_000e6);

        assertEq(providerA.totalAssets(), 6_000e6, "providerA gets 60%");
        assertEq(providerB.totalAssets(), 4_000e6, "providerB gets 40%");
        assertEq(IProvider(hodl).totalAssets(), 0, "hodl gets 0%");
    }

    // ========== WITHDRAWALS AFTER PAUSE ==========

    function test_withdraw_afterPause_skipsPausedProvider() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Withdraw should only pull from providerB
        _withdraw(alice, 3_000e6);

        assertEq(providerA.totalAssets(), 6_000e6, "paused provider untouched");
        assertEq(providerB.totalAssets(), 1_000e6, "active provider drained");
    }

    function test_withdraw_afterPause_allFromActive() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Withdraw up to providerB's capacity
        _withdraw(alice, 4_000e6);
        assertEq(providerB.totalAssets(), 0, "providerB fully drained");
        assertEq(providerA.totalAssets(), 6_000e6, "paused providerA untouched");
    }

    function test_maxWithdraw_afterPause_capsAtActiveLiquidity() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // maxWithdraw should be capped at providerB's 4000 (active liquidity)
        uint256 maxW = vault.maxWithdraw(alice);
        assertEq(maxW, 4_000e6, "maxWithdraw capped at active liquidity");

        // maxRedeem should reflect the same cap in shares
        uint256 maxR = vault.maxRedeem(alice);
        uint256 redeemableAssets = vault.previewRedeem(maxR);
        assertLe(redeemableAssets, 4_000e6, "maxRedeem assets <= active liquidity");
    }

    function test_withdraw_afterPause_exceedsActive_reverts() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Try to withdraw more than providerB has (4000)
        vm.prank(alice);
        vm.expectRevert(IProvider.WithdrawExceedsDeposited.selector);
        vault.withdraw(5_000e6, alice, alice);
    }

    function test_withdraw_otherProvidersStillWork() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Bob deposits (all goes to providerB)
        _deposit(bob, 5_000e6);

        // Bob withdraws - should work from providerB
        _withdraw(bob, 5_000e6);
        assertEq(usdc.balanceOf(bob), INITIAL_BALANCE, "bob gets full amount back");
    }

    // ========== emergencyExitProvider - ACCESS CONTROL ==========

    function test_emergencyExit_reverts_nonAdmin() public {
        _deposit(alice, 10_000e6);
        vm.prank(alice);
        vm.expectRevert();
        vault.emergencyExitProvider(address(providerA));
    }

    function test_emergencyExit_reverts_invalidProvider() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.emergencyExitProvider(makeAddr("fake"));
    }

    function test_emergencyExit_reverts_alreadyExited() public {
        _deposit(alice, 10_000e6);
        vm.startPrank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Second exit reverts — provider is permanently exited
        vm.expectRevert(IErnVaultV2.ProviderAlreadyExited.selector);
        vault.emergencyExitProvider(address(providerA));
        vm.stopPrank();
    }

    function test_emergencyExit_reverts_hodlProvider() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.CannotExitHodlProvider.selector);
        vault.emergencyExitProvider(hodl);
    }

    // ========== emergencyExitProvider - FULL RECOVERY ==========

    function test_emergencyExit_fullRecovery() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        vm.prank(owner);
        vm.expectEmit(true, false, false, true);
        emit IErnVaultV2.ProviderEmergencyExited(address(providerA), 6_000e6);
        vault.emergencyExitProvider(address(providerA));

        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Exited));
        assertEq(vault.targetAllocation(address(providerA)), 0, "allocation zeroed");

        // Full recovery: recovered assets deposited into HodlProvider
        assertEq(providerA.totalAssets(), 0, "providerA drained");
        assertEq(providerB.totalAssets(), 4_000e6, "providerB unchanged");
        assertEq(IProvider(hodl).totalAssets(), 6_000e6, "hodlProvider received recovered funds");
        assertEq(vault.totalAssets(), 10_000e6, "totalAssets preserved");
    }

    function test_emergencyExit_allocationTransferredToHodl() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // providerA's 60% allocation moved to HodlProvider
        assertEq(vault.targetAllocation(address(providerA)), 0);
        assertEq(vault.targetAllocation(address(providerB)), 4_000);
        assertEq(vault.targetAllocation(hodl), 6_000);
    }

    function test_emergencyExit_fullRecovery_noSharePriceDrop() public {
        _deposit(alice, 10_000e6);

        uint256 aliceShares = vault.balanceOf(alice);
        uint256 redeemableBefore = vault.previewRedeem(aliceShares);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        uint256 redeemableAfter = vault.previewRedeem(aliceShares);
        assertApproxEqAbs(redeemableAfter, redeemableBefore, 1, "no share price drop on full recovery");
    }

    // ========== emergencyExitProvider - PARTIAL LOSS ==========

    function test_emergencyExit_partialLoss() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        // Simulate 50% loss in providerA (3000 of 6000 lost)
        providerA.simulateLoss(3_000e6);

        vm.prank(owner);
        vm.expectEmit(true, false, false, true);
        emit IErnVaultV2.ProviderEmergencyExited(address(providerA), 3_000e6);
        vault.emergencyExitProvider(address(providerA));

        // 3000 recovered and deposited to HodlProvider
        assertEq(providerA.totalAssets(), 0, "providerA drained");
        assertEq(providerB.totalAssets(), 4_000e6, "providerB unchanged");
        assertEq(IProvider(hodl).totalAssets(), 3_000e6, "hodlProvider has recovered amount");
        assertEq(vault.totalAssets(), 7_000e6, "totalAssets reflects loss");
    }

    function test_emergencyExit_totalLoss() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        // Simulate total loss in providerA
        providerA.simulateLoss(6_000e6);

        vm.prank(owner);
        vm.expectEmit(true, false, false, true);
        emit IErnVaultV2.ProviderEmergencyExited(address(providerA), 0);
        vault.emergencyExitProvider(address(providerA));

        assertEq(providerA.totalAssets(), 0, "providerA empty");
        assertEq(providerB.totalAssets(), 4_000e6, "providerB unchanged");
        assertEq(IProvider(hodl).totalAssets(), 0, "hodlProvider got nothing");
        assertEq(vault.totalAssets(), 4_000e6, "totalAssets = providerB only");
    }

    // ========== LOSS SOCIALIZATION ==========

    function test_lossSocialization_sharePriceDrops() public {
        _deposit(alice, 6_000e6);
        _deposit(bob, 4_000e6);

        uint256 totalSharesBefore = vault.totalSupply();
        uint256 totalAssetsBefore = vault.totalAssets();

        // 50% loss in providerA
        providerA.simulateLoss(3_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        uint256 totalAssetsAfter = vault.totalAssets();
        assertLt(totalAssetsAfter, totalAssetsBefore, "totalAssets decreased");
        assertEq(vault.totalSupply(), totalSharesBefore, "total supply unchanged");

        // Share price dropped
        uint256 shareUnit = 10 ** vault.decimals();
        uint256 priceAfter = vault.convertToAssets(shareUnit);
        assertLt(priceAfter, 1e6, "share price below 1:1");
    }

    function test_lossSocialization_proRataWithdrawals() public {
        _deposit(alice, 6_000e6);
        _deposit(bob, 4_000e6);

        // 50% loss in providerA (lose 3000)
        providerA.simulateLoss(3_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // After exit: hodl has 3000, providerB has 4000 = 7000 total
        assertEq(vault.totalAssets(), 7_000e6, "total assets after exit");

        // Alice has 60% of shares, Bob has 40%
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 bobShares = vault.balanceOf(bob);

        // Alice redeems all
        uint256 aliceAssets = _redeem(alice, aliceShares);
        // Bob redeems all
        uint256 bobAssets = _redeem(bob, bobShares);

        // Both take proportional haircut: 7000 total vs 10000 original = 30% loss
        assertApproxEqAbs(aliceAssets, 4_200e6, 2, "alice gets ~70% of deposit");
        assertApproxEqAbs(bobAssets, 2_800e6, 2, "bob gets ~70% of deposit");
        assertApproxEqAbs(aliceAssets + bobAssets, 7_000e6, 2, "total withdrawals = remaining assets");
    }

    function test_lossSocialization_60pctAllocation_50pctRecovered() public {
        // "Pro-rata loss: if Provider held 60% of TVL and 50% was recovered, share price drops ~30%"
        _deposit(alice, 10_000e6);
        // providerA: 6000 (60%), providerB: 4000 (40%)

        // 50% of providerA lost
        providerA.simulateLoss(3_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // totalAssets = 7000. Alice had 10000. Loss = 30%.
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 redeemable = vault.previewRedeem(aliceShares);
        assertApproxEqAbs(redeemable, 7_000e6, 2, "alice lost ~30%");
    }

    // ========== AFTER EMERGENCY EXIT: USERS CAN STILL WITHDRAW ==========

    function test_afterEmergencyExit_usersCanWithdraw() public {
        _deposit(alice, 5_000e6);
        _deposit(bob, 3_000e6);
        _deposit(charlie, 2_000e6);

        // Emergency exit providerA (full recovery — goes to HodlProvider)
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // All users withdraw
        uint256 aliceAssets = _redeem(alice, vault.balanceOf(alice));
        uint256 bobAssets = _redeem(bob, vault.balanceOf(bob));
        uint256 charlieAssets = _redeem(charlie, vault.balanceOf(charlie));

        // Full recovery: everyone gets their deposit back
        assertApproxEqAbs(aliceAssets, 5_000e6, 2, "alice full recovery");
        assertApproxEqAbs(bobAssets, 3_000e6, 2, "bob full recovery");
        assertApproxEqAbs(charlieAssets, 2_000e6, 2, "charlie full recovery");
    }

    function test_afterEmergencyExit_reducedSharePrice() public {
        _deposit(alice, 10_000e6);

        // Total loss of providerA
        providerA.simulateLoss(6_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // totalAssets = providerB(4000)
        uint256 aliceShares = vault.balanceOf(alice);

        // Alice can still withdraw - gets 4000 (60% loss)
        uint256 aliceAssets = _redeem(alice, aliceShares);
        assertApproxEqAbs(aliceAssets, 4_000e6, 2, "alice gets remaining assets");
    }

    // ========== CANNOT PAUSE ALREADY-PAUSED (VIA EXIT) PROVIDER ==========

    function test_cannotPauseExitedProvider() public {
        _deposit(alice, 10_000e6);
        vm.startPrank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Emergency exit implicitly pauses — pausing again reverts
        vm.expectRevert(IErnVaultV2.ProviderAlreadyPaused.selector);
        vault.pauseProvider(address(providerA));
        vm.stopPrank();
    }

    // ========== EMERGENCY EXIT FROM PAUSED STATE ==========

    function test_emergencyExit_fromPausedState() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Paused));

        // Emergency exit from already-paused state succeeds (transitions Paused → Exited)
        vault.emergencyExitProvider(address(providerA));
        vm.stopPrank();

        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Exited));
        assertEq(vault.targetAllocation(address(providerA)), 0, "allocation zeroed");
        assertEq(IProvider(hodl).totalAssets(), 6_000e6, "funds moved to hodl");
    }

    // ========== INTEGRATION: FULL SCENARIO ==========

    function test_integration_3users_exploit_emergencyExit_allWithdraw() public {
        // 3 users deposit
        _deposit(alice, 5_000e6);
        _deposit(bob, 3_000e6);
        _deposit(charlie, 2_000e6);
        // Total: 10,000. providerA: 6000, providerB: 4000

        // Simulate partial loss in providerA (50% lost = 3000)
        providerA.simulateLoss(3_000e6);

        // Emergency exit — recovered 3000 goes to HodlProvider
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // providerB has 4000, hodl has 3000 → total 7000
        assertEq(vault.totalAssets(), 7_000e6, "7000 total remaining");

        // All 3 users withdraw proportionally
        uint256 aliceAssets = _redeem(alice, vault.balanceOf(alice));
        uint256 bobAssets = _redeem(bob, vault.balanceOf(bob));
        uint256 charlieAssets = _redeem(charlie, vault.balanceOf(charlie));

        // Each gets 70% of their deposit (30% loss)
        assertApproxEqAbs(aliceAssets, 3_500e6, 2, "alice: 70% of 5000");
        assertApproxEqAbs(bobAssets, 2_100e6, 2, "bob: 70% of 3000");
        assertApproxEqAbs(charlieAssets, 1_400e6, 2, "charlie: 70% of 2000");

        // Vault is now empty
        assertEq(vault.totalSupply(), 0, "no shares left");
        assertApproxEqAbs(vault.totalAssets(), 0, 2, "no assets left");
    }

    function test_integration_totalLoss_remainingProvidersStillWork() public {
        _deposit(alice, 10_000e6);

        // Total loss in providerA
        providerA.simulateLoss(6_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // providerB still operational - new deposits go to providerB and hodl (per allocation)
        _deposit(bob, 5_000e6);

        // After exit: providerA allocation (6000bps) moved to hodl.
        // So deposits split: providerB 4000/10000 = 40%, hodl 6000/10000 = 60%
        assertEq(providerB.totalAssets(), 4_000e6 + 2_000e6, "providerB gets 40% of new deposit");
        assertEq(IProvider(hodl).totalAssets(), 3_000e6, "hodl gets 60% of new deposit");

        // Bob can redeem all shares and get his deposit back
        uint256 bobShares = vault.balanceOf(bob);
        uint256 bobAssets = _redeem(bob, bobShares);
        assertApproxEqAbs(bobAssets, 5_000e6, 2, "bob gets his deposit back");
    }

    function test_integration_partialRecovery_zeroAssets() public {
        // Provider returns 0 assets (total loss of that allocation)
        _deposit(alice, 10_000e6);

        providerA.simulateLoss(6_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // providerB still functional, verify remaining providers work
        assertEq(providerB.totalAssets(), 4_000e6, "providerB unchanged");

        // New deposits still work (split between providerB and hodl)
        _deposit(bob, 2_000e6);

        // Withdrawals still work - redeem all bob's shares
        uint256 bobShares = vault.balanceOf(bob);
        uint256 bobAssets = _redeem(bob, bobShares);
        assertApproxEqAbs(bobAssets, 2_000e6, 2, "bob full withdrawal");
    }

    // ========== FUZZ: LOSS PERCENTAGES ==========

    function testFuzz_lossPercentage_sharePriceReflectsLoss(uint256 lossBps) public {
        lossBps = bound(lossBps, 0, BPS_BASE);
        _deposit(alice, 10_000e6);

        // providerA: 6000 (60%), providerB: 4000 (40%)
        uint256 providerAAssets = 6_000e6;
        uint256 lossAmount = (providerAAssets * lossBps) / BPS_BASE;

        if (lossAmount > 0) {
            providerA.simulateLoss(lossAmount);
        }

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Expected remaining: 10000 - lossAmount
        uint256 expectedRemaining = 10_000e6 - lossAmount;
        assertApproxEqAbs(vault.totalAssets(), expectedRemaining, 2, "totalAssets reflects loss");

        // Share price reflects the loss
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 redeemable = vault.previewRedeem(aliceShares);
        assertApproxEqAbs(redeemable, expectedRemaining, 2, "redeemable reflects loss");
    }

    function testFuzz_withdrawalOrder_noFirstMoverAdvantage(uint256 seed) public {
        seed = bound(seed, 0, 5);

        _deposit(alice, 5_000e6);
        _deposit(bob, 3_000e6);
        _deposit(charlie, 2_000e6);

        // 50% loss in providerA
        providerA.simulateLoss(3_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Get per-share value before any withdrawals
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 bobShares = vault.balanceOf(bob);
        uint256 charlieShares = vault.balanceOf(charlie);

        uint256 alicePerShare = vault.previewRedeem(aliceShares) * 1e18 / aliceShares;
        uint256 bobPerShare = vault.previewRedeem(bobShares) * 1e18 / bobShares;
        uint256 charliePerShare = vault.previewRedeem(charlieShares) * 1e18 / charlieShares;

        // All users get the same per-share value (no first-mover advantage)
        assertApproxEqAbs(alicePerShare, bobPerShare, 1e12, "alice and bob same per-share");
        assertApproxEqAbs(bobPerShare, charliePerShare, 1e12, "bob and charlie same per-share");

        // Withdraw in different orders based on seed
        if (seed < 2) {
            _redeem(alice, aliceShares);
            _redeem(bob, bobShares);
            _redeem(charlie, charlieShares);
        } else if (seed < 4) {
            _redeem(charlie, charlieShares);
            _redeem(bob, bobShares);
            _redeem(alice, aliceShares);
        } else {
            _redeem(bob, bobShares);
            _redeem(alice, aliceShares);
            _redeem(charlie, charlieShares);
        }

        // Vault is empty
        assertApproxEqAbs(vault.totalAssets(), 0, 2, "vault drained");
        assertEq(vault.totalSupply(), 0, "all shares redeemed");
    }

    // ========== INVARIANT: VAULT STAYS SOLVENT ==========

    function test_invariant_afterEmergencyExit_vaultStaysSolvent() public {
        _deposit(alice, 5_000e6);
        _deposit(bob, 3_000e6);
        _deposit(charlie, 2_000e6);

        // Partial loss
        providerA.simulateLoss(3_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        uint256 totalRemainingAssets = vault.totalAssets();

        // Withdraw all - sum must not exceed remaining assets
        uint256 aliceOut = _redeem(alice, vault.balanceOf(alice));
        uint256 bobOut = _redeem(bob, vault.balanceOf(bob));
        uint256 charlieOut = _redeem(charlie, vault.balanceOf(charlie));

        uint256 totalWithdrawn = aliceOut + bobOut + charlieOut;
        assertLe(totalWithdrawn, totalRemainingAssets, "vault stays solvent: withdrawals <= assets");
    }

    function test_property_equalPerShareAfterExit() public {
        _deposit(alice, 5_000e6);
        _deposit(bob, 3_000e6);
        _deposit(charlie, 2_000e6);

        providerA.simulateLoss(3_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // All users withdrawing should receive proportionally equal amounts per share
        uint256 aliceValue = vault.previewRedeem(vault.balanceOf(alice));
        uint256 bobValue = vault.previewRedeem(vault.balanceOf(bob));
        uint256 charlieValue = vault.previewRedeem(vault.balanceOf(charlie));

        // Value per unit of original deposit should be the same for everyone (~0.7)
        uint256 aliceRatio = aliceValue * 1e18 / 5_000e6;
        uint256 bobRatio = bobValue * 1e18 / 3_000e6;
        uint256 charlieRatio = charlieValue * 1e18 / 2_000e6;

        assertApproxEqAbs(aliceRatio, bobRatio, 1e12, "alice and bob same ratio");
        assertApproxEqAbs(bobRatio, charlieRatio, 1e12, "bob and charlie same ratio");
    }

    // ========== REBALANCE AFTER EXIT ==========

    function test_rebalance_afterExit_exited_mustHaveZeroAlloc() public {
        _deposit(alice, 10_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Try rebalance with non-zero allocation for exited provider
        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 5000;
        newRatios[1] = 5000;
        newRatios[2] = 0;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.rebalance(newRatios);
    }

    function test_rebalance_afterExit_validRatios() public {
        _deposit(alice, 10_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Valid: exited = 0, move hodl's allocation to providerB
        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 0;
        newRatios[1] = BPS_BASE;
        newRatios[2] = 0;

        vm.prank(owner);
        vault.rebalance(newRatios);

        assertEq(vault.targetAllocation(address(providerA)), 0, "exited stays at 0");
        assertEq(vault.targetAllocation(address(providerB)), BPS_BASE, "providerB gets 100%");
        assertEq(vault.targetAllocation(hodl), 0, "hodl back to 0");

        // All assets should now be in providerB
        assertEq(providerB.totalAssets(), 10_000e6, "providerB has all assets after rebalance");
        assertEq(IProvider(hodl).totalAssets(), 0, "hodl drained by rebalance");
    }

    // ========== COMPROMISED PROVIDER: WITHDRAWAL FAILS ==========

    /// @dev Known limitation: if a provider is permanently broken (all calls revert),
    ///      emergencyExitProvider cannot recover its funds because withdrawAll() reverts.
    ///      Additionally, pausing does NOT remove the provider from totalAssets() —
    ///      only Exited providers are excluded. So while the provider is broken AND paused,
    ///      any vault function that calls totalAssets() (deposit, withdraw, convertToShares, etc.)
    ///      will also revert, degrading the entire vault until the provider recovers.
    ///      The mitigation path is:
    ///        1. Admin pauses the provider (blocks new deposits/withdrawals to it)
    ///        2. Wait for the provider to recover, then emergency exit
    ///        3. If the provider never recovers, funds in it are effectively lost
    ///           and the vault remains degraded until a force-exit primitive is added
    ///           (marking the provider Exited without calling withdrawAll, socialising the loss).
    function test_emergencyExit_reverts_whenWithdrawalFails() public {
        _deposit(alice, 10_000e6);

        // Break providerA (simulates compromised protocol where all calls revert)
        providerA.setBroken(true);

        // Emergency exit reverts — cannot withdraw from broken provider
        vm.prank(owner);
        vm.expectRevert("MockProvider: broken");
        vault.emergencyExitProvider(address(providerA));

        // Provider is still Active (exit reverted before setting state)
        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Active));

        // Mitigation: admin pauses to prevent deposits/withdrawals while waiting for recovery
        vm.prank(owner);
        vault.pauseProvider(address(providerA));
        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Paused));

        // Note: while the provider is broken AND paused, totalAssets() still reads it
        // (paused != exited), so if totalAssets() also reverts the vault is degraded.
        // Once the provider recovers (stops reverting), remaining vault operations resume.
        providerA.setBroken(false);
        _deposit(bob, 5_000e6);
        uint256 bobShares = vault.balanceOf(bob);
        uint256 bobAssets = _redeem(bob, bobShares);
        assertApproxEqAbs(bobAssets, 5_000e6, 2, "bob can round-trip after provider recovers");
    }

    function test_emergencyExit_succeeds_afterProviderRecovers() public {
        _deposit(alice, 10_000e6);

        // Break then pause
        providerA.setBroken(true);
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Provider recovers
        providerA.setBroken(false);

        // Now emergency exit succeeds
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        assertEq(uint8(vault.providerStatus(address(providerA))), uint8(IErnVaultV2.ProviderStatus.Exited));
        assertEq(IProvider(hodl).totalAssets(), 6_000e6, "recovered funds in hodl");
    }

    // ========== REBALANCE WITH PAUSED PROVIDERS ==========

    function test_rebalance_pausedProvider_mustHaveZeroAlloc() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        // Try rebalance with non-zero allocation for paused provider
        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 5000;
        newRatios[1] = 5000;
        newRatios[2] = 0;

        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.rebalance(newRatios);
        vm.stopPrank();
    }

    function test_rebalance_pausedProvider_zeroAllocWorks() public {
        _deposit(alice, 10_000e6);
        // providerA: 6000, providerB: 4000

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Valid: paused = 0, active gets everything. Rebalance withdraws from paused provider.
        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 0;
        newRatios[1] = BPS_BASE;
        newRatios[2] = 0;

        vm.prank(owner);
        vault.rebalance(newRatios);

        // providerA drained (paused with ratio 0, funds moved out)
        assertEq(providerA.totalAssets(), 0, "paused provider drained by rebalance");
        assertEq(providerB.totalAssets(), 10_000e6, "providerB receives all funds");
        assertEq(vault.targetAllocation(address(providerB)), BPS_BASE, "providerB gets 100%");
    }

    // ========== DEPOSITS AFTER EXIT ==========

    function test_deposit_afterExit_routesToRemainingProviders() public {
        _deposit(alice, 10_000e6);
        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // After exit, allocation is: providerA=0, providerB=4000, hodl=6000
        // New deposit splits accordingly
        _deposit(bob, 10_000e6);
        assertEq(providerB.totalAssets(), 4_000e6 + 4_000e6, "providerB gets 40%");
        assertEq(IProvider(hodl).totalAssets(), 6_000e6 + 6_000e6, "hodl gets 60%");
    }

    // ========== ALLOWANCE MANAGEMENT ==========

    function test_pauseProvider_revokesAllowance() public {
        // Before pause the vault grants unlimited allowance so the provider can transferFrom
        assertEq(usdc.allowance(address(vault), address(providerA)), type(uint256).max);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        assertEq(usdc.allowance(address(vault), address(providerA)), 0, "allowance revoked on pause");
    }

    function test_unpauseProvider_restoresAllowance() public {
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));
        assertEq(usdc.allowance(address(vault), address(providerA)), 0);

        vault.unpauseProvider(address(providerA), _defaultRatios());
        vm.stopPrank();

        assertEq(usdc.allowance(address(vault), address(providerA)), type(uint256).max, "allowance restored on unpause");
    }

    function test_emergencyExitProvider_revokesAllowance() public {
        _deposit(alice, 10_000e6);
        assertEq(usdc.allowance(address(vault), address(providerA)), type(uint256).max);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        assertEq(usdc.allowance(address(vault), address(providerA)), 0, "allowance revoked on emergency exit");
    }

    function test_pausedProvider_cannotTransferFromVault() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // A paused provider with zero allowance should not be able to pull funds from the vault
        vm.prank(address(providerA));
        vm.expectRevert();
        usdc.transferFrom(address(vault), address(providerA), 1e6);
    }

    // ========== HELPER: BPS_BASE ==========
    uint256 internal constant BPS_BASE = 10_000;
}
