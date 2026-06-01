// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {RewardStreaming} from "src/RewardStreaming.sol";

contract VaultDepositTest is BaseTest {
    // With DECIMALS_OFFSET=6, shares = assets * 1e6 at 1:1 price.
    // 10_000 USDC (10_000e6) => 10_000e12 shares.

    function test_deposit_firstUser_oneToOne() public {
        uint256 shares = _deposit(alice, 10_000e6);

        assertEq(shares, 10_000e12, "first deposit: 10k USDC -> 10k*1e6 shares");
        assertEq(vault.balanceOf(alice), 10_000e12);
        assertEq(vault.totalSupply(), 10_000e12);
        assertEq(vault.totalAssets(), 10_000e6);
    }

    function test_deposit_secondUser_samePrice() public {
        _deposit(alice, 10_000e6);
        uint256 bobShares = _deposit(bob, 10_000e6);

        assertEq(bobShares, 10_000e12, "same price before yield");
        assertEq(vault.totalSupply(), 20_000e12);
        assertEq(vault.totalAssets(), 20_000e6);
    }

    function test_deposit_afterYield_sameShares() public {
        _deposit(alice, 10_000e6);

        // Simulate 500 USDC of yield in providerA (< 10% of 6000 deposited)
        usdc.mint(address(providerA), 500e6);
        providerA.simulateYield(500e6);
        // Under min(deposited, assets), yield is invisible to share price
        assertEq(vault.totalAssets(), 10_000e6, "totalAssets capped at totalDeposited (yield invisible)");

        // Bob deposits 10_000 USDC - gets same shares as Alice (yield doesn't inflate price)
        uint256 bobShares = _deposit(bob, 10_000e6);
        assertEq(bobShares, 10_000e12, "bob gets same shares per USDC - yield is invisible to share price");
    }

    function test_deposit_allocationSplit() public {
        _deposit(alice, 10_000e6);

        // 60% to providerA, 40% to providerB
        assertEq(providerA.totalAssets(), 6_000e6);
        assertEq(providerB.totalAssets(), 4_000e6);
    }

    function test_deposit_allocationSplit_dustHandling() public {
        // 333 USDC: 60% = 199.8, 40% = 133.2
        // Integer math: provider[0] gets 199, provider[1] (last) gets 333-199 = 134
        _deposit(alice, 333e6);

        uint256 a = providerA.totalAssets();
        uint256 b = providerB.totalAssets();
        assertEq(a + b, 333e6, "no dust left in vault");
        assertEq(usdc.balanceOf(address(vault)), 0, "vault should hold no USDC");
    }

    function test_deposit_zeroAmount_reverts() public {
        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.ZeroAmount.selector);
        vault.deposit(0, alice);
    }

    function test_deposit_withClaimRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 1 WBTC (after 5% fee = 0.95 WBTC streamed)
        _skipTime(7 days);

        uint256 expectedRewards = vault.earned(alice);
        assertGt(expectedRewards, 0);

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        _depositWithClaim(alice, 5_000e6);
        uint256 wbtcAfter = wbtc.balanceOf(alice);

        assertGt(wbtcAfter - wbtcBefore, 0, "should have claimed rewards");
    }

    function test_deposit_emitsEvent() public {
        vm.prank(alice);
        vm.expectEmit(true, true, false, true);
        // ERC4626 Deposit event: sender, owner, assets, shares
        emit Deposit(alice, alice, 10_000e6, 10_000e12);
        vault.deposit(10_000e6, alice);
    }

    // ========== ERC4626 standard entry points ==========

    function test_deposit_ERC4626_standard() public {
        vm.prank(alice);
        uint256 shares = vault.deposit(10_000e6, alice);

        assertEq(shares, 10_000e12);
        assertEq(vault.balanceOf(alice), 10_000e12);
    }

    function test_deposit_ERC4626_differentReceiver() public {
        vm.prank(alice);
        uint256 shares = vault.deposit(10_000e6, bob);

        assertEq(shares, 10_000e12);
        assertEq(vault.balanceOf(bob), 10_000e12);
        assertEq(vault.balanceOf(alice), 0);
    }

    function test_mint_ERC4626() public {
        vm.prank(alice);
        uint256 assets = vault.mint(10_000e12, alice);

        assertEq(assets, 10_000e6, "first mint: 10k*1e6 shares costs 10k USDC");
        assertEq(vault.balanceOf(alice), 10_000e12);
    }

    function test_deposit_multipleUsers() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 20_000e6);
        _deposit(charlie, 30_000e6);

        assertEq(vault.totalSupply(), 60_000e12);
        assertEq(vault.totalAssets(), 60_000e6);
        assertEq(vault.balanceOf(alice), 10_000e12);
        assertEq(vault.balanceOf(bob), 20_000e12);
        assertEq(vault.balanceOf(charlie), 30_000e12);
    }

    // ========== ERC4626 view functions ==========

    function test_previewDeposit() public {
        _deposit(alice, 10_000e6);
        uint256 preview = vault.previewDeposit(5_000e6);
        assertEq(preview, 5_000e12, "1:1e6 before yield");
    }

    function test_previewMint_roundsUp() public {
        _deposit(alice, 10_000e6);

        // Simulate loss to create non-integer ratio (loss IS visible under min(deposited, assets))
        providerA.simulateLoss(1e6);

        uint256 preview = vault.previewMint(10_000e12);
        // previewMint rounds UP (user pays more); with loss, total assets < total deposited
        assertLe(preview, 10_000e6);
        assertGe(preview, 9_999e6);
    }

    function test_maxDeposit() public view {
        assertEq(vault.maxDeposit(alice), type(uint256).max);
    }

    function test_maxRedeem() public {
        _deposit(alice, 10_000e6);
        assertEq(vault.maxRedeem(alice), 10_000e12);
    }

    function test_name_includesAssetAndRewardSymbols() public view {
        assertEq(vault.name(), "Ern Vault V2 USDC WBTC");
    }

    function test_symbol_includesAssetAndRewardSymbols() public view {
        assertEq(vault.symbol(), "ernV2-USDC-WBTC");
    }

    // ========== Initialize validation ==========

    function _deployUninitializedVault() internal returns (ErnVaultV2 v) {
        vm.prank(owner);
        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        v = ErnVaultV2(address(proxy));
    }

    function test_initialize_noProviders_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](0);
        uint256[] memory allocs = new uint256[](0);

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_initialize_mismatchedLengths_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_initialize_feeTooHigh_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.FeeTooHigh.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            2_001,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_initialize_zeroRewardDuration_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(RewardStreaming.InvalidInitializerArg.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            0,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_initialize_duplicateProvider_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerA);
        uint256[] memory allocs = new uint256[](2);
        allocs[0] = 5000;
        allocs[1] = 5000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.DuplicateProvider.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_initialize_invalidAllocations_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 5_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidAllocations.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_initialize_zeroProviderAddress_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](1);
        providers[0] = address(0);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.ZeroAddress.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_initialize_alreadyInitialized_reverts() public {
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    // ========== ERC4626 Deposit event ==========

    event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);
}
