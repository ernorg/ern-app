// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockSwapRouter} from "./mocks/MockSwapRouter.sol";

/// @title VaultSingleProviderTest
/// @notice Edge-case tests for a Vault deployed with exactly one Provider (100% allocation).
///         Verifies that all core flows work correctly without multi-provider splitting.
contract VaultSingleProviderTest is Test {
    ErnVaultV2 public vault;
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockProvider public provider;
    MockSwapRouter public swapRouter;
    TimelockController public timelock;

    address public owner = makeAddr("owner");
    address public harvester = makeAddr("harvester");
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    uint256 public constant INITIAL_BALANCE = 100_000e6;
    uint256 public constant REWARD_DURATION = 7 days;
    uint16 public constant PROTOCOL_FEE_BPS = 500;

    function setUp() public {
        vm.warp(1_700_000_000);

        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        swapRouter = new MockSwapRouter();

        vm.startPrank(owner);

        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        timelock = new TimelockController(48 hours, proposers, executors, owner);

        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));

        provider = new MockProvider(address(vault), address(usdc));
        HodlProvider hodl = new HodlProvider(address(vault), address(usdc));

        address[] memory providers = new address[](2);
        providers[0] = address(provider);
        providers[1] = address(hodl);

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000; // 100% — HodlProvider allocation omitted (implicitly 0%)

        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocations,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vault.grantRole(vault.ASSET_MANAGER_ROLE(), owner);
        vm.stopPrank();

        // Fund users
        address[2] memory users = [alice, bob];
        for (uint256 i; i < users.length; ++i) {
            usdc.mint(users[i], INITIAL_BALANCE);
            vm.prank(users[i]);
            usdc.approve(address(vault), type(uint256).max);
        }
    }

    // ========== HELPERS ==========

    function _deposit(address user, uint256 amount) internal returns (uint256 shares) {
        vm.prank(user);
        shares = vault.deposit(amount, user);
    }

    function _withdraw(address user, uint256 amount) internal returns (uint256 shares) {
        vm.prank(user);
        shares = vault.withdraw(amount, user, user);
    }

    function _redeem(address user, uint256 shares) internal returns (uint256 assets) {
        vm.prank(user);
        assets = vault.redeem(shares, user, user);
    }

    function _simulateHarvest(uint256 yieldAmount) internal {
        usdc.mint(address(provider), yieldAmount);
        provider.simulateYield(yieldAmount);

        address[] memory providers = new address[](1);
        providers[0] = address(provider);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    // ========== DEPOSIT ==========

    function test_singleProvider_deposit_allGoesToProvider() public {
        _deposit(alice, 10_000e6);

        assertEq(provider.totalAssets(), 10_000e6, "100% goes to sole provider");
        assertEq(usdc.balanceOf(address(vault)), 0, "vault holds no USDC");
        assertEq(vault.totalAssets(), 10_000e6);
    }

    function test_singleProvider_deposit_sharesMinted() public {
        uint256 shares = _deposit(alice, 10_000e6);

        assertEq(shares, 10_000e12, "1:1e6 share ratio at first deposit");
        assertEq(vault.balanceOf(alice), 10_000e12);
    }

    function test_singleProvider_deposit_noDustLeftover() public {
        // Odd amount — no splitting means no dust issue
        _deposit(alice, 333e6);

        assertEq(provider.totalAssets(), 333e6);
        assertEq(usdc.balanceOf(address(vault)), 0);
    }

    // ========== WITHDRAWAL ==========

    function test_singleProvider_withdraw_basic() public {
        _deposit(alice, 10_000e6);
        _withdraw(alice, 5_000e6);

        assertEq(vault.balanceOf(alice), 5_000e12);
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE - 5_000e6);
        assertEq(provider.totalAssets(), 5_000e6);
    }

    function test_singleProvider_withdraw_all() public {
        _deposit(alice, 10_000e6);
        _withdraw(alice, 10_000e6);

        assertEq(vault.balanceOf(alice), 0);
        assertEq(vault.totalSupply(), 0);
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE);
        assertEq(provider.totalAssets(), 0);
    }

    function test_singleProvider_redeem_all() public {
        uint256 shares = _deposit(alice, 10_000e6);
        uint256 assets = _redeem(alice, shares);

        assertEq(assets, 10_000e6);
        assertEq(vault.balanceOf(alice), 0);
    }

    function test_singleProvider_withdraw_withRatios() public {
        _deposit(alice, 10_000e6);

        // Enable margin for custom ratios
        vm.prank(owner);
        vault.setAllocationMargin(500);

        uint256[] memory ratios = new uint256[](1);
        ratios[0] = 10_000;

        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;
        vm.prank(alice);
        vault.withdrawWithOpts(5_000e6, opts);

        assertEq(provider.totalAssets(), 5_000e6);
    }

    function test_singleProvider_withdraw_proportional_noSplitNeeded() public {
        _deposit(alice, 10_000e6);

        uint256 providerBefore = provider.totalDeposited();
        _withdraw(alice, 5_000e6);

        assertEq(providerBefore - provider.totalDeposited(), 5_000e6, "all from sole provider");
    }

    // ========== HARVEST & REWARDS ==========

    function test_singleProvider_harvest_allYieldFromOneProvider() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(100e6);

        assertGt(vault.rewardRate(), 0, "reward stream should start");
        assertGt(vault.periodFinish(), block.timestamp, "period should be in the future");
    }

    function test_singleProvider_rewards_fullPeriod() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        vm.warp(block.timestamp + 7 days);

        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 0.95e8, 100, "sole depositor gets all net rewards");
    }

    function test_singleProvider_rewards_twoUsers() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);
        vm.warp(block.timestamp + 7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        assertApproxEqAbs(aliceEarned, 0.475e8, 100);
        assertApproxEqAbs(bobEarned, 0.475e8, 100);
    }

    function test_singleProvider_claimRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        vm.warp(block.timestamp + 7 days);

        uint256 earned = vault.earned(alice);
        uint256 wbtcBefore = wbtc.balanceOf(alice);

        vm.prank(alice);
        vault.claimRewards();

        assertEq(wbtc.balanceOf(alice) - wbtcBefore, earned);
        assertEq(vault.earned(alice), 0);
    }

    // ========== REBALANCE ==========

    function test_singleProvider_rebalance_sameRatio_noOp() public {
        _deposit(alice, 10_000e6);

        uint256 depositedBefore = provider.totalDeposited();

        uint256[] memory ratios = new uint256[](1);
        ratios[0] = 10_000;

        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(provider.totalDeposited(), depositedBefore, "nothing should change");
    }

    function test_singleProvider_rebalance_invalidLength_reverts() public {
        _deposit(alice, 10_000e6);

        // With 2 providers (1 user + 1 HodlProvider), 3-element array is invalid
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 5_000;
        ratios[1] = 3_000;
        ratios[2] = 2_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.rebalance(ratios);
    }

    function test_singleProvider_rebalance_wrongSum_reverts() public {
        _deposit(alice, 10_000e6);

        uint256[] memory ratios = new uint256[](1);
        ratios[0] = 5_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        vault.rebalance(ratios);
    }

    // ========== VIEW FUNCTIONS ==========

    function test_singleProvider_getProviders_returnsTwoWithHodl() public view {
        address[] memory providers = vault.getProviders();
        // 1 user provider + 1 auto-appended HodlProvider
        assertEq(providers.length, 2);
        assertEq(providers[0], address(provider));
    }

    // ========== MULTI-USER LIFECYCLE ==========

    function test_singleProvider_fullLifecycle() public {
        // Alice deposits
        _deposit(alice, 10_000e6);
        assertEq(vault.totalAssets(), 10_000e6);

        // Bob deposits
        _deposit(bob, 20_000e6);
        assertEq(vault.totalAssets(), 30_000e6);
        assertEq(provider.totalAssets(), 30_000e6);

        // Harvest
        _simulateHarvest(3e8);
        vm.warp(block.timestamp + 7 days);

        // Both claim
        vm.prank(alice);
        uint256 aliceClaimed = vault.claimRewards();
        vm.prank(bob);
        uint256 bobClaimed = vault.claimRewards();

        // Alice has 1/3, Bob has 2/3 of shares
        assertApproxEqRel(bobClaimed, aliceClaimed * 2, 0.01e18, "bob earns 2x alice");

        // Both withdraw all
        _withdraw(alice, 10_000e6);
        _withdraw(bob, 20_000e6);

        assertEq(vault.totalSupply(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    // ========== YIELD AND SHARE PRICE ==========

    function test_singleProvider_yieldInvisibleToSharePrice() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(provider), 1_000e6);
        provider.simulateYield(1_000e6);

        // Under min(deposited, assets), yield is invisible to share price
        // totalAssets = min(10_000, 11_000) = 10_000, totalShares = 10_000e12
        assertEq(vault.totalAssets(), 10_000e6, "totalAssets capped at totalDeposited (yield invisible)");
        assertApproxEqAbs(vault.convertToAssets(10_000e12), 10_000e6, 1);
    }

    function test_singleProvider_withdrawAfterYield() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(provider), 500e6);
        provider.simulateYield(500e6);

        // Under min(deposited, assets), yield is invisible — totalAssets = 10_000
        // Withdraw full deposited amount
        _withdraw(alice, 10_000e6);

        // Alice gets her USDC back
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE);
        // All shares burned since share price = 1:1 (yield invisible)
        assertEq(vault.balanceOf(alice), 0, "all shares burned - yield invisible to share price");
    }

    // ========== AUTO-CLAIM ==========

    function test_singleProvider_depositWithAutoClaim() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        vm.warp(block.timestamp + 7 days);

        uint256 earned = vault.earned(alice);
        assertGt(earned, 0);

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        vm.prank(alice);
        vault.depositWithOpts(5_000e6, opts);

        assertApproxEqAbs(wbtc.balanceOf(alice) - wbtcBefore, earned, 100, "auto-claimed rewards");
        assertEq(vault.earned(alice), 0);
    }
}
