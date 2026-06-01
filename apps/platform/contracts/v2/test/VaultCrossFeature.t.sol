// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IRescuable} from "src/interfaces/IRescuable.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {Rescuable} from "src/Rescuable.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

/// @dev Helper that selfdestructs to force ETH into a target address (no receive needed)
contract ForceETH {
    constructor(address target) payable {
        selfdestruct(payable(target));
    }
}

contract VaultCrossFeatureTest is BaseTest {
    address internal hodl;

    function setUp() public override {
        super.setUp();
        address[] memory providers = vault.getProviders();
        hodl = providers[providers.length - 1];
    }

    // ========================================================================
    // Section 1: Custom ratios + paused/exited providers (gap 4.1)
    // ========================================================================

    function test_depositWithOpts_revertsNonZeroRatioForPausedProvider() public {
        vm.prank(owner);
        vault.setAllocationMargin(2000);

        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 5000;
        ratios[1] = 5000;
        ratios[2] = 0;

        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.depositWithOpts(1_000e6, opts);
    }

    function test_depositWithOpts_succeedsWithZeroForPausedProvider() public {
        vm.prank(owner);
        vault.setAllocationMargin(10_000);

        _deposit(alice, 10_000e6);

        // Move all funds out of providerA before pausing (new margin check
        // blocks custom-ratio ops when paused provider has non-zero deposits)
        uint256[] memory rebalRatios = new uint256[](3);
        rebalRatios[0] = 0;
        rebalRatios[1] = 6_000;
        rebalRatios[2] = 4_000;
        vm.prank(owner);
        vault.rebalance(rebalRatios);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // After pause targets: [A=0, B=6000→hodl gets +6000=10000? No...]
        // After rebalance targets: [A=0, B=6000, hodl=4000]
        // After pause: A's 0 target → hodl. [A=0, B=6000, hodl=4000]
        // Actually pauseProvider: hodl += targetAllocation[A] = 0, so [A=0, B=6000, hodl=4000]
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 0; // paused — must be 0
        ratios[1] = 6_000;
        ratios[2] = 4_000;

        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;

        vm.prank(alice);
        uint256 shares = vault.depositWithOpts(1_000e6, opts);
        assertGt(shares, 0);
    }

    function test_withdrawWithOpts_revertsNonZeroRatioForPausedProvider() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 5000;
        ratios[1] = 5000;
        ratios[2] = 0;

        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.withdrawWithOpts(2_000e6, opts);
    }

    function test_withdrawWithOpts_succeedsWithZeroForPausedProvider() public {
        vm.prank(owner);
        vault.setAllocationMargin(10_000);

        _deposit(alice, 10_000e6);

        // Move all funds out of providerA before pausing (new margin check
        // blocks custom-ratio ops when paused provider has non-zero deposits)
        uint256[] memory rebalRatios = new uint256[](3);
        rebalRatios[0] = 0;
        rebalRatios[1] = 6_000;
        rebalRatios[2] = 4_000;
        vm.prank(owner);
        vault.rebalance(rebalRatios);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // providerA=0, providerB=6000, hodl=4000
        // After pause: targets [A=0, B=6000, hodl=4000]
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 0; // paused — must be 0
        ratios[1] = 6_000;
        ratios[2] = 4_000;

        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;

        uint256 balBefore = usdc.balanceOf(alice);

        vm.prank(alice);
        uint256 shares = vault.withdrawWithOpts(500e6, opts);

        assertGt(shares, 0);
        assertEq(usdc.balanceOf(alice) - balBefore, 500e6);
    }

    function test_depositWithOpts_revertsNonZeroRatioForExitedProvider() public {
        vm.prank(owner);
        vault.setAllocationMargin(2000);

        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 5000;
        ratios[1] = 5000;
        ratios[2] = 0;

        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.depositWithOpts(1_000e6, opts);
    }

    function test_redeemWithOpts_revertsNonZeroRatioForExitedProvider() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 5000;
        ratios[1] = 5000;
        ratios[2] = 0;

        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;

        uint256 sharesToRedeem = vault.balanceOf(alice) / 5;

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.redeemWithOpts(sharesToRedeem, opts);
    }

    // ========================================================================
    // Section 2: moveFunds with paused/exited providers (gap 4.2)
    // ========================================================================

    function test_moveFunds_fromPausedProvider_succeeds() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        // After pause: providerA target=0, hodl target gets providerA's old alloc
        // Set targets to move alloc: [0, 6000, 4000] (providerB gets more, hodl keeps rest)
        uint256[] memory targets = new uint256[](3);
        targets[0] = 0;
        targets[1] = 6000;
        targets[2] = 4000;
        vault.setRebalanceTargets(targets);

        // Move some funds from paused providerA (index 0) to providerB (index 1)
        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 0, toIndex: 1, amount: 3_000e6});
        vault.moveFunds(movements);
        vm.stopPrank();

        // providerA originally had 6000, now has 3000
        assertEq(IProvider(address(providerA)).totalDeposited(), 3_000e6);
    }

    function test_moveFunds_toExitedProvider_reverts() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        vault.emergencyExitProvider(address(providerA));

        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 1, toIndex: 0, amount: 1_000e6});

        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.moveFunds(movements);
        vm.stopPrank();
    }

    function test_moveFunds_fromExitedProvider_reverts() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        vault.emergencyExitProvider(address(providerA));

        // After exit providerA has 0 totalDeposited, so the library's balance check
        // fires before the vault's status check. Either error proves the operation is blocked.
        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 0, toIndex: 1, amount: 1_000e6});

        vm.expectRevert(IErnVaultV2.InsufficientBalance.selector);
        vault.moveFunds(movements);
        vm.stopPrank();
    }

    function test_moveFunds_toPausedProvider_reverts() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        // Targets: A=0, B=10000
        uint256[] memory targets = new uint256[](3);
        targets[0] = 0;
        targets[1] = 10_000;
        targets[2] = 0;
        vault.setRebalanceTargets(targets);

        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 1, toIndex: 0, amount: 1_000e6});

        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.moveFunds(movements);
        vm.stopPrank();
    }

    // ========================================================================
    // Section 3: Harvest from paused/exited providers (gap 4.3)
    // ========================================================================

    function test_harvest_fromPausedProvider_succeeds() public {
        _deposit(alice, 10_000e6);

        // Simulate yield on providerA
        usdc.mint(address(providerA), 500e6);
        providerA.simulateYield(500e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // Harvest from paused providerA - harvest only checks _isProvider, not status
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // Assert reward token was streamed (fee recipient got fee, vault got net rewards)
        uint256 fee = 500e6 * uint256(PROTOCOL_FEE_BPS) / 10_000; // 5% of 500 = 25
        assertEq(wbtc.balanceOf(owner), fee); // owner == feeRecipient in Base
    }

    function test_harvest_fromExitedProvider_succeeds() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // After exit, providerA is drained. Harvest with 0 yield is a no-op.
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // No revert, no reward tokens minted
        assertEq(wbtc.balanceOf(address(vault)), 0);
    }

    // ========================================================================
    // Section 4: Vault rescue (gap 4.4)
    // ========================================================================

    function test_vaultRescue_strayToken_succeeds() public {
        MockERC20 randomToken = new MockERC20("Random", "RND", 18);
        randomToken.mint(address(vault), 1_000e18);

        address recipient = makeAddr("recipient");

        vm.prank(owner);
        vault.rescue(address(randomToken), recipient);

        assertEq(randomToken.balanceOf(recipient), 1_000e18);
        assertEq(randomToken.balanceOf(address(vault)), 0);
    }

    function test_vaultRescue_nativeETH_succeeds() public {
        address recipient = makeAddr("recipient");

        // Force 1 ETH into vault via selfdestruct (vault has no receive)
        vm.deal(address(this), 1 ether);
        new ForceETH{value: 1 ether}(address(vault));
        assertEq(address(vault).balance, 1 ether);

        vm.prank(owner);
        vault.rescue(0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE, recipient);

        assertEq(recipient.balance, 1 ether);
        assertEq(address(vault).balance, 0);
    }

    function test_vaultRescue_underlyingAsset_reverts() public {
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, address(usdc)));
        vault.rescue(address(usdc), makeAddr("recipient"));
    }

    function test_vaultRescue_rewardToken_reverts() public {
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, address(wbtc)));
        vault.rescue(address(wbtc), makeAddr("recipient"));
    }

    function test_vaultRescue_nonAdmin_reverts() public {
        MockERC20 randomToken = new MockERC20("Random", "RND", 18);
        randomToken.mint(address(vault), 1_000e18);

        vm.prank(alice);
        vm.expectRevert(IRescuable.UnauthorizedRescue.selector);
        vault.rescue(address(randomToken), alice);
    }

    function test_vaultRescue_zeroAddress_reverts() public {
        MockERC20 randomToken = new MockERC20("Random", "RND", 18);
        randomToken.mint(address(vault), 1_000e18);

        vm.prank(owner);
        vm.expectRevert(IRescuable.RescueToZeroAddress.selector);
        vault.rescue(address(randomToken), address(0));
    }

    // ========================================================================
    // Section 5: maxRedeem after pause/exit (gap 4.5)
    // ========================================================================

    function test_maxRedeem_afterPause_capsAtActiveLiquidity() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        // providerA had 6000 (paused), providerB has 4000 (active), hodl has 0
        uint256 maxShares = vault.maxRedeem(alice);
        uint256 maxAssets = vault.convertToAssets(maxShares);

        // Active liquidity is only providerB (4000) + hodl (0) = 4000
        assertLe(maxAssets, 4_000e6);
        assertGt(maxAssets, 3_900e6); // Allow small rounding
    }

    function test_maxRedeem_afterEmergencyExit_fullRecovery() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // providerA's 6000 goes to hodl, providerB still has 4000
        // All liquidity is active (hodl is active)
        uint256 maxShares = vault.maxRedeem(alice);
        uint256 aliceShares = vault.balanceOf(alice);

        assertEq(maxShares, aliceShares);
    }

    function test_maxRedeem_afterEmergencyExit_partialLoss() public {
        _deposit(alice, 10_000e6);

        // Simulate 3000 loss on providerA before exiting
        providerA.simulateLoss(3_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Total assets = 7000 (providerA recovered 3000 instead of 6000, plus providerB 4000)
        uint256 totalAssets = vault.totalAssets();
        assertEq(totalAssets, 7_000e6);

        uint256 maxShares = vault.maxRedeem(alice);
        uint256 maxAssets = vault.convertToAssets(maxShares);
        // maxRedeem should cover up to 7000 since all is in active providers
        assertGe(maxAssets, 6_900e6); // Allow rounding
    }

    // ========================================================================
    // Section 6: setRebalanceTargets with paused provider (gap 4.9)
    // ========================================================================

    function test_setRebalanceTargets_revertsNonZeroForPausedProvider() public {
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory newRatios = new uint256[](2);
        newRatios[0] = 5000;
        newRatios[1] = 5000;

        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.setRebalanceTargets(newRatios);
        vm.stopPrank();
    }

    function test_setRebalanceTargets_succeedsWithZeroForPausedProvider() public {
        vm.startPrank(owner);
        vault.pauseProvider(address(providerA));

        uint256[] memory newRatios = new uint256[](3);
        newRatios[0] = 0;
        newRatios[1] = 10_000;
        newRatios[2] = 0;

        vault.setRebalanceTargets(newRatios);
        vm.stopPrank();

        assertEq(vault.targetAllocation(address(providerB)), 10_000);
    }

    // ========================================================================
    // Section 7: Harvest with zero totalSupply (gap 4.10)
    // ========================================================================

    function test_harvest_withZeroTotalSupply_protocolFeeStillPaid() public {
        uint256 shares = _deposit(alice, 10_000e6);

        // Redeem all shares first (totalSupply -> 0)
        _redeem(alice, shares);
        assertEq(vault.totalSupply(), 0);

        // Now simulate yield arriving on providerA (e.g. late interest accrual)
        usdc.mint(address(providerA), 500e6);
        providerA.simulateYield(500e6);

        // Harvest - should still swap and pay protocol fee even with 0 totalSupply
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // Protocol fee: 5% of 500 = 25
        uint256 expectedFee = 500e6 * uint256(PROTOCOL_FEE_BPS) / 10_000;
        assertEq(wbtc.balanceOf(owner), expectedFee);

        // Net rewards go to vault (no one to earn them with 0 totalSupply)
        uint256 netRewards = 500e6 - expectedFee;
        assertEq(wbtc.balanceOf(address(vault)), netRewards);
    }

    // ========================================================================
    // Section 8: Deposits after total loss (gap 4.7)
    // ========================================================================

    function test_deposit_afterTotalLoss_newUserGetsCorrectShares() public {
        uint256 aliceShares = _deposit(alice, 10_000e6);

        // Simulate loss of 6000 on providerA (all its funds)
        providerA.simulateLoss(6_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Total assets = 4000 (providerB) + 0 (providerA recovered 0) = 4000
        assertEq(vault.totalAssets(), 4_000e6);

        // Bob deposits 4000 at depressed share price
        uint256 bobShares = _deposit(bob, 4_000e6);

        // Share price is depressed: 4000 assets / aliceShares supply
        // Bob should get MORE shares than what alice has remaining value for
        // Bob deposits same as totalAssets, so Bob gets approximately same shares as Alice
        assertGt(bobShares, 0);

        // Bob's withdrawable should be approximately 4000
        uint256 bobAssets = vault.convertToAssets(bobShares);
        uint256 aliceAssets = vault.convertToAssets(aliceShares);

        // Total is 8000 now. Alice has aliceShares, Bob has bobShares
        // Bob deposited 4000 out of 8000 total, so his share of assets should be ~4000
        assertGe(bobAssets, 3_900e6);
        assertLe(bobAssets, 4_100e6);

        // Alice lost value: her 10k deposit is now worth ~4000
        assertGe(aliceAssets, 3_900e6);
        assertLe(aliceAssets, 4_100e6);
    }

    function test_deposit_afterPartialLoss_yieldRecovery() public {
        uint256 aliceShares = _deposit(alice, 10_000e6);

        // Simulate loss of 3000 on providerA
        providerA.simulateLoss(3_000e6);

        vm.prank(owner);
        vault.emergencyExitProvider(address(providerA));

        // Total assets = 7000 (3000 from providerA to hodl + 4000 from providerB)
        assertEq(vault.totalAssets(), 7_000e6);

        // Bob deposits 7000 at depressed share price
        uint256 bobShares = _deposit(bob, 7_000e6);

        // Total assets now = 14000
        assertEq(vault.totalAssets(), 14_000e6);

        // Simulate yield on providerB (1000 yield)
        usdc.mint(address(providerB), 1_000e6);
        providerB.simulateYield(1_000e6);

        // Under min(deposited, assets), yield is invisible — totalAssets stays at 14000
        assertEq(vault.totalAssets(), 14_000e6, "totalAssets unchanged - yield invisible");

        uint256 aliceValue = vault.convertToAssets(aliceShares);
        uint256 bobValue = vault.convertToAssets(bobShares);

        // Yield invisible: share price unchanged. Both have ~7000 worth of assets
        assertGe(aliceValue, 6_900e6);
        assertGe(bobValue, 6_900e6);
        assertLe(aliceValue, 7_100e6);
        assertLe(bobValue, 7_100e6);
    }

    // ========================================================================
    // Section 9: HodlProvider in init array (gap 4.8)
    // ========================================================================

    function test_initialize_duplicateHodlProvider_reverts() public {
        ErnVaultV2 impl = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), bytes(""));
        ErnVaultV2 newVault = ErnVaultV2(address(proxy));

        MockERC20 asset = new MockERC20("USD Coin", "USDC", 6);
        MockERC20 reward = new MockERC20("Wrapped BTC", "WBTC", 8);
        HodlProvider hp = new HodlProvider(address(newVault), address(asset));

        address[] memory providers = new address[](2);
        providers[0] = address(hp);
        providers[1] = address(hp); // duplicate

        uint256[] memory allocations = new uint256[](2);
        allocations[0] = 5000;
        allocations[1] = 5000;

        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        TimelockController tl = new TimelockController(48 hours, proposers, executors, owner);

        vm.expectRevert(IErnVaultV2.DuplicateProvider.selector);
        newVault.initialize(
            address(asset),
            address(reward),
            address(swapRouter),
            providers,
            allocations,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(tl),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    // ========================================================================
    // Section 10: mint() coverage (gap 4.11)
    // ========================================================================

    function test_mint_afterYield_costsSame() public {
        // Alice deposits 10k at 1:1
        uint256 aliceShares = _deposit(alice, 10_000e6);
        uint256 aliceCost = 10_000e6;

        // Simulate yield: providerA gains 2000 — but under min(deposited, assets), yield is invisible
        usdc.mint(address(providerA), 2_000e6);
        providerA.simulateYield(2_000e6);

        // Bob mints the same number of shares as Alice
        uint256 bobCost = vault.previewMint(aliceShares);

        // Under min(deposited, assets), yield is invisible — Bob pays the same as Alice
        assertEq(bobCost, aliceCost, "bob pays same as alice - yield invisible to share price");

        // Actually execute the mint
        vm.prank(bob);
        uint256 assetsSpent = vault.mint(aliceShares, bob);

        assertEq(assetsSpent, bobCost);
        assertEq(vault.balanceOf(bob), aliceShares);
    }

    function test_mint_roundsUpAssets() public {
        _deposit(alice, 10_000e6);

        // Simulate loss to make share price non-trivial (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(3_000e6);

        // Mint 1 share - previewMint should round up
        uint256 costForOneShare = vault.previewMint(1);

        // convertToAssets of 1 share rounds down
        uint256 valueOfOneShare = vault.convertToAssets(1);

        // previewMint rounds up, convertToAssets rounds down: cost >= value
        assertGe(costForOneShare, valueOfOneShare);
    }

    // ========== SECTION 11: TRANSFER TO ZERO ADDRESS ==========

    function test_transfer_toZeroAddress_reverts() public {
        _deposit(alice, 10_000e6);

        vm.prank(alice);
        vm.expectRevert(); // ERC20InvalidReceiver(address(0))
        vault.transfer(address(0), 1e12);
    }

    function test_transferFrom_toZeroAddress_reverts() public {
        _deposit(alice, 10_000e6);

        vm.prank(alice);
        vault.approve(bob, type(uint256).max);

        vm.prank(bob);
        vm.expectRevert(); // ERC20InvalidReceiver(address(0))
        vault.transferFrom(alice, address(0), 1e12);
    }

    // ========== SECTION 12: CONCURRENT CUSTOM-RATIO WITHDRAWALS ==========

    /// @dev Two users both withdraw with custom ratios that heavily pull from the same provider.
    ///      The first succeeds; the second should revert if the provider is drained.
    function test_withdrawWithOpts_concurrentDrain_secondReverts() public {
        vm.prank(owner);
        vault.setAllocationMargin(10_000); // 100% margin to allow any ratio

        _deposit(alice, 10_000e6); // 6000 in A, 4000 in B
        _deposit(bob, 10_000e6); // 12000 in A, 8000 in B

        // Both try to withdraw entirely from providerA
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 10_000; // 100% from providerA
        ratios[1] = 0;
        ratios[2] = 0;
        IErnVaultV2.Options memory opts = IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});

        // Alice withdraws 10k entirely from providerA (has 12k) — succeeds
        vm.prank(alice);
        vault.withdrawWithOpts(10_000e6, opts);
        assertEq(providerA.totalDeposited(), 2_000e6, "A should have 2k left");

        // Bob tries to withdraw 10k entirely from providerA (only 2k left) — reverts
        vm.prank(bob);
        vm.expectRevert(); // WithdrawExceedsDeposited
        vault.withdrawWithOpts(10_000e6, opts);
    }

    /// @dev Verify that concurrent proportional (default) withdrawals never cause underflow,
    ///      even when both users withdraw their entire balance.
    function test_withdraw_concurrentFullWithdrawals_succeeds() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);

        // Both withdraw their full balance using default proportional ratios
        uint256 aliceMax = vault.maxWithdraw(alice);
        uint256 bobMax = vault.maxWithdraw(bob);

        _withdraw(alice, aliceMax);
        // Bob's maxWithdraw may have changed slightly due to rounding
        uint256 bobMaxAfter = vault.maxWithdraw(bob);
        _withdraw(bob, bobMaxAfter);

        assertEq(vault.totalSupply(), 0, "vault should be empty");
        assertLe(vault.totalAssets(), 2, "at most rounding dust remains"); // 1 wei per provider max
    }
}
